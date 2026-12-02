# Planche de comparaison de taille : le petit voilier (6,6 m), le voilier agrandi (9,4 m) et le nouveau navire à
# 2 ponts, côte à côte en profil, à la même flottaison, chacun avec un mannequin de 1,77 m sur son pont.
#   blender.exe --background --factory-startup --python outils/blender/voilier/navire_taille.py -- <voilier_6_6.glb> <voilier_9_4.glb> <navire.glb> <sortie.png>
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import rendu  # noqa: E402

a6, a9, an, sortie = sys.argv[sys.argv.index("--") + 1:][:4]
rendu.scene_vide()
mats = rendu.materiaux_argile()
BATEAUX = [(a6, -40.0, 0.55, "6_6"), (a9, -26.0, 0.5, "9_4"), (an, 6.0, 2.97, "navire")]   # (fichier, décalage y, pont z)
for f, dy, z_pont, nom in BATEAUX:
    avant = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(f))
    for o in set(bpy.data.objects) - avant:
        if o.parent is None:
            o.location.y += dy
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(mats["bois"])
            o.name = "voilier_" + nom + "_" + o.name
    rendu.mannequin((0.0, dy - 1.0 if nom != "navire" else dy - 3.0, z_pont), math.radians(90), mats, "mannequin_" + nom)
# La ligne de flottaison commune : une bande fine.
me = bpy.data.meshes.new("flottaison")
me.from_pydata([(0.5, -60, -0.03), (0.5, 60, -0.03), (0.5, 60, 0.03), (0.5, -60, 0.03)], [], [(0, 1, 2, 3)])
fl = bpy.data.objects.new("flottaison", me); bpy.context.scene.collection.objects.link(fl)
fl.data.materials.append(mats["metal"])
cam = rendu.camera("profil", (80, -8.0, 9.0), (0, -8.0, 9.0), ortho=82)
sc = bpy.context.scene
sc.camera = cam
sc.render.resolution_x, sc.render.resolution_y = 2400, 1100
sc.render.filepath = os.path.abspath(sortie)
bpy.ops.render.render(write_still=True)
print("RENDU", sortie)
