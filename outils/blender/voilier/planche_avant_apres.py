# Planches avant / après, même caméra pour les deux : à gauche <dossier>/<gauche>/<prefixe>_<vue>.png, à droite
# <dossier>/<prefixe>_<vue>.png.
#   python -I outils/blender/voilier/planche_avant_apres.py <dossier_rendus> ancien "ANCIEN : 6,6 m" "NOUVEAU : 9,4 m"
import os
import sys

from PIL import Image, ImageDraw

dossier = sys.argv[1]
gauche = sys.argv[2] if len(sys.argv) > 2 else "ancien"
titre_g = sys.argv[3] if len(sys.argv) > 3 else "AVANT"
titre_d = sys.argv[4] if len(sys.argv) > 4 else "APRÈS"
vues = ["1_profil", "2_trois_quarts_avant", "3_trois_quarts_arriere", "4_dessus", "5_premiere_personne_sur_le_pont",
        "6_premiere_personne_a_la_barre", "7_silhouette"]
for v in vues:
    a = Image.open(os.path.join(dossier, gauche, "formes_%s.png" % v)).convert("RGB")
    b = Image.open(os.path.join(dossier, "formes_%s.png" % v)).convert("RGB")
    w, h = a.size
    p = Image.new("RGB", (w * 2 + 20, h + 70), (30, 30, 34))
    p.paste(a, (0, 70))
    p.paste(b, (w + 20, 70))
    d = ImageDraw.Draw(p)
    d.text((20, 22), titre_g, fill=(235, 235, 235), font_size=34)
    d.text((w + 40, 22), titre_d, fill=(235, 235, 235), font_size=34)
    sortie = os.path.join(dossier, "avant_apres_%s.png" % v)
    p.resize((p.width // 2, p.height // 2), Image.LANCZOS).save(sortie)
    print("PLANCHE", sortie)
