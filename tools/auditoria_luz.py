import glob
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(os.environ["APPDATA"], "LOVE", "card-game", "fork_ideias")
OUT = os.path.join(ROOT, "tools", "preview_out", "fork_ideias")
REF = os.path.join(OUT, "referencia_luz.png")
W, H = 300, 240
COLS = ["poste perto", "poste medio", "poste longe", "descanso", "loja", "evento", "elite", "castelo"]
REFC = {
    "poste perto": (480, 735, 420), "poste longe": (945, 300, 190), "descanso": (430, 455, 330),
    "loja": (1330, 460, 330), "evento": (1330, 460, 330), "castelo": (838, 270, 200),
}


def capture(acts):
    for act in acts:
        env = dict(os.environ, IDEIA_AUDIT="1", IDEIA_ACT=str(act), CENA_V2="1", IDEIA_HOURS="0.82",
                   SHOT_TAG=f"Q{act}", CARDGAME_HEADLESS="1")
        subprocess.run(["lovec", ".", "test_one", "shot_fork_ideias"], cwd=ROOT, env=env, timeout=200,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def crop(im, x, y, w):
    h = w * H / W
    x = min(max(x, w / 2), im.width - w / 2)
    y = min(max(y, h / 2 + 50), im.height - h / 2)
    return im.crop((int(x - w / 2), int(y - h / 2), int(x + w / 2), int(y + h / 2))).resize((W, H), Image.LANCZOS)


def classify(name, height, ground, radius, shot):
    moving = "viagem" in shot or "batalha" in shot
    if name == "poste":
        if height > 230 or ground >= 970:
            return "poste perto", max(230, radius * 1.25)
        if height > 60 and moving:
            return "poste medio", max(230, radius * 1.25)
        return "poste longe", max(230, radius * 1.25)
    for key, col in (("rest", "descanso"), ("shop", "loja"), ("event", "evento"), ("elite", "elite")):
        if key in name:
            return col, 460
    if name == "castelo":
        return "castelo", max(300, radius * 4)
    return None, 0


def best_of(act):
    best = {}
    for txt in glob.glob(os.path.join(SHOTS, f"Q{act}_*.txt")):
        shot = os.path.basename(txt)
        for line in open(txt, encoding="utf-8"):
            q = line.split()
            if len(q) < 5:
                continue
            x, y, g, r = map(float, q[1:5])
            if x < 60 or x > 1860 or y < 90:
                continue
            col, width = classify(q[0], g - y, g, r, shot)
            if not col:
                continue
            score = r
            if "viagem" in shot and not col.startswith("poste"):
                score *= 0.1
            if col == "castelo" and "batalha" in shot:
                score = 0
            if col not in best or score > best[col][0]:
                best[col] = (score, txt[:-4] + ".png", x, y, width)
    return best


def main():
    if "--so-montar" not in sys.argv:
        for old in glob.glob(os.path.join(SHOTS, "Q[1-6]_*")):
            os.remove(old)
        with ThreadPoolExecutor(3) as pool:
            list(pool.map(capture, [(1, 2), (3, 4), (5, 6)]))
    sheet = Image.new("RGB", (W * len(COLS) + 60, (H + 4) * 7 + 20), (20, 20, 24))
    draw = ImageDraw.Draw(sheet)
    ref = Image.open(REF).convert("RGB")
    draw.text((4, 120), "REFERENCIA", fill="yellow")
    for i, col in enumerate(COLS):
        draw.text((64 + i * W, 4), col, fill="white")
        if col in REFC:
            sheet.paste(crop(ref, *REFC[col]), (60 + i * W, 20))
    missing = []
    for act in range(1, 7):
        found = best_of(act)
        draw.text((4, 120 + act * (H + 4)), f"ATO {act}", fill="yellow")
        for i, col in enumerate(COLS):
            if col not in found:
                missing.append(f"ato {act} {col}")
                continue
            _, png, x, y, width = found[col]
            sheet.paste(crop(Image.open(png).convert("RGB"), x, y + width * 0.1, width), (60 + i * W, 20 + act * (H + 4)))
    path = os.path.join(OUT, "auditoria_luz.png")
    sheet.save(path)
    print(path)
    print("faltou: " + (", ".join(missing) or "nada"))


main()
