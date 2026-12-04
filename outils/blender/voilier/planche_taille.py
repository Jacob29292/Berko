# Planche de taille : le rendu en profil des 3 bateaux + un schéma de la cible tirée des références, en hauteurs de
# personnage (h = 1,77 m). Aucun visuel d'un autre jeu : seulement des barres et des chiffres.
#   python -I outils/blender/voilier/planche_taille.py <taille_profil_brut.png> <sortie.png>
import sys

from PIL import Image, ImageDraw

brut, sortie = sys.argv[1], sys.argv[2]
im = Image.open(brut).convert("RGB")
W = im.width
H_SCHEMA = 620
p = Image.new("RGB", (W, im.height + H_SCHEMA + 80), (30, 30, 34))
p.paste(im, (0, 80))
d = ImageDraw.Draw(p)
d.text((30, 22), "Taille, meme mannequin de 1,77 m et meme flottaison : petit voilier 6,6 m - voilier 9,4 m - nouveau navire a 2 ponts 26 m (33,5 m hors tout)",
       fill=(240, 240, 240), font_size=34)
for x, t in ((250, "6,6 m (3,7 h)"), (700, "9,4 m (5,3 h)"), (1700, "Navire 26 m (14,7 h) - 33,5 m hors tout (18,9 h)")):
    d.text((x, 80 + im.height - 120), t, fill=(250, 250, 200), font_size=30)

# Schéma : longueur hors tout en hauteurs de personnage.
y0 = 80 + im.height + 40
d.text((30, y0), "Cible tiree des references (proportions seulement, voir references-echelle.md) - longueur hors tout, en hauteurs de personnage h",
       fill=(240, 240, 240), font_size=30)
echelle = (W - 500) / 26.0   # px par h
x0 = 420


def barre(y, a, b, couleur, texte, plein=True):
    xa, xb = x0 + a * echelle, x0 + b * echelle
    if plein:
        d.rectangle((xa, y, xb, y + 44), fill=couleur)
    else:
        d.rectangle((xa, y, xb, y + 44), outline=couleur, width=5)
    d.text((30, y + 6), texte, fill=(235, 235, 235), font_size=28)
    d.text((xb + 14, y + 6), ("%g h" % b) if a == 0 else ("%g a %g h" % (a, b)), fill=couleur, font_size=28)


lignes = [
    (0, 4.7, (150, 150, 150), "Petit voilier (6,6 m)", True),
    (0, 6.7, (150, 150, 150), "Voilier agrandi (9,4 m)", True),
    (11, 17, (120, 170, 220), "Ref. : plus petit navire", False),
    (18, 23, (230, 170, 80), "Ref. : navire moyen 2 ponts", False),
    (0, 18.9, (110, 200, 140), "NOUVEAU NAVIRE", True),
]
for i, (a, b, c, t, plein) in enumerate(lignes):
    barre(y0 + 60 + i * 95, a, b, c, t, plein)
for k in range(0, 27, 2):   # graduations
    x = x0 + k * echelle
    d.line((x, y0 + 50, x, y0 + 60 + 5 * 95 - 30), fill=(80, 80, 90), width=1)
    d.text((x - 10, y0 + 60 + 5 * 95 - 25), str(k), fill=(160, 160, 170), font_size=22)
p.save(sortie)
print("PLANCHE", sortie)
