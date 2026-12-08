`timescale 1ns/1ps
// =============================================================
// tb_foundation - self-checking tests for the M2 modules
// Run in Vivado: set as simulation top, then "run all" (~17 ms sim time).
// Expected console: four PASS lines.
// =============================================================
module tb_foundation;
    reg clk = 0;
    always #5 clk = ~clk;                // 100 MHz
    reg rst = 1;

    // ---------- pixel enable ----------
    reg [1:0] pc = 0;
    always @(posedge clk) pc <= pc + 1'b1;
    wire pix_en = (pc == 2'd3);

    // ---------- DUT: vga_sync ----------
    wire hs, vs, von, vbt;
    wire [9:0] x, y;
    vga_sync u_vga (.clk(clk), .rst(rst), .pix_en(pix_en),
                    .hsync(hs), .vsync(vs), .video_on(von),
                    .x(x), .y(y), .vblank_tick(vbt));

    // ---------- DUT: button_ctrl (short lockout for sim) ----------
    reg  [4:0] raw = 0;
    wire [4:0] lvl, prs;
    button_ctrl #(.N(5), .LOCKOUT_CYCLES(20)) u_btn (
        .clk(clk), .rst(rst), .btn_raw(raw), .btn_level(lvl), .btn_press(prs));

    // ---------- DUT: beat_gen (scaled: 1 kHz "clock", 60/120 BPM) ----------
    reg run = 0;
    wire beat;
    wire [25:0] phase, period;
    beat_gen #(.CLK_HZ(1000), .BPM_NORMAL(60), .BPM_HARD(120)) u_beat (
        .clk(clk), .rst(rst), .run(run), .hard(1'b0),
        .beat_tick(beat), .phase(phase), .period(period));

    // ---------- monitors ----------
    integer press_count = 0, hs_falls = 0, vs_lines = 0, vbt_count = 0;
    integer beat_count = 0, last_beat = 0, beat_gap = 0, cyc = 0;
    reg hs_d = 1;
    always @(posedge clk) begin
        cyc  <= cyc + 1;
        hs_d <= hs;
        if (prs[0]) press_count = press_count + 1;
        if (hs_d && !hs) begin
            hs_falls = hs_falls + 1;
            if (!vs) vs_lines = vs_lines + 1;
        end
        if (vbt) vbt_count = vbt_count + 1;
        if (beat) begin
            beat_count = beat_count + 1;
            beat_gap   = cyc - last_beat;
            last_beat  = cyc;
        end
    end

    initial begin
        repeat (4) @(posedge clk);
        rst = 0;

        // ---- Test 1: bouncy press + bouncy release on BTNU = exactly 1 press ----
        repeat (3) begin raw[0] = 1; #30; raw[0] = 0; #20; end
        raw[0] = 1; #2000;
        repeat (3) begin raw[0] = 0; #30; raw[0] = 1; #20; end
        raw[0] = 0; #2000;
        if (press_count == 1) $display("PASS debounce: 1 press counted");
        else                  $display("FAIL debounce: %0d presses", press_count);

        // ---- Test 2: beat period (expect 960 cycles at 1 kHz / 60 BPM) ----
        run = 1;
        #(960 * 10 * 3 + 5000);             // ~3.5 beats
        run = 0;
        if (beat_count >= 3 && beat_gap == 960) $display("PASS beat_gen: period 960 cycles");
        else $display("FAIL beat_gen: count=%0d gap=%0d", beat_count, beat_gap);

        // ---- Tests 3+4: one full VGA frame = 800*525 pixels * 4 clocks ----
        hs_falls = 0; vs_lines = 0; vbt_count = 0;
        #(800 * 525 * 4 * 10);
        if (hs_falls == 525) $display("PASS vga: 525 lines per frame");
        else                 $display("FAIL vga: %0d lines", hs_falls);
        if (vs_lines == 2 && vbt_count == 1) $display("PASS vga: vsync 2 lines, 1 vblank tick");
        else $display("FAIL vga: vsync lines=%0d vblank ticks=%0d", vs_lines, vbt_count);

        $finish;
    end
endmodule
