import json
import os
from store_art import TITLE

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.environ.get("TRAILER_SRC") or os.path.join(os.environ.get("APPDATA", ""), "LOVE", "card-game-trailer-c11", "trailer")
VERSION = "rei"
SHOP = os.environ.get("C13_SHOP", "1") == "1"
BEATS = json.load(open(os.path.join(ROOT, "build", "trailer", "music", "c11_%s_beats.json" % VERSION), encoding="utf-8"))
MUSIC = os.path.join(ROOT, BEATS["src"])
M_IN = 12.6
P0 = {"tirano": 21.0, "rei": 36.0}[VERSION]

AMB = r"^wx:|^pl:|^amb|scene|bootTvPowerOn"
CARD_SFX = r"card[SP]|impact|sword|armor|joker|combo|effect|orb|reveal|rare|flip|holo|materialize|strength|debuff|heal|enemy|hurt|poison|^pl:|^wx:|scene"
ENTR_SFX = r"entrance_|sting_|crow|^wx:|^pl:|scene|enemy|wing|land|roar|thunder|lightning|strike|rustle|stone|howl|cackle|laugh|hop|splash|ice|frost|snow|bat|blood|fire|ember|hiss|growl|impact"
BOSS_SFX = r"crow|boss|[gG]ate|[dD]oor|impact|enemy|roar|wing|blink|feather|land|reveal|^pl:|^wx:|card[SP]|combo|sword|joker|orb|heal|debuff|burn|fire|scene"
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


def first(shot, code, after=0, default=0, kind="sfx"):
    fs = [f for f, c in events(shot, kind) if c == code and f >= after]
    return fs[0] if fs else default


def impacts(shot, a, b):
    return [f for f, cd in events(shot) if cd.startswith(HIT_RX) and a <= f < b]


SHIFT_T = 1e9
SHIFT = 0.0


def p_of(t):
    return t - M_IN + P0 - (SHIFT if t >= SHIFT_T - 1e-6 else 0.0)


def t_of(p):
    t = p - P0 + M_IN
    return t + SHIFT if t + SHIFT >= SHIFT_T - 1e-6 and p - P0 + M_IN >= SHIFT_T - SHIFT - 1e-6 else t


def strong(t, tol=0.45):
    if t < M_IN + 0.3:
        return t
    p = p_of(t)
    best = None
    for h in BEATS["hits"]:
        if abs(h["t"] - p) > tol:
            continue
        score = h["x"] * (1 + max(0.0, h["bass"]) / 6.0) * (1 - 0.6 * abs(h["t"] - p) / tol)
        if best is None or score > best[0]:
            best = (score, h["t"])
    return round(t_of(best[1]), 3) if best else t


def rank1(t, tol=0.6, win=1.0):
    p = p_of(t)
    best = None
    for h in BEATS["hits"]:
        if abs(h["t"] - p) > tol or h["bass"] < 4 or h["x"] < 5:
            continue
        near = [k for k in BEATS["hits"] if abs(k["t"] - h["t"]) <= win]
        if max(near, key=lambda k: k["x"] * (1 + max(0, k["bass"]) / 6))["t"] != h["t"]:
            continue
        sc = h["x"] * (1 + h["bass"] / 6) - 2 * abs(h["t"] - p)
        if best is None or sc > best[0]:
            best = (sc, h["t"])
    return round(t_of(best[1]), 3) if best else strong(t)


def bass_hit(t, tol=0.35):
    p = p_of(t)
    c = [h for h in BEATS["hits"] if abs(h["t"] - p) <= tol and h["x"] >= 4]
    if not c:
        return strong(t)
    h = max(c, key=lambda h: h["bass"] + h["x"] / 3 - 4 * abs(h["t"] - p))
    return round(t_of(h["t"]), 3)


def snap(t, tol=0.35, xmin=3.0):
    if t < M_IN + 0.3:
        return t
    p = p_of(t)
    best = None
    for h in BEATS["hits"]:
        if h["x"] < xmin or abs(h["t"] - p) > tol:
            continue
        score = abs(h["t"] - p) - (0.12 if h["bass"] >= 3 else 0)
        if best is None or score < best[0]:
            best = (score, h["t"])
    return round(t_of(best[1]), 3) if best else t


edl = []
TIMES = []


def seg(src, t0, t1, a, fps=60.0, speed=1.0, **kw):
    n = int(round((t1 - t0) * fps * speed))
    d = {"src": src, "a": int(round(a)), "b": int(round(a)) + n}
    if speed != 1.0:
        d["speed"] = speed
    d.update(kw)
    edl.append(d)
    TIMES.append((t0, t1))
    return len(edl) - 1


def tr(kind, d):
    return {"type": kind, "d": d}


PLAN = {}

seg("poweron", 0.0, 3.0, 30, sfx_allow=AMB, ambient=3.0, bezel=False)
WORLD = seg("poweron", 3.0, 5.0, 210, sfx_allow=AMB, ambient=3.0)
t = 5.0
ACTS = []
for k, take in enumerate(("night_a2", "night_a3", "night_a4", "night_a5", "night_a6")):
    t1 = snap(t + 2.3) if t + 2.3 > M_IN else t + 2.3
    ACTS.append(seg(take, t, t1, 90, sfx_allow=AMB, ambient=3.0, tr=tr("dissolve", 0.2)))
    t = t1
ACT_END = t

CARD_T0 = ACT_END
D = "cards_c11f"
dclick = first(D, "buttonClick", after=first(D, "ready", kind="mark"))
dimp = impacts(D, dclick, dclick + 300)
hit_t = strong(CARD_T0 + 3.0)
CA_T1 = strong(hit_t + 3.9)
DECK = seg(D, CARD_T0, CA_T1, dimp[0] - (hit_t - CARD_T0) * 60, sfx_allow=CARD_SFX, sfx=2.2, ambient=0.6, tr=tr("flash", 0.18))
kclick2 = first(D, "buttonClick", after=dimp[-1] + 60)
khit = impacts(D, kclick2, kclick2 + 200)[0]
kh_t = strong(CA_T1 + 0.9)
CARD_T1 = round(kh_t + 0.25, 3)
DECKB = seg(D, CA_T1, CARD_T1, khit - (kh_t - CA_T1) * 60, sfx_allow=CARD_SFX + r"|death|Death", sfx=2.2, ambient=0.6)
COLL_T1 = snap(CARD_T1 + 3.0)
COLL = seg("collection2", CARD_T1, COLL_T1, 30, speed=1.4, sfx_allow=r"^$", mute=True, tr=tr("glitch_soft", 0.14))
CARD1_T1 = strong(COLL_T1 + 1.1)
CARDA = seg("card_2", COLL_T1, CARD1_T1, 40, mute=True, tr=tr("flash", 0.12))
CARD2_T1 = strong(CARD1_T1 + 1.1)
CARDB = seg("card_4", CARD1_T1, CARD2_T1, 40, mute=True)
COLL_T1 = CARD2_T1
SHOPSEG = None
if SHOP:
    SHOP_T1 = round(COLL_T1 + 4.0, 3)
    SHOPSEG = seg("shop_arrive", COLL_T1, SHOP_T1, 90, sfx_allow=r"^pl:|card[DS]|cardDiscovered|hoverCard|shopOpen", sfx=1.1, ambient=1.6,
                  tr=tr("dissolve", 0.5))
    XF = 0.5
    SHIFT_T = round(SHOP_T1 - XF, 3)
    XO = 1.8
    REPLAY = float(os.environ.get("C13_REPLAY", "2.8"))
    SHIFT = round((SHOP_T1 - XF) - (TIMES[SHOPSEG][0] + XO) + REPLAY, 3)
    COLL_T1 = SHOP_T1

ENTR = []
t = COLL_T1
TAKE = {"cursed_scarecrow": "entr_cursed_scarecrow_c13", "fallen_angel": "entr_fallen_angel_c13"}
for eid, code, kind, lead, dur in (("cursed_scarecrow", "entrance_cursed_scarecrow_wake", "sfx", 0.55, 2.6),
                                     ("storm_griffin", "entrance_storm_griffin_start", "sfx", 0.25, 2.3),
                                     ("fallen_angel", "entrance_fallen_angel_start", "sfx", -0.6, 3.2),
                                     ("ice_wyrm", "entrance_ice_wyrm_rise", "sfx", 0.35, 2.3)):
    t1 = snap(t + dur)
    if eid == "ice_wyrm":
        t1 = rank1(t + dur, tol=1.0)
    tk = TAKE.get(eid, "entr_" + eid)
    f = first(tk, code, kind=kind, default=400)
    ENTR.append(seg(tk, t, t1, f - lead * 60, sfx_allow=ENTR_SFX, sfx=1.15, ambient=1.2,
                    tr=tr("dissolve", 0.45) if (SHOP and not ENTR) else tr("glitch_soft", 0.12)))
    t = t1
ENTR_END = t

HALLS = []
HALL_PLAN = [("hall1_carrion", 60, "CARRION KING"), ("hall2_lich", 40, "TOWER LICH"), ("hall3_tyrant", 30, "ABYSS TYRANT"),
             ("hall4_ice", 40, "WINTER MONARCH"), ("hall5_heart", 120, "ROT COLOSSUS")]
for k, (hid, fa0, _) in enumerate(HALL_PLAN):
    t1 = strong(t + 1.2)
    HALLS.append(seg("4k:" + hid, t, t1, fa0, fps=30.0, mute=True, tr=tr("flash", 0.14) if k == 0 else None))
    t = t1
for i in HALLS:
    if edl[i].get("tr") is None:
        edl[i].pop("tr")
HALL_END = t

FSFX = float(os.environ.get("C13C_FSFX", "1.0"))
B = "c11boss"
gate = first(B, "castleGateOpen")
sting = first(B, "bossRevealSting", after=gate)
APPR = seg(B, HALL_END, round(HALL_END + 2.4, 3), 10, sfx_allow=AMB, ambient=4.0, tr=tr("dissolve", 0.5))
APPR_T1 = TIMES[APPR][1]
DOOR_A = 570
DOOR_T1 = round(APPR_T1 + 2.0, 3)
DOOR = seg(B, APPR_T1, DOOR_T1, DOOR_A, sfx_allow=BOSS_SFX, sfx=1.3, ambient=0.8, tr=tr("dissolve", 0.4))
REV_A = 700
REV_T1 = strong(DOOR_T1 + (sting + 138 - REV_A) / 60.0)
REVEAL = seg(B, DOOR_T1, REV_T1, REV_A, sfx_allow=BOSS_SFX, ambient=0.8, tr=tr("dissolve", 0.3))
fclick = first(B, "buttonClick", after=sting)
fimp = impacts(B, fclick, fclick + 300)
FIGHT_T0 = REV_T1
fh = strong(FIGHT_T0 + 0.9)
FA_T1 = strong(fh + 0.9)
FIGHT = seg(B, FIGHT_T0, FA_T1, fimp[0] - (fh - FIGHT_T0) * 60, sfx_allow=BOSS_SFX, sfx=1.2 * FSFX, ambient=0.6)
fh2 = strong(FA_T1 + 0.5)
FB_T1 = strong(fh2 + 0.9)
FIGHTB = seg(B, FA_T1, FB_T1, edl[FIGHT]["b"], sfx_allow=BOSS_SFX, sfx=1.2 * FSFX, ambient=0.6)
dives = [f for f, c in events(B) if c == "enemyAttack"]
tick = first(B, "impactFire", after=dives[-1])
cr_a = dives[0] - 18
CROW_SP = 1.8
need = (tick + 40 - cr_a) / 60.0 / CROW_SP
CR_T1 = strong(FB_T1 + need + 0.15)
_step = 0.3
while CR_T1 - FB_T1 < need:
    CR_T1 = strong(FB_T1 + need + _step)
    _step += 0.2
CROWS = seg(B, FB_T1, CR_T1, cr_a, speed=CROW_SP, sfx_allow=BOSS_SFX + r"|enemyAttack", sfx=1.2 * FSFX, ambient=0.6)
kclick = first(B, "buttonClick", after=dives[-1])
kill = first(B, "swordSound", after=kclick)
KILL_T0 = CR_T1
kt = strong(KILL_T0 + 1.6)
HOLD_N = 5
KILL_T1 = strong(kt + 3.2, tol=0.4)
KILLSEG = seg(B, KILL_T0, kt, kill - (kt - KILL_T0) * 60, sfx_allow=BOSS_SFX + r"|death|Death|Thud|Burst", sfx=1.6, ambient=0.6)
_kf = edl[KILLSEG]["b"] + 3
HOLD = len(edl)
edl.append({"src": B, "a": _kf, "b": _kf + 1, "speed": 1.0 / HOLD_N, "mute": True, "fx": {"flash_in": HOLD_N / 60.0}})
TIMES.append((kt, round(kt + HOLD_N / 60.0, 3)))
KILLB = seg(B, round(kt + HOLD_N / 60.0, 3), KILL_T1, _kf + 1, sfx_allow=BOSS_SFX + r"|death|Death|Thud|Burst", sfx=1.3, ambient=0.6,
            fx={"shake": (0.0, 0.35, 10)})
FIGHT_TXT = KILLSEG
FIGHT_T1 = KILL_T1
END_FILM = FIGHT_T1
edl.append({"kind": "black", "dur": 0.3, "tr": tr("glitch", 0.3)})
TIMES.append((END_FILM, END_FILM + 0.3))
STING = len(edl)
edl.append({"src": "brand:logo_sting", "a": 0, "b": 390, "mute": True})
edl.append({"kind": "black", "dur": 0.1})
TIMES.append((END_FILM + 0.3, END_FILM + 6.8))
TIMES.append((END_FILM + 6.8, END_FILM + 6.9))


def seg_t(i, off=0.0):
    return "seg:%d%+.3f" % (i, off)


def frame_t(i, f):
    s = edl[i]
    fps = 30.0 if s["src"].startswith("4k:") else 60.0
    return seg_t(i, (f - s["a"]) / fps / s.get("speed", 1.0))


TEXTS = [
    (seg_t(WORLD, 0.3), 4.2, "SIX ACTS.", "ONE ROAD TO THE CASTLE."),
    (seg_t(DECK, 0.3), 3.4, "BUILD A LIVING DECK.", None),
    (seg_t(COLL, 0.15), 2.9, "EVERY CARD COMES ALIVE.", None),
    (seg_t(ENTR[0], 0.25), 3.6, "A BESTIARY OF THE CURSED.", None),
    (seg_t(HALLS[0], 0.05), HALL_END - TIMES[HALLS[0]][0] - 0.1, "SIX BOSSES.", None),
    (seg_t(CROWS, 0.9), kt - TIMES[CROWS][0] - 0.95, "ONE HAND CAN BREAK A KING.", None),
]
overlays = []
for tt, dur, text, sub in TEXTS:
    o = {"kind": "rune", "t": tt, "dur": dur, "text": text, "pos": "top", "y": 0.17, "band": 225, "fade": 0.22,
         "scale": 10 if sub else max(6, min(12, 1700 // (len(text) * 8)))}
    if sub:
        o["sub"] = sub
    overlays.append(o)
overlays.append({"kind": "label", "text": "WISHLIST ON STEAM", "x": 0.5, "y": 0.80, "scale": 5, "t": seg_t(STING, 4.3), "dur": 2.2, "fade": 0.3})
for k, (_, _, name) in enumerate(HALL_PLAN):
    a, b = TIMES[HALLS[k]]
    overlays.append({"kind": "label", "text": name, "x": 0.5, "y": 0.84, "scale": 7,
                     "t": seg_t(HALLS[k], 0.05), "dur": max(0.3, b - a - 0.08), "fade": 0.06})

hits = [frame_t(k, f) for k in (DECK, DECKB) for f in impacts(D, edl[k]["a"], edl[k]["b"])]
hits += [frame_t(k, f) for k in (FIGHT, FIGHTB) for f in impacts(B, edl[k]["a"], edl[k]["b"])]
hits += [frame_t(k, f) for k in (KILLSEG, KILLB) for f in impacts(B, edl[k]["a"], edl[k]["b"])]
hits += [seg_t(i) for i in HALLS[1:]]

logo_sfx = [{"path": "audio/sfx/boot-vortex.mp3", "t": seg_t(STING, 0.0), "db": -15}]
logo_sfx += [{"path": "audio/sfx/joker-tick.mp3", "t": seg_t(STING, 1.34 + 0.125 * k), "db": -17, "pitch": 1.0 + 0.06 * k} for k in range(8)]
logo_sfx += [{"path": "audio/sfx/boot-electric.mp3", "t": seg_t(STING, 2.30), "db": -8},
             {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(STING, 2.62), "db": -3}]
logo_sfx += [{"path": "audio/sfx/menu-hover.mp3", "t": seg_t(STING, 3.02 + 0.075 * i), "db": -19, "pitch": 1.1} for i in range(len(TITLE))]
logo_sfx += [{"path": "audio/sfx/forge-reveal.mp3", "t": seg_t(STING, 4.15), "db": -13},
             {"path": "audio/sfx/event-choice-seal.mp3", "t": seg_t(STING, 4.30), "db": -11}]
logo_sfx += [{"path": "audio/sfx/effect-chime.mp3", "t": seg_t(STING, tq), "db": -17, "pitch": pq}
             for tq, pq in ((4.7, 1.2), (5.25, 1.3), (5.7, 1.4), (6.1, 1.5))]
hall_whoosh = [{"path": "audio/sfx/boot-card-whoosh.mp3", "t": seg_t(HALLS[k]), "db": -16, "pitch": 1.0 + 0.05 * k} for k in range(1, 5)]
act_whoosh = [{"path": "audio/sfx/boot-electric.mp3", "t": seg_t(i), "db": -22} for i in ACTS[2:]]

M_FROM = P0
H0 = TIMES[HALLS[0]][0]
H_LAST = TIMES[HALLS[-1]][0]
D0 = TIMES[DOOR][0]
F0 = TIMES[FIGHT][0]
SIL = -90
A0 = TIMES[APPR][0]
FUP = float(os.environ.get("C13C_FUP", "8.0"))
KUP = float(os.environ.get("C13C_KUP", "1.5"))
FADE0, FADE1 = H_LAST, round(A0 + 1.3, 3)
CUP = float(os.environ.get("C13C_CUP", "2.0"))
env = [(M_IN, -30), (M_IN + 1.6, -8), (CARD_T0, 2.0 + CUP),
       (kh_t - 0.4, 2.0 + CUP), (kh_t - 0.06, -13), (kh_t + 0.45, -13), (kh_t + 0.9, 2.0 + CUP),
       (TIMES[ENTR[0]][0] - 0.6, 2.0 + CUP), (TIMES[ENTR[0]][0], -2), (H0 - 0.05, -2), (H0, 2),
       (FADE0, 2), (A0, -10), (A0 + 1.0, -40), (FADE1, SIL), (F0 - 0.04, SIL), (F0, 2 + FUP),
       (KILL_T0 - 0.5, 2 + FUP), (KILL_T0, -7 + KUP), (kt - 0.45, -9 + KUP), (kt - 0.42, -12), (kt - 0.3, -16), (kt + 0.7, -16), (kt + 1.4, -1),
       (END_FILM - 0.02, -1), (END_FILM + 0.25, -60), (END_FILM + 0.29, SIL), (END_FILM + 7.5, SIL)]
MUSIC_LIST = []
MUSIC_MAIN = [{"path": MUSIC, "from": M_FROM, "t": M_IN - 0.0, "env": env}]
if SHOP:
    S0, S1 = TIMES[SHOPSEG]
    env1 = [q for q in env if q[0] < S0 - 0.6] + [(S0 - 0.6, 2.0 + CUP), (S0 + 0.5, -3), (S0 + 1.3, -10), (S0 + XO, SIL), (S0 + 500, SIL)]
    env2 = [(S1 - XF, -26), (S1 - 0.1, -9), (S1 + 0.3, -2)] + [q for q in env if q[0] > S1 + 0.3]
    MUSIC_MAIN = [{"path": MUSIC, "from": M_FROM, "t": M_IN, "env": env1},
                  {"path": MUSIC, "from": M_FROM + (S0 + XO - M_IN) - REPLAY, "t": S1 - XF, "env": env2}]
    MUSIC_LIST.append({"path": "audio/music/music-shop.mp3", "from": 4.0, "t": S0 - 0.6,
                       "env": [(S0 - 0.6, -34), (S0 + 0.4, -3), (S0 + 0.9, -1), (S1 - XF, -1), (S1 - 0.05, -9), (S1 + 0.45, SIL), (S1 + 1, SIL)]})
env.sort(key=lambda q: q[0])
IMPACTS = [{"path": "audio/sfx/boss/boss_land_impact.mp3", "t": kt, "db": 8},
           {"path": "audio/sfx/boot-impact.mp3", "t": kt, "db": 6},
           {"path": "audio/sfx/boss/boss_land_impact.mp3", "t": kh_t, "db": 0},
           {"path": "audio/sfx/castle-gate-open.mp3", "t": D0 + 0.05, "db": 0},
           {"path": "audio/sfx/weather/wind-1.mp3", "t": A0 - 0.8, "db": -9},
           {"path": "audio/sfx/weather/night-crickets-1.mp3", "t": A0 + 0.2, "db": -12},
           {"path": "audio/sfx/weather/wind-1.mp3", "t": A0 + 1.6, "db": -12, "pitch": 0.95},
           {"path": "audio/sfx/boot-impact.mp3", "t": END_FILM, "db": -4},
           {"path": "audio/sfx/boss/boss_land_impact.mp3", "t": END_FILM, "db": -6}]

NAME = "runemoire_trailer_c13c"
CUTS = {
    NAME: {
        "bezel": True,
        "punch": 0.0,
        "edl": edl,
        "overlays": overlays,
        "punches": [],
        "hits": hits,
        "music": MUSIC_MAIN + MUSIC_LIST,
        "stingers": IMPACTS + logo_sfx + hall_whoosh + act_whoosh + [
            {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(HALLS[0]), "db": -6},
            {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(REVEAL, (sting - REV_A) / 60.0), "db": -4},
        ],
        "sfx_boost": {r"bootTvPowerOn": -9, r"castleGateOpen": 6, r"bossRevealSting|bossLandImpact": 3, r"entrance_": 2},
        "sfx_gain": 0.65,
        "ambient_gain": 0.5,
    },
}


def report():
    rows = []
    for i, s in enumerate(edl):
        a, b = TIMES[i]
        p = p_of(a)
        near = min(BEATS["hits"], key=lambda h: abs(h["t"] - p)) if a >= M_IN else None
        d = "" if near is None else "onset %.3f (%.1fx, bass %+.1f dB) %+.1f q" % (t_of(near["t"]), near["x"], near["bass"], (t_of(near["t"]) - a) * 60)
        rows.append("%2d %6.3f %6.3f %-22s %s" % (i, a, b, s.get("src", s.get("kind")), d))
    print("\n".join(rows))
    print("version", VERSION, "music in", M_IN, "track from", P0, "total", TIMES[-1][1])


if __name__ == "__main__":
    report()


def accent_table():
    out = []
    for k, i in enumerate(HALLS + [HALLS[-1] + 1]):
        t = TIMES[i][0]
        p = p_of(t)
        h = min(BEATS["hits"], key=lambda q: abs(q["t"] - p))
        near = sorted([q for q in BEATS["hits"] if abs(q["t"] - h["t"]) <= 1.0], key=lambda q: -q["x"] * (1 + max(0, q["bass"]) / 6))
        rank = [q["t"] for q in near].index(h["t"]) + 1
        rx = sorted([q for q in BEATS["hits"] if abs(q["t"] - h["t"]) <= 1.0], key=lambda q: -q["x"])
        out.append("| %s | %.3f | %+.1f q | %.1fx | %+.1f dB | %d de %d | %d |" % (edl[i]["src"], t, (t_of(h["t"]) - t) * 60, h["x"], h["bass"], rank, len(near), [q["t"] for q in rx].index(h["t"]) + 1))
    return out
