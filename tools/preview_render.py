"""Python mirror of renderer.v + text_overlay.v, used only to make preview PNGs.
Same geometry, colours and layer order as the Verilog. Not used on the FPGA."""
import re
from PIL import Image

C12 = lambda v: (((v >> 8) & 15) * 17, ((v >> 4) & 15) * 17, (v & 15) * 17)
LANE = {0: 0xF33, 1: 0xFD2, 2: 0x39F, 3: 0x3E5}           # U D L R
TARGET = {0: (320, 240), 1: (320, 360), 2: (260, 300), 3: (380, 300)}
BOSS_COL = {"W": 0xFFF, "P": 0x84C, "R": 0xF22}
JUDGE_COL = {1: 0xFF0, 2: 0x3EF, 3: 0xF22}

ST = {"menu": 0, "boss": 1, "player": 3, "win": 5, "lose": 6}

SCENES = {
    "1_title":   dict(state="menu", hard=False),
    "2_boss_turn": dict(state="boss", php=72, bhp=150, en=4, combo=12, held=[0],
                        arrows=[(0, 4), (3, 120), (1, 86)], judge=1, judge_dir=0,
                        flash=True, guard_on=True, bpm=110),
    "2b_boss_cracked": dict(state="boss", php=50, bhp=120, en=6, combo=3,
                            arrows=[(1, 40), (3, 150), (3, 180)], judge=3, judge_dir=2, bpm=130),
    "2c_boss_badly_cracked": dict(state="boss", php=20, bhp=60, en=2, combo=0,
                                  arrows=[(2, 60), (0, 170)], judge=2, judge_dir=1, hard=True, bpm=170),
    "7_phase2_shake": dict(state="p2", phase2=True, ticks=22, php=64, bhp=0, en=8, combo=20),
    "8_phase2_title": dict(state="p2", phase2=True, ticks=125, php=64, bhp=135, en=8, combo=20),
    "9_phase2_battle": dict(state="boss", phase2=True, php=64, bhp=180, en=8, combo=4, bpm=140,
                            arrows=[(0, 10), (3, 70), (2, 150, True), (1, 120, True)],
                            judge=1, judge_dir=0, flash=True),
    "3_menu_ultimate": dict(state="player", php=72, bhp=150, en=7, combo=12, cursor=3,
                            counter_armed=True),
    "4_menu_locked": dict(state="player", php=40, bhp=96, en=2, combo=0, cursor=1),
    "5_victory": dict(state="win", php=64, bhp=0),
    "6_game_over": dict(state="lose", php=0, bhp=38),
}


def soul_stage(php, mx):
    return 0 if php * 3 > 2 * mx else (1 if php * 3 > mx else 2)


def render(sc, G, GEOM, P, ARROWS, expand, SOUL, BROKEN):
    img = Image.new("RGB", (640, 480), (0, 0, 0))
    px = img.load()
    bg = None
    s = dict(phase2=False, ticks=0, bpm=90, php=P["PLAYER_HP_MAX"], bhp=P["BOSS_HP_MAX"], en=0, combo=0, hard=False,
             held=[], arrows=[], judge=0, judge_dir=0, flash=False, cursor=0,
             counter_on=False, guard_on=False, counter_armed=False, guard_armed=False)
    s.update(sc)
    st = s["state"]
    battle, bossph = st in ("boss", "player", "p2"), st == "boss"
    p2st, t, ph2 = st == "p2", s["ticks"], s["phase2"]
    p2_morph = p2st and 40 <= t < 80
    form2 = ph2 and (not p2st or t >= 80 or (p2_morph and (t >> 2) & 1))
    allowed = [True, s["en"] >= P["SK_COUNTER_COST"], s["en"] >= P["SK_GUARD_COST"],
               s["en"] >= P["SK_ULT_MIN"]]

    def rect(x0, y0, x1, y1, c):
        for y in range(max(0, y0), min(480, y1)):
            for x in range(max(0, x0), min(640, x1)):
                px[x, y] = C12(c)

    def frame(x0, y0, x1, y1, c, t=4):
        rect(x0, y0, x1, y0 + t, c); rect(x0, y1 - t, x1, y1, c)
        rect(x0, y0, x0 + t, y1, c); rect(x1 - t, y0, x1, y1, c)

    def sprite(rows, x0, y0, k, cmap):
        for r, line in enumerate(rows):
            for c, ch in enumerate(line):
                if ch in cmap:
                    rect(x0 + c * k, y0 + r * k, x0 + (c + 1) * k, y0 + (r + 1) * k, cmap[ch])

    if p2_morph and (t >> 2) & 1: rect(0, 0, 640, 480, 0x300)
    elif p2st and t >= 80:        rect(0, 0, 640, 480, 0x100)
    elif ph2 and bossph and s["flash"]:
        for y in range(0, 480, 8): rect(0, y, 640, y + 2, 0x200)
    if battle:
        bob = 4 if s["flash"] else 0
        bx = GEOM["BOSS_X0"] + ((6 if (t >> 1) & 1 else -6) if (p2st and t < 40) else 0)
        if form2: sprite(G.BOSS2, bx, GEOM["BOSS_Y0"] + bob, 4, {"W": 0xFFF, "P": 0xC12, "R": 0xFF0})
        else:     sprite(G.BOSS, bx, GEOM["BOSS_Y0"] + bob, 4, BOSS_COL)
        rect(GEOM["BBAR_X0"], GEOM["BBAR_Y0"], GEOM["BBAR_X0"] + 200, GEOM["BBAR_Y1"], 0x500)
        rect(GEOM["BBAR_X0"], GEOM["BBAR_Y0"], GEOM["BBAR_X0"] + s["bhp"], GEOM["BBAR_Y1"], 0xF60 if ph2 else 0x3F3)
    if bossph:
        for r in [(319, 168, 321, 200), (319, 400, 321, 480), (40, 299, 200, 301), (440, 299, 600, 301)]:
            rect(*r, 0x222)
        box_c = (0xFFF if ph2 else 0xF90 if s["hard"] else 0xC6F) if s["flash"] else (0xF22 if ph2 else 0xFFF)
        frame(GEOM["BOX_X0"], GEOM["BOX_Y0"], GEOM["BOX_X1"], GEOM["BOX_Y1"], box_c)
        for d, (cx, cy) in TARGET.items():
            frame(cx - 12, cy - 12, cx + 12, cy + 12, 0x333, 2)
        for d in s["held"]:
            cx, cy = TARGET[d]
            if d < 2: rect(cx - 16, cy - 3, cx + 16, cy + 3, LANE[d])
            else:     rect(cx - 3, cy - 16, cx + 3, cy + 16, LANE[d])
        soul_c = 0xFFF if s["judge"] == 3 else 0xF22          # white flash when hit
        sprite(SOUL[soul_stage(s["php"], P["PLAYER_HP_MAX"])], GEOM["SOUL_X"] - 12,
               GEOM["SOUL_Y"] - 12, 2, {"#": soul_c})
        for arw in s["arrows"]:
            d, dist = arw[0], arw[1]
            rev = len(arw) > 2 and arw[2]
            if rev and dist > 96: d ^= 1             # reverse arrow: opposite side first
            cx, cy = TARGET[d]
            if d == 0: cy -= dist
            elif d == 1: cy += dist
            elif d == 2: cx -= dist
            else: cx += dist
            sprite(ARROWS[d], cx - 12, cy - 12, 2, {"#": 0xF6F if rev else LANE[d]})
        if s["judge"]:
            cx, cy = TARGET[s["judge_dir"]]
            frame(cx - 16, cy - 16, cx + 16, cy + 16, JUDGE_COL[s["judge"]], 3)
    if st == "player":
        rect(GEOM["MBOX_X0"], GEOM["MBOX_Y0"], GEOM["MBOX_X1"], GEOM["MBOX_Y1"], 0x000)
        frame(GEOM["MBOX_X0"], GEOM["MBOX_Y0"], GEOM["MBOX_X1"], GEOM["MBOX_Y1"], 0xFFF)
    if battle:
        rect(GEOM["HPBAR_X0"], GEOM["HPBAR_Y0"], GEOM["HPBAR_X0"] + P["PLAYER_HP_MAX"], GEOM["HPBAR_Y1"], 0xC00)
        rect(GEOM["HPBAR_X0"], GEOM["HPBAR_Y0"], GEOM["HPBAR_X0"] + s["php"], GEOM["HPBAR_Y1"], 0xFF0)
        for i in range(P["ENERGY_MAX"]):
            x0 = GEOM["ENBAR_X0"] + 10 * i
            rect(x0, GEOM["ENBAR_Y0"], x0 + 8, GEOM["ENBAR_Y1"], 0x3EF if i < s["en"] else 0x234)
    if st == "menu":
        sprite(SOUL[0], 296, GEOM["TITLE_HEART_Y"], 4, {"#": 0xF22})
    if st == "lose":
        sprite(BROKEN, 288, GEOM["BROKEN_Y"], 4, {"#": 0xF22})

    # ---------------- text (same rules as text_overlay.v) ----------------
    env = dict(p2st=p2st, p2_ticks=t, phase2=ph2, battle=battle, bossph=bossph, playerst=st == "player", menust=st == "menu",
               winst=st == "win", losest=st == "lose", hard=s["hard"], cursor=s["cursor"],
               allowed=allowed, judge=s["judge"], counter_on=s["counter_on"],
               guard_on=s["guard_on"], counter_armed=s["counter_armed"],
               guard_armed=s["guard_armed"])

    def pyexpr(e):
        e = e.replace("&&", " and ").replace("||", " or ")
        e = re.sub(r"\d+'d", "", e)
        e = re.sub(r"!(?!=)", " not ", e)
        e = re.sub(r"(\S+)\s*\?\s*(\S+)\s*:\s*(\S+)", r"(\2 if \1 else \3)", e)
        return e

    vals = dict(bpm=s["bpm"], php=s["php"], bhp=s["bhp"], en=s["en"], cb=s["combo"],
                ult=s["en"] * P["SK_ULT_PER_E"], pmx=P["PLAYER_HP_MAX"],
                bmx=P["BOSS_HP_MAX"], emx=P["ENERGY_MAX"])

    def chars(text):
        out = []
        for it in expand(text):
            if it[0] == "lit":
                out.append(it[1]); continue
            _, var, pl, n = it
            v = vals[var]
            h, t, o = v // 100, (v // 10) % 10, v % 10
            if pl == "o": out.append(str(o))
            elif pl == "t": out.append(" " if ((h == 0 and t == 0) if n == 3 else t == 0) else str(t))
            else: out.append(" " if h == 0 else str(h))
        return out

    def draw_text(x0, y0, text, col, k):
        for i, ch in enumerate(chars(text)):
            rows = G.FONT[ch]
            for r in range(7):
                for c in range(5):
                    if rows[r][c] == "#":
                        X = x0 + i * 8 * k + (c + 1) * k
                        rect(X, y0 + r * k, X + k, y0 + (r + 1) * k, col)

    if p2st and t < 6:
        rect(0, 0, 640, 480, 0xFFF)
        return img
    for cond, row, colm, text, cexpr in G.SMALL:
        if eval(pyexpr(cond), {}, env):
            col = eval(pyexpr(cexpr), {}, dict(env, **{k: int(v[4:], 16) for k, v in G.COL.items()}))
            draw_text(colm * 16, row * 16, text, col, 2)
    for cond, x0, y0, text, cexpr in G.BIG:
        if eval(pyexpr(cond), {}, env):
            col = int(G.COL[cexpr][4:], 16)
            draw_text(x0, y0, text, col, 4)
    return img.resize((640, 480))
