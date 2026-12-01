import sys
from PIL import Image, ImageFilter, ImageChops
import numpy as np
def mesure(d, nom):
    a = Image.open(f"{d}/{nom}.png").convert("RGB"); b = Image.open(f"{d}/masque-{nom}.png").convert("RGB")
    diff = np.asarray(ImageChops.difference(a, b).convert("L")) > 18
    m = Image.fromarray((diff * 255).astype("uint8")).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
    ero = np.asarray(m.filter(ImageFilter.MinFilter(7))) > 0
    dil = np.asarray(m.filter(ImageFilter.MaxFilter(13))) > 0
    mm = np.asarray(m) > 0
    bord = mm & ~ero
    fond = dil & ~mm
    L = np.asarray(a.convert("L")).astype(float)
    return abs(L[bord].mean() - L[fond].mean()), L[bord].mean(), L[fond].mean()
for d in sys.argv[1:]:
    for nom in ["01-plage", "02-quai", "04-ruines"]:
        c, lb, lf = mesure(d, nom)
        print(d, nom, "contraste bord/fond %.1f (bord %.0f, fond %.0f)" % (c, lb, lf))
