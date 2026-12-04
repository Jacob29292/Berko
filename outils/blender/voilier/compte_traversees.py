# Compte les traversées d'un .blend de navire déjà construit (pour mesurer l'état AVANT une correction) : triangles du
# gréement (mâts, vergues, haubans, enfléchures) qui coupent les voiles, et triangles des voiles qui coupent les mâts.
#   blender.exe --background <fichier.blend> --python outils/blender/voilier/compte_traversees.py -- <sortie.json>
import json
import sys

import bpy
from mathutils.bvhtree import BVHTree

sortie = sys.argv[sys.argv.index("--") + 1]
dg = bpy.context.evaluated_depsgraph_get()


def bvh(o):
    ev = o.evaluated_get(dg)
    me = ev.to_mesh()
    v = [ev.matrix_world @ x.co for x in me.vertices]
    f = [tuple(p.vertices) for p in me.polygons]
    ev.to_mesh_clear()
    return BVHTree.FromPolygons(v, f)


objs = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
voiles = [o for n, o in objs.items() if "voile" in n and not n.endswith("_hd")]
greement = [o for n, o in objs.items() if ("greement" in n or "cordage" in n) and not n.endswith("_hd")]
res = {"fichier": bpy.data.filepath, "paires": {}}
total = 0
for v in voiles:
    bv = bvh(v)
    for g in greement:
        n = len(bv.overlap(bvh(g)))
        res["paires"]["%s x %s" % (v.name, g.name)] = n
        total += n
res["voiles_x_greement"] = total
print("TRAVERSEES voiles x gréement :", total, res["paires"])
json.dump(res, open(sortie, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
