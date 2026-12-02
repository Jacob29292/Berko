# Planches avant (blocage) / après (formes) du navire, mêmes caméras : une planche par vue + une planche d'ensemble.
#   python -I outils/blender/voilier/planche_navire.py <dossier_rendus> [prefixe_gauche] [prefixe_droite] [titre_g] [titre_d] [prefixe_sortie]
import os
import sys

from PIL import Image, ImageDraw

d = sys.argv[1]
g = sys.argv[2] if len(sys.argv) > 2 else "blocage"
dr = sys.argv[3] if len(sys.argv) > 3 else "formes"
tg = sys.argv[4] if len(sys.argv) > 4 else "AVANT : blocage gris"
td = sys.argv[5] if len(sys.argv) > 5 else "APRES : formes finales (argile + occlusion)"
sortie = sys.argv[6] if len(sys.argv) > 6 else "avant_apres"
VUES = ["1_profil", "2_trois_quarts_avant", "3_trois_quarts_arriere", "4_dessus", "5_proue",
        "6_premiere_personne_pont_principal", "7_premiere_personne_entrepont", "8_premiere_personne_dunette",
        "9_premiere_personne_cabine"]
for v in VUES:
    a = Image.open(os.path.join(d, "%s_%s.png" % (g, v))).convert("RGB")
    b = Image.open(os.path.join(d, "%s_%s.png" % (dr, v))).convert("RGB")
    w, h = a.size
    p = Image.new("RGB", (w * 2 + 20, h + 70), (30, 30, 34))
    p.paste(a, (0, 70)); p.paste(b, (w + 20, 70))
    dd = ImageDraw.Draw(p)
    dd.text((20, 22), "%s - %s" % (tg, v), fill=(235, 235, 235), font_size=32)
    dd.text((w + 40, 22), td, fill=(235, 235, 235), font_size=32)
    p.resize((p.width // 2, p.height // 2), Image.LANCZOS).save(os.path.join(d, "%s_%s.png" % (sortie, v)))
print("PLANCHES", sortie)
