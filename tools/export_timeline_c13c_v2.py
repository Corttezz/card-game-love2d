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

import export_timeline_c13c as base

v = base.v
SPEC = base.SPEC
FPS = base.FPS
SR = base.SR
OUT = base.OUT
OLD_MEDIA = base.MEDIA
MEDIA = os.path.join(OUT, "media_v2")
TAKES = os.path.join(MEDIA, "tomadas")
TRANS = os.path.join(MEDIA, "transicoes")
SONS = os.path.join(MEDIA, "sons")
AMB = os.path.join(MEDIA, "ambiente")
PLAN = os.path.join(OUT, "plano_v2.json")
MLT = os.path.join(OUT, "runemoire_c13c_v2.mlt")
FCP = os.path.join(OUT, "runemoire_c13c_v2.fcpxml")
HANDLE = 60
LIMIT_DB = -1.0
fwd = base.fwd


def slug(s):
    return re.sub(r"[^a-z0-9]+", "_", s.lower()).strip("_")


def src_frames(name):
    path = v.src_path(name)
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-count_packets", "-show_entries",
                          "stream=nb_read_packets", "-of", "csv=p=0", path], capture_output=True, text=True).stdout.strip()
    return int(out.split(",")[0])


def handle_step(seg):
    sf = v.src_fps(seg["src"])
    sp = seg.get("speed", 1.0)
    num, den = round(sf * sp * 1000), FPS * 1000
    g = math.gcd(num, den)
    return den // g, num // g


def handles(seg):
    if seg.get("speed", 1.0) < 1.0:
        return 0, 0, 0, 0
    step, src_per_step = handle_step(seg)
    total = src_frames(seg["src"])
    h_out = (HANDLE // step) * step
    hh = min(h_out, (seg["a"] // src_per_step) * step)
    room = max(0, total - seg["b"] - 2)
    ht = min(h_out, (room // src_per_step) * step)
    return hh, hh // step * src_per_step, ht, ht // step * src_per_step


def is_bezel(seg):
    return bool(SPEC.get("bezel")) and "src" in seg and seg.get("bezel", not seg["src"].startswith("brand:"))


def finish(im, seg, tt, lt, n, hits):
    if hits:
        im = v.hit_fx(im, tt, hits)
    fx = seg.get("fx", {})
    W, H = v.W, v.H
    if fx.get("flash_in") and 0 <= lt < fx["flash_in"]:
        f = 1 - lt / fx["flash_in"]
        im = Image.blend(im, Image.new("RGB", (W, H), (255, 246, 226)), f * 0.85)
    if fx.get("shake"):
        a0, a1, amp = fx["shake"]
        if a0 <= lt <= a1:
            im = v.shake(im, tt, amp * (1 - (lt - a0) / max(0.01, a1 - a0)))
    if fx.get("chroma"):
        im = v.chroma(im, fx["chroma"])
    if is_bezel(seg):
        im = v.keep_bezel(im)
    return im


def encoder(path, n_hint=None):
    return subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (v.W, v.H),
                             "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "medium", "-crf", "14", "-g", "15",
                             "-pix_fmt", "yuv420p", "-tune", "animation", path], stdin=subprocess.PIPE)


def trans_frames(d):
    k = 0
    while k / FPS < d:
        k += 1
    return k


def build_plan():
    starts, total, rows, nf = base.plan_frames()
    hits = [v.resolve(h, starts) for h in SPEC.get("hits", [])]
    segs = []
    for r in rows:
        i = r["i"]
        s = SPEC["edl"][i]
        e = {"i": i, "f0": r["f0"], "n": r["n"], "t0": starts[i], "kind": s.get("kind", "clip" if "src" in s else "black")}
        if "src" in s:
            hh, hs, ht, hts = handles(s)
            e.update({"src": s["src"], "a": s["a"], "b": s["b"], "speed": s.get("speed", 1.0), "hh": hh, "hs": hs, "ht": ht, "hts": hts,
                      "source_path": fwd(v.src_path(s["src"])), "source_fps": v.src_fps(s["src"]),
                      "file": os.path.join(TAKES, "T%02d_%s.mp4" % (i, slug(s["src"])))})
        tr = s.get("tr")
        if tr:
            m = trans_frames(tr["d"])
            e["tr"] = {"type": tr["type"], "d": tr["d"], "m": m}
        segs.append(e)
    for k, e in enumerate(segs):
        tr = e.get("tr")
        if not tr:
            continue
        pv = segs[k - 1] if k > 0 else None
        native = (tr["type"] == "dissolve" and pv is not None and pv["kind"] == "clip" and e["kind"] == "clip"
                  and pv["ht"] >= tr["m"] and pv["speed"] >= 1.0)
        tr["native"] = native
        if not native:
            tr["file"] = os.path.join(TRANS, "TR%02d_%s.mp4" % (e["i"], tr["type"]))
    json.dump({"total_frames": nf, "total_s": total, "hits": hits, "segs": segs}, open(PLAN, "w", encoding="utf-8"), indent=1)
    return {"total_frames": nf, "total_s": total, "hits": hits, "segs": segs}


def cmd_takes():
    os.makedirs(TAKES, exist_ok=True)
    os.makedirs(TRANS, exist_ok=True)
    P = build_plan()
    hits = P["hits"]
    only = set(int(x) for x in sys.argv[2:]) if len(sys.argv) > 2 else None
    for e in P["segs"]:
        if only is not None and e["i"] not in only:
            continue
        s = SPEC["edl"][e["i"]]
        if e["kind"] == "clip":
            seg2 = dict(s, a=s["a"] - e["hs"], b=s["b"] + e["hts"])
            n2 = e["hh"] + e["n"] + e["ht"]
            frames = v.clip_frames(seg2)
            enc = encoder(e["file"])
            for k in range(n2):
                im = next(frames)
                lt = (k - e["hh"]) / FPS
                enc.stdin.write(finish(im, s, e["t0"] + lt, lt, e["n"], hits).tobytes())
            enc.stdin.close()
            enc.wait()
            print("[ok] %s %d quadros (folga %d+%d)" % (os.path.basename(e["file"]), n2, e["hh"], e["ht"]), flush=True)
        tr = e.get("tr")
        if tr and not tr["native"]:
            write_baked_transition(P, e, hits)


def write_baked_transition(P, e, hits):
    k = [x["i"] for x in P["segs"]].index(e["i"])
    s = SPEC["edl"][e["i"]]
    tr = e["tr"]
    m = tr["m"] if e["kind"] == "clip" else e["n"]
    m = min(m, e["n"])
    pv = SPEC["edl"][e["i"] - 1] if k > 0 else None
    if pv is not None and "src" in pv:
        spf = v.src_fps(pv["src"]) * pv.get("speed", 1.0)
        tail = v.clip_frames(dict(pv, a=pv["b"], b=pv["b"] + int(tr["d"] * spf) + 2))
    else:
        tail = None
    cur = v.clip_frames(s) if e["kind"] == "clip" else None
    enc = encoder(tr["file"])
    last = Image.new("RGB", (v.W, v.H))
    for j in range(m):
        lt = j / FPS
        tt = e["t0"] + lt
        im = next(cur) if cur is not None else Image.new("RGB", (v.W, v.H))
        if lt < tr["d"]:
            pf = next(tail, last) if tail is not None else last
            last = pf
            im = v.transition(pf, im, lt / tr["d"], tr["type"], tt)
        if e["kind"] == "clip":
            im = finish(im, s, tt, lt, e["n"], hits)
        enc.stdin.write(im.tobytes())
    enc.stdin.close()
    enc.wait()
    tr["m_baked"] = m
    print("[ok] %s %d quadros" % (os.path.basename(tr["file"]), m), flush=True)


def audio_events():
    return json.load(open(os.path.join(OUT, "audio_events.json"), encoding="utf-8"))


def master_lin():
    return audio_events()["stats"]["linear_scale"]


def pitched(path, pitch):
    out = os.path.join(SONS, "%s_p%s.wav" % (slug(os.path.splitext(os.path.basename(path))[0]), ("%.4f" % pitch).replace(".", "_")))
    if not os.path.exists(out):
        clip = v.decode(path)
        idx = np.arange(0, len(clip) - 1, pitch)
        y = np.stack([np.interp(idx, np.arange(len(clip)), clip[:, c]) for c in (0, 1)], 1).astype(np.float32)
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "pcm_f32le", out],
                       input=y.tobytes(), check=True)
    return out


def audio_len_frames(path):
    d = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                             capture_output=True, text=True).stdout.strip())
    return max(1, int(math.floor(d * FPS)))


def full(p):
    return p if os.path.isabs(p) else os.path.join(ROOT, p)


def cmd_audio():
    os.makedirs(SONS, exist_ok=True)
    os.makedirs(AMB, exist_ok=True)
    P = json.load(open(PLAN, encoding="utf-8"))
    nf = P["total_frames"]
    lin_db = 20 * math.log10(master_lin())
    evs = audio_events()["events"]
    clips = {"sfx": [], "design": [], "ambient": [], "music": []}
    amb_by_seg = {}
    for e in evs:
        tr = e["track"]
        if tr.startswith("A3"):
            amb_by_seg.setdefault(e["segment"], []).append(e)
            continue
        if tr.startswith("A1"):
            continue
        key = "sfx" if tr.startswith("A2") else "design"
        pitch = e.get("pitch") or 1.0
        path = full(e["path"]) if abs(pitch - 1) <= 0.005 else pitched(e["path"], pitch)
        start = int(round(e["timeline_s"] * FPS))
        ln = min(audio_len_frames(path), nf - start)
        if ln <= 0:
            continue
        name = os.path.splitext(os.path.basename(e["path"]))[0]
        clips[key].append({"name": name + ("" if abs(pitch - 1) <= 0.005 else " (tom %.2f)" % pitch), "file": fwd(path), "start": start,
                           "in": 0, "len": ln, "gain_db": round(e["gain_db_pre_master"] + lin_db, 2), "code": e.get("code", ""),
                           "segment": e.get("segment")})
    segs = {x["i"]: x for x in P["segs"]}
    for si, L in sorted(amb_by_seg.items()):
        t0 = min(x["timeline_s"] for x in L)
        f0 = int(math.floor(t0 * FPS))
        tb = f0 / FPS
        n = int(SR * (max(x["timeline_s"] for x in L) - tb + 8))
        bus = np.zeros((n, 2), np.float32)
        for x in L:
            v.place(bus, v.decode(x["path"]), x["timeline_s"] - tb, 10 ** (x["gain_db_pre_master"] / 20), x.get("pitch") or 1.0)
        nz = np.nonzero(np.abs(bus).max(1) > 1e-6)[0]
        end = int(nz[-1]) + 1 if len(nz) else 1
        bus = bus[:end]
        sg = segs[si]
        out = os.path.join(AMB, "AMB%02d_%s.wav" % (si, slug(sg.get("src", "x"))))
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "pcm_f32le", out],
                       input=bus.tobytes(), check=True)
        ln = min(int(math.ceil(end / SR * FPS)), nf - f0)
        clips["ambient"].append({"name": "Ambiente tomada %02d %s (%d sons)" % (si, sg.get("src", ""), len(L)), "file": fwd(out),
                                 "start": f0, "in": 0, "len": ln, "gain_db": round(lin_db, 2), "segment": si,
                                 "sounds": [os.path.basename(x["path"]) for x in L]})
    music = [m for m in SPEC["music"]]
    starts, total = v.plan(SPEC["edl"])
    for k, m in enumerate(music):
        t0 = v.resolve(m["t"], starts)
        start = int(round(t0 * FPS))
        path = full(m["path"])
        src_len = audio_len_frames(path)
        fin = int(round(m.get("from", 0) * FPS))
        ln = min(src_len - fin, nf - start)
        env = [(v.resolve(x, starts), y) for x, y in m["env"]]
        keys = []
        for x, y in env:
            fr = int(round((x - t0) * FPS))
            if 0 <= fr < ln:
                keys.append((fr, y + lin_db))
        if not keys or keys[0][0] > 0:
            keys.insert(0, (0, 20 * math.log10(v.env_gain(env, t0)) + lin_db))
        last = ln - 1
        if keys[-1][0] < last:
            keys.append((last, 20 * math.log10(v.env_gain(env, t0 + last / FPS)) + lin_db))
        for pi, (f0, f1) in enumerate(audible_spans(keys, ln)):
            sub = [(f - f0, d) for f, d in keys if f0 <= f <= f1]
            if not sub or sub[0][0] > 0:
                sub.insert(0, (0, level_at(keys, f0)))
            if sub[-1][0] < f1 - f0:
                sub.append((f1 - f0, level_at(keys, f1)))
            clips["music"].append({"name": "Musica %d.%d %s (arquivo em %.1fs)" % (k + 1, pi + 1, os.path.splitext(os.path.basename(m["path"]))[0],
                                                                           (fin + f0) / FPS),
                                   "file": fwd(path), "start": start + f0, "in": fin + f0, "len": f1 - f0 + 1,
                                   "keys": [(f, round(d, 2)) for f, d in sub]})
    json.dump(clips, open(os.path.join(OUT, "audio_clips_v2.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    print("[ok] sfx %d design %d ambiente %d musica %d" % tuple(len(clips[k]) for k in ("sfx", "design", "ambient", "music")))


SILENT_DB = -80


def level_at(keys, f):
    if f <= keys[0][0]:
        return keys[0][1]
    for (fa, da), (fb, db) in zip(keys, keys[1:]):
        if fa <= f <= fb:
            return da + (db - da) * (f - fa) / max(1, fb - fa)
    return keys[-1][1]


def audible_spans(keys, ln):
    spans, cur = [], None
    for f in range(ln):
        on = level_at(keys, f) > SILENT_DB
        if on and cur is None:
            cur = f
        if not on and cur is not None:
            spans.append((cur, f))
            cur = None
    if cur is not None:
        spans.append((cur, ln - 1))
    return spans


def lanes(clips):
    out = []
    for c in sorted(clips, key=lambda c: c["start"]):
        for L in out:
            if L[-1]["start"] + L[-1]["len"] <= c["start"]:
                L.append(c)
                break
        else:
            out.append([c])
    return out


class Doc:
    def __init__(self):
        self.root = ET.Element("mlt", LC_NUMERIC="C", version="7.41.0", title="Runemoire trailer c13c v2", producer="main_bin")
        ET.SubElement(self.root, "profile", description="HD 1080p 60 fps", width=str(v.W), height=str(v.H), progressive="1",
                      sample_aspect_num="1", sample_aspect_den="1", display_aspect_num="16", display_aspect_den="9",
                      frame_rate_num=str(FPS), frame_rate_den="1", colorspace="709")
        bin_ = ET.SubElement(self.root, "playlist", id="main_bin")
        p(bin_, "xml_retain", 1)
        self.n = 0
        self.lengths = {}

    def nid(self, pre):
        self.n += 1
        return "%s%d" % (pre, self.n)

    def media(self, path, caption, length, video=True, audio=False, comment=None):
        pid = self.nid("producer")
        el = ET.SubElement(self.root, "producer", id=pid, **{"in": "0", "out": str(length - 1)})
        p(el, "length", length)
        p(el, "eof", "pause")
        p(el, "resource", path)
        p(el, "mlt_service", "avformat")
        p(el, "seekable", 1)
        p(el, "audio_index", 0 if audio else -1)
        p(el, "video_index", 0 if video else -1)
        if not audio:
            p(el, "astream", -1)
        if not video:
            p(el, "vstream", -1)
        p(el, "shotcut:caption", caption)
        if comment:
            p(el, "shotcut:comment", comment)
        self.lengths[pid] = length
        return pid, el

    def color(self, length, caption="preto"):
        pid = self.nid("producer")
        el = ET.SubElement(self.root, "producer", id=pid, **{"in": "0", "out": str(length - 1)})
        p(el, "length", length)
        p(el, "eof", "pause")
        p(el, "resource", "#ff000000")
        p(el, "aspect_ratio", 1)
        p(el, "mlt_service", "color")
        p(el, "mlt_image_format", "rgba")
        p(el, "shotcut:caption", caption)
        self.lengths[pid] = length
        return pid

    def gain(self, el, db=None, keys=None, span=None):
        f = ET.SubElement(el, "filter", id=self.nid("filter"))
        if span:
            f.set("in", str(span[0]))
            f.set("out", str(span[1]))
        if keys:
            p(f, "level", ";".join("%d=%s" % (fr, fmt(d)) for fr, d in keys))
        else:
            p(f, "level", fmt(db))
        p(f, "mlt_service", "volume")
        p(f, "shotcut:filter", "audioGain")


def fmt(x):
    return ("%.2f" % x).rstrip("0").rstrip(".")


def p(parent, name, value):
    el = ET.SubElement(parent, "property", name=name)
    el.text = str(value)
    return el


def playlist(doc, pid_name, name, items, audio=False, video=False):
    pl = ET.SubElement(doc.root, "playlist", id=pid_name)
    p(pl, "shotcut:name", name)
    if audio:
        p(pl, "shotcut:audio", 1)
    if video:
        p(pl, "shotcut:video", 1)
    pos = 0
    for start, prod, a, b in items:
        if start > pos:
            ET.SubElement(pl, "blank", length=str(start - pos))
        ET.SubElement(pl, "entry", producer=prod, **{"in": str(a), "out": str(b)})
        pos = start + (b - a + 1)
    return pl, pos


def cmd_project():
    P = json.load(open(PLAN, encoding="utf-8"))
    for e in P["segs"]:
        tr = e.get("tr")
        if tr and not tr["native"]:
            tr["m_baked"] = min(tr["m"] if e["kind"] == "clip" else e["n"], e["n"])
    A = json.load(open(os.path.join(OUT, "audio_clips_v2.json"), encoding="utf-8"))
    nf = P["total_frames"]
    doc = Doc()
    black = doc.color(nf, "fundo")
    for el in doc.root.iter("producer"):
        if el.get("id") == black:
            p(el, "set.test_audio", 0)
    bg = ET.SubElement(doc.root, "playlist", id="background")
    ET.SubElement(bg, "entry", producer=black, **{"in": "0", "out": str(nf - 1)})

    v1 = []
    segs = P["segs"]
    take_pid = {}
    for e in segs:
        if e["kind"] == "clip":
            ln = e["hh"] + e["n"] + e["ht"]
            cap = "T%02d %s" % (e["i"], e["src"])
            com = "origem: %s | quadros %d a %d a %.0f qps%s | folga %d antes, %d depois" % (
                e["source_path"], e["a"], e["b"], e["source_fps"], (" | velocidade %.2fx" % e["speed"]) if e["speed"] != 1 else "", e["hh"], e["ht"])
            take_pid[e["i"]] = (fwd(e["file"]), cap, ln, com)
    for k, e in enumerate(segs):
        tr = e.get("tr")
        cut_in = 0
        if tr and tr["native"]:
            pv = segs[k - 1]
            m = tr["m"]
            pa, cap_a, ln_a, com_a = take_pid[pv["i"]]
            pb, cap_b, ln_b, com_b = take_pid[e["i"]]
            ida, _ = doc.media(pa, cap_a, ln_a, comment=com_a)
            idb, _ = doc.media(pb, cap_b, ln_b, comment=com_b)
            tid = doc.nid("tractor")
            t = ET.SubElement(doc.root, "tractor", id=tid, **{"in": "0", "out": str(m - 1)})
            p(t, "shotcut:transition", "lumaMix")
            ET.SubElement(t, "track", producer=ida, **{"in": str(pv["hh"] + pv["n"]), "out": str(pv["hh"] + pv["n"] + m - 1)})
            ET.SubElement(t, "track", producer=idb, **{"in": str(e["hh"]), "out": str(e["hh"] + m - 1)})
            lu = ET.SubElement(t, "transition", id=doc.nid("transition"), out=str(m - 1))
            for kk, vv in (("a_track", 0), ("b_track", 1), ("factory", "loader"), ("mlt_service", "luma"), ("progressive", 1),
                           ("alpha_over", 1), ("fix_background_alpha", 1), ("softness", 0), ("invert", 0), ("reverse", 0)):
                p(lu, kk, vv)
            mx = ET.SubElement(t, "transition", id=doc.nid("transition"), out=str(m - 1))
            for kk, vv in (("a_track", 0), ("b_track", 1), ("start", -1), ("accepts_blanks", 1), ("mlt_service", "mix")):
                p(mx, kk, vv)
            doc.lengths[tid] = m
            v1.append((e["f0"], tid, 0, m - 1, "transicao"))
            cut_in = m
        elif tr:
            mb = tr["m_baked"]
            pid, _ = doc.media(fwd(tr["file"]), "Transicao %s -> T%02d" % (tr["type"], e["i"]), mb,
                               comment="transicao %s de %.2fs gravada na imagem; pode apagar e usar uma transicao do Shotcut" % (tr["type"], tr["d"]))
            v1.append((e["f0"], pid, 0, mb - 1, "transicao"))
            cut_in = mb
        if e["n"] - cut_in <= 0:
            continue
        if e["kind"] == "clip":
            pa, cap, ln, com = take_pid[e["i"]]
            pid, _ = doc.media(pa, cap, ln, comment=com)
            v1.append((e["f0"] + cut_in, pid, e["hh"] + cut_in, e["hh"] + e["n"] - 1, "tomada"))
        else:
            pid = doc.color(e["n"] - cut_in, "preto T%02d" % e["i"])
            v1.append((e["f0"] + cut_in, pid, 0, e["n"] - cut_in - 1, "preto"))

    tex = {"V2": [], "V3": []}
    old = json.load(open(os.path.join(OUT, "edl_c13c.json"), encoding="utf-8"))
    for t in old["texts"]:
        cap = "Texto: %s" % t["text"]
        pid, _ = doc.media(t["media"], cap, t["duration_frames"], comment=t["text"] + ((" / " + t["sub"]) if t.get("sub") else ""))
        tex[t["track"]].append((t["timeline_start_frame"], pid, 0, t["duration_frames"] - 1))

    aud_tracks = []

    def add_audio(label, items, with_keys=False):
        for li, L in enumerate(lanes(items)):
            rows = []
            for c in L:
                pid, el = doc.media(c["file"], c["name"], c["in"] + c["len"] + 1, video=False, audio=True,
                                    comment=", ".join(c.get("sounds", [])) or c.get("code") or None)
                if c.get("keys"):
                    doc.gain(el, keys=c["keys"], span=(c["in"], c["in"] + c["len"] - 1))
                else:
                    doc.gain(el, db=c["gain_db"])
                rows.append((c["start"], pid, c["in"], c["in"] + c["len"] - 1))
            aud_tracks.append(("%s %d" % (label, li + 1), rows))

    add_audio("A1 Musica", A["music"])
    add_audio("A2 Sons do jogo", A["sfx"])
    add_audio("A3 Ambiente", A["ambient"])
    add_audio("A4 Sound design", A["design"])

    tracks = []
    pl, end = playlist(doc, "playlist_v1", "V1 Tomadas", [(s, pid, a, b) for s, pid, a, b, _ in v1], video=True)
    tracks.append(("playlist_v1", "video"))
    pl, _ = playlist(doc, "playlist_v2", "V2 Textos", tex["V2"], video=True)
    tracks.append(("playlist_v2", "video"))
    pl, _ = playlist(doc, "playlist_v3", "V3 Nomes dos chefes", tex["V3"], video=True)
    tracks.append(("playlist_v3", "video"))
    for k, (name, rows) in enumerate(aud_tracks):
        pid = "playlist_a%d" % (k + 1)
        playlist(doc, pid, name, rows, audio=True)
        tracks.append((pid, "audio"))

    tr_el = ET.SubElement(doc.root, "tractor", id="tractor0", title="Runemoire trailer c13c v2", **{"in": "0", "out": str(nf - 1)})
    p(tr_el, "shotcut", 1)
    p(tr_el, "shotcut:projectAudioChannels", 2)
    p(tr_el, "shotcut:projectFolder", 0)
    ET.SubElement(tr_el, "track", producer="background")
    for pid, kind in tracks:
        if kind == "audio":
            ET.SubElement(tr_el, "track", producer=pid, hide="video")
        else:
            ET.SubElement(tr_el, "track", producer=pid)
    for k in range(1, len(tracks) + 1):
        mx = ET.SubElement(tr_el, "transition", id="transition_a%d" % k)
        for kk, vv in (("a_track", 0), ("b_track", k), ("mlt_service", "mix"), ("always_active", 1), ("sum", 1)):
            p(mx, kk, vv)
    for k, (pid, kind) in enumerate(tracks, start=1):
        if kind != "video":
            continue
        q = ET.SubElement(tr_el, "transition", id="transition_v%d" % k)
        for kk, vv in (("a_track", 0), ("b_track", k), ("version", "0.1"), ("mlt_service", "qtblend"), ("threads", 0),
                       ("disable", 0)):
            p(q, kk, vv)
    lim = ET.SubElement(tr_el, "filter", id="filter_limiter")
    for kk, vv in (("mlt_service", "ladspa.1913"), ("0", 0), ("1", LIMIT_DB), ("2", 0.1), ("shotcut:filter", "audioLimiter")):
        p(lim, kk, vv)
    ET.indent(doc.root)
    with open(MLT, "w", encoding="utf-8") as fh:
        fh.write("<?xml version='1.0' encoding='utf-8'?>\n")
        fh.write(ET.tostring(doc.root, encoding="unicode"))
    print("[ok]", MLT, "V1 itens %d, V1 fim %d de %d" % (len(v1), end, nf))
    write_fcpxml(P, v1, tex, aud_tracks, doc)


def write_fcpxml(P, v1, tex, aud_tracks, doc):
    nf = P["total_frames"]
    fr = lambda f: "%d/%ds" % (f, FPS) if f else "0s"
    res_of = {}
    for el in doc.root.iter("producer"):
        props = {x.get("name"): x.text for x in el.findall("property")}
        if props.get("mlt_service") == "avformat":
            res_of[el.get("id")] = (props["resource"], props.get("shotcut:caption"), int(props["length"]), props.get("audio_index") == "0")
    root = ET.Element("fcpxml", version="1.10")
    res = ET.SubElement(root, "resources")
    ET.SubElement(res, "format", id="r0", name="FFVideoFormat1080p60", frameDuration="1/60s", width=str(v.W), height=str(v.H))
    assets = {}

    def asset(pid):
        path, cap, ln, is_audio = res_of[pid]
        if path not in assets:
            aid = "a%d" % (len(assets) + 1)
            a = ET.SubElement(res, "asset", id=aid, name=os.path.basename(path), start="0s", duration=fr(ln),
                              hasVideo="0" if is_audio else "1", hasAudio="1" if is_audio else "0", format="r0")
            ET.SubElement(a, "media-rep", kind="original-media", src="file:///" + path)
            assets[path] = aid
        return assets[path], cap

    lib = ET.SubElement(root, "library")
    ev = ET.SubElement(lib, "event", name="Runemoire c13c v2")
    pr = ET.SubElement(ev, "project", name="Runemoire trailer c13c v2")
    sq = ET.SubElement(pr, "sequence", format="r0", duration=fr(nf), tcStart="0s")
    spine = ET.SubElement(sq, "spine")
    gap = ET.SubElement(spine, "gap", name="base", offset="0s", start="0s", duration=fr(nf))
    lane = 1
    v1rows = []
    for s, pid, a, b, kind in v1:
        if pid.startswith("tractor"):
            t = [x for x in doc.root.iter("tractor") if x.get("id") == pid][0]
            tk = t.findall("track")
            v1rows.append((s, tk[0].get("producer"), int(tk[0].get("in")), int(tk[0].get("out"))))
            continue
        v1rows.append((s, pid, a, b))
    for rows in [v1rows, tex["V2"], tex["V3"]]:
        for s, pid, a, b in rows:
            if pid not in res_of:
                ET.SubElement(gap, "video", name="preto", lane=str(lane), offset=fr(s), start="0s", duration=fr(b - a + 1), ref="")
                continue
            aid, cap = asset(pid)
            ET.SubElement(gap, "asset-clip", ref=aid, name=cap, lane=str(lane), offset=fr(s), start=fr(a), duration=fr(b - a + 1))
        lane += 1
    for k, (name, rows) in enumerate(aud_tracks):
        for s, pid, a, b in rows:
            aid, cap = asset(pid)
            ET.SubElement(gap, "asset-clip", ref=aid, name=cap, lane=str(-(k + 1)), offset=fr(s), start=fr(a), duration=fr(b - a + 1),
                          audioRole="music" if name.startswith("A1") else "effects")
    for el in list(gap):
        if el.tag == "video":
            gap.remove(el)
    ET.indent(root)
    with open(FCP, "w", encoding="utf-8") as fh:
        fh.write('<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE fcpxml>\n')
        fh.write(ET.tostring(root, encoding="unicode"))
    print("[ok]", FCP)


def cmd_plan():
    P = build_plan()
    for e in P["segs"]:
        print(e["i"], e["kind"], e.get("src"), e["f0"], e["n"], "folga", e.get("hh"), e.get("ht"), e.get("tr"))


if __name__ == "__main__":
    {"plan": cmd_plan, "takes": cmd_takes, "audio": cmd_audio, "project": cmd_project}[sys.argv[1]]()
