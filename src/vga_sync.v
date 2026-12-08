`timescale 1ns/1ps
// =============================================================
// vga_sync - 640x480 @ 60 Hz timing
// Runs on the 100 MHz clock with a 25 MHz pixel ENABLE (no derived clock).
// Outputs are combinational from the counters; the top module registers
// RGB + HS + VS together on pix_en so everything stays aligned.
// =============================================================
module vga_sync (
    input  wire       clk,          // 100 MHz
    input  wire       rst,          // active-high, synchronous
    input  wire       pix_en,       // 1 clk in every 4 (25 MHz)
    output wire       hsync,        // active-low
    output wire       vsync,        // active-low
    output wire       video_on,     // inside the 640x480 visible area
    output wire [9:0] x,            // 0..799
    output wire [9:0] y,            // 0..524
    output wire       vblank_tick   // 1-clk pulse when the visible frame ends
);                                  // -> update game state here (no tearing)
    localparam H_VIS = 640, H_FP = 16, H_SYNC = 96, H_BP = 48;
    localparam V_VIS = 480, V_FP = 10, V_SYNC = 2,  V_BP = 33;
    localparam H_TOT = H_VIS + H_FP + H_SYNC + H_BP;   // 800
    localparam V_TOT = V_VIS + V_FP + V_SYNC + V_BP;   // 525

    reg [9:0] hc = 0, vc = 0;

    always @(posedge clk) begin
        if (rst) begin
            hc <= 0;
            vc <= 0;
        end else if (pix_en) begin
            if (hc == H_TOT - 1) begin
                hc <= 0;
                vc <= (vc == V_TOT - 1) ? 10'd0 : vc + 1'b1;
            end else begin
                hc <= hc + 1'b1;
            end
        end
    end

    assign x        = hc;
    assign y        = vc;
    assign video_on = (hc < H_VIS) && (vc < V_VIS);
    assign hsync    = ~((hc >= H_VIS + H_FP) && (hc < H_VIS + H_FP + H_SYNC));
    assign vsync    = ~((vc >= V_VIS + V_FP) && (vc < V_VIS + V_FP + V_SYNC));
    assign vblank_tick = pix_en && (hc == 0) && (vc == V_VIS);
endmodule
