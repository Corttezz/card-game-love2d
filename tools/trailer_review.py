import os
import subprocess
import nowin  # noqa: E402,F401
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.environ.get("TRAILER_SRC") or os.path.join(os.environ.get("APPDATA", ""), "LOVE", "card-game-trailer-v8", "trailer")
OUT = os.path.join(ROOT, "build", "trailer", "review")


def video_path(name):
    if name.startswith("shot:"):
        return os.path.join(SRC, name[5:] + ".mkv")
    return name


def duration(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                       capture_output=True, text=True).stdout.strip()
    return float(r or 0)


def grab(path, t, w, h):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", "%.4f" % t, "-i", path, "-frames:v", "1", "-vf",
                          "scale=%d:%d:flags=area" % (w, h), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                         capture_output=True).stdout
    if len(raw) < w * h * 3:
        return Image.new("RGB", (w, h), (40, 0, 40))
    return Image.frombytes("RGB", (w, h), raw[:w * h * 3])


def sheet(name, t0, t1, step, cols=6, tw=480, out=None):
    path = video_path(name)
    if t1 is None:
        t1 = duration(path)
    th = tw * 9 // 16
    ts = []
    t = t0
    while t < t1 + 1e-6:
        ts.append(round(t, 3))
        t += step
    rows = (len(ts) + cols - 1) // cols
    img = Image.new("RGB", (cols * tw, rows * (th + 18)), (24, 20, 26))
    d = ImageDraw.Draw(img)
    for i, t in enumerate(ts):
        x, y = (i % cols) * tw, (i // cols) * (th + 18)
        img.paste(grab(path, t, tw, th), (x, y + 18))
        d.text((x + 4, y + 3), "%.2fs  f%d" % (t, round(t * 60)), fill=(240, 230, 200))
    os.makedirs(OUT, exist_ok=True)
    out = out or os.path.join(OUT, "%s_%05.1f_%05.1f.png" % (os.path.basename(name).replace("shot:", "").replace(".mp4", ""), t0, t1))
    img.save(out)
    print("[ok] %s (%d quadros)" % (out, len(ts)))
    return out


if __name__ == "__main__":
    a = sys.argv[1:]
    name = a[0]
    t0 = float(a[1]) if len(a) > 1 else 0.0
    t1 = float(a[2]) if len(a) > 2 and a[2] != "-" else None
    step = float(a[3]) if len(a) > 3 else 0.5
    cols = int(a[4]) if len(a) > 4 else 6
    sheet(name, t0, t1, step, cols)
