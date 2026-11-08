MUSIC_MENU = "audio/music.mp3"
ACT1 = "audio/music/music-act1.mp3"
SHOP = "audio/music/music-shop.mp3"
BOSS = "audio/music/boss-carrion_king.mp3"
MID = (0.5, 0.5)
UP = (0.5, 0.45)

CARD_SFX = r"card|impact|sword|armor|joker|combo|effect|orb|seal|reveal|rare|discover|flip|forge|holo|materialize|strength|debuff|heal|enemyAttack|enemyHit|hurt"
SHOP_SFX = r"shop|pack|seal|reveal|card|place|purchase|coin|bell|door"
BOSS_SFX = r"crow|boss|gate|door|impact|enemy|death|roar|wing|blink|feather|land|reveal|^pl:|^wx:|card|combo|sword|joker"
AMB = r"^wx:|^pl:|^amb|bootTvPowerOn|scene"


def c(src, a, b, **kw):
    d = {"src": src, "a": a, "b": b}
    d.update(kw)
    return d


def q(text, source, dur=2.4):
    return {"kind": "quote", "text": text, "source": source, "dur": dur}


QUOTES = [
    ("A cursed little world worth getting lost in.", "PLACEHOLDER: PRESS"),
    ("Every boss feels like a new puzzle.", "PLACEHOLDER: PLAYTESTER"),
    ("One more run turned into four hours.", "PLACEHOLDER: STREAMER"),
]

edl = [
    c("poweron", 30, 433, sfx_allow=AMB, ambient=0.9),
]
WALK0 = len(edl)
for act, fa, fb, na, nb in [(2, 60, 230, 80, 220), (5, 60, 250, 80, 240), (4, 60, 220, 80, 210),
                            (3, 60, 220, 80, 200), (6, 60, 220, 80, 210)]:
    edl.append(c("fork_a%d" % act, fa, fb, sfx_allow=AMB, ambient=0.9, fx={"fade_in": 0.35}))
    edl.append(c("night_a%d" % act, na, nb, sfx_allow=AMB, ambient=0.9))
WALK_END = len(edl)
edl.append(q(QUOTES[0][0], QUOTES[0][1], 2.6))
PLAY0 = len(edl)
edl += [
    c("cards_fast", 420, 760, z=1.12, c=(0.5, 0.56), sfx_allow=CARD_SFX, ambient=0.25, fx={"fade_in": 0.2}),
    c("cards_fast", 1150, 1400, z=1.25, c=MID, sfx_allow=CARD_SFX, ambient=0.25),
    c("reward", 480, 760, z=1.1, c=MID, sfx_allow=CARD_SFX, ambient=0.2),
    c("inspect", 20, 200, z=1.0, sfx_allow=CARD_SFX, ambient=0),
    c("inspect", 225, 405, z=1.0, sfx_allow=CARD_SFX, ambient=0, fx={"static_in": 0.08}),
    c("inspect", 435, 615, z=1.0, sfx_allow=CARD_SFX, ambient=0, fx={"static_in": 0.08}),
]
SHOP0 = len(edl)
edl += [
    c("shop_arrive", 0, 180, sfx_allow=AMB + "|" + SHOP_SFX, ambient=0.7),
    c("shop_arrive", 180, 420, sfx_allow=SHOP_SFX, ambient=0.3),
    c("shop_arrive", 1010, 1380, sfx_allow=SHOP_SFX, ambient=0.2),
]
SHOP_END = len(edl)
edl.append(q(QUOTES[1][0], QUOTES[1][1], 2.4))
BOSS0 = len(edl)
edl += [
    c("boss_carrion4", 420, 690, sfx_allow=BOSS_SFX, ambient=1.0, fx={"fade_in": 0.3}),
    c("boss_carrion4", 690, 1160, sfx_allow=BOSS_SFX, sfx=1.3, ambient=1.1),
]
HALLS = len(edl)
for hid, name in [("hall1_carrion", None), ("hall2_lich", "TOWER LICH"), ("hall3_tyrant", "ABYSS TYRANT"),
                  ("hall4_ice", "WINTER MONARCH"), ("hall5_heart", "ROT COLOSSUS")]:
    if name:
        edl.append(c("4k:" + hid, 30, 102, mute=True, fx={"flash_in": 0.08}))
FIGHT = len(edl)
edl += [
    c("boss_carrion4", 1580, 1760, z=1.1, c=MID, sfx_allow=BOSS_SFX, sfx=0.8, fx={"flash_in": 0.08}),
    c("boss_carrion4", 2340, 2720, sfx_allow=BOSS_SFX + "|boot|tv|power", sfx=0.9),
    {"kind": "black", "dur": 0.5},
]
Q3 = len(edl)
edl.append(q(QUOTES[2][0], QUOTES[2][1], 2.2))
edl.append({"kind": "black", "dur": 0.3})
STING = len(edl)
edl.append(c("brand:logo_sting", 0, 390, mute=True))

overlays = [
    {"t": "seg:%d+0.6" % WALK0, "dur": 3.2, "text": "SIX ACTS", "sub": "ONE ROAD TO THE CASTLE", "pos": "top"},
    {"t": "seg:%d+0.3" % PLAY0, "dur": 2.6, "text": "BUILD A LIVING DECK", "pos": "top"},
    {"t": "seg:%d+0.3" % (PLAY0 + 2), "dur": 2.4, "text": "JOKERS BEND EVERY HAND", "pos": "top"},
    {"t": "seg:%d+0.4" % (SHOP0 + 1), "dur": 2.4, "text": "RELICS. PACKS. CURSED BARGAINS.", "pos": "top"},
    {"t": "seg:%d+0.1" % HALLS, "dur": 2.4, "text": "SIX BOSSES", "pos": "top"},
    {"t": "seg:%d+0.1" % (HALLS + 2), "dur": 2.4, "text": "SIX RULES", "pos": "top"},
    {"kind": "label", "text": "WISHLIST ON STEAM", "x": 0.5, "y": 0.80, "scale": 5,
     "t": "seg:%d+4.3" % STING, "dur": 2.2, "fade": 0.3},
]
for i, name in enumerate(["TOWER LICH", "ABYSS TYRANT", "WINTER MONARCH", "ROT COLOSSUS"]):
    overlays.append({"kind": "label", "text": name, "x": 0.5, "y": 0.86, "scale": 5,
                     "t": "seg:%d+0.06" % (HALLS + i), "dur": 1.0, "fade": 0.08})

CUTS = {
    "grimoire_trailer_v5": {
        "edl": edl,
        "overlays": overlays,
        "music": [
            {"path": MUSIC_MENU, "from": 0.0, "t": "seg:%d" % (WALK0 + 2),
             "env": [("seg:%d" % (WALK0 + 2), -40), ("seg:%d" % (WALK0 + 4), -14), ("seg:%d-1" % WALK_END, -10),
                     ("seg:%d+1.2" % WALK_END, -45)]},
            {"path": ACT1, "loop": True, "from": 2.0, "t": "seg:%d" % PLAY0,
             "env": [("seg:%d" % PLAY0, -2), ("seg:%d-0.6" % SHOP0, 0), ("seg:%d+0.4" % SHOP0, -45)]},
            {"path": SHOP, "loop": True, "from": 0.0, "t": "seg:%d" % SHOP0,
             "env": [("seg:%d" % SHOP0, -12), ("seg:%d+0.8" % SHOP0, -3), ("seg:%d-0.5" % SHOP_END, -3),
                     ("seg:%d+0.3" % SHOP_END, -45)]},
            {"path": BOSS, "from": 4.1, "t": "seg:%d" % HALLS,
             "env": [("seg:%d" % HALLS, 0), ("seg:%d-0.3" % Q3, 0), ("seg:%d+0.4" % Q3, -40)]},
            {"path": BOSS, "from": 66.0, "t": "seg:%d" % STING,
             "env": [("seg:%d" % STING, -14), ("seg:%d+2.6" % STING, -2), ("seg:%d+6.5" % STING, -30)]},
        ],
        "stingers": [
            {"path": "audio/sfx/boot-impact.mp3", "t": "seg:%d" % HALLS, "db": -2},
            {"path": "audio/sfx/boot-electric.mp3", "t": "seg:%d+2.55" % STING, "db": -6},
            {"path": "audio/sfx/boot-impact.mp3", "t": "seg:%d+2.62" % STING, "db": -3},
        ],
        "glass": True,
        "sfx_gain": 0.65,
        "ambient_gain": 0.22,
    },
}
