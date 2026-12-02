# Met côte à côte les deux caméras de chaque image (a_XXXX.png | b_XXXX.png) et écrit l'état en légende.
#   python outils/blender/voilier/assembler_video.py <dossier_images> <dossier_sortie>
import os
import sys

from PIL import Image, ImageDraw, ImageFont

src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
try:
    police = ImageFont.truetype("arial.ttf", 26)
except OSError:
    police = ImageFont.load_default()
n = 0
for f in sorted(x for x in os.listdir(src) if x.startswith("a_") and x.endswith(".png")):
    k = f[2:6]
    a = Image.open(os.path.join(src, f)).convert("RGB")
    b = Image.open(os.path.join(src, "b_%s.png" % k)).convert("RGB")
    im = Image.new("RGB", (a.width + b.width + 6, a.height), "white")
    im.paste(a, (0, 0))
    im.paste(b, (a.width + 6, 0))
    leg = open(os.path.join(src, "etat_%s.txt" % k), encoding="utf-8").read()
    d = ImageDraw.Draw(im)
    w = d.textlength(leg, font=police)
    d.rectangle((14, 14, 34 + w, 54), fill="white")
    d.text((24, 18), leg, fill="black", font=police)
    im.save(os.path.join(dst, "image_%s.png" % k))
    n += 1
print("ASSEMBLÉ", n, "images dans", dst)
