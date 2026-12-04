# Gros plans du gréement de chaque mât (pour chercher à l'œil les cordes qui traversent les voiles ou flottent).
#   blender.exe --background <navire_asset.blend> --python outils/blender/voilier/navire_gros_plans.py -- <dossier>
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402

import rendu  # noqa: E402
from navire_plan import DUNETTE, MATS, PONT  # noqa: E402

dossier = sys.argv[sys.argv.index("--") + 1]
os.makedirs(dossier, exist_ok=True)
sc = bpy.context.scene
for o in sc.objects:
    if o.name.startswith("mannequin") or (o.parent and o.parent.name.startswith("mannequin")):
        o.hide_render = True
for nom, (y, hm) in MATS.items():
    z0 = DUNETTE if nom == "tapecul" else PONT
    zm = z0 + hm * 0.55
    zt = z0 + hm
    vues = {
        "babord": ((-hm * 1.05, y - 2, zm), (0, y, zm)),
        "tribord": ((hm * 1.05, y + 2, zm), (0, y, zm)),
        "avant_bas": ((2.5, y + hm * 0.6, z0 + 2.0), (0, y, zm + 2)),
        "tete": ((-4.5, y + 4.5, zt + 0.5), (0, y, zt - 2.5)),
        "pied": ((-3.5, y - 4.0, z0 + 2.2), (0, y, z0 + 3.0)),
    }
    # Vue de dessus serrée, à mi-hauteur de la voile : l'écart entre le mât et la toile se mesure à l'œil.
    for o in sc.objects:
        o.hide_render = o.hide_render or o.name.startswith(("Eau",))
    vues["dessus_serre"] = ((0, y, zm + 0.01), (0, y, zm - 1))
    for v, (p, c) in vues.items():
        if v == "dessus_serre":
            cam = rendu.camera("gp_%s_%s" % (nom, v), (0, y, z0 + hm + 3), (0, y, 0), ortho=6.0)
            cam.data.clip_start = z0 + hm + 3 - zm   # coupe à mi-hauteur de la voile
            cam.rotation_euler = (0.0, 0.0, math.radians(90))
        else:
            cam = rendu.camera("gp_%s_%s" % (nom, v), p, c, 35 if v != "tete" else 45)
        sc.camera = cam
        sc.render.filepath = os.path.join(dossier, "%s_%s.png" % (nom, v))
        bpy.ops.render.render(write_still=True)
        print("RENDU", sc.render.filepath)
