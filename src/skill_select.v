`timescale 1ns/1ps
// =============================================================
// skill_select - Pokemon-style 2x2 move menu (Player Turn)
//
//      +-------------+----------------+
//      | 0 STRIKE    | 1 COUNTER      |   BTNU / BTND = choose row
//      +-------------+----------------+   BTNL / BTNR = choose column
//      | 2 GUARD     | 3 ULTIMATE     |   BTNC        = use skill
//      +-------------+----------------+
//
// cursor = {row, col}. Confirming a skill you can't afford does nothing
// except pulse `rejected` (top plays a low beep).
// Strike costs 0 Energy, so allowed[0] is always 1 -> no soft-lock.
// =============================================================
module skill_select (
    input  wire       clk,
    input  wire       rst,
    input  wire       active,          // high while state == PLAYER
    input  wire       turn_start,      // pulse: cursor back to STRIKE
    input  wire [3:0] dir_press,       // {R,L,D,U} press pulses
    input  wire       confirm_press,   // BTNC press pulse
    input  wire [3:0] allowed,         // allowed[i] = can afford skill i
    output reg  [1:0] cursor,          // {row, col}
    output reg        skill_done,      // pulse
    output reg  [1:0] skill_id,        // valid when skill_done = 1
    output reg        rejected         // pulse: tried an unaffordable skill
);
    always @(posedge clk) begin
        skill_done <= 1'b0;
        rejected   <= 1'b0;
        if (rst || turn_start) begin
            cursor   <= 2'd0;
            skill_id <= 2'd0;
        end else if (active) begin
            if      (dir_press[0]) cursor <= {1'b0, cursor[0]};   // U: top row
            else if (dir_press[1]) cursor <= {1'b1, cursor[0]};   // D: bottom row
            else if (dir_press[2]) cursor <= {cursor[1], 1'b0};   // L: left col
            else if (dir_press[3]) cursor <= {cursor[1], 1'b1};   // R: right col
            else if (confirm_press) begin
                if (allowed[cursor]) begin
                    skill_done <= 1'b1;
                    skill_id   <= cursor;
                end else begin
                    rejected <= 1'b1;
                end
            end
        end
    end
endmodule
