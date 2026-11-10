"""Trailer gameplay: monta o video a partir das tomadas headless (tg_edl.py).

Uso: python tg_build.py [video|audio|final|all]
"""
import os, sys, json, math, subprocess
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tg_edl as E

W, H, FPS = 1920, 1080, E.FPS
WORK = os.path.join(E.OUT, 'work')
FONT = os.path.join(E.GAME, 'assets', 'fonts', 'pixel.ttf')
LOGO = os.environ.get('TG_LOGO') or os.path.join(E.TRAILER_REPO, 'build', 'trailer', 'brand_runemoire', 'logo_final.png')
PARCH = (244, 230, 200, 255)
GOLD = (232, 184, 80, 255)
INK = (22, 14, 20, 255)
ENC = ['-c:v', 'libx264', '-preset', 'veryfast', '-crf', '10', '-pix_fmt', 'yuv444p', '-r', str(FPS)]


def run(cmd):
    subprocess.run(cmd, check=True)


class Reader:
    def __init__(self, path, s0):
        self.cap = cv2.VideoCapture(path)
        self.cap.set(cv2.CAP_PROP_POS_FRAMES, int(round(s0 * FPS)))
        self.last = None

    def read(self):
        ok, f = self.cap.read()
        if ok:
            self.last = f
        return self.last


def text_layer(lines, y, gold, size):
    font = ImageFont.truetype(FONT, size)
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img); d.fontmode = '1'
    px = max(4, size // 8)
    yy = y
    for i, line in enumerate(lines):
        bb = d.textbbox((0, 0), line, font=font)
        x = ((W - (bb[2] - bb[0])) // 2) // px * px
        col = GOLD if i in gold else PARCH
        for dx in (-px, 0, px):
            for dy in (-px, 0, px):
                if dx or dy:
                    d.text((x + dx, yy + dy + px), line, font=font, fill=INK)
        d.text((x, yy), line, font=font, fill=col)
        yy += int(size * 1.35)
    return np.array(img)


def reveal_mask(shape, k, seed):
    """Revela o texto em blocos de 8 px (dissolve em grade, sem borrar o pixel)."""
    h, w = shape
    rng = np.random.default_rng(seed)
    grid = rng.random(((h + 7) // 8, (w + 7) // 8))
    m = (grid < k).astype(np.float32)
    return np.kron(m, np.ones((8, 8), np.float32))[:h, :w]


def overlay_text(frame, tl, t, tx):
    t0, t1 = tx['t0'], tx['t1']
    if not (t0 <= t < t1):
        return frame
    fin, fout = 0.30, 0.25
    k = min(1.0, (t - t0) / fin) if t < t0 + fin else (min(1.0, (t1 - t) / fout) if t > t1 - fout else 1.0)
    a = tl[..., 3].astype(np.float32) / 255.0
    if k < 1.0:
        a = a * reveal_mask(a.shape, k, hash(tx['id']) % 1000)
    rgb = cv2.cvtColor(tl[..., :3], cv2.COLOR_RGB2BGR).astype(np.float32)
    f = frame.astype(np.float32)
    out = f * (1 - a[..., None]) + rgb * a[..., None]
    return out.astype(np.uint8)


def logo_boxes(logo):
    a = np.array(logo)[..., 3] > 0
    rows = np.nonzero(a.any(1))[0]
    gaps = np.nonzero(np.diff(rows) > 1)[0]
    split = rows[gaps[0]] + 1 if len(gaps) else rows[0] + (rows[-1] - rows[0]) // 2
    boxes = []
    for y0, y1 in ((rows[0], split), (split, rows[-1] + 1)):
        cols = np.nonzero(a[y0:y1].any(0))[0]
        ys = np.nonzero(a[y0:y1].any(1))[0]
        boxes.append((int(cols[0]), int(y0 + ys[0]), int(cols[-1]) + 1, int(y0 + ys[-1]) + 1))
    return boxes[0], boxes[1]


def logo_frames(c, last):
    n = int(round(c['t1'] * FPS)) - int(round(c['t0'] * FPS))
    L = E.LOGO_T
    logo = Image.open(LOGO).convert('RGBA')
    seal_box, word_box = logo_boxes(logo)
    seal = logo.crop(seal_box)
    word = logo.crop(word_box)
    wx, wy = word_box[0], word_box[1]
    scx, scy = (seal_box[0] + seal_box[2]) // 2, (seal_box[1] + seal_box[3]) // 2
    font = ImageFont.truetype(FONT, 40)
    font2 = ImageFont.truetype(FONT, 48)
    base_rgb = cv2.cvtColor(last, cv2.COLOR_BGR2RGB).astype(np.float32)
    out = []
    for i in range(n):
        t = i / FPS
        dk = min(1.0, t / 0.6)
        bg = (base_rgb * (1 - 0.78 * dk)).astype(np.uint8)
        im = Image.fromarray(bg).convert('RGBA')
        if t >= L['seal']:
            k = min(1.0, (t - L['seal']) / 0.45)
            k = 1 - (1 - k) ** 3
            size = max(2, int(round(seal.height * (0.6 + 0.4 * k))) // 2 * 2)
            sw = max(2, int(size * seal.width / seal.height) // 2 * 2)
            ss = seal.resize((sw, size), Image.NEAREST)
            arr = np.array(ss); arr[..., 3] = (arr[..., 3] * k).astype(np.uint8)
            im.alpha_composite(Image.fromarray(arr), (scx - sw // 2, scy - size // 2))
        if t >= L['word']:
            k2 = min(1.0, (t - L['word']) / 0.5)
            cols = int(word.width * k2) // 8 * 8
            if cols > 0:
                im.alpha_composite(word.crop((0, 0, cols, word.height)), (wx, wy))
        d = ImageDraw.Draw(im); d.fontmode = '1'
        for key, s, f, y, col in (('genre', 'A ROGUELIKE DECKBUILDER', font, 815, PARCH), ('wish', 'WISHLIST ON STEAM', font2, 905, GOLD)):
            if t >= L[key]:
                bb = d.textbbox((0, 0), s, font=f); x = (W - (bb[2] - bb[0])) // 2
                o = 5 if f is font else 6
                for dx, dy in ((-o, 0), (o, 0), (0, -o), (0, o), (o, o)):
                    d.text((x + dx, y + dy), s, font=f, fill=INK)
                d.text((x, y), s, font=f, fill=col)
        fr = cv2.cvtColor(np.array(im.convert('RGB')), cv2.COLOR_RGB2BGR)
        if t > c['t1'] - c['t0'] - L['fade']:
            a = (c['t1'] - c['t0'] - t) / L['fade']
            fr = (fr.astype(np.float32) * max(0.0, a)).astype(np.uint8)
        out.append(fr)
    return out


def build_video():
    os.makedirs(WORK, exist_ok=True)
    texts = [(tx, text_layer(tx['lines'], tx['y'], tx.get('gold', [0]), tx.get('size', 64))) for tx in E.TEXTS]
    out = os.path.join(WORK, 'video.mp4')
    p = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'bgr24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-']
                         + ENC + [out], stdin=subprocess.PIPE)
    total = 0
    last = None
    clips = E.CLIPS
    for ci, c in enumerate(clips):
        if c['src'] == 'logo':
            frames = logo_frames(c, last)
            for fr in frames:
                t = total / FPS
                for tx, tl in texts:
                    fr = overlay_text(fr, tl, t, tx)
                p.stdin.write(np.ascontiguousarray(fr).tobytes()); total += 1
            continue
        n = int(round(c['t1'] * FPS)) - int(round(c['t0'] * FPS))
        r = Reader(E.take_path(c['src']), c['s0'])
        nxt = clips[ci + 1] if ci + 1 < len(clips) else None
        xd = nxt.get('dissolve', 0) if nxt and nxt['src'] != 'logo' else 0
        rn = None
        if xd:
            rn = Reader(E.take_path(nxt['src']), nxt['s0'] - xd)
        nx = int(round(xd * FPS))
        for i in range(n):
            fr = r.read()
            if rn is not None and i >= n - nx:
                k = (i - (n - nx) + 1) / (nx + 1)
                fr = cv2.addWeighted(fr, 1 - k, rn.read(), k, 0)
            t = total / FPS
            for tx, tl in texts:
                fr = overlay_text(fr, tl, t, tx)
            last = fr
            p.stdin.write(np.ascontiguousarray(fr).tobytes()); total += 1
        print('[ok] clip', c['id'], n)
    p.stdin.close(); p.wait()
    print('[ok] video', out, total / FPS, 's')
    return out


def build_audio():
    sys.path.insert(0, os.path.join(E.GAME, 'docs', 'handoff', 'trailer-revisao-som'))
    import remix_engine as RE
    RE.R = E.GAME
    RE.LOG = os.path.join(E.TAKES, 'audio.jsonl')
    RE.OUT = E.OUT

    def events_last():
        seqs = {}
        for line in open(RE.LOG, encoding='utf-8'):
            d = json.loads(line)
            s = seqs.setdefault(d['shot'], [])
            if s and d['f'] < s[-1]['f'] - 5:
                s.clear()
            s.append(d)
        ev = {}
        for shot, s in seqs.items():
            seen = set()
            for d in s:
                if d.get('kind') == 'sfx' and d.get('path'):
                    key = (d['code'], d['f'] // 3)
                    if key in seen:
                        continue
                    seen.add(key)
                    ev.setdefault(shot, []).append(d)
        return ev
    RE.events = events_last
    edl = E.audio_edl()
    p = os.path.join(E.OUT, 'tg_edl.json')
    json.dump(edl, open(p, 'w', encoding='utf-8'), indent=1)
    plan = dict(E.MIX)
    plan['edl'] = p
    plan['name'] = 'mix'
    plan['dur'] = E.DUR
    return RE.run(plan)


def final(video, audio):
    B = os.path.join(E.TRAILER_REPO, 'build', 'trailer')
    n = E.NAME
    m1080 = os.path.join(B, n + '_1080p.mp4')
    m720 = os.path.join(B, n + '_720p.mp4')
    mob = os.path.join(B, n + '_mobile.mp4')
    run(['ffmpeg', '-v', 'error', '-y', '-i', video, '-i', audio, '-map', '0:v', '-map', '1:a', '-c:v', 'libx264', '-preset', 'slow',
         '-crf', '16', '-pix_fmt', 'yuv420p', '-tune', 'animation', '-c:a', 'aac', '-b:a', '320k', '-ar', '48000', '-movflags', '+faststart', m1080])
    run(['ffmpeg', '-v', 'error', '-y', '-i', video, '-i', audio, '-map', '0:v', '-map', '1:a', '-vf', 'scale=1280:720:flags=lanczos',
         '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-tune', 'animation', '-c:a', 'aac', '-b:a', '256k',
         '-ar', '48000', '-movflags', '+faststart', m720])
    dur = E.DUR
    amob = os.path.join(WORK, 'mix_mobile.wav')
    run(['ffmpeg', '-v', 'error', '-y', '-i', audio, '-af',
         'aresample=192000,alimiter=limit=0.74:attack=1:release=60:level=disabled,aresample=48000', '-c:a', 'pcm_s24le', amob])
    audio = amob
    kbps = int((24.0 * 8 * 1024 * 1024 / dur - 128_000) / 1000)
    vb = min(2300, kbps)
    for ps in (1, 2):
        cmd = ['ffmpeg', '-v', 'error', '-y', '-i', video, '-i', audio, '-map', '0:v', '-map', '1:a', '-vf', 'scale=1280:720:flags=lanczos',
               '-c:v', 'libx264', '-preset', 'slow', '-b:v', f'{vb}k', '-pass', str(ps), '-passlogfile', os.path.join(WORK, 'mob'),
               '-profile:v', 'high', '-level', '4.0', '-pix_fmt', 'yuv420p', '-tune', 'animation']
        if ps == 1:
            run(cmd + ['-an', '-f', 'null', 'NUL'])
        else:
            run(cmd + ['-c:a', 'aac', '-b:a', '128k', '-ar', '48000', '-movflags', '+faststart', mob])
    for f in (m1080, m720, mob):
        print('[ok]', f, round(os.path.getsize(f) / 1048576, 1), 'MB')


if __name__ == '__main__':
    what = sys.argv[1] if len(sys.argv) > 1 else 'all'
    v = os.path.join(WORK, 'video.mp4')
    a = os.path.join(E.OUT, 'mix', 'mix.wav')
    if what in ('video', 'all'):
        v = build_video()
    if what in ('audio', 'all'):
        a = build_audio()
    if what in ('final', 'all'):
        final(v, a)
