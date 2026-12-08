`timescale 1ns/1ps
`include "beat_god_params.vh"
// =============================================================
// tb_video - records a gameplay video from the REAL top module
//
// Every frame the VGA path draws is saved (half size, 320x240) to
// video_frames.hex. Then:   python frames2gif.py video_frames.hex
// gives gameplay.gif (and gameplay.mp4 if ffmpeg is installed).
//
// Speed: a beat lasts FPB frames. FPB = 6 -> real speed at 10 fps.
// Cost: each frame = 1.68M clock cycles. A full battle is ~300-400
// frames -> can take 20-60 min. Lower MAX_FRAMES for a quick clip
// (e.g. 60 = the first Boss Turn).
// =============================================================
module tb_video;
    // ---------------- knobs ----------------
    localparam FPB        = 6;                         // video frames per beat
    localparam MAX_FRAMES = 900;   // full fight incl. Phase 2                       // stop recording after this
    localparam FRAME_CYC  = 1_680_000;
    localparam BEAT_CYC   = FPB * FRAME_CYC;
    localparam TIMING     = FPB * 2_800_000;           // 100 BPM -> FPB frames/beat
    localparam W_GOOD     = (TIMING / 1000) * `GOOD_MS;
    localparam GOOD_DLY   = (W_GOOD * 2) / 3;

    reg clk = 0;
    always #5 clk = ~clk;

    reg rstn = 0;
    reg [4:0] btn = 0;                                 // {C,R,L,D,U}
    reg sw4 = 0;

    wire [3:0] vr, vg, vb;
    wire hs, vs, pwm, sd, dp;
    wire [15:0] led;
    wire [6:0]  seg;
    wire [7:0]  an;

    beat_god_top #(
        .TIMING_HZ(TIMING), .LOCKOUT_CYCLES(100),
        .FLASH_CYCLES(BEAT_CYC / 6), .DEBUG(0)
    ) dut (
        .CLK100MHZ(clk), .CPU_RESETN(rstn),
        .BTNU(btn[0]), .BTND(btn[1]), .BTNL(btn[2]), .BTNR(btn[3]), .BTNC(btn[4]),
        .SW4(sw4),
        .VGA_R(vr), .VGA_G(vg), .VGA_B(vb), .VGA_HS(hs), .VGA_VS(vs),
        .AUD_PWM(pwm), .AUD_SD(sd), .LED(led), .SEG(seg), .DP(dp), .AN(an)
    );

    // ---------------- frame recorder ----------------
    integer fd, frames = 0;
    reg recording = 0, started = 0;
    reg [320*12-1:0] row;

    always @(negedge clk) begin
        if (recording && dut.pix_en) begin
            if (!started && dut.px == 0 && dut.py == 0)
                started = 1;
            if (started && dut.video_on && !dut.px[0] && !dut.py[0]) begin
                row[(319 - dut.px[9:1]) * 12 +: 12] = dut.rgb;
                if (dut.px == 638) begin
                    $fwrite(fd, "%h\n", row);
                    if (dut.py == 478) begin
                        frames = frames + 1;
                        if (frames % 10 == 0)
                            $display("  recorded %0d frames (state=%0d, Player HP=%0d, Boss HP=%0d, Energy=%0d)",
                                     frames, dut.state, dut.player_hp, dut.boss_hp, dut.energy);
                        if (frames >= MAX_FRAMES) recording = 0;
                    end
                end
            end
        end
    end

    // ---------------- auto-player (same rules as tb_top_play) ----------------
    task push(input integer b, input integer hold, input integer gap);
        begin
            btn[b] = 1'b1;
            repeat (hold) @(posedge clk);
            btn[b] = 1'b0;
            repeat (gap) @(posedge clk);
        end
    endtask

    task play_arrow(input integer mode);
        reg [1:0] d;
        begin
            wait (dut.u_boss.late_zone || dut.state != `ST_BOSS || !recording);
            if (dut.state == `ST_BOSS && recording) begin
                d = dut.u_boss.cur_dir;
                if (mode == 1) repeat (GOOD_DLY) @(posedge clk);
                if (mode == 2) d = d + 2'd1;
                push(d, BEAT_CYC / 8, 200);             // hold so the target shows filled
            end
        end
    endtask

    task choose(input integer k);
        begin
            push((k >= 2) ? `BTN_D : `BTN_U, 2000, BEAT_CYC / 2);
            push((k % 2) ? `BTN_R : `BTN_L, 2000, BEAT_CYC / 2);
            push(`BTN_C, 2000, 2000);
        end
    endtask

    integer n = 0, pick;
    reg used_counter = 0, used_guard = 0;
    initial begin
        fd = $fopen("video_frames.hex", "w");
        repeat (20) @(posedge clk);
        rstn = 1;
        recording = 1;

        repeat (4 * FRAME_CYC) @(posedge clk);          // a few frames of menu
        push(`BTN_C, 2000, 1000);                       // start

        while (recording && dut.state != `ST_WIN && dut.state != `ST_LOSE) begin
            if (dut.state == `ST_BOSS) begin
                play_arrow((n % 7 == 6) ? 2 : (n % 4 == 3) ? 1 : 0);
                n = n + 1;
            end else if (dut.state == `ST_PLAYER) begin
                repeat (BEAT_CYC / 2) @(posedge clk);  // show the menu
                if (!used_counter && dut.energy >= `SK_COUNTER_COST) begin
                    pick = 1; used_counter = 1;
                end else if (dut.energy >= `SK_ULT_MIN) begin
                    pick = 3;
                end else if (!used_guard && dut.energy >= `SK_GUARD_COST) begin
                    pick = 2; used_guard = 1;
                end else begin
                    pick = 0;
                end
                choose(pick);
                wait (dut.state != `ST_PLAYER);
            end else begin
                @(posedge clk);
            end
        end

        if (recording) repeat (8 * FRAME_CYC) @(posedge clk);   // show end screen
        recording = 0;
        repeat (10) @(posedge clk);
        $fclose(fd);
        $display("tb_video: wrote %0d frames to video_frames.hex", frames);
        $display("Next: python frames2gif.py video_frames.hex");
        $finish;
    end
endmodule
