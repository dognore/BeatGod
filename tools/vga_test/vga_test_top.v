`timescale 1ns/1ps
// =============================================================
// vga_test_top - converter/monitor compatibility test (BEAT GOD helper)
//
// One bitstream, three video modes picked with switches:
//   SW1 SW0
//    0   0   640x480 @ 60 Hz, pixel clock 25.157 MHz (near-standard 25.175)
//    0   1   640x480 @ 60 Hz, pixel clock 25.000 MHz (what BEAT GOD uses now)
//    1   x   800x600 @ 60 Hz, pixel clock 40.000 MHz
// Shows 8 colour bars with a 1-px white border.
// LED0 = clock generator locked, LED1/LED2 = SW0/SW1.
// After flipping a switch, give the converter ~3 s to re-detect.
// =============================================================
module vga_test_top (
    input  wire       CLK100MHZ,
    input  wire [1:0] SW,
    output reg  [3:0] VGA_R, VGA_G, VGA_B,
    output reg        VGA_HS, VGA_VS,
    output wire [2:0] LED
);
    // ---------------- clocks: one MMCM, VCO = 1000 MHz ----------------
    wire fb, c0, c1, c2, locked;
    MMCME2_BASE #(
        .CLKIN1_PERIOD(10.0),
        .DIVCLK_DIVIDE(1),
        .CLKFBOUT_MULT_F(10.0),      // VCO 1000 MHz
        .CLKOUT0_DIVIDE_F(39.75),    // 25.157 MHz
        .CLKOUT1_DIVIDE(25),         // 40.000 MHz
        .CLKOUT2_DIVIDE(40)          // 25.000 MHz
    ) u_mmcm (
        .CLKIN1(CLK100MHZ), .CLKFBIN(fb), .CLKFBOUT(fb),
        .CLKOUT0(c0), .CLKOUT1(c1), .CLKOUT2(c2),
        .CLKOUT0B(), .CLKOUT1B(), .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(),
        .CLKOUT4(), .CLKOUT5(), .CLKOUT6(), .CLKFBOUTB(),
        .LOCKED(locked), .PWRDWN(1'b0), .RST(1'b0)
    );

    wire clk480, pclk;
    BUFGMUX_CTRL u_mux0 (.I0(c0), .I1(c2), .S(SW[0]), .O(clk480));
    BUFGMUX_CTRL u_mux1 (.I0(clk480), .I1(c1), .S(SW[1]), .O(pclk));

    assign LED = {SW[1], SW[0], locked};

    // ---------------- mode, synchronized into the pixel clock ----------------
    reg [1:0] m0 = 0, m1 = 0;
    always @(posedge pclk) begin m0 <= {SW[1], locked}; m1 <= m0; end
    wire svga = m1[1];
    wire run  = m1[0];

    wire [10:0] H_VIS = svga ? 11'd800  : 11'd640;
    wire [10:0] H_SS  = svga ? 11'd840  : 11'd656;    // sync start
    wire [10:0] H_SE  = svga ? 11'd968  : 11'd752;    // sync end
    wire [10:0] H_TOT = svga ? 11'd1056 : 11'd800;
    wire [10:0] V_VIS = svga ? 11'd600  : 11'd480;
    wire [10:0] V_SS  = svga ? 11'd601  : 11'd490;
    wire [10:0] V_SE  = svga ? 11'd605  : 11'd492;
    wire [10:0] V_TOT = svga ? 11'd628  : 11'd525;
    wire [6:0]  BAR_W = svga ? 7'd100   : 7'd80;      // 8 bars across
    wire        POL   = svga;                          // 1 = positive syncs (800x600)

    reg [10:0] hc = 0, vc = 0;
    reg [6:0]  bc = 0;
    reg [2:0]  bar = 0;
    reg        prev_svga = 0;

    always @(posedge pclk) begin
        prev_svga <= svga;
        if (!run || svga != prev_svga) begin
            hc <= 0; vc <= 0; bc <= 0; bar <= 0;
        end else begin
            if (hc == H_TOT - 1) begin
                hc <= 0; bc <= 0; bar <= 0;
                vc <= (vc == V_TOT - 1) ? 11'd0 : vc + 1'b1;
            end else begin
                hc <= hc + 1'b1;
                if (bc == BAR_W - 1) begin bc <= 0; bar <= bar + 1'b1; end
                else bc <= bc + 1'b1;
            end
        end
    end

    wire vis    = (hc < H_VIS) && (vc < V_VIS);
    wire border = (hc == 0) || (hc == H_VIS - 1) || (vc == 0) || (vc == V_VIS - 1);
    reg [11:0] col;
    always @* begin
        case (bar)
            3'd0: col = 12'hFFF;  // white
            3'd1: col = 12'hFF0;  // yellow
            3'd2: col = 12'h0FF;  // cyan
            3'd3: col = 12'h0F0;  // green
            3'd4: col = 12'hF0F;  // magenta
            3'd5: col = 12'hF00;  // red
            3'd6: col = 12'h00F;  // blue
            default: col = 12'h444;  // grey
        endcase
        if (border) col = 12'hFFF;
        if (!vis)   col = 12'h000;
    end

    always @(posedge pclk) begin
        {VGA_R, VGA_G, VGA_B} <= col;
        VGA_HS <= ((hc >= H_SS) && (hc < H_SE)) ? POL : ~POL;
        VGA_VS <= ((vc >= V_SS) && (vc < V_SE)) ? POL : ~POL;
    end
endmodule
