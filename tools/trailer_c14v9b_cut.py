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



# v9b (from v9): mix only. The two sword strikes of the Maiden fight (70.1 s and 72.6 s) were under 6 dB over the
# music in their first 160 ms: the sword file opens on ~190 ms of silence, so its strike came after that window. These
# two start on their first audible sample (strike on the hit frame) and their 6 dB duck is fully down 40 ms before them
# (a deeper duck made the strike a new >10 dB/100 ms step).
# v9 (from v8): mix only, same picture and text (review 1 of v8): the TV fades into the road instead of stopping dead,
# the castle bed overlaps the eclipse omen at the gate silence, the music ducks under the card hits of the Maiden fight.
# v8 (from v7): same cut, takes recaptured from main of 24/11 (new boss entrances: Lich Moon Ritual, Tyrant Abyss Forge,
# Monarch Blizzard, Colossus Root Cocoon; new top bar). Everything else as v7.
# v7 (from v6): takes recaptured with the #462 entrances and the new top bar; the Ram Cultist (act 2) in the loop.
# v6 (from v5): TV alone before the picture, Dullahan in the loop, no FROST. card.
# v5: spine A runs the cold open and the loop (music 46.84 - 74.03), the world sits on the act 6 theme alone,
# spine B comes back on the 93.46 downbeat for the bosses and the climax. Every highlight line except "42 CREATURES."
# lives on its own black card (CRT collapse in, CRT open out), cut on the music grid.
OFF1 = 46.84
DOWN = [h["t"] for h in BEATS["hits"] if h["low"] > -20.5]
BEAT = 3.87 / 4  # eclipse_queen: one bar every ~3.87 s
XF = 0.30  # CRT collapse / open length


def b1(p):
    return round(p - OFF1, 3)


def snapm(p, off, tol=0.2):
    # nearest music hit (any strength) to music time p, as film time
    h = min(BEATS["hits"], key=lambda h: abs(h["t"] - p))
    return round((h["t"] if abs(h["t"] - p) <= tol else p) - off, 3)


CARDS = []


def card(t0, t1, text, sub=None, tr_in="crt_off", text_in=None, text_dur=None):
    t0, t1 = q60(t0), q60(t1)
    d = {"kind": "card", "dur": round(t1 - t0, 4)}
    if tr_in:
        d["tr"] = tr(tr_in, XF)
    edl.append(d)
    TIMES.append((t0, t1))
    ti = t0 + (XF if text_in is None else text_in)
    CARDS.append((ti, (t1 - 0.04 - ti) if text_dur is None else text_dur, text, sub))
    return len(edl) - 1


# ---------- 1. COLD OPEN (0 - 15.66): the TV switches on (sound of the set only), act 1 road, castle gate,
# the Carrion King's whole entrance; the music comes in after the TV, on the 50.81 hit
C = "c14_carrion"
c_pon = first(C, "power_on", kind="mark")
c_eyes = first(C, "bossEyesIgnite")
c_land = first(C, "bossLandImpact")
t_eyes, t_land, t_cold = b1(54.76), b1(58.64), b1(62.50)
C1 = at(C, 0.0, t_eyes, c_eyes, t_eyes, sfx_allow=AMB + r"|bootTv|castle|[gG]ate|boss", sfx=0.55, ambient=0.9)
C2 = seg(C, t_eyes, t_land, c_eyes, speed=(c_land - c_eyes) / ((q60(t_land) - q60(t_eyes)) * 60), sfx_allow=BOSS_SFX + r"|crow",
         sfx=1.3, ambient=0.8)
C3 = seg(C, t_land, t_cold, c_land, sfx_allow=BOSS_SFX + r"|crow|[fF]eather", sfx=1.3, ambient=0.8)
T_PON = ft(C1, c_pon)
# v6: the game's own CRT power-on opens a picture 38 frames after power_on; before that only the set is heard
T_PIC = q60(T_PON + float(os.environ.get("C14_PIC_F", "38")) / 60.0)
T_MUS = b1(50.81)

# ---------- 2. LOOP (15.66 - 27.19): card, the Ram Cultist (act 2) walks onto his ritual circle, a second card,
# one readable turn on him
CARD_RL = card(t_cold, b1(64.51), "A ROGUELIKE DECKBUILDER")
G = "gp_ram_cultist"
g_play = first(G, "play", kind="mark")
g_res = first(G, "resolved", kind="mark")
g_hit = first(G, "swordSound", after=g_play)
assert g_hit < g_res
t_hit = snapm(72.29, OFF1)
LOOP2_A = g_hit - int(round((t_hit - b1(70.25)) * 60))
# the stop of his walk (the circle lights under him) lands on the 66.37 hit, then the card, then select - play - hit
G_STOP = first(G, "entrance_ram_cultist_stop")
L1 = at(G, b1(64.51), b1(68.31), G_STOP, snapm(float(os.environ.get("C14_DSTOP", "66.37")), OFF1),
        sfx_allow=GP_SFX + r"|entrance_|sting_|scene|[Ss]tone|[dD]ark|ritual|[aA]rcane|enemyVoice_ram", sfx=1.3, ambient=0.8, tr=tr("crt_on", XF))
CARD_LC = card(b1(68.31), b1(70.25), "145 LIVING CARDS.")
L2 = seg(G, b1(70.25), b1(74.03), LOOP2_A, sfx_allow=GP_SFX + r"|sceneRustle", sfx=1.3, ambient=0.8, tr=tr("crt_on", XF))

# ---------- 3. WORLD (27.19 - ): one continuous act 6 theme, 4-beat cells on its own grid; no harp (actIntroChime)
W0 = b1(74.03)
A6_BEAT = 60 / 119.5
A6_FROM = 0.29 + 16 * A6_BEAT  # a beat of the act 6 theme lands on W0
CELL = 4 * A6_BEAT
W_EDGES = [W0 + k * CELL for k in range(11)]
W1 = q60(W_EDGES[-1])
ACT_NOHARP = r"^wx:|^pl:|actIntro(?!Chime)"
CARD_6A = card(W_EDGES[0], W_EDGES[1], "6 ACTS.")
W_CARDS = [("c14_intro_a1", 180), ("c14_intro_a2", 180), ("c14_intro_a4", 180), ("c14_intro_a6", 180)]
ENTR = [("storm_griffin", "entrance_storm_griffin_start", 85, 1), ("ice_wyrm", "entrance_ice_wyrm_rise", 50, 1),
        ("fallen_angel", "entrance_fallen_angel_start", 105, 1), ("spore_mother", "entrance_spore_mother_rise", 15, 2)]
WORLD, CREAT = [], []
for k, (take, a) in enumerate(W_CARDS):
    # acts open from the card on the CRT, then flow into each other with a soft dissolve that lands on the beat
    trk = tr("crt_on", XF) if k == 0 else tr("dissolve", 0.45)
    WORLD.append(seg(take, W_EDGES[k + 1], W_EDGES[k + 2], a, sfx_allow=ACT_NOHARP, sfx=1.3, ambient=1.2, tr=trk))
k = len(W_CARDS) + 1
for eid, code, lead, n in ENTR:
    t0, t1 = W_EDGES[k], W_EDGES[k + n]
    k += n
    tk = "entr_" + eid
    evs = [f for f, c in events(tk) if c.startswith(code)]
    f0 = evs[0] if evs else first(tk, "handoff", kind="mark", default=200)
    CREAT.append(seg(tk, t0, t1, f0 + lead, sfx_allow=ENTR_SFX, sfx=1.2, ambient=1.0))

# ---------- 4. BRIDGE + ESCALATION: a black card carries the act 6 theme out and spine B in; Lich on the 93.46 downbeat
T_L = q60(W1 + 2 * BEAT)
CARD_EB = card(W1, T_L, "EVERY BOSS", "BREAKS THE RULES.")
OFF2 = round(93.46 - T_L, 4)


def b2(p):
    return round(p - OFF2, 3)


LI = "c14_lich"
t_crack = b2(95.44)
LICH = at(LI, T_L, b2(97.24), first(LI, "bossIceCrackle"), t_crack, sfx_allow=BOSS_SFX + r"|Rune|Storm", sfx=1.3, ambient=0.6,
          tr=tr("crt_on", XF))
M = "gp_monarch"
t_mcut = b2(99.29)
t_frost = b2(99.29 + BEAT)
# v6: no FROST. card; the Monarch's strike plays on into the ice crackle, hard cut on the beat to his ice blow
MON = at(M, b2(97.24), t_frost, first(M, "monarchStrike"), t_mcut - 0.25, sfx_allow=BOSS_SFX + r"|Blizzard", sfx=1.3, ambient=0.6)
m_ice = [f for f, c in events(M) if c == "impactIceMonarch" and f > first(M, "end_turn", kind="mark")]
MON2 = seg(M, t_frost, b2(101.27), m_ice[-1] - 15 if len(m_ice) < 3 else m_ice[1] - 15,
           sfx_allow=BOSS_SFX + r"|deckStart", sfx=1.4, ambient=0.6)
Q = "c14_maiden"
G1 = snapm(103.18, OFF2)
GATE = seg(Q, b2(101.27), G1, first(Q, "castleGateMagic") - 4, sfx_allow=AMB + r"|castle|[gG]ate", sfx=1.5, ambient=1.6,
           tr=tr("dissolve", 0.25))
t_fall = b2(105.10)
R0 = snapm(104.51, OFF2)
SIL_SEG = seg(Q, G1, R0, 716, sfx_allow=AMB + r"|boss|maiden", sfx=0.7, ambient=0.7, tr=tr("dissolve", 0.35))

# ---------- 5. CLIMAX: the Astrolabe Maiden (final boss, act 6), 4 phases; cut to black on the lethal impact
REVEAL = at(Q, R0, b2(108.50), first(Q, "maidenStarFall"), t_fall, sfx_allow=BOSS_SFX, sfx=0.75, ambient=0.8)
shifts = [f for f, c in events(Q) if c == "maidenPhaseShift"]
P2 = at(Q, TIMES[REVEAL][1], b2(111.90), shifts[0], b2(108.95), sfx_allow=BOSS_SFX, sfx=0.8, ambient=0.6)
P3 = at(Q, TIMES[P2][1], b2(115.94), shifts[1], b2(112.83), sfx_allow=BOSS_SFX, sfx=1.3, ambient=0.6)
P4 = at(Q, TIMES[P3][1], b2(118.67), shifts[2], b2(116.86), sfx_allow=BOSS_SFX, sfx=1.3, ambient=0.6)
q_launch = first(Q, "buttonClick", after=first(Q, "lethal_ready", kind="mark"))
# v7: the #462 build plays the lethal hit as a sword strike, not impactFire: first hit after the launch
q_fire = impacts(Q, q_launch, q_launch + 120)[0]
t_cut = b2(120.58)
# last frame shown is the one before the impact: no damage number, no death, no dawn
LETH = at(Q, TIMES[P4][1], t_cut, q_fire, t_cut, sfx_allow=BOSS_SFX, sfx=1.4, ambient=0.5)
assert edl[LETH]["b"] <= q_fire and edl[LETH]["a"] < q_launch

# ---------- 6. hard cut to black on the impact, BREAK THEM BACK. on the black, TITLE + WISHLIST, the TV switches off
T_BB = b2(122.51)
BLACK = card(t_cut, T_BB, "BREAK THEM BACK.", tr_in=None, text_in=0.40)
STING = len(edl)
LS = 0.6  # skip the empty ring at the head of the sting: end card <= 6 s
STING_LEN = 6.5 - LS
edl.append({"src": "brand:logo_sting", "a": int(LS * 60), "b": 390, "mute": True})
STING_T0 = TIMES[BLACK][1]
TIMES.append((q60(STING_T0), q60(STING_T0 + STING_LEN)))
BTN_T0 = q60(STING_T0 + STING_LEN)
# bookend of the opening: the set switches off on the last music hit (no boss, no eyes)
TVOFF = len(edl)
edl.append({"kind": "tvoff", "dur": 0.55})
TIMES.append((BTN_T0, q60(BTN_T0 + 0.55)))
edl.append({"kind": "black", "dur": 0.9})
TIMES.append((q60(BTN_T0 + 0.55), q60(BTN_T0 + 1.45)))

# ---------- text (approved list only): every highlight on its own black card; 42 CREATURES. stays over the picture
APPROVED = {"145 LIVING CARDS.", "6 ACTS.", "42 CREATURES.", "EVERY BOSS", "BREAKS THE RULES.",
            "BREAK THEM BACK.", "A ROGUELIKE DECKBUILDER", "WISHLIST ON STEAM"}
overlays = []
for tt, dur, text, sub in CARDS:
    assert text in APPROVED and (sub is None or sub in APPROVED), text
    o = {"kind": "rune", "t": tt, "dur": round(dur, 3), "text": text, "pos": "center", "band": 0, "fade": min(0.22, dur / 4),
         "scale": 10 if sub else max(6, min(10, 1320 // (len(text) * 8)))}
    if sub:
        o["sub"] = sub
    overlays.append(o)
overlays.append({"kind": "rune", "t": W_EDGES[5] + 0.02, "dur": W_EDGES[8] - W_EDGES[5] - 0.3, "text": "42 CREATURES.", "pos": "top",
                 "y": 0.80, "band": 225, "fade": 0.22, "scale": max(6, min(12, 1700 // (len("42 CREATURES.") * 8)))})
overlays.append({"kind": "label", "text": "WISHLIST ON STEAM", "x": 0.5, "y": 0.80, "scale": 7, "t": seg_t(STING, 2.5), "dur": STING_LEN - 2.5,
                 "fade": 0.2})

hits = [t_land, frame_t(L2, g_hit)]

# ---------- sound
logo_sfx = [{"path": "audio/sfx/boot-vortex.mp3", "t": seg_t(STING, 0.0), "db": -15}]
logo_sfx += [{"path": "audio/sfx/joker-tick.mp3", "t": seg_t(STING, 1.34 - LS + 0.125 * k), "db": -17, "pitch": 1.0 + 0.06 * k} for k in range(8)]
logo_sfx += [{"path": "audio/sfx/boot-electric.mp3", "t": seg_t(STING, 2.30 - LS), "db": -8},
             {"path": "audio/sfx/boot-impact.mp3", "t": seg_t(STING, 2.62 - LS), "db": -3}]
logo_sfx += [{"path": "audio/sfx/menu-hover.mp3", "t": seg_t(STING, 3.02 - LS + 0.075 * i), "db": -19, "pitch": 1.1} for i in range(len(TITLE))]
logo_sfx += [{"path": "audio/sfx/forge-reveal.mp3", "t": seg_t(STING, 4.15 - LS), "db": -13},
             {"path": "audio/sfx/event-choice-seal.mp3", "t": seg_t(STING, 4.30 - LS), "db": -11}]
logo_sfx += [{"path": "audio/sfx/effect-chime.mp3", "t": seg_t(STING, tq - LS), "db": -17, "pitch": pq}
             for tq, pq in ((4.7, 1.2), (5.25, 1.3), (5.7, 1.4), (6.1, 1.5))]

SIL = -90
G0 = TIMES[GATE][0]
LIFT = float(os.environ.get("C14_LIFT", "3.0"))
ESC = -2.5 + LIFT * 0.3
A6_DB = float(os.environ.get("C14_A6_DB", "1"))
# every level change is a ramp; the only fast moves sit on planned beats
spine_a = [(0.0, SIL), (T_MUS - 0.8, SIL), (T_MUS - 0.4, -40), (T_MUS, -20), (b1(52.70), -14), (t_eyes - 0.2, -7), (t_land, -1),
           (W0 - 0.45, -1), (W0 + 0.15, -24), (W0 + 0.45, SIL), (200, SIL)]
PRE = 2 * BEAT  # spine B rises under the bridge card into the 93.46 downbeat
spine_b = [(W1 - 0.3, -30), (W1 + 0.5, -15), (T_L - 0.35, -7), (T_L - 0.05, ESC), (G0, ESC), (G0 + 0.9, -12), (G1 - 0.15, -40),
           (G1 + 0.1, SIL), (t_fall - 0.35, SIL), (t_fall - 0.3, -40), (t_fall, -4 + LIFT), (b2(118.48), 2 + LIFT),
           (t_cut - 0.95, 2 + LIFT), (t_cut - 0.5, -18), (t_cut - 0.03, -18), (t_cut, 2 + LIFT), (t_cut + 0.8, -7),
           (t_cut + 2.2, -36), (t_cut + 2.6, SIL), (200, SIL)]
a6_env = [(W0 - 0.45, -36), (W0, -6), (W_EDGES[1], A6_DB), (W1 - 0.2, A6_DB), (W1 + 0.9, -14), (T_L - 0.2, -34), (T_L, SIL), (200, SIL)]
LOGO_HIT = STING_T0 + 2.62 - LS
E_T0 = t_cut + 0.4
END_FROM = 19.92 - (LOGO_HIT - E_T0)
END_T = TIMES[-1][1]
end_env = [(E_T0, -40), (LOGO_HIT - 0.8, -16), (LOGO_HIT - 0.25, -3), (LOGO_HIT, 1), (LOGO_HIT + 2.5, -3), (BTN_T0 - 0.25, -6),
           (BTN_T0, -4), (BTN_T0 + 0.7, -16), (END_T - 0.1, -42), (END_T, SIL), (200, SIL)]
T_M0 = T_MUS - 0.8  # spine A is not placed at all before its own ramp: nothing but the TV before the picture
MUSIC_LIST = [{"path": MUSIC, "from": OFF1 + T_M0, "t": T_M0, "env": spine_a},
              {"path": "audio/music/music-act6.mp3", "from": A6_FROM - 0.45, "t": W0 - 0.45, "env": a6_env},
              {"path": MUSIC, "from": 93.46 - (T_L - W1) - 0.3, "t": W1 - 0.3, "env": spine_b},
              {"path": MUSIC, "from": END_FROM, "t": E_T0, "env": end_env}]
# game sound bus: fully shut until the picture opens (the TV power-on rides outside it, bus_keep), then the
# road's ambience rises with the picture; ducks under the logo
BUS_ENV = [(0.0, SIL), (T_PIC, SIL), (T_PIC + 1 / 60.0, -36), (T_PIC + 0.6, -6), (T_PIC + 1.6, -4), (t_eyes, 0), (t_cut, 0), (t_cut + 0.2, -6), (STING_T0, -6), (200, -6)]

STINGERS = [{"path": "audio/sfx/boss/boss_land_impact.mp3", "t": t_cut, "db": 6},
            {"path": "audio/sfx/boot-impact.mp3", "t": t_cut, "db": 4},
            {"path": "audio/sfx/boss/boss_land_impact.mp3", "t": T_L, "db": -6},
            {"path": "audio/sfx/boot-vortex.mp3", "t": W1 + 0.1, "db": -20, "pitch": 0.8},
            {"path": "audio/sfx/boot-impact.mp3", "t": t_fall, "db": -6},
            {"path": "audio/sfx/boot-electric.mp3", "t": BTN_T0, "db": -12, "pitch": 0.85}] + logo_sfx

# ---------- v9 mix fixes
# 1. the TV power-on clip ends dead 1.37 s after it starts: fade it out over its last 0.5 s into the road's ambience
TV_END = T_PON + 1.37
KEEP_ENV = [(0.0, 0), (TV_END - 0.5, 0), (TV_END, -26), (200, -26)]
# 2. gate silence -> arena: the castle bed holds longer and the eclipse omen/hum enter on a 0.25 s ramp, overlapping
edl[GATE]["amb_xfade"] = (0.5, 0.35, 0.85)
edl[SIL_SEG]["sfx_fade"] = {r"bossEclipseOmen|bossEclipseHum": (0.25, -16)}
# 3. Maiden fight: card hits up 4 dB (the quiet sword strike 11 dB) and the spine ducks 6 dB under each one (60 ms in, 0.3 s hold, 0.35 s out)
HIT_CODES = r"swordSound|impactFire|armorSound|jokerSig|cardPlayAttack"
DUCK_DB, D_IN, D_HOLD, D_OUT = 6.0, 0.06, 0.30, 0.35
ATT_DB, ATT_S, SW_DUCK, SW_LEAD = 0.0, 0.30, 6.0, 0.04
DUCK_HITS = []
for i in (P2, P3, P4, LETH):
    edl[i]["sfx_boost"] = {HIT_CODES: 4, r"swordSound": 7}
    s_ = edl[i]
    for f, c in events(Q):
        if s_["a"] <= f < s_["b"] and __import__("re").search(HIT_CODES, c):
            t = round(ft(i, f), 3)
            if t < t_cut - 1.0 and t not in DUCK_HITS:
                DUCK_HITS.append(t)
DUCK_HITS.sort()
# v9b: the two quiet sword strikes. (t, attack dB, attack s, duck dB, duck down this many s before the hit)
SWORD_FIX = {70.117: (ATT_DB, ATT_S, SW_DUCK, SW_LEAD), 72.6: (ATT_DB, ATT_S, SW_DUCK, SW_LEAD)}
for i in (P3, P4):
    s_ = edl[i]
    for f, c in events(Q):
        if s_["a"] <= f < s_["b"] and __import__("re").search(r"swordSound", c) and round(ft(i, f), 3) in SWORD_FIX:
            adb, asec = SWORD_FIX[round(ft(i, f), 3)][:2]
            s_.setdefault("sfx_attack", []).append((f, r"swordSound", asec, adb))


def _lin(env, t):
    for (ta, da), (tb, db) in zip(env, env[1:]):
        if ta <= t <= tb:
            return da + (db - da) * (t - ta) / max(1e-6, tb - ta)
    return env[-1][1]


def _duck(t):
    d = 0.0
    for h in DUCK_HITS:
        dd, lead = (SWORD_FIX[h][2], SWORD_FIX[h][3]) if h in SWORD_FIX else (DUCK_DB, 0.0)
        hd = h - lead
        if hd - D_IN <= t < hd:
            d = max(d, dd * (t - hd + D_IN) / D_IN)
        elif hd <= t <= h + D_HOLD:
            d = max(d, dd)
        elif h + D_HOLD < t <= h + D_HOLD + D_OUT:
            d = max(d, dd * (1 - (t - h - D_HOLD) / D_OUT))
    return d


if DUCK_HITS:
    d0, d1 = DUCK_HITS[0] - D_IN - 0.02, DUCK_HITS[-1] + D_HOLD + D_OUT + 0.02
    grid = [round(d0 + 0.02 * k, 3) for k in range(int((d1 - d0) / 0.02) + 1)]
    spine_b[:] = sorted([p for p in spine_b if not d0 <= p[0] <= d1] + [(t, round(_lin(spine_b, t) - _duck(t), 2)) for t in grid])
    MUSIC_LIST[2]["env"] = spine_b

NAME = "runemoire_trailer_c14v9b"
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
        "bus_env": BUS_ENV,
        "bus_keep": r"^bootTv",
        "keep_db": -6,
        "keep_env": KEEP_ENV,
        "amb_xfade": (0.5, 0.35, 0.6),
        "sfx_boost": {r"castleGate": 4, r"bossRevealSting|bossLandImpact": 2, r"maidenPhaseShift|maidenStarFall": 3,
                      r"entrance_": 2},
        "sfx_gain": 0.65,
        "ambient_gain": 0.5,
    },
}

# planned beats where a fast level move is allowed (film s)
MARKED = {"tv on": T_PON, "picture": T_PIC, "music in": T_MUS, "eyes": t_eyes, "land": t_land, "card roguelike": t_cold, "loop": b1(64.51), "cultist stop": ft(L1, G_STOP),
          "card 145": b1(68.31), "turn": b1(70.25), "world in": W0, "bridge": W1, "lich": T_L, "monarch ice": t_frost,
          "gate silence": G1, "reveal": t_fall, "impact cut": t_cut, "logo": STING_T0, "logo hit": LOGO_HIT, "tv off": BTN_T0}

SECTIONS = [("cold", 0, CARD_RL), ("loop", CARD_RL, CARD_6A), ("world", CARD_6A, CARD_EB), ("escalation", CARD_EB, REVEAL),
            ("climax", REVEAL, BLACK), ("end", BLACK, len(edl))]


def music_pos(a):
    if a < W0 - 0.01:
        return a + OFF1, "A"
    if a < W1 - 0.01:
        return None, "a6"
    if a < E_T0 + 2.0:
        return a + OFF2, "B"
    return a + END_FROM - E_T0, "E"


def report():
    for i, s in enumerate(edl):
        a, b = TIMES[i]
        p, w = music_pos(a)
        if p is None:
            ph = ((a - W0) / A6_BEAT) % 1
            info = "act6 beat phase %.2f" % min(ph, 1 - ph)
        else:
            near = min(BEATS["hits"], key=lambda h: abs(h["t"] - p))
            info = "%s beat %.2f (%+.0f f, low %.1f)" % (w, near["t"] - p + a, (near["t"] - p) * 60, near["low"])
        print("%2d %6.3f %6.3f %-18s a=%-5s b=%-5s %s" % (i, a, b, s.get("src", s.get("kind")), s.get("a", ""), s.get("b", ""), info))
    total = TIMES[-1][1]
    print("total %.3f cut %.3f (%.1f%%) W0 %.3f W1 %.3f T_L %.3f OFF2 %.3f pon %.3f pic %.3f" % (total, t_cut, 100 * t_cut / total, W0, W1, T_L, OFF2, T_PON, T_PIC))
    for o in overlays:
        print("  text %-24s %s +%.2f" % (o["text"], o["t"], o["dur"]))
    for k, v in MARKED.items():
        print("  marked %-14s %.3f" % (k, v))
    print("  tv end %.3f  duck hits %s" % (TV_END, DUCK_HITS))
    print("  sword fix %s" % [(i, edl[i].get("sfx_attack")) for i in (P3, P4)])


if __name__ == "__main__":
    report()
