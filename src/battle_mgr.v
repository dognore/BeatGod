`timescale 1ns/1ps
`include "beat_god_params.vh"
// =============================================================
// battle_mgr - HP, Energy, Combo and skill effects
//
// Boss Turn events (from boss_attack_mgr):
//   perfect : Combo+1, Energy+ENERGY_PERFECT, (Counter Stance: boss -6)
//   good    : Combo+1, Energy+ENERGY_GOOD
//   miss    : Combo=0, player -MISS_DMG (Guard: halved)
//
// Skills (Undertale-feel set), id = menu position:
//   0 STRIKE          0 E   boss -10
//   1 COUNTER STANCE  3 E   next Boss Turn: each Perfect also hits boss -6
//   2 GUARD           2 E   next Boss Turn: Miss damage halved
//   3 ULTIMATE        all E (needs >= 6)  boss -4 per Energy spent (max 40)
//
// Counter/Guard are "armed" in the Player Turn and become "active" for
// exactly the next Boss Turn.
// =============================================================
module battle_mgr (
    input  wire       clk,
    input  wire       rst,
    input  wire       new_battle,        // pulse: reset everything
    input  wire       boss_turn_start,   // pulse: armed effects -> active
    input  wire       player_turn_start, // pulse: active effects end
    input  wire       hard,
    input  wire       perfect,
    input  wire       good,
    input  wire       miss,
    input  wire       skill_done,
    input  wire [1:0] skill_id,
    input  wire       p2_refill,         // pulse: Phase 2 cutscene refills boss HP
    output reg  [7:0] player_hp,
    output reg  [8:0] boss_hp,
    output reg  [4:0] energy,
    output reg  [6:0] combo,
    output reg        counter_on,        // active this Boss Turn
    output reg        guard_on,
    output reg        counter_armed,     // chosen, waiting for next Boss Turn
    output reg        guard_armed,
    output wire [3:0] allowed            // which skills can be used now
);
    wire [7:0] miss_dmg = hard ? `MISS_DMG_HARD : `MISS_DMG_NORMAL;
    wire [7:0] dmg_in   = guard_on ? (miss_dmg >> 1) : miss_dmg;
    wire [8:0] ult_dmg  = energy * `SK_ULT_PER_E;               // 10 E * 4 = 40

    assign allowed = { energy >= `SK_ULT_MIN,        // [3] Ultimate
                       energy >= `SK_GUARD_COST,     // [2] Guard
                       energy >= `SK_COUNTER_COST,   // [1] Counter Stance
                       1'b1 };                       // [0] Strike: always

    // saturating helpers
    function [8:0] sub9(input [8:0] a, input [8:0] b);
        sub9 = (a > b) ? a - b : 9'd0;
    endfunction
    function [4:0] add_en(input [4:0] a, input [4:0] b);
        add_en = (a + b > `ENERGY_MAX) ? `ENERGY_MAX : a + b;
    endfunction

    always @(posedge clk) begin
        if (rst || new_battle) begin
            player_hp     <= `PLAYER_HP_MAX;
            boss_hp       <= `BOSS_HP_MAX;
            energy        <= 0;
            combo         <= 0;
            counter_on    <= 1'b0;
            guard_on      <= 1'b0;
            counter_armed <= 1'b0;
            guard_armed   <= 1'b0;
        end else begin
            if (boss_turn_start) begin
                counter_on    <= counter_armed;
                guard_on      <= guard_armed;
                counter_armed <= 1'b0;
                guard_armed   <= 1'b0;
            end
            if (player_turn_start) begin
                counter_on <= 1'b0;
                guard_on   <= 1'b0;
            end

            // ---- Boss Turn judgments (only one fires per clock) ----
            if (perfect) begin
                energy <= add_en(energy, `ENERGY_PERFECT);
                if (combo < `COMBO_MAX) combo <= combo + 1'b1;
                if (counter_on) boss_hp <= sub9(boss_hp, `SK_COUNTER_DMG);
            end else if (good) begin
                energy <= add_en(energy, `ENERGY_GOOD);
                if (combo < `COMBO_MAX) combo <= combo + 1'b1;
            end else if (miss) begin
                combo     <= 0;
                player_hp <= (player_hp > dmg_in) ? player_hp - dmg_in : 8'd0;
            end

            // ---- Phase 2 cutscene: boss HP bar fills back up ----
            if (p2_refill)
                boss_hp <= (boss_hp + `P2_REFILL_STEP > `BOSS_HP_MAX) ? `BOSS_HP_MAX
                                                                      : boss_hp + `P2_REFILL_STEP;

            // ---- Player Turn skill (skill_select only confirms allowed ones) ----
            if (skill_done) begin
                case (skill_id)
                    2'd0: boss_hp <= sub9(boss_hp, `SK_STRIKE_DMG);
                    2'd1: begin
                        energy        <= energy - `SK_COUNTER_COST;
                        counter_armed <= 1'b1;
                    end
                    2'd2: begin
                        energy      <= energy - `SK_GUARD_COST;
                        guard_armed <= 1'b1;
                    end
                    default: begin
                        boss_hp <= sub9(boss_hp, ult_dmg);
                        energy  <= 0;
                    end
                endcase
            end
        end
    end
endmodule
