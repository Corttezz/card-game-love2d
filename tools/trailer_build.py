import json
import re
import math
import os
import subprocess
import nowin  # noqa: E402,F401
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import store_art

FR = os.environ.get("TRAILER_FRAMES") or os.path.join(
    os.environ.get("APPDATA", ""), "LOVE", "card-game-trailer", "trailer")
OUT = os.path.join(ROOT, "build", "trailer")
W, H, FPS = 1920, 1080, 30
SR = 48000
FONT = os.path.join(ROOT, "assets", "fonts", "pixel.ttf")

PARCH = (244, 226, 188)
INK = (20, 12, 10)
GOLD = (236, 190, 96)


def frame_path(shot, i):
    return os.path.join(FR, shot, "%05d.tga" % i)


def shot_len(shot):
    d = os.path.join(FR, shot)
    return len([f for f in os.listdir(d) if f.endswith(".tga")])


_cache = {}


def load_frame(shot, i):
    i = max(1, min(shot_len(shot), i))
    key = (shot, i)
    if key in _cache:
        return _cache[key]
    im = Image.open(frame_path(shot, i)).convert("RGB")
    if len(_cache) > 40:
        _cache.clear()
    _cache[key] = im
    return im


def zoom_crop(im, z, cx, cy):
    if z <= 1.0001:
        return im if im.size == (W, H) else im.resize((W, H), Image.BICUBIC)
    cw, ch = im.width / z, im.height / z
    x0 = min(max(cx * im.width - cw / 2, 0), im.width - cw)
    y0 = min(max(cy * im.height - ch / 2, 0), im.height - ch)
    return im.resize((W, H), Image.BICUBIC, box=(x0, y0, x0 + cw, y0 + ch))


def text_img(text, scale=5, color=PARCH, outline=INK, shadow=True):
    m = store_art.glyph_mask(text)
    m = np.kron(m, np.ones((1, 1), bool))
    pad = 3
    Hh, Ww = m.shape[0] + pad * 2, m.shape[1] + pad * 2
    base = np.zeros((Hh, Ww), bool)
    base[pad:pad + m.shape[0], pad:pad + m.shape[1]] = m
    o1 = store_art.dilate(base) & ~base
    rgba = np.zeros((Hh, Ww, 4), np.uint8)
    if shadow:
        sil = base | o1
        sh = np.roll(np.roll(sil, 1, 0), 1, 1) & ~sil
        rgba[sh] = (0, 0, 0, 170)
    rgba[o1] = outline + (255,)
    rgba[base] = color + (255,)
    img = Image.fromarray(rgba)
    img = img.crop(img.getbbox())
    return img.resize((img.width * scale, img.height * scale), Image.NEAREST)


def caption_layer(text, pos="low", scale=5, sub=None):
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    t = text_img(text, scale)
    s = text_img(sub, max(2, scale - 2), color=GOLD) if sub else None
    th = t.height + ((s.height + 18) if s else 0)
    if pos == "center":
        y = (H - th) // 2
    elif pos == "top":
        y = 120
    else:
        y = H - th - 150
    band = Image.new("L", (W, th + 120), 0)
    bd = ImageDraw.Draw(band)
    for i in range(band.height):
        a = 1 - abs((i - band.height / 2) / (band.height / 2))
        bd.line([(0, i), (W, i)], fill=int(150 * min(1, a * 1.6)))
    shade = Image.new("RGBA", (W, band.height), (8, 4, 6, 255))
    shade.putalpha(band)
    layer.alpha_composite(shade, (0, max(0, y - 60)))
    layer.alpha_composite(t, ((W - t.width) // 2, y))
    if s:
        layer.alpha_composite(s, ((W - s.width) // 2, y + t.height + 18))
    return layer


def endcard_layer(bg, tagline, cta):
    img = bg.filter(ImageFilter.GaussianBlur(6)).convert("RGBA")
    dark = Image.new("RGBA", (W, H), (10, 6, 10, 170))
    img.alpha_composite(dark)
    lg = store_art.logo(scale=7)
    img.alpha_composite(lg, ((W - lg.width) // 2, int(H * 0.30)))
    if tagline:
        tg = text_img(tagline, 5, color=PARCH)
        img.alpha_composite(tg, ((W - tg.width) // 2, int(H * 0.30) + lg.height + 40))
    if cta:
        ct = text_img(cta, 6, color=GOLD)
        img.alpha_composite(ct, ((W - ct.width) // 2, int(H * 0.72)))
    return img.convert("RGB")


def render_video(edl, out_mp4, overlays, end=None):
    os.makedirs(OUT, exist_ok=True)
    cmd = ["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24",
           "-s", "%dx%d" % (W, H), "-r", str(FPS), "-i", "-",
           "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-pix_fmt", "yuv420p",
           "-tune", "animation", out_mp4]
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    timeline = []
    starts = []
    t = 0.0
    caps = {}
    last = None
    for seg in edl:
        starts.append(t)
        if seg.get("kind") == "black":
            n = int(round(seg["dur"] * FPS))
            blk = Image.new("RGB", (W, H), (0, 0, 0))
            for _ in range(n):
                p.stdin.write(blk.tobytes())
            t += n / FPS
            continue
        if seg.get("kind") == "end":
            n = int(round(seg["dur"] * FPS))
            bg = last if last is not None else Image.new("RGB", (W, H), (0, 0, 0))
            ec = endcard_layer(bg, seg.get("tagline"), seg.get("cta"))
            blk = Image.new("RGB", (W, H), (0, 0, 0))
            for k in range(n):
                fa = min(1.0, k / max(1, seg.get("fadein", 0.4) * FPS))
                fr = Image.blend(blk, ec, fa) if fa < 1 else ec
                p.stdin.write(fr.tobytes())
            timeline.append({"t0": t, "seg": seg})
            t += n / FPS
            continue
        shot, a, b = seg["shot"], seg["a"], seg["b"]
        sp = seg.get("speed", 1.0)
        n = int(round((b - a) / sp))
        z0, z1 = seg.get("z", 1.0), seg.get("z2", seg.get("z", 1.0))
        c0 = seg.get("c", (0.5, 0.5))
        c1 = seg.get("c2", c0)
        timeline.append({"t0": t, "seg": seg, "n": n})
        for k in range(n):
            u = k / max(1, n - 1)
            e = u * u * (3 - 2 * u)
            src = a + k * sp
            fi = int(src)
            im = zoom_crop(load_frame(shot, fi), z0 + (z1 - z0) * e,
                           c0[0] + (c1[0] - c0[0]) * e, c0[1] + (c1[1] - c0[1]) * e)
            tt = t + k / FPS
            fl = seg.get("flash_in", 0)
            if fl and k < fl * FPS:
                f = 1 - k / (fl * FPS)
                im = Image.blend(im, Image.new("RGB", (W, H), (255, 244, 220)), f * 0.85)
            fin = seg.get("fade_in", 0)
            if fin and k < fin * FPS:
                im = Image.blend(Image.new("RGB", (W, H), (0, 0, 0)), im, k / (fin * FPS))
            fout = seg.get("fade_out", 0)
            if fout and k > n - fout * FPS:
                im = Image.blend(Image.new("RGB", (W, H), (0, 0, 0)), im, (n - k) / (fout * FPS))
            for ov in overlays:
                if ov["t"] <= tt < ov["t"] + ov["dur"]:
                    key = (ov["text"], ov.get("sub"), ov.get("pos"))
                    if key not in caps:
                        caps[key] = caption_layer(ov["text"], ov.get("pos", "low"),
                                                  ov.get("scale", 5), ov.get("sub"))
                    lt = tt - ov["t"]
                    fa = min(1, lt / 0.25, (ov["dur"] - lt) / 0.25)
                    lay = caps[key]
                    if fa < 1:
                        lay = lay.copy()
                        al = lay.getchannel("A").point(lambda v: int(v * fa))
                        lay.putalpha(al)
                    im = Image.alpha_composite(im.convert("RGBA"), lay).convert("RGB")
            p.stdin.write(im.tobytes())
            last = im
        t += n / FPS
    p.stdin.close()
    p.wait()
    starts.append(t)
    return timeline, t, starts


_dec = {}


def decode(path):
    if path in _dec:
        return _dec[path]
    full = path if os.path.isabs(path) else os.path.join(ROOT, path)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", full, "-f", "f32le", "-ac", "2",
                          "-ar", str(SR), "-"], capture_output=True).stdout
    a = np.frombuffer(raw, np.float32).reshape(-1, 2).copy()
    _dec[path] = a
    return a


def place(mix, clip, t, gain=1.0, pitch=1.0):
    if pitch and abs(pitch - 1) > 0.005:
        idx = np.arange(0, len(clip) - 1, pitch)
        clip = np.stack([np.interp(idx, np.arange(len(clip)), clip[:, c]) for c in (0, 1)], 1)
    i0 = int(t * SR)
    if i0 >= len(mix):
        return
    n = min(len(clip), len(mix) - i0)
    mix[i0:i0 + n] += clip[:n] * gain


def load_events():
    ev = {}
    p = os.path.join(FR, "audio.jsonl")
    for line in open(p, encoding="utf-8"):
        try:
            e = json.loads(line)
        except Exception:
            continue
        ev.setdefault(e["shot"], []).append(e)
    return ev


def env_gain(points, t):
    if not points:
        return 1.0
    if t <= points[0][0]:
        return 10 ** (points[0][1] / 20)
    for (ta, da), (tb, db) in zip(points, points[1:]):
        if ta <= t <= tb:
            u = (t - ta) / max(1e-6, tb - ta)
            return 10 ** ((da + (db - da) * u) / 20)
    return 10 ** (points[-1][1] / 20)


def render_audio(timeline, total, music, stingers, sfx_gain=0.9, ambient_gain=0.35):
    mix = np.zeros((int(total * SR) + SR, 2), np.float32)
    ev = load_events()
    for item in timeline:
        seg = item["seg"]
        if "shot" not in seg or seg.get("mute"):
            continue
        a, b, sp = seg["a"], seg["b"], seg.get("speed", 1.0)
        g = seg.get("sfx", 1.0)
        for e in ev.get(seg["shot"], []):
            if e.get("kind") != "sfx" or not e.get("rec"):
                continue
            f = e["f"]
            if f < a or f >= b:
                continue
            grp = e.get("group")
            if grp == "music":
                continue
            vol = e.get("volume", -1)
            vol = e.get("base", 1) if vol is None or vol < 0 else vol
            vol *= e.get("gain", 1) or 0
            if vol <= 0 and grp != "ambient":
                continue
            if grp == "ambient":
                vol = max(vol, e.get("base", 0.04)) * ambient_gain * 4
            else:
                vol *= sfx_gain
            pitch = e.get("pitch", -1)
            pitch = 1.0 if pitch is None or pitch <= 0 else pitch
            if sp != 1.0:
                pitch *= 1.0
            tt = item["t0"] + (f - a) / FPS / sp
            try:
                place(mix, decode(e["path"]), tt, vol * g, pitch)
            except Exception:
                pass
    for st in stingers:
        place(mix, decode(st["path"]), st["t"], 10 ** (st.get("db", 0) / 20), st.get("pitch", 1))
    for m in music:
        clip = decode(m["path"])
        s0 = int(m.get("from", 0) * SR)
        clip = clip[s0:]
        n = min(len(clip), len(mix) - int(m["t"] * SR))
        seg = clip[:n].copy()
        ts = m["t"] + np.arange(n) / SR
        g = np.array([env_gain(m["env"], x) for x in ts[::480]], np.float32)
        g = np.repeat(g, 480)[:n]
        seg *= g[:, None]
        place(mix, seg, m["t"])
    mix = mix[:int(total * SR)]
    peak = np.max(np.abs(mix)) or 1
    mix = np.tanh(mix / peak * 1.4) / np.tanh(1.4) * 0.92
    return mix


def mux(video, audio, out):
    wav = out + ".f32"
    audio.astype(np.float32).tofile(wav)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", video, "-f", "f32le", "-ar", str(SR),
                    "-ac", "2", "-i", wav, "-c:v", "copy",
                    "-af", "loudnorm=I=-14:TP=-1.0:LRA=11", "-ar", str(SR),
                    "-c:a", "aac", "-b:a", "256k", "-shortest", "-movflags", "+faststart", out],
                   check=True)
    os.remove(wav)


def resolve(v, starts):
    if isinstance(v, str) and v.startswith("seg:"):
        body = v[4:]
        off = 0.0
        m = re.match(r"^(-?\d+)([+-][\d.]+)?$", body)
        idx = int(m.group(1))
        if m.group(2):
            off = float(m.group(2))
        return starts[idx] + off
    return v


def resolve_spec(spec, starts):
    caps = [dict(c, t=resolve(c["t"], starts)) for c in spec.get("captions", [])]
    mus = []
    for m in spec.get("music", []):
        mus.append(dict(m, t=resolve(m["t"], starts),
                        env=[(resolve(a, starts), b) for a, b in m["env"]]))
    st = [dict(x, t=resolve(x["t"], starts)) for x in spec.get("stingers", [])]
    return caps, mus, st


def plan_starts(edl):
    starts, t = [], 0.0
    for seg in edl:
        starts.append(t)
        if seg.get("kind") in ("black", "end"):
            t += int(round(seg["dur"] * FPS)) / FPS
        else:
            t += int(round((seg["b"] - seg["a"]) / seg.get("speed", 1.0))) / FPS
    starts.append(t)
    return starts


def build(name, spec):
    os.makedirs(OUT, exist_ok=True)
    tmp = os.path.join(OUT, name + "_video.mp4")
    starts = plan_starts(spec["edl"])
    caps, mus, st = resolve_spec(spec, starts)
    tl, total, _ = render_video(spec["edl"], tmp, caps)
    audio = render_audio(tl, total, mus, st,
                         spec.get("sfx_gain", 0.9), spec.get("ambient_gain", 0.35))
    out = os.path.join(OUT, name + ".mp4")
    mux(tmp, audio, out)
    os.remove(tmp)
    web = os.path.join(OUT, name + "_web.mp4")
    for crf in ("27", "30", "33"):
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", out, "-vf", "scale=1280:720:flags=bicubic",
                        "-c:v", "libx264", "-preset", "slow", "-crf", crf, "-pix_fmt", "yuv420p",
                        "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", web], check=True)
        if os.path.getsize(web) < 14 * 1024 * 1024:
            break
    print("[ok] %s %.1fs -> %s" % (name, total, out))
    return out


if __name__ == "__main__":
    import trailer_cuts
    names = sys.argv[1:] or list(trailer_cuts.CUTS)
    for n in names:
        build(n, trailer_cuts.CUTS[n])
