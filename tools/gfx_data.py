"""BEAT GOD graphics data: font, sprites, and the on-screen text layout.

Edit this file, then run:  python gen_gfx.py
It regenerates src/gfx_font.vh, src/gfx_sprites.vh, src/text_overlay.v
and preview/*.png. Game numbers are read from src/beat_god_params.vh.
"""

# ---------------------------------------------------------------- font
# 5x7 glyphs drawn in an 8x8 cell (1 px left margin, bottom row empty).
# On screen every font pixel is 2x2 (small text) or 4x4 (titles).
FONT = {
    " ": [".....", ".....", ".....", ".....", ".....", ".....", "....."],
    "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
    "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
    "3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
    "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
    "6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
    "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
    "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
    "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
    "C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
    "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
    "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
    "G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"],
    "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "J": ["..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
    "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
    "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
    "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
    "N": ["#...#", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#"],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
    "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
    "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
    "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."],
    "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
    "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
    "/": ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."],
    "!": ["..#..", "..#..", "..#..", "..#..", "..#..", ".....", "..#.."],
    ".": [".....", ".....", ".....", ".....", ".....", ".##..", ".##.."],
    ",": [".....", ".....", ".....", ".....", ".##..", "..#..", ".#..."],
    ":": [".....", ".##..", ".##..", ".....", ".##..", ".##..", "....."],
    "=": [".....", ".....", "#####", ".....", "#####", ".....", "....."],
    "-": [".....", ".....", ".....", "#####", ".....", ".....", "....."],
    "(": ["...#.", "..#..", ".#...", ".#...", ".#...", "..#..", "...#."],
    ")": [".#...", "..#..", "...#.", "...#.", "...#.", "..#..", ".#..."],
    "*": [".....", "#.#.#", ".###.", "#####", ".###.", "#.#.#", "....."],
    "@": [".#.#.", "#####", "#####", "#####", ".###.", "..#..", "....."],  # heart
    "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
    "?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
    "'": ["..#..", "..#..", ".#...", ".....", ".....", ".....", "....."],
    ">": [".#...", "..#..", "...#.", "....#", "...#.", "..#..", ".#..."],
}
# character -> 6-bit code. 0 = space, digits 1..10, letters 11..36, rest after.
ORDER = " 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ/!.,:=-()*@+?'>"
CODE = {ch: i for i, ch in enumerate(ORDER)}

# ---------------------------------------------------------------- sprites
# '.' transparent. 1-bit sprites use '#'. Boss uses W (white) P (purple) R (red).
HEART = [            # the player's SOUL, 12x12 drawn at 2x (24 px)
    ".###....###.",
    "#####..#####",
    "############",
    "############",
    "############",
    "############",
    ".##########.",
    "..########..",
    "...######...",
    "....####....",
    ".....##.....",
    "............",
]
# Cracks appear as HP drops (Undertale style). (row, col) pixels removed.
CRACK_SMALL = [(2, 6), (3, 5), (4, 6)]                                   # HP <= 2/3
CRACK_BIG   = CRACK_SMALL + [(5, 5), (6, 6), (7, 5), (8, 6), (5, 4), (6, 3)]   # HP <= 1/3
BROKEN = [           # Game Over: the SOUL split in two, 16x12 drawn at 4x
    ".###............",
    "#####.......###.",
    "######.....#####",
    "#####.....######",
    "######.....#####",
    "#####.....######",
    ".#####.....#####",
    "..####....#####.",
    "...###....####..",
    "....##....###...",
    ".....#....##....",
    "..........#.....",
]

ARROW_DOWN = [       # 12x12 drawn at 2x (24 px); rotated for the other lanes
    "....####....",
    "....####....",
    "....####....",
    "....####....",
    "....####....",
    "############",
    ".##########.",
    "..########..",
    "...######...",
    "....####....",
    ".....##.....",
    "............",
]

BOSS = [             # 32x32 drawn at 4x (128 px): the BEAT GOD
    "................................",
    ".PP..........................PP.",
    ".PPP........................PPP.",
    "..PPP......................PPP..",
    "..PPPP....................PPPP..",
    "...PPPP.......WWWW.......PPPP...",
    "....PPPP...WWWWWWWWWW...PPPP....",
    ".....PPPPWWWWWWWWWWWWWWPPPP.....",
    "......PPWWWWWWWWWWWWWWWWPP......",
    ".......WWWWWWWWWWWWWWWWWW.......",
    "..PPP.WWWWWWWWWWWWWWWWWWWW.PPP..",
    ".PWWP.WWWWWWWWWWWWWWWWWWWW.PWWP.",
    ".PWWPWWW....WWWWWWWW....WWWPWWP.",
    ".PWWPWW..RR..WWWWWW..RR..WWPWWP.",
    ".PWWPWW.RRRR.WWWWWW.RRRR.WWPWWP.",
    ".PWWPWW..RR..WWWWWW..RR..WWPWWP.",
    ".PWWPWWW....WWW..WWW....WWWPWWP.",
    ".PWWP.WWWWWWWWW..WWWWWWWWW.PWWP.",
    "..PPP.WWWWWWWW....WWWWWWWW.PPP..",
    "......WWWWWWWWWWWWWWWWWWWW......",
    ".......WW.W.W.W.W.W.W.W.WW......",
    ".......WW..............WW.......",
    "........W.W.W.W.W.W.W.W.W.......",
    "........WWWWWWWWWWWWWWWWW.......",
    ".........WWWWWWWWWWWWWWW........",
    "..........PPWWWWWWWWWPP.........",
    "........PPPPPPWWWWWPPPPPP.......",
    "......PPPPPPPPPPPPPPPPPPPPP.....",
    ".....PPPPPPPPPPPPPPPPPPPPPPP....",
    "....PPPPPPPPP.......PPPPPPPPP...",
    "...PPPPPPP.............PPPPPPP..",
    "................................",
]

def _boss2():
    b = [list(r) for r in BOSS]
    # longer, spikier horns
    b[0] = list("P..............................P")
    b[1] = list("PP.P........................P.PP")
    # glowing sparks around the head (R = yellow in Phase 2)
    for (r, c) in [(4, 1), (8, 30), (12, 0), (19, 31), (22, 2), (26, 30), (2, 14), (3, 18)]:
        b[r][c] = "R"
    # crack across the skull
    for (r, c) in [(6, 16), (7, 15), (8, 15), (9, 14), (10, 14), (11, 13), (12, 13)]:
        b[r][c] = "."
    # bigger eyes
    b[13] = list(".PWWPWW.RRRR.WWWWWW.RRRR.WWPWWP.")
    b[15] = list(".PWWPWW.RRRR.WWWWWW.RRRR.WWPWWP.")
    # jaw drops open
    b[21] = list(".......W................W.......")
    b[22] = list(".......W................W.......")
    b[23] = list("........W.W.W.W.W.W.W.W.W.......")
    b[24] = list("........WWWWWWWWWWWWWWWWW.......")
    return ["".join(r) for r in b]

BOSS2 = _boss2()     # Phase 2 form (P drawn crimson, R drawn yellow)

# ---------------------------------------------------------------- colours
COL = {
    "WHITE": "12'hFFF", "GREY": "12'h666", "YELLOW": "12'hFF0", "RED": "12'hF22",
    "CYAN": "12'h3EF", "ORANGE": "12'hF90", "BLUE": "12'h59F", "PURPLE": "12'hC6F",
    "GREEN": "12'h3F3",
}

# ---------------------------------------------------------------- text layout
# Small text grid: 40 columns x 30 rows of 16x16 px cells.
# (condition, row, col, text, colour)
#   condition / colour: Verilog expressions (names listed in text_overlay.v).
#   {php3} = Player HP, {bhp3} = Boss HP, {en2} = Energy, {cb2} = Combo,
#   {ult3} = Ultimate damage now, {pmax3}/{bmax3}/{emax2} = maxima.
#   Leading zeros are blanked. '@' = heart, '*' = Undertale-style bullet.
BATTLE = "battle"
SMALL = [
    # ---- battle HUD (Boss Turn + Player Turn) ----
    (f"{BATTLE} && !phase2", 1, 2, "BEAT GOD", "WHITE"),
    (f"{BATTLE} && phase2", 1, 2, "BEAT GOD", "RED"),
    (f"{BATTLE} && phase2 && !p2st", 3, 2, "PHASE 2", "RED"),
    (BATTLE, 1, 24, "{bhp3}/{bmax3}", "WHITE"),
    (f"{BATTLE} && !hard", 1, 33, "NORMAL", "GREY"),
    (f"{BATTLE} && hard", 1, 35, "HARD", "ORANGE"),
    (BATTLE, 3, 32, "{bpm3} BPM", "YELLOW"),       # tempo rises every Boss Turn
    (BATTLE, 26, 2, "HP", "WHITE"),
    (BATTLE, 26, 11, "{php3}/{pmax3}", "WHITE"),   # HUD stays left of x=296:
                                                   # the centre column is the down lane
    (BATTLE, 28, 2, "EN", "WHITE"),
    (BATTLE, 28, 11, "{en2}/{emax2}", "CYAN"),
    (f"{BATTLE} && counter_on", 28, 24, "COUNTER ACTIVE", "ORANGE"),
    (f"{BATTLE} && counter_armed", 28, 24, "COUNTER READY", "ORANGE"),
    (f"{BATTLE} && guard_on", 28, 24, "GUARD ACTIVE", "BLUE"),
    (f"{BATTLE} && guard_armed", 28, 24, "GUARD READY", "BLUE"),
    # ---- Phase 2 transformation cutscene ----
    ("p2st && p2_ticks < 8'd40", 17, 17, "* ...!?", "WHITE"),
    ("p2st && p2_ticks >= 8'd40 && p2_ticks < 8'd80", 17, 13, "* IT'S NOT OVER.", "RED"),
    ("p2st && p2_ticks >= 8'd80", 18, 10, "* THE BEAT GOES ON.", "WHITE"),
    ("p2st && p2_ticks >= 8'd120", 20, 8, "* HP RESTORED. TEMPO UP!", "YELLOW"),
    # ---- Boss Turn: judgment ----
    ("bossph && judge == 2'd1", 12, 28, "PERFECT!", "YELLOW"),
    ("bossph && judge == 2'd2", 12, 28, "GOOD", "CYAN"),
    ("bossph && judge == 2'd3", 12, 28, "MISS", "RED"),
    ("bossph", 14, 28, "COMBO", "WHITE"),          # combo sits under the judgment
    ("bossph", 14, 34, "{cb2}", "YELLOW"),
    # ---- Player Turn: Pokemon-style 2x2 menu ----
    ("playerst", 17, 4, "* CHOOSE A SKILL", "WHITE"),
    ("playerst && cursor == 2'd0", 19, 4, "@", "RED"),
    ("playerst", 19, 6, "STRIKE", "WHITE"),
    ("playerst", 19, 14, "FREE", "CYAN"),
    ("playerst && cursor == 2'd1", 19, 21, "@", "RED"),
    ("playerst", 19, 23, "COUNTER", "allowed[1] ? WHITE : GREY"),
    ("playerst", 19, 32, "{SK_COUNTER_COST} EN", "allowed[1] ? CYAN : GREY"),
    ("playerst && cursor == 2'd2", 21, 4, "@", "RED"),
    ("playerst", 21, 6, "GUARD", "allowed[2] ? WHITE : GREY"),
    ("playerst", 21, 14, "{SK_GUARD_COST} EN", "allowed[2] ? CYAN : GREY"),
    ("playerst && cursor == 2'd3", 21, 21, "@", "RED"),
    ("playerst", 21, 23, "ULTIMATE", "allowed[3] ? WHITE : GREY"),
    ("playerst", 21, 32, "{SK_ULT_MIN}+ EN", "allowed[3] ? CYAN : GREY"),
    ("playerst && cursor == 2'd0", 23, 4, "DEAL {SK_STRIKE_DMG} DAMAGE.", "YELLOW"),
    ("playerst && cursor == 2'd1", 23, 4, "NEXT TURN: PERFECT = {SK_COUNTER_DMG} DMG", "YELLOW"),
    ("playerst && cursor == 2'd2", 23, 4, "NEXT TURN: MISS DAMAGE HALVED", "YELLOW"),
    ("playerst && cursor == 2'd3 && allowed[3]", 23, 4, "USE ALL ENERGY: {ult3} DAMAGE", "YELLOW"),
    ("playerst && cursor == 2'd3 && !allowed[3]", 23, 4, "NEED {SK_ULT_MIN} ENERGY", "GREY"),
    # ---- title screen ----
    ("menust", 14, 12, "PRESS C TO START", "WHITE"),
    ("menust", 17, 11, "DIFFICULTY:", "WHITE"),
    ("menust && !hard", 17, 23, "NORMAL", "WHITE"),
    ("menust && hard", 17, 23, "HARD", "ORANGE"),
    ("menust", 19, 11, "(SW4 TO CHANGE)", "GREY"),
    ("menust", 22, 3, "* BLOCK ARROWS ON THE BEAT (U D L R)", "WHITE"),
    ("menust", 24, 3, "* THEN PICK A SKILL, C TO CONFIRM", "WHITE"),
    ("menust", 27, 12, "CPE222 GROUP 17", "GREY"),
    # ---- victory / game over ----
    ("winst", 14, 8, "THE BEAT GOD HAS FALLEN", "WHITE"),
    ("winst", 17, 14, "HP LEFT: {php3}", "YELLOW"),
    ("winst", 20, 9, "PRESS C TO PLAY AGAIN", "WHITE"),
    ("losest", 14, 10, "THE BEAT WAS TOO FAST", "WHITE"),
    ("losest", 17, 11, "BOSS HP LEFT: {bhp3}", "RED"),
    ("losest", 20, 10, "PRESS C TO TRY AGAIN", "WHITE"),
]

# Big text (4x4 px per font pixel, 32 px per character): (cond, x0, y0, text, colour)
BIG = [
    ("menust", 192, 80, "BEAT GOD", "WHITE"),
    ("winst", 192, 128, "VICTORY!", "YELLOW"),
    ("losest", 176, 128, "GAME OVER", "RED"),
    ("p2st && p2_ticks >= 8'd80", 208, 216, "PHASE 2", "RED"),
]
