`timescale 1ns/1ps
// =============================================================
// seg7_debug - shows game numbers on the 8-digit 7-segment display
// so the game can be tested WITHOUT a VGA monitor.
//
//   digits 7..5 = Player HP   (decimal point after = separator)
//   digits 4..2 = Boss HP     (decimal point after = separator)
//   digits 1..0 = Energy
//   e.g.  "100.200.00"
//
// Segments and anodes are active-low on the Nexys A7.
// seg[6:0] = {CG, CF, CE, CD, CC, CB, CA}
// =============================================================
module seg7_debug (
    input  wire       clk,
    input  wire       rst,
    input  wire [7:0] player_hp,    // 0..255
    input  wire [8:0] boss_hp,      // 0..511 (shows 3 digits)
    input  wire [4:0] energy,       // 0..31
    output reg  [6:0] seg,
    output reg        dp,
    output reg  [7:0] an
);
    // ~763 Hz digit step -> each digit refreshes ~95 Hz (no flicker)
    reg [16:0] refresh = 0;
    always @(posedge clk) refresh <= rst ? 17'd0 : refresh + 1'b1;
    wire [2:0] digit = refresh[16:14];

    // constant-divisor division is fine for these small widths
    wire [3:0] p2 = player_hp / 100,  p1 = (player_hp / 10) % 10, p0 = player_hp % 10;
    wire [3:0] b2 = boss_hp   / 100,  b1 = (boss_hp   / 10) % 10, b0 = boss_hp   % 10;
    wire [3:0] e1 = energy    / 10,   e0 = energy % 10;

    reg [3:0] val;
    always @* begin
        case (digit)
            3'd7: val = p2;  3'd6: val = p1;  3'd5: val = p0;
            3'd4: val = b2;  3'd3: val = b1;  3'd2: val = b0;
            3'd1: val = e1;  default: val = e0;
        endcase
    end

    always @(posedge clk) begin
        an  <= ~(8'b1 << digit);
        dp  <= ~((digit == 3'd5) || (digit == 3'd2));   // separators
        case (val)                  //  gfedcba
            4'd0: seg <= 7'b1000000;
            4'd1: seg <= 7'b1111001;
            4'd2: seg <= 7'b0100100;
            4'd3: seg <= 7'b0110000;
            4'd4: seg <= 7'b0011001;
            4'd5: seg <= 7'b0010010;
            4'd6: seg <= 7'b0000010;
            4'd7: seg <= 7'b1111000;
            4'd8: seg <= 7'b0000000;
            4'd9: seg <= 7'b0010000;
            default: seg <= 7'b1111111;
        endcase
    end
endmodule
