import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(os.environ["APPDATA"], "LOVE", "card-game", "fork_ideias")
OUT = os.path.join(ROOT, "tools", "preview_out", "inimigos_luz")
ACTS = {1: "cursed_scarecrow,harvest_reaper", 2: "ram_cultist,storm_griffin", 3: "hellhound,obsidian_sentinel",
        4: "frost_wolf,glacier_knight", 5: "plague_toad,croc_warrior", 6: "dullahan,fallen_angel"}


HOURS = ("30", "70", "100")


def lovec(name, env):
    r = subprocess.run(["lovec", ".", "test_one", name], cwd=ROOT, env=dict(os.environ, CARDGAME_HEADLESS="1", **env), timeout=280,
                       capture_output=True, text=True, errors="replace", check=False)
    return r.returncode, r.stdout[-300:] if r.returncode else ""


def job(j):
    kind, act = j
    if kind == "giro":
        return j, lovec("shot_luz_giro", {})
    env = dict(IDEIA_ACT=str(act), SHOT_TAG=f"L{act}", IDEIA_HOURS="0.82", IDEIA_LUZ_HORAS="0.30,0.70,1.0")
    env["IDEIA_CHEFE" if kind == "chefe" else "IDEIA_INIMIGOS"] = "1" if kind == "chefe" else ACTS[act]
    return j, lovec("shot_fork_ideias", env)


def shot(name):
    return Image.open(os.path.join(SHOTS, name + ".png")).convert("RGB")


def main():
    os.makedirs(OUT, exist_ok=True)
    kinds = [a for a in sys.argv[1:] if not a.isdigit()] or ["ato", "chefe", "giro"]
    acts = [int(a) for a in sys.argv[1:] if a.isdigit()] or list(ACTS)
    jobs = [(k, a) for k in kinds for a in (acts if k != "giro" else [0])]
    with ThreadPoolExecutor(3) as pool:
        for j, (code, tail) in pool.map(job, jobs):
            print(j, "saida", code, tail)
    if "giro" in kinds:
        shot("giro").save(os.path.join(OUT, "GIRO.png"))
    if "chefe" in kinds:
        im = Image.new("RGB", (1604, len(acts) * 454))
        for i, act in enumerate(acts):
            for k, when in enumerate(("antes", "depois")):
                im.paste(shot(f"L{act}_chefe_{when}").crop((410, 330, 1510, 949)).resize((800, 450), Image.LANCZOS), (k * 804, i * 454))
        im.save(os.path.join(OUT, "CHEFES.png"))
    if "ato" in kinds:
        for act in acts:
            ids = ACTS[act].split(",")
            im = Image.new("RGB", (len(HOURS) * 604, len(ids) * 2 * 404))
            for e, eid in enumerate(ids):
                x, y, w, h = map(int, open(os.path.join(SHOTS, f"L{act}_{eid}.txt")).read().split())
                left, top = max(0, x + w // 2 - 300), max(0, y + h // 2 - 200)
                for c, hr in enumerate(HOURS):
                    for k, when in enumerate(("antes", "depois")):
                        im.paste(shot(f"L{act}_{eid}_{hr}_{when}").crop((left, top, left + 600, top + 400)), (c * 604, (e * 2 + k) * 404))
                        ImageDraw.Draw(im).text((c * 604 + 8, (e * 2 + k) * 404 + 6), f"hora {hr} {when}", fill=(255, 255, 255))
            im.save(os.path.join(OUT, f"ATO{act}.png"))
            full = Image.new("RGB", (1924, len(ids) * 544))
            for e, eid in enumerate(ids):
                for k, when in enumerate(("antes", "depois")):
                    full.paste(shot(f"L{act}_{eid}_100_{when}").resize((960, 540), Image.LANCZOS), (k * 964, e * 544))
            full.save(os.path.join(OUT, f"CENA{act}.png"))


main()
