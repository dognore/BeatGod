`timescale 1ns/1ps
`include "beat_god_params.vh"
// =============================================================
// game_fsm - battle phase controller
//
//  MENU --BTNC--> BOSS --boss_done / player 0 HP--> CHECK_P --alive--> PLAYER
//                  BOSS --boss 0 HP (Counter Stance)--> CHECK_B
//                  ^                     |dead              |skill_done
//                  |                     v                  v
//                  +------alive------- LOSE   <------- CHECK_B
//                  |                                    | boss dead
//                  |                 first time (phase 1) | second time (phase 2)
//                  +----p2_done---- PHASE2 <------------+ ------------> WIN
//
//  WIN / LOSE --BTNC--> MENU
//
// PHASE2 = the transformation cutscene; `phase2` stays 1 for the rest
// of the battle. CHECK states wait one clock so HP has finished updating.
// =============================================================
module game_fsm (
    input  wire       clk,
    input  wire       rst,
    input  wire       start_press,       // BTNC pulse
    input  wire       boss_done,         // pulse: boss attack sequence over
    input  wire       skill_done,        // pulse: player's skill resolved
    input  wire       player_dead,       // level: player HP == 0
    input  wire       boss_dead,         // level: boss HP == 0
    input  wire       p2_done,           // pulse: Phase 2 cutscene finished
    output reg  [2:0] state,
    output reg        phase2,            // 1 = second phase of the battle
    output wire       new_battle,        // pulse: reset HP/Energy/Combo
    output wire       boss_turn_start,   // pulse on entering BOSS
    output wire       player_turn_start, // pulse on entering PLAYER
    output wire       phase2_start       // pulse on entering PHASE2
);
    reg [2:0] prev;

    always @(posedge clk) begin
        if (rst) begin
            state  <= `ST_MENU;
            prev   <= `ST_MENU;
            phase2 <= 1'b0;
        end else begin
            prev <= state;
            case (state)
                `ST_MENU: begin
                    phase2 <= 1'b0;
                    if (start_press) state <= `ST_BOSS;
                end
                // End the Boss Turn the moment someone hits 0 HP (not after the
                // last arrow). Skip the entry clock: HP is still being reset then.
                `ST_BOSS: begin
                    if (prev == `ST_BOSS && player_dead)    state <= `ST_CHECK_P;  // -> LOSE
                    else if (prev == `ST_BOSS && boss_dead) state <= `ST_CHECK_B;  // Counter kill
                    else if (boss_done)                     state <= `ST_CHECK_P;
                end
                `ST_CHECK_P: state <= player_dead ? `ST_LOSE : `ST_PLAYER;
                `ST_PLAYER:  if (skill_done)  state <= `ST_CHECK_B;
                `ST_CHECK_B: begin
                    if (!boss_dead)  state <= `ST_BOSS;
                    else if (phase2) state <= `ST_WIN;
                    else begin
                        state  <= `ST_PHASE2;
                        phase2 <= 1'b1;
                    end
                end
                `ST_PHASE2:  if (p2_done) state <= `ST_BOSS;
                `ST_WIN,
                `ST_LOSE:    if (start_press) state <= `ST_MENU;
                default:     state <= `ST_MENU;
            endcase
        end
    end

    assign new_battle        = (state == `ST_BOSS)   && (prev == `ST_MENU);
    assign boss_turn_start   = (state == `ST_BOSS)   && (prev != `ST_BOSS);
    assign player_turn_start = (state == `ST_PLAYER) && (prev != `ST_PLAYER);
    assign phase2_start      = (state == `ST_PHASE2) && (prev != `ST_PHASE2);
endmodule
