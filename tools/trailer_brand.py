import json
import math
import os
import subprocess
import nowin  # noqa: E402,F401
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import store_art

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "build", "trailer", "brand")
LOGO_OUT = os.environ.get("TRAILER_LOGO_DIR") or os.path.join(ROOT, "build", "trailer", "brand_runemoire")
ICON = os.path.join(ROOT, "assets", "branding", "icon.png")
SHOTS = os.path.join(ROOT, "steam", "store", "v2", "screenshots", "en")

IW, IH, K = 480, 270, 4
FPS = 60
DUR = 6.5

BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16.0


def bayer(h, w):
    return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]


BY = bayer(IH, IW)

I_INK, I_BLOOD, I_G0, I_G1, I_G2, I_G3 = 1, 2, 3, 4, 5, 6

PAL_LIT = np.array([(0, 0, 0), (22, 10, 18), (62, 20, 18), (122, 74, 26), (172, 118, 42),
                    (212, 160, 68), (240, 198, 108)], np.float32)
PAL_UNLIT = np.array([(0, 0, 0), (14, 8, 14), (30, 12, 16), (48, 30, 22), (60, 38, 26),
                      (74, 48, 30), (88, 58, 34)], np.float32)
PAL_WARM = np.array([(0, 0, 0), (70, 30, 22), (120, 50, 28), (196, 128, 52), (226, 168, 74),
                     (246, 206, 118), (255, 230, 160)], np.float32)
PAL_HOT = np.array([(0, 0, 0), (160, 96, 60), (200, 120, 70), (250, 214, 150), (255, 230, 176),
                    (255, 242, 206), (255, 250, 232)], np.float32)

WHITE = np.array((255, 248, 226), np.float32)
SPARK = [np.array(c, np.float32) for c in ((255, 250, 232), (255, 222, 140), (232, 160, 64))]
EMBER = [np.array(c, np.float32) for c in ((255, 246, 214), (252, 208, 110), (230, 134, 48), (150, 52, 26), (84, 26, 22))]


def load_seal():
    a = np.array(Image.open(ICON).convert("RGB").resize((128, 128), Image.NEAREST)).astype(int)
    lum = a.mean(2)
    H, W = lum.shape
    bg = np.zeros((H, W), bool)
    q = deque()
    for y in range(H):
        q.append((y, 0))
        q.append((y, W - 1))
    for x in range(W):
        q.append((0, x))
        q.append((H - 1, x))
    while q:
        y, x = q.popleft()
        if bg[y, x] or lum[y, x] < 75:
            continue
        bg[y, x] = True
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < H and 0 <= nx < W and not bg[ny, nx]:
                q.append((ny, nx))
    seal = ~bg
    lab = np.zeros((H, W), int)
    n = 0
    sizes = []
    for y in range(H):
        for x in range(W):
            if seal[y, x] and not lab[y, x]:
                n += 1
                cnt = 0
                q.append((y, x))
                lab[y, x] = n
                while q:
                    cy, cx = q.popleft()
                    cnt += 1
                    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < H and 0 <= nx < W and seal[ny, nx] and not lab[ny, nx]:
                            lab[ny, nx] = n
                            q.append((ny, nx))
                sizes.append(cnt)
    keep = lab == (int(np.argmax(sizes)) + 1)
    idx = np.zeros((H, W), np.int8)
    ink = keep & (lum < 60)
    blood = ink & (a[..., 0] > a[..., 2] + 10) & (a[..., 0] > 26)
    idx[ink] = I_INK
    idx[blood] = I_BLOOD
    gold = keep & ~ink
    idx[gold & (lum < 100)] = I_G0
    idx[gold & (lum >= 100) & (lum < 130)] = I_G1
    idx[gold & (lum >= 130) & (lum < 152)] = I_G2
    idx[gold & (lum >= 152)] = I_G3
    ys, xs = np.nonzero(keep)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    return idx[y0:y1, x0:x1]


class Seal:
    def __init__(self):
        self.idx = load_seal()
        self.h, self.w = self.idx.shape
        self.mask = self.idx > 0
        self.gold = self.idx >= I_G0
        yy, xx = np.mgrid[0:self.h, 0:self.w].astype(np.float32)
        hub = (self.idx == I_INK) | (self.idx == I_BLOOD)
        self.cx = (self.w - 1) / 2.0
        self.cy = (self.h - 1) / 2.0
        dx, dy = xx - self.cx, yy - self.cy
        self.r = np.hypot(dx, dy)
        ang = np.arctan2(dy, dx)
        self.cw = np.mod(ang + math.pi / 2, 2 * math.pi) / (2 * math.pi)
        self.ray = np.full((self.h, self.w), -1, np.int8)
        self.along = np.zeros((self.h, self.w), np.float32)
        self.raylen = []
        for k in range(8):
            th = -math.pi / 2 + k * math.pi / 4
            ux, uy = math.cos(th), math.sin(th)
            al = dx * ux + dy * uy
            dp = np.abs(-dx * uy + dy * ux)
            L = float(al[self.mask & (dp < 1.5)].max())
            w0 = 9.0 if k % 2 == 0 else 7.5
            inside = self.mask & (al > 5) & (dp <= w0 * (1 - al / (L + 1)) + 0.6)
            sel = inside & (self.ray < 0)
            self.ray[sel] = k
            self.along[sel] = al[sel] / L
            self.raylen.append(L)
        rr = self.r
        self.hub = self.mask & (rr < 12)
        ring_in = 37.0
        self.ring = self.mask & (self.ray < 0) & (rr >= ring_in)
        self.inner = self.mask & ~self.ring & ~self.hub & (self.ray < 0)
        jit = bayer(self.h, self.w)
        t = np.zeros((self.h, self.w), np.float32)
        t[self.ring] = (0.22 + 0.78 * self.cw[self.ring])
        body = self.mask & ~self.ring
        t[body] = 0.12 + 0.75 * np.clip(rr[body] / 60.0, 0, 1) + 0.10 * self.cw[body]
        self.t_reveal = 0.10 + t * 0.95 + jit * 0.05
        self.tips = []
        for k in range(8):
            th = -math.pi / 2 + k * math.pi / 4
            L = self.raylen[k]
            self.tips.append((self.cx + math.cos(th) * L, self.cy + math.sin(th) * L))

    def render(self, T, final=False):
        state = np.zeros((self.h, self.w, 3), np.float32)
        a = T - self.t_reveal
        vis = self.mask & (a >= 0) if not final else self.mask.copy()
        lvl = np.zeros((self.h, self.w), np.int8)
        if not final:
            lvl[vis & (a < 0.05)] = 3
            lvl[vis & (a >= 0.05) & (a < 0.13)] = 2
        lit = np.zeros((self.h, self.w), np.int8)
        for k in range(8):
            tk = T_RAY0 + k * T_RAYSTEP
            sel = self.ray == k
            ak = T - tk - self.along * 0.10
            lit[sel & (ak >= 0.11)] = 1
            lit[sel & (ak >= 0.045) & (ak < 0.11)] = 2
            lit[sel & (ak >= 0) & (ak < 0.045)] = 3
        ar = T - T_CHARGE - self.cw * 0.22
        rs = self.ring | self.inner
        lit[rs & (ar >= 0.045)] = 1
        lit[rs & (ar >= 0.016) & (ar < 0.045)] = 2
        lit[rs & (ar >= 0) & (ar < 0.016)] = 3
        ah = T - (T_CHARGE + 0.2)
        lit[self.hub & (ah >= 0.06)] = 1
        lit[self.hub & (ah >= 0) & (ah < 0.06)] = 3
        if final:
            lit[:] = 1
        flash = T - T_FLASH
        idx = self.idx
        out = PAL_UNLIT[idx]
        out = np.where((lit == 1)[..., None], PAL_LIT[idx], out)
        out = np.where((lit == 2)[..., None], PAL_WARM[idx], out)
        out = np.where((lit == 3)[..., None], PAL_HOT[idx], out)
        if not final and 0 <= flash < 0.36:
            pal = PAL_HOT if flash < 0.14 else PAL_WARM
            if flash < 0.05:
                out = np.broadcast_to(WHITE, out.shape).copy()
            else:
                out = pal[idx]
        out = np.where((lvl == 2)[..., None], PAL_WARM[idx], out)
        out = np.where((lvl == 3)[..., None], PAL_HOT[np.maximum(idx, I_G2)], out)
        return out, vis


T_RING_IN = 0.0
T_RAY0 = 1.24
T_RAYSTEP = 0.125
T_CHARGE = 2.26
T_FLASH = 2.62
T_MOVE = 2.86
T_MOVE_END = 3.46
T_WORD0 = 3.02
T_WORDSTEP = 0.075
T_SWEEP0 = 4.15
T_SWEEP1 = 5.05


class Word:
    def __init__(self):
        img = store_art.logo(1, (6, 4))
        a = np.array(img).astype(np.int32)
        self.rgba = a.astype(np.float32)
        self.h, self.w = a.shape[:2]
        al = a[..., 3]
        rgb = a[..., :3]
        ink = np.all(rgb == store_art.INK, -1)
        ink2 = np.all(rgb == store_art.INK2, -1)
        self.gold = (al == 255) & ~ink & ~ink2
        col = self.gold.any(0)
        segs = []
        x = 0
        while x < self.w:
            if col[x]:
                s = x
                while x < self.w and col[x]:
                    x += 1
                segs.append([s, x])
            else:
                x += 1
        cuts = [0]
        for i in range(len(segs) - 1):
            cuts.append((segs[i][1] + segs[i + 1][0]) // 2)
        cuts.append(self.w)
        self.cuts = cuts
        self.n = len(cuts) - 1


def ease_out(u):
    u = min(1.0, max(0.0, u))
    return 1 - (1 - u) ** 3


BOUNCE = [-14, -10, -6, -2, 1, 3, 2, 1, 0, -1, 0]


def blend(dst, src_rgb, alpha_mask, x, y):
    h, w = alpha_mask.shape
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(dst.shape[1], x + w), min(dst.shape[0], y + h)
    if x1 <= x0 or y1 <= y0:
        return
    sm = alpha_mask[y0 - y:y1 - y, x0 - x:x1 - x]
    dst[y0:y1, x0:x1][sm] = src_rgb[y0 - y:y1 - y, x0 - x:x1 - x][sm]


def background():
    yy, xx = np.mgrid[0:IH, 0:IW].astype(np.float32)
    d = np.hypot((xx - IW / 2) / (IW * 0.62), (yy - IH * 0.44) / (IH * 0.62))
    lv = np.clip(1.0 - d, 0, 1) * 3.2
    q = np.floor(lv + BY - 0.5).clip(0, 3).astype(int)
    pal = np.array([(9, 6, 10), (14, 9, 17), (20, 12, 26), (27, 16, 35)], np.float32)
    return pal[q]


def glow(img, cx, cy, R, amp, color):
    if amp <= 0:
        return
    yy, xx = np.mgrid[0:IH, 0:IW].astype(np.float32)
    d = np.hypot(xx - cx, (yy - cy) * 1.1) / R
    v = np.clip(1 - d, 0, 1) ** 1.4 * amp * 3
    q = np.floor(v + BY - 0.5).clip(0, 3)
    t = (q / 3.0)[..., None] * 0.5
    img[:] = img * (1 - t) + np.array(color, np.float32) * t


def put(img, x, y, c):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < IW and 0 <= y < IH:
        img[y, x] = c


def sparkle(img, x, y, age):
    f = int(age * 60 / 3)
    sizes = [1, 2, 3, 3, 2, 1, 1]
    if f < 0 or f >= len(sizes):
        return
    s = sizes[f]
    x, y = int(round(x)), int(round(y))
    put(img, x, y, SPARK[0])
    for i in range(1, s + 1):
        c = SPARK[min(2, i - 1)] if s > 1 else SPARK[1]
        for dx, dy in ((i, 0), (-i, 0), (0, i), (0, -i)):
            put(img, x + dx, y + dy, c)
    if s == 3:
        for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            put(img, x + dx, y + dy, SPARK[2])


def ring(img, cx, cy, R, thick, color, density):
    yy, xx = np.mgrid[0:IH, 0:IW].astype(np.float32)
    d = np.hypot(xx - cx, yy - cy)
    m = (np.abs(d - R) <= thick / 2.0) & (BY < density)
    img[m] = color


class Particles:
    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)

    def burst(self, n, cx, cy):
        r = self.rng
        a = r.uniform(0, 2 * math.pi, n)
        s = r.uniform(70, 230, n)
        self.b = dict(x=np.full(n, cx), y=np.full(n, cy), vx=np.cos(a) * s, vy=np.sin(a) * s * 0.9,
                      life=r.uniform(0.6, 1.7, n), big=r.random(n) < 0.3)

    def drift(self, n):
        r = self.rng
        self.d = dict(x0=r.uniform(40, IW - 40, n), y0=r.uniform(IH * 0.35, IH + 20, n),
                      vy=r.uniform(-22, -9, n), ph=r.uniform(0, 6.28, n), amp=r.uniform(2, 7, n),
                      t0=r.uniform(T_MOVE, T_MOVE + 2.6, n), life=r.uniform(1.8, 3.4, n),
                      fl=r.uniform(4, 9, n))

    def converge(self, n, cx, cy):
        r = self.rng
        a = r.uniform(0, 2 * math.pi, n)
        self.c = dict(a=a, r0=r.uniform(110, 190, n), t0=r.uniform(T_CHARGE - 0.1, T_CHARGE + 0.1, n), cx=cx, cy=cy)


def ember_color(u):
    return EMBER[min(len(EMBER) - 1, int(u * len(EMBER)))]


def draw_burst(img, P, T):
    b = P.b
    t = T - T_FLASH
    if t < 0:
        return
    for i in range(len(b["x"])):
        L = b["life"][i]
        if t > L:
            continue
        drag = 2.2
        f = (1 - math.exp(-drag * t)) / drag
        x = b["x"][i] + b["vx"][i] * f
        y = b["y"][i] + b["vy"][i] * f + 26 * t * t
        c = ember_color(t / L)
        put(img, x, y, c)
        if b["big"][i] and t < L * 0.5:
            put(img, x + 1, y, c)
            put(img, x, y + 1, c)
            put(img, x + 1, y + 1, c)


def draw_drift(img, P, T):
    d = P.d
    for i in range(len(d["x0"])):
        t = T - d["t0"][i]
        if t < 0:
            continue
        t = t % (d["life"][i] + 0.4)
        if t > d["life"][i]:
            continue
        u = t / d["life"][i]
        x = d["x0"][i] + math.sin(d["ph"][i] + t * 1.7) * d["amp"][i]
        y = d["y0"][i] + d["vy"][i] * t
        if math.sin(d["ph"][i] + t * d["fl"][i]) < -0.6:
            continue
        put(img, x, y, ember_color(0.25 + u * 0.75))


def draw_converge(img, P, T):
    c = P.c
    for i in range(len(c["a"])):
        u = (T - c["t0"][i]) / (T_FLASH - c["t0"][i])
        if u < 0 or u >= 1:
            continue
        rr = c["r0"][i] * (1 - u ** 2)
        x = c["cx"] + math.cos(c["a"][i]) * rr
        y = c["cy"] + math.sin(c["a"][i]) * rr
        col = SPARK[1] if u > 0.6 else SPARK[2]
        put(img, x, y, col)
        x2 = c["cx"] + math.cos(c["a"][i]) * (rr + 3)
        y2 = c["cy"] + math.sin(c["a"][i]) * (rr + 3)
        put(img, x2, y2, EMBER[3])


SEAL = None
WORD = None


def layout():
    gap = 7
    total = SEAL.h + gap + WORD.h
    top = int(IH * 0.40 - total / 2)
    sx = IW // 2 - SEAL.w // 2
    wx = IW // 2 - WORD.w // 2
    return sx, top, wx, top + SEAL.h + gap


def sweep_band(x, y, T):
    u = (T - T_SWEEP0) / (T_SWEEP1 - T_SWEEP0)
    if u < 0 or u > 1:
        return None
    p = -60 + u * (IW + 120)
    return (x + y * 0.55) - p


def apply_sweep(img, mask, ox, oy, T):
    if not (T_SWEEP0 <= T <= T_SWEEP1):
        return
    h, w = mask.shape
    yy, xx = np.mgrid[0:h, 0:w]
    d = sweep_band(xx + ox, yy + oy, T)
    sub = img[oy:oy + h, ox:ox + w]
    m1 = mask & (d >= 0) & (d < 3)
    m2 = mask & (((d >= 3) & (d < 7)) | ((d >= -3) & (d < 0)))
    m3 = mask & (((d >= 7) & (d < 9)) | ((d >= -5) & (d < -3)))
    sub[m3] = np.minimum(255, sub[m3] * 1.12 + 10)
    sub[m2] = np.minimum(255, sub[m2] * 0.5 + np.array((255, 236, 180)) * 0.5)
    sub[m1] = WHITE


def frame(T, P, BG):
    img = BG.copy()
    sx_f, sy_f, wx, wy = layout()
    sx0 = IW // 2 - SEAL.w // 2
    sy0 = IH // 2 - SEAL.h // 2 - 4
    u = ease_out((T - T_MOVE) / (T_MOVE_END - T_MOVE))
    sx = sx0
    sy = int(round(sy0 + (sy_f - sy0) * u))
    jx = jy = 0
    if T_CHARGE + 0.14 <= T < T_FLASH:
        k = int(T * 60) % 4
        jx, jy = ((1, 0), (0, 1), (-1, 0), (0, -1))[k]
    scx, scy = sx + SEAL.cx, sy + SEAL.cy
    g = 0.0
    if T >= T_RAY0:
        g = min(1.0, (T - T_RAY0) / 1.0) * 0.55
    if T >= T_FLASH:
        g = 1.0 - min(1.0, (T - T_FLASH) / 0.6) * 0.45
    glow(img, scx, scy, 92, g, (120, 64, 34))
    if 0.06 <= T < 0.72:
        uu = ease_out((T - 0.06) / 0.66)
        R = 150 - (150 - 50) * uu
        dens = 0.15 + 0.6 * uu
        ring(img, scx, scy, R, 1.0, np.array((150, 104, 52), np.float32), dens)
    if T_CHARGE <= T < T_FLASH:
        draw_converge(img, P, T)
    rgb, vis = SEAL.render(T)
    blend(img, rgb, vis, sx + jx, sy + jy)
    for k in range(8):
        tk = T_RAY0 + k * T_RAYSTEP + 0.1
        tx, ty = SEAL.tips[k]
        sparkle(img, sx + tx, sy + ty, T - tk)
    if T >= T_FLASH:
        sparkle_hold(img, sx, sy, T)
    if T >= T_WORD0 - 0.01:
        draw_word(img, wx, wy, T)
    if T_SWEEP0 <= T <= T_SWEEP1:
        apply_sweep(img, SEAL.gold, sx, sy, T)
    tf = T - T_FLASH
    if 0 <= tf < 0.62:
        uu = tf / 0.62
        R = 10 + 320 * ease_out(uu)
        col = [WHITE, SPARK[1], SPARK[2], EMBER[3]][min(3, int(uu * 4))]
        ring(img, scx, scy, R, 4 - 2.5 * uu, col, 1.05 - uu)
        if tf > 0.06:
            u2 = (tf - 0.06) / 0.56
            ring(img, scx, scy, 6 + 220 * ease_out(u2), 1.0, EMBER[2], 0.7 - 0.7 * u2)
    if T >= T_FLASH:
        draw_burst(img, P, T)
    if T >= T_MOVE:
        draw_drift(img, P, T)
    if 0 <= tf < 0.3:
        yy, xx = np.mgrid[0:IH, 0:IW].astype(np.float32)
        d = np.hypot(xx - scx, (yy - scy) * 1.2) / (70 + 520 * tf)
        lv = np.clip(1.1 - d, 0, 1) * max(0.0, 1.0 - tf / 0.22) ** 1.5
        m = BY < lv
        img[m] = img[m] * 0.25 + WHITE * 0.75
    last = T_WORD0 + (WORD.n - 1) * T_WORDSTEP + 4 / 60
    shake = 1 if 0 <= T - last < 3 / 60 else 0
    if shake:
        img = np.roll(img, 1, 0)
    return img


HOLD_TWINKLES = [(4.7, 0), (5.25, 3), (5.7, 6), (6.1, 2)]


def sparkle_hold(img, sx, sy, T):
    for t0, k in HOLD_TWINKLES:
        tx, ty = SEAL.tips[k]
        sparkle(img, sx + tx, sy + ty, T - t0)


def draw_word(img, wx, wy, T):
    W = WORD
    for i in range(W.n):
        t0 = T_WORD0 + i * T_WORDSTEP
        f = int((T - t0) * 60 / 2)
        if f < 0:
            continue
        dy = BOUNCE[f] if f < len(BOUNCE) else 0
        a, b = W.cuts[i], W.cuts[i + 1]
        part = W.rgba[:, a:b]
        al = part[..., 3]
        rgb = part[..., :3].copy()
        if f < 2:
            m = W.gold[:, a:b]
            rgb[m] = rgb[m] * 0.35 + WHITE * 0.65
        elif f < 4:
            m = W.gold[:, a:b]
            rgb[m] = np.minimum(255, rgb[m] * 1.15 + 18)
        x0, y0 = wx + a, wy + dy
        h, w = al.shape
        ys, ye = max(0, y0), min(IH, y0 + h)
        xs, xe = max(0, x0), min(IW, x0 + w)
        if ye <= ys:
            continue
        sa = al[ys - y0:ye - y0, xs - x0:xe - x0, None] / 255.0
        dst = img[ys:ye, xs:xe]
        dst[:] = dst * (1 - sa) + rgb[ys - y0:ye - y0, xs - x0:xe - x0] * sa
        if 4 <= f < 9:
            base = wy + W.h - 2
            k = f - 4
            for s in (-1, 1):
                for j in range(2):
                    px = (x0 + (w // 2) + s * (w // 2 + 1 + k * 2 + j * 2))
                    py = base - (k // 2) - j
                    put(img, px, py, EMBER[4] if k > 2 else np.array((96, 70, 92), np.float32))
    if T_SWEEP0 <= T <= T_SWEEP1:
        apply_sweep(img, W.gold, wx, wy, T)


def up(img):
    a = np.clip(img, 0, 255).astype(np.uint8)
    return np.repeat(np.repeat(a, K, 0), K, 1)


def init():
    global SEAL, WORD
    os.makedirs(LOGO_OUT, exist_ok=True)
    if SEAL is None:
        SEAL = Seal()
        WORD = Word()
    P = Particles(7)
    scx = IW // 2
    scy = IH // 2 - 4
    P.burst(46, scx, scy)
    P.drift(34)
    P.converge(28, scx, scy)
    return P, background()


def sting():
    P, BG = init()
    n = int(round(DUR * FPS))
    path = os.path.join(LOGO_OUT, "logo_sting.mp4")
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24",
           "-s", f"{IW * K}x{IH * K}", "-r", str(FPS), "-i", "-", "-an", "-c:v", "libx264",
           "-preset", "slow", "-crf", "14", "-pix_fmt", "yuv420p", "-movflags", "+faststart", path]
    pr = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    picks = set(int(round(i * (n - 1) / 11)) for i in range(12))
    thumbs = []
    for i in range(n):
        T = i / FPS
        f = frame(T, P, BG)
        pr.stdin.write(up(f).tobytes())
        if i in picks:
            thumbs.append((T, f))
    pr.stdin.close()
    pr.wait()
    print(f"[ok] {path}")
    final_png()
    contact(thumbs)


def final_png():
    sx, sy, wx, wy = layout()
    can = np.zeros((IH, IW, 4), np.float32)
    rgb, vis = SEAL.render(DUR, final=True)
    sub = can[sy:sy + SEAL.h, sx:sx + SEAL.w]
    sub[vis, :3] = rgb[vis]
    sub[vis, 3] = 255
    al = WORD.rgba[..., 3] > 0
    sub = can[wy:wy + WORD.h, wx:wx + WORD.w]
    sub[al] = WORD.rgba[al]
    a = np.clip(can, 0, 255).astype(np.uint8)
    a = np.repeat(np.repeat(a, K, 0), K, 1)
    p = os.path.join(LOGO_OUT, "logo_final.png")
    Image.fromarray(a, "RGBA").save(p, optimize=True)
    print(f"[ok] {p}")


def contact(thumbs):
    tw, th = 640, 360
    sheet = Image.new("RGB", (tw * 3 + 40, (th + 28) * 4 + 10), (30, 24, 26))
    d = ImageDraw.Draw(sheet)
    for j, (T, f) in enumerate(thumbs):
        im = Image.fromarray(np.clip(f, 0, 255).astype(np.uint8)).resize((tw, th), Image.NEAREST)
        x = 10 + (j % 3) * (tw + 10)
        y = 10 + (j // 3) * (th + 28)
        sheet.paste(im, (x, y))
        d.text((x, y + th + 4), f"t={T:.2f}s", fill=(240, 220, 170))
    p = os.path.join(LOGO_OUT, "logo_sting_preview.png")
    sheet.save(p)
    print(f"[ok] {p}")


def stills(ts):
    P, BG = init()
    for t in ts:
        p = os.path.join(OUT, f"_still_{t:.2f}.png")
        Image.fromarray(up(frame(t, P, BG))).save(p)
        print(f"[ok] {p}")


OX, OY, OW, OH, ORAD = 37, 14, 406, 228, 12

WOOD = np.array([(40, 22, 17), (54, 31, 22), (68, 40, 27), (84, 50, 31), (100, 61, 37)], np.float32)
BAKE = np.array([(14, 10, 10), (24, 16, 14), (36, 24, 19), (50, 34, 26), (66, 46, 34)], np.float32)
BRASS = np.array([(70, 44, 22), (124, 86, 38), (176, 132, 60), (216, 176, 94), (246, 222, 150)], np.float32)
LX, LY = -0.7071, -0.7071


def sdf_rrect(xx, yy, x, y, w, h, r):
    cx, cy = x + w / 2.0, y + h / 2.0
    qx = np.abs(xx - cx) - (w / 2.0 - r)
    qy = np.abs(yy - cy) - (h / 2.0 - r)
    out = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0))
    return out + np.minimum(np.maximum(qx, qy), 0) - r


def grad(d):
    gy, gx = np.gradient(d)
    n = np.hypot(gx, gy) + 1e-6
    return gx / n, gy / n


def quant(v, n, amp=1.0):
    return np.floor(v * (n - 1) + (BY - 0.5) * amp + 0.5).clip(0, n - 1).astype(int)


def wood_tex(xx, yy):
    w1 = np.sin((yy + 5 * np.sin(xx / 41.0) + 2.5 * np.sin(xx / 13.0 + yy / 29.0)) * 0.95)
    w2 = np.sin((yy * 0.37 + 3 * np.sin(xx / 67.0 + 1.3)) * 2.1)
    rng = np.random.default_rng(3)
    rows = rng.uniform(-0.18, 0.18, IH)[yy.astype(int)]
    v = 0.5 + 0.22 * w1 + 0.12 * w2 + rows
    v += 0.10 * (1 - yy / IH)
    return v.clip(0, 1)


def knob(img, cx, cy, r):
    for y in range(cy - r - 2, cy + r + 3):
        for x in range(cx - r - 2, cx + r + 3):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            d = math.hypot(dx, dy)
            sd = math.hypot(dx - 1.5, dy - 1.5)
            if d > r + 0.5 and sd <= r + 0.5:
                img[y, x] = img[y, x] * 0.55
            if d <= r + 0.5:
                if d > r - 0.6:
                    img[y, x] = BRASS[3] if (dx + dy) < 0 else BRASS[1]
                else:
                    sh = -(dx * LX + dy * LY) / max(1.0, r)
                    k = 2 + int(round(sh * 1.4 + (BAYER[y % 4, x % 4] - 0.5) * 0.6))
                    img[y, x] = BAKE[max(1, min(4, k))]
    for i in range(1, r - 1):
        img[cy - i, cx] = BRASS[4] if i > 1 else BRASS[3]
    img[cy, cx] = BRASS[2]


def tv_layers():
    yy, xx = np.mgrid[0:IH, 0:IW].astype(np.float32) + 0.5
    d = sdf_rrect(xx, yy, OX, OY, OW, OH, ORAD)
    gx, gy = grad(d)
    dout = -sdf_rrect(xx, yy, 0, 0, IW, IH, 9)
    ogx, ogy = grad(-dout)
    img = np.zeros((IH, IW, 3), np.float32)
    alpha = np.full((IH, IW), 255, np.uint8)
    v = wood_tex(xx, yy)
    img[:] = WOOD[quant(v, 5, 0.55)]
    lit_wall = -(gx * LX + gy * LY)
    lit_lip = gx * LX + gy * LY
    wall = (d >= 2) & (d < 7)
    k = quant((lit_wall * 0.5 + 0.5) * 0.85 + 0.05 * (d - 2), 5, 0.45)
    img[wall] = BAKE[k][wall]
    lip = (d >= 7) & (d < 9)
    kl = np.where(lit_lip > 0.35, 4, np.where(lit_lip < -0.35, 1, 3))
    img[lip] = BAKE[kl][lip]
    groove = (d >= 9) & (d < 10)
    img[groove] = WOOD[0] * 0.7
    rim0 = (d >= 0) & (d < 1)
    rim1 = (d >= 1) & (d < 2)
    img[rim0] = (8, 6, 7)
    img[rim1] = (20, 15, 15)
    hl = rim1 & (lit_wall > 0.6) & (BY < 0.5)
    img[hl] = (36, 30, 30)
    edge = (dout >= 0) & (dout < 3)
    oe = ogx * LX + ogy * LY
    ke = np.where(oe > 0.3, np.where(dout < 1, 4, 3), np.where(oe < -0.3, np.where(dout < 1, 0, 1), 2))
    img[edge] = WOOD[ke][edge]
    seam = (dout >= 3) & (dout < 4)
    img[seam] = WOOD[0]
    inner = (dout >= 4) & (dout < 5)
    img[inner] = np.minimum(255, img[inner] * 1.12)
    alpha[d < 0] = 0
    alpha[dout < 0] = 0
    grille(img)
    knob(img, 410, 259, 6)
    knob(img, 427, 259, 5)
    img[258, 393:395] = (255, 150, 52)
    img[259, 393:395] = (190, 80, 30)
    img[257, 392:396] = img[257, 392:396] * 0.6 + np.array((200, 90, 30)) * 0.4
    img[260, 393:395] = BAKE[0]
    plate(img)
    return img, alpha, d, gx, gy


def grille(img):
    x0, x1, y0, y1 = 52, 116, 253, 266
    img[y0:y1, x0:x1] = BAKE[2]
    img[y0, x0:x1] = BAKE[0]
    img[y0:y1, x0] = BAKE[0]
    img[y1 - 1, x0 + 1:x1] = WOOD[4]
    img[y0 + 1:y1, x1 - 1] = WOOD[4]
    for y in range(y0 + 2, y1 - 2, 2):
        img[y, x0 + 3:x1 - 3] = BAKE[0]
        img[y + 1, x0 + 4:x1 - 3] = BAKE[3]
    for x in (x0 + 2, x1 - 3):
        img[y0 + 2:y1 - 2, x] = BAKE[1]


def mini_seal():
    N, c = 17, 8
    out = np.full((N, N), 1)
    yy, xx = np.mgrid[0:N, 0:N]
    r = np.hypot(xx - c, yy - c)
    out[r <= 6.2] = 2
    out[np.abs(r - 6.3) < 0.6] = 0
    for st in range(1, 8):
        for ux, uy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            out[c + uy * st, c + ux * st] = 3 if st < 6 else 0
            if st <= 3:
                out[c + uy * st + ux, c + ux * st + uy] = 0
                out[c + uy * st - ux, c + ux * st - uy] = 0
    for st in range(1, 5):
        for ux, uy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
            out[c + uy * st, c + ux * st] = 3 if st < 4 else 4
    out[c, c] = 0
    for ux, uy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        out[c + uy, c + ux] = 3
    return out


def plate(img):
    pw, ph = 62, 19
    x0 = IW // 2 - pw // 2
    y0 = 247
    for y in range(y0, y0 + ph):
        for x in range(x0, x0 + pw):
            t = y - y0
            c = BRASS[4] * 0.5 + BRASS[3] * 0.5 if t < 4 else (BRASS[3] if t < ph - 5 else BRASS[2])
            if y == y0 or x == x0:
                c = BRASS[4]
            if y == y0 + ph - 1 or x == x0 + pw - 1:
                c = BRASS[1]
            img[y, x] = c
    for x in range(x0 + 1, x0 + pw + 1):
        img[y0 + ph, x] = img[y0 + ph, x] * 0.45
    for y in range(y0 + 1, y0 + ph + 1):
        img[y, x0 + pw] = img[y, x0 + pw] * 0.45
    img[y0, x0] = BRASS[2]
    img[y0, x0 + pw - 1] = BRASS[2]
    img[y0 + ph - 1, x0] = BRASS[1]
    img[y0 + ph - 1, x0 + pw - 1] = BRASS[1]
    for sx in (x0 + 3, x0 + pw - 5):
        sy = y0 + ph // 2 - 1
        img[sy, sx] = BRASS[0]
        img[sy, sx + 1] = BRASS[1]
        img[sy + 1, sx] = BRASS[1]
        img[sy + 1, sx + 1] = BRASS[4]
    m = mini_seal()
    mx = IW // 2 - 8
    my = y0 + 1
    sub = img[my:my + 17, mx:mx + 17]
    pal = {0: BRASS[0], 2: BRASS[1], 3: BRASS[4], 4: BRASS[3]}
    for v, col in pal.items():
        sub[m == v] = col
    cy = y0 + ph // 2
    for side in (-1, 1):
        a = mx - 3 if side < 0 else mx + 19
        b = x0 + 8 if side < 0 else x0 + pw - 8
        lo, hi = min(a, b), max(a, b) + 1
        img[cy - 2, lo:hi] = BRASS[0]
        img[cy - 1, lo:hi] = BRASS[4]
        img[cy + 1, lo:hi] = BRASS[0]
        img[cy + 2, lo:hi] = BRASS[4]


def glass_layer(d, gx, gy):
    yy, xx = np.mgrid[0:IH, 0:IW].astype(np.float32) + 0.5
    a = np.zeros((IH, IW, 4), np.float32)
    inside = d < 0
    depth = -d
    sdir = gx * LX + gy * LY
    sh = inside & (depth < 5)
    s = np.clip(1 - depth / 5, 0, 1) * (0.55 + 0.45 * np.clip(sdir, 0, 1))
    lv = quant(s, 4, 0.9)
    a[..., 3] = np.where(sh, np.array([0, 50, 95, 140])[lv], 0)
    u = (xx - OX) + (yy - OY) * 1.25
    reach = np.clip(1 - ((xx - OX) + (yy - OY) * 0.4) / 150.0, 0, 1)
    band = inside & (depth >= 4)
    core = band & (u >= 40) & (u < 49) & (BY < reach * 1.6)
    side = band & (((u >= 36) & (u < 40)) | ((u >= 49) & (u < 52))) & (BY < reach * 1.3)
    thin = band & (u >= 60) & (u < 62) & (BY < reach * 1.1)
    for m, al in ((side, 22), (thin, 26), (core, 40)):
        a[m, :3] = (236, 232, 255)
        a[m, 3] = al
    rimg = inside & (depth >= 2) & (depth < 3)
    corner = rimg & (xx < OX + ORAD + 6) & (yy < OY + ORAD + 6)
    top1 = rimg & (yy < OY + 4) & (xx >= OX + ORAD + 6) & (xx < OX + 60)
    top2 = rimg & (yy < OY + 4) & (xx >= OX + 66) & (xx < OX + 84)
    left1 = rimg & (xx < OX + 4) & (yy >= OY + ORAD + 6) & (yy < OY + 44)
    left2 = rimg & (xx < OX + 4) & (yy >= OY + 48) & (yy < OY + 58)
    for m, al in ((corner, 70), (top1, 46), (left1, 46), (top2, 24), (left2, 24)):
        a[m, :3] = (255, 244, 220)
        a[m, 3] = al
    return a


def tv():
    os.makedirs(OUT, exist_ok=True)
    img, alpha, d, gx, gy = tv_layers()
    rgba = np.dstack([np.clip(img, 0, 255).astype(np.uint8), alpha])
    big = np.repeat(np.repeat(rgba, K, 0), K, 1)
    fp = os.path.join(OUT, "tv_frame.png")
    Image.fromarray(big, "RGBA").save(fp, optimize=True)
    print(f"[ok] {fp}")
    g = glass_layer(d, gx, gy)
    gb = np.repeat(np.repeat(np.clip(g, 0, 255).astype(np.uint8), K, 0), K, 1)
    gp = os.path.join(OUT, "tv_glass.png")
    Image.fromarray(gb, "RGBA").save(gp, optimize=True)
    print(f"[ok] {gp}")
    rect = {"x": OX * K, "y": OY * K, "w": OW * K, "h": OH * K, "corner_radius": ORAD * K,
            "canvas": [IW * K, IH * K], "pixel": K}
    jp = os.path.join(OUT, "tv_frame_screen.json")
    with open(jp, "w", encoding="utf-8") as f:
        json.dump(rect, f, indent=2)
    print(f"[ok] {jp} {rect['x']},{rect['y']} {rect['w']}x{rect['h']}")
    shots = sorted(f for f in os.listdir(SHOTS) if f.endswith(".png"))
    pick = next((f for f in shots if f.startswith("01")), shots[0])
    shot = Image.open(os.path.join(SHOTS, pick)).convert("RGBA").resize((rect["w"], rect["h"]), Image.LANCZOS)
    pv = Image.new("RGBA", (IW * K, IH * K), (0, 0, 0, 255))
    pv.alpha_composite(shot, (rect["x"], rect["y"]))
    pv.alpha_composite(Image.fromarray(gb, "RGBA"))
    pv.alpha_composite(Image.fromarray(big, "RGBA"))
    pp = os.path.join(OUT, "tv_frame_preview.png")
    pv.convert("RGB").save(pp)
    print(f"[ok] {pp}")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "all"
    if cmd == "still":
        stills([float(v) for v in sys.argv[2:]])
    elif cmd == "sting":
        sting()
    elif cmd == "tv":
        tv()
    else:
        sting()
        tv()
