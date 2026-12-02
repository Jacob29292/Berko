# Planches avant / après : pour chaque vue, le blocage à gauche et les formes finales à droite.
#   python -I outils/blender/voilier/planche_avant_apres.py <dossier_rendus>
import os
import sys

from PIL import Image, ImageDraw

dossier = sys.argv[1]
vues = ["1_profil", "2_trois_quarts_avant", "3_trois_quarts_arriere", "4_dessus", "5_joueur_sur_le_pont", "6_silhouette"]
for v in vues:
    a = Image.open(os.path.join(dossier, "blocage_%s.png" % v)).convert("RGB")
    b = Image.open(os.path.join(dossier, "formes_%s.png" % v)).convert("RGB")
    w, h = a.size
    p = Image.new("RGB", (w * 2 + 20, h + 60), (30, 30, 34))
    p.paste(a, (0, 60))
    p.paste(b, (w + 20, 60))
    d = ImageDraw.Draw(p)
    d.text((20, 18), "AVANT : blocage gris", fill=(235, 235, 235))
    d.text((w + 40, 18), "APRÈS : formes finales (argile + occlusion)", fill=(235, 235, 235))
    sortie = os.path.join(dossier, "avant_apres_%s.png" % v)
    p.resize((p.width // 2, p.height // 2), Image.LANCZOS).save(sortie)
    print("PLANCHE", sortie)
