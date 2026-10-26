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
CARD_SFX = r"card|impact|sword|armor|joker|combo|effect|orb|seal|reveal|rare|flip|holo|materialize|strength|debuff|heal|enemy|hurt|poison|entrance_|^pl:|^wx:|scene"
ENTR_SFX = r"entrance_|sting_|crow|^wx:|^pl:|scene|enemy|wing|land|roar|thunder|lightning|strike|rustle|stone|howl|cackle|laugh|hop|splash|ice|frost|snow|bat|blood|fire|ember|hiss|growl|impact"
BOSS_SFX = r"crow|boss|gate|door|impact|enemy|roar|wing|blink|feather|land|reveal|^pl:|^wx:|card|combo|sword|joker|orb|heal|debuff|burn|fire|scene"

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

cuts_p = []


def add(src, p_from, p_to, a=None, end=None, speed=1.0, fps=60.0, **kw):
    n = nf(p_to - p_from, speed, fps)
    if end is not None:
        a = end - n
    seg = c(src, a, a + n, **kw)
    if speed != 1.0:
        seg["speed"] = speed
    edl.append(seg)
    cuts_p.append(p_from)
    return len(edl) - 1


FORK1 = add("fork_a1", 17.00, 20.50, a=100, sfx_allow=AMB, ambient=1.6, tr=tr("dissolve", 0.4))
ROAD = add("night_a1", 20.50, onset(23.99), a=60, speed=1.5, sfx_allow=AMB, ambient=2.2, tr=tr("dissolve", 0.6))
ACTS = len(edl)
FORK2 = add("fork_a2", onset(23.99), onset(26.11), a=100, sfx_allow=AMB, ambient=2.4, tr=tr("glitch_soft", 0.14))
FORK3 = add("fork_a3", onset(26.11), onset(29.17), a=100, sfx_allow=AMB, ambient=2.4, tr=tr("glitch_soft", 0.14))
FORK4 = add("fork_a4", onset(29.17), 31.40, a=150, sfx_allow=AMB, ambient=2.4, tr=tr("glitch_soft", 0.14))
FORK5 = add("fork_a5", 31.40, DROP1, a=100, sfx_allow=AMB, ambient=2.4, tr=tr("glitch_soft", 0.14))

def anchored(src, p_from, p_to, f_anchor, p_anchor, speed=1.0, **kw):
    a = f_anchor - nf(p_anchor - p_from, speed)
    return add(src, p_from, p_to, a=a, speed=speed, **kw)


def beat(eid, code, default):
    return first("entr_" + eid, "entrance_%s_%s" % (eid, code), default=default)


def emark(eid, code, default):
    return mark("entr_" + eid, code, default=default)


E1 = anchored("entr_storm_griffin", DROP1, onset(38.62), emark("storm_griffin", "handoff", 627) + nf(0.5), onset(38.62),
              sfx=1.1, ambient=1.2, sfx_allow=ENTR_SFX, tr=tr("flash", 0.2))
E2 = anchored("entr_hellhound", onset(38.62), onset(40.85), beat("hellhound", "stop", 409), 40.85 - 0.6,
              sfx=1.1, ambient=1.2, sfx_allow=ENTR_SFX, tr=tr("glitch_soft", 0.12))
E3 = anchored("entr_ice_wyrm", onset(40.85), onset(44.20), beat("ice_wyrm", "rise", 447), 40.85 + 1.0,
              sfx=1.1, ambient=1.2, sfx_allow=ENTR_SFX, tr=tr("glitch_soft", 0.12))
E4 = anchored("entr_fallen_angel", onset(44.20), onset(48.03), beat("fallen_angel", "start", 381) + nf(2.55), onset(45.74),
              sfx=1.1, ambient=1.2, sfx_allow=ENTR_SFX, tr=tr("glitch_soft", 0.12))

dclick = first("deck8", "buttonClick", after=mark("deck8", "ready"), default=600)
dimp = impacts("deck8", dclick, dclick + 600)
DSP = 1.0
if dimp:
    DSP = max(0.8, min(1.3, ((dimp[0] - dclick) / 60.0) / (48.57 - 48.03)))
DECK = anchored("deck8", onset(48.03), 52.55, dclick - 6, 48.03, speed=DSP, sfx_allow=CARD_SFX, ambient=0.5, tr=tr("glitch_soft", 0.12))
dimp_seg = impacts("deck8", edl[DECK]["a"], edl[DECK]["b"])

gate = first("boss8", "castleGateOpen")
sting = first("boss8", "bossRevealSting", after=gate)
if sting <= gate:
    sting = gate + 451
BSP = ((sting - gate) / 60.0) / (DROP2 - 53.91)
DOOR = add("boss8", 52.55, DROP2, end=sting, speed=BSP, sfx_allow=BOSS_SFX, sfx=1.35, ambient=1.3, tr=tr("dissolve", 0.45))
REVEAL = add("boss8", DROP2, 61.20, a=sting, sfx_allow=BOSS_SFX, ambient=1.0)
HALLS = len(edl)
add("4k:hall2_lich", 61.20, 62.11, a=40, fps=30.0, mute=True, tr=tr("zoom", 0.12))
add("4k:hall3_tyrant", 62.11, 64.80, a=30, fps=30.0, mute=True, tr=tr("zoom", 0.12))
fclicks = frames("boss8", "buttonClick", after=sting)
fclick = fclicks[0] if fclicks else sting + 300
fimp = impacts("boss8", fclick, fclick + 400)
f_start = (fimp[0] if fimp else fclick + 35) - nf(66.00 - 64.80)
FIGHT = add("boss8", 64.80, END_P, a=f_start, sfx_allow=BOSS_SFX, sfx=1.15, ambient=0.8, tr=tr("flash", 0.16))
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
    {"kind": "rune", "t": seg_t(FORK1, 0.3), "dur": 3.0, "text": "SIX ACTS.", "sub": "ONE ROAD TO THE CASTLE.", "pos": "top", "fade": 0.5},
    {"kind": "rune", "t": seg_t(E1, 0.4), "dur": 2.6, "text": "EVERY ENEMY HAS ITS OWN ENTRANCE.", "pos": "top", "fade": 0.4},
    {"kind": "rune", "t": seg_t(DECK, 0.1), "dur": 2.4, "text": "BUILD A LIVING DECK.", "pos": "top", "fade": 0.4},
    {"kind": "rune", "t": seg_t(DOOR, 0.1), "dur": 2.3, "text": "EVERY BOSS IS A PUZZLE.", "pos": "top", "fade": 0.45},
    {"kind": "rune", "t": seg_t(FIGHT, 0.05), "dur": 2.4, "text": "YOUR CARDS DECIDE WHAT SURVIVES.", "pos": "top", "fade": 0.35},
    {"kind": "label", "text": "WISHLIST ON STEAM", "x": 0.5, "y": 0.80, "scale": 5, "t": seg_t(STING, 4.3), "dur": 2.2, "fade": 0.3},
    {"kind": "label", "text": "TOWER LICH", "x": 0.5, "y": 0.86, "scale": 5, "t": seg_t(HALLS, 0.06), "dur": 0.8, "fade": 0.08},
    {"kind": "label", "text": "ABYSS TYRANT", "x": 0.5, "y": 0.86, "scale": 5, "t": seg_t(HALLS + 1, 0.06), "dur": 1.2, "fade": 0.1},
]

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

punches = [pt(DROP1), pt(DROP2), pt(61.20), pt(62.11), pt(64.80), pt(48.03), pt(38.62), pt(40.85), pt(44.20)]

act_whoosh = [{"path": "audio/sfx/boot-electric.mp3", "t": seg_t(i), "db": -19} for i in (FORK2, FORK3, FORK4, FORK5)]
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
        "stingers": act_whoosh + logo_sfx + [
            {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(E1), "db": -7},
            {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(REVEAL), "db": -4},
        ],
        "sfx_boost": {r"castleGateOpen": 7, r"bossRevealSting|bossLandImpact": 3, r"entrance_": 2},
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
        rng = "%d-%d x%.3f" % (s["a"], s["b"], s.get("speed", 1.0)) if "src" in s else ""
        print("%2d %6.2f %-22s %s" % (i, starts[i], s.get("src", s.get("kind")), rng))
    print("total %.2f s | musica entra em %.2f | drop1 %.2f | reveal %.2f" % (t, starts[WORLD], starts[WORLD] + DROP1 - P0, starts[WORLD] + DROP2 - P0))
    print("deck: click %d impactos %s speed %.3f | porta: gate %d sting %d speed %.3f | luta: click %d impactos %s" % (dclick, dimp_seg, DSP, gate, sting, BSP, fclick, fimp))


if __name__ == "__main__":
    report()
