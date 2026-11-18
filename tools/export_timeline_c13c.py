import json
import math
import os
import re
import subprocess
import nowin  # noqa: E402,F401
import sys
import xml.etree.ElementTree as ET

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
os.environ.setdefault("TRAILER_SRC", os.path.join(os.environ.get("APPDATA", ""), "LOVE", "card-game-trailer-c11", "trailer"))
os.environ.pop("TRAILER_STEM", None)

import trailer_v3 as v
import trailer_c13c_cut as cut

OUT = os.path.join(ROOT, "build", "timeline_runemoire_c13c")
MEDIA = os.path.join(OUT, "media")
MASTER = os.path.join(ROOT, "build", "trailer", "runemoire_trailer_c13c.mp4")
GAIN_DB = float(open(os.path.join(ROOT, "build", "trailer", "runemoire_trailer_c13c_gain.txt")).read().strip())
SPEC = cut.CUTS[cut.NAME]
FPS = v.FPS
SR = v.SR
STEMS = ("music", "sfx", "ambient", "design")
STEM_LABEL = {"music": "A1 Musica", "sfx": "A2 SFX do jogo", "ambient": "A3 Ambiente", "design": "A4 Sound design do trailer"}


def fwd(p):
    return os.path.abspath(p).replace("\\", "/")


def plan_frames():
    starts, total = v.plan(SPEC["edl"])
    rows, f = [], 0
    for i, s in enumerate(SPEC["edl"]):
        n = int(round(v.seg_dur(s) * FPS))
        rows.append({"i": i, "f0": f, "n": n, "t0": starts[i]})
        f += n
    return starts, total, rows, f


def frame_times(rows):
    tt, seg = [], []
    for r in rows:
        for k in range(r["n"]):
            tt.append(r["t0"] + k / FPS)
            seg.append(r["i"])
    return tt, seg


def overlay_list(starts):
    out = []
    for k, o in enumerate(SPEC["overlays"]):
        o = dict(o, t=v.resolve(o["t"], starts))
        track = "V3" if o.get("kind") == "label" and o["text"] != "WISHLIST ON STEAM" else "V2"
        slug = re.sub(r"[^a-z0-9]+", "_", o["text"].lower()).strip("_")
        out.append(dict(o, idx=k, track=track, file=os.path.join(MEDIA, "texto_%02d_%s.mov" % (k, slug))))
    return out


def cmd_video():
    os.makedirs(MEDIA, exist_ok=True)
    spec = dict(SPEC, overlays=[])
    out = os.path.join(MEDIA, "V1_video_sem_texto.mp4")
    v.render(spec, out)
    print("[ok]", out)


def cmd_overlays():
    os.makedirs(MEDIA, exist_ok=True)
    starts, total, rows, nf = plan_frames()
    tt, seg = frame_times(rows)
    ba = v.bezel_assets()
    mask = ba[0] if ba else None
    if mask is not None and mask.ndim == 3:
        mask = mask[..., 0]
    for o in overlay_list(starts):
        frames = [f for f in range(nf) if o["t"] <= tt[f] < o["t"] + o["dur"]]
        f0, f1 = frames[0], frames[-1] + 1
        enc = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", "%dx%d" % (v.W, v.H),
                                "-r", str(FPS), "-i", "-", "-c:v", "prores_ks", "-profile:v", "4444", "-pix_fmt", "yuva444p10le",
                                "-alpha_bits", "16", "-vendor", "apl0", o["file"]], stdin=subprocess.PIPE)
        for f in range(f0, f1):
            lt = tt[f] - o["t"]
            lay = render_overlay(o, lt, tt[f])
            s = SPEC["edl"][seg[f]]
            if mask is not None and SPEC.get("bezel") and "src" in s and s.get("bezel", not s["src"].startswith("brand:")):
                a = np.asarray(lay).copy()
                a[mask, 3] = 0
                lay = Image.fromarray(a, "RGBA")
            enc.stdin.write(lay.tobytes())
        enc.stdin.close()
        enc.wait()
        o["f0"], o["n"] = f0, f1 - f0
        print("[ok] %s %d quadros em %d" % (os.path.basename(o["file"]), f1 - f0, f0))


def render_overlay(ov, lt, tt):
    base = Image.new("RGBA", (v.W, v.H), (0, 0, 0, 0))
    kind = ov.get("kind", "caption")
    if kind == "rune":
        return Image.alpha_composite(base, v.rune_caption(ov, lt, tt))
    if kind == "label":
        lay = v.layer_label(ov["text"], ov.get("x", 0.5), ov.get("y", 0.2), ov.get("scale", 3))
    else:
        lay = v.layer_caption(ov["text"], ov.get("pos", "low"), ov.get("scale", 5), ov.get("sub"))
    fade = ov.get("fade", 0.25)
    fa = min(1, lt / fade if fade else 1, (ov["dur"] - lt) / fade if fade else 1)
    if fa < 1:
        lay = lay.copy()
        lay.putalpha(lay.getchannel("A").point(lambda q: int(q * max(0, fa))))
    return Image.alpha_composite(base, lay)


def mix_stems(starts, total):
    n = int(total * SR) + SR
    bus = {k: np.zeros((n, 2), np.float32) for k in STEMS}
    events = []
    ev = v.load_events()
    spec = SPEC
    for i, seg in enumerate(spec["edl"]):
        if "src" not in seg or ":" in seg["src"] or seg.get("mute"):
            continue
        a, b, sp = seg["a"], seg["b"], seg.get("speed", 1.0)
        g = seg.get("sfx", 1.0) * spec.get("sfx_gain", 0.8)
        for e in ev.get(seg["src"], []):
            if e.get("kind") != "sfx" or not e.get("rec"):
                continue
            f = e["f"]
            if f < a or f >= b or e.get("group") == "music":
                continue
            vol = e.get("volume", -1)
            vol = e.get("base", 1) if vol is None or vol < 0 else vol
            vol *= e.get("gain", 1) or 0
            if e.get("group") == "ambient":
                vol = max(vol, e.get("base", 0.04)) * spec.get("ambient_gain", 0.4) * 4
            if vol <= 0:
                continue
            code = e.get("code", "")
            allow = seg.get("sfx_allow")
            if allow and not re.search(allow, code):
                continue
            for rx, db in (spec.get("sfx_boost") or {}).items():
                if re.search(rx, code):
                    vol *= 10 ** (db / 20)
            if not allow and v.SFX_BLOCK.search(code):
                continue
            if e.get("group") == "ambient" and seg.get("ambient", 1.0) <= 0:
                continue
            if e.get("group") == "ambient":
                vol *= seg.get("ambient", 1.0)
            pitch = e.get("pitch", -1)
            pitch = 1.0 if pitch is None or pitch <= 0 else pitch
            tl = starts[i] + (f - a) / v.SRC_FPS / sp
            k = "ambient" if e.get("group") == "ambient" else "sfx"
            try:
                v.place(bus[k], v.decode(e["path"]), tl, vol * g, pitch)
                events.append({"track": STEM_LABEL[k], "code": code, "path": e["path"], "timeline_s": round(tl, 4),
                               "gain_db_pre_master": round(20 * math.log10(vol * g), 2), "pitch": pitch, "segment": i})
            except Exception:
                pass
    for st in spec.get("stingers", []):
        tl = v.resolve(st["t"], starts)
        v.place(bus["design"], v.decode(st["path"]), tl, 10 ** (st.get("db", 0) / 20), st.get("pitch", 1))
        events.append({"track": STEM_LABEL["design"], "path": st["path"], "timeline_s": round(tl, 4),
                       "gain_db_pre_master": st.get("db", 0), "pitch": st.get("pitch", 1)})
    for m in spec.get("music", []):
        clip = v.decode(m["path"])
        clip = clip[int(m.get("from", 0) * SR):]
        t0 = v.resolve(m["t"], starts)
        nn = min(len(clip), n - int(t0 * SR))
        if nn <= 0:
            continue
        sg = clip[:nn].copy()
        env = [(v.resolve(x, starts), y) for x, y in m["env"]]
        ts = t0 + np.arange(0, nn, 480) / SR
        gg = np.repeat(np.array([v.env_gain(env, x) for x in ts], np.float32), 480)[:nn]
        sg *= gg[:, None]
        v.place(bus["music"], sg, t0)
        events.append({"track": STEM_LABEL["music"], "path": m["path"], "timeline_s": round(t0, 4), "source_from_s": m.get("from", 0),
                       "envelope_db": [[round(x, 4), y] for x, y in env]})
    nt = int(total * SR)
    return {k: b[:nt] for k, b in bus.items()}, events


def decode_master():
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", MASTER, "-vn", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                         capture_output=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2)


def best_lag(a, b, maxlag=960):
    x = a[: SR * 30, 0].astype(np.float64)
    y = b[: SR * 30, 0].astype(np.float64)
    best = (0, -1e18)
    for lag in range(-maxlag, maxlag + 1, 1):
        if lag >= 0:
            c = float(np.dot(x[lag:], y[: len(y) - lag]))
        else:
            c = float(np.dot(x[: lag], y[-lag:]))
        if c > best[1]:
            best = (lag, c)
    return best[0]


def block_rms(x, hop):
    nb = len(x) // hop
    y = (x[: nb * hop] ** 2).mean(axis=1).reshape(nb, hop).mean(axis=1)
    return np.sqrt(y)


def cmd_audio():
    os.makedirs(MEDIA, exist_ok=True)
    starts, total, rows, nf = plan_frames()
    stems, events = mix_stems(starts, total)
    s = sum(stems.values())
    peak = float(np.max(np.abs(s))) or 1.0
    ref = v.mix_audio(SPEC, starts, total)
    mine = np.tanh(s / peak * 1.3) / np.tanh(1.3) * 0.92
    route_err = float(np.max(np.abs(ref - mine)))
    lin = 1.3 / peak / np.tanh(1.3) * 0.92 * 10 ** (GAIN_DB / 20)
    stems = {k: x * lin for k, x in stems.items()}
    s = s * lin
    m = decode_master().astype(np.float64)
    lag = best_lag(m, s)
    n = len(s)
    ma = np.zeros((n, 2))
    if lag >= 0:
        k = min(n, len(m) - lag)
        ma[:k] = m[lag:lag + k]
    else:
        k = min(n + lag, len(m))
        ma[-lag:-lag + k] = m[:k]
    win, hop = 48, 12
    sd = s.astype(np.float64)
    cs = np.cumsum(np.concatenate([[0.0], (sd * ma).sum(1)]))
    cq = np.cumsum(np.concatenate([[0.0], (sd * sd).sum(1)]))
    idx = np.arange((n - win) // hop + 1) * hop
    num = cs[idx + win] - cs[idx]
    den = cq[idx + win] - cq[idx]
    ok = den > 1e-7 * win
    g = np.clip(np.where(ok, num / np.maximum(den, 1e-12), 1.0), 0.0, 1.05)
    cen = idx + win / 2.0
    g = np.interp(np.arange(n), cen[ok], g[ok]) if ok.any() else np.ones(n)
    gained = {key: stems[key].astype(np.float64) * g[:, None] for key in STEMS}
    resid = ma - sum(gained.values())
    ker = np.hanning(481)
    ker /= ker.sum()
    en = {key: np.convolve((x * x).sum(1), ker, mode="same") for key, x in gained.items()}
    etot = sum(en.values())
    out = {}
    for key in STEMS:
        w = np.where(etot > 1e-12, en[key] / np.maximum(etot, 1e-12), 1.0 / len(STEMS))
        y = (gained[key] + resid * w[:, None]).astype(np.float32)
        out[key] = y
        path = os.path.join(MEDIA, "%s_%s.wav" % (STEM_LABEL[key].split()[0], key))
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                        "-c:a", "pcm_f32le", path], input=y.tobytes(), check=True)
        print("[ok]", path)
    tot = sum(o.astype(np.float64) for o in out.values())
    lin_res = sum(gained.values()) - ma
    rdb = 10 * math.log10(float((tot - ma).var() + 1e-30) / float((ma ** 2).mean()))
    gdb = 10 * math.log10(float((lin_res ** 2).mean()) / float((ma ** 2).mean()))
    share = {key: round(10 * math.log10(float(((resid * (np.where(etot > 1e-12, en[key] / np.maximum(etot, 1e-12), 0.25))[:, None]) ** 2).mean()) + 1e-30) - 10 * math.log10(float((gained[key] ** 2).mean()) + 1e-30), 1) for key in STEMS}
    stats = {"route_max_abs_err_vs_trailer_v3_mix": route_err, "lag_samples_master_vs_stems": lag,
             "gain_db": GAIN_DB, "linear_scale": lin, "sum_vs_master_residual_db_float": round(rdb, 2),
             "gain_only_residual_db": round(gdb, 2), "distortion_share_db_rel_stem": share,
             "stem_peak_dbfs_sum": round(20 * math.log10(float(np.max(np.abs(tot)))), 2)}
    json.dump({"stats": stats, "events": events}, open(os.path.join(OUT, "audio_events.json"), "w", encoding="utf-8"), indent=1)
    print(json.dumps(stats))


def cmd_project():
    starts, total, rows, nf = plan_frames()
    ovs = overlay_list(starts)
    tt, seg = frame_times(rows)
    for o in ovs:
        frames = [f for f in range(nf) if o["t"] <= tt[f] < o["t"] + o["dur"]]
        o["f0"], o["n"] = frames[0], len(frames)
    video = []
    for r in rows:
        s = SPEC["edl"][r["i"]]
        e = {"track": "V1", "segment": r["i"], "media": fwd(os.path.join(MEDIA, "V1_video_sem_texto.mp4")),
             "media_in_frame": r["f0"], "timeline_start_frame": r["f0"], "duration_frames": r["n"],
             "timeline_start_s": round(r["f0"] / FPS, 4), "duration_s": round(r["n"] / FPS, 4)}
        if "src" in s:
            e.update({"source_take": s["src"], "source_path": fwd(v.src_path(s["src"])), "source_fps": v.src_fps(s["src"]),
                      "source_in_frame": s["a"], "source_out_frame": s["b"], "speed": s.get("speed", 1.0)})
        else:
            e["source_take"] = s.get("kind")
        if s.get("tr"):
            e["transition_in_baked"] = s["tr"]
        if s.get("fx"):
            e["fx_baked"] = s["fx"]
        if s.get("mute"):
            e["sfx_muted"] = True
        video.append(e)
    texts = [{"track": o["track"], "text": o["text"], "sub": o.get("sub"), "kind": o["kind"], "media": fwd(o["file"]),
              "timeline_start_frame": o["f0"], "duration_frames": o["n"], "timeline_start_s": round(o["f0"] / FPS, 4),
              "fade_s": o.get("fade")} for o in ovs]
    stems = [{"track": STEM_LABEL[k].split()[0], "name": STEM_LABEL[k], "media": fwd(os.path.join(MEDIA, "%s_%s.wav" % (STEM_LABEL[k].split()[0], k))),
              "timeline_start_frame": 0, "duration_frames": nf, "gain_db": 0.0} for k in STEMS]
    ref = {"track": "V4", "name": "Referencia master (desligada)", "media": fwd(os.path.join(MEDIA, "REF_master_c13c.mp4")),
           "timeline_start_frame": 0, "duration_frames": 4795, "enabled": False}
    hits = [round(v.resolve(h, starts), 4) for h in SPEC["hits"]]
    edl = {"name": "runemoire_trailer_c13c", "fps": FPS, "width": v.W, "height": v.H, "sample_rate": SR,
           "total_frames": nf, "master_frames": 4795, "master_gain_db": GAIN_DB,
           "notes": "V1 = render sem texto do mesmo EDL; transicoes, flash de golpe, tremor e moldura do CRT ficam dentro do V1.",
           "hit_flash_times_s_baked": hits, "video": video, "texts": texts, "audio_stems": stems, "reference": ref}
    aev = os.path.join(OUT, "audio_events.json")
    if os.path.exists(aev):
        edl["audio_events"] = json.load(open(aev, encoding="utf-8"))["events"]
    json.dump(edl, open(os.path.join(OUT, "edl_c13c.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    write_mlt(edl)
    write_fcpxml(edl)
    print("[ok] edl_c13c.json runemoire_c13c.mlt runemoire_c13c.fcpxml")


def _p(parent, name, value):
    el = ET.SubElement(parent, "property", name=name)
    el.text = str(value)
    return el


def write_mlt(edl):
    nf = edl["total_frames"]
    root = ET.Element("mlt", LC_NUMERIC="C", version="7.24.0", title="Runemoire trailer c13c", producer="main_bin")
    ET.SubElement(root, "profile", description="HD 1080p 60 fps", width="1920", height="1080", progressive="1",
                  sample_aspect_num="1", sample_aspect_den="1", display_aspect_num="16", display_aspect_den="9",
                  frame_rate_num="60", frame_rate_den="1", colorspace="709")
    mb = ET.SubElement(root, "playlist", id="main_bin")
    _p(mb, "xml_retain", 1)
    bl = ET.SubElement(root, "producer", id="black", **{"in": "0", "out": str(nf - 1)})
    for k, val in (("length", nf), ("eof", "pause"), ("resource", "0"), ("aspect_ratio", 1), ("mlt_service", "color"),
                   ("mlt_image_format", "rgba"), ("set.test_audio", 0)):
        _p(bl, k, val)
    bg = ET.SubElement(root, "playlist", id="background")
    ET.SubElement(bg, "entry", producer="black", **{"in": "0", "out": str(nf - 1)})
    cnt = [0]

    def producer(path, length, video=True, audio=True):
        cnt[0] += 1
        pid = "producer%d" % cnt[0]
        pr = ET.SubElement(root, "producer", id=pid, **{"in": "0", "out": str(length - 1)})
        _p(pr, "length", length)
        _p(pr, "eof", "pause")
        _p(pr, "resource", path)
        _p(pr, "mlt_service", "avformat-novalidate")
        _p(pr, "seekable", 1)
        _p(pr, "audio_index", 1 if audio else -1)
        _p(pr, "video_index", 0 if video else -1)
        if not audio:
            _p(pr, "astream", -1)
        _p(pr, "shotcut:caption", os.path.basename(path))
        return pid

    def track(pid_name, label, items, audio=False):
        pl = ET.SubElement(root, "playlist", id=pid_name)
        _p(pl, "shotcut:name", label)
        if audio:
            _p(pl, "shotcut:audio", 1)
        else:
            _p(pl, "shotcut:video", 1)
        pos = 0
        for start, entry in sorted(items, key=lambda q: q[0]):
            if start > pos:
                ET.SubElement(pl, "blank", length=str(start - pos))
            ET.SubElement(pl, "entry", **entry)
            pos = start + int(entry["out"]) - int(entry["in"]) + 1
        return pl

    vlen = nf
    v1 = []
    for e in edl["video"]:
        pid = producer(e["media"], vlen, video=True, audio=False)
        v1.append((e["timeline_start_frame"], {"producer": pid, "in": str(e["media_in_frame"]),
                                               "out": str(e["media_in_frame"] + e["duration_frames"] - 1)}))
    track("playlist_v1", "V1 Video", v1)
    for tname, label in (("V2", "V2 Textos"), ("V3", "V3 Nomes dos chefes")):
        items = []
        for t in edl["texts"]:
            if t["track"] != tname:
                continue
            pid = producer(t["media"], t["duration_frames"], video=True, audio=False)
            items.append((t["timeline_start_frame"], {"producer": pid, "in": "0", "out": str(t["duration_frames"] - 1)}))
        track("playlist_" + tname.lower(), label, items)
    r = edl["reference"]
    pid = producer(r["media"], r["duration_frames"], video=True, audio=True)
    track("playlist_v4", "V4 Referencia master (desligada)", [(0, {"producer": pid, "in": "0", "out": str(r["duration_frames"] - 1)})])
    for s in edl["audio_stems"]:
        pid = producer(s["media"], s["duration_frames"], video=False, audio=True)
        track("playlist_" + s["track"].lower(), s["name"], [(0, {"producer": pid, "in": "0", "out": str(s["duration_frames"] - 1)})], audio=True)
    tr = ET.SubElement(root, "tractor", id="tractor0", title="Runemoire trailer c13c", **{"in": "0", "out": str(nf - 1)})
    _p(tr, "shotcut", 1)
    _p(tr, "shotcut:projectAudioChannels", 2)
    _p(tr, "shotcut:projectFolder", 0)
    order = [("background", None), ("playlist_v1", None), ("playlist_v2", None), ("playlist_v3", None), ("playlist_v4", "both")]
    order += [("playlist_" + s["track"].lower(), "video") for s in edl["audio_stems"]]
    for name, hide in order:
        attrs = {"producer": name}
        if hide:
            attrs["hide"] = hide
        ET.SubElement(tr, "track", **attrs)
    for idx in range(1, len(order)):
        t = ET.SubElement(tr, "transition", id="transition_a%d" % idx)
        for k, val in (("a_track", 0), ("b_track", idx), ("mlt_service", "mix"), ("always_active", 1), ("sum", 1)):
            _p(t, k, val)
    for idx in range(1, 5):
        t = ET.SubElement(tr, "transition", id="transition_v%d" % idx)
        for k, val in (("a_track", 0), ("b_track", idx), ("version", 0.1), ("mlt_service", "qtblend"), ("threads", 0),
                       ("disable", 1 if idx == 1 else 0)):
            _p(t, k, val)
    ET.indent(root)
    ET.ElementTree(root).write(os.path.join(OUT, "runemoire_c13c.mlt"), encoding="utf-8", xml_declaration=True)


def write_fcpxml(edl):
    nf = edl["total_frames"]

    def rt(fr):
        return "0s" if fr == 0 else "%d/60s" % fr

    root = ET.Element("fcpxml", version="1.10")
    res = ET.SubElement(root, "resources")
    ET.SubElement(res, "format", id="r1", name="FFVideoFormat1080p60", frameDuration="1/60s", width="1920", height="1080", colorSpace="1-1-1 (Rec. 709)")
    assets = {}

    def asset(path, frames, video, audio):
        if path in assets:
            return assets[path]
        aid = "r%d" % (len(assets) + 2)
        a = ET.SubElement(res, "asset", id=aid, name=os.path.basename(path), start="0s", duration=rt(frames),
                          hasVideo="1" if video else "0", hasAudio="1" if audio else "0", format="r1")
        if video:
            a.set("videoSources", "1")
        if audio:
            a.set("audioSources", "1")
            a.set("audioChannels", "2")
            a.set("audioRate", "48000")
        ET.SubElement(a, "media-rep", kind="original-media", src="file:///" + path)
        assets[path] = aid
        return aid

    lib = ET.SubElement(root, "library")
    evt = ET.SubElement(lib, "event", name="Runemoire trailer c13c")
    prj = ET.SubElement(evt, "project", name="runemoire_c13c")
    seq = ET.SubElement(prj, "sequence", format="r1", duration=rt(nf), tcStart="0s", tcFormat="NDF", audioLayout="stereo", audioRate="48k")
    spine = ET.SubElement(seq, "spine")
    gap = ET.SubElement(spine, "gap", name="Base", offset="0s", start="0s", duration=rt(nf))
    for e in edl["video"]:
        aid = asset(e["media"], nf, True, False)
        ET.SubElement(gap, "asset-clip", ref=aid, lane="1", offset=rt(e["timeline_start_frame"]), start=rt(e["media_in_frame"]),
                      duration=rt(e["duration_frames"]), name="%02d %s" % (e["segment"], e["source_take"]))
    for t in edl["texts"]:
        aid = asset(t["media"], t["duration_frames"], True, False)
        ET.SubElement(gap, "asset-clip", ref=aid, lane="2" if t["track"] == "V2" else "3", offset=rt(t["timeline_start_frame"]),
                      start="0s", duration=rt(t["duration_frames"]), name=t["text"])
    r = edl["reference"]
    aid = asset(r["media"], r["duration_frames"], True, True)
    ET.SubElement(gap, "asset-clip", ref=aid, lane="4", offset="0s", start="0s", duration=rt(r["duration_frames"]),
                  name=r["name"], enabled="0")
    for k, s in enumerate(edl["audio_stems"]):
        aid = asset(s["media"], s["duration_frames"], False, True)
        ET.SubElement(gap, "asset-clip", ref=aid, lane=str(-(k + 1)), offset="0s", start="0s", duration=rt(s["duration_frames"]),
                      name=s["name"], audioRole="dialogue" if k == 0 else "effects")
    ET.indent(root)
    with open(os.path.join(OUT, "runemoire_c13c.fcpxml"), "w", encoding="utf-8") as fh:
        fh.write('<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE fcpxml>\n')
        fh.write(ET.tostring(root, encoding="unicode"))


def cmd_check():
    e = json.load(open(os.path.join(OUT, "edl_c13c.json"), encoding="utf-8"))
    inputs = ["-i", e["video"][0]["media"]]
    fc, last = [], "[0:v]"
    for k, t in enumerate(e["texts"]):
        inputs += ["-i", t["media"]]
        fc.append("[%d:v]format=yuva444p10le,tpad=start=%d:color=black@0.0[t%d]" % (k + 1, t["timeline_start_frame"], k))
        fc.append("%s[t%d]overlay=eof_action=pass:format=auto[v%d]" % (last, k, k))
        last = "[v%d]" % k
    base = len(e["texts"]) + 1
    for k, s in enumerate(e["audio_stems"]):
        inputs += ["-i", s["media"]]
    fc.append("%samix=inputs=%d:normalize=0:duration=longest[a]" % ("".join("[%d:a]" % (base + k) for k in range(len(e["audio_stems"]))), len(e["audio_stems"])))
    fc.append("%sformat=yuv420p[vo]" % last)
    out = os.path.join(OUT, "check_render.mp4")
    subprocess.run(["ffmpeg", "-y", "-v", "error"] + inputs + ["-filter_complex", ";".join(fc), "-map", "[vo]", "-map", "[a]",
                    "-frames:v", str(e["master_frames"]), "-c:v", "libx264", "-preset", "medium", "-crf", "14", "-r", "60",
                    "-c:a", "aac", "-b:a", "320k", "-movflags", "+faststart", out], check=True)
    print("[ok]", out)


if __name__ == "__main__":
    {"video": cmd_video, "overlays": cmd_overlays, "audio": cmd_audio, "project": cmd_project, "check": cmd_check}[sys.argv[1]]()
