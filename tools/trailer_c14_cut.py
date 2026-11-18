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


def bt(p):
    return round(p - OFF, 3)


def downbeat(t, tol=0.6):
    p = t + OFF
    c = [h for h in BEATS["hits"] if abs(h["t"] - p) <= tol and h["low"] > -20.5]
    if not c:
        return t
    return bt(min(c, key=lambda h: abs(h["t"] - p))["t"])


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


# ---------- 1. COLD OPEN (0 - 4.06): tyrant colossus blow, chain snap
T = "gp_tyrant"
t_cold_hit = bt(56.87)
COLD = at(T, 0.0, bt(58.64), first(T, "swordSound"), t_cold_hit, sfx_allow=BOSS_SFX + r"|hoverCard", sfx=1.4, ambient=0.5)

# ---------- 2. LOOP (4.06 - 19.45): one readable turn, act 2 fight
G = "gp_mid"
g_ready = first(G, "ready", kind="mark")
g_sel = first(G, "selected", kind="mark")
g_play = first(G, "play", kind="mark")
g_res = first(G, "resolved", kind="mark")
g_end = first(G, "end_turn", kind="mark")
g_hit = impacts(G, g_play, g_res + 30)[0]
g_eatk = first(G, "enemyAttack", after=g_end, default=g_end + 90)
L1 = seg(G, bt(58.64), bt(62.50), g_ready + 30 - 232, sfx_allow=GP_SFX, sfx=1.2, ambient=0.8)
L2 = at(G, bt(62.50), bt(70.25), g_hit, bt(66.37), sfx_allow=GP_SFX, sfx=1.3, ambient=0.8)
L3 = seg(G, bt(70.25), bt(74.03), edl[L2]["b"], sfx_allow=GP_SFX + r"|sceneRustle", sfx=1.3, ambient=0.8)

# ---------- 3. WORLD (19.45 - 38.88): act openings with their own music, creatures
WORLD = []
WMUS = []
W_EDGES = [bt(p) for p in (74.03, 77.97, 81.84, 85.71, 89.61, 93.46)]
W_PLAN = [("c14_intro_a2", 180, 2, 2.0), ("c14_intro_a4", 180, 4, 0.5), ("c14_intro_a3", 180, 3, 3.0), ("CREATURES", 0, 3, None),
          ("c14_intro_a6", 180, 6, 0.5)]
# (creature, start sfx, frames after the start sfx where the shot begins)
ENTR = [("storm_griffin", "entrance_storm_griffin_start", 85), ("fallen_angel", "entrance_fallen_angel_start", 105),
        ("ice_wyrm", "entrance_ice_wyrm_rise", 50)]
CREAT = []
for k, (take, a, act, mfrom) in enumerate(W_PLAN):
    t0, t1 = W_EDGES[k], W_EDGES[k + 1]
    if take == "CREATURES":
        step = (t1 - t0) / len(ENTR)
        for j, (eid, code, lead) in enumerate(ENTR):
            tk = "entr_" + eid
            evs = [f for f, c in events(tk) if c.startswith(code)]
            f0 = evs[0] if evs else first(tk, "handoff", kind="mark", default=200)
            s0, s1 = round(t0 + j * step, 3), round(t0 + (j + 1) * step, 3) if j < len(ENTR) - 1 else t1
            CREAT.append(seg(tk, s0, s1, f0 + lead, sfx_allow=ENTR_SFX, sfx=1.2, ambient=1.0))
        WORLD.append(CREAT[0])
        continue
    WORLD.append(seg(take, t0, t1, a, sfx_allow=ACT_SFX, sfx=1.3, ambient=1.2))
    WMUS.append((act, mfrom, t0, t1))
# a3 music keeps playing through the creatures shot
WMUS = [(act, mf, t0, (W_EDGES[4] if act == 3 else t1)) for act, mf, t0, t1 in WMUS]

# ---------- 4. ESCALATION (38.88 - 49.93)
t_taut = bt(95.44)
TYR = at(T, bt(93.46), t_taut + 0.6, first(T, "tyrantChainTaut"), t_taut, sfx_allow=BOSS_SFX, sfx=1.4, ambient=0.6)
TYR2 = seg(T, TIMES[TYR][1], bt(97.24), first(T, "tyrantChainSnapMech") - 20, sfx_allow=BOSS_SFX, sfx=1.4, ambient=0.6)
M = "gp_monarch"
t_mcut = bt(99.29)
MON = at(M, bt(97.24), t_mcut, first(M, "monarchStrike"), t_mcut - 0.25, sfx_allow=BOSS_SFX + r"|Blizzard", sfx=1.3, ambient=0.6)
m_ice = [f for f, c in events(M) if c == "impactIceMonarch" and f > first(M, "end_turn", kind="mark")]
MON2 = seg(M, t_mcut, bt(101.27), m_ice[-1] - 15 if len(m_ice) < 3 else m_ice[1] - 15,
           sfx_allow=BOSS_SFX + r"|deckStart", sfx=1.4, ambient=0.6)
Q = "c14_maiden"
GATE = seg(Q, bt(101.27), 48.6, first(Q, "castleGateMagic") - 4, sfx_allow=AMB + r"|castle|[gG]ate", sfx=1.5, ambient=1.6,
           tr=tr("dissolve", 0.25))
t_fall = bt(105.10)
SIL_SEG = seg(Q, 48.6, 49.93, 716, sfx_allow=AMB + r"|boss|maiden", sfx=0.7, ambient=0.7, tr=tr("dissolve", 0.35))

# ---------- 5. CLIMAX: the Astrolabe Maiden, 4 phases
REVEAL = at(Q, 49.93, bt(108.95) - 1.44, first(Q, "maidenStarFall"), t_fall, sfx_allow=BOSS_SFX, sfx=0.75, ambient=0.8)
shifts = [f for f, c in events(Q) if c == "maidenPhaseShift"]
P2 = at(Q, TIMES[REVEAL][1], bt(112.83) - 1.07, shifts[0], bt(108.95), sfx_allow=BOSS_SFX, sfx=0.45, ambient=0.6)
P3 = at(Q, TIMES[P2][1], bt(116.86) - 1.0, shifts[1], bt(112.83), sfx_allow=BOSS_SFX, sfx=1.3, ambient=0.6)
P4 = at(Q, TIMES[P3][1], 63.92, shifts[2], bt(116.86), sfx_allow=BOSS_SFX, sfx=1.3, ambient=0.6)
q_launch = first(Q, "buttonClick", after=first(Q, "lethal_ready", kind="mark"))
q_fire = first(Q, "impactFire", after=q_launch)
q_kill = first(Q, "dead", kind="mark") - 1
t_lc = bt(119.65)
LETH = at(Q, 63.92, t_lc, q_fire, t_lc - 0.17, sfx_allow=BOSS_SFX, sfx=1.4, ambient=0.5)
t_kill = bt(120.58)
LETH2 = at(Q, t_lc, t_kill, q_kill + 1, t_kill, sfx_allow=BOSS_SFX, sfx=1.5, ambient=0.5)
HOLD_N = 5
HOLD = len(edl)
edl.append({"src": Q, "a": q_kill + 1, "b": q_kill + 2, "speed": 1.0 / HOLD_N, "mute": True, "fx": {"flash_in": HOLD_N / 60.0}})
TIMES.append((q60(t_kill), q60(t_kill + HOLD_N / 60.0)))
DEATH_T1 = 71.6
DEATH = seg(Q, TIMES[HOLD][1], DEATH_T1, q_kill + 2, sfx_allow=BOSS_SFX + r"|death|Death|Thud|Burst|Feather|Dawn|Ring|Voice",
            sfx=1.4, ambient=0.6, fx={"shake": (0.0, 0.4, 9)})
q_halo = first(Q, "bossRevealSting", after=q_kill)
END_FILM = 73.8
HALO = at(Q, DEATH_T1, END_FILM, q_halo, END_FILM - 1.2, sfx_allow=BOSS_SFX + r"|reward|Reveal|rare|holo", sfx=1.2, ambient=0.6,
          tr=tr("dissolve", 0.35))

# ---------- 6. TITLE + WISHLIST, button
edl.append({"kind": "black", "dur": 0.3, "tr": tr("glitch", 0.3)})
TIMES.append((q60(END_FILM), q60(END_FILM + 0.3)))
STING = len(edl)
edl.append({"src": "brand:logo_sting", "a": 0, "b": 390, "mute": True})
STING_T0 = END_FILM + 0.3
TIMES.append((q60(STING_T0), q60(STING_T0 + 6.5)))
BTN_T0 = STING_T0 + 6.5
m_shatter = first(M, "bossFrostShatter")
BUTTON = at(M, BTN_T0, BTN_T0 + 2.0, m_shatter, BTN_T0 + 5 / 60, sfx_allow=BOSS_SFX + r"|death|Death|Thud|Shatter", sfx=1.5, ambient=0.6)
edl.append({"kind": "black", "dur": 0.5})
TIMES.append((q60(BTN_T0 + 2.0), q60(BTN_T0 + 2.5)))

# ---------- text (approved list only)
TEXTS = [
    (seg_t(L1, 0.25), 3.3, "A ROGUELIKE DECKBUILDER", None, 0.17),
    (seg_t(L2, 3.95), 3.4, "145 LIVING CARDS.", None, 0.17),
    (seg_t(WORLD[0], 0.25), 3.4, "6 ACTS.", None, 0.80),
    (seg_t(CREAT[0], 0.2), W_EDGES[4] - TIMES[CREAT[0]][0] - 0.35, "42 CREATURES.", None, 0.80),
    (seg_t(TYR, 0.08), TIMES[TYR][1] - TIMES[TYR][0] - 0.12, "EVERY BOSS", "BREAKS THE RULES.", 0.17),
    (seg_t(TYR2, 0.05), TIMES[TYR2][1] - TIMES[TYR2][0] - 0.1, "CHAINS.", None, 0.17),
    (seg_t(MON2, 0.05), TIMES[MON2][1] - TIMES[MON2][0] - 0.1, "FROST.", None, 0.17),
    (seg_t(LETH, 0.04), t_kill - 63.92 - 0.1, "BREAK THEM BACK.", None, 0.17),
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
overlays.append({"kind": "label", "text": "WISHLIST ON STEAM", "x": 0.5, "y": 0.80, "scale": 5, "t": seg_t(STING, 3.6), "dur": 2.9, "fade": 0.3})

hits = [frame_t(COLD, first(T, "swordSound"))]
hits += [frame_t(L2, g_hit)]
hits += [seg_t(LETH2, t_kill - TIMES[LETH2][0])]

# ---------- sound
logo_sfx = [{"path": "audio/sfx/boot-vortex.mp3", "t": seg_t(STING, 0.0), "db": -15}]
logo_sfx += [{"path": "audio/sfx/joker-tick.mp3", "t": seg_t(STING, 1.34 + 0.125 * k), "db": -17, "pitch": 1.0 + 0.06 * k} for k in range(8)]
logo_sfx += [{"path": "audio/sfx/boot-electric.mp3", "t": seg_t(STING, 2.30), "db": -8},
             {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(STING, 2.62), "db": -3}]
logo_sfx += [{"path": "audio/sfx/menu-hover.mp3", "t": seg_t(STING, 3.02 + 0.075 * i), "db": -19, "pitch": 1.1} for i in range(len(TITLE))]
logo_sfx += [{"path": "audio/sfx/forge-reveal.mp3", "t": seg_t(STING, 4.15), "db": -13},
             {"path": "audio/sfx/event-choice-seal.mp3", "t": seg_t(STING, 4.30), "db": -11}]
logo_sfx += [{"path": "audio/sfx/effect-chime.mp3", "t": seg_t(STING, tq), "db": -17, "pitch": pq}
             for tq, pq in ((4.7, 1.2), (5.25, 1.3), (5.7, 1.4), (6.1, 1.5))]

SIL = -90
W0, W1 = W_EDGES[0], W_EDGES[-1]
G0 = TIMES[GATE][0]
LIFT = float(os.environ.get("C14_LIFT", "3.0"))
def _ramp(t):
    return -4 + LIFT + 6.0 * (t - t_fall) / (63.9 - t_fall)


spine = [(0.0, -1), (W0 - 0.03, -1), (W0, SIL), (W1 - 0.02, SIL), (W1, 0 + LIFT * 0.3), (G0, 0 + LIFT * 0.3),
         (G0 + 0.9, -12), (48.45, -40), (48.6, SIL), (t_fall - 0.03, SIL), (t_fall, -4 + LIFT)] + [(t, _ramp(t) + d) for t, d in ((54.25, 0), (54.4, -4), (55.5, -4), (55.9, 0))] + [(63.9, 2 + LIFT),
         (t_kill - 0.32, 2 + LIFT), (t_kill - 0.04, -9), (t_kill + 0.01, 2 + LIFT), (t_kill + 0.6, -8), (t_kill + 1.3, SIL), (200, SIL)]
LOGO_HIT = STING_T0 + 2.62
E_T0 = t_kill + 1.0
end_env = [(E_T0, -34), (E_T0 + 3.0, -12), (LOGO_HIT - 0.4, -1), (LOGO_HIT, 1), (LOGO_HIT + 2.5, -3), (BTN_T0 - 0.25, -6),
           (BTN_T0 - 0.02, SIL), (200, SIL)]
MUSIC_LIST = [{"path": MUSIC, "from": OFF, "t": 0.0, "env": spine},
              {"path": MUSIC, "from": 19.92 - (LOGO_HIT - E_T0), "t": E_T0, "env": end_env}]
for act, mfrom, t0, t1 in WMUS:
    MUSIC_LIST.append({"path": "audio/music/music-act%d.mp3" % act, "from": mfrom, "t": t0,
                       "env": [(t0, -30), (t0 + 0.06, 0), (t1 - 0.06, 0), (t1, SIL), (t1 + 1, SIL)]})

STINGERS = [{"path": "audio/sfx/boss/boss_land_impact.mp3", "t": t_kill, "db": 6},
            {"path": "audio/sfx/boot-impact.mp3", "t": t_kill, "db": 4},
            {"path": "audio/sfx/boss/boss_land_impact.mp3", "t": W1, "db": -4},
            {"path": "audio/sfx/boot-impact.mp3", "t": t_fall, "db": -6},
            {"path": "audio/sfx/boot-impact.mp3", "t": END_FILM, "db": -6}] + logo_sfx

NAME = "runemoire_trailer_c14"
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
        "sfx_boost": {r"castleGate": 4, r"bossRevealSting|bossLandImpact": 2, r"maidenPhaseShift|maidenStarFall|maidenDawn": 3,
                      r"actIntroChime": 2, r"entrance_": 2},
        "sfx_gain": 0.65,
        "ambient_gain": 0.5,
    },
}

SECTIONS = [("cold", 0, L1), ("loop", L1, WORLD[0]), ("world", WORLD[0], TYR), ("escalation", TYR, REVEAL),
            ("climax", REVEAL, STING - 1), ("end", STING - 1, len(edl))]


def report():
    for i, s in enumerate(edl):
        a, b = TIMES[i]
        p = a + OFF
        near = min(BEATS["hits"], key=lambda h: abs(h["t"] - p))
        print("%2d %6.3f %6.3f %-18s a=%-5s b=%-5s beat %.2f (%+.0f f, low %.1f)" % (
            i, a, b, s.get("src", s.get("kind")), s.get("a", ""), s.get("b", ""), near["t"] - OFF, (near["t"] - p) * 60, near["low"]))
    total = TIMES[-1][1]
    print("total %.3f kill %.3f (%.1f%%)" % (total, t_kill, 100 * t_kill / total))


if __name__ == "__main__":
    report()
