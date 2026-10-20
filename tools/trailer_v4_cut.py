T4 = "build/trailer/music/trailer_T4.wav"
T1 = "build/trailer/music/trailer_T1.wav"
HAND = (0.45, 0.80)
MID = (0.5, 0.5)
UP = (0.5, 0.45)

CARD_SFX = r"card|impact|sword|armor|joker|combo|effect|orb|pack|seal|reveal|rare|discover|flip|forge|holo|materialize"
BOSS_SFX = r"crow|boss|gate|door|impact|enemy|death|roar|^wx:"


def c(src, a, b, **kw):
    d = {"src": src, "a": a, "b": b}
    d.update(kw)
    return d


def st(seg, inn=0.0, out=0.0):
    fx = dict(seg.get("fx", {}))
    if inn:
        fx["static_in"] = inn
    if out:
        fx["static_out"] = out
    seg["fx"] = fx
    return seg


BEASTS = [
    ("harvest_reaper", "HARVEST REAPER"), ("spectral_knight", "SPECTRAL KNIGHT"),
    ("storm_griffin", "STORM GRIFFIN"), ("abyss_watcher", "ABYSS WATCHER"),
    ("obsidian_sentinel", "OBSIDIAN SENTINEL"), ("ice_wyrm", "ICE WYRM"),
    ("glacier_knight", "GLACIER KNIGHT"), ("spore_mother", "SPORE MOTHER"),
    ("mire_hag", "MIRE HAG"), ("dullahan", "DULLAHAN"),
    ("fallen_angel", "FALLEN ANGEL"), ("blood_duke", "BLOOD DUKE"),
]
HALLS = [("hall2_lich", "TOWER LICH"), ("hall3_tyrant", "ABYSS TYRANT"),
         ("hall4_ice", "WINTER MONARCH"), ("hall5_heart", "ROT COLOSSUS"),
         ("hall6_eclipse", "ECLIPSE QUEEN")]

AMB = {"sfx_allow": r"^wx:|bootTvPowerOn", "ambient": 1.6}

edl = []
edl.append(c("poweron", 30, 433, **AMB))
for act, a, b in [(2, 60, 330), (3, 60, 330), (4, 60, 330), (5, 50, 380), (6, 60, 330)]:
    edl.append(st(c("walk_a%d" % act, a, b, **AMB), inn=0.14))
A_END = len(edl)

edl += [
    st(c("cards_close", 480, 840, z=1.55, c=HAND, sfx_allow=CARD_SFX, ambient=0.3), inn=0.12),
    c("inspect", 45, 228, z=1.1, c=(0.47, 0.5), sfx_allow=CARD_SFX, ambient=0),
    c("inspect", 280, 463, z=1.1, c=(0.47, 0.5), sfx_allow=CARD_SFX, ambient=0, fx={"static_in": 0.08}),
    c("inspect", 515, 698, z=1.1, c=(0.47, 0.5), sfx_allow=CARD_SFX, ambient=0, fx={"static_in": 0.08}),
    st(c("shop", 180, 323, z=1.05, c=MID, sfx_allow=CARD_SFX, ambient=0.3), inn=0.1),
    c("pack_arcana", 0, 260, z=1.1, c=MID, sfx_allow=CARD_SFX, ambient=0),
    c("reward", 560, 809, z=1.2, c=MID, sfx_allow=CARD_SFX, ambient=0.3),
    c("cards_close", 840, 1120, z=1.35, c=MID, sfx_allow=CARD_SFX, ambient=0.3, fx={"flash_in": 0.1}),
]
BEAST0 = len(edl)
for eid, _ in BEASTS:
    edl.append(c("beast_" + eid, 20, 92, z=1.2, c=UP, mute=True))
APPROACH = len(edl)
edl += [
    st(c("boss_carrion3", 400, 690, z=1.05, c=UP, sfx_allow=BOSS_SFX, ambient=1.0), inn=0.15),
    c("boss_carrion3", 690, 1020, z=1.1, c=MID, sfx_allow=BOSS_SFX, sfx=1.3, ambient=1.2),
]
DROP = len(edl)
edl.append(c("boss_carrion3", 1020, 1140, z=1.1, c=MID, mute=True, fx={"flash_in": 0.12, "shake": (0, 0.4, 10)}))
HALL0 = len(edl)
for hid, _ in HALLS:
    edl.append(c("orig:" + hid, 48, 77, mute=True, fx={"flash_in": 0.06}))
FIN = len(edl)
edl += [
    c("finale", 1290, 1500, z=1.05, c=MID, sfx_allow=BOSS_SFX, sfx=0.6, fx={"flash_in": 0.08}),
    c("finale", 2040, 2300, z=1.25, c=MID, sfx_allow=CARD_SFX, sfx=0.6),
    c("finale", 2340, 2600, z=1.1, c=MID, sfx_allow=BOSS_SFX, sfx=0.7, fx={"shake": (0, 0.6, 12)}),
    c("finale", 2690, 2770, sfx_allow=r"boot|tv|power", sfx=1.0),
    {"kind": "black", "dur": 0.8},
]
STING = len(edl)
edl.append(c("brand:logo_sting", 0, 390, noframe=True, mute=True))

overlays = [
    {"t": "seg:%d+0.6" % (A_END - 1), "dur": 3.4, "text": "SIX ACTS", "sub": "ONE ROAD TO THE CASTLE"},
    {"t": "seg:%d+0.3" % A_END, "dur": 3.2, "text": "\"A CURSED LITTLE WORLD WORTH GETTING LOST IN.\"",
     "sub": "PLACEHOLDER QUOTE", "pos": "top", "scale": 3},
    {"t": "seg:%d+0.4" % (A_END + 1), "dur": 3.0, "text": "BUILD A LIVING DECK"},
    {"t": "seg:%d+0.2" % (A_END + 3), "dur": 2.6, "text": "JOKERS. RELICS. PACKS."},
    {"t": "seg:%d+0.1" % BEAST0, "dur": 2.2, "text": "A BESTIARY OF THE CURSED", "pos": "top"},
    {"t": "seg:%d+0.5" % APPROACH, "dur": 3.2, "text": "\"EVERY BOSS FEELS LIKE A NEW PUZZLE.\"",
     "sub": "PLACEHOLDER QUOTE", "pos": "top", "scale": 3},
    {"t": "seg:%d+0.1" % HALL0, "dur": 2.6, "text": "SIX BOSSES", "pos": "top"},
    {"t": "seg:%d+0.1" % (HALL0 + 3), "dur": 2.4, "text": "SIX RULES", "pos": "top"},
    {"kind": "label", "text": "WISHLIST ON STEAM", "x": 0.5, "y": 0.80, "scale": 5,
     "t": "seg:%d+4.3" % STING, "dur": 2.2, "fade": 0.3},
]
for i, (_, name) in enumerate(BEASTS):
    overlays.append({"kind": "label", "text": name, "x": 0.5, "y": 0.84, "scale": 4,
                     "t": "seg:%d+0.04" % (BEAST0 + i), "dur": 1.12, "fade": 0.08})
for i, (_, name) in enumerate(HALLS):
    overlays.append({"kind": "label", "text": name, "x": 0.5, "y": 0.82, "scale": 5,
                     "t": "seg:%d+0.04" % (HALL0 + i), "dur": 1.1, "fade": 0.08})

CUTS = {
    "grimoire_trailer_v4": {
        "frame": True,
        "edl": edl,
        "overlays": overlays,
        "music": [
            {"path": T4, "from": 4.5, "t": "seg:%d" % A_END,
             "env": [("seg:%d" % A_END, -18), ("seg:%d+1.5" % A_END, 0),
                     ("seg:%d-0.3" % (FIN), 0), ("seg:%d+0.4" % (FIN), -45)]},
            {"path": T1, "from": 88.06, "t": "seg:%d" % FIN,
             "env": [("seg:%d" % FIN, -6), ("seg:%d+0.3" % FIN, 0), ("seg:%d+3" % STING, 0),
                     ("seg:%d+6.5" % STING, -30)]},
        ],
        "stingers": [
            {"path": "audio/sfx/boot-impact.mp3", "t": "seg:%d" % DROP, "db": -2},
            {"path": "audio/sfx/castle-gate-open.mp3", "t": "seg:%d+0.2" % (APPROACH + 1), "db": -6},
            {"path": "audio/sfx/boot-impact.mp3", "t": "seg:%d" % FIN, "db": -4},
            {"path": "audio/sfx/boot-electric.mp3", "t": "seg:%d+2.55" % STING, "db": -6},
            {"path": "audio/sfx/boot-impact.mp3", "t": "seg:%d+2.62" % STING, "db": -3},
        ],
        "sfx_gain": 0.7,
        "ambient_gain": 0.6,
    },
}
