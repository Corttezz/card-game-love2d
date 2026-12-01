"""Checks for a c14 vertical: loudness, true peak, flashes, level steps, black/fixed bands, 1 fps mosaic.

  python tools/check_vertical.py <vertical.mp4> [mosaic.jpg] [end_card_start_s]
"""
import io
import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nowin  # noqa: E402,F401
import numpy as np

path = sys.argv[1]
mosaic = sys.argv[2] if len(sys.argv) > 2 else None
TL = float(sys.argv[3]) if len(sys.argv) > 3 else 32.433
pr = json.loads(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration:stream=codec_name,width,height,r_frame_rate",
                                "-of", "json", path], capture_output=True, text=True).stdout)
print("probe", json.dumps(pr))
o = subprocess.run(["ffmpeg", "-nostats", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
print(" ".join(o[o.rfind("Summary:"):].split()))

# level steps: RMS of 50 ms windows every 20 ms, step = L(t + 100 ms) - L(t)
pcm = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", "48000", "-f", "f32le", "-"], capture_output=True).stdout
x = np.frombuffer(pcm, np.float32)
hop, win = 960, 2400
L = np.array([10 * np.log10(np.mean(x[i:i + win] ** 2) + 1e-10) for i in range(0, len(x) - win, hop)])
st = L[5:] - L[:-5]
big = [(round(k * 0.02, 2), round(float(st[k]), 1)) for k in range(len(st)) if abs(st[k]) > 10 and max(L[k], L[k + 5]) > -45]
print("steps>10dB/100ms", len(big), big)
for a, b in ((22.5, 23.5), (29.1, 30.1)):
    ka, kb = int(a / 0.02), int(b / 0.02)
    k = ka + int(np.argmax(np.abs(st[ka:kb])))
    print("window %.1f-%.1f worst step %+.1f dB at %.2f s, min level %.1f dB" % (a, b, st[k], k * 0.02, L[ka:kb + 5].min()))

# picture: flashes (same rule as measure.py), black bands and fixed bands before the end card
w, h = 54, 96
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-vf", "scale=%d:%d,format=gray" % (w, h), "-f", "rawvideo", "-"],
                     capture_output=True).stdout
y = np.frombuffer(raw, np.uint8).reshape(-1, h, w).astype(np.float32)
m = y.mean(axis=(1, 2))
n = len(m)
ev, i = [], 3
while i < n:
    if m[i] - m[i - 3:i].min() >= 20 and len(m[i:i + 30]) and m[i] - m[i:i + 30].min() >= 20:
        ev.append(i)
        i += 6
        continue
    i += 1
worst = max([sum(1 for e in ev if k <= e < k + 60) for k in range(n)] or [0])
print("frames", n, "flash_events", len(ev), "max_per_s", worst, "at", [round(e / 60, 2) for e in ev])
nt = int(TL * 60)
top, bot = y[:nt, :32], y[:nt, 64:]
for name, band in (("top", top), ("bottom", bot)):
    dark = (band.mean(axis=(1, 2)) < 4).sum()
    # a fixed band = pixels that never change before the end card
    still = (band.std(axis=0) < 2.0).mean()
    print("%s band before end card: frames with mean luma < 4: %d of %d; share of pixels that never change: %.1f%%"
          % (name, dark, nt, 100 * still))
# black bars: whole rows of the fill above/below the 16:9 picture (rows 32-63 hold the picture itself, whose own black
# CRT transitions are content, not bars) or whole columns below luma 4 in a frame, before the end card
fill = np.r_[0:32, 64:h]
bars = [k for k, f in enumerate(y[:nt]) if (f[fill].mean(axis=1) < 4).sum() > 3 or (f.mean(axis=0) < 4).sum() > 3]
runs = []
for k in bars:
    if runs and k == runs[-1][1] + 1:
        runs[-1][1] = k
    else:
        runs.append([k, k])
print("frames with black bars (>3 rows/cols under luma 4) before end card:", len(bars),
      "at", ["%.2f-%.2f" % (a / 60, (b + 1) / 60) for a, b in runs])

if mosaic:
    from PIL import Image, ImageDraw, ImageFont
    dur = float(pr["format"]["duration"])
    ts = [k + 0.5 for k in range(int(dur))]
    TW, TH, C = 180, 320, 10
    R = (len(ts) + C - 1) // C
    im = Image.new("RGB", (C * TW, R * (TH + 24)), (12, 10, 16))
    d = ImageDraw.Draw(im)
    try:
        f = ImageFont.truetype("C:/Windows/Fonts/consola.ttf", 16)
    except Exception:
        f = ImageFont.load_default()
    for k, t in enumerate(ts):
        b = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{t:.3f}", "-i", path, "-frames:v", "1", "-vf", f"scale={TW}:{TH}",
                            "-f", "image2pipe", "-vcodec", "png", "-"], capture_output=True).stdout
        x0, y0 = (k % C) * TW, (k // C) * (TH + 24)
        im.paste(Image.open(io.BytesIO(b)).convert("RGB"), (x0, y0))
        d.text((x0 + 6, y0 + TH + 3), "%05.2f s%s" % (t, "  END" if t >= TL else ""), fill=(230, 220, 200), font=f)
    im.save(mosaic, quality=90)
    print("mosaic", mosaic, len(ts), im.size)
