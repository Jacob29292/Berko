# Tuiles « peintes à la main » pour le navire (bible artistique § 5) : aplats, 2 ou 3 valeurs, coups de pinceau de 2 à
# 6 cm orientés selon la matière, peu de bruit fin. Aucune photo : tout est tracé ici, touche par touche (Pillow).
# Une tuile couvre 1 m × 1 m et se répète sans couture.
#   python outils/blender/peindre_tuiles.py <dossier_sortie>
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sortie = sys.argv[1]
os.makedirs(sortie, exist_ok=True)
T = 512   # px par mètre (bible : 512 px/m pour ce qu'on voit de près)


def hexa(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def nuance(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c)


def touche(d, x, y, long_, larg, angle, couleur):
    """Un coup de pinceau : une ellipse allongée, dessinée aussi de l'autre côté des bords (tuile sans couture)."""
    dx, dy = math.cos(angle) * long_ / 2, math.sin(angle) * long_ / 2
    nx, ny = -math.sin(angle) * larg / 2, math.cos(angle) * larg / 2
    for ox in (-T, 0, T):
        for oy in (-T, 0, T):
            pts = [(x + ox + dx + nx * k, y + oy + dy + ny * k) for k in (-1, 1)]
            pts = [(x + ox - dx, y + oy - dy), pts[0], (x + ox + dx, y + oy + dy), pts[1]]
            d.polygon([pts[0], (x + ox + nx, y + oy + ny), pts[2], (x + ox - nx, y + oy - ny)], fill=couleur)


def peindre(nom, base, clair, sombre, angle, dispersion, n_touches, long_cm, seed, veines=0, taches=0.45):
    random.seed(seed)
    cb, cc, cs = hexa(base), hexa(clair), hexa(sombre)
    im = Image.new("RGB", (T, T), cb)
    # 1. Valeurs larges : quelques grandes taches claires et sombres, très fondues (à 5 m la tuile paraît presque unie).
    fond = Image.new("RGB", (T, T), cb)
    d = ImageDraw.Draw(fond)
    for _ in range(14):
        c = random.choice((cc, cs))
        r = random.uniform(0.12, 0.3) * T
        x, y = random.uniform(0, T), random.uniform(0, T)
        for ox in (-T, 0, T):
            for oy in (-T, 0, T):
                d.ellipse((x + ox - r * 1.8, y + oy - r * 0.7, x + ox + r * 1.8, y + oy + r * 0.7), fill=c)
    fond = fond.filter(ImageFilter.GaussianBlur(T * 0.08))
    im = Image.blend(im, fond, taches)
    # 2. Coups de pinceau : peu nombreux, longs, orientés, fondus à moitié dans le fond (visibles de près seulement).
    touches = im.copy()
    d = ImageDraw.Draw(touches)
    for passe, (n, echelle) in enumerate(((n_touches, 1.0), (n_touches // 3, 0.6))):
        for _ in range(n):
            c = random.choice((cc, cs, cc)) if passe == 0 else cc
            c = nuance(c, random.uniform(0.97, 1.03))
            lg = random.uniform(long_cm[0], long_cm[1]) / 100 * T * echelle
            touche(d, random.uniform(0, T), random.uniform(0, T), lg, lg * random.uniform(0.12, 0.22),
                   angle + random.uniform(-dispersion, dispersion), c)
    touches = touches.filter(ImageFilter.GaussianBlur(1.6))
    im = Image.blend(im, touches, 0.5)
    # 3. Veines du bois : quelques longues lignes ondulées, sombres et douces, dans le sens du fil.
    if veines:
        v = im.copy()
        d = ImageDraw.Draw(v)
        for _ in range(veines):
            y0 = random.uniform(0, T)
            amp, per = random.uniform(2, 6), random.uniform(120, 260)
            pts = [(x, y0 + amp * math.sin(x / per * math.tau)) for x in range(-10, T + 11, 8)]
            for oy in (-T, 0, T):
                d.line([(x, y + oy) for x, y in pts], fill=nuance(cs, 0.9), width=3)
        im = Image.blend(im, v.filter(ImageFilter.GaussianBlur(1.2)), 0.55)
    chemin = os.path.join(sortie, "tuile_%s.png" % nom)
    im.save(chemin)
    print("TUILE", chemin)


# Palette tirée de la bible (§ 3) : chêne usé, bois flotté, peinture de coque verte et blanc cassé, ocre, rouge brique.
peindre("bois", "#8A6A4A", "#A88560", "#6A4E36", 0.0, 0.05, 260, (6, 14), 1, veines=7)
peindre("bois_use", "#A49E94", "#BDB6AA", "#837C72", 0.0, 0.06, 220, (6, 12), 2, veines=5)
peindre("bois_neuf", "#C89B68", "#DDB683", "#A57C4F", 0.0, 0.05, 240, (6, 14), 3, veines=6)
peindre("coque_verte", "#2F5D4A", "#3E7560", "#22463A", 0.0, 0.08, 220, (5, 12), 4, veines=2)
peindre("coque_blanche", "#E8E2D2", "#F4F0E4", "#CFC6B2", 0.0, 0.08, 200, (5, 12), 5, veines=2)
peindre("fond_rouge", "#B8503A", "#D0654A", "#8E3A2C", 0.0, 0.12, 200, (4, 10), 6)
peindre("toile", "#EDE4CF", "#F4ECDA", "#DDD2BB", math.pi / 2, 0.1, 120, (8, 18), 7)   # toile : valeurs proches (répétition invisible)
peindre("metal", "#3A3D40", "#565A5E", "#26282A", 0.6, 0.5, 160, (3, 7), 8)
peindre("ocre", "#E2A23B", "#F0BC5E", "#C0822A", 0.0, 0.3, 180, (4, 9), 9)
peindre("goeland", "#F1EEE6", "#FFFFFF", "#C9C3B8", 0.4, 0.4, 180, (3, 7), 10)
peindre("boiserie", "#C8553D", "#DE6E52", "#9E3E2C", 0.0, 0.08, 200, (4, 10), 13, veines=2)   # encadrements peints rouge brique
peindre("pierre", "#A89C8A", "#BDB19E", "#93887A", 0.0, 0.6, 150, (4, 9), 14, taches=0.08)   # gris-beige chaud, sans taches
peindre("joint", "#5E564C", "#6A6156", "#4E473F", 0.0, 0.5, 80, (3, 6), 17, taches=0.08)
peindre("bois_sol", "#5C4632", "#6E563E", "#4A3827", 0.0, 0.04, 200, (8, 18), 18, veines=8, taches=0.1)
peindre("bois_mur", "#94795A", "#A88C6B", "#7E6549", 0.0, 0.04, 220, (8, 16), 19, veines=7, taches=0.12)
peindre("boiserie_usee", "#96604F", "#A97463", "#7F4E40", 0.0, 0.06, 160, (5, 12), 20, veines=4, taches=0.12)
peindre("boiserie_bleue", "#5E7478", "#75898B", "#465B60", 0.0, 0.06, 160, (5, 12), 20, veines=4, taches=0.12)
peindre("boiserie_verte", "#5F7A5A", "#78926C", "#465E44", 0.0, 0.06, 160, (5, 12), 20, veines=4, taches=0.12)
peindre("boiserie_ocre", "#9C8358", "#B29A70", "#7B6543", 0.0, 0.06, 160, (5, 12), 20, veines=4, taches=0.12)
peindre("ardoise", "#55606C", "#616C78", "#48525D", 0.0, 0.1, 120, (4, 9), 15, taches=0.06)
peindre("brique", "#5A443A", "#684F43", "#49372F", 0.0, 0.5, 120, (3, 7), 22, taches=0.12)
peindre("cendre", "#8F8A82", "#A39E95", "#7A756E", 0.0, 1.5, 160, (2, 5), 23, taches=0.2)
peindre("chaux", "#DDD3BE", "#E8DFCC", "#CFC4AE", 0.3, 0.9, 130, (6, 14), 24, taches=0.1)
peindre("meuble", "#8C5F3A", "#A3734A", "#734B2C", 0.0, 0.05, 220, (8, 16), 25, veines=6, taches=0.1)
peindre("suie", "#2A2622", "#332E29", "#1F1C19", 0.0, 0.6, 60, (4, 9), 21, taches=0.15)
peindre("verre", "#2B3A44", "#33434E", "#25323B", 0.8, 0.2, 0, (6, 12), 16, taches=0.3)      # vitre : sans touches
peindre("ciel", "#9DBAC4", "#B4CCD3", "#86A6B3", 0.8, 0.2, 0, (6, 12), 26, taches=0.3)      # vitre où le ciel se reflète
peindre("dallage", "#5E564C", "#6C6358", "#4F483F", 0.3, 0.9, 130, (6, 14), 27, taches=0.2)
peindre("pierre_claire", "#CFC6B2", "#DED6C4", "#BBB19C", 0.3, 0.9, 130, (6, 14), 28, taches=0.15)
peindre("chaume", "#8E7A52", "#A8945F", "#6E5C3C", math.pi / 2, 0.06, 520, (2, 4), 31, veines=14, taches=0.25)
peindre("chaume_sec", "#A89156", "#C2AC70", "#82703F", math.pi / 2, 0.08, 420, (2, 4), 32, veines=10, taches=0.2)
peindre("bardeau", "#7A6A58", "#93826D", "#5C4F42", 0.0, 0.05, 220, (6, 14), 33, veines=6, taches=0.2)
peindre("flamme", "#FFC860", "#FFE3A0", "#F2A23A", 0.8, 0.3, 20, (10, 20), 34, taches=0.2)
peindre("mousse", "#5F6E3A", "#78864A", "#49562C", 0.4, 1.5, 200, (2, 5), 29, taches=0.3)
peindre("laiton", "#A8823A", "#C79E50", "#7E5F28", 0.6, 0.5, 160, (3, 7), 30)
peindre("cordage", "#7A6248", "#9A7E5E", "#56442F", 0.7, 0.08, 420, (2, 4), 11)       # torons en biais
peindre("bois_mat", "#9C7148", "#BC8F60", "#77522F", math.pi / 2, 0.04, 260, (8, 16), 12, veines=5)   # mâts : fil en long


# corde à trois torons : u = tour complet, v = 1 m le long ; 4 torsades par mètre
import numpy as np  # noqa: E402
yy, xx = np.mgrid[0:T, 0:T] / T
ph = (3 * xx + 12 * yy) % 1.0
b_ = np.sin(np.pi * ph)
fib = np.sin(2 * np.pi * (26 * xx - 40 * yy + 0.6 * np.sin(2 * np.pi * (3 * xx + 2 * yy)))) * 0.5 + 0.5
val = np.clip(b_ ** 0.7, 0, 1)
val = np.where(ph < 0.09, 0.0, val)
fonce, moyen, clair = (np.array(hexa(c), "f4") for c in ("#4A3622", "#8A6B45", "#C3A06C"))
im_ = fonce + (moyen - fonce) * np.clip(val * 1.7, 0, 1)[..., None]
im_ = im_ + (clair - im_) * (np.clip((val - 0.62) / 0.3, 0, 1) * (0.45 + 0.4 * fib))[..., None]
im_ = im_ * (0.93 + 0.07 * fib)[..., None]
Image.fromarray(np.clip(im_, 0, 255).astype("u1")).save(os.path.join(sortie, "tuile_corde_torsadee.png"))


# filet : mailles en losange (6 cm), fils clairs sur fond d'ombre  ; en tas, les vides se lisent comme de l'ombre
yy, xx = np.mgrid[0:T, 0:T] / T
n_ = 16
d1 = np.abs(((xx + yy) * n_ / 2 + 0.06 * np.sin(2 * np.pi * yy * 3)) % 1.0 - 0.5); d2 = np.abs(((xx - yy) * n_ / 2 + 0.06 * np.sin(2 * np.pi * xx * 3)) % 1.0 - 0.5)
fil = np.clip((0.13 - np.minimum(d1, d2)) / 0.05, 0, 1)
noeud = np.clip((0.2 - np.hypot(d1, d2)) / 0.06, 0, 1)
a_, b_, c_ = (np.array(hexa(c), "f4") for c in ("#2E2C22", "#7D7350", "#A89A6C"))
im_ = a_ + (b_ - a_) * fil[..., None]; im_ = im_ + (c_ - im_) * noeud[..., None]
Image.fromarray(np.clip(im_, 0, 255).astype("u1")).save(os.path.join(sortie, "tuile_filet_tas.png"))
# le filet pendu est ajouré : mailles transparentes, couleur du fil partout (pas de liseré sombre)
co_ = b_ + (c_ - b_) * noeud[..., None]
im_ = np.concatenate([co_, (np.maximum(fil, noeud) * 255)[..., None]], axis=2)
Image.fromarray(np.clip(im_, 0, 255).astype("u1"), "RGBA").save(os.path.join(sortie, "tuile_filet.png"))


# Tuiles « style » (passe langage de formes) : grands coups de pinceau fondus, deux valeurs, aucun grain fin.
peindre("style_chaux", "#E8DCC3", "#F0E6CF", "#DCCBAC", 1.2, 0.5, 9, (30, 55), 71, taches=0.6)
peindre("style_pierre", "#9C9086", "#B7AA9A", "#7F7478", 0.5, 1.2, 14, (18, 36), 72, taches=0.55)
peindre("style_pierre_claire", "#C9B99D", "#E2D4B8", "#A8987F", 0.5, 1.2, 12, (18, 36), 73, taches=0.5)
peindre("style_chaume", "#A48A58", "#C9B27E", "#7B6440", 1.5708, 0.1, 46, (25, 55), 74, taches=0.35)
peindre("style_chaume_sec", "#BFA468", "#DCC48C", "#98804E", 1.5708, 0.16, 40, (22, 45), 75, taches=0.35)
peindre("style_bois", "#835B3E", "#A87C55", "#5E3F31", 0.0, 0.06, 18, (30, 60), 76, veines=5, taches=0.35)
peindre("style_boiserie", "#36788C", "#5B9DA6", "#265A73", 0.0, 0.08, 16, (28, 55), 77, veines=4, taches=0.4)
peindre("style_meuble", "#8E5630", "#B27745", "#683B22", 0.0, 0.06, 16, (30, 60), 78, veines=5, taches=0.35)
peindre("style_sol", "#70503A", "#8C684B", "#543A2D", 0.0, 0.06, 16, (30, 60), 79, veines=5, taches=0.35)
peindre("style_bardeau", "#9A7B60", "#BC9C7C", "#735A4C", 0.0, 0.07, 16, (30, 60), 80, veines=5, taches=0.4)
peindre("style_boiserie_ocre", "#B27C34", "#CF9F55", "#8B5C2A", 0.0, 0.08, 16, (28, 55), 81, veines=4, taches=0.4)
peindre("style_brique", "#8E4B38", "#AC6A50", "#6C3A34", 0.4, 0.8, 12, (18, 36), 82, taches=0.5)
peindre("style_ardoise", "#667383", "#8794A0", "#4C5767", 0.0, 0.1, 14, (28, 55), 83, taches=0.45)
peindre("style_boiserie_rouge", "#9A4A36", "#BC6C50", "#743630", 0.0, 0.08, 16, (28, 55), 84, veines=4, taches=0.4)
peindre("style_boiserie_verte", "#55794A", "#7A9A62", "#3C5C42", 0.0, 0.08, 16, (28, 55), 85, veines=4, taches=0.4)
peindre("style_feuille", "#587A3A", "#7C9C4E", "#3D5A30", 0.4, 0.6, 12, (14, 26), 86, taches=0.5)
peindre("style_feuille_claire", "#90A552", "#B3C270", "#6C8640", 0.4, 0.6, 12, (14, 26), 87, taches=0.5)
peindre("style_fleur", "#D2626C", "#EA9492", "#A9485C", 0.4, 0.8, 10, (12, 24), 88, taches=0.4)
peindre("style_fleur_jaune", "#E5B84C", "#F6D987", "#C28F36", 0.4, 0.8, 10, (12, 24), 89, taches=0.4)
peindre("style_terre", "#7B6148", "#957A5C", "#5E4938", 0.3, 1.2, 16, (14, 32), 90, taches=0.55)


# vitre : le ciel du soir qui se reflète (un carreau = une tuile), lueur chaude au pied, deux traînées claires
yy, xx = np.mgrid[0:T, 0:T] / T
A_, B_, C_, D_ = (np.array(hexa(c), "f4") for c in ("#6E88B8", "#B7A9C0", "#F3C08A", "#FBE3B4"))
v_ = yy + 0.05 * np.sin(xx * 5)
im_ = np.where(v_[..., None] < 0.45, A_ + (B_ - A_) * (np.clip(v_ / 0.45, 0, 1))[..., None], B_ + (C_ - B_) * (np.clip((v_ - 0.45) / 0.4, 0, 1))[..., None])
d_ = (xx + yy * 0.8) % 1.0
for c0, l0, k0 in ((0.36, 0.07, 0.75), (0.5, 0.025, 0.55)):
    im_ = im_ + (D_ - im_) * (np.clip((l0 - np.abs(d_ - c0)) / 0.012, 0, 1) * k0 * np.clip((0.85 - yy) * 2, 0, 1))[..., None]
b_ = np.minimum(np.minimum(xx, 1 - xx), np.minimum(yy, 1 - yy))
im_ = im_ * (0.62 + 0.38 * np.clip(b_ / 0.07, 0, 1))[..., None]
Image.fromarray(np.clip(im_, 0, 255).astype("u1")).save(os.path.join(sortie, "tuile_style_vitre.png"))
