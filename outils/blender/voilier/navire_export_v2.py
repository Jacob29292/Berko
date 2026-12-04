# Export du navire peint v2 (glb) : 1re couche d'UV « carreaux » (tuiles à 512 px/m), 2e « lumiere » (lumière peinte
# cuite), couleurs de sommets « teinte » (une par planche). Les pièces cuites sont remises dans leur hiérarchie.
# Les textures (tuiles, lumière, normales) sont copiées à côté pour le shader du jeu (projet/navire/peinture.gd).
#   blender.exe --background <navire_peint_v2.blend> --python outils/blender/voilier/navire_export_v2.py -- <sortie.glb> <dossier_textures_jeu>
import os
import shutil
import sys

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
glb, dossier_jeu = os.path.abspath(args[0]), os.path.abspath(args[1])
os.makedirs(dossier_jeu, exist_ok=True)
sc = bpy.context.scene
PARENTS = {"canot": "pivot_canot"}
for piece in ("voilier_navire_coque", "voilier_navire_ponts", "voilier_navire_cabine", "voilier_navire_figure", "canot"):
    ob = bpy.data.objects[piece]
    par = bpy.data.objects.get(PARENTS.get(piece, "navire"))
    mw = ob.matrix_world.copy()
    ob.parent = par
    ob.matrix_world = mw
for o in sc.objects:
    o.select_set(False)
pile = [bpy.data.objects["navire"]]
n = 0
while pile:
    o = pile.pop()
    if not o.name.endswith("_hd"):
        o.hide_set(False)
        o.select_set(True)
        n += 1
    pile += list(o.children)
reglages = dict(filepath=glb, export_format="GLB", use_selection=True, export_extras=True, export_morph=True,
                export_animations=False, export_texcoords=True)
for cle, val in (("export_vertex_color", "ACTIVE"), ("export_all_vertex_colors", True), ("export_colors", True)):
    try:
        bpy.ops.export_scene.gltf.get_rna_type().properties[cle]
        reglages[cle] = val
    except KeyError:
        pass
bpy.ops.export_scene.gltf(**reglages)
print("EXPORT v2", glb, n, "objets", {k: v for k, v in reglages.items() if k.startswith("export_")})
copies = 0
for im in bpy.data.images:
    src = bpy.path.abspath(im.filepath)
    if src and os.path.exists(src) and (os.path.basename(src).startswith(("tuile_", "navire_"))) and \
            os.path.basename(src).endswith(("_lumiere.png", "_normal.png")) or os.path.basename(src).startswith("tuile_"):
        shutil.copy2(src, os.path.join(dossier_jeu, os.path.basename(src)))
        copies += 1
print("TEXTURES copiées pour le jeu :", copies)
