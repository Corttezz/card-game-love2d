import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(os.environ["APPDATA"], "LOVE", "card-game", "fork_ideias")
OUT = os.path.join(ROOT, "tools", "preview_out", "fork_ideias")
HOURS = "0.62,0.82,1.0"
CW, CH = 512, 288
EXTRA = {"IDEIA_AUDIT": "1", "IDEIA_PASSO": "10", "IDEIA_HOURS": HOURS}
PREFIX = ["S"]


def capture(act):
    env = dict(os.environ, IDEIA_ACT=str(act), CENA_V2="1", SHOT_TAG=f"{PREFIX[0]}{act}",
               CARDGAME_HEADLESS="1", **EXTRA)
    for name in os.listdir(SHOTS):
        if name.startswith(f"{PREFIX[0]}{act}_"):
            os.remove(os.path.join(SHOTS, name))
    r = subprocess.run(["lovec", ".", "test_one", "shot_fork_ideias"], cwd=ROOT, env=env, timeout=280,
                       capture_output=True, text=True, errors="replace", check=False)
    return act, r.returncode


def sheet(name, acts, cols):
    im = Image.new("RGB", (len(cols) * (CW + 4), len(acts) * (CH + 4)), (200, 0, 200))
    d = ImageDraw.Draw(im)
    for r, act in enumerate(acts):
        for c, col in enumerate(cols):
            path = os.path.join(SHOTS, f"{PREFIX[0]}{act}_{col}.png")
            if os.path.exists(path):
                im.paste(Image.open(path).convert("RGB").resize((CW, CH), Image.LANCZOS), (c * (CW + 4), r * (CH + 4)))
            d.text((c * (CW + 4) + 6, r * (CH + 4) + CH - 14), f"ato {act} {col}", fill=(255, 255, 255))
    path = os.path.join(OUT, f"varredura_{name}.png")
    im.save(path)
    print(path)


def main():
    global EXTRA
    stops = "paradas" in sys.argv
    acts = [int(a) for a in sys.argv[1:] if a.isdigit()] or [1, 2, 3, 4, 5, 6]
    if stops:
        EXTRA = {"IDEIA_PARADAS": "1", "IDEIA_HOURS": "0.82"}
        PREFIX[0] = "P"
    with ThreadPoolExecutor(3) as pool:
        for act, code in pool.map(capture, acts):
            print(f"ato {act}: saida {code}")
    if stops:
        sheet("marcos", acts, ["shop_c", "rest_c", "event_c", "mini_boss_a", "mini_boss_c", "mini_boss_d"])
        sheet("troca", acts, ["troca1", "troca2", "troca3", "troca4"])
        return
    sheet("horas", acts, ["hora062", "hora082", "hora100"])
    sheet("paradas", acts, ["evento", "chega1", "chega2", "chega3", "batalha"])
    sheet("viagem", acts, [f"viagem{k}" for k in (3, 5, 7, 9, 12)])


main()
