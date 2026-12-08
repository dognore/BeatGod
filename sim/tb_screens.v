`timescale 1ns/1ps
`include "beat_god_params.vh"
// =============================================================
// tb_screens - "screenshot" testbench for the renderer (FAST, ~seconds)
// Draws screens straight from renderer, no clock needed.
// Use while working on graphics: edit renderer -> re-run -> look.
//
// Output (in <project>.sim/sim_1/behav/xsim/):
//   screen_menu  screen_boss  screen_player  screen_win  screen_lose  (.ppm)
// Convert:  python ppm2png.py *.ppm
// =============================================================
module tb_screens;
    reg  [9:0]  x, y;
    reg         video_on = 1'b1;
    reg  [2:0]  state;
    reg  [7:0]  php;
    reg  [8:0]  bhp;
    reg  [4:0]  en;
    reg  [6:0]  combo;
    reg  [4:0]  btn;
    reg  [1:0]  cur;
    reg  [3:0]  allowed;
    reg         flash, hard;
    reg  [4:0]  sv;
    reg  [9:0]  sd;
    reg  [44:0] sdist;
    reg  [7:0]  bpm;
    reg  [4:0]  srev;
    reg         ph2;
    reg  [7:0]  p2t;
    reg  [1:0]  judge, jdir;
    reg         c_on, g_on, c_arm, g_arm;
    wire [11:0] rgb;

    renderer dut (
        .x(x), .y(y), .video_on(video_on), .state(state),
        .player_hp(php), .boss_hp(bhp), .energy(en), .combo(combo),
        .btn_level(btn), .cursor(cur), .allowed(allowed),
        .beat_flash(flash), .hard(hard),
        .slot_valid(sv), .slot_dir(sd), .slot_dist(sdist), .bpm(bpm),
        .slot_rev(srev), .phase2(ph2), .p2_ticks(p2t),
        .judge(judge), .judge_dir(jdir),
        .counter_on(c_on), .guard_on(g_on),
        .counter_armed(c_arm), .guard_armed(g_arm),
        .rgb(rgb)
    );

    integer f, i, j;

    task shoot(input integer fd);
        begin
            $fwrite(fd, "P3\n640 480\n15\n");
            for (j = 0; j < 480; j = j + 1)
                for (i = 0; i < 640; i = i + 1) begin
                    x = i; y = j; #1;
                    $fwrite(fd, "%0d %0d %0d\n", rgb[11:8], rgb[7:4], rgb[3:0]);
                end
            $fclose(fd);
        end
    endtask

    initial begin
        php = `PLAYER_HP_MAX; bhp = `BOSS_HP_MAX; en = 0; combo = 0;
        btn = 0; cur = 0; allowed = 4'b0001; flash = 0; hard = 0;
        sv = 0; sd = 0; sdist = 0; judge = 0; jdir = 0; bpm = 8'd90; srev = 0; ph2 = 0; p2t = 0;
        c_on = 0; g_on = 0; c_arm = 0; g_arm = 0;

        // 1) menu, Hard selected
        state = `ST_MENU; hard = 1;
        f = $fopen("screen_menu.ppm", "w");   shoot(f);
        hard = 0;

        // 2) boss turn: 3 arrows in flight (UP at target, LEFT halfway,
        //    RIGHT just launched), UP held, PERFECT badge, Guard shield on
        state = `ST_BOSS; php = 72; bhp = 150; en = 4; combo = 12;
        sv = 5'b00111; bpm = 8'd110;
        sd    = {2'd0, 2'd0, 2'd1, 2'd2, 2'd0};  // slot2 D, slot1 L, slot0 U
        sdist = {9'd0, 9'd0, 9'd86, 9'd90, 9'd4};
        btn = 5'b00001; flash = 1; judge = 2'd1; jdir = 2'd0; g_on = 1;
        f = $fopen("screen_boss.ppm", "w");   shoot(f);
        sv = 0; btn = 0; flash = 0; judge = 0; g_on = 0;

        // 3) player turn: 6 Energy -> Ultimate usable, cursor on ULTIMATE,
        //    Counter already armed for next turn
        state = `ST_PLAYER; en = 6; cur = 2'd3; allowed = 4'b1111; c_arm = 1;
        f = $fopen("screen_player.ppm", "w"); shoot(f);
        c_arm = 0;

        // Phase 2 cutscene (shake) and Phase 2 battle with a pink reverse arrow
        state = `ST_PHASE2; ph2 = 1; p2t = 8'd22; php = 64; bhp = 0; en = 8; c_arm = 0;
        f = $fopen("screen_phase2_shake.ppm", "w"); shoot(f);
        p2t = 8'd125; bhp = 135;
        f = $fopen("screen_phase2_title.ppm", "w"); shoot(f);
        state = `ST_BOSS; bhp = 180; bpm = 8'd140; flash = 1;
        sv = 5'b00111; srev = 5'b00100;
        sd    = {2'd0, 2'd0, 2'd3, 2'd3, 2'd0};  // slot2 drawn on R side (reverse of L)
        sdist = {9'd0, 9'd0, 9'd150, 9'd70, 9'd10};
        f = $fopen("screen_phase2_battle.ppm", "w"); shoot(f);
        sv = 0; srev = 0; flash = 0; ph2 = 0;

        // 4) victory / 5) game over
        state = `ST_WIN;  bhp = 0;
        f = $fopen("screen_win.ppm", "w");    shoot(f);
        state = `ST_LOSE; php = 0;
        f = $fopen("screen_lose.ppm", "w");   shoot(f);

        $display("tb_screens: 8 screens written (screen_*.ppm)");
        $finish;
    end
endmodule
