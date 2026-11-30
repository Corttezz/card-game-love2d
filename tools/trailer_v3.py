import json
import math
import os
import random
import re
import subprocess
import nowin  # noqa: E402,F401
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import store_art

SRC = os.environ.get("TRAILER_SRC") or os.path.join(
    os.environ.get("APPDATA", ""), "LOVE", "card-game-trailer-1080", "trailer")
AI = os.path.join(ROOT, "build", "trailer", "ai")
ORIG = os.path.join(ROOT, "build", "trailer", "ai_orig")
BRAND = os.path.join(ROOT, "build", "trailer", "brand")
LOGO_DIR = os.environ.get("TRAILER_LOGO_DIR") or os.path.join(ROOT, "build", "trailer", "brand_runemoire")
SFX_BLOCK = re.compile(r"gold|coin|cash|button|menu|purchase|achiev|shop[A-Z]|cardDeal|narrator|blip|tick$", re.I)
OUT = os.path.join(ROOT, "build", "trailer")
W, H = (int(v) for v in os.environ.get("TRAILER_OUT", "1920x1080").split("x"))
FPS = 60
K = W // 1920
SR = 48000
SRC_FPS = 60

PARCH = (244, 226, 188)
INK = (16, 10, 10)
GOLD = (236, 190, 96)
VHS = (232, 236, 240)


def src_path(name):
    if name.startswith("ai:"):
        return os.path.join(AI, name[3:] + ".mp4")
    if name.startswith("orig:"):
        return os.path.join(ORIG, name[5:] + ".mp4")
    if name.startswith("4k:"):
        return os.path.join(ROOT, "build", "trailer", "ai_4k", name[3:] + ".mp4")
    if name.startswith("brand:"):
        if name.startswith("brand:logo_"):
            return os.path.join(LOGO_DIR, name[6:] + ".mp4")
        return os.path.join(BRAND, name[6:] + ".mp4")
    return os.path.join(SRC, name + ".mkv")


_fps_cache = {}


def src_fps(name):
    if name in _fps_cache:
        return _fps_cache[name]
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                          "stream=r_frame_rate", "-of", "csv=p=0", src_path(name)],
                         capture_output=True, text=True).stdout.strip()
    a, b = (out.split("/") + ["1"])[:2]
    f = float(a) / float(b or 1)
    _fps_cache[name] = f
    return f


def probe_size(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                          "stream=width,height", "-of", "csv=p=0", path],
                         capture_output=True, text=True).stdout.strip()
    w, h = out.split(",")[:2]
    return int(w), int(h)


def clip_frames(seg):
    name = seg["src"]
    path = src_path(name)
    sf = src_fps(name)
    a, b = seg["a"], seg["b"]
    sp = seg.get("speed", 1.0)
    dur_out = (b - a) / sf / sp
    n = int(round(dur_out * FPS))
    iw, ih = probe_size(path)
    z0, z1 = seg.get("z", 1.0), seg.get("z2", seg.get("z", 1.0))
    c0 = seg.get("c", (0.5, 0.5))
    c1 = seg.get("c2", c0)
    zexp = "%f+(%f)*(1-cos(PI*on/%d))/2" % (z0, z1 - z0, max(1, n - 1))
    cx = "(%f+(%f)*(1-cos(PI*on/%d))/2)" % (c0[0], c1[0] - c0[0], max(1, n - 1))
    cy = "(%f+(%f)*(1-cos(PI*on/%d))/2)" % (c0[1], c1[1] - c0[1], max(1, n - 1))
    xexp = "max(0,min(iw-iw/zoom,iw*%s-iw/zoom/2))" % cx
    yexp = "max(0,min(ih-ih/zoom,ih*%s-ih/zoom/2))" % cy
    flags = "neighbor" if (name.startswith("ai:") or name.startswith("brand:")) else "lanczos"
    big = 1 if (iw >= W and z0 <= 1.0001 and z1 <= 1.0001) else 2
    vf = ("setpts=PTS/%f,fps=%d,scale=%d:%d:flags=%s,zoompan=z='%s':x='%s':y='%s':d=1:s=%dx%d:fps=%d"
          % (sp, FPS, W * big, H * big, flags, zexp, xexp, yexp, W, H, FPS))
    cmd = ["ffmpeg", "-v", "error", "-ss", "%.4f" % (a / sf), "-i", path, "-frames:v", str(n),
           "-vf", vf, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, bufsize=W * H * 3 * 4)
    size = W * H * 3
    got = 0
    last = None
    while got < n:
        buf = p.stdout.read(size)
        if len(buf) < size:
            break
        last = Image.frombytes("RGB", (W, H), buf)
        got += 1
        yield last
    p.stdout.close()
    p.wait()
    while got < n:
        got += 1
        yield last if last is not None else Image.new("RGB", (W, H))


def glyph_text(text, scale, color=PARCH, outline=INK, shadow=True):
    m = store_art.glyph_mask(text)
    pad = 3
    base = np.zeros((m.shape[0] + pad * 2, m.shape[1] + pad * 2), bool)
    base[pad:pad + m.shape[0], pad:pad + m.shape[1]] = m
    o1 = store_art.dilate(base) & ~base
    rgba = np.zeros(base.shape + (4,), np.uint8)
    if shadow:
        sil = base | o1
        sh = np.roll(np.roll(sil, 1, 0), 1, 1) & ~sil
        rgba[sh] = (0, 0, 0, 170)
    if outline is not None:
        rgba[o1] = outline + (255,)
    rgba[base] = color + (255,)
    img = Image.fromarray(rgba)
    img = img.crop(img.getbbox())
    return img.resize((img.width * scale, img.height * scale), Image.NEAREST)


def wrap_lines(text, max_chars):
    words, lines, cur = text.split(), [], ""
    for w in words:
        if len(cur) + len(w) + (1 if cur else 0) > max_chars:
            lines.append(cur)
            cur = w
        else:
            cur = (cur + " " + w) if cur else w
    if cur:
        lines.append(cur)
    return lines


_layers = {}


def layer_caption(text, pos="low", scale=5, sub=None, color=PARCH, band_a=160, ypos=None):
    key = ("cap", text, pos, scale, sub, color, band_a, ypos)
    if key in _layers:
        return _layers[key]
    scale = scale * K
    lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    t = glyph_text(text, scale, color)
    s = glyph_text(sub, max(2, scale - 2 * K), GOLD) if sub else None
    th = t.height + ((s.height + 20 * K) if s else 0)
    y = {"center": (H - th) // 2, "top": 110 * K}.get(pos, H - th - 140 * K) if ypos is None else int(ypos * H - th / 2)
    band = Image.new("L", (W, th + 140 * K), 0)
    d = ImageDraw.Draw(band)
    for i in range(band.height):
        a = 1 - abs((i - band.height / 2) / (band.height / 2))
        d.line([(0, i), (W, i)], fill=int(band_a * min(1, a * 1.7)))
    shade = Image.new("RGBA", (W, band.height), (6, 3, 5, 255))
    shade.putalpha(band)
    lay.alpha_composite(shade, (0, max(0, y - 70 * K)))
    lay.alpha_composite(t, ((W - t.width) // 2, y))
    if s:
        lay.alpha_composite(s, ((W - s.width) // 2, y + t.height + 20 * K))
    _layers[key] = lay
    return lay


def layer_label(text, x, y, scale=3, color=GOLD):
    key = ("lab", text, x, y, scale, color)
    if key in _layers:
        return _layers[key]
    lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    t = glyph_text(text, scale * K, color)
    lay.alpha_composite(t, (int(x * W - t.width / 2), int(y * H - t.height / 2)))
    _layers[key] = lay
    return lay


def layer_osd(text, corner="tl"):
    key = ("osd", text, corner)
    if key in _layers:
        return _layers[key]
    lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    t = glyph_text(text, 4, VHS, outline=None, shadow=True)
    pos = {"tl": (90, 70), "tr": (W - t.width - 90, 70), "bl": (90, H - t.height - 70)}[corner]
    lay.alpha_composite(t, pos)
    _layers[key] = lay
    return lay


def quote_frame(text, source, t, dur):
    key = ("quote", text, source)
    if key not in _layers:
        img = Image.new("RGB", (W, H), (8, 6, 8))
        lines = wrap_lines('"' + text + '"', 26)
        rendered = [glyph_text(l, 5 * K, PARCH, outline=None, shadow=False) for l in lines]
        src = glyph_text(source, 3 * K, GOLD, outline=None, shadow=False)
        total = sum(r.height for r in rendered) + 26 * K * (len(rendered) - 1) + 50 * K + src.height
        y = (H - total) // 2
        for r in rendered:
            img.paste(r, ((W - r.width) // 2, y), r)
            y += r.height + 26 * K
        y += 24 * K
        img.paste(src, ((W - src.width) // 2, y), src)
        _layers[key] = img
    base = _layers[key]
    fa = min(1.0, t / 0.12, (dur - t) / 0.3)
    out = Image.blend(Image.new("RGB", (W, H)), base, max(0, fa))
    if t < 0.14:
        out = Image.blend(out, Image.new("RGB", (W, H), (70, 52, 30)), 0.5 * (1 - t / 0.14))
    return scanlines(out, 0.12)


def scanlines(im, strength=0.12):
    a = np.asarray(im).astype(np.float32)
    a[1::3] *= (1 - strength)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def vhs_noise(t, seed=0, base=None, amount=1.0):
    rng = np.random.default_rng(seed + int(t * 1000))
    small = rng.integers(0, 255, (H // 6, W // 6), dtype=np.uint8)
    noise = Image.fromarray(small, "L").resize((W, H), Image.NEAREST).convert("RGB")
    if base is None:
        img = noise
    else:
        img = Image.blend(base, noise, min(1, 0.55 * amount))
    a = np.asarray(img).copy()
    roll = int((t * 997) % H)
    band = 40
    a[roll:roll + band] = (a[roll:roll + band] * 0.4 + 140).clip(0, 255)
    shift = int(rng.integers(-40, 40) * amount)
    for y0 in rng.integers(0, H - 20, 6):
        a[y0:y0 + 14] = np.roll(a[y0:y0 + 14], shift, axis=1)
    return Image.fromarray(a.astype(np.uint8))


def chroma(im, px=4):
    r, g, b = im.split()
    r = r.transform(im.size, Image.AFFINE, (1, 0, px, 0, 1, 0))
    b = b.transform(im.size, Image.AFFINE, (1, 0, -px, 0, 1, 0))
    return Image.merge("RGB", (r, g, b))


def shake(im, t, amp):
    if amp <= 0:
        return im
    dx = int(math.sin(t * 91.0) * amp)
    dy = int(math.cos(t * 73.0) * amp)
    return im.transform(im.size, Image.AFFINE, (1, 0, dx, 0, 1, dy), fillcolor=(0, 0, 0))


def tv_on(base, u):
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    if u < 0.12:
        k = u / 0.12
        r = int(2 + 5 * k)
        d.ellipse([W // 2 - r, H // 2 - r, W // 2 + r, H // 2 + r], fill=(255, 255, 255))
    elif u < 0.38:
        k = (u - 0.12) / 0.26
        w = int(12 + (W - 12) * (k ** 0.6))
        d.rectangle([(W - w) // 2, H // 2 - 2, (W + w) // 2, H // 2 + 2], fill=(255, 255, 255))
    else:
        k = min(1.0, (u - 0.38) / 0.5)
        h = max(4, int(H * (k ** 1.6)))
        sq = base.resize((W, h), Image.BILINEAR)
        bright = Image.blend(sq, Image.new("RGB", (W, h), (255, 255, 255)), max(0.0, 1 - k * 1.3))
        img.paste(bright, (0, (H - h) // 2))
    return img


_frame = {}


def frame_assets():
    if "f" not in _frame:
        fp = os.path.join(BRAND, "tv_frame.png")
        jp = os.path.join(BRAND, "tv_frame_screen.json")
        if os.path.exists(fp) and os.path.exists(jp):
            r = json.load(open(jp, encoding="utf-8"))
            if isinstance(r, dict) and "x" not in r:
                r = r.get("opening") or r.get("screen") or r
            gp = os.path.join(BRAND, "tv_glass.png")
            _frame["f"] = (Image.open(fp).convert("RGBA"), (int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])),
                           Image.open(gp).convert("RGBA") if os.path.exists(gp) else None)
        else:
            _frame["f"] = None
    return _frame["f"]


def in_frame(im):
    fa = frame_assets()
    if not fa:
        return im
    frame, (x, y, w, h), glass = fa
    out = Image.new("RGBA", (W, H), (6, 4, 6, 255))
    out.paste(im.resize((w, h), Image.LANCZOS), (x, y))
    if glass is not None:
        out.alpha_composite(glass)
    out.alpha_composite(frame)
    return out.convert("RGB")


def glass_over(im):
    if "g" not in _frame:
        g = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(g)
        step = 4 * max(1, K)
        for i in range(0, int(W * 0.42), step):
            a = int(16 * (1 - i / (W * 0.42)))
            d.line([(i, 0), (0, int(i * 0.9))], fill=(255, 240, 220, a), width=step)
        _frame["g"] = g
    return Image.alpha_composite(im.convert("RGBA"), _frame["g"]).convert("RGB")


def tv_off(base, u):
    img = Image.new("RGB", (W, H))
    if u < 0.55:
        k = u / 0.55
        h = max(4, int(H * (1 - k) ** 2))
        squashed = base.resize((W, h), Image.BILINEAR)
        bright = Image.blend(squashed, Image.new("RGB", (W, h), (255, 255, 255)), min(1, k * 1.4))
        img.paste(bright, (0, (H - h) // 2))
    elif u < 0.9:
        k = (u - 0.55) / 0.35
        w = max(6, int(W * (1 - k) ** 3))
        d = ImageDraw.Draw(img)
        d.rectangle([(W - w) // 2, H // 2 - 2, (W + w) // 2, H // 2 + 2], fill=(255, 255, 255))
    else:
        k = (u - 0.9) / 0.1
        r = int(6 * (1 - k)) + 1
        d = ImageDraw.Draw(img)
        d.ellipse([W // 2 - r, H // 2 - r, W // 2 + r, H // 2 + r], fill=(255, 255, 255))
    return img


def crt_collapse(base, k):
    # k = 0: full picture, k = 1: dark. The picture squeezes into a bright scan line that shrinks and dies (old CRT).
    img = Image.new("RGB", (W, H), (4, 3, 5))
    if k < 0.68:
        kk = k / 0.68
        h = max(3 * K, int(H * (1 - kk) ** 2.2))
        sq = base.resize((W, h), Image.BILINEAR)
        sq = Image.blend(sq, Image.new("RGB", (W, h), (236, 240, 255)), 0.6 * kk)
        img.paste(sq, (0, (H - h) // 2))
        img = chroma(img, max(1, int(5 * kk)) * K)
    elif k < 1.0:
        kk = (k - 0.68) / 0.32
        w = int(W * (1 - kk) ** 2)
        if w > 2:
            d = ImageDraw.Draw(img)
            c = int(250 - 150 * kk)
            d.rectangle([(W - w) // 2, H // 2 - 2 * K, (W + w) // 2, H // 2 + 2 * K], fill=(c, c, min(255, c + 12)))
    return scanlines(img, 0.25)


def card_frame(tt, seed=0):
    # black screen of an old set: faint grain, scanlines and a slow brightness breath
    rng = np.random.default_rng(seed * 7919 + int(tt * 60))
    g = rng.integers(0, 9, (H // 4, W // 4), dtype=np.uint8)
    base = np.asarray(Image.fromarray(g, "L").resize((W, H), Image.NEAREST)).astype(np.int16)
    lvl = 5 + 2 * math.sin(tt * 9.0)
    a = np.clip(base + lvl, 0, 255).astype(np.uint8)
    return scanlines(Image.fromarray(np.dstack([a, a, a])), 0.2)


def endcard(t, dur, tagline, cta, bg=None):
    key = ("end", tagline, cta)
    if key not in _layers:
        img = Image.new("RGBA", (W, H), (8, 5, 9, 255))
        lg = store_art.logo(scale=9)
        img.alpha_composite(lg, ((W - lg.width) // 2, int(H * 0.30)))
        if tagline:
            tg = glyph_text(tagline, 5, PARCH)
            img.alpha_composite(tg, ((W - tg.width) // 2, int(H * 0.30) + lg.height + 46))
        if cta:
            ct = glyph_text(cta, 6, GOLD)
            img.alpha_composite(ct, ((W - ct.width) // 2, int(H * 0.74)))
        _layers[key] = img.convert("RGB")
    base = _layers[key]
    fa = min(1.0, t / 0.5)
    out = Image.blend(Image.new("RGB", (W, H)), base, fa)
    return scanlines(out, 0.10)


_bezel = {}


def bezel_assets():
    if "m" not in _bezel:
        mp = os.path.join(BRAND, "bezel_mask.png")
        rp = os.path.join(BRAND, "bezel_ring.png")
        if os.path.exists(mp) and os.path.exists(rp):
            m = np.asarray(Image.open(mp).convert("L").resize((W, H), Image.NEAREST)) > 127
            ring = np.asarray(Image.open(rp).convert("RGB").resize((W, H), Image.NEAREST))
            _bezel["m"] = (m[:, :, None], ring)
        else:
            _bezel["m"] = None
    return _bezel["m"]


def keep_bezel(im):
    ba = bezel_assets()
    if not ba:
        return im
    m, ring = ba
    a = np.asarray(im)
    return Image.fromarray(np.where(m, ring, a))


def hit_fx(im, tt, hits):
    best = None
    for h in hits:
        dt = tt - h
        if 0 <= dt < 0.3 and (best is None or dt < best):
            best = dt
    if best is None:
        return im
    k = math.exp(-best * 14)
    a = np.asarray(im).astype(np.int16)
    a = (a + int(70 * k)).clip(0, 255).astype(np.uint8)
    out = Image.fromarray(a)
    amp = 5 * K * math.exp(-best * 9)
    if amp >= 1:
        out = shake(out, tt, amp)
    return out


_noise = {}


def rune_noise(key):
    if key not in _noise:
        rng = np.random.default_rng(abs(hash(key)) % (2 ** 32))
        n = rng.random((H // 8, W // 8)).astype(np.float32)
        img = Image.fromarray((n * 255).astype(np.uint8), "L").resize((W, H), Image.BILINEAR)
        img = img.filter(ImageFilter.GaussianBlur(3 * K))
        _noise[key] = np.asarray(img).astype(np.float32) / 255.0
    return _noise[key]


def embers(tt, key, y0, y1, n=36):
    lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    rng = np.random.default_rng(abs(hash(key)) % (2 ** 32))
    xs = rng.random(n)
    ph = rng.random(n)
    sp = 0.4 + rng.random(n) * 0.8
    for i in range(n):
        u = ((tt * sp[i] * 0.25) + ph[i]) % 1.0
        x = int((xs[i] + 0.03 * math.sin(tt * 2 + ph[i] * 9)) * W) % W
        y = int(y1 - u * (y1 - y0))
        a = int(200 * (1 - u) * min(1, u * 6))
        s = 2 * K if ph[i] > 0.5 else 3 * K
        d.rectangle([x, y, x + s, y + s], fill=(255, 170 + int(60 * ph[i]), 60, a))
    return lay


def rune_caption(ov, lt, tt):
    lay = layer_caption(ov["text"], ov.get("pos", "low"), ov.get("scale", 5), ov.get("sub"), band_a=ov.get("band", 160), ypos=ov.get("y"))
    fin = ov.get("fade", 0.45)
    dur = ov["dur"]
    u = min(1.0, lt / fin) if fin else 1.0
    v = min(1.0, (dur - lt) / fin) if fin else 1.0
    key = ("rn", ov["text"])
    noise = rune_noise(key)
    alpha = np.asarray(lay.getchannel("A")).astype(np.float32) / 255.0
    thr = u * 1.15 - 0.15
    reveal = np.clip((thr - noise) / 0.12, 0, 1)
    out_thr = v * 1.15 - 0.15
    hide = np.clip((out_thr - noise) / 0.12, 0, 1)
    a = (alpha * reveal * hide * 255).astype(np.uint8)
    rgb = np.asarray(lay.convert("RGB"))
    res = Image.fromarray(np.dstack([rgb, a]), "RGBA")
    if u < 1.0:
        res = Image.merge("RGBA", (*chroma(res.convert("RGB"), int(6 * (1 - u)) * K).split(), res.getchannel("A")))
    bb = lay.getbbox()
    if bb:
        em = embers(tt, key, bb[1] - 40 * K, bb[3] + 40 * K)
        ea = em.getchannel("A").point(lambda p: int(p * min(u, v)))
        em.putalpha(ea)
        res = Image.alpha_composite(res, em)
    return res


def apply_overlays(im, tt, overlays):
    for ov in overlays:
        if not (ov["t"] <= tt < ov["t"] + ov["dur"]):
            continue
        lt = tt - ov["t"]
        kind = ov.get("kind", "caption")
        if kind == "rune":
            im = Image.alpha_composite(im.convert("RGBA"), rune_caption(ov, lt, tt)).convert("RGB")
            continue
        if kind == "caption":
            lay = layer_caption(ov["text"], ov.get("pos", "low"), ov.get("scale", 5), ov.get("sub"))
        elif kind == "label":
            lay = layer_label(ov["text"], ov.get("x", 0.5), ov.get("y", 0.2), ov.get("scale", 3))
        elif kind == "osd":
            if int(lt * 2) % 2 == 1 and ov.get("blink"):
                continue
            lay = layer_osd(ov["text"], ov.get("corner", "tl"))
        else:
            continue
        fade = ov.get("fade", 0.25)
        fa = min(1, lt / fade if fade else 1, (ov["dur"] - lt) / fade if fade else 1)
        if fa < 1:
            lay = lay.copy()
            lay.putalpha(lay.getchannel("A").point(lambda v: int(v * max(0, fa))))
        im = Image.alpha_composite(im.convert("RGBA"), lay).convert("RGB")
    return im


def resolve(v, starts):
    if isinstance(v, str) and v.startswith("seg:"):
        m = re.match(r"^seg:(-?\d+)([+-][\d.]+)?$", v)
        return starts[int(m.group(1))] + (float(m.group(2)) if m.group(2) else 0.0)
    return v


def seg_dur(seg):
    if "src" in seg:
        n = int(round((seg["b"] - seg["a"]) / src_fps(seg["src"]) / seg.get("speed", 1.0) * FPS))
        return n / FPS
    return int(round(seg["dur"] * FPS)) / FPS


def plan(edl):
    starts, t = [], 0.0
    for s in edl:
        starts.append(t)
        t += seg_dur(s)
    starts.append(t)
    return starts, t


def zoom_img(im, z, cx=0.5, cy=0.5):
    if abs(z - 1) < 1e-3:
        return im
    if z > 1:
        cw, ch = W / z, H / z
        x0 = min(max(cx * W - cw / 2, 0), W - cw)
        y0 = min(max(cy * H - ch / 2, 0), H - ch)
        return im.resize((W, H), Image.BILINEAR, box=(x0, y0, x0 + cw, y0 + ch))
    sm = im.resize((max(1, int(W * z)), max(1, int(H * z))), Image.BILINEAR)
    out = Image.new("RGB", (W, H))
    out.paste(sm, ((W - sm.width) // 2, (H - sm.height) // 2))
    return out


def transition(prev, cur, u, kind, tt):
    e = u * u * (3 - 2 * u)
    if kind == "dissolve":
        return Image.blend(prev, cur, e)
    if kind == "flash":
        white = Image.new("RGB", (W, H), (255, 244, 222))
        if u < 0.35:
            return Image.blend(prev, white, (u / 0.35) * 0.9)
        return Image.blend(white, cur, min(1, (u - 0.35) / 0.65) * 0.9 + 0.1)
    if kind in ("glitch", "glitch_soft"):
        base = prev if u < 0.5 else cur
        amt = 1 - abs(u - 0.5) * 2
        top = 0.85 if kind == "glitch" else 0.45
        im = vhs_noise(tt, seed=int(tt * 7), base=base, amount=top * amt)
        return chroma(im, int((10 if kind == "glitch" else 5) * amt) * max(1, K))
    if kind == "crt_off":
        return crt_collapse(prev, u)
    if kind == "crt_on":
        return crt_collapse(cur, 1 - u)
    if kind == "zoom":
        a = zoom_img(prev, 1 + 0.35 * e)
        b = zoom_img(cur, 1.25 - 0.25 * e)
        return Image.blend(a, b, e)
    return cur


def punch_at(tt, punches, amt=0.045):
    z = 1.0
    for p in punches:
        dt = tt - p
        if 0 <= dt < 0.45:
            z = max(z, 1 + amt * math.exp(-dt * 9))
    return z


def render(spec, out_mp4):
    edl = spec["edl"]
    starts, total = plan(edl)
    overlays = [dict(o, t=resolve(o["t"], starts)) for o in spec.get("overlays", [])]
    punches = [resolve(p, starts) for p in spec.get("punches", [])]
    hits = [resolve(h, starts) for h in spec.get("hits", [])]
    punch_amt = spec.get("punch", 0.045)
    enc = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24",
                            "-s", "%dx%d" % (W, H), "-r", str(FPS), "-i", "-",
                            "-c:v", "libx264", "-preset", "slow", "-crf", "14", "-pix_fmt", "yuv420p",
                            "-tune", "animation", out_mp4], stdin=subprocess.PIPE)
    last = Image.new("RGB", (W, H))
    last_clip = last
    for i, seg in enumerate(edl):
        if seg.get("kind") == "tvon" and i + 1 < len(edl) and "src" in edl[i + 1]:
            nx = dict(edl[i + 1], b=edl[i + 1]["a"] + 1)
            seg["_next"] = next(clip_frames(nx))
        t0 = starts[i]
        n = int(round(seg_dur(seg) * FPS))
        kind = seg.get("kind", "clip" if "src" in seg else "black")
        frames = clip_frames(seg) if kind == "clip" else None
        tr = seg.get("tr")
        tail = None
        if tr and i > 0 and "src" in edl[i - 1]:
            pv = edl[i - 1]
            spf = src_fps(pv["src"]) * pv.get("speed", 1.0)
            tail = clip_frames(dict(pv, a=pv["b"], b=pv["b"] + int(tr["d"] * spf) + 2))
        elif tr:
            tail = "still"
        for k in range(n):
            lt = k / FPS
            tt = t0 + lt
            if kind == "clip":
                im = next(frames)
            elif kind == "static":
                im = vhs_noise(tt, seed=i, base=last if seg.get("over") else None, amount=1.0)
            elif kind == "quote":
                im = quote_frame(seg["text"], seg["source"], lt, seg["dur"])
            elif kind == "tvon":
                nxt = seg.get("_next")
                im = tv_on(nxt if nxt is not None else Image.new("RGB", (W, H)), lt / max(0.01, seg["dur"]))
            elif kind == "tvoff":
                im = tv_off(last_clip, lt / max(0.01, seg["dur"]))
            elif kind == "end":
                im = endcard(lt, seg["dur"], seg.get("tagline"), seg.get("cta"))
            elif kind == "card":
                im = card_frame(tt, i)
            else:
                im = Image.new("RGB", (W, H))
            if tr and lt < tr["d"]:
                pf = last if tail == "still" else next(tail, last)
                im = transition(pf, im, lt / tr["d"], tr.get("type", "dissolve"), tt)
            if punches:
                pz = punch_at(tt, punches, punch_amt)
                if pz > 1.0005:
                    im = zoom_img(im, pz)
            if hits and kind == "clip":
                im = hit_fx(im, tt, hits)
            if kind == "clip":
                fx = seg.get("fx", {})
                if fx.get("flash_in") and lt < fx["flash_in"]:
                    f = 1 - lt / fx["flash_in"]
                    im = Image.blend(im, Image.new("RGB", (W, H), (255, 246, 226)), f * 0.85)
                if fx.get("static_in") and lt < fx["static_in"]:
                    im = vhs_noise(tt, seed=i, base=im, amount=1 - lt / fx["static_in"])
                if fx.get("static_out") and lt > n / FPS - fx["static_out"]:
                    u = (lt - (n / FPS - fx["static_out"])) / fx["static_out"]
                    im = vhs_noise(tt, seed=i, base=im, amount=u)
                if fx.get("fade_in") and lt < fx["fade_in"]:
                    im = Image.blend(Image.new("RGB", (W, H)), im, lt / fx["fade_in"])
                if fx.get("fade_out") and lt > n / FPS - fx["fade_out"]:
                    im = Image.blend(Image.new("RGB", (W, H)), im, max(0, (n / FPS - lt) / fx["fade_out"]))
                if fx.get("shake"):
                    a0, a1, amp = fx["shake"]
                    if a0 <= lt <= a1:
                        im = shake(im, tt, amp * (1 - (lt - a0) / max(0.01, a1 - a0)))
                if fx.get("chroma"):
                    im = chroma(im, fx["chroma"])
            im = apply_overlays(im, tt, overlays)
            if spec.get("bezel") and ((kind == "clip" and seg.get("bezel", not seg["src"].startswith("brand:")))
                                      or (kind in ("card", "tvoff") and seg.get("bezel", True))):
                im = keep_bezel(im)
            if spec.get("frame") and not seg.get("noframe"):
                im = in_frame(im)
            if spec.get("glass") and "src" in seg and not seg["src"].startswith("brand:"):
                im = glass_over(im)
            enc.stdin.write(im.tobytes())
            last = im
            if kind == "clip":
                last_clip = im
        print("[ok] trecho %d/%d %s %.2fs" % (i + 1, len(edl), seg.get("src", kind), n / FPS), flush=True)
    enc.stdin.close()
    enc.wait()
    return starts, total


_dec = {}


def decode(path):
    if path in _dec:
        return _dec[path]
    full = path if os.path.isabs(path) else os.path.join(os.environ.get("TRAILER_AUDIO_ROOT") or ROOT, path)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", full, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                         capture_output=True).stdout
    a = np.frombuffer(raw, np.float32).reshape(-1, 2).copy()
    _dec[path] = a
    return a


def place(mix, clip, t, gain=1.0, pitch=1.0):
    if pitch and abs(pitch - 1) > 0.005:
        idx = np.arange(0, len(clip) - 1, pitch)
        clip = np.stack([np.interp(idx, np.arange(len(clip)), clip[:, c]) for c in (0, 1)], 1)
    i0 = int(t * SR)
    if i0 < 0 or i0 >= len(mix):
        return
    n = min(len(clip), len(mix) - i0)
    mix[i0:i0 + n] += clip[:n] * gain


def env_gain(points, t):
    if t <= points[0][0]:
        return 10 ** (points[0][1] / 20)
    for (ta, da), (tb, db) in zip(points, points[1:]):
        if ta <= t <= tb:
            u = (t - ta) / max(1e-6, tb - ta)
            return 10 ** ((da + (db - da) * u) / 20)
    return 10 ** (points[-1][1] / 20)


def load_events():
    ev = {}
    p = os.path.join(SRC, "audio.jsonl")
    if not os.path.exists(p):
        return ev
    for line in open(p, encoding="utf-8"):
        try:
            e = json.loads(line)
        except Exception:
            continue
        ev.setdefault(e["shot"], []).append(e)
    return ev


def mix_audio(spec, starts, total):
    mix = np.zeros((int(total * SR) + SR, 2), np.float32)
    stem = np.zeros_like(mix) if os.environ.get("TRAILER_STEM") else None
    ev = load_events()
    # bus_env: one gain curve (t, dB) over the game sfx/ambient bus, so level changes ramp instead of jumping
    bus = np.zeros_like(mix) if spec.get("bus_env") else mix
    # amb_xfade (pre, fade, hold): the ambient beds of a shot start "pre" s before its cut (fading in over "fade")
    # and stop "hold" s after its end (fading out over "fade"), so the beds crossfade across cuts instead of
    # appearing and vanishing with the picture. One-shot sfx are untouched.
    axf = spec.get("amb_xfade")
    # bus_keep: sfx codes that skip the bus (and its gate) and go straight to the mix at keep_db, e.g. the TV power-on
    # heard alone over a fully silent bus before the first picture
    keep_rx = spec.get("bus_keep")
    keep = np.zeros_like(mix) if keep_rx else None
    for i, seg in enumerate(spec["edl"]):
        if "src" not in seg or ":" in seg["src"] or seg.get("mute"):
            continue
        a, b, sp = seg["a"], seg["b"], seg.get("speed", 1.0)
        abus = None
        # a segment may carry its own (pre, fade, hold), e.g. a longer tail so its bed overlaps the next shot
        sxf = seg.get("amb_xfade", axf)
        if sxf:
            pre, fd, hold = sxf
            abus = np.zeros_like(mix)
            a_lo = a - int(pre * SRC_FPS * sp)
        else:
            a_lo = a
        g = seg.get("sfx", 1.0) * spec.get("sfx_gain", 0.8)
        for e in ev.get(seg["src"], []):
            if e.get("kind") != "sfx" or not e.get("rec"):
                continue
            f = e["f"]
            amb = e.get("group") == "ambient"
            if f < (a_lo if amb else a) or f >= b or e.get("group") == "music":
                continue
            vol = e.get("volume", -1)
            vol = e.get("base", 1) if vol is None or vol < 0 else vol
            vol *= e.get("gain", 1) or 0
            if e.get("group") == "ambient":
                vol = max(vol, e.get("base", 0.04)) * spec.get("ambient_gain", 0.4) * 4
            if vol <= 0:
                continue
            code = e.get("code", "")
            allow = seg.get("sfx_allow")
            if allow and not re.search(allow, code):
                continue
            for rx, db in list((spec.get("sfx_boost") or {}).items()) + list((seg.get("sfx_boost") or {}).items()):
                if re.search(rx, code):
                    vol *= 10 ** (db / 20)
            if not allow and SFX_BLOCK.search(code):
                continue
            if e.get("group") == "ambient" and seg.get("ambient", 1.0) <= 0:
                continue
            if e.get("group") == "ambient":
                vol *= seg.get("ambient", 1.0)
            pitch = e.get("pitch", -1)
            pitch = 1.0 if pitch is None or pitch <= 0 else pitch
            try:
                tgt = abus if (abus is not None and amb) else bus
                if keep is not None and re.search(keep_rx, code):
                    tgt = keep
                clip = decode(e["path"])
                # sfx_fade {rx: (s, from_db)}: the clip enters on a dB ramp instead of at full level
                for rx, (fs_, fdb) in (seg.get("sfx_fade") or {}).items():
                    if re.search(rx, code):
                        nf = min(len(clip), int(fs_ * SR))
                        clip = clip.copy()
                        clip[:nf] *= (10 ** (fdb * (1 - np.arange(nf) / nf) / 20)).astype(np.float32)[:, None]
                        break
                # sfx_attack [(f, rx, s, db)]: one event (by its source frame) starts on its first audible sample (the file's
                # leading silence cut, so the strike lands on the hit frame) and gets db more on its attack, falling to 0 dB over s
                for af, rx, as_, adb in seg.get("sfx_attack") or ():
                    if af == f and re.search(rx, code):
                        on = np.nonzero(np.abs(clip).max(axis=1) > np.abs(clip).max() * 10 ** (-40 / 20))[0]
                        clip = clip[max(0, int(on[0]) - int(0.005 * SR)) if len(on) else 0:].copy()
                        nf = min(len(clip), int(as_ * SR))
                        clip[:nf] *= (10 ** (adb * (1 - np.arange(nf) / nf) / 20)).astype(np.float32)[:, None]
                t_ev = starts[i] + (f - a) / SRC_FPS / sp
                if t_ev < 0:
                    clip, t_ev = clip[int(-t_ev * SR):], 0.0
                place(tgt, clip, t_ev, vol * g, pitch)
            except Exception:
                pass
        if abus is not None:
            t0, t1 = starts[i] - pre, starts[i + 1] + hold
            ts = np.arange(len(abus)) / SR
            env = np.clip(np.minimum((ts - t0) / fd, (t1 - ts) / fd), 0, 1).astype(np.float32)
            bus += abus * env[:, None]
    if spec.get("bus_env"):
        env = [(resolve(a, starts), b) for a, b in spec["bus_env"]]
        ts = np.arange(0, len(bus), 480) / SR
        bg = np.repeat(np.array([env_gain(env, x) for x in ts], np.float32), 480)[:len(bus)]
        if keep is not None:
            bg[bg <= 10 ** (-89 / 20)] = 0.0  # a -90 dB gate point is true silence
        mix += bus * bg[:, None]
    if keep is not None and not os.environ.get("TRAILER_NOKEEP"):
        if spec.get("keep_env"):
            # keep_env: a gain curve (t, dB) over the kept sfx, e.g. the TV fading into the road instead of stopping dead
            env = [(resolve(a, starts), b) for a, b in spec["keep_env"]]
            ts = np.arange(0, len(keep), 480) / SR
            keep = keep * np.repeat(np.array([env_gain(env, x) for x in ts], np.float32), 480)[:len(keep)][:, None]
        mix += keep * 10 ** (spec.get("keep_db", 0) / 20)
    for st in spec.get("stingers", []):
        place(mix, decode(st["path"]), resolve(st["t"], starts), 10 ** (st.get("db", 0) / 20), st.get("pitch", 1))
    for m in spec.get("music", []):
        clip = decode(m["path"])
        if m.get("loop"):
            reps = int(total / max(1.0, len(clip) / SR)) + 2
            clip = np.concatenate([clip] * reps)
        clip = clip[int(m.get("from", 0) * SR):]
        t0 = resolve(m["t"], starts)
        n = min(len(clip), len(mix) - int(t0 * SR))
        if n <= 0:
            continue
        seg = clip[:n].copy()
        env = [(resolve(a, starts), b) for a, b in m["env"]]
        ts = t0 + np.arange(0, n, 480) / SR
        g = np.repeat(np.array([env_gain(env, x) for x in ts], np.float32), 480)[:n]
        seg *= g[:, None]
        place(mix, seg, t0)
        if stem is not None:
            place(stem, seg, t0)
    mix = mix[:int(total * SR)]
    peak = np.max(np.abs(mix)) or 1
    if stem is not None:
        (stem[:int(total * SR)] * (1.3 / peak) / np.tanh(1.3) * 0.92).astype(np.float32).tofile(os.environ["TRAILER_STEM"])
    return np.tanh(mix / peak * 1.3) / np.tanh(1.3) * 0.92


def build(name, spec):
    os.makedirs(OUT, exist_ok=True)
    tmp = os.path.join(OUT, name + "_v.mp4")
    starts, total = render(spec, tmp)
    audio = mix_audio(spec, starts, total)
    wav = os.path.join(OUT, name + ".f32")
    audio.astype(np.float32).tofile(wav)
    out = os.path.join(OUT, name + ".mp4")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", tmp, "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", wav,
                    "-c:v", "copy", "-af", "anull" if os.environ.get("TRAILER_NO_LOUDNORM") else "loudnorm=I=-14:TP=-1.0:LRA=11", "-ar", str(SR),
                    "-c:a", "aac", "-b:a", "320k", "-shortest", "-movflags", "+faststart", out], check=True)
    os.remove(wav)
    os.remove(tmp)
    if spec.get("upscale4k"):
        out4k = os.path.join(OUT, name + "_4k.mp4")
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", out, "-vf", "scale=3840:2160:flags=neighbor",
                        "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p",
                        "-c:a", "copy", "-movflags", "+faststart", out4k], check=True)
        print("[ok] %s" % out4k)
    web = os.path.join(OUT, name + "_review.mp4")
    if os.environ.get("TRAILER_NO_REVIEW"):
        print("[ok] %s %.1fs -> %s" % (name, total, out))
        return out
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", out, "-c:v", "libx264", "-preset", "slow",
                    "-b:v", "1500k", "-maxrate", "2000k", "-bufsize", "4000k", "-vf", "scale=1920:1080",
                    "-r", "30", "-c:a", "aac", "-b:a", "160k", "-movflags", "+faststart", web], check=True)
    print("[ok] %s %.1fs -> %s" % (name, total, out))
    return out


if __name__ == "__main__":
    import importlib
    mod = importlib.import_module(os.environ.get("TRAILER_CUT", "trailer_v3_cut"))
    names = sys.argv[1:] or list(mod.CUTS)
    for n in names:
        build(n, mod.CUTS[n])
