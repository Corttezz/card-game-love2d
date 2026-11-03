import json, os, sys
import numpy as np, librosa, scipy.signal as ss
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for v, f in (("tirano", "audio/music/boss-abyss_tyrant.mp3"), ("rei", "audio/music/boss-carrion_king.mp3")):
    y, sr = librosa.load(os.path.join(ROOT, f), sr=22050, mono=True)
    env = librosa.onset.onset_strength(y=y, sr=sr, hop_length=256)
    tt = librosa.frames_to_time(np.arange(len(env)), sr=sr, hop_length=256)
    med = float(np.median(env))
    pk, _ = ss.find_peaks(env, distance=6)
    S = np.abs(librosa.stft(y, n_fft=2048, hop_length=256))
    fr = librosa.fft_frequencies(sr=sr, n_fft=2048)
    bass = 20 * np.log10(S[(fr >= 20) & (fr <= 150)].sum(0) + 1e-6)
    hits = []
    for i in pk:
        x = float(env[i] / med)
        if x < 2.0:
            continue
        j0 = max(0, i - 4)
        rise = float(bass[min(len(bass) - 1, i + 1)] - bass[j0:i + 1].min())
        hits.append({"t": round(float(tt[i]), 3), "x": round(x, 2), "bass": round(rise, 1)})
    _, bt = librosa.beat.beat_track(onset_envelope=env, sr=sr, hop_length=256)
    out = os.path.join(ROOT, "build", "trailer", "music", "c11_%s_beats.json" % v)
    json.dump({"src": f, "hits": hits, "beats": [round(float(b), 3) for b in librosa.frames_to_time(bt, sr=sr, hop_length=256)]}, open(out, "w"), indent=0)
    print(v, len(hits), "onsets", out)
