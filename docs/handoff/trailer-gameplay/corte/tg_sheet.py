"""Folha de contato com tempo: python tg_sheet.py <take|mp4> t0 t1 passo [colunas] [saida.png]"""
import os, sys
import cv2
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tg_edl as E

src, t0, t1, step = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
cols = int(sys.argv[5]) if len(sys.argv) > 5 else 6
out = sys.argv[6] if len(sys.argv) > 6 else os.path.join(E.OUT, 'review', f'{os.path.basename(src)}_{t0:.1f}_{t1:.1f}.png')
path = src if os.path.exists(src) else E.take_path(src)
cap = cv2.VideoCapture(path)
fps = cap.get(cv2.CAP_PROP_FPS) or 60
tw = 1920 // cols * 1 if cols <= 4 else 384
th = tw * 9 // 16
times = []
t = t0
while t <= t1 + 1e-6:
    times.append(t); t += step
rows = (len(times) + cols - 1) // cols
sheet = Image.new('RGB', (cols * tw, rows * (th + 18)), (0, 0, 0))
d = ImageDraw.Draw(sheet)
for i, t in enumerate(times):
    cap.set(cv2.CAP_PROP_POS_FRAMES, int(round(t * fps)))
    ok, f = cap.read()
    if not ok:
        continue
    im = Image.fromarray(cv2.cvtColor(cv2.resize(f, (tw, th), interpolation=cv2.INTER_AREA), cv2.COLOR_BGR2RGB))
    x, y = (i % cols) * tw, (i // cols) * (th + 18)
    sheet.paste(im, (x, y + 18))
    d.text((x + 4, y + 2), f'{t:.2f}s f{int(round(t * fps))}', fill=(255, 220, 120))
os.makedirs(os.path.dirname(out), exist_ok=True)
sheet.save(out)
print(out)
