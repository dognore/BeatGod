`timescale 1ns/1ps
// =============================================================
// boss_attack_mgr - the Boss Turn (rhythm defense)
//
// TEMPO: 8 levels (90..170 BPM). Each Boss Turn uses
//     level = start (Normal 0 / Hard 3) + turns played + 1 if boss is enraged
// (boss HP below half), capped at 7. So every turn gets faster.
//
// RANDOM RHYTHM: time is counted in half-beats ("ticks"). At turn start a
// 64-bit LFSR snapshot gives each arrow a random lane (2 bits) and a random
// gap to the previous arrow (3 bits -> 1, 2, 3 or 4 half-beats, mostly 2).
// Gaps of 1 half-beat (quick doubles) only at 120 BPM and slower.
// Arrival ticks are written into arr[] during the first 16 clocks of the turn.
//
// Every arrow flies LEAD_T half-beats (= 2 beats) before reaching its target,
// so faster tempo = faster arrows.
//
// JUDGMENT (strictly in order, j = next arrow):
//   |error| <= PERFECT window -> perfect ; <= GOOD window -> good
//   wrong lane inside the window, or no press -> miss ; other presses ignored
//
// DRAWING: the next 5 unjudged arrows are reported as slots with their
// distance from the target (0..192 px).
// =============================================================
`include "beat_god_params.vh"
module boss_attack_mgr #(
    parameter TIMING_HZ  = 100_000_000,
    parameter PERFECT_MS = 50,
    parameter GOOD_MS    = 120,
    parameter LEAD_T     = 4,          // flight time in half-beats
    parameter START_N    = 0,          // first tempo level, Normal
    parameter START_H    = 3           // first tempo level, Hard
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        new_battle,     // pulse: tempo back to the start
    input  wire        start,          // pulse: Boss Turn begins
    input  wire        active,         // high while state == BOSS
    input  wire        hard,
    input  wire        boss_low,       // boss HP below half -> enraged (+1 level)
    input  wire        phase2,         // Phase 2: faster + reverse arrows
    input  wire [4:0]  seq_len,        // arrows this turn (1..16)
    input  wire [3:0]  dir_press,      // {R,L,D,U} press pulses
    output reg         perfect,
    output reg         good,
    output reg         miss,
    output reg  [1:0]  judged_dir,
    output reg         boss_done,
    output reg         beat_tick,      // pulse on every whole beat
    output reg  [7:0]  bpm,            // current tempo (for the HUD)
    output reg  [4:0]  slot_valid,     // up to 5 arrows on screen
    output reg  [4:0]  slot_rev,       // 1 = reverse arrow (drawn pink)
    output reg  [9:0]  slot_dir,       // lane it is DRAWN in, 2 bits per slot
    output reg  [44:0] slot_dist       // 9 bits per slot, px from target
);
    localparam [25:0] W_PERF = (TIMING_HZ / 1000) * PERFECT_MS;
    localparam [25:0] W_GOOD = (TIMING_HZ / 1000) * GOOD_MS;

    // ---------------- tempo table (half-beat = 30 s / BPM) ----------------
    function [7:0] bpm_of(input [2:0] lv);
        case (lv)
            3'd0: bpm_of = 8'd90;   3'd1: bpm_of = 8'd100;
            3'd2: bpm_of = 8'd110;  3'd3: bpm_of = 8'd120;
            3'd4: bpm_of = 8'd130;  3'd5: bpm_of = 8'd140;
            3'd6: bpm_of = 8'd155;  default: bpm_of = 8'd170;
        endcase
    endfunction
    function [25:0] half_of(input [2:0] lv);          // cycles per half-beat
        case (lv)
            3'd0: half_of = (TIMING_HZ / 90)  * 30;  3'd1: half_of = (TIMING_HZ / 100) * 30;
            3'd2: half_of = (TIMING_HZ / 110) * 30;  3'd3: half_of = (TIMING_HZ / 120) * 30;
            3'd4: half_of = (TIMING_HZ / 130) * 30;  3'd5: half_of = (TIMING_HZ / 140) * 30;
            3'd6: half_of = (TIMING_HZ / 155) * 30;  default: half_of = (TIMING_HZ / 170) * 30;
        endcase
    endfunction
    function [31:0] recip_of(input [2:0] lv);         // 2^40 / half-beat
        case (lv)
            3'd0: recip_of = (64'd1 << 40) / ((TIMING_HZ / 90)  * 30);
            3'd1: recip_of = (64'd1 << 40) / ((TIMING_HZ / 100) * 30);
            3'd2: recip_of = (64'd1 << 40) / ((TIMING_HZ / 110) * 30);
            3'd3: recip_of = (64'd1 << 40) / ((TIMING_HZ / 120) * 30);
            3'd4: recip_of = (64'd1 << 40) / ((TIMING_HZ / 130) * 30);
            3'd5: recip_of = (64'd1 << 40) / ((TIMING_HZ / 140) * 30);
            3'd6: recip_of = (64'd1 << 40) / ((TIMING_HZ / 155) * 30);
            default: recip_of = (64'd1 << 40) / ((TIMING_HZ / 170) * 30);
        endcase
    endfunction

    // ---------------- random source: 64-bit LFSR (taps 64,63,61,60) ----------------
    reg [63:0] lfsr = 64'hACE1_2B3D_5EED_C0DE;
    always @(posedge clk)
        if (rst) lfsr <= 64'hACE1_2B3D_5EED_C0DE;
        else     lfsr <= {lfsr[62:0], lfsr[63] ^ lfsr[62] ^ lfsr[60] ^ lfsr[59]};

    // ---------------- turn state ----------------
    reg        running;
    reg [2:0]  level;
    reg [3:0]  turns;                 // Boss Turns finished this battle
    reg [25:0] phase;                 // cycles into the current half-beat
    reg [7:0]  tick;                  // half-beats since turn start
    reg [4:0]  j;                     // next arrow to judge
    reg [31:0] pat;                   // lanes: arrow k = pat[2k+1:2k]
    reg [47:0] gpat;                  // gaps:  arrow k = gpat[3k+2:3k]
    reg [15:0] rpat;                  // reverse flags (Phase 2 only)

    // second random source for reverse arrows: 16-bit LFSR (16,14,13,11)
    reg [15:0] lfsr16 = 16'hB00B;
    always @(posedge clk)
        if (rst) lfsr16 <= 16'hB00B;
        else     lfsr16 <= {lfsr16[14:0], lfsr16[15] ^ lfsr16[13] ^ lfsr16[12] ^ lfsr16[10]};
    // ~1 in 4 arrows reverses: AND of two different bit slices
    reg [7:0]  arr [0:15];            // arrival tick of each arrow
    reg        gen;                   // filling arr[]
    reg [4:0]  gi;

    wire [25:0] P = half_of(level);
    wire [31:0] R = recip_of(level);

    // next level for the coming turn
    // new_battle arrives in the same clock as the first start pulse -> count 0 turns
    wire [3:0] turns_now = new_battle ? 4'd0 : turns;
    wire [4:0] lv_sum   = (hard ? START_H : START_N) + turns_now + (boss_low ? 1 : 0)
                        + (phase2 ? `P2_TEMPO_BOOST : 0);
    wire [2:0] lv_next  = (lv_sum > 5'd7) ? 3'd7 : lv_sum[2:0];

    // random gap for arrow gi (in half-beats)
    wire [2:0] gcode   = gpat >> (gi * 3);
    reg  [2:0] gap_raw;
    always @* begin
        case (gcode)
            3'd0, 3'd7: gap_raw = 3'd1;    // quick double
            3'd1, 3'd2, 3'd3: gap_raw = 3'd2;  // on the beat
            3'd4, 3'd5: gap_raw = 3'd3;    // off-beat
            default:    gap_raw = 3'd4;    // pause
        endcase
    end
    wire [2:0] min_gap = (level <= 3'd3) ? 3'd1 : 3'd2;
    wire [2:0] gap     = (gap_raw < min_gap) ? min_gap : gap_raw;

    // ---------------- judgment signals (names used by the testbenches) ----------------
    wire [7:0]  arr_j      = arr[j[3:0]];
    wire [1:0]  cur_dir    = pat >> {j, 1'b0};
    wire [3:0]  want       = 4'b0001 << cur_dir;
    wire        ready      = running && !gen;
    wire        late_zone  = ready && (tick == arr_j);
    wire        early_zone = ready && (tick + 8'd1 == arr_j);
    wire [25:0] err        = late_zone ? phase : (P - phase);
    wire        in_win     = (late_zone || early_zone) && (err <= W_GOOD);
    wire        is_perf    = (err <= W_PERF);
    wire        timeout    = late_zone && (phase > W_GOOD);
    wire        all_done   = (j == seq_len);

    always @(posedge clk) begin
        perfect   <= 1'b0;
        good      <= 1'b0;
        miss      <= 1'b0;
        boss_done <= 1'b0;
        beat_tick <= 1'b0;
        if (rst) begin
            running <= 1'b0; gen <= 1'b0; gi <= 0;
            phase <= 0; tick <= 0; j <= 0; pat <= 0; gpat <= 0; rpat <= 0;
            judged_dir <= 0; turns <= 0;
            level <= hard ? START_H : START_N;
            bpm   <= bpm_of(hard ? START_H : START_N);
        end else if (start) begin
            running   <= 1'b1;
            gen       <= 1'b1;
            gi        <= 0;
            phase     <= 0;
            tick      <= 0;
            j         <= 0;
            pat       <= lfsr[31:0];
            gpat      <= lfsr[63:16];
            rpat      <= phase2 ? (lfsr16 & {lfsr16[6:0], lfsr16[15:7]}) : 16'd0;
            level     <= lv_next;
            bpm       <= bpm_of(lv_next);
            beat_tick <= 1'b1;
            if (new_battle) turns <= 0;
        end else if (running && active) begin
            // ---- build the arrival table (16 clocks) ----
            if (gen) begin
                arr[gi[3:0]] <= (gi == 0) ? LEAD_T : arr[gi[3:0] - 4'd1] + gap;
                gi <= gi + 1'b1;
                if (gi == 5'd15) gen <= 1'b0;
            end
            // ---- song clock in half-beats ----
            if (phase >= P - 1'b1) begin
                phase <= 0;
                tick  <= tick + 1'b1;
                if (tick[0]) beat_tick <= 1'b1;        // next tick is a whole beat
            end else begin
                phase <= phase + 1'b1;
            end
            // ---- judgment ----
            if (ready) begin
                if (all_done) begin
                    running   <= 1'b0;
                    boss_done <= 1'b1;
                    if (turns != 4'd15) turns <= turns + 1'b1;
                end else if ((|dir_press) && in_win) begin
                    judged_dir <= cur_dir;
                    if (dir_press == want) begin
                        if (is_perf) perfect <= 1'b1;
                        else         good    <= 1'b1;
                    end else begin
                        miss <= 1'b1;
                    end
                    j <= j + 1'b1;
                end else if (timeout) begin
                    judged_dir <= cur_dir;
                    miss       <= 1'b1;
                    j          <= j + 1'b1;
                end
            end
        end else if (!active) begin
            running <= 1'b0;
        end
    end

    // ---------------- drawing info ----------------
    reg  [57:0] prod;
    always @(posedge clk) prod <= phase * R;
    wire [8:0] frac = (prod[57:32] > 26'd256) ? 9'd256 : prod[40:32];   // 0..256 of a half-beat

    integer     s;
    reg  [5:0]  kk;
    reg  [7:0]  a;
    reg  [11:0] rem;          // 1/256 half-beat units, 0..1024
    reg  [1:0]  lane;
    reg         rv;
    always @(posedge clk) begin
        for (s = 0; s < 5; s = s + 1) begin
            kk  = j + s;
            a   = arr[kk[3:0]];
            rem = (a > tick) ? ({a - tick, 8'd0} - frac) : 12'd0;
            lane = pat >> {kk[3:0], 1'b0};
            rv   = rpat[kk[3:0]];
            slot_valid[s]       <= ready && (kk < seq_len) && (a <= tick + LEAD_T);
            slot_rev[s]         <= rv;
            // reverse arrows fly in on the OPPOSITE side for the first half of
            // their flight, then flip to their real lane (U<->D, L<->R = lane^1)
            slot_dir[2*s +: 2]  <= (rv && rem > 12'd512) ? (lane ^ 2'd1) : lane;
            slot_dist[9*s +: 9] <= (rem * 3) >> 4;     // 4 half-beats = 192 px
        end
    end
endmodule
