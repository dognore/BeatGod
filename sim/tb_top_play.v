`timescale 1ns/1ps
`include "beat_god_params.vh"
// =============================================================
// tb_top_play - plays a whole battle on the REAL top module
// - Game time sped up (TIMING_HZ) so the run takes minutes, not hours.
// - Auto-player watches the next arrow and presses its lane on the beat.
//   Every 4th arrow is pressed a little late (GOOD), every 7th in the
//   wrong lane (MISS) so all three judgments get exercised.
// - Player Turn: COUNTER first, ULTIMATE when Energy >= 6, GUARD once,
//   otherwise STRIKE - navigating the 2x2 menu with U/D/L/R + C.
// - Logs judgments, state changes, HP/Energy/Combo; saves 4 frames:
//   play_menu / play_boss / play_player / play_end .ppm
// Expected last line: "PASS: reached VICTORY ..."
// =============================================================
module tb_top_play;
    localparam TIMING   = 1_200_000;                    // -> beat = 720k cycles
    localparam W_GOOD   = (TIMING / 1000) * `GOOD_MS;   // 144k cycles
    localparam GOOD_DLY = (W_GOOD * 2) / 3;             // lands in GOOD, not PERFECT

    reg clk = 0;
    always #5 clk = ~clk;

    reg rstn = 0;
    reg [4:0] btn = 0;                                  // {C,R,L,D,U}
    reg sw4 = 0;

    wire [3:0] vr, vg, vb;
    wire hs, vs, pwm, sd, dp;
    wire [15:0] led;
    wire [6:0]  seg;
    wire [7:0]  an;

    beat_god_top #(
        .TIMING_HZ(TIMING), .LOCKOUT_CYCLES(100), .FLASH_CYCLES(100_000)
    ) dut (
        .CLK100MHZ(clk), .CPU_RESETN(rstn),
        .BTNU(btn[0]), .BTND(btn[1]), .BTNL(btn[2]), .BTNR(btn[3]), .BTNC(btn[4]),
        .SW4(sw4),
        .VGA_R(vr), .VGA_G(vg), .VGA_B(vb), .VGA_HS(hs), .VGA_VS(vs),
        .AUD_PWM(pwm), .AUD_SD(sd), .LED(led), .SEG(seg), .DP(dp), .AN(an)
    );

    // ---------------- logging ----------------
    function [8*8-1:0] sname(input [2:0] s);
        case (s)
            `ST_MENU:    sname = "MENU";
            `ST_BOSS:    sname = "BOSS";
            `ST_CHECK_P: sname = "CHECK_P";
            `ST_PLAYER:  sname = "PLAYER";
            `ST_CHECK_B: sname = "CHECK_B";
            `ST_WIN:     sname = "VICTORY";
            `ST_LOSE:    sname = "GAMEOVER";
            `ST_PHASE2:  sname = "PHASE2";
            default:     sname = "???";
        endcase
    endfunction

    integer n_perf = 0, n_good = 0, n_miss = 0;
    reg saw_phase2 = 0;
    // HP must never sit at 0 during a Boss Turn for more than a few clocks
    integer zero_hp_clocks = 0;
    always @(posedge clk)
        if (dut.state == `ST_BOSS && dut.player_hp == 0) begin
            zero_hp_clocks = zero_hp_clocks + 1;
            if (zero_hp_clocks == 10) $display("FAIL: player at 0 HP but still in Boss Turn");
        end else zero_hp_clocks = 0;
    always @(posedge clk) if (dut.state == `ST_PHASE2) saw_phase2 <= 1'b1;
    reg [2:0] last_state = `ST_MENU;
    always @(posedge clk) begin
        if (dut.state !== last_state) begin
            $display("[%8.3f ms] %0s -> %0s | Player HP=%0d  Boss HP=%0d  Energy=%0d  Combo=%0d",
                     $realtime / 1e6, sname(last_state), sname(dut.state),
                     dut.player_hp, dut.boss_hp, dut.energy, dut.combo);
            last_state <= dut.state;
        end
        if (dut.perfect) begin n_perf = n_perf + 1; $display("      PERFECT"); end
        if (dut.good)    begin n_good = n_good + 1; $display("      GOOD"); end
        if (dut.miss)    begin n_miss = n_miss + 1; $display("      MISS"); end
        if (dut.skill_done)
            $display("      skill %0d used (0 Strike, 1 Counter, 2 Guard, 3 Ultimate)",
                     dut.skill_id);
    end

    // ---------------- helpers ----------------
    task push(input integer b, input integer hold, input integer gap);
        begin
            btn[b] = 1'b1;
            repeat (hold) @(posedge clk);
            btn[b] = 1'b0;
            repeat (gap) @(posedge clk);
        end
    endtask

    // mode 0 = on the beat (PERFECT), 1 = late (GOOD), 2 = wrong lane (MISS)
    task play_arrow(input integer mode);
        reg [1:0] d;
        begin
            wait (dut.u_boss.late_zone || dut.state != `ST_BOSS);
            if (dut.state == `ST_BOSS) begin
                d = dut.u_boss.cur_dir;
                if (mode == 1) repeat (GOOD_DLY) @(posedge clk);
                if (mode == 2) d = d + 2'd1;
                push(d, 2000, 200);
            end
        end
    endtask

    task play_boss_turn;
        integer n;
        begin
            n = 0;
            while (dut.state == `ST_BOSS) begin
                play_arrow((n % 7 == 6) ? 2 : (n % 4 == 3) ? 1 : 0);
                n = n + 1;
            end
        end
    endtask

    // move the 2x2 cursor to skill k (0..3) and confirm
    task choose(input integer k);
        begin
            push((k >= 2) ? `BTN_D : `BTN_U, 2000, 2000);
            push((k % 2) ? `BTN_R : `BTN_L, 2000, 2000);
            push(`BTN_C, 2000, 2000);
        end
    endtask

    // grab one full visible frame from the renderer output
    task capture(input integer fd);
        integer cnt;
        begin
            $fwrite(fd, "P3\n640 480\n15\n");
            @(negedge clk);
            while (!(dut.pix_en && dut.px == 0 && dut.py == 0)) @(negedge clk);
            cnt = 0;
            while (cnt < 640 * 480) begin
                if (dut.pix_en && dut.video_on) begin
                    $fwrite(fd, "%0d %0d %0d\n", dut.rgb[11:8], dut.rgb[7:4], dut.rgb[3:0]);
                    cnt = cnt + 1;
                end
                @(negedge clk);
            end
            $fclose(fd);
        end
    endtask

    // ---------------- script ----------------
    integer f, rounds, pick;
    reg used_counter, used_guard;

    initial begin
        rounds = 0; used_counter = 0; used_guard = 0;
        repeat (20) @(posedge clk);
        rstn = 1;
        repeat (100) @(posedge clk);

        f = $fopen("play_menu.ppm", "w");  capture(f);
        $display("saved play_menu.ppm");

        push(`BTN_C, 2000, 1000);                       // start
        wait (dut.state == `ST_BOSS);

        // first Boss Turn: play it AND take a screenshot in parallel
        repeat (720_000) @(posedge clk);                // let arrows fly in
        fork
            begin
                f = $fopen("play_boss.ppm", "w");  capture(f);
                $display("saved play_boss.ppm");
            end
            play_boss_turn;
        join

        while (dut.state != `ST_WIN && dut.state != `ST_LOSE && rounds < 40) begin
            if (dut.state == `ST_BOSS) begin
                play_boss_turn;
            end else if (dut.state == `ST_PLAYER) begin
                if (!used_counter && dut.energy >= `SK_COUNTER_COST) begin
                    pick = 1; used_counter = 1;
                end else if (dut.energy >= `SK_ULT_MIN) begin
                    pick = 3;
                end else if (!used_guard && dut.energy >= `SK_GUARD_COST) begin
                    pick = 2; used_guard = 1;
                end else begin
                    pick = 0;
                end
                if (rounds == 0) begin                  // screenshot the menu once
                    push((pick >= 2) ? `BTN_D : `BTN_U, 2000, 2000);
                    push((pick % 2) ? `BTN_R : `BTN_L, 2000, 2000);
                    f = $fopen("play_player.ppm", "w");  capture(f);
                    $display("saved play_player.ppm");
                    push(`BTN_C, 2000, 2000);
                end else begin
                    choose(pick);
                end
                rounds = rounds + 1;
                wait (dut.state != `ST_PLAYER);
            end else begin
                @(posedge clk);
            end
        end

        f = $fopen("play_end.ppm", "w");  capture(f);
        $display("saved play_end.ppm");
        $display("Judgments: %0d PERFECT, %0d GOOD, %0d MISS", n_perf, n_good, n_miss);

        if (dut.state == `ST_WIN && saw_phase2 && n_perf > 0 && n_good > 0 && n_miss > 0)
            $display("PASS: beat Phase 1 + Phase 2, VICTORY after %0d player turns (Player HP=%0d)",
                     rounds, dut.player_hp);
        else
            $display("FAIL: ended in %0s after %0d turns", sname(dut.state), rounds);
        $finish;
    end

    // watchdog
    initial begin
        #(4_000_000_000);
        $display("FAIL: timeout");
        $finish;
    end
endmodule
