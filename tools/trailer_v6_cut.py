T4 = "build/trailer/music/trailer_T4.wav"
T1 = "build/trailer/music/trailer_T1.wav"
BEAT = 0.6
B = 36
MID = (0.5, 0.5)

CARD_SFX = r"card|impact|sword|armor|joker|combo|effect|orb|seal|reveal|rare|discover|flip|forge|holo|materialize|strength|debuff|heal|enemyAttack|enemyHit|hurt|pack"
BOSS_SFX = r"crow|boss|gate|door|impact|enemy|death|roar|wing|blink|feather|land|reveal|^pl:|^wx:|card|combo|sword|joker"
AMB = r"^wx:|^pl:|^amb|scene|bootTvPowerOn"


def c(src, a, b, **kw):
    d = {"src": src, "a": a, "b": b}
    d.update(kw)
    return d


def tr(kind, d):
    return {"type": kind, "d": d}


def beat_t(k):
    return 2.47 + BEAT * k


edl = [c("poweron", 40, 188, sfx_allow=AMB, ambient=1.0)]
ACTS = len(edl)
for i, (src, a) in enumerate([("night_a1", 80), ("fork_a2", 90), ("night_a3", 80),
                              ("fork_a4", 90), ("night_a5", 80), ("fork_a6", 90)]):
    edl.append(c(src, a, a + 4 * B, sfx_allow=AMB, ambient=2.6, tr=tr("glitch", 0.22) if i else tr("dissolve", 0.2)))
Q1 = len(edl)
edl.append({"kind": "quote", "text": "A cursed little world worth getting lost in.",
            "source": "PLACEHOLDER: PRESS", "dur": 4 * BEAT})
PLAY = len(edl)
edl += [
    c("cards_fast", 470, 470 + 4 * B, z=1.06, c=(0.5, 0.6), sfx_allow=CARD_SFX, ambient=0.3, tr=tr("flash", 0.25)),
    c("cards_fast", 630, 630 + 4 * B, z=1.12, c=MID, sfx_allow=CARD_SFX, ambient=0.3, tr=tr("zoom", 0.2)),
    c("cards_fast", 780, 780 + 4 * B, z=1.12, c=(0.5, 0.42), sfx_allow=CARD_SFX, ambient=0.3, tr=tr("glitch", 0.15)),
    c("cards_fast", 1220, 1220 + 4 * B, z=1.08, c=MID, sfx_allow=CARD_SFX, ambient=0.3, tr=tr("zoom", 0.2)),
    c("cards_fast", 1500, 1500 + 4 * B, z=1.12, c=(0.5, 0.45), sfx_allow=CARD_SFX, ambient=0.3, tr=tr("flash", 0.2)),
]
COL = len(edl)
edl.append(c("collection2", 150, 150 + 4 * B, sfx_allow=CARD_SFX, ambient=0, tr=tr("glitch", 0.2)))
CARDS = len(edl)
for k in range(1, 6):
    edl.append(c("card_%d" % k, 20, 20 + 3 * B, sfx_allow=CARD_SFX, ambient=0, tr=tr("zoom" if k % 2 else "glitch", 0.16)))
PACK = len(edl)
edl.append(c("pack_arcana", 0, 7 * B, sfx_allow=CARD_SFX, ambient=0, tr=tr("flash", 0.2)))
Q2 = len(edl)
edl.append({"kind": "quote", "text": "Every boss feels like a new puzzle.",
            "source": "PLACEHOLDER: PLAYTESTER", "dur": 4 * BEAT})
DOOR = len(edl)
edl.append(c("boss_carrion4", 498, 1015, sfx_allow=BOSS_SFX, sfx=1.3, ambient=1.2, tr=tr("dissolve", 0.5)))
DROP = len(edl)
edl.append(c("boss_carrion4", 1015, 1120, sfx_allow=BOSS_SFX, ambient=1.0))
HALLS = len(edl)
for hid in ["hall2_lich", "hall3_tyrant", "hall4_ice", "hall5_heart"]:
    edl.append(c("4k:" + hid, 40, 76, mute=True, tr=tr("zoom", 0.18)))
FIGHT = len(edl)
edl += [
    c("boss_carrion4", 1560, 1560 + 4 * B, z=1.1, c=MID, sfx_allow=BOSS_SFX, sfx=0.9, tr=tr("flash", 0.2)),
    c("boss_carrion4", 2240, 2500, sfx_allow=BOSS_SFX, sfx=1.0, tr=tr("dissolve", 0.3)),
    c("boss_carrion4", 2500, 2600, sfx_allow=r"boot|tv|power", sfx=1.0),
    {"kind": "black", "dur": 0.3},
]
STING = len(edl)
edl.append(c("brand:logo_sting", 0, 390, mute=True))

overlays = [
    {"t": "seg:%d+0.3" % (ACTS + 3), "dur": 4.2, "text": "SIX ACTS", "sub": "ONE ROAD TO THE CASTLE", "pos": "top"},
    {"t": "seg:%d+0.2" % PLAY, "dur": 2.2, "text": "BUILD A LIVING DECK", "pos": "top"},
    {"t": "seg:%d+0.2" % (PLAY + 3), "dur": 2.2, "text": "CHAIN COMBOS", "pos": "top"},
    {"t": "seg:%d+0.2" % COL, "dur": 2.2, "text": "137 LIVING CARDS", "pos": "top"},
    {"t": "seg:%d+0.3" % PACK, "dur": 2.6, "text": "JOKERS. RELICS. PACKS.", "pos": "top"},
    {"t": "seg:%d+0.05" % HALLS, "dur": 2.3, "text": "SIX BOSSES", "pos": "top"},
    {"t": "seg:%d+0.05" % (HALLS + 2), "dur": 2.3, "text": "SIX RULES", "pos": "top"},
    {"kind": "label", "text": "WISHLIST ON STEAM", "x": 0.5, "y": 0.80, "scale": 5,
     "t": "seg:%d+4.3" % STING, "dur": 2.2, "fade": 0.3},
]
for i, name in enumerate(["TOWER LICH", "ABYSS TYRANT", "WINTER MONARCH", "ROT COLOSSUS"]):
    overlays.append({"kind": "label", "text": name, "x": 0.5, "y": 0.86, "scale": 5,
                     "t": "seg:%d+0.12" % (HALLS + i), "dur": 1.0, "fade": 0.08})

punches = []
for k in range(29, 75, 2):
    punches.append(beat_t(k))
punches += ["seg:%d" % DROP] + ["seg:%d" % (HALLS + i) for i in range(4)] + ["seg:%d" % FIGHT]

act_whoosh = [{"path": "audio/sfx/boot-electric.mp3", "t": "seg:%d" % (ACTS + i), "db": -16}
              for i in range(1, 6)]

CUTS = {
    "grimoire_trailer_v6": {
        "upscale4k": True,
        "edl": edl,
        "overlays": overlays,
        "punches": punches,
        "music": [
            {"path": T4, "from": 4.5, "t": "seg:%d" % ACTS,
             "env": [("seg:%d" % ACTS, -9), ("seg:%d" % Q1, -6), ("seg:%d" % PLAY, 0),
                     ("seg:%d-0.2" % FIGHT, 0), ("seg:%d+2.0" % (FIGHT + 1), -40)]},
            {"path": T1, "from": 88.06, "t": "seg:%d" % (FIGHT + 1),
             "env": [("seg:%d" % (FIGHT + 1), -14), ("seg:%d+0.6" % (FIGHT + 1), -4), ("seg:%d+3" % STING, -2),
                     ("seg:%d+6.5" % STING, -30)]},
        ],
        "stingers": act_whoosh + [
            {"path": "audio/sfx/boot-impact.mp3", "t": "seg:%d" % DROP, "db": -3},
            {"path": "audio/sfx/boot-card-whoosh.mp3", "t": "seg:%d" % PLAY, "db": -10},
            {"path": "audio/sfx/pack-seal-break.mp3", "t": "seg:%d+0.45" % PACK, "db": -6},
            {"path": "audio/sfx/boot-electric.mp3", "t": "seg:%d+2.55" % STING, "db": -6},
            {"path": "audio/sfx/boot-impact.mp3", "t": "seg:%d+2.62" % STING, "db": -3},
        ],
        "sfx_gain": 0.6,
        "ambient_gain": 0.5,
    },
}
