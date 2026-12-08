`timescale 1ns/1ps
`include "beat_god_params.vh"
// =============================================================
// BEAT GOD - top level (gameplay + Undertale-style graphics)
// CPE222 Group 17 - Nexys A7-100T
//
//  buttons -> button_ctrl -> game_fsm ------------------------+
//                  |            |                              |
//                  |      boss_attack_mgr --perfect/good/miss--> battle_mgr
//                  |            |                              ^   (HP, Energy,
//                  +------> skill_select ---skill_done/id------+    Combo, effects)
//                                                               |
//  vga_sync -> renderer (+ text_overlay) <---- everything above ------------+ -> VGA
//  beep_gen  (beat / hit / reject sounds)
//  seg7_debug (TEST ONLY, DEBUG = 1)
// =============================================================
module beat_god_top #(
    // Timing knobs. Leave defaults for the board; testbenches shrink them
    // so a simulated beat takes a fraction of a frame instead of 36 frames.
    parameter TIMING_HZ      = `CLK_HZ,      // clock rate used for BPM/window math
    parameter LOCKOUT_CYCLES = 1_000_000,    // button lockout (10 ms)
    parameter FLASH_CYCLES   = 10_000_000,   // beat flash length (100 ms)
    parameter DEBUG          = 1             // 1 = 7-seg/LED test outputs on
)(                                           // 0 = final build, all dark
    input  wire       CLK100MHZ,
    input  wire       CPU_RESETN,      // active-low red button
    input  wire       BTNU, BTND, BTNL, BTNR, BTNC,
    input  wire       SW4,             // 0 = Normal, 1 = Hard
    output wire [3:0] VGA_R, VGA_G, VGA_B,
    output wire       VGA_HS, VGA_VS,
    output wire       AUD_PWM, AUD_SD,
    output wire [15:0] LED,            // [4:0] buttons, [7:5] state, [15] beat
    output wire [6:0] SEG,             // 7-seg {CG..CA}, active-low
    output wire       DP,
    output wire [7:0] AN
);
    wire clk = CLK100MHZ;

    // ---------------- reset + switch synchronizers ----------------
    reg [1:0] rst_sr = 2'b11;
    always @(posedge clk) rst_sr <= {rst_sr[0], ~CPU_RESETN};
    wire rst = rst_sr[1];

    reg [1:0] sw_sr = 2'b00;
    always @(posedge clk) sw_sr <= {sw_sr[0], SW4};

    // ---------------- 25 MHz pixel enable ----------------
    reg [1:0] pix_cnt = 2'd0;
    always @(posedge clk) pix_cnt <= pix_cnt + 1'b1;
    wire pix_en = (pix_cnt == 2'd3);

    // ---------------- buttons ----------------
    wire [4:0] btn_level, btn_press;
    button_ctrl #(.N(5), .LOCKOUT_CYCLES(LOCKOUT_CYCLES)) u_btn (
        .clk(clk), .rst(rst),
        .btn_raw({BTNC, BTNR, BTNL, BTND, BTNU}),
        .btn_level(btn_level), .btn_press(btn_press)
    );
    wire [3:0] dir_press = btn_press[3:0];
    wire       c_press   = btn_press[`BTN_C];

    // ---------------- game FSM ----------------
    wire [2:0] state;
    wire new_battle, boss_turn_start, player_turn_start;
    wire phase2, phase2_start, p2_done;
    wire boss_done, skill_done, rejected;
    wire [1:0] skill_id, cursor;
    wire [7:0] player_hp;
    wire [8:0] boss_hp;
    wire [4:0] energy;
    wire [6:0] combo;

    game_fsm u_fsm (
        .clk(clk), .rst(rst),
        .start_press(c_press),
        .boss_done(boss_done), .skill_done(skill_done),
        .player_dead(player_hp == 0), .boss_dead(boss_hp == 0),
        .p2_done(p2_done),
        .state(state), .phase2(phase2), .new_battle(new_battle),
        .boss_turn_start(boss_turn_start), .player_turn_start(player_turn_start),
        .phase2_start(phase2_start)
    );

    // difficulty is latched in the menu so flipping SW4 mid-fight does nothing
    reg hard;
    always @(posedge clk)
        if (rst) hard <= 1'b0;
        else if (state == `ST_MENU) hard <= sw_sr[1];

    // ---------------- Boss Turn: arrows + timing judgment ----------------
    wire perfect, good, miss, beat_tick;
    wire [1:0]  judged_dir;
    wire [4:0]  slot_valid;
    wire [4:0]  slot_rev;
    wire [9:0]  slot_dir;
    wire [44:0] slot_dist;
    wire [7:0]  bpm;
    wire [4:0]  seq_len = (hard ? `SEQ_LEN_HARD : `SEQ_LEN_NORMAL) +
                          (phase2 ? `P2_EXTRA_ARROWS : 0);

    // ---------------- Phase 2 cutscene timer ----------------
    // p2_ticks counts 0..159, one tick per FLASH_CYCLES/4 (25 ms on the board)
    localparam P2_TICK = FLASH_CYCLES / 4;
    reg [27:0] p2_sub;
    reg [7:0]  p2_ticks;
    reg        p2_tick_pulse;
    always @(posedge clk) begin
        p2_tick_pulse <= 1'b0;
        if (rst || phase2_start) begin
            p2_sub <= 0; p2_ticks <= 0;
        end else if (state == `ST_PHASE2 && p2_ticks != 8'd160) begin
            if (p2_sub >= P2_TICK - 1) begin
                p2_sub <= 0; p2_ticks <= p2_ticks + 1'b1; p2_tick_pulse <= 1'b1;
            end else begin
                p2_sub <= p2_sub + 1'b1;
            end
        end
    end
    // (not on the entry clock: p2_ticks still holds 160 from an earlier battle there)
    assign p2_done = (state == `ST_PHASE2) && !phase2_start && (p2_ticks == 8'd160);
    wire p2_refill = p2_tick_pulse && (p2_ticks >= 8'd80);

    boss_attack_mgr #(
        .TIMING_HZ(TIMING_HZ), .PERFECT_MS(`PERFECT_MS), .GOOD_MS(`GOOD_MS),
        .LEAD_T(`LEAD_HALFBEATS),
        .START_N(`TEMPO_START_NORMAL), .START_H(`TEMPO_START_HARD)
    ) u_boss (
        .clk(clk), .rst(rst),
        .new_battle(new_battle), .start(boss_turn_start), .active(state == `ST_BOSS),
        .boss_low({boss_hp, 1'b0} < `BOSS_HP_MAX), .phase2(phase2), .bpm(bpm),
        .hard(hard), .seq_len(seq_len), .dir_press(dir_press),
        .perfect(perfect), .good(good), .miss(miss), .judged_dir(judged_dir),
        .boss_done(boss_done), .beat_tick(beat_tick),
        .slot_valid(slot_valid), .slot_rev(slot_rev), .slot_dir(slot_dir),
        .slot_dist(slot_dist)
    );

    // ---------------- Player Turn: Pokemon-style menu ----------------
    wire [3:0] allowed;
    skill_select u_skill (
        .clk(clk), .rst(rst),
        .active(state == `ST_PLAYER), .turn_start(player_turn_start),
        .dir_press(dir_press), .confirm_press(c_press),
        .allowed(allowed),
        .cursor(cursor), .skill_done(skill_done), .skill_id(skill_id),
        .rejected(rejected)
    );

    // ---------------- HP / Energy / Combo / skill effects ----------------
    wire counter_on, guard_on, counter_armed, guard_armed;
    battle_mgr u_batt (
        .clk(clk), .rst(rst),
        .new_battle(new_battle),
        .boss_turn_start(boss_turn_start), .player_turn_start(player_turn_start),
        .hard(hard),
        .perfect(perfect), .good(good), .miss(miss),
        .skill_done(skill_done), .skill_id(skill_id),
        .p2_refill(p2_refill),
        .player_hp(player_hp), .boss_hp(boss_hp), .energy(energy), .combo(combo),
        .counter_on(counter_on), .guard_on(guard_on),
        .counter_armed(counter_armed), .guard_armed(guard_armed),
        .allowed(allowed)
    );

    // ---------------- judgment badge (shown ~3 flash lengths) ----------------
    reg [1:0]  judge;
    reg [1:0]  judge_dir;
    reg [27:0] judge_cnt;
    always @(posedge clk) begin
        if (rst || new_battle) begin
            judge <= 0; judge_dir <= 0; judge_cnt <= 0;
        end else if (perfect || good || miss) begin
            judge     <= perfect ? 2'd1 : good ? 2'd2 : 2'd3;
            judge_dir <= judged_dir;
            judge_cnt <= FLASH_CYCLES * 3;
        end else if (judge_cnt != 0) begin
            judge_cnt <= judge_cnt - 1'b1;
        end else begin
            judge <= 0;
        end
    end

    // ---------------- sound ----------------
    // high beep = Perfect/Good or menu move, low beep = beat or rejected skill
    wire hit_beep = perfect || good || (state == `ST_PLAYER && (|dir_press));
    beep_gen #(.CLK_HZ(`CLK_HZ), .DUR_MS(60),
               .VOL_HI(`BEEP_VOL_HIT), .VOL_LO(`BEEP_VOL_BEAT)) u_beep (
        .clk(clk), .rst(rst),
        .trig_hi(hit_beep), .trig_lo(beat_tick || rejected),
        .aud_pwm(AUD_PWM), .aud_sd(AUD_SD)
    );

    // ---------------- beat flash ----------------
    reg [27:0] flash_cnt;
    always @(posedge clk)
        if (rst)               flash_cnt <= 0;
        else if (beat_tick)    flash_cnt <= FLASH_CYCLES;
        else if (flash_cnt!=0) flash_cnt <= flash_cnt - 1'b1;

    // ---------------- VGA ----------------
    wire hsync, vsync, video_on, vblank_tick;
    wire [9:0] px, py;
    vga_sync u_vga (
        .clk(clk), .rst(rst), .pix_en(pix_en),
        .hsync(hsync), .vsync(vsync), .video_on(video_on),
        .x(px), .y(py), .vblank_tick(vblank_tick)
    );

    // arrow positions are frozen once per frame (no tearing)
    reg [4:0]  slot_valid_f;
    reg [4:0]  slot_rev_f;
    reg [9:0]  slot_dir_f;
    reg [44:0] slot_dist_f;
    always @(posedge clk)
        if (rst) begin
            slot_valid_f <= 0; slot_rev_f <= 0; slot_dir_f <= 0; slot_dist_f <= 0;
        end else if (vblank_tick) begin
            slot_valid_f <= slot_valid; slot_rev_f <= slot_rev;
            slot_dir_f <= slot_dir; slot_dist_f <= slot_dist;
        end

    wire [11:0] rgb;
    renderer u_draw (
        .x(px), .y(py), .video_on(video_on), .state(state),
        .player_hp(player_hp), .boss_hp(boss_hp), .energy(energy), .combo(combo),
        .btn_level(btn_level), .cursor(cursor), .allowed(allowed),
        .beat_flash(flash_cnt != 0), .hard(hard),
        .slot_valid(slot_valid_f), .slot_dir(slot_dir_f), .slot_dist(slot_dist_f),
        .bpm(bpm), .slot_rev(slot_rev_f),
        .phase2(phase2), .p2_ticks(p2_ticks),
        .judge(judge), .judge_dir(judge_dir),
        .counter_on(counter_on), .guard_on(guard_on),
        .counter_armed(counter_armed), .guard_armed(guard_armed),
        .rgb(rgb)
    );

    // register colour + syncs together on the pixel enable
    reg [11:0] rgb_q = 0;
    reg        hs_q = 1'b1, vs_q = 1'b1;
    always @(posedge clk)
        if (pix_en) begin
            rgb_q <= rgb;
            hs_q  <= hsync;
            vs_q  <= vsync;
        end

    assign VGA_R  = rgb_q[11:8];
    assign VGA_G  = rgb_q[7:4];
    assign VGA_B  = rgb_q[3:0];
    assign VGA_HS = hs_q;
    assign VGA_VS = vs_q;

    // ---------------- no-monitor TEST outputs (DEBUG = 1 only) ----------------
    // 7-seg: Player HP . Boss HP . Energy. Set DEBUG = 0 for the final demo.
    wire [6:0] seg_i;
    wire       dp_i;
    wire [7:0] an_i;
    seg7_debug u_seg (
        .clk(clk), .rst(rst),
        .player_hp(player_hp), .boss_hp(boss_hp), .energy(energy),
        .seg(seg_i), .dp(dp_i), .an(an_i)
    );
    assign SEG = DEBUG ? seg_i : 7'h7F;
    assign DP  = DEBUG ? dp_i  : 1'b1;
    assign AN  = DEBUG ? an_i  : 8'hFF;
    assign LED = DEBUG ? {flash_cnt != 0, 7'b0, state, btn_level} : 16'h0000;
endmodule
