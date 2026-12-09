# BEAT GOD

**A turn-based rhythm RPG built entirely in Verilog on the Digilent Nexys A7-100T FPGA.**

![Gameplay](preview/gameplay.gif)

Block the Beat God's arrows on the beat, Undertale-style, then strike back with a Pokémon-style skill menu.
There's no CPU and no soft-core: every frame, beat and hit judgment is hardware logic driving a 640×480 VGA display.

> CPE222 Digital Electronics final project. Group 17.

<p align="center">
  <img src="preview/1_title.png" width="45%" alt="Title screen">
  <img src="preview/2_boss_turn.png" width="45%" alt="Boss Turn">
</p>
<p align="center">
  <img src="preview/3_menu_ultimate.png" width="45%" alt="Skill menu">
  <img src="preview/9_phase2_battle.png" width="45%" alt="Phase 2 battle">
</p>

---

## Contents
- [Gameplay](#gameplay)
- [Controls](#controls)
- [Features](#features)
- [Hardware](#hardware)
- [Architecture](#architecture)
- [Repository layout](#repository-layout)
- [Building and running](#building-and-running)
- [Simulation without a monitor](#simulation-without-a-monitor)
- [Customising the game](#customising-the-game)
- [Screens](#screens)
- [Team](#team)

---

## Gameplay

The battle alternates between two turns until someone runs out of HP.

### Boss Turn: rhythm defense
Arrows fly toward your **SOUL** (the heart) from four directions. Press the matching direction as each one reaches its target:

| Timing | Result | Effect |
|---|---|---|
| within ±50 ms | **PERFECT!** | +2 Energy, Combo +1 |
| within ±120 ms | **GOOD** | +1 Energy, Combo +1 |
| wrong lane / too late | **MISS** | −8 HP (−12 on Hard), Combo resets, the SOUL flashes |

Presses outside a timing window are ignored, so there's no penalty for nerves.

- **Tempo rises every turn:** Normal starts at 90 BPM, Hard at 120 BPM, up to 170 BPM.
- **Random rhythm:** arrows come as quick doubles, on-beat, off-beat or after a pause.
- **Enrage:** below half HP the boss speeds up one more step.
- **Your SOUL cracks** as your HP drops, and shatters on Game Over.

### Player Turn: choose a skill
A Pokémon-style 2×2 menu. Each skill shows its Energy cost and what it does.

| Skill | Cost | Effect |
|---|---|---|
| **STRIKE** | free | 10 damage. Always available, so you can never get stuck. |
| **COUNTER STANCE** | 3 EN | Next Boss Turn, every PERFECT also hits the boss for 6 |
| **GUARD** | 2 EN | Next Boss Turn, MISS damage is halved |
| **ULTIMATE** | all EN (min 6) | 4 damage per Energy spent (max 40) |

### Phase 2
The first time the Beat God hits 0 HP, it **transforms**. A 4-second cutscene plays (white flash, shaking, flickering between forms, red pulses), then its HP bar refills. Phase 2 is faster, has more arrows, and adds **pink reverse arrows**: they start on the opposite side and flip to their real lane halfway, and you must block the lane they end up in.

Defeat it again to win.

---

## Controls

| Input | Title screen | Boss Turn | Player Turn | Victory / Game Over |
|---|---|---|---|---|
| **BTNU / BTND / BTNL / BTNR** | – | Block in that direction | Move the menu cursor | – |
| **BTNC** | Start | – | Use the selected skill | Back to the title |
| **SW4** | Normal / Hard | (locked during a battle) | | |
| **CPU RESET** (red) | Restart at any time | | | |

**Hard mode:** starts at 120 BPM, 10 arrows per turn, 12 damage per MISS.

---

## Features

- Pure-Verilog game logic and video, no processor
- **640×480 @ 60 Hz VGA** with Undertale-style pixel graphics
  - 5×7 pixel font (2× and 4× scaled), HP and Energy bars with numbers
  - Sprites: 32×32 boss in two forms, 12×12 SOUL in four damage states, arrows in four directions
  - Beat-synced effects: boss bob, box flash, Phase 2 scanlines
- **Rhythm engine:** half-beat timeline, 8 tempo levels, LFSR-generated lanes, gaps and reverse arrows, per-arrow judgment in clock cycles
- **Low-latency input:** the first edge of a button press is accepted immediately (about 30 ns), then bounces are ignored for 10 ms
- **Audio:** beeps on the beat, on hits and in menus through the on-board mono jack
- **Debug mode:** HP / Boss HP / Energy on the 7-segment display, plus state and button LEDs (`DEBUG = 1`)
- **Self-checking testbenches**, including an auto-player that beats both phases, plus screenshot and gameplay-video capture from simulation

---

## Hardware

| Part | Notes |
|---|---|
| Digilent **Nexys A7-100T** (`xc7a100tcsg324-1`) | 100 MHz clock |
| VGA monitor, **or** a powered VGA→HDMI converter + HDMI monitor | The converter must say **VGA to HDMI** and have USB power |
| Headphones or speaker *(optional)* | On-board mono audio jack |

---

## Architecture

```mermaid
flowchart LR
    BTN[Buttons] --> BC[button_ctrl<br/>sync + debounce]
    BC --> FSM[game_fsm]
    BC --> BAM[boss_attack_mgr<br/>tempo, patterns,<br/>judgment]
    BC --> SS[skill_select<br/>2x2 menu]
    FSM --> BAM
    FSM --> SS
    BAM -- perfect/good/miss --> BM[battle_mgr<br/>HP, Energy, Combo,<br/>skill effects]
    SS -- skill --> BM
    BM -- HP --> FSM
    VS[vga_sync<br/>640x480] --> R[renderer<br/>+ text_overlay]
    BAM -- arrows --> R
    BM --> R
    FSM --> R
    R --> VGA[VGA out]
    BAM -- beat --> BEEP[beep_gen] --> AUD[Audio]
    BM --> SEG[seg7_debug] --> 7SEG[7-segment]
```

**Game states:**

```mermaid
stateDiagram-v2
    [*] --> MENU
    MENU --> BOSS: BTNC
    BOSS --> CHECK_P: all arrows judged
    CHECK_P --> PLAYER: alive
    CHECK_P --> LOSE: HP = 0
    PLAYER --> CHECK_B: skill used
    CHECK_B --> BOSS: boss alive
    CHECK_B --> PHASE2: boss HP = 0 (1st time)
    CHECK_B --> WIN: boss HP = 0 (Phase 2)
    PHASE2 --> BOSS: cutscene done
    WIN --> MENU: BTNC
    LOSE --> MENU: BTNC
```
<p align="center">
  <img src="preview/overall_diagram.png" width="45%" alt="Overall Diagram">
</p>
<p align="center">
  <img src="preview/engine_diagram.png" width="45%" alt="Engine Diagram">
  <img src="preview/top_module_diagram.png" width="45%" alt="Top Module Diagram">
</p>

**Design notes**
- Everything runs on the 100 MHz clock. VGA uses a 25 MHz *pixel enable* instead of a second clock domain, and the colour output gets a 4-cycle multicycle constraint.
- Arrow positions are frozen once per frame at vertical blanking, so arrows never tear.
- Timing math stays cheap: beat fractions are calculated by multiplying by a precomputed reciprocal, not dividing.
- All graphics live in generated ROM functions (`gfx_*.vh`) and are drawn by comparing pixel positions. No frame buffer is needed.

---

## Repository layout

```
src/                     Verilog design
  beat_god_top.v           top level (DEBUG parameter turns test outputs on/off)
  beat_god_params.vh       ALL game numbers: HP, Energy, timing windows, skills, Phase 2
  game_fsm.v               battle state machine (incl. Phase 2)
  boss_attack_mgr.v        tempo levels, random patterns, reverse arrows, judgment
  battle_mgr.v             HP / Energy / Combo / skill effects
  skill_select.v           Pokémon-style 2x2 menu
  renderer.v               sprites, boxes, bars, effects
  text_overlay.v           (generated) all on-screen text
  gfx_font.vh, gfx_sprites.vh, gfx_layout.vh   (generated) font, sprites, geometry
  vga_sync.v  button_ctrl.v  beep_gen.v  seg7_debug.v  beat_gen.v
constr/
  nexys_a7_beat_god.xdc    pin map + timing constraints
sim/
  tb_foundation.v          VGA timing, debounce, beat period checks
  tb_screens.v             renders every screen to images (seconds)
  tb_top_play.v            auto-plays a full battle on the real top module
  tb_video.v               records gameplay frames for a GIF/MP4
  ppm2png.py  frames2gif.py   converters for the simulation output
tools/
  gfx_data.py              EDIT ME: font, sprites, text layout
  gen_gfx.py               regenerates the gfx files + preview images
  preview_render.py        Python mirror of the renderer (for previews)
  vga_test/                stand-alone colour-bar test for monitors/converters
preview/                   screen previews (generated)
```

---

## Building and running

1. **Create the project:** in Vivado (tested with 2024.2), create a new RTL project for part **`xc7a100tcsg324-1`**.
2. **Add sources:** every file in `src/` (`.v` **and** `.vh`), plus `constr/nexys_a7_beat_god.xdc` as constraints. Set **`beat_god_top`** as top.
3. **Generate the bitstream**, then open Hardware Manager → Auto Connect → Program Device.
4. **Connect:** Nexys VGA → monitor (or VGA→HDMI converter → monitor). Set SW4 down for Normal mode.
5. You should see the title screen. Press **BTNC** to start.

For the final demo, set `DEBUG = 0` in `beat_god_top.v` to turn off the 7-segment display and LEDs.

**Display troubleshooting:** if you get "No Signal", build `tools/vga_test/` (colour bars in three video modes, chosen with SW0/SW1) to check the monitor and converter separately from the game. Most "No Signal" problems come from a converter that isn't powered or is set to the wrong input.

---

## Simulation without a monitor

Set a testbench as the simulation top in Vivado and type `run all`. Output files land in `<project>.sim/sim_1/behav/xsim/`.

| Testbench | Time | Output |
|---|---|---|
| `tb_foundation` | seconds | 4 × `PASS` (VGA line/vsync counts, debounce, beat period) |
| `tb_screens` | seconds | `screen_*.ppm`: every screen, including Phase 2 |
| `tb_top_play` | minutes | Log of every judgment and state change, ending in `PASS: beat Phase 1 + Phase 2` |
| `tb_video` | 20–60+ min | `video_frames.hex`: the whole fight frame by frame |

Convert the output (Python 3, standard library only; MP4 needs [ffmpeg](https://ffmpeg.org/) on your PATH):

```bash
python ppm2png.py *.ppm                   # screenshots -> PNG
python frames2gif.py video_frames.hex     # -> gameplay.gif (+ gameplay.mp4)
python frames2gif.py video_frames.hex --scale 3 --fps 10 --out demo
```

The testbenches speed up game time (`TIMING_HZ` parameter) so that a full battle simulates in a reasonable time.

---

## Customising the game

**Balance:** edit `src/beat_god_params.vh`: HP, Energy, timing windows, arrows per turn, skill costs and damage, starting tempo, Phase 2 difficulty, and beep volumes (`BEEP_VOL_BEAT`, `BEEP_VOL_HIT`).

**Graphics and text:** edit `tools/gfx_data.py`. Sprites are ASCII art, and every text line is a row of `(when, row, column, text, colour)`. Then run:

```bash
cd tools
python gen_gfx.py        # rewrites src/gfx_*.vh, src/text_overlay.v and preview/*.png
```

(Preview images need `pip install pillow`. Re-run the generator after changing numbers in `beat_god_params.vh`, because the skill descriptions use them.)

---

## Screens

| | |
|---|---|
| ![Title](preview/1_title.png) Title | ![Boss Turn](preview/2_boss_turn.png) Boss Turn |
| ![Cracked](preview/2b_boss_cracked.png) SOUL cracking, MISS flash | ![Badly cracked](preview/2c_boss_badly_cracked.png) Low HP, Hard mode, 170 BPM |
| ![Menu](preview/3_menu_ultimate.png) Skill menu | ![Locked](preview/4_menu_locked.png) Not enough Energy |
| ![Phase 2 shake](preview/7_phase2_shake.png) Phase 2 cutscene | ![Phase 2 title](preview/8_phase2_title.png) Transformation |
| ![Phase 2 battle](preview/9_phase2_battle.png) Phase 2 with a reverse arrow | ![Victory](preview/5_victory.png) Victory |
| ![Game Over](preview/6_game_over.png) Game Over | |

*Previews are rendered by `tools/preview_render.py`, a Python mirror of the Verilog renderer. Run `tb_screens` for images straight from the RTL.*
them.)

---

## Team
CPE222 Digital Electronics, Group 17, KMUTT (Semester 1/2026)

| Member | Student ID |
|---|---|
| Natthakorn Angkunwatthana | 68070503419 |
| Peerawat Boonyaprasit | 68070503445 |
| Phuwanat Kraisit | 68070503448 |
| Supakorn Polphichai | 68070503457 |
| Thiti Hongkittiyanont | 68070503488 |
---

## Acknowledgements
- Inspired by the battle systems of *Undertale*, *Deltarune* and *Pokémon*. All art, text and code in this repository are original.
- Board pinout follows Digilent's Nexys A7 master constraints file.
