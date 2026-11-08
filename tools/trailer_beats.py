import json
import os
import sys

import numpy as np
from scipy.ndimage import maximum_filter1d, uniform_filter1d
from scipy.signal import butter, sosfiltfilt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import music_cues as MC

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MIN_GAP = 0.25


def onsets(path):
    x = MC.decode(path)
    sos = butter(4, MC.LOW_BAND, btype="bandpass", fs=MC.SR, output="sos")
    low = sosfiltfilt(sos, x)
    low_db = MC.to_db(MC.frame_energy(low))
    full_db = MC.to_db(MC.frame_energy(x))
    n = min(len(low_db), len(full_db))
    low_db, full_db = low_db[:n], full_db[:n]
    lag = 3
    on = np.zeros(n)
    on[lag:] = np.maximum(0.0, low_db[lag:] - low_db[:-lag])
    local = maximum_filter1d(on, size=int(MIN_GAP * MC.FPS) | 1, mode="nearest")
    base = uniform_filter1d(on, size=3 * MC.FPS, mode="nearest")
    floor = np.percentile(low_db, 35)
    ref = np.percentile(on[on > 0], 92) if (on > 0).any() else 1.0
    out = []
    for t in range(lag, n - 6):
        if on[t] <= 0 or on[t] < local[t]:
            continue
        if on[t] < max(base[t] * 1.6 + 1.0, 2.0):
            continue
        lvl = low_db[t:t + 6].max()
        if lvl < floor:
            continue
        out.append({"t": round(t / MC.FPS, 3), "on": round(float(on[t]), 2),
                    "power": round(float(min(1.0, on[t] / ref)), 3), "low": round(float(lvl), 1),
                    "full": round(float(full_db[t:t + 6].max()), 1)})
    drops = MC.find_drops(full_db, MC.full_onset(full_db), low_db)
    return out, drops, low_db, full_db, len(x) / MC.SR


def main(path):
    hits, drops, low_db, full_db, dur = onsets(path)
    out = {"path": os.path.relpath(path, ROOT).replace("\\", "/"), "duration": round(dur, 3),
           "hits": hits, "drops": [{"t": round(d["t"], 3), "power": round(d["power"], 2)} for d in drops],
           "loud": [round(float(v), 1) for v in uniform_filter1d(full_db, MC.FPS, mode="nearest")[::MC.FPS]]}
    op = os.path.splitext(path)[0] + "_beats.json"
    with open(op, "w", encoding="utf-8") as fh:
        json.dump(out, fh, indent=1)
    print("[ok] %s: %.1fs, %d graves, drops %s -> %s" % (os.path.basename(path), dur, len(hits),
          ",".join("%.2f" % d["t"] for d in drops), op))
    return out


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "trailer", "music", "trailer_T4.wav"))
