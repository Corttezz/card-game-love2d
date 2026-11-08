import os

APP = os.environ['APPDATA']
TAKES = os.path.join(APP, 'LOVE', 'card-game-trailer-v9', 'trailer_gameplay')
GAME = r'E:\dev\projects\card-game-trailer-gameplay'
TRAILER_REPO = r'E:\dev\projects\card-game-trailer'
OUT = os.path.join(TRAILER_REPO, 'build', 'trailer', 'gameplay')
NAME = 'grimoire_gameplay'
FPS = 60
MUSIC = 'audio/music/boss-abyss_tyrant.mp3'

PEAK = 57.36

_seq = [
    # id, take, dur, s0, dissolve de entrada
    ('h_fogo', 'gp_mage_a3', 3.00, 10.34, 0),
    ('classes', 'gp_class', 3.40, 6.60, 0.30),
    ('estrada', 'gp_first', 3.00, 2.30, 0.40),
    ('turno', 'gp_first', 13.00, 8.40, 0.30),
    ('vitoria', 'gp_first', 3.00, 25.40, 0),
    ('espolio', 'gp_first', 3.00, 40.00, 0.30),
    ('deck3', 'gp_first', 1.53, 46.20, 0.25),
    ('encruzilhada', 'gp_fork', 3.40, 2.80, 0),
    ('combo', 'gp_mid', 3.80, 29.00, 0.25),
    ('deck10', 'gp_spoils', 3.00, 10.20, 0.25),
    ('mago_a3', 'gp_mage_a3', 2.60, 24.40, 0),
    ('ladino_a5', 'gp_rogue_a5', 2.60, 14.40, 0),
    ('monarca', 'zero_monarch', 4.00, 3.00, 0.30),
    ('tirano', 'zero_tyrant', 3.50, 4.40, 0),
    ('rei_nome', 'zero_carrion_c10c', 1.80, 17.60, 0.30),
    ('rei_letal', 'zero_carrion_c10c', None, None, 0),
    ('logo', 'logo', 6.80, 0, 0),
]
CLIPS = []
_t = 0.0
for cid, src, dur, s0, xd in _seq:
    if cid == 'rei_letal':
        s0 = 45.13 - (PEAK - _t)
        dur = 51.50 - s0
    CLIPS.append(dict(id=cid, src=src, t0=round(_t, 3), t1=round(_t + dur, 3), s0=s0, dissolve=xd))
    _t += dur
DUR = round(_t, 3)


def at(cid):
    return [c for c in CLIPS if c['id'] == cid][0]


TEXTS = [
    dict(id='cartas', lines=['145 LIVING CARDS.'], t0=at('deck10')['t0'] + 0.25, t1=at('deck10')['t1'] - 0.1, y=980, size=56),
    dict(id='atos', lines=['6 ACTS.'], t0=at('mago_a3')['t0'] + 0.1, t1=at('mago_a3')['t1'] - 0.05, y=150),
    dict(id='criaturas', lines=['42 CREATURES.'], t0=at('ladino_a5')['t0'] + 0.1, t1=at('ladino_a5')['t1'] - 0.05, y=150),
    dict(id='regras', lines=['EVERY BOSS', 'BREAKS THE RULES.'], t0=at('monarca')['t0'] + 0.15, t1=at('monarca')['t0'] + 2.45, y=150, gold=[1], size=56),
    dict(id='geada', lines=['FROST.'], t0=at('monarca')['t0'] + 2.6, t1=at('monarca')['t1'] - 0.05, y=150),
    dict(id='correntes', lines=['CHAINS.'], t0=at('tirano')['t0'] + 0.15, t1=at('tirano')['t0'] + 2.95, y=150),
    dict(id='devolve', lines=['BREAK THEM BACK.'], t0=PEAK + 0.25, t1=PEAK + 3.3, y=150),
]
LOGO_T = dict(seal=0.35, word=0.85, genre=1.55, wish=2.35, fade=0.9)
MUSIC_AT = 0.0
MUSIC_IN = 0.0

SIL = -70
_T = at('turno')
MIX = {
    'group_db': {'sfx': 0, 'ambient': 6},
    'code_db': {'hoverCard': -6, 'menuHover': -8, 'cardDraw': -3, 'cardSelect': -2, 'buttonClick': -2, 'cardPlayAttack': -2,
                'comboTrigger': -2, 'shopOpen': -40, 'cashOutChime': -20, 'sting_act_complete': -40, 'bossDeathThud': 4,
                'swordSound': 2, 'impact': 2},
    'clip_db': {'turno': 2, 'estrada': 0},
    'amb_clip_db': {'estrada': 4, 'encruzilhada': 4},
    'no_carry': True,
    'sidechain': {'thr': -26, 'max': 6, 'ratio': 0.5},
    'music_env': [
        (0, -2), (_T['t0'] - 0.3, -2), (_T['t0'] + 0.6, -9), (_T['t1'] - 0.6, -9), (_T['t1'] + 0.2, -2),
        (PEAK - 0.6, -2), (PEAK - 0.35, -12), (PEAK - 0.02, -12), (PEAK, 2), (PEAK + 3.0, 0),
        (at('logo')['t0'], 0), (DUR, 0),
    ],
    'extra': [
        {'t': PEAK, 'file': 'audio/sfx/boss/boss_land_impact.mp3', 'db': 4, 'len': 1.2, 'what': 'peso no golpe letal (som do jogo, como no corte 13c)'},
        {'t': at('logo')['t0'] + 0.05, 'file': 'audio/sfx/boot-card-whoosh.mp3', 'db': -2, 'what': 'logo: entrada'},
        {'t': at('logo')['t0'] + LOGO_T['seal'], 'file': 'audio/sfx/forge-reveal.mp3', 'db': -9, 'what': 'logo: selo'},
        {'t': at('logo')['t0'] + LOGO_T['word'], 'file': 'audio/sfx/pack-card-reveal.mp3', 'db': -7, 'what': 'logo: letras GRIMOIRE'},
        {'t': at('logo')['t0'] + LOGO_T['wish'], 'file': 'audio/sfx/card-discovered.mp3', 'db': -2, 'what': 'logo: WISHLIST'},
    ],
}


def _check():
    prev = 0.0
    for c in CLIPS:
        assert abs(c['t0'] - prev) < 1e-6, c['id']
        prev = c['t1']
    return prev


def take_path(shot):
    return os.path.join(TAKES, shot + '.mkv')


def clip_map(c):
    f0 = c['s0'] * FPS
    return [(c['t0'], f0), (c['t1'], f0 + (c['t1'] - c['t0']) * FPS)]


def audio_edl():
    clips = []
    for c in CLIPS:
        if c['src'] == 'logo':
            continue
        clips.append({'id': c['id'], 'src': 'take:' + c['src'], 't0': c['t0'], 't1': c['t1'], 'map': clip_map(c)})
    return {
        'music': {'path': MUSIC, 'in': MUSIC_IN, 'out': MUSIC_IN + DUR - MUSIC_AT, 't': MUSIC_AT,
                  'fade_out': {'t0': DUR - 1.2, 't1': DUR}, 'license': 'ACE-Step 1.5 local, uso comercial'},
        'clips': clips, 'sfx': [],
    }
