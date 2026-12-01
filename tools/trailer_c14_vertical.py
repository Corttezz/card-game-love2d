"""Vertical 1080x1920 of the c14 trailer, cut from the 16:9 1080p master.

v9c: no fixed brand bands. The 16:9 picture (CRT, bezel and signature art untouched, no crop zoom) sits full width in
the middle over a blurred, darkened copy of the same frames filling the whole 9:16 frame: no black bars. Logo and
WISHLIST ON STEAM only show where the master has them, on the end card (last segment).
Audio: the same segment mix as the v9b vertical (fade in V_AFIN / out V_AFOUT at each cut); the cuts listed in V_XF
("k:d,...", cut k = between segment k and k+1) get an equal-power crossfade of d s centred on the cut instead.

  python tools/trailer_c14_vertical.py <master_1080p.mp4> <out_vertical.mp4>
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nowin  # noqa: E402,F401

src, out = sys.argv[1], sys.argv[2]
segs = [tuple(map(float, p.split("-"))) for p in os.environ.get(
    "VSEGS", "7.917-13.667,17.667-27.183,47.267-55.033,61.0-67.6,73.517-76.317,79.9-84.9").split(",")]
AF_IN, AF_OUT = float(os.environ.get("V_AFIN", "0.06")), float(os.environ.get("V_AFOUT", "0.1"))
XF = {int(k): float(d) for k, d in (p.split(":") for p in os.environ.get("V_XF", "").split(",") if p)}
BLUR = int(os.environ.get("V_BLUR", "14"))


def ebur(p):
    o = subprocess.run(["ffmpeg", "-nostats", "-i", p, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    i = tp = None
    for line in o.splitlines():
        s = line.strip()
        if s.startswith("I:"):
            i = float(s.split()[1])
        if s.startswith("Peak:"):
            tp = float(s.split()[1])
    return i, tp


fc = []
n = len(segs)
T = 0.0
# background source: inside the CRT bezel (no bezel or top bar in the blur); on the end card the starfield beside the logo
BG_SRC = "crop=iw:ih*0.84:0:ih*0.08"
BG_END = "crop=iw*0.2:ih:0:0"
for k, (a, b) in enumerate(segs):
    fa, fb = round(a * 60), round(b * 60)
    d = (fb - fa) / 60
    fc.append(f"[0:v]trim=start_frame={fa}:end_frame={fb},setpts=PTS-STARTPTS,split[s{k}][f{k}]")
    # background: the same frames scaled to cover 9:16, blurred small (fast), dark tones lifted so no part of the frame
    # goes to black bars, a little darker than the picture so the picture reads first
    tone = ("" if k == n - 1 else  # the end card's own starfield, as it is, so its edges meet the picture
            ",eq=gamma=1.35:saturation=0.9:brightness=-0.03,format=rgb24,lutrgb=r='val*0.88+12':g='val*0.88+9':b='val*0.88+16'")
    fc.append(f"[s{k}]{BG_END if k == n - 1 else BG_SRC},scale=270:480:force_original_aspect_ratio=increase,crop=270:480,"
              f"boxblur={BLUR}:2,scale=1080:1920:flags=bicubic{tone}[b{k}]")
    fc.append(f"[f{k}]scale=1080:608:flags=lanczos[g{k}]")
    fc.append(f"[b{k}][g{k}]overlay=0:656,format=yuv420p[v{k}]")
    pre = XF.get(k - 1, 0.0) / 2
    post = XF.get(k, 0.0) / 2
    a0, a1 = fa / 60 - pre, fb / 60 + post
    fin = f"afade=t=in:d={2 * pre:.4f}:curve=qsin" if pre else f"afade=t=in:d={AF_IN}"
    fout = (f"afade=t=out:st={a1 - a0 - 2 * post:.4f}:d={2 * post:.4f}:curve=qsin" if post
            else f"afade=t=out:st={a1 - a0 - AF_OUT:.4f}:d={AF_OUT}")
    ns = int(round((T - pre) * 48000))
    fc.append(f"[0:a]atrim=start={a0:.5f}:end={a1:.5f},asetpts=PTS-STARTPTS,aresample=48000,{fin},{fout},adelay={ns}S:all=1[a{k}]")
    T += d
fc.append("".join(f"[v{k}]" for k in range(n)) + f"concat=n={n}:v=1:a=0[vo]")
fc.append("".join(f"[a{k}]" for k in range(n)) + f"amix=inputs={n}:normalize=0:duration=longest,atrim=end={T:.5f}[ca]")
raw = out + ".raw.mkv"
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src, "-filter_complex", ";".join(fc), "-map", "[vo]", "-map", "[ca]",
                "-c:v", "libx264", "-preset", "slow", "-crf", "20", "-maxrate", "5500k", "-bufsize", "11000k", "-r", "60",
                "-c:a", "pcm_f32le", raw], check=True)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-vn", "-c:a", "pcm_f32le", out + ".wav"], check=True)
i0, _ = ebur(out + ".wav")
g = round(-14 - i0, 2)
lim = float(os.environ.get("V_LIM", "0.70"))
for k in range(10):
    LIM = f"aresample=192000,alimiter=limit={lim:.4f}:attack=1:release=60:level=disabled,aresample=48000"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", out + ".wav", "-af", f"volume={g}dB,{LIM}", "-c:a", "pcm_f32le", out + ".fin.wav"], check=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", out + ".fin.wav", "-c:a", "aac", "-b:a", "192k", "-ar", "48000", out + ".fin.m4a"], check=True)
    i, tp = ebur(out + ".fin.m4a")
    print("pass", k, i, tp, g, lim, flush=True)
    ok_i, ok_tp = abs(i + 14) <= 0.05, tp <= -1.6
    if ok_i and ok_tp:
        break
    if not ok_tp:
        lim = lim * 10 ** ((-1.8 - tp) / 20)
    g = round(g + (-14 - i), 2)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-i", out + ".fin.m4a", "-map", "0:v", "-map", "1:a", "-c", "copy",
                "-movflags", "+faststart", out], check=True)
for p in (raw, out + ".wav", out + ".fin.wav", out + ".fin.m4a"):
    os.remove(p)
print("ok", out, os.path.getsize(out) / 1e6, "MB", "dur %.3f" % T)
