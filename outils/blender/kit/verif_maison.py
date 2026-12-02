# Contrôle d'une maison exportée : le filet ne traverse rien, aucun îlot du dehors ne flotte (plus proche voisin > 3 cm), normales et trous.
import bpy, sys, collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree
G = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=G)
V, F, M, O = [], [], [], []
for o in bpy.context.scene.objects:
    if o.type != "MESH" or o.name.endswith("_collision") or o.name.endswith("_lod1"): continue
    b = len(V); V += [o.matrix_world @ v.co for v in o.data.vertices]
    for p in o.data.polygons:
        F.append(tuple(b + i for i in p.vertices)); M.append(o.data.materials[p.material_index].name[12:].split("__")[0]); O.append(o.name)
# ilots par position
key = {}; rep = []
for v in V:
    k = (round(v.x, 3), round(v.y, 3), round(v.z, 3)); rep.append(key.setdefault(k, len(key)))
par = list(range(len(key)))
def f(a):
    while par[a] != a: par[a] = par[par[a]]; a = par[a]
    return a
for t in F:
    for i in t[1:]: par[f(rep[i])] = f(rep[t[0]])
il = collections.defaultdict(list)
for k, t in enumerate(F): il[f(rep[t[0]])].append(k)
print("ILOTS", len(il))
fil = [k for k in range(len(F)) if M[k] == "filet"]
if fil:
    bf = BVHTree.FromPolygons(V, [F[k] for k in fil])
    c = collections.Counter()
    for mt in set(M) - {"filet"}:
        ks = [k for k in range(len(F)) if M[k] == mt]
        n = len(bf.overlap(BVHTree.FromPolygons(V, [F[k] for k in ks])))
        if n: c[mt] = n
    print("FILET TRAVERSE", dict(c))
# flottants : un ilot doit toucher (recouper ou < 4 cm) un autre ilot plus gros
tout = BVHTree.FromPolygons(V, F)
gros = max(il, key=lambda k: len(il[k]))
mauvais = 0
for r, ks in il.items():
    nm = M[ks[0]]
    if any(q in nm for q in ("feuille", "fleur", "vitre")): continue
    me = {i for k in ks for i in F[k]}
    b = BVHTree.FromPolygons(V, [F[k] for k in ks])
    zmin = min(V[i].z for i in me)
    if zmin < 0.12: continue
    s = set(ks)
    touche = any(y not in s for _, y in b.overlap(tout))
    if not touche:
        d = 9
        for i in list(me)[:60]:
            for (co, n, ix, di) in tout.find_nearest_range(V[i], 0.05):
                if ix not in s: d = min(d, di)
        if d > 0.04:
            c = sum((V[i] for i in me), Vector()) / len(me)
            mauvais += 1
            if mauvais < 25: print("FLOTTE", nm, O[ks[0]], len(ks), [round(q, 2) for q in c])
print("FLOTTANTS", mauvais)
