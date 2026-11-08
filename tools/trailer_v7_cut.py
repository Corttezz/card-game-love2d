import json
import os

T4 = "build/trailer/music/trailer_T4.wav"
BEAT = 0.6
B = 36
DROP = 59.97
MID = (0.5, 0.5)

CARD_SFX = r"card|impact|sword|armor|joker|combo|effect|orb|seal|reveal|rare|discover|flip|forge|holo|materialize|strength|debuff|heal|enemyAttack|enemyHit|hurt"
BOSS_SFX = r"crow|boss|gate|door|impact|enemy|roar|wing|blink|feather|land|reveal|^pl:|^wx:|card|combo|sword|joker|orb|heal|debuff"
AMB = r"^wx:|^pl:|^amb|scene|bootTvPowerOn"

SRC = os.environ.get("TRAILER_SRC") or os.path.join(os.environ.get("APPDATA", ""), "LOVE", "card-game-trailer-v7", "trailer")


def events(shot):
    out = []
    p = os.path.join(SRC, "audio.jsonl")
    if not os.path.exists(p):
        return out
    for line in open(p, encoding="utf-8"):
        try:
            e = json.loads(line)
        except Exception:
            continue
        if e.get("shot") == shot and e.get("kind") == "sfx":
            out.append((e["f"], e["code"]))
    return out


def frames(shot, code, after=0):
    return [f for f, c in events(shot) if c == code and f >= after]


def first(shot, code, after=0, default=0):
    fs = frames(shot, code, after)
    return fs[0] if fs else default


def c(src, a, b, **kw):
    d = {"src": src, "a": a, "b": b}
    d.update(kw)
    return d


def tr(kind, d):
    return {"type": kind, "d": d}


def nb(n):
    return int(round(n * B))


edl = [c("poweron", 40, 40 + 4 * B, sfx_allow=AMB, ambient=1.0, bezel=False)]
WORLD = len(edl)
edl.append(c("fork_a1", 0, 3 * B, sfx_allow=AMB, ambient=1.6, tr=tr("dissolve", 0.35)))
ACTS = len(edl)
edl.append(c("night_a1", 80, 80 + nb(2 * 1.5), speed=1.5, sfx_allow=AMB, ambient=2.2, tr=tr("glitch_soft", 0.15)))
for act in (2, 3, 4, 5, 6):
    edl.append(c("fork_a%d" % act, 120, 120 + 3 * B, sfx_allow=AMB, ambient=2.4, tr=tr("glitch_soft", 0.15)))
DECK = len(edl)

def impacts(shot, a, b):
    return [f for f, cd in events(shot) if cd.startswith("impact") and a <= f < b]


click1 = first("deck", "buttonClick")
click2 = first("deck", "buttonClick", after=click1 + 1)
SP1 = 0.917
BF = int(round(B * SP1))
pre1 = min(7 * BF, (click1 // BF) * BF)
edl.append(c("deck", click1 - pre1, click1 + 8 * BF, speed=SP1, sfx_allow=CARD_SFX, ambient=0.35, tr=tr("flash", 0.22)))
T1 = len(edl) - 1
imp1 = impacts("deck", edl[T1]["a"], edl[T1]["b"])
pre2 = 2 * B
edl.append(c("deck", click2 - pre2, click2 + 3 * B, sfx_allow=CARD_SFX, ambient=0.35, tr=tr("glitch_soft", 0.15)))
T2 = len(edl) - 1
imp2 = impacts("deck", edl[T2]["a"], edl[T2]["b"])
ARSENAL = len(edl)
for k in range(1, 7):
    edl.append(c("card_%d" % k, 20, 20 + 2 * B, sfx_allow=CARD_SFX, ambient=0,
                 tr=tr("zoom" if k % 2 else "glitch_soft", 0.14)))

sting = first("boss5", "bossRevealSting")
gate = first("boss5", "castleGateOpen")
DOOR = len(edl)
edl.append(c("boss5", sting - 13 * B, sting, sfx_allow=BOSS_SFX, sfx=1.25, ambient=1.3, tr=tr("dissolve", 0.5)))
REVEAL = len(edl)
edl.append(c("boss5", sting, sting + 2 * B, sfx_allow=BOSS_SFX, ambient=1.0))
HALLS = len(edl)
for hid in ["hall2_lich", "hall3_tyrant", "hall4_ice", "hall5_heart"]:
    edl.append(c("4k:" + hid, 40, 67, mute=True, tr=tr("zoom", 0.15)))
FIGHT = len(edl)
fclicks = frames("boss5", "buttonClick", after=sting)
fclick = fclicks[-1] if fclicks else sting + 300
fa = fclick - 45
fimp = impacts("boss5", fa, fa + 8 * B)
edl.append(c("boss5", fa, fa + 8 * B, sfx_allow=BOSS_SFX, sfx=1.1, ambient=0.8, tr=tr("flash", 0.18)))
edl.append({"kind": "black", "dur": 0.4, "tr": tr("glitch", 0.3)})
STING = len(edl)
edl.append(c("brand:logo_sting", 0, 390, mute=True))


def plan_t(i):
    t = 0.0
    for s in edl[:i]:
        if "src" in s:
            fps = 30.0 if s["src"].startswith(("4k:", "ai:", "orig:")) else 60.0
            t += (s["b"] - s["a"]) / fps / s.get("speed", 1.0)
        else:
            t += s["dur"]
    return t


OFFSET = DROP - plan_t(REVEAL)


def seg_t(i, off=0.0):
    return "seg:%d%+.3f" % (i, off)


def frame_t(i, src_frame):
    return seg_t(i, (src_frame - edl[i]["a"]) / 60.0 / edl[i].get("speed", 1.0))


overlays = [
    {"kind": "rune", "t": seg_t(WORLD, 0.25), "dur": 3.2, "text": "SIX ACTS.", "sub": "ONE ROAD TO THE CASTLE.", "pos": "top", "fade": 0.5},
    {"kind": "rune", "t": seg_t(DECK, 0.1), "dur": 2.6, "text": "BUILD A LIVING DECK.", "pos": "top", "fade": 0.4},
    {"kind": "rune", "t": seg_t(ARSENAL, 0.05), "dur": 2.8, "text": "YOUR CARDS DECIDE WHAT SURVIVES.", "pos": "top", "fade": 0.4},
    {"kind": "rune", "t": seg_t(DOOR, 0.1), "dur": 2.3, "text": "EVERY BOSS IS A PUZZLE.", "pos": "top", "fade": 0.45},
    {"kind": "label", "text": "WISHLIST ON STEAM", "x": 0.5, "y": 0.80, "scale": 5,
     "t": seg_t(STING, 4.3), "dur": 2.2, "fade": 0.3},
]
for i, name in enumerate(["TOWER LICH", "ABYSS TYRANT", "WINTER MONARCH", "ROT COLOSSUS"]):
    overlays.append({"kind": "label", "text": name, "x": 0.5, "y": 0.86, "scale": 5,
                     "t": seg_t(HALLS + i, 0.08), "dur": 0.78, "fade": 0.08})

hits = [frame_t(T1, f) for f in imp1] + [frame_t(T2, f) for f in imp2] + [frame_t(FIGHT, f) for f in fimp]
punches = [seg_t(HALLS + i) for i in range(4)] + [seg_t(REVEAL)] + [seg_t(ARSENAL + k) for k in range(6)]

act_whoosh = [{"path": "audio/sfx/boot-electric.mp3", "t": seg_t(ACTS + i), "db": -19} for i in range(1, 6)]

CUTS = {
    "grimoire_trailer_v7": {
        "upscale4k": True,
        "bezel": True,
        "punch": 0.03,
        "edl": edl,
        "overlays": overlays,
        "punches": punches,
        "hits": hits,
        "music": [
            {"path": T4, "from": OFFSET, "t": 0.0,
             "env": [(0.0, -9), (seg_t(ACTS), -5), (seg_t(DECK), 0), (frame_t(DOOR, gate - 30), 0),
                     (frame_t(DOOR, gate + 20), -8), (seg_t(REVEAL, -0.05), -8), (seg_t(REVEAL), 0)]},
        ],
        "stingers": act_whoosh + [
            {"path": "audio/sfx/boot-card-whoosh.mp3", "t": seg_t(DECK), "db": -12},
            {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(REVEAL), "db": -4},
            {"path": "audio/sfx/boot-electric.mp3", "t": seg_t(STING, 2.55), "db": -6},
            {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(STING, 2.62), "db": -3},
        ],
        "sfx_boost": {r"castleGateOpen": 5, r"bossRevealSting|bossLandImpact": 3},
        "sfx_gain": 0.6,
        "ambient_gain": 0.5,
    },
}
