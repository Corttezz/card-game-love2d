MUS = {
    "carrion": "audio/music/boss-carrion_king.mp3",
    "tyrant": "audio/music/boss-abyss_tyrant.mp3",
    "lich": "audio/music/boss-tower_lich.mp3",
    "monarch": "audio/music/boss-winter_monarch.mp3",
}
SFX = {
    "impact": "audio/sfx/boot-impact.mp3",
    "whoosh": "audio/sfx/boot-card-whoosh.mp3",
    "gate": "audio/sfx/castle-gate-open.mp3",
    "gate_magic": "audio/sfx/castle-gate-magic.mp3",
    "victory": "audio/sfx/run-victory.mp3",
    "vortex": "audio/sfx/boot-vortex.mp3",
    "tv": "audio/sfx/boot-tv-power-on.mp3",
    "electric": "audio/sfx/boot-electric.mp3",
}

HAND = (0.5, 0.80)
MID = (0.5, 0.52)
BOSS = (0.5, 0.50)

ECL = {"in_a": 455, "in_b": 640, "name_a": 655, "name_b": 735, "fight_a": 985, "fight_b": 1075,
       "death_a": 1440, "death_b": 1528}


def seg(shot, a, b, **kw):
    d = {"shot": shot, "a": a, "b": b}
    d.update(kw)
    return d


def cap(t, dur, text, **kw):
    d = {"t": t, "dur": dur, "text": text}
    d.update(kw)
    return d


def end(dur=5.0, tagline="A ROGUELIKE DECKBUILDER", cta="WISHLIST ON STEAM"):
    return {"kind": "end", "dur": dur, "tagline": tagline, "cta": cta}


HOOK = {
    "edl": [
        seg("hand_hover", 100, 160, z=1.9, c=HAND),
        seg("hand_hover", 355, 430, z=1.45, c=MID, flash_in=0.12),
        seg("act1_mage", 545, 600, z=1.35, c=MID),
        seg("act1_mage", 1, 75, z=1.0),
        seg("boss_carrion", 395, 470, z=1.15, c=(0.5, 0.45)),
        seg("boss_carrion", 470, 530, z=1.1, c=BOSS),
        seg("boss_carrion", 1215, 1275, z=1.3, c=MID, flash_in=0.1),
        seg("boss_carrion", 1345, 1400, z=1.25, c=(0.5, 0.45)),
        {"kind": "black", "dur": 0.3},
        end(4.5),
    ],
    "music": [
        {"path": MUS["carrion"], "from": 69.0, "t": 0.0,
         "env": [(0, -2), (0.6, 0), ("seg:8-0.15", 0), ("seg:8+0.1", -40)]},
        {"path": MUS["carrion"], "from": 89.0, "t": "seg:9", "env": [("seg:9", -10), ("seg:10", -30)]},
    ],
    "stingers": [
        {"path": SFX["impact"], "t": "seg:1", "db": -8},
        {"path": SFX["impact"], "t": "seg:8", "db": -2},
    ],
    "sfx_gain": 0.8,
}

MAIN_EDL = [
    seg("hand_hover", 100, 166, z=1.9, c=HAND),
    seg("hand_hover", 355, 427, z=1.45, c=MID, flash_in=0.12),
    seg("act1_mage", 40, 135, z=1.0),
    seg("act1_mage", 545, 610, z=1.35, c=MID),
    seg("reward", 250, 345, z=1.25, c=(0.55, 0.52)),
    seg("fork", 30, 150, z=1.2, c=(0.5, 0.42)),
    seg("fork", 200, 262, z=1.0),
    seg("act2_griffin", 200, 262, z=1.3, c=(0.5, 0.45)),
    seg("act3_hellhound", 400, 455, z=1.3, c=MID),
    seg("act4_wyrm", 200, 262, z=1.3, c=(0.5, 0.45)),
    seg("act5_spore", 360, 415, z=1.3, c=MID),
    seg("act6_dullahan", 220, 275, z=1.35, c=(0.5, 0.45)),
    seg("shop", 98, 161, z=1.1, c=MID),
    seg("boss_carrion", 255, 345, z=1.0),
    seg("boss_carrion", 352, 445, z=1.1, c=(0.5, 0.45)),
    seg("boss_carrion", 445, 545, z=1.1, c=BOSS),
    seg("boss_carrion", 690, 760, z=1.25, c=MID),
    seg("boss_lich", 415, 540, z=1.1, c=BOSS),
    seg("boss_tyrant", 395, 480, z=1.1, c=BOSS),
    seg("boss_tyrant", 505, 545, z=1.1, c=BOSS),
    seg("boss_monarch", 430, 535, z=1.0),
    seg("boss_monarch", 565, 610, z=1.1, c=BOSS),
    seg("boss_eclipse", ECL["in_a"], ECL["in_b"], z=1.1, c=BOSS),
    seg("boss_eclipse", ECL["name_a"], ECL["name_b"], z=1.1, c=BOSS),
    seg("boss_eclipse", ECL["fight_a"], ECL["fight_b"], z=1.3, c=MID),
    seg("boss_carrion", 1215, 1290, z=1.3, c=MID, flash_in=0.1),
    seg("boss_carrion", 1345, 1405, z=1.25, c=(0.5, 0.45)),
    {"kind": "black", "dur": 0.35},
    end(5.0),
]

MAIN = {
    "edl": MAIN_EDL,
    "captions": [
        cap("seg:2+0.4", 2.6, "A ROGUELIKE DECKBUILDER"),
        cap("seg:4+0.3", 2.8, "BUILD A LIVING DECK"),
        cap("seg:5+0.3", 3.2, "CHOOSE YOUR ROAD"),
        cap("seg:7+0.2", 4.2, "SIX ACTS"),
        cap("seg:12+0.2", 2.8, "JOKERS. RELICS. PACKS."),
        cap("seg:17+0.3", 3.0, "SIX BOSSES"),
        cap("seg:20+0.2", 3.0, "SIX RULES"),
    ],
    "music": [
        {"path": MUS["carrion"], "from": 3.0, "t": 0.0,
         "env": [(0, -3), (0.5, 0), ("seg:13+0.4", 0), ("seg:14+0.8", -45)]},
        {"path": MUS["carrion"], "from": 53.0, "t": "seg:15+0.15",
         "env": [("seg:15+0.15", -3), ("seg:15+0.6", 0), ("seg:27-0.1", 0), ("seg:27+0.15", -45)]},
        {"path": MUS["carrion"], "from": 89.0, "t": "seg:28", "env": [("seg:28", -9), ("seg:29", -30)]},
    ],
    "stingers": [
        {"path": SFX["impact"], "t": "seg:1", "db": -8},
        {"path": SFX["gate"], "t": "seg:13+2.2", "db": -6},
        {"path": SFX["impact"], "t": "seg:15+0.1", "db": -4},
        {"path": SFX["whoosh"], "t": "seg:17", "db": -10},
        {"path": SFX["whoosh"], "t": "seg:18", "db": -10},
        {"path": SFX["whoosh"], "t": "seg:20", "db": -10},
        {"path": SFX["whoosh"], "t": "seg:22", "db": -10},
        {"path": SFX["impact"], "t": "seg:27", "db": -1},
    ],
    "sfx_gain": 0.75,
    "ambient_gain": 0.5,
}

BOSSES = {
    "edl": [
        seg("boss_carrion", 352, 445, z=1.15, c=(0.5, 0.45), fade_in=0.6),
        seg("boss_carrion", 445, 575, z=1.1, c=BOSS),
        seg("boss_lich", 360, 545, z=1.05, c=BOSS),
        seg("boss_tyrant", 300, 345, z=1.0),
        seg("boss_tyrant", 390, 560, z=1.05, c=BOSS),
        seg("boss_monarch", 420, 615, z=1.0),
        seg("boss_eclipse", ECL["in_a"], ECL["name_b"], z=1.05, c=BOSS),
        seg("boss_carrion", 720, 790, z=1.3, c=MID),
        seg("boss_lich", 760, 830, z=1.3, c=MID),
        seg("boss_tyrant", 820, 880, z=1.3, c=MID),
        seg("boss_eclipse", ECL["fight_a"], ECL["fight_b"], z=1.3, c=MID),
        seg("boss_eclipse", ECL["death_a"], ECL["death_b"], z=1.2, c=MID, flash_in=0.1),
        {"kind": "black", "dur": 0.35},
        end(5.0, tagline="SIX HALLS. SIX RULES."),
    ],
    "captions": [
        cap("seg:0+0.5", 2.6, "EVERY ACT ENDS IN A HALL"),
        cap("seg:7+0.1", 2.4, "LEARN THEIR RULES"),
        cap("seg:9+0.1", 2.2, "BREAK THEM"),
    ],
    "music": [
        {"path": MUS["tyrant"], "from": 0.0, "t": "seg:1",
         "env": [("seg:1", -8), ("seg:2", 0), ("seg:12-0.1", 0), ("seg:12+0.15", -45)]},
        {"path": MUS["tyrant"], "from": 75.0, "t": "seg:13", "env": [("seg:13", -8), ("seg:14", -30)]},
    ],
    "stingers": [
        {"path": SFX["impact"], "t": "seg:1+0.15", "db": -6},
        {"path": SFX["whoosh"], "t": "seg:2", "db": -10},
        {"path": SFX["gate"], "t": "seg:3", "db": -6},
        {"path": SFX["whoosh"], "t": "seg:5", "db": -10},
        {"path": SFX["whoosh"], "t": "seg:6", "db": -10},
        {"path": SFX["impact"], "t": "seg:7", "db": -6},
        {"path": SFX["impact"], "t": "seg:12", "db": -1},
    ],
    "sfx_gain": 0.8,
    "ambient_gain": 0.6,
}

CUTS = {
    "grimoire_hook_20s": HOOK,
    "grimoire_trailer_main": MAIN,
    "grimoire_trailer_bosses": BOSSES,
}


def _shift(v, k):
    if isinstance(v, str) and v.startswith("seg:"):
        body = v[4:]
        i = 0
        while i < len(body) and (body[i].isdigit() or (i == 0 and body[i] == "-")):
            i += 1
        n = int(body[:i])
        if n >= 0:
            n += k
        return "seg:%d%s" % (n, body[i:])
    return v


def shifted(spec, edl_head, drop, k):
    out = dict(spec)
    out["edl"] = edl_head + spec["edl"][drop:]
    out["captions"] = [dict(c, t=_shift(c["t"], k)) for c in spec.get("captions", [])]
    out["music"] = [dict(m, t=_shift(m["t"], k), env=[(_shift(a, k), b) for a, b in m["env"]])
                    for m in spec.get("music", [])]
    out["stingers"] = [dict(s, t=_shift(s["t"], k)) for s in spec.get("stingers", [])]
    return out


BOOK = shifted(MAIN, [
    seg("ai_book", 1, 104, z=1.0, fade_in=0.5, mute=True),
    seg("ai_book", 168, 240, z=1.0, mute=True),
], 1, 1)
BOOK["stingers"] = BOOK["stingers"] + [
    {"path": "audio/sfx/shop-book-flip.mp3", "t": 0.5, "db": -4},
    {"path": "audio/sfx/boot-vortex.mp3", "t": 1.6, "db": -8},
    {"path": "audio/sfx/card-discovered.mp3", "t": "seg:1+0.6", "db": -4},
]
BOOK["music"] = [dict(BOOK["music"][0], t="seg:2", env=[("seg:2", -2)] + BOOK["music"][0]["env"][2:])] + BOOK["music"][1:]

CUTS["grimoire_trailer_book"] = BOOK
