import json
import os
import subprocess
import nowin  # noqa: E402,F401
import sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
os.chdir(ROOT)
B = os.path.join("build", "trailer")
NOWIN = getattr(subprocess, "CREATE_NO_WINDOW", 0)
LIM = "aresample=192000,alimiter=limit=0.80:attack=1:release=60:level=disabled,aresample=48000"


def run(cmd, **kw):
    return subprocess.run(cmd, check=True, creationflags=NOWIN, **kw)


def ebur(path):
    out = subprocess.run(["ffmpeg", "-nostats", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"],
                         capture_output=True, text=True, creationflags=NOWIN).stderr
    i = tp = None
    for line in out.splitlines():
        s = line.strip()
        if s.startswith("I:"):
            i = float(s.split()[1])
        if s.startswith("Peak:"):
            tp = float(s.split()[1])
    return i, tp


def master(name, video_only=False):
    import trailer_v3 as v
    cut = __import__(os.environ.get("TRAILER_CUT", "trailer_c14_cut"))
    spec = cut.CUTS[name]
    raw = os.path.join(B, name + "_raw.mp4")
    vid = os.path.join(B, name + "_v.mp4")
    if not os.path.exists(vid) or os.environ.get("C14_REVIDEO"):
        v.os.makedirs(v.OUT, exist_ok=True)
        v.render(spec, vid)
    st, tot = v.plan(spec["edl"])
    a = v.mix_audio(spec, st, tot)
    f32 = os.path.join(B, name + ".f32")
    a.astype(np.float32).tofile(f32)
    run(["ffmpeg", "-y", "-v", "error", "-i", vid, "-f", "f32le", "-ar", "48000", "-ac", "2", "-i", f32, "-map", "0:v", "-map", "1:a",
         "-c:v", "copy", "-c:a", "pcm_f32le", "-shortest", os.path.join(B, name + "_raw.mkv")])
    os.remove(f32)
    rw = os.path.join(B, name + "_raw.wav")
    fw = os.path.join(B, name + "_fin.wav")
    run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(B, name + "_raw.mkv"), "-vn", "-c:a", "pcm_f32le", rw])
    i0, _ = ebur(rw)
    g = round(-14.0 - i0, 2)
    for k in range(4):
        run(["ffmpeg", "-v", "error", "-y", "-i", rw, "-af", "volume=%sdB,%s" % (g, LIM), "-c:a", "pcm_f32le", fw])
        i, tp = ebur(fw)
        print("pass", k, "I", i, "TP", tp, "G", g, flush=True)
        if abs(i + 14.0) <= 0.05:
            break
        g = round(g + (-14.0 - i), 2)
    out = os.path.join(B, name + "_1080p.mp4")
    run(["ffmpeg", "-v", "error", "-y", "-i", vid, "-i", fw, "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "320k",
         "-ar", "48000", "-movflags", "+faststart", out])
    run(["ffmpeg", "-v", "error", "-y", "-i", out, "-vf", "scale=1280:720:flags=lanczos", "-c:v", "libx264", "-preset", "slow", "-crf", "14",
         "-pix_fmt", "yuv420p", "-tune", "animation", "-r", "60", "-c:a", "copy", "-movflags", "+faststart", os.path.join(B, name + "_720p.mp4")])
    for p in (rw, fw, os.path.join(B, name + "_raw.mkv")):
        os.remove(p)
    print("[ok]", out, round(tot, 3), "gain", g)


if __name__ == "__main__":
    master(sys.argv[1] if len(sys.argv) > 1 else "runemoire_trailer_c14")
