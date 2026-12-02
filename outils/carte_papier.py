# La carte papier déchirée en 4 morceaux (iles-plans.md § 5), dessinée à l'encre : une feuille, quatre morceaux aux bords déchirés.
#   python -I outils/carte_papier.py <enez_hir.gd> <dossier_sortie>
import math
import random
import re
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

src, out = sys.argv[1:3]
W, H = 2048, 1536
r = random.Random(4)
txt = open(src, encoding="utf-8").read()
bloc = txt[txt.index("const COTE := ["):]
bloc = bloc[:bloc.index("]\n")]
COTE = [(float(a), float(b)) for a, b in re.findall(r"Vector2\((-?[\d.]+), (-?[\d.]+)\)", bloc)]
X0, X1, Z0 = -900.0, 960.0, -1060.0
K = W / (X1 - X0)


def m(x, z):
    return ((x - X0) * K, (z - Z0) * K)


def bruit(n, g):
    a = np.random.default_rng(g).random((n * H // W + 2, n)).astype("f4")
    return np.asarray(Image.fromarray((a * 255).astype("u1")).resize((W, H), Image.BICUBIC), dtype="f4") / 255


papier = np.zeros((H, W, 3), "f4")
v = bruit(6, 1) * 0.5 + bruit(40, 2) * 0.3 + bruit(400, 3) * 0.2
for k, (a, b) in enumerate(zip((0xB8, 0x9A, 0x66), (0xE6, 0xD2, 0xA4))):
    papier[..., k] = a + (b - a) * np.clip(0.2 + v * 0.95, 0, 1)
feuille = Image.fromarray(papier.astype("u1"))
encre = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(encre)
lavis = Image.new("L", (W, H), 0)
dl = ImageDraw.Draw(lavis)
F = lambda t: ImageFont.truetype("C:/Windows/Fonts/constani.ttf", t)


def trait(pts, e=4, ferme=False, ton=230):
    pts = list(pts) + ([pts[0]] if ferme else [])
    for (a, b), (c, f) in zip(pts, pts[1:]):
        n = max(2, int(math.hypot(c - a, f - b) / 1.8))
        for i in range(n):
            t = i / n
            x, y = a + (c - a) * t + r.uniform(-0.8, 0.8), b + (f - b) * t + r.uniform(-0.8, 0.8)
            q = e * r.uniform(0.35, 0.65)
            d.ellipse((x - q, y - q, x + q, y + q), fill=int(ton * r.uniform(0.8, 1)))


def ile(pts):
    pp = [m(*p) for p in pts]
    for k in range(5, 0, -1):      # lavis de rivage
        dl.line(pp + [pp[0]], fill=20 + 12 * (5 - k), width=k * 16, joint="curve")
    dl.polygon(pp, fill=0)
    trait(pp, 5, True)
    cx = sum(p[0] for p in pp) / len(pp); cy = sum(p[1] for p in pp) / len(pp)
    for (a, b) in pp:      # hachures de falaise, vers la mer
        n = math.hypot(a - cx, b - cy)
        trait([(a, b), (a + (a - cx) / n * 12, b + (b - cy) / n * 12)], 2, ton=150)


def ovale(cx, cz, rx, rz, g):
    q = random.Random(g)
    return [(cx + rx * (1 + q.uniform(-0.2, 0.14)) * math.cos(t), cz + rz * (1 + q.uniform(-0.2, 0.14)) * math.sin(t)) for t in [math.tau * k / 22 for k in range(22)]]


def mot(x, z, t, taille=40, ton=225):
    a, b = m(x, z)
    d.text((a, b), t, font=F(taille), fill=ton, anchor="mm")


def vague(x, z):
    a, b = m(x, z)
    trait([(a + i * 4, b + 4 * math.sin(i * 0.9)) for i in range(12)], 2, ton=110)


ile(COTE)
mot(0, -8, "Enez Hir", 60)
# Menez (hachures), village, phare, chapelle
a, b = m(-80, -70)
for k in range(14):
    t = math.tau * k / 14
    trait([(a + 10 * math.cos(t), b + 8 * math.sin(t)), (a + 26 * math.cos(t), b + 20 * math.sin(t))], 2, ton=170)
mot(-80, -108, "ar Menez", 26)
a, b = m(-270, -55); trait([(a - 6, b), (a - 4, b - 38), (a + 4, b - 38), (a + 6, b)], 3); trait([(a - 8, b - 40), (a + 8, b - 40)], 4)
a, b = m(245, -55); trait([(a - 18, b), (a - 18, b - 16), (a + 16, b - 16), (a + 16, b), (a - 18, b)], 3); trait([(a - 18, b - 16), (a - 18, b - 36), (a - 8, b - 36), (a - 8, b - 16)], 3); trait([(a - 13, b - 50), (a - 13, b - 38)], 3); trait([(a - 18, b - 46), (a - 8, b - 46)], 3)
for (x, z) in ((10, 62), (42, 64), (8, 108), (46, 104)):
    a, b = m(x, z); trait([(a - 6, b + 4), (a - 6, b - 2), (a, b - 8), (a + 6, b - 2), (a + 6, b + 4), (a - 6, b + 4)], 2)
for k in range(7):
    a, b = m(345 + 12 * k, -40 + 20 * math.sin(k * 2.1)); trait([(a - 5, b - 5), (a + 5, b + 5)], 3); trait([(a + 5, b - 5), (a - 5, b + 5)], 3)
mot(445, 25, "le récif de l'Est", 28)
ile(ovale(700, -250, 110, 75, 3)); mot(700, -232, "Karreg Ruz", 38)
a, b = m(695, -292); trait([(a - 16, b + 12), (a - 16, b - 4), (a, b - 18), (a + 16, b - 4), (a + 16, b + 12)], 5); mot(700, -375, "l'arche", 28)
ile(ovale(-650, -350, 120, 85, 5)); mot(-650, -318, "Enez ar Vrumenn", 29)
for k in range(6):
    a, b = m(-735 + 26 * k, -372 + 5 * k); trait([(a, b), (a, b - 13)], 5)
a, b = m(-605, -395); trait([(a - 7, b), (a, b - 18), (a + 7, b), (a - 7, b)], 3); mot(-560, -452, "le feu", 30)
ile(ovale(50, -915, 70, 60, 8)); mot(60, -1000, "an Draeneg", 34) if False else mot(150, -960, "l'Écueil", 36)
a, b = m(50, -948); trait([(a - 9, b + 16), (a, b - 30), (a + 9, b + 16)], 5)
for s in (-1, 1):
    a, b = m(45 + 15 * s, -825); trait([(a, b), (a, b - 26)], 3)
    for k in range(9):
        x, z = 45 + s * (32 + 11 * k), -826 - 6 * math.sin(k)
        a, b = m(x, z); trait([(a - 4, b - 4), (a + 4, b + 4)], 3); trait([(a + 4, b - 4), (a - 4, b + 4)], 3)
mot(45, -735, "là où le phare ne passe pas", 32)
poses = 0
while poses < 55:
    x, z = r.uniform(X0 + 60, X1 - 120), r.uniform(Z0 + 60, Z0 + H / K - 60)
    a, b = m(x, z)
    if encre.crop((int(a - 70), int(b - 45), int(a + 120), int(b + 45))).getbbox() is None and not (abs(x) < 320 and abs(z) < 210):
        vague(x, z); poses += 1
# rose des vents
a, b = m(-700, 130)
for k in range(8):
    t = math.tau * k / 8; l = 90 if k % 2 == 0 else 48
    trait([(a, b), (a + l * math.sin(t), b - l * math.cos(t))], 3)
d.text((a, b - 112), "N", font=F(44), fill=230, anchor="mm")
d.rectangle((26, 26, W - 26, H - 26), outline=150, width=4); d.rectangle((38, 38, W - 38, H - 38), outline=120, width=2)
rgb = Image.composite(Image.new("RGB", (W, H), "#8FA08C"), feuille, lavis.filter(ImageFilter.GaussianBlur(5)).point(lambda p: int(p * 1.3)))
rgb = Image.composite(Image.new("RGB", (W, H), "#3A2516"), rgb, encre.filter(ImageFilter.GaussianBlur(0.8)))


# déchirures : 4 régions par distance à des germes, bord ondulé par du bruit
X, Y = np.meshgrid(np.arange(W), np.arange(H))
wx = (bruit(18, 21) - 0.5) * 80 + (bruit(120, 22) - 0.5) * 22 + (bruit(500, 25) - 0.5) * 9
wy = (bruit(18, 23) - 0.5) * 80 + (bruit(120, 24) - 0.5) * 22 + (bruit(500, 26) - 0.5) * 9
GS = [[(-250, -60), (0, 60), (210, -40), (0, -120)], [(640, -260), (455, -10), (640, 150)], [(-640, -360), (-560, -60), (-640, 180)], [(60, -930), (60, -520)]]
D = np.stack([np.min([np.hypot(X + wx - m(*g)[0], Y + wy - m(*g)[1]) for g in gs], 0) for gs in GS])
reg = D.argmin(0)
for k in range(4):
    masque = Image.fromarray(np.where(reg == k, 255, 0).astype("u1")).filter(ImageFilter.MedianFilter(7))
    ImageDraw.floodfill(masque, tuple(int(c) for c in m(*GS[k][0])), 128)      # seulement le grand morceau, pas les miettes
    masque = masque.point(lambda p: 255 if p == 128 else 0)
    bord = np.random.default_rng(k).random(2)
    inter = masque.filter(ImageFilter.MinFilter(9))
    fib = ImageChops.subtract(masque, inter).filter(ImageFilter.GaussianBlur(1))      # fibre claire le long de la déchirure
    im = Image.composite(Image.new("RGB", (W, H), "#F3E8CC"), rgb, fib)
    ombre = ImageChops.subtract(inter, inter.filter(ImageFilter.MinFilter(15))).filter(ImageFilter.GaussianBlur(5)).point(lambda p: p // 3)
    im = Image.composite(Image.new("RGB", (W, H), "#6B4C2A"), im, ombre)
    im = Image.composite(im, Image.new("RGB", (W, H), "#E6D2A4"), masque.filter(ImageFilter.MaxFilter(5)))
    im = im.convert("RGBA"); im.putalpha(masque.filter(ImageFilter.GaussianBlur(0.7)))
    im = im.resize((1536, 1152), Image.LANCZOS)
    im.save("%s/carte_morceau_%d.png" % (out, k + 1), optimize=True)
    bb = masque.getbbox(); print("morceau", k + 1, bb)
tout = Image.new("RGB", (W, H), "#2B2018")
for k in range(4):
    i = Image.open("%s/carte_morceau_%d.png" % (out, k + 1)); i = i.resize((W, H)); tout.paste(i, (0, 0), i)
tout.save("%s/carte_entiere_controle.jpg" % out, quality=88)
