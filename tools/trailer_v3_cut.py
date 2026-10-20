MUSIC = "build/trailer/music/trailer_T1.wav"
HAND = (0.45, 0.80)
MID = (0.5, 0.5)
UP = (0.5, 0.42)


def c(src, a, b, **kw):
    d = {"src": src, "a": a, "b": b}
    d.update(kw)
    return d


def quote(text, source, dur=2.6):
    return {"kind": "quote", "text": text, "source": source, "dur": dur}


BEASTS = [
    ("harvest_reaper", "HARVEST REAPER"), ("storm_griffin", "STORM GRIFFIN"),
    ("abyss_watcher", "ABYSS WATCHER"), ("obsidian_sentinel", "OBSIDIAN SENTINEL"),
    ("ice_wyrm", "ICE WYRM"), ("glacier_knight", "GLACIER KNIGHT"),
    ("spore_mother", "SPORE MOTHER"), ("mire_hag", "MIRE HAG"),
    ("dullahan", "DULLAHAN"), ("fallen_angel", "FALLEN ANGEL"),
]

edl = [
    c("intro2", 30, 590, speed=1.35, fx={"fade_in": 0.6}),
    c("intro2", 590, 1000),
    c("journey_a1", 330, 490, z=1.1, c=UP, fx={"fade_in": 0.3}),
    c("journey_a2", 170, 330, z=1.1, c=UP),
    c("journey_a3", 170, 330, z=1.1, c=UP),
    c("journey_a4", 170, 330, z=1.1, c=UP),
    c("journey_a5", 140, 383, z=1.15, c=UP),
    c("journey_a6", 170, 330, z=1.1, c=UP),
    quote("Like finding a cursed cartridge in your attic.", "PLACEHOLDER QUOTE", 2.8),
    c("cards_close", 480, 720, z=2.0, c=HAND),
    c("cards_close", 840, 1070, z=1.45, c=MID, fx={"flash_in": 0.12}),
    c("reward", 560, 780, z=1.35, c=MID),
    c("pack_arcana", 0, 210, z=1.25, c=MID),
]
BEAST_START = len(edl)
for eid, _ in BEASTS:
    edl.append(c("beast_" + eid, 40, 118, z=1.25, c=UP))
BOSS_START = len(edl)
edl += [
    quote("Every act ends in a hall.", "PLACEHOLDER QUOTE", 2.4),
    c("boss_carrion2", 690, 960, z=1.1, c=MID),
    c("boss_carrion2", 960, 1110, z=1.1, c=MID),
    c("ai:castle_hall_3", 30, 120, mute=True),
    c("boss_tyrant2", 960, 1110, z=1.05, c=MID),
    c("ai:castle_hall_6", 20, 110, mute=True),
    c("boss_lich2", 900, 1060, z=1.05, c=MID),
    c("boss_monarch2", 780, 960, z=1.0, c=MID),
    c("boss_monarch2", 1080, 1200, z=1.05, c=MID),
    c("boss_colossus2", 1000, 1160, z=1.05, c=MID),
    c("finale", 1080, 1260, z=1.05, c=MID),
    c("finale", 1300, 1440, z=1.05, c=MID),
    c("finale", 2160, 2330, z=1.3, c=MID, fx={"flash_in": 0.1}),
    c("finale", 2330, 2570, z=1.1, c=MID, fx={"shake": (0.0, 0.6, 14)}),
    {"kind": "tvoff", "dur": 0.9},
    {"kind": "black", "dur": 0.4},
    {"kind": "end", "dur": 5.5, "tagline": "A ROGUELIKE DECKBUILDER", "cta": "WISHLIST ON STEAM"},
]
END = len(edl) - 1

overlays = [
    {"kind": "osd", "text": "PLAY", "corner": "tl", "t": "seg:0", "dur": 6.0, "blink": True},
    {"kind": "osd", "text": "SP 0:00:00", "corner": "tr", "t": "seg:0", "dur": 6.0},
    {"t": "seg:3+0.2", "dur": 4.6, "text": "SIX ACTS", "sub": "ONE ROAD TO THE CASTLE"},
    {"t": "seg:9+0.3", "dur": 3.0, "text": "BUILD A LIVING DECK"},
    {"t": "seg:11+0.3", "dur": 2.8, "text": "JOKERS BEND EVERY HAND"},
    {"t": "seg:%d+0.1" % BEAST_START, "dur": 2.4, "text": "A BESTIARY OF THE CURSED", "pos": "top"},
    {"t": "seg:%d+0.2" % (BOSS_START + 4), "dur": 2.6, "text": "SIX BOSSES"},
    {"t": "seg:%d+0.2" % (BOSS_START + 6), "dur": 2.6, "text": "SIX RULES"},
]
for i, (_, name) in enumerate(BEASTS):
    overlays.append({"kind": "label", "text": name, "x": 0.5, "y": 0.86, "scale": 4,
                     "t": "seg:%d+0.05" % (BEAST_START + i), "dur": 1.2, "fade": 0.1})

CUTS = {
    "grimoire_trailer_v3": {
        "edl": edl,
        "overlays": overlays,
        "music": [
            {"path": MUSIC, "from": 0.0, "t": "seg:0",
             "env": [("seg:0", -6), ("seg:1", 0), ("seg:%d-0.4" % (BOSS_START + 1), 0),
                     ("seg:%d+1.5" % (BOSS_START + 1), -40)]},
            {"path": MUSIC, "from": 85.0, "t": "seg:%d" % (BOSS_START + 2),
             "env": [("seg:%d" % (BOSS_START + 2), -2), ("seg:%d-0.05" % (END - 2), 0),
                     ("seg:%d+0.3" % (END - 2), -45)]},
            {"path": MUSIC, "from": 104.0, "t": "seg:%d" % END,
             "env": [("seg:%d" % END, -6), ("seg:%d+5" % END, -30)]},
        ],
        "stingers": [
            {"path": "audio/sfx/boot-impact.mp3", "t": "seg:%d" % BEAST_START, "db": -4},
            {"path": "audio/sfx/castle-gate-open.mp3", "t": "seg:%d+0.4" % (BOSS_START + 1), "db": -4},
            {"path": "audio/sfx/boot-impact.mp3", "t": "seg:%d" % (BOSS_START + 2), "db": -3},
            {"path": "audio/sfx/boot-impact.mp3", "t": "seg:%d" % (END - 4), "db": -1},
            {"path": "audio/sfx/boot-tv-power-on.mp3", "t": "seg:%d" % (END - 2), "db": -6, "pitch": 0.8},
        ],
        "sfx_gain": 0.75,
        "ambient_gain": 0.5,
    },
}
