import os
import subprocess
import nowin  # noqa: E402,F401
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.environ.get("TRAILER_SRC") or os.path.join(os.environ.get("APPDATA", ""), "LOVE", "card-game-trailer-v7", "trailer")
BRAND = os.path.join(ROOT, "build", "trailer", "brand")


def frame(name, f):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", "%.4f" % (f / 60), "-i", os.path.join(SRC, name + ".mkv"),
                          "-frames:v", "1", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(1080, 1920, 3).astype(np.int16)


def main(samples):
    fs = [frame(n, int(f)) for n, f in (s.split(":") for s in samples)]
    ref = fs[0]
    static = np.ones((1080, 1920), bool)
    for f in fs[1:]:
        static &= np.abs(f - ref).max(axis=2) <= 6
    ys, xs = np.where(~static)
    inner = np.zeros_like(static)
    inner[ys.min():ys.max() + 1, xs.min():xs.max() + 1] = True
    static |= ~inner
    os.makedirs(BRAND, exist_ok=True)
    Image.fromarray((static * 255).astype(np.uint8)).save(os.path.join(BRAND, "bezel_mask.png"))
    Image.fromarray(ref.astype(np.uint8)).save(os.path.join(BRAND, "bezel_ring.png"))
    print("[ok] bezel: estatico %.1f%%, tela x %d..%d y %d..%d" % (static.mean() * 100, xs.min(), xs.max(), ys.min(), ys.max()))


if __name__ == "__main__":
    main(sys.argv[1:] or ["deck:300", "boss5:1600", "fork_a3:200", "night_a1:200", "collection2:200", "card_3:80"])
