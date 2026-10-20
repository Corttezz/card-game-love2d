import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import store_art

CARDS = os.environ.get("TRAILER_CARDS_DIR") or os.path.join(
    os.environ.get("APPDATA", ""), "LOVE", "card-game-trailer", "trailer", "cards")
CAPTURE = os.environ.get("STORE_CAPTURE") or os.path.join(ROOT, "tools", "preview_out", "store_capture")
OUT = os.path.join(ROOT, "steam", "store", "v2")

SIZES = {
    "header_capsule_920x430": (920, 430),
    "small_capsule_462x174": (462, 174),
    "main_capsule_1232x706": (1232, 706),
    "vertical_capsule_748x896": (748, 896),
    "library_capsule_600x900": (600, 900),
}


def card(cid, k, frame=20):
    im = Image.open(os.path.join(CARDS, "%s_%02d.png" % (cid, frame))).convert("RGBA")
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def rotate(im, deg):
    if not deg:
        return im
    return im.rotate(deg, resample=Image.NEAREST, expand=True)


def scene(name, k):
    im = Image.open(os.path.join(ROOT, "assets", "sprites", "scenes", name)).convert("RGBA")
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def cover(bg, w, h, ax=0.5, ay=0.5):
    s = max(w / bg.width, h / bg.height)
    if s > 1:
        k = int(np.ceil(s))
        bg = bg.resize((bg.width * k, bg.height * k), Image.NEAREST)
    elif s < 1:
        bg = bg.resize((max(w, int(bg.width * s + 0.5)), max(h, int(bg.height * s + 0.5))), Image.BICUBIC)
    x = int((bg.width - w) * ax)
    y = int((bg.height - h) * ay)
    return bg.crop((x, y, x + w, y + h))


def card_shadow(img, c, x, y, off=(10, 14), blur=10, alpha=150):
    sh = Image.new("RGBA", c.size, (0, 0, 0, 0))
    a = c.getchannel("A").point(lambda v: alpha if v > 0 else 0)
    sh.putalpha(a)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    img.alpha_composite(sh, (int(x + off[0]), int(y + off[1])))


def warm_light(img, cx, cy, r, color=(255, 190, 110), alpha=110):
    over = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    steps = 7
    for i in range(steps, 0, -1):
        rr = r * i / steps
        a = int(alpha * (1 - i / (steps + 1)) / 2.2)
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=color + (a,))
    over = over.filter(ImageFilter.GaussianBlur(r / 10))
    img.alpha_composite(over)


def darken(img, a=90, color=(10, 6, 12)):
    img.alpha_composite(Image.new("RGBA", img.size, color + (a,)))


def put_logo_fit(img, cx, cy, max_w, max_h):
    best = None
    for s in range(1, 30):
        lg = store_art.logo(scale=s)
        if lg.width > max_w or lg.height > max_h:
            break
        best = lg
    lg = best or store_art.logo(scale=1)
    img.alpha_composite(lg, (int(cx - lg.width / 2), int(cy - lg.height / 2)))
    return lg


def fan(img, ids, cx, by, k, spread=0.62, angles=(10, 0, -10), lift=(0.06, 0.0, 0.06), main=1):
    cards = [card(c, k) for c in ids]
    cw, ch = cards[0].width, cards[0].height
    order = [i for i in range(len(cards)) if i != main] + [main]
    n = len(cards)
    for i in order:
        c = rotate(cards[i], angles[i])
        dx = (i - (n - 1) / 2) * cw * spread
        dy = lift[i] * ch
        x = cx + dx - c.width / 2
        y = by - ch - dy - (c.height - ch) / 2
        card_shadow(img, c, x, y)
        img.alpha_composite(c, (int(x), int(y)))


def boss(img, eid, k, cx, by, tint=(0.95, 0.86, 0.92)):
    store_art.place(img, store_art.sprite(eid, k), cx, by, tint)


def concept_road(w, h):
    wide = w / h > 1.4
    bgname = "dusk_wide" if wide else "dusk_tall"
    bg = Image.open(os.path.join(CAPTURE, bgname + ".png")).convert("RGBA")
    img = cover(bg, w, h, 0.5, 0.75 if wide else 0.5)
    store_art.shade_band(img, 0, int(h * 0.5), 170, 0)
    if wide:
        k = max(1, round(h / 330))
        boss(img, "eclipse_queen", k + 1, w * 0.80, h * 0.99)
        fan(img, ["mage_fireball", "joker_boss_eclipse", "warrior_demon_form"], w * 0.36, h * 0.985, k,
            spread=0.70, lift=(0.0, 0.08, 0.0))
        store_art.shade_band(img, 0, int(h * 0.42), 120, 0)
        put_logo_fit(img, w * 0.5, h * 0.20, w * 0.90, h * 0.36)
    else:
        k = max(1, round(w / 300))
        boss(img, "eclipse_queen", k + 1, w * 0.5, h * 0.66)
        fan(img, ["mage_fireball", "joker_boss_eclipse", "warrior_demon_form"], w * 0.5, h * 0.99, max(1, k - 1),
            spread=0.72, lift=(0.0, 0.08, 0.0))
        put_logo_fit(img, w * 0.5, h * 0.13, w * 0.92, h * 0.16)
    return img


def concept_hall(w, h):
    bg = scene("castle_hall_6.png", 1)
    img = cover(bg, w, h, 0.5, 0.35)
    darken(img, 40)
    wide = w / h > 1.4
    if wide:
        k = max(1, round(h / 300))
        boss(img, "eclipse_queen", k + 1, w * 0.5, h * 0.90, tint=(0.82, 0.78, 0.88))
        c = card("joker_boss_eclipse", k)
        x, y = w * 0.16 - c.width / 2, h * 0.52 - c.height / 2
        card_shadow(img, c, x, y)
        img.alpha_composite(c, (int(x), int(y)))
        c2 = card("joker_boss_carrion", k)
        x2, y2 = w * 0.84 - c2.width / 2, h * 0.52 - c2.height / 2
        card_shadow(img, c2, x2, y2)
        img.alpha_composite(c2, (int(x2), int(y2)))
        store_art.shade_band(img, 0, int(h * 0.42), 200, 0)
        put_logo_fit(img, w * 0.5, h * 0.18, w * 0.90, h * 0.34)
    else:
        k = max(1, round(w / 300))
        boss(img, "eclipse_queen", k + 1, w * 0.5, h * 0.84, tint=(0.82, 0.78, 0.88))
        c = card("joker_boss_eclipse", max(1, k - 1))
        x, y = w * 0.5 - c.width / 2, h * 0.86 - c.height / 2
        card_shadow(img, c, x, y)
        img.alpha_composite(c, (int(x), int(y)))
        store_art.shade_band(img, 0, int(h * 0.3), 200, 0)
        put_logo_fit(img, w * 0.5, h * 0.12, w * 0.92, h * 0.16)
    return img


def concept_book(w, h):
    bg = scene("menu.png", 1)
    wide = w / h > 1.4
    img = cover(bg, w, h, 0.5, 0.9 if wide else 0.7)
    darken(img, 70)
    if wide:
        k = max(1, round(h / 300))
        warm_light(img, w * 0.5, h * 0.66, h * 0.5)
        side = [("mage_fireball", -1, 8), ("warrior_demon_form", 1, -8)]
        c = card("joker_boss_eclipse", k)
        for cid, sgn, ang in side:
            cc = rotate(card(cid, k), ang)
            xx = w * 0.5 + sgn * (c.width * 0.85) - cc.width / 2
            yy = h * 0.83 - cc.height
            card_shadow(img, cc, xx, yy)
            img.alpha_composite(cc, (int(xx), int(yy)))
        x, y = w * 0.5 - c.width / 2, h * 0.80 - c.height
        card_shadow(img, c, x, y, off=(0, 18), blur=14, alpha=170)
        img.alpha_composite(c, (int(x), int(y)))
        img2 = Image.new("RGBA", img.size, (0, 0, 0, 0))
        img2.alpha_composite(img)
        img = img2
        store_art.shade_band(img, 0, int(h * 0.36), 170, 0)
        put_logo_fit(img, w * 0.5, h * 0.17, w * 0.90, h * 0.30)
    else:
        k = max(1, round(w / 300))
        warm_light(img, w * 0.5, h * 0.55, w * 0.55)
        c = card("joker_boss_eclipse", k + 1)
        x, y = w * 0.5 - c.width / 2, h * 0.70 - c.height
        card_shadow(img, c, x, y, off=(0, 18), blur=14, alpha=170)
        img.alpha_composite(c, (int(x), int(y)))
        store_art.shade_band(img, 0, int(h * 0.25), 150, 0)
        put_logo_fit(img, w * 0.5, h * 0.11, w * 0.92, h * 0.15)
    return img


def small(concept):
    w, h = 924, 348
    if concept == "road":
        bg = Image.open(os.path.join(CAPTURE, "dusk_small.png")).convert("RGBA")
        img = cover(bg, w, h)
    elif concept == "hall":
        img = cover(scene("castle_hall_6.png", 1), w, h, 0.5, 0.3)
        darken(img, 60)
    else:
        img = cover(scene("menu.png", 1), w, h, 0.5, 0.85)
        darken(img, 70)
    store_art.shade_band(img, 0, h, 120, 120)
    put_logo_fit(img, w / 2, h / 2, w * 0.94, h * 0.78)
    return img.resize((462, 174), Image.NEAREST)


CONCEPTS = {"road": concept_road, "hall": concept_hall, "book": concept_book}


def build(names=None):
    for cname, fn in CONCEPTS.items():
        if names and cname not in names:
            continue
        d = os.path.join(OUT, cname)
        os.makedirs(d, exist_ok=True)
        for key, (w, h) in SIZES.items():
            img = small(cname) if key.startswith("small") else fn(w, h)
            img.convert("RGB").save(os.path.join(d, key + ".png"), optimize=True)
        print("[ok] capsulas %s -> %s" % (cname, d))


def tiny_sheet():
    rows = []
    for cname in CONCEPTS:
        d = os.path.join(OUT, cname)
        hd = Image.open(os.path.join(d, "header_capsule_920x430.png"))
        sm = Image.open(os.path.join(d, "small_capsule_462x174.png"))
        tiny = sm.resize((120, 45), Image.BILINEAR).resize((240, 90), Image.NEAREST)
        mid = hd.resize((231, 108), Image.BILINEAR)
        row = Image.new("RGB", (920 + 20 + 462 + 20 + 240 + 20 + 231, 430), (24, 20, 26))
        row.paste(hd, (0, 0))
        row.paste(sm, (940, 0))
        row.paste(tiny, (940 + 482, 0))
        row.paste(mid, (940 + 482 + 260, 0))
        vc = Image.open(os.path.join(d, "vertical_capsule_748x896.png")).resize((180, 216))
        row.paste(vc, (940, 200))
        lc = Image.open(os.path.join(d, "library_capsule_600x900.png")).resize((140, 210))
        row.paste(lc, (1140, 200))
        rows.append(row)
    sheet = Image.new("RGB", (rows[0].width, sum(r.height + 10 for r in rows)), (10, 8, 12))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height + 10
    p = os.path.join(OUT, "_comparativo.png")
    sheet.save(p)
    print("[ok] comparativo ->", p)


if __name__ == "__main__":
    build(sys.argv[1:] or None)
    tiny_sheet()
