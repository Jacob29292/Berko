# Paille du chaume (style_chaume, style_chaume_sec) : brins fins, longs, qui se recouvrent, couleur et relief.
# À lancer APRÈS peindre_tuiles.py et tuiles_relief.py.   python -I tuile_paille.py <dossier tuiles> [<dossier tuiles du jeu>]
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

S = 1024
for nom, fond, tons, g in (("style_chaume", (104, 74, 38), ((201, 156, 82), (222, 182, 104), (183, 136, 68), (160, 122, 66), (236, 202, 126), (150, 128, 72)), 5),
                           ("style_chaume_sec", (140, 102, 46), ((232, 192, 104), (244, 212, 130), (214, 168, 82), (196, 150, 76), (250, 226, 154)), 9)):
    r = random.Random(g)
    im = Image.new("RGB", (S, S), fond); ha = Image.new("L", (S, S), 40)
    d, dh = ImageDraw.Draw(im), ImageDraw.Draw(ha)
    n = 1100
    for k in range(n):
        q = k / n
        x, y, l, w = r.uniform(0, S), r.uniform(0, S), r.uniform(380, 900), r.uniform(8, 19) * (1.15 - 0.35 * q)
        inc = r.gauss(0, 0.035) + (r.choice((-1, 1)) * r.uniform(0.1, 0.22) if r.random() < 0.04 else 0)
        c = r.choice(tons); v = r.uniform(0.72, 0.9) + 0.2 * q
        c = tuple(min(255, int(a * v)) for a in c)
        om = tuple(int(a * 0.55) for a in c); cl = tuple(min(255, int(a * 1.18)) for a in c)
        co = r.uniform(-6, 6)
        P = [(x + inc * l * t + co * math.sin(math.pi * t), y + l * t) for t in (0, .2, .4, .6, .8, 1)]
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                Q = [(a + dx, b + dy) for a, b in P]
                if max(a for a, _ in Q) < -20 or min(a for a, _ in Q) > S + 20 or Q[-1][1] < 0 or Q[0][1] > S:
                    continue
                d.line([(a + 2.5, b) for a, b in Q], fill=om, width=int(w + 2))
                d.line(Q, fill=c, width=max(2, int(w)))
                d.line([(a - w * 0.25, b) for a, b in Q], fill=cl, width=max(1, int(w * 0.3)))
                h = int(60 + 150 * q)
                dh.line([(a + 2, b) for a, b in Q], fill=max(0, h - 60), width=int(w + 2)); dh.line(Q, fill=h, width=max(2, int(w))); dh.line(Q, fill=min(255, h + 30), width=max(1, int(w * 0.4)))
    im = im.resize((512, 512), Image.LANCZOS)
    ar = np.asarray(im).astype(float); ar = ar.mean((0, 1)) + (ar - ar.mean((0, 1))) * 0.6      # contraste calme : la paille se lit sans grésiller
    im = Image.fromarray(np.clip(ar, 0, 255).astype("u1"))
    h = np.asarray(ha.resize((512, 512), Image.LANCZOS)).astype(float) / 255 * 7
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
    nn = np.dstack([-gx * 0.45, gy * 0.45, np.ones_like(h)]); nn /= np.linalg.norm(nn, axis=2, keepdims=True)
    for D in sys.argv[1:]:
        im.save(os.path.join(D, "tuile_%s.png" % nom))
        Image.fromarray(np.clip((nn * .5 + .5) * 255, 0, 255).astype("u1")).save(os.path.join(D, "tuile_%s_n.png" % nom))
    print("PAILLE", nom)
