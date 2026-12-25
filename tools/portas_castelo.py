import os
import shutil

from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(RAIZ, "assets", "sprites", "world_v2", "anim")
ORIG = os.path.join(RAIZ, "tools", "preview_out", "portas_origem")


def quadros(bid):
    src = os.path.join(DIR, bid + "_castle_door")
    bak = os.path.join(ORIG, bid)
    if not os.path.isdir(bak):
        shutil.copytree(src, bak)
    return [Image.open(os.path.join(bak, f"{k}.png")).convert("RGBA") for k in range(9)]


def grava(bid, fs):
    for k, im in enumerate(fs):
        im.save(os.path.join(DIR, bid + "_castle_door", f"{k}.png"))


def mistura(a, b, k):
    return tuple(round(a[i] + (b[i] - a[i]) * k) for i in range(3)) + (a[3],)


def abyss():
    f = quadros("abyss")
    w, h = f[0].size
    fonte = {5: 4, 6: 2, 7: 8}
    for k, s in fonte.items():
        dst, src = f[k].load(), f[s].load()
        for y in range(int(h * 0.68), h):
            linha = [x for x in range(int(w * 0.40), int(w * 0.60)) if dst[x, y][3] < 128]
            if not linha:
                continue
            for x in linha:
                p = src[x, y]
                if p[3] < 128 or sum(p[:3]) < 260:
                    p = src[w // 2, min(y + 2, h - 2)]
                dst[x, y] = p[:3] + (255,)
    grava("abyss", f)


def dusk():
    f = quadros("dusk")
    w, h = f[0].size
    base, claro, porta = f[3], f[4].copy(), f[8]
    vao = (int(w * 0.425), int(h * 0.74), int(w * 0.575), int(h * 0.955))
    claro.paste(porta.crop(vao), vao[:2])
    for k, m in ((4, 0.30), (5, 0.55), (6, 0.78), (7, 0.92), (8, 1.0)):
        im = base.copy()
        d, a, b = im.load(), base.load(), claro.load()
        for y in range(h):
            for x in range(w):
                if a[x, y][3] > 0 and b[x, y][3] > 0 and a[x, y] != b[x, y]:
                    d[x, y] = mistura(a[x, y], b[x, y], m)
        f[k] = im
    grava("dusk", f)


def madeira(p):
    return p[3] > 128 and p[0] > p[2] + 14 and p[0] >= p[1]


def marsh():
    f = quadros("marsh")
    w, h = f[0].size
    base = f[0].load()
    linhas = {}
    for y in range(int(h * 0.68), int(h * 0.955)):
        xs = [x for x in range(int(w * 0.42), int(w * 0.58)) if madeira(base[x, y])]
        if len(xs) >= 6:
            linhas[y] = (min(xs), max(xs))
    y0, y1 = min(linhas), max(linhas)
    for y in range(y0 + 1, y1):
        ant, seg = linhas.get(y - 1), linhas.get(y + 1, linhas.get(y + 2, linhas.get(y + 3)))
        cur = linhas.get(y, ant)
        if ant and seg:
            linhas[y] = (min(cur[0], max(ant[0], seg[0])), max(cur[1], min(ant[1], seg[1])))
    meio = (min(v[0] for v in linhas.values()) + max(v[1] for v in linhas.values()) + 1) // 2
    meia = max(v[1] for v in linhas.values()) - meio + 1
    tons = [(28, 92, 20), (58, 146, 18), (112, 196, 24), (186, 232, 40), (240, 246, 96)]
    for k, aberto in ((3, 0.25), (4, 0.50), (5, 0.70), (6, 0.80), (7, 0.80), (8, 0.80)):
        im = f[0].copy()
        d = im.load()
        folha = max(4, round(meia * (1 - aberto)))
        for y, (xa, xb) in linhas.items():
            for x in range(xa, xb + 1):
                lado = -1 if x < meio else 1
                borda = (meio - meia) if lado < 0 else (meio + meia - 1)
                dist = abs(x - borda)
                if dist < folha:
                    sx = round(dist * (meia - 1) / max(1, folha - 1))
                    ox = borda + sx if lado < 0 else borda - sx
                    p = base[max(linhas[y][0], min(linhas[y][1], ox)), y]
                    s = 0.62 if dist < folha - 1 else 0.30
                    d[x, y] = tuple(round(c * s) for c in p[:3]) + (255,)
                else:
                    cx = abs(x + 0.5 - meio) / max(1, meia)
                    cy = (y - y0) / (y1 - y0)
                    v = 0.25 + 0.85 * cy - 0.75 * cx * cx
                    onda = ((x * 3 + y * 5 + k * 7) % 11) / 11 * 0.10
                    d[x, y] = tons[max(0, min(4, int((v + onda) * 5)))] + (255,)
        f[k] = im
    grava("marsh", f)


if __name__ == "__main__":
    abyss()
    dusk()
    marsh()
    z = Image.new("RGB", (9 * 260, 3 * 250), (120, 0, 120))
    for i, (b, bx) in enumerate({"abyss": (60, 70, 145, 169), "marsh": (60, 90, 155, 178), "dusk": (50, 95, 175, 194)}.items()):
        for k in range(9):
            im = Image.open(os.path.join(DIR, b + "_castle_door", f"{k}.png")).convert("RGBA").crop(bx)
            q = min(256 / im.width, 246 / im.height)
            im = im.resize((int(im.width * q), int(im.height * q)), 0)
            z.paste(im, (k * 260, i * 250), im)
    z.save(os.path.join(RAIZ, "tools", "preview_out", "fork_ideias", "portas_consertadas.png"))
