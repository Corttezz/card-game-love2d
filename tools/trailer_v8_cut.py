import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T4 = "build/trailer/music/trailer_T4.wav"
BEATS = json.load(open(os.path.join(ROOT, "build", "trailer", "music", "trailer_T4_beats.json"), encoding="utf-8"))
P0 = 16.0
DROP1 = 33.60
DROP2 = 59.94
END_P = 68.20

AMB = r"^wx:|^pl:|^amb|scene|bootTvPowerOn"
CARD_SFX = r"card|impact|sword|armor|joker|combo|effect|orb|seal|reveal|rare|flip|holo|materialize|strength|debuff|heal|enemy|hurt|poison|entrance_|sting_|^pl:|^wx:|scene"
ENTR_SFX = r"entrance_|sting_|crow|^wx:|^pl:|scene|enemy|wing|land|roar|thunder|lightning|strike|rustle|stone|howl|cackle|laugh|hop|splash|ice|frost|snow|bat|blood|fire|ember|hiss|growl|impact"
BOSS_SFX = r"crow|boss|[gG]ate|[dD]oor|impact|enemy|roar|wing|blink|feather|land|reveal|^pl:|^wx:|card|combo|sword|joker|orb|heal|debuff|burn|fire|scene"

SRC = os.environ.get("TRAILER_SRC") or os.path.join(os.environ.get("APPDATA", ""), "LOVE", "card-game-trailer-v8", "trailer")


def events(shot, kind="sfx"):
    out = []
    p = os.path.join(SRC, "audio.jsonl")
    if not os.path.exists(p):
        return out
    for line in open(p, encoding="utf-8"):
        try:
            e = json.loads(line)
        except Exception:
            continue
        if e.get("shot") == shot and e.get("kind") == kind:
            out.append((e["f"], e["code"]))
    return out


def frames(shot, code, after=0, kind="sfx"):
    return [f for f, c in events(shot, kind) if c == code and f >= after]


def first(shot, code, after=0, default=0, kind="sfx"):
    fs = frames(shot, code, after, kind)
    return fs[0] if fs else default


def mark(shot, code, default=0):
    return first(shot, code, kind="mark", default=default)


HIT_RX = ("impact", "swordSound", "armorSound")


def impacts(shot, a, b):
    return [f for f, cd in events(shot) if cd.startswith(HIT_RX) and a <= f < b]


def onset(p, pw=0.6, tol=0.3):
    best = None
    for h in BEATS["hits"]:
        if h["power"] >= pw and abs(h["t"] - p) <= tol and (best is None or abs(h["t"] - p) < abs(best - p)):
            best = h["t"]
    return best if best is not None else p


def c(src, a, b, **kw):
    d = {"src": src, "a": int(round(a)), "b": int(round(b))}
    d.update(kw)
    return d


def tr(kind, d):
    return {"type": kind, "d": d}


def nf(secs, speed=1.0, fps=60.0):
    return int(round(secs * fps * speed))


edl = [c("poweron", 30, 210, sfx_allow=AMB, ambient=1.0, bezel=False)]
WORLD = len(edl)
edl.append(c("poweron", 210, 210 + nf(17.00 - P0), sfx_allow=AMB, ambient=1.0))


def add(src, p_from, p_to, a=None, end=None, speed=1.0, fps=60.0, **kw):
    n = nf(p_to - p_from, speed, fps)
    if end is not None:
        a = end - n
    seg = c(src, a, a + n, **kw)
    if speed != 1.0:
        seg["speed"] = speed
    edl.append(seg)
    return len(edl) - 1


def anchored(src, p_from, p_to, f_anchor, p_anchor, speed=1.0, **kw):
    a = f_anchor - nf(p_anchor - p_from, speed)
    return add(src, p_from, p_to, a=a, speed=speed, **kw)


def quote(text, p_from, p_to, **kw):
    seg = {"kind": "quote", "text": text, "source": " ", "dur": round(p_to - p_from, 3)}
    seg.update(kw)
    edl.append(seg)
    return len(edl) - 1


def beat(eid, code, default):
    return first("entr_" + eid, "entrance_%s_%s" % (eid, code), default=default)


def emark(eid, code, default):
    return mark("entr_" + eid, code, default=default)


FORK1 = add("fork_a1", 17.00, 19.50, a=100, sfx_allow=AMB, ambient=1.6, tr=tr("dissolve", 0.4))

dclick = first("deck8", "buttonClick", after=mark("deck8", "ready"), default=830)
dimp = impacts("deck8", dclick, dclick + 600)
DECK = anchored("deck8", 19.50, onset(29.17), dclick, onset(23.99), sfx_allow=CARD_SFX, sfx=1.1, ambient=0.6,
                tr=tr("dissolve", 0.5))
dimp_seg = impacts("deck8", edl[DECK]["a"], edl[DECK]["b"])

FORK2 = add("fork_a2", onset(29.17), 31.40, a=120, sfx_allow=AMB, ambient=2.4, tr=tr("glitch_soft", 0.14))
FORK4 = add("fork_a4", 31.40, DROP1, a=150, sfx_allow=AMB, ambient=2.4, tr=tr("glitch_soft", 0.14))

HALLS = len(edl)
HALL_PLAN = [
    ("hall1_carrion", DROP1, onset(34.61), 60, "CARRION KING"),
    ("hall2_lich", onset(34.61), onset(35.24), 40, "TOWER LICH"),
    ("hall3_tyrant", onset(35.24), 36.67, 30, "ABYSS TYRANT"),
    ("hall4_ice", 36.67, onset(38.62), 40, "WINTER MONARCH"),
    ("hall5_heart", onset(38.62), onset(39.43), 120, "ROT COLOSSUS"),
]
for k, (hid, pa, pb, fa0, _) in enumerate(HALL_PLAN):
    add("4k:" + hid, pa, pb, a=fa0, fps=30.0, mute=True, tr=tr("flash" if k == 0 else "zoom", 0.16 if k == 0 else 0.1))
hall_err = sum((s["b"] - s["a"]) / 30.0 for s in edl[HALLS:]) - (HALL_PLAN[-1][2] - DROP1)
edl[-1]["b"] -= int(round(hall_err * 30))

E1 = anchored("entr_storm_griffin", onset(39.43), onset(43.42), emark("storm_griffin", "handoff", 627) + nf(0.5), onset(43.42),
              sfx=1.1, ambient=1.2, sfx_allow=ENTR_SFX, tr=tr("glitch_soft", 0.14))
E2 = anchored("entr_fallen_angel", onset(43.42), onset(45.74), beat("fallen_angel", "start", 381) + nf(2.55), onset(45.74),
              sfx=1.1, ambient=1.2, sfx_allow=ENTR_SFX, tr=tr("glitch_soft", 0.12))
E3 = anchored("entr_ice_wyrm", onset(45.74), onset(48.03), beat("ice_wyrm", "rise", 447), 45.74 + 0.4,
              sfx=1.1, ambient=1.2, sfx_allow=ENTR_SFX, tr=tr("glitch_soft", 0.12))

Q1 = quote("Two cards, one road. Everything else is earned.", onset(48.03), onset(50.54), tr=tr("glitch", 0.25))
Q2 = quote("The castle never moves. You do.", onset(50.54), onset(52.83))

gate = first("boss8", "castleGateOpen")
sting = first("boss8", "bossRevealSting", after=gate)
if sting <= gate:
    sting = gate + 451
BSP = ((sting - gate) / 60.0) / (DROP2 - 53.91)
DOOR = add("boss8", onset(52.83), DROP2, end=sting, speed=BSP, sfx_allow=BOSS_SFX, sfx=1.35, ambient=1.3, tr=tr("dissolve", 0.3))
REVEAL = add("boss8", DROP2, onset(61.20), a=sting, sfx_allow=BOSS_SFX, ambient=1.0)
fclicks = frames("boss8", "buttonClick", after=sting)
fclick = fclicks[0] if fclicks else sting + 300
fimp = impacts("boss8", fclick, fclick + 400)
FIGHT = anchored("boss8", onset(61.20), END_P, fimp[0] if fimp else fclick + 26, onset(66.00),
                 sfx_allow=BOSS_SFX, sfx=1.15, ambient=0.8)
edl.append({"kind": "black", "dur": 0.3, "tr": tr("glitch", 0.3)})
STING = len(edl)
edl.append(c("brand:logo_sting", 0, 390, mute=True))


def seg_t(i, off=0.0):
    return "seg:%d%+.3f" % (i, off)


def pt(p):
    return seg_t(WORLD, p - P0)


def frame_t(i, src_frame):
    fps = 30.0 if edl[i]["src"].startswith("4k:") else 60.0
    return seg_t(i, (src_frame - edl[i]["a"]) / fps / edl[i].get("speed", 1.0))


overlays = [
    {"kind": "rune", "t": seg_t(FORK1, 0.2), "dur": 2.3, "text": "SIX ACTS.", "sub": "ONE ROAD TO THE CASTLE.", "pos": "top", "fade": 0.4},
    {"kind": "rune", "t": seg_t(DECK, 0.5), "dur": 2.6, "text": "BUILD A LIVING DECK.", "pos": "top", "fade": 0.4},
    {"kind": "rune", "t": seg_t(E1, 0.4), "dur": 2.6, "text": "YOUR CARDS DECIDE WHAT SURVIVES.", "pos": "top", "fade": 0.4},
    {"kind": "rune", "t": seg_t(DOOR, 0.1), "dur": 2.3, "text": "EVERY BOSS IS A PUZZLE.", "pos": "top", "fade": 0.45},
    {"kind": "label", "text": "WISHLIST ON STEAM", "x": 0.5, "y": 0.80, "scale": 5, "t": seg_t(STING, 4.3), "dur": 2.2, "fade": 0.3},
]
for k, (_, pa, pb, _, name) in enumerate(HALL_PLAN):
    overlays.append({"kind": "label", "text": name, "x": 0.5, "y": 0.86, "scale": 5,
                     "t": seg_t(HALLS + k, 0.05), "dur": max(0.3, pb - pa - 0.08), "fade": 0.06})

hits = []
last = -9
for h in BEATS["hits"]:
    p = h["t"]
    if p < DROP1 - 0.01 or 54.2 < p < DROP2 - 0.01 or p > END_P:
        continue
    if h["power"] < 0.8 or p - last < 0.34:
        continue
    hits.append(pt(p))
    last = p
hits += [frame_t(DECK, f) for f in dimp_seg]

punches = [pt(DROP1), pt(DROP2)] + [pt(pa) for _, pa, _, _, _ in HALL_PLAN[1:]] + [pt(onset(39.43)), pt(onset(43.42)), pt(onset(45.74)), pt(onset(61.20))]

act_whoosh = [{"path": "audio/sfx/boot-electric.mp3", "t": seg_t(i), "db": -19} for i in (FORK2, FORK4)]
hall_whoosh = [{"path": "audio/sfx/boot-card-whoosh.mp3", "t": seg_t(HALLS + k), "db": -16, "pitch": 1.0 + 0.05 * k} for k in range(1, 5)]
logo_sfx = [{"path": "audio/sfx/boot-vortex.mp3", "t": seg_t(STING, 0.0), "db": -15}]
logo_sfx += [{"path": "audio/sfx/joker-tick.mp3", "t": seg_t(STING, 1.34 + 0.125 * k), "db": -17, "pitch": 1.0 + 0.06 * k} for k in range(8)]
logo_sfx += [
    {"path": "audio/sfx/boot-electric.mp3", "t": seg_t(STING, 2.30), "db": -8},
    {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(STING, 2.62), "db": -3},
]
logo_sfx += [{"path": "audio/sfx/menu-hover.mp3", "t": seg_t(STING, 3.02 + 0.075 * i), "db": -19, "pitch": 1.1} for i in range(8)]
logo_sfx += [
    {"path": "audio/sfx/forge-reveal.mp3", "t": seg_t(STING, 4.15), "db": -13},
    {"path": "audio/sfx/event-choice-seal.mp3", "t": seg_t(STING, 4.30), "db": -11},
]
logo_sfx += [{"path": "audio/sfx/effect-chime.mp3", "t": seg_t(STING, tq), "db": -17, "pitch": pq}
             for tq, pq in ((4.7, 1.2), (5.25, 1.3), (5.7, 1.4), (6.1, 1.5))]
quote_sfx = [
    {"path": "audio/sfx/boot-electric.mp3", "t": seg_t(Q1), "db": -12},
    {"path": "audio/sfx/boot-electric.mp3", "t": seg_t(Q2), "db": -14, "pitch": 0.9},
]

CUTS = {
    "grimoire_trailer_v8": {
        "upscale4k": True,
        "bezel": True,
        "punch": 0.03,
        "edl": edl,
        "overlays": overlays,
        "punches": punches,
        "hits": hits,
        "music": [
            {"path": T4, "from": P0, "t": seg_t(WORLD),
             "env": [(seg_t(WORLD), -16), (seg_t(WORLD, 0.6), -5), (seg_t(FORK1), 0),
                     (frame_t(DOOR, gate - 6), 0), (frame_t(DOOR, gate + 24), -7),
                     (seg_t(REVEAL, -0.04), -7), (seg_t(REVEAL), 0)]},
        ],
        "stingers": act_whoosh + hall_whoosh + logo_sfx + quote_sfx + [
            {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(HALLS), "db": -6},
            {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(REVEAL), "db": -4},
        ],
        "sfx_boost": {r"castleGateOpen": 6, r"bossRevealSting|bossLandImpact": 3, r"entrance_": 2},
        "sfx_gain": 0.65,
        "ambient_gain": 0.5,
    },
}


def report():
    starts, t = [], 0.0
    for s in edl:
        starts.append(t)
        if "src" in s:
            fps = 30.0 if s["src"].startswith(("4k:", "ai:", "orig:")) else 60.0
            t += (s["b"] - s["a"]) / fps / s.get("speed", 1.0)
        else:
            t += s["dur"]
    for i, s in enumerate(edl):
        rng = "%d-%d x%.3f" % (s["a"], s["b"], s.get("speed", 1.0)) if "src" in s else ("%.2fs" % s["dur"])
        print("%2d %6.2f %-22s %s" % (i, starts[i], s.get("src", s.get("kind")), rng))
    print("total %.2f s | musica entra em %.2f | drop1 %.2f | reveal %.2f" % (t, starts[WORLD], starts[WORLD] + DROP1 - P0, starts[WORLD] + DROP2 - P0))
    print("deck: click %d golpes %s | porta: gate %d sting %d speed %.3f | luta: click %d golpes %s" % (dclick, dimp_seg, gate, sting, BSP, fclick, fimp))


if __name__ == "__main__":
    report()
