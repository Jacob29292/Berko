# Audit strict des cordes d'un navire déjà construit, sans aucune exception : chaque morceau de corde (partie détachée
# d'un maillage de cordage) est testé contre les voiles (traversée) et ses deux bouts contre tout le reste (flotte-t-il ?).
#   blender.exe --background <navire.blend> --python outils/blender/voilier/audit_cordes.py -- <sortie.json>
import json
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

CORDES = ("haubans_", "cordages_fixes", "dyn_", "etais_")
SEUIL_BOUT = 0.08   # un bout à plus de 8 cm de toute autre pièce flotte


def monde(o):
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.transform(o.matrix_world)
    ev.to_mesh_clear()
    return bm


def morceaux(bm):
    bm.verts.ensure_lookup_table()
    vu, res = set(), []
    for v in bm.verts:
        if v.index in vu:
            continue
        pile, comp = [v], []
        vu.add(v.index)
        while pile:
            x = pile.pop()
            comp.append(x)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in vu:
                    vu.add(y.index)
                    pile.append(y)
        res.append(comp)
    return res


def auditer():
    """Toutes les cordes visibles, dans l'état courant de la scène."""
    bpy.context.view_layer.update()
    visibles = [o for o in bpy.data.objects if o.type == "MESH" and not o.hide_render and not o.name.startswith(("mannequin", "Eau"))
                and not (o.parent and o.parent.name.startswith("mannequin"))]
    arbres = {}
    for o in visibles:
        bm = monde(o)
        arbres[o.name] = BVHTree.FromBMesh(bm)
        bm.free()
    voiles = [n for n in arbres if n.startswith("voile_")]
    res = {"traversees": [], "flottent": [], "croisements": []}
    # Cordes d'objets différents qui se traversent (écoute dans les enfléchures, drisse dans un hauban…).
    cordes_n = sorted(n for n in arbres if n.startswith(CORDES))
    for i, a in enumerate(cordes_n):
        for b in cordes_n[i + 1:]:
            n = len(arbres[a].overlap(arbres[b]))
            if n:
                res["croisements"].append({"a": a, "b": b, "triangles": n})
    res["total_croisements"] = len(res["croisements"])
    for o in visibles:
        if not o.name.startswith(CORDES):
            continue
        bm = monde(o)
        for i, comp in enumerate(morceaux(bm)):
            pts = [v.co.copy() for v in comp]
            if len(pts) < 6:
                continue
            c = sum(pts, Vector()) / len(pts)
            a = max(pts, key=lambda p: (p - c).length)
            b = max(pts, key=lambda p: (p - a).length)
            if (a - b).length < 0.3:      # petites pièces (nœuds, cabillots) : pas une corde
                continue
            ids = {v.index for v in comp}
            fv = [tuple(v.index for v in f.verts) for f in bm.faces if f.verts[0].index in ids]
            loc = [bm.verts[k].co for k in sorted(ids)]
            remap = {k: j for j, k in enumerate(sorted(ids))}
            arbre = BVHTree.FromPolygons(loc, [tuple(remap[k] for k in f) for f in fv if all(k in ids for k in f)])
            for nv in voiles:
                n = len(arbre.overlap(arbres[nv]))
                if n:
                    res["traversees"].append({"corde": o.name, "morceau": i, "voile": nv, "triangles": n,
                                              "milieu": [round(x, 2) for x in c]})
            bm.verts.ensure_lookup_table()
            allv = [v.co for v in bm.verts]
            fr = [tuple(v.index for v in f.verts) for f in bm.faces if f.verts[0].index not in ids]
            reste = BVHTree.FromPolygons(allv, fr) if fr else None
            for bout in (a, b):
                dmin, qui = 99.0, None
                for n_, t in arbres.items():
                    if n_ == o.name:
                        continue
                    r = t.find_nearest(bout)
                    if r[0] is not None and r[3] < dmin:
                        dmin, qui = r[3], n_
                # le même objet peut porter la pièce où la corde s'attache (autre morceau proche) : on l'accepte
                bm.verts.ensure_lookup_table()
                if reste is not None:
                    d2 = reste.find_nearest(bout)[3]
                    if d2 is not None and d2 < dmin:
                        dmin, qui = d2, o.name + " (autre morceau)"
                if dmin > SEUIL_BOUT:
                    res["flottent"].append({"corde": o.name, "morceau": i, "bout": [round(x, 2) for x in bout],
                                            "distance": round(dmin, 2), "plus_proche": qui})
        bm.free()
    res["total_traversees"] = len(res["traversees"])
    res["total_flottent"] = len(res["flottent"])
    return res


if __name__ == "__main__":
    sortie = sys.argv[sys.argv.index("--") + 1]
    r = auditer()
    print("AUDIT cordes : %d morceaux traversent une voile, %d bouts flottent" % (r["total_traversees"], r["total_flottent"]))
    json.dump(r, open(sortie, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
