import json
import os
from store_art import TITLE

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.environ.get("TRAILER_SRC") or os.path.join(os.environ.get("APPDATA", ""), "LOVE", "card-game-trailer-c14", "trailer")
BEATS = json.load(open(os.path.join(ROOT, "build", "trailer", "music", "boss-eclipse_queen_beats.json"), encoding="utf-8"))
MUSIC = os.path.join(ROOT, "build", "trailer", "music", "boss-eclipse_queen.mp3")
OFF = 54.58

AMB = r"^wx:|^pl:|^amb|scene"
ACT_SFX = r"^wx:|^pl:|actIntro"
GP_SFX = r"card[SPDE]|hoverCard|impact|sword|armor|joker|combo|effect|debuff|heal|enemy|hurt|strength|^pl:|^wx:|deckStart|buttonClick"
BOSS_SFX = r"boss|tyrant|monarch|maiden|castle|[gG]ate|[dD]oor|scene|impact|enemy|sword|armor|card[SP]|combo|debuff|joker|sting_|^pl:|^wx:|Ice|ice"
ENTR_SFX = r"entrance_|sting_|^wx:|^pl:|scene|enemy|wing|land|roar|thunder|lightning|strike|howl|ice|frost|fire|ember|hiss|growl|impact"
HIT_RX = ("impact", "swordSound", "armorSound")

_EV = None


def events(shot, kind="sfx"):
    global _EV
    if _EV is None:
        _EV = {}
        for line in open(os.path.join(SRC, "audio.jsonl"), encoding="utf-8"):
            e = json.loads(line)
            _EV.setdefault((e["shot"], e.get("kind")), []).append((e["f"], e["code"]))
    return _EV.get((shot, kind), [])


def first(shot, code, after=0, default=None, kind="sfx"):
    fs = [f for f, c in events(shot, kind) if c == code and f >= after]
    if fs:
        return fs[0]
    if default is None:
        raise KeyError("%s %s %s after %d" % (shot, kind, code, after))
    return default


def impacts(shot, a, b):
    return sorted({f for f, cd in events(shot) if cd.startswith(HIT_RX) and a <= f < b})


edl = []
TIMES = []


def q60(t):
    return round(round(t * 60) / 60.0, 4)


def seg(src, t0, t1, a, fps=60.0, speed=1.0, **kw):
    t0, t1 = q60(t0), q60(t1)
    n = int(round((t1 - t0) * fps * speed))
    d = {"src": src, "a": int(round(a)), "b": int(round(a)) + n}
    if speed != 1.0:
        d["speed"] = speed
    d.update(kw)
    edl.append(d)
    TIMES.append((t0, t1))
    return len(edl) - 1


def at(src, t0, t1, f, tf, **kw):
    # frame f of src lands on film time tf
    return seg(src, t0, t1, f - (tf - t0) * 60, **kw)


def tr(kind, d):
    return {"type": kind, "d": d}


def seg_t(i, off=0.0):
    return "seg:%d%+.3f" % (i, off)


def frame_t(i, f):
    s = edl[i]
    return seg_t(i, (f - s["a"]) / 60.0 / s.get("speed", 1.0))


def ft(i, f):
    s = edl[i]
    return TIMES[i][0] + (f - s["a"]) / 60.0 / s.get("speed", 1.0)



# v4: two spine offsets. Spine A runs the cold open and the loop (music 46.84 - 74.03), the world sits on the
# act 6 theme alone, spine B comes back on the 93.46 downbeat for the bosses and the climax.
OFF1 = 46.84
DOWN = [h["t"] for h in BEATS["hits"] if h["low"] > -20.5]


def b1(p):
    return round(p - OFF1, 3)


def snapm(p, off, tol=0.2):
    # nearest music hit (any strength) to music time p, as film time
    h = min(BEATS["hits"], key=lambda h: abs(h["t"] - p))
    return round((h["t"] if abs(h["t"] - p) <= tol else p) - off, 3)


# ---------- 1. COLD OPEN (0 - 15.66): the TV switches on, act 1 road, castle gate, the Carrion King's whole entrance
C = "c14_carrion"
c_pon = first(C, "power_on", kind="mark")
c_eyes = first(C, "bossEyesIgnite")
c_land = first(C, "bossLandImpact")
t_eyes, t_land, t_cold = b1(54.76), b1(58.64), b1(62.50)
# black screen, the CRT line opens (game shader, bezel untouched), road and gate at normal speed; eyes on a downbeat
C1 = at(C, 0.0, t_eyes, c_eyes, t_eyes, sfx_allow=AMB + r"|bootTv|castle|[gG]ate|boss", sfx=0.55, ambient=0.9)
# eyes to landing a touch faster (x1.07) so the landing hits the next downbeat
C2 = seg(C, t_eyes, t_land, c_eyes, speed=(c_land - c_eyes) / ((q60(t_land) - q60(t_eyes)) * 60), sfx_allow=BOSS_SFX + r"|crow",
         sfx=1.3, ambient=0.8)
C3 = seg(C, t_land, t_cold, c_land, sfx_allow=BOSS_SFX + r"|crow|[fF]eather", sfx=1.3, ambient=0.8)
T_PON = ft(C1, c_pon)

# ---------- 2. LOOP (15.66 - 27.19): one readable turn, act 2 fight
G = "gp_mid"
g_play = first(G, "play", kind="mark")
g_res = first(G, "resolved", kind="mark")
g_hit = impacts(G, g_play, g_res + 30)[0]
L2 = at(G, b1(62.50), b1(70.25), g_hit, b1(66.37), sfx_allow=GP_SFX, sfx=1.3, ambient=0.8)
L3 = seg(G, b1(70.25), b1(74.03), edl[L2]["b"], sfx_allow=GP_SFX + r"|sceneRustle", sfx=1.3, ambient=0.8)

# ---------- 3. WORLD (27.19 - 45.27): one continuous act 6 theme, 4-beat cells on its own grid
W0 = b1(74.03)
A6_BEAT = 60 / 119.5
A6_FROM = 0.29 + 16 * A6_BEAT  # a beat of the act 6 theme lands on W0
CELL = 4 * A6_BEAT
W_EDGES = [W0 + k * CELL for k in range(10)]
W1 = q60(W_EDGES[-1])
W_CARDS = [("c14_intro_a1", 180), ("c14_intro_a2", 180), ("c14_intro_a4", 180), ("c14_intro_a6", 180)]
ENTR = [("storm_griffin", "entrance_storm_griffin_start", 85, 1), ("ice_wyrm", "entrance_ice_wyrm_rise", 50, 1),
        ("fallen_angel", "entrance_fallen_angel_start", 105, 1), ("spore_mother", "entrance_spore_mother_rise", 15, 2)]
WORLD, CREAT = [], []
for k, (take, a) in enumerate(W_CARDS):
    WORLD.append(seg(take, W_EDGES[k], W_EDGES[k + 1], a, sfx_allow=ACT_SFX, sfx=1.3, ambient=1.2))
k = len(W_CARDS)
for eid, code, lead, n in ENTR:
    t0, t1 = W_EDGES[k], W_EDGES[k + n]
    k += n
    tk = "entr_" + eid
    evs = [f for f, c in events(tk) if c.startswith(code)]
    f0 = evs[0] if evs else first(tk, "handoff", kind="mark", default=200)
    CREAT.append(seg(tk, t0, t1, f0 + lead, sfx_allow=ENTR_SFX, sfx=1.2, ambient=1.0))

# ---------- 4. ESCALATION (45.27 - 56.98): spine B
OFF2 = round(93.46 - W1, 4)


def b2(p):
    return round(p - OFF2, 3)


LI = "c14_lich"
t_crack = b2(95.44)
LICH = at(LI, W1, b2(97.24), first(LI, "bossIceCrackle"), t_crack, sfx_allow=BOSS_SFX + r"|Rune|Storm", sfx=1.3, ambient=0.6)
M = "gp_monarch"
t_mcut = b2(99.29)
MON = at(M, b2(97.24), t_mcut, first(M, "monarchStrike"), t_mcut - 0.25, sfx_allow=BOSS_SFX + r"|Blizzard", sfx=1.3, ambient=0.6)
m_ice = [f for f, c in events(M) if c == "impactIceMonarch" and f > first(M, "end_turn", kind="mark")]
MON2 = seg(M, t_mcut, b2(101.27), m_ice[-1] - 15 if len(m_ice) < 3 else m_ice[1] - 15,
           sfx_allow=BOSS_SFX + r"|deckStart", sfx=1.4, ambient=0.6)
Q = "c14_maiden"
G1 = snapm(103.18, OFF2)
GATE = seg(Q, b2(101.27), G1, first(Q, "castleGateMagic") - 4, sfx_allow=AMB + r"|castle|[gG]ate", sfx=1.5, ambient=1.6,
           tr=tr("dissolve", 0.25))
t_fall = b2(105.10)
R0 = snapm(104.51, OFF2)
SIL_SEG = seg(Q, G1, R0, 716, sfx_allow=AMB + r"|boss|maiden", sfx=0.7, ambient=0.7, tr=tr("dissolve", 0.35))

# ---------- 5. CLIMAX: the Astrolabe Maiden (final boss, act 6), 4 phases; cut to black on the lethal impact
REVEAL = at(Q, R0, b2(108.50), first(Q, "maidenStarFall"), t_fall, sfx_allow=BOSS_SFX, sfx=0.75, ambient=0.8)
shifts = [f for f, c in events(Q) if c == "maidenPhaseShift"]
P2 = at(Q, TIMES[REVEAL][1], b2(111.90), shifts[0], b2(108.95), sfx_allow=BOSS_SFX, sfx=0.8, ambient=0.6)
P3 = at(Q, TIMES[P2][1], b2(115.94), shifts[1], b2(112.83), sfx_allow=BOSS_SFX, sfx=1.3, ambient=0.6)
P4 = at(Q, TIMES[P3][1], b2(118.67), shifts[2], b2(116.86), sfx_allow=BOSS_SFX, sfx=1.3, ambient=0.6)
q_launch = first(Q, "buttonClick", after=first(Q, "lethal_ready", kind="mark"))
q_fire = first(Q, "impactFire", after=q_launch)
t_cut = b2(120.58)
# last frame shown is the one before the impact: no damage number, no death, no dawn
LETH = at(Q, TIMES[P4][1], t_cut, q_fire, t_cut, sfx_allow=BOSS_SFX, sfx=1.4, ambient=0.5)
assert edl[LETH]["b"] <= q_fire and edl[LETH]["a"] < q_launch

# ---------- 6. BLACK, TITLE + WISHLIST, button
BLK = 0.9
BLACK = len(edl)
edl.append({"kind": "black", "dur": BLK, "fx": {"flash_in": 0.12}})
TIMES.append((q60(t_cut), q60(t_cut + BLK)))
STING = len(edl)
LS = 0.6  # skip the empty ring at the head of the sting: end card <= 6 s
STING_LEN = 6.5 - LS
edl.append({"src": "brand:logo_sting", "a": int(LS * 60), "b": 390, "mute": True})
STING_T0 = TIMES[BLACK][1]
TIMES.append((q60(STING_T0), q60(STING_T0 + STING_LEN)))
BTN_T0 = q60(STING_T0 + STING_LEN)
# bookend: the Carrion King's eyes open again in the dark (no boss dies anywhere in the cut)
BUTTON = at(C, BTN_T0, BTN_T0 + 2.0, c_eyes, BTN_T0 + 5 / 60, sfx_allow=r"bossEyes|bossBlink|^pl:", sfx=1.2, ambient=0.5)
edl.append({"kind": "black", "dur": 0.5})
TIMES.append((q60(BTN_T0 + 2.0), q60(BTN_T0 + 2.5)))

# ---------- text (approved list only), every one starting on a beat
TEXTS = [
    (snapm(OFF1 + T_PON + 1.45, OFF1, 0.5), 2.7, "A ROGUELIKE DECKBUILDER", None, 0.17),
    (seg_t(L2, 3.92), 3.4, "145 LIVING CARDS.", None, 0.17),
    (W0 + 0.02, W_EDGES[4] - W0 - 0.4, "6 ACTS.", None, 0.80),
    (W_EDGES[4] + 0.02, W_EDGES[7] - W_EDGES[4] - 0.3, "42 CREATURES.", None, 0.80),
    (W1 + 0.02, TIMES[LICH][1] - W1 - 0.15, "EVERY BOSS", "BREAKS THE RULES.", 0.17),
    (seg_t(MON2, 0.02), TIMES[MON2][1] - TIMES[MON2][0] - 0.1, "FROST.", None, 0.17),
    (seg_t(LETH, 0.02), t_cut - TIMES[LETH][0] - 0.12, "BREAK THEM BACK.", None, 0.17),
]
APPROVED = {"145 LIVING CARDS.", "6 ACTS.", "42 CREATURES.", "EVERY BOSS", "BREAKS THE RULES.", "FROST.", "CHAINS.",
            "BREAK THEM BACK.", "A ROGUELIKE DECKBUILDER", "WISHLIST ON STEAM"}
overlays = []
for tt, dur, text, sub, y in TEXTS:
    assert text in APPROVED and (sub is None or sub in APPROVED), text
    o = {"kind": "rune", "t": tt, "dur": dur, "text": text, "pos": "top", "y": y, "band": 225, "fade": 0.22,
         "scale": 10 if sub else max(6, min(12, 1700 // (len(text) * 8)))}
    if sub:
        o["sub"] = sub
    overlays.append(o)
overlays.append({"kind": "label", "text": "WISHLIST ON STEAM", "x": 0.5, "y": 0.80, "scale": 7, "t": seg_t(STING, 2.5), "dur": STING_LEN - 2.5,
                 "fade": 0.2})

hits = [t_land, frame_t(L2, g_hit)]

# ---------- sound
logo_sfx = [{"path": "audio/sfx/boot-vortex.mp3", "t": seg_t(STING, 0.0), "db": -15}]
logo_sfx += [{"path": "audio/sfx/joker-tick.mp3", "t": seg_t(STING, 1.34 - LS + 0.125 * k), "db": -17, "pitch": 1.0 + 0.06 * k} for k in range(8)]
logo_sfx += [{"path": "audio/sfx/boot-electric.mp3", "t": seg_t(STING, 2.30 - LS), "db": -8},
             {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(STING, 2.62 - LS), "db": -3}]
logo_sfx += [{"path": "audio/sfx/menu-hover.mp3", "t": seg_t(STING, 3.02 - LS + 0.075 * i), "db": -19, "pitch": 1.1} for i in range(len(TITLE))]
logo_sfx += [{"path": "audio/sfx/forge-reveal.mp3", "t": seg_t(STING, 4.15 - LS), "db": -13},
             {"path": "audio/sfx/event-choice-seal.mp3", "t": seg_t(STING, 4.30 - LS), "db": -11}]
logo_sfx += [{"path": "audio/sfx/effect-chime.mp3", "t": seg_t(STING, tq - LS), "db": -17, "pitch": pq}
             for tq, pq in ((4.7, 1.2), (5.25, 1.3), (5.7, 1.4), (6.1, 1.5))]

SIL = -90
G0 = TIMES[GATE][0]
LIFT = float(os.environ.get("C14_LIFT", "3.0"))
ESC = -2.5 + LIFT * 0.3
A6_DB = float(os.environ.get("C14_A6_DB", "1"))
# every level change is a ramp; the only fast moves sit on planned beats (W0/W1 crossfades, reveal, impact)
spine_a = [(0.0, SIL), (0.35, -48), (T_PON + 0.3, -26), (b1(50.81), -15), (t_eyes - 0.2, -7), (t_land, -1), (W0 - 0.45, -1), (W0 + 0.15, -24),
           (W0 + 0.45, SIL), (200, SIL)]
PRE = 0.6  # spine B pre-roll so it rises into the 93.46 downbeat instead of switching on
spine_b = [(W1 - PRE, -30), (W1 - 0.05, ESC), (G0, ESC), (G0 + 0.9, -12), (G1 - 0.15, -40), (G1 + 0.1, SIL),
           (t_fall - 0.35, SIL), (t_fall - 0.3, -40), (t_fall, -4 + LIFT), (b2(118.48), 2 + LIFT),
           (t_cut - 0.95, 2 + LIFT), (t_cut - 0.5, -18), (t_cut - 0.03, -18), (t_cut, 2 + LIFT), (t_cut + 0.8, -7),
           (t_cut + 2.2, -36), (t_cut + 2.6, SIL), (200, SIL)]
a6_env = [(W0 - 0.45, -36), (W0, A6_DB), (W1 - 0.2, A6_DB), (W1 + 0.3, -30), (W1 + 0.6, SIL), (200, SIL)]
LOGO_HIT = STING_T0 + 2.62 - LS
E_T0 = t_cut + 0.4
END_FROM = 19.92 - (LOGO_HIT - E_T0)
end_env = [(E_T0, -40), (LOGO_HIT - 0.8, -16), (LOGO_HIT - 0.25, -3), (LOGO_HIT, 1), (LOGO_HIT + 2.5, -3), (BTN_T0 - 0.25, -6),
           (BTN_T0, -4), (BTN_T0 + 1.2, -14), (BTN_T0 + 2.0, -40), (BTN_T0 + 2.4, SIL), (200, SIL)]
MUSIC_LIST = [{"path": MUSIC, "from": OFF1, "t": 0.0, "env": spine_a},
              {"path": "audio/music/music-act6.mp3", "from": A6_FROM - 0.45, "t": W0 - 0.45, "env": a6_env},
              {"path": MUSIC, "from": 93.46 - PRE, "t": W1 - PRE, "env": spine_b},
              {"path": MUSIC, "from": END_FROM, "t": E_T0, "env": end_env}]
# game sound bus: fades in with the picture, ducks under the logo
BUS_ENV = [(0.0, -30), (T_PON, -14), (T_PON + 1.6, -4), (t_eyes, 0), (t_cut, 0), (t_cut + 0.2, -6), (STING_T0, -6), (200, -6)]

STINGERS = [{"path": "audio/sfx/boss/boss_land_impact.mp3", "t": t_cut, "db": 6},
            {"path": "audio/sfx/boot-impact.mp3", "t": t_cut, "db": 4},
            {"path": "audio/sfx/boss/boss_land_impact.mp3", "t": W1, "db": -6},
            {"path": "audio/sfx/boot-impact.mp3", "t": t_fall, "db": -6}] + logo_sfx

NAME = "runemoire_trailer_c14v4"
CUTS = {
    NAME: {
        "bezel": True,
        "punch": 0.0,
        "edl": edl,
        "overlays": overlays,
        "punches": [],
        "hits": hits,
        "music": MUSIC_LIST,
        "stingers": STINGERS,
        "bus_env": BUS_ENV,
        "sfx_boost": {r"castleGate": 4, r"bossRevealSting|bossLandImpact": 2, r"maidenPhaseShift|maidenStarFall": 3,
                      r"actIntroChime": 2, r"entrance_": 2, r"bootTvPowerOn": -4},
        "sfx_gain": 0.65,
        "ambient_gain": 0.5,
    },
}

# planned beats where a fast level move is allowed (film s)
MARKED = {"tv on": T_PON, "eyes": t_eyes, "land": t_land, "world in": W0, "spine B": W1, "gate silence": G1,
          "reveal": t_fall, "impact cut": t_cut, "logo hit": LOGO_HIT, "button": BTN_T0}
SECTIONS = [("cold", 0, L2), ("loop", L2, WORLD[0]), ("world", WORLD[0], LICH), ("escalation", LICH, REVEAL),
            ("climax", REVEAL, BLACK), ("end", BLACK, len(edl))]


def music_pos(a):
    if a < W0 - 0.01:
        return a + OFF1, "A"
    if a < W1 - 0.01:
        return None, "a6"
    if a < E_T0 + 2.0:
        return a + OFF2, "B"
    return a + END_FROM - E_T0, "E"


def report():
    for i, s in enumerate(edl):
        a, b = TIMES[i]
        p, w = music_pos(a)
        if p is None:
            ph = ((a - W0) / A6_BEAT) % 1
            info = "act6 beat phase %.2f" % min(ph, 1 - ph)
        else:
            near = min(BEATS["hits"], key=lambda h: abs(h["t"] - p))
            info = "%s beat %.2f (%+.0f f, low %.1f)" % (w, near["t"] - p + a, (near["t"] - p) * 60, near["low"])
        print("%2d %6.3f %6.3f %-18s a=%-5s b=%-5s %s" % (i, a, b, s.get("src", s.get("kind")), s.get("a", ""), s.get("b", ""), info))
    total = TIMES[-1][1]
    print("total %.3f cut %.3f (%.1f%%) W0 %.3f W1 %.3f OFF2 %.3f pon %.3f" % (total, t_cut, 100 * t_cut / total, W0, W1, OFF2, T_PON))
    for k, v in MARKED.items():
        print("  marked %-12s %.3f" % (k, v))


if __name__ == "__main__":
    report()
