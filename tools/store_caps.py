"""Artes da loja da Steam (capsulas, hero, fundo, logo, icones).

  python tools/store_caps.py capture   # cenas do jogo, ~7 s cada, um lovec por vez
  python tools/store_caps.py build     # monta em steam/store (ou CAPS_OUT)

O chefe das capsulas NAO e colado: LOJA_HERO faz o jogo desenhar o corpo na
estrada, com a luz do lugar, a sombra no pe e a aura dele.
"""
import os, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import store_art as S
from PIL import Image, ImageFilter
import numpy as np
ID = "card-game-storeart096"
A = os.path.join(os.environ["APPDATA"], "LOVE", ID)
OUTD = os.environ.get("CAPS_OUT", S.OUT)
KIND = os.environ.get("CAPS_KIND", "fork_shop")
FACES = os.environ.get("CAPS_FACES", "card_faces_notext")
os.makedirs(OUTD, exist_ok=True)
CARDS = ("warrior_colossus_blow,mage_meteor_strike,rogue_death_mark,"
         "joker_boss_eclipse,warrior_demon_form,rogue_shooting_star")
# tag, tamanho, ato, chefe,escala,x,y do pe na captura (80 px de barra no topo)
SHOTS = [
    ("b_main", "1232x786", 6, "eclipse_queen,3,616,715"),
    ("b_head", "1232x786", 6, "eclipse_queen,2,634,585"),
    ("b_vert", "1600x976", 6, "eclipse_queen,3,800,797"),
    ("b_lcap", "1600x980", 1, "carrion_king,3,800,800"),
    ("b_lhead", "1600x980", 1, "carrion_king,2,818,655"),
    ("s924", "924x428", 6, None),
    ("pb", "1438x890", 3, None),
    ("hero", "3840x1320", 6, None),
]


def capture():
    env = dict(os.environ, CARDGAME_HEADLESS="1", CARDGAME_IDENTITY=ID)

    def run(args, extra):
        r = subprocess.run([S.LOVEC, ".", "test_one"] + args, cwd=S.ROOT, env=dict(env, **extra),
                           creationflags=0x08000000 if os.name == "nt" else 0)
        print("[cap]", args, extra.get("LOJA_TAG", ""), r.returncode, flush=True)
        if r.returncode:
            sys.exit(r.returncode)
    run(["export_card_faces"], dict(CARD_IDS=CARDS, CARD_LOCALE="en", CARD_SCALE="1", CARD_NOTEXT="1"))
    for tag, size, act, hero in SHOTS:
        x = dict(LOJA_NOLABELS="1", LOJA_VIRTUAL=size, LOJA_TAG=tag)
        if hero:
            x["LOJA_HERO"] = hero
        run(["screenshot_loja_base", "%d:shop" % act], x)


if sys.argv[1:] == ["capture"]:
    capture()
    sys.exit(0)
if sys.argv[1:] != ["build"]:
    sys.exit(__doc__)


def road(tag, act, crop_w=None, cx=0.5):
    im = Image.open(os.path.join(A, "loja_base", tag, "ato%d" % act, KIND + ".png")).convert("RGBA")
    im = im.crop((0, 80, im.width, im.height))
    if crop_w:
        x = int(im.width * cx - crop_w / 2)
        x = max(0, min(im.width - crop_w, x))
        im = im.crop((x, 0, x + crop_w, im.height))
    return im


def card(cid, k):
    im = Image.open(os.path.join(A, FACES, cid + ".png")).convert("RGBA")
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def drop(img, spr, x, y, off):
    a = np.asarray(spr).copy()
    sh = np.zeros_like(a)
    sh[..., 3] = (a[..., 3] > 0) * 150
    sh[..., :3] = (8, 4, 8)
    img.alpha_composite(Image.fromarray(sh), (x + off, y + off))
    img.alpha_composite(spr, (x, y))


def fan(img, ids, k, cx, by, step, lift):
    """Mao de cartas: a do meio sobe lift px e fica por cima das pontas."""
    cs = [card(c, k) for c in ids]
    n = len(cs)
    order = sorted(range(n), key=lambda i: -abs(i - (n - 1) / 2))
    for i in order:
        c = cs[i]
        d = i - (n - 1) / 2
        x = int(cx + d * step - c.width / 2)
        y = int(by - c.height - (lift if d == 0 else 0))
        drop(img, c, x, y, 2 * k)


HAND = ["mage_meteor_strike", "joker_boss_eclipse", "rogue_death_mark"]
HAND_L = ["warrior_colossus_blow", "warrior_demon_form", "rogue_shooting_star"]
out = {}


def save(img, name, rgb=True):
    p = os.path.join(OUTD, name)
    (img.convert("RGB") if rgb else img).save(p, optimize=True)
    out[name] = img.size
    print("[out]", name, img.size, os.path.getsize(p) // 1024, "KB")


# main 1232x706: estrada com a loja, rainha no caminho, mao de cartas
im = road("b_main", 6)
fan(im, HAND, 2, 250, im.height + 70, 150, 34)
S.shade_band(im, 0, int(im.height * 0.36), 150, 0)
S.put_logo(im, im.width / 2, im.height * 0.17, 4)
save(im, "main_capsule_1232x706.png")

# header 920x430
im = road("b_head", 6, 920)
im = im.crop((0, 88, 920, 518))   # o poste do cruzamento fica abaixo do logo
fan(im, HAND, 1, 150, im.height + 20, 82, 18)
S.shade_band(im, 0, int(im.height * 0.42), 150, 0)
S.put_logo(im, im.width / 2, im.height * 0.20, 3)
save(im, "header_capsule_920x430.png")

# small 462x174: compoe em 924x348 e reduz /2 nearest; logo quase na largura toda
im = road("s924", 6)
S.shade_band(im, 0, im.height, 150, 40)
S.put_logo(im, im.width / 2, im.height * 0.42, 5)
sm = im.resize((462, 174), Image.NEAREST)
save(sm, "small_capsule_462x174.png")

# vertical 748x896
im = road("b_vert", 6, 748)
fan(im, HAND, 2, im.width / 2, im.height + 90, 170, 40)
S.shade_band(im, 0, int(im.height * 0.28), 150, 0)
S.put_logo(im, im.width / 2, im.height * 0.12, 3)
save(im, "vertical_capsule_748x896.png")

# page background 1438x810: mundo escurecido e dessaturado
pb = road("pb", 3)
arr = np.asarray(pb.convert("RGB")).astype(np.float32)
g = arr.mean(axis=2, keepdims=True)
arr = (arr * 0.45 + g * 0.55) * 0.42
save(Image.fromarray(arr.clip(0, 255).astype(np.uint8)), "page_background_1438x810.png")

# biblioteca 600x900 (ato 1)
im = road("b_lcap", 1, 600)
fan(im, HAND_L, 2, im.width / 2, im.height + 90, 150, 40)
S.shade_band(im, 0, int(im.height * 0.25), 150, 0)
S.put_logo(im, im.width / 2, im.height * 0.10, 3)
save(im, "library_capsule_600x900.png")

im = road("b_lhead", 1, 920)
im = im.crop((0, 158, 920, 588))
fan(im, HAND_L, 1, 150, im.height + 20, 82, 18)
S.shade_band(im, 0, int(im.height * 0.42), 150, 0)
S.put_logo(im, im.width / 2, im.height * 0.20, 3)
save(im, "library_header_920x430.png")

# hero 3840x1240 (#1950, 2a recusa "text or logo"): cenario sem chefe, sem a placa
# da cerca e sem o poste com lanterna; o lado do logo da Steam fica livre
base = Image.open(os.path.join(A, "loja_base", "hero", "ato6", "lm_shop.png")).convert("RGBA")
base = base.crop((0, 80, base.width, base.height))


def patch(im, box, dx):
    """Cobre `box` com o trecho do mesmo y deslocado dx px (chao e mato correm na horizontal)."""
    x0, y0, x1, y1 = box
    im.paste(im.crop((x0 + dx, y0, x1 + dx, y1)), (x0, y0))


def blur_top(im, sigma=8, y_full=480, y_end=640):
    """#1950, 3a rodada: o detector da Steam le o pixel art nitido da faixa de cima
    (mato e sol listrado) como texto. Gaussiano sigma 8 ate y_full, sumindo em
    degrade linear ate y_end; dai pra baixo fica nitido."""
    soft = im.filter(ImageFilter.GaussianBlur(sigma))
    ramp = [255 if y < y_full else 0 if y >= y_end else round(255 * (y_end - y) / (y_end - y_full))
            for y in range(im.height)]
    mask = Image.new("L", (1, im.height))
    mask.putdata(ramp)
    return Image.composite(soft, im, mask.resize(im.size))


patch(base, (2791, 930, 2890, 995), 150)
patch(base, (1718, 420, 1812, 560), -120)
save(blur_top(base), "library_hero_3840x1240.png")

# logo 1280x720 transparente
lg = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
k = max(k for k in range(1, 11) if S.logo(1).width * k <= 1280 * 0.94)
l = S.logo(k)
lg.alpha_composite(l, ((1280 - l.width) // 2, (720 - l.height) // 2))
save(lg, "library_logo_1280x720.png", rgb=False)

# icones: comunidade 184, app 32x32 jpg, atalho .ico
save(S.community_icon(), "community_icon_184x184.png")
src = Image.open(os.path.join(S.ROOT, "assets/branding/icon_1024.png")).convert("RGBA")
edge = src.getpixel((src.width // 2, src.height // 40))[:3]
base = Image.new("RGBA", src.size, edge + (255,))
base.alpha_composite(src)
base.convert("RGB").resize((32, 32), Image.LANCZOS).save(os.path.join(OUTD, "app_icon_32x32.jpg"), quality=95)
out["app_icon_32x32.jpg"] = (32, 32)
src.save(os.path.join(OUTD, "shortcut_icon.ico"),
         sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
out["shortcut_icon.ico"] = "16..256"
print("TOTAL", len(out))
