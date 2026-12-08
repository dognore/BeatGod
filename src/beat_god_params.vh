// =============================================================
// BEAT GOD - shared game parameters (single source of truth)
// CPE222 Group 17 - Nexys A7-100T
// Change numbers HERE, not inside modules.
// =============================================================
`ifndef BEAT_GOD_PARAMS_VH
`define BEAT_GOD_PARAMS_VH

// ---------- Clock ----------
`define CLK_HZ            100_000_000

// ---------- Button bit order (btn vectors are [4:0]) ----------
`define BTN_U 0
`define BTN_D 1
`define BTN_L 2
`define BTN_R 3
`define BTN_C 4

// ---------- Game FSM states ----------
`define ST_MENU     3'd0
`define ST_BOSS     3'd1   // Boss Turn (rhythm defense)
`define ST_CHECK_P  3'd2   // 1-cycle: is player dead?
`define ST_PLAYER   3'd3   // Player Turn (skill select)
`define ST_CHECK_B  3'd4   // 1-cycle: is boss dead?
`define ST_WIN      3'd5
`define ST_LOSE     3'd6
`define ST_PHASE2   3'd7   // Phase 2 transformation cutscene

// ---------- Rhythm (SW4 = 0 Normal, 1 Hard) ----------
// Tempo levels 0..7 = 90 100 110 120 130 140 155 170 BPM (boss_attack_mgr).
// Each Boss Turn goes up one level; boss below half HP = +1 (enraged).
`define TEMPO_START_NORMAL 0    // 90 BPM
`define TEMPO_START_HARD   3    // 120 BPM
`define BPM_NORMAL        100   // only used by beat_gen / tb_foundation
`define BPM_HARD          140
`define SEQ_LEN_NORMAL    6     // arrows per Boss Turn
`define SEQ_LEN_HARD      10

// Judgment windows, +/- around the beat (milliseconds) - used in M3
`define PERFECT_MS        50
`define GOOD_MS           120

// ---------- HP / Energy (starting values - tune by playtesting) ----------
`define PLAYER_HP_MAX     100   // HUD bar: 1 px per HP
`define BOSS_HP_MAX       200   // renderer draws 1 px per HP (bar = 200 px)
`define ENERGY_MAX        10    // HUD bar: one 10 px block per Energy
`define ENERGY_PERFECT    2
`define ENERGY_GOOD       1
`define MISS_DMG_NORMAL   8
`define MISS_DMG_HARD     12

// ---------- Phase 2 (boss revives once) ----------
`define P2_TEMPO_BOOST    2     // +2 tempo levels in Phase 2
`define P2_EXTRA_ARROWS   2     // +2 arrows per Boss Turn in Phase 2
`define P2_REFILL_STEP    3     // boss HP added per cutscene tick while refilling
// cutscene = 160 ticks of FLASH_CYCLES/4 (= 4 s on the board):
//   0-39 flash + shake, 40-79 flicker between forms, 80-159 PHASE 2 + HP refill

// ---------- Sound (0..255, 255 = full volume) ----------
`define BEEP_VOL_HIT      128   // PERFECT/GOOD and menu moves
`define BEEP_VOL_BEAT     40    // metronome beat and rejected skill (quiet)

// ---------- Arrows ----------
`define LEAD_HALFBEATS    4     // an arrow flies 4 half-beats (2 beats) before it hits
`define COMBO_MAX         99

// ---------- Skills: "Undertale feel" set, Pokemon-style 2x2 menu ----------
//   [0] STRIKE    [1] COUNTER STANCE      U/D = row, L/R = column
//   [2] GUARD     [3] ULTIMATE            BTNC = use
`define SK_STRIKE_DMG     10    // 0 Energy - always usable (no soft-lock)
`define SK_COUNTER_COST   3     // next Boss Turn: every Perfect hits boss
`define SK_COUNTER_DMG    6
`define SK_GUARD_COST     2     // next Boss Turn: Miss damage halved
`define SK_ULT_MIN        6     // spends ALL Energy, needs at least 6
`define SK_ULT_PER_E      4     // damage per Energy spent (10 E = 40 max)

`endif
