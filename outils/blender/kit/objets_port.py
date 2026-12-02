# P3 (polissage.md) : les objets d'usage du port et des maisons. Chaque objet dit un métier : pêche, tonnellerie, ménage, voile.
# Un seul fichier (objets_port.glb), un nœud par objet, une image de lumière commune ; la pose se fait dans iles/objets_port.gd.
#   blender.exe --background --factory-startup --python outils/blender/kit/objets_port.py -- <glb> <rendus> <rapport.json> --peint
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
_s = open(os.path.join(ICI, "kit_modulaire.py"), encoding="utf-8").read()
_s = _s.replace("os.path.abspath(__file__)", "%r" % os.path.join(ICI, "kit_modulaire.py"))
exec(compile(_s[:_s.index("vides = []\nif \"--peint\" in args")], "kit (pièces)", "exec"))
inst = []
_a = _s.index("def arbre(o):"); exec(compile(_s[_a:_s.index("rap = {", _a)], "kit (contrôles)", "exec"))
import numpy as np  # noqa: E402
from mathutils import noise  # noqa: E402

_p = open(os.path.join(ICI, "phare_chapelle.py"), encoding="utf-8").read()
exec(compile(_p[_p.index("def usee("):_p.index("def profil(")], "usee", "exec"))
exec(compile(_p[_p.index("def corde("):_p.index("def port_ponton(")], "cordes", "exec"))
PEINT = "--peint" in args
TEX = os.path.join(ICI, "..", "..", "..", "jeux", "carte-dechiree", "blender", "textures")
COLDEF, rap = {}, {}
_a = _p.index("def exporter("); exec(compile(_p[_a:_p.index("bph.matrix_world = bph_base; dl", _a)], "exporter", "exec"))
if PEINT:
    sys.path.insert(0, ICI)
    import peindre_kit
for n_ in list(pieces):
    bpy.data.objects.remove(pieces.pop(n_), do_unlink=True); bpy.data.objects.remove(cols.pop(n_), do_unlink=True)
R = random.Random(611)
# ---- passe « langage de formes » : même peinture que les maisons (maison_stylee.py), pièces épaissies, arêtes chanfreinées
_m = open(os.path.join(ICI, "maison_stylee.py"), encoding="utf-8").read()
NOM, QUI, D, HM, MO = "objets_port", "objets", 0.0, 0.0, 0.0
exec(compile(_m[_m.index("# ------------------------------------------------------------------------------------------- peinture couleur cuite"):_m.index("_e = open(os.path.join(_ICI")], "peinture stylée", "exec"))
peindre_kit.TUILES["boiserie"] = "style_boiserie_rouge"
peindre_kit.taille_lumiere = lambda n, g: 512
_e = _p[_p.index("def exporter("):_p.index("bph.matrix_world = bph_base; dl")]
_e = _e.replace("    for p in lod.data.polygons:\n        p.use_smooth = False\n", "").replace("    bpy.ops.export_scene.gltf(", "    for o_ in exp:\n        if o_.type == \"MESH\" and not o_.name.endswith(\"_collision\"):\n            adoucir(o_)\n    for x in sc.objects:\n        x.select_set(False)\n    for o in exp:\n        o.hide_viewport = False; o.select_set(True)\n    bpy.ops.export_scene.gltf(")
_e = _e.replace("ia.pixels[:] = atlas.ravel().tolist()", "ia.pixels[:] = atlas.ravel().tolist(); ia.scale(2048, 2048)")
exec(compile(_e, "exporter adouci", "exec"))
_boite, _tube, _fini = C.Maillage.boite, C.Maillage.tube, fini


def boite_g(self, a, b, mat="bois"):
    """Planche mince : épaissie (au plus 3 cm) autour de son milieu ; jamais sous le sol."""
    a, b = list(a), list(b)
    k = min(range(3), key=lambda q: b[q] - a[q])
    e = b[k] - a[k]
    if 0.012 < e < 0.1 and self.nom not in ("obj_vaisselle", "obj_vide", "obj_etagere", "obj_coffre"):
        g = min(0.015, 0.4 * e)
        a[k] = max(a[k] - g, 0.0) if k == 2 and a[k] >= 0 else a[k] - g
        b[k] += g
    _boite(self, tuple(a), tuple(b), mat)


def tube_g(self, pts, r, cotes=8, materiau="bois", **kw):
    """Barres et pieds : moitié plus gros, sauf cordes, flammes et contenants."""
    if not isinstance(r, (list, tuple)) and 0.008 < r < 0.05 and materiau in ("meuble", "bois", "reparation", "metal", "laiton"):
        r *= 1.5
    _tube(self, pts, r, cotes, materiau, **kw)


C.Maillage.boite, C.Maillage.tube = boite_g, tube_g


def fini(m, boites):
    ob = _fini(m, boites)
    if m.nom in ("obj_vaisselle", "obj_tapis"):      # coupes et tissages minces : laissés tels quels
        return ob
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    non = {k for k, mt in enumerate(me.materials) if any(q in mt.name for q in ("cord", "filet", "flamme", "toile", "mousse"))}
    vu, ilots = set(), []
    for f in bm.faces:
        if f in vu:
            continue
        pile, il = [f], []
        vu.add(f)
        while pile:
            g = pile.pop(); il.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in vu:
                        vu.add(h); pile.append(h)
        ilots.append(il)
    # une boîte = six faces séparées ? on soude d'abord chaque îlot
    bm.free()
    bm = bmesh.new(); bm.from_mesh(me)
    for f in bm.faces:
        f.smooth = True
    groupes = {}
    bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts if not any(f.material_index in non for f in v.link_faces)], dist=0.00005)
    bm.verts.ensure_lookup_table(); bm.edges.ensure_lookup_table()
    vu = set()
    for v in list(bm.verts):
        if v in vu:
            continue
        pile, il = [v], []
        vu.add(v)
        while pile:
            w = pile.pop(); il.append(w)
            for e in w.link_edges:
                o = e.other_vert(w)
                if o not in vu:
                    vu.add(o); pile.append(o)
        groupes[len(groupes)] = il
    lots = []
    for il in groupes.values():
        fs = {f for v in il for f in v.link_faces}
        if not fs or any(f.material_index in non for f in fs):
            continue
        dim = sorted(max(v.co[k] for v in il) - min(v.co[k] for v in il) for k in range(3))
        es = [e for e in {e for v in il for e in v.link_edges} if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(62)]
        if es and dim[0] > 0.004:
            lots.append((es, min(0.026, 0.24 * max(dim[0], 0.012))))
    for es, off in lots:
        es = [e for e in es if e.is_valid]
        if es:
            bmesh.ops.bevel(bm, geom=es, offset=off, offset_type="OFFSET", segments=1, profile=0.5, affect="EDGES", clamp_overlap=True, material=-1)
    # rien n'est d'équerre : léger flottement, nul au sol et contre le mur
    mur_ = max(v.co.y for v in bm.verts) < 0.01
    for v in bm.verts:
        p = v.co.copy(); k = 0.014 * min(1.0, max(0.0, p.z) / 0.2)
        g_ = len(ob.name) * 3.7
        if any(f.material_index in non for f in v.link_faces):
            continue
        v.co.x += k * noise.noise(Vector((p.x * 2.2 + g_, p.y * 2.2, p.z * 2.2)))
        if not mur_:
            v.co.y += k * noise.noise(Vector((p.x * 2.2, p.y * 2.2 + g_, p.z * 2.2 + 5)))
    bm.to_mesh(me); bm.free()
    if ob.name in ("obj_couverture", "obj_filet", "obj_tapis", "obj_linge"):
        print("ORIENTATION", ob.name, round(sum(f.normal.z * f.area for f in me.polygons if f.normal.z > 0), 2), round(sum(f.normal.z * f.area for f in me.polygons if f.normal.z < 0), 2))
    return ob


rond = lambda c, r, n=10, z=0.0: [V(c[0] + r * math.cos(math.tau * k / n), c[1] + r * math.sin(math.tau * k / n), z) for k in range(n)]


def drap(m, P, mat, off, boucle=False):
    """Nappe fermée : le dessus P, un dos décalé de « off », les bords (une nappe ouverte se fait retourner)."""
    mi, b, ni, nj = m._m(mat), len(m.v), len(P), len(P[0])
    for l in P:
        for p in l:
            m.v.append(tuple(p))
    for l in P:
        for p in l:
            q = p + off
            m.v.append((q.x, q.y, max(q.z, min(0.0, p.z) if mat in ("filet_tas",) else q.z)))
    n, vu = ni * nj, {}

    def add(l):
        m.f.append(tuple(l)); m.lisse.append(True); m.mat.append(mi)
    for i in range(ni - 1):
        for j in range(nj if boucle else nj - 1):
            j2 = (j + 1) % nj
            l = [b + i * nj + j, b + i * nj + j2, b + (i + 1) * nj + j2, b + (i + 1) * nj + j]
            add(l); add([v + n for v in reversed(l)])
            for e in zip(l, l[1:] + l[:1]):
                vu[e] = 1
    for (x, y) in vu:
        if (y, x) not in vu:
            add([y, x, x + n, y + n])


def tonneau(m, c, r, h, mat="meuble", n=12, ouvert=False, couche=None):
    """Douelles bombées, trois cercles, fond en retrait."""
    T = couche or Matrix.Translation(c)
    pr = [(0.0, 0.76), (0.12, 0.86), (0.32, 0.97), (0.5, 1.0), (0.68, 0.97), (0.88, 0.86), (1.0, 0.76)]
    S = [[T @ p for p in rond((0, 0), r * q, n, h * t)] for (t, q) in pr]
    m.grille(S, mat, lisse=False, boucle_j=True)
    for (t, q, inv) in ((0.04, 0.78, True), (0.95, 0.78, False)):
        l = [T @ p for p in rond((0, 0), r * q, n, h * t)]
        m.poly(list(reversed(l)) if inv else l, "bois" if not (ouvert and not inv) else "suie")
    m.grille([[T @ p for p in rond((0, 0), r * 0.76, n, h)], [T @ p for p in rond((0, 0), r * 0.67, n, h)], [T @ p for p in rond((0, 0), r * 0.67, n, h * 0.94)]], mat, lisse=False, boucle_j=True)
    for (t, q) in ((0.12, 0.87), (0.32, 0.975), (0.68, 0.975), (0.88, 0.87)):
        m.grille([[T @ p for p in rond((0, 0), r * q - 0.03, n, h * t - 0.045)], [T @ p for p in rond((0, 0), r * q + 0.02, n, h * t - 0.036)], [T @ p for p in rond((0, 0), r * q + 0.02, n, h * t + 0.036)], [T @ p for p in rond((0, 0), r * q - 0.03, n, h * t + 0.045)], [T @ p for p in rond((0, 0), r * q - 0.03, n, h * t - 0.045)]], "metal", lisse=False, boucle_j=True)


def barrique():
    m = C.Maillage("obj_barrique"); tonneau(m, (0, 0, 0), 0.36, 0.95)
    return fini(m, [((-0.33, -0.33, 0), (0.33, 0.33, 0.95))])


def barriques_tas():
    """Trois barriques couchées sur un berceau, une quatrième dessus."""
    m = C.Maillage("obj_barriques")
    for (x, z) in ((-0.72, 0.43), (0.0, 0.43), (0.72, 0.43), (-0.36, 1.05)):
        tonneau(m, (0, 0, 0), 0.35, 0.95, couche=Matrix.Translation((x, -0.475, z)) @ Matrix.Rotation(math.radians(-90), 4, "X"))
    for y in (-0.28, 0.28):
        m.boite((-1.15, y - 0.05, 0.0), (1.15, y + 0.05, 0.1), "bois")
        for x in (-1.07, -0.36, 0.36, 1.07):
            m.loft([[V(x - 0.1, y - 0.05, 0.1), V(x + 0.1, y - 0.05, 0.1), V(x + 0.1, y + 0.05, 0.1), V(x - 0.1, y + 0.05, 0.1)], [V(x - 0.02, y - 0.05, 0.22), V(x + 0.02, y - 0.05, 0.22), V(x + 0.02, y + 0.05, 0.22), V(x - 0.02, y + 0.05, 0.22)]], "bois")
    return fini(m, [((-1.15, -0.5, 0), (1.15, 0.5, 0.8)), ((-0.7, -0.5, 0.8), (0.0, 0.5, 1.4))])


def caisse():
    m = C.Maillage("obj_caisse")
    W, D, H_ = 0.8, 0.6, 0.55
    for k in range(3):
        z0, z1 = 0.02 + H_ * k / 3, 0.02 + H_ * (k + 1) / 3 - 0.015
        for (a, b) in (((-W / 2, -D / 2, z0), (W / 2, -D / 2 + 0.025, z1)), ((-W / 2, D / 2 - 0.025, z0), (W / 2, D / 2, z1)), ((-W / 2, -D / 2 + 0.026, z0), (-W / 2 + 0.025, D / 2 - 0.026, z1)), ((W / 2 - 0.025, -D / 2 + 0.026, z0), (W / 2, D / 2 - 0.026, z1))):
            m.boite(a, b, "bois")
    for x in (-W / 2 - 0.02, W / 2 - 0.05):
        for y in (-D / 2 - 0.02, D / 2 - 0.05):
            m.boite((x, y, 0), (x + 0.07, y + 0.07, H_ + 0.04), "meuble")
    for k in range(3):
        y0 = -D / 2 - 0.02 + (D + 0.04) * k / 3
        m.boite((-W / 2 - 0.03, y0 + 0.004, H_ + 0.02), (W / 2 + 0.03, y0 + (D + 0.04) / 3 - 0.004, H_ + 0.05 + R.uniform(0, 0.008)), "bois")
    return fini(m, [((-W / 2, -D / 2, 0), (W / 2, D / 2, H_ + 0.06))])


def casier():
    """Casier à homards : fond de planchettes, trois arceaux, lattes, bouts de filet, cordage lové dessus."""
    m = C.Maillage("obj_casier")
    L = 0.95
    for y in (-0.26, -0.09, 0.09, 0.26):
        m.boite((-L / 2, y - 0.03, 0.0), (L / 2, y + 0.03, 0.03), "bois")
    arc = lambda x, r: [V(x, r * math.cos(math.pi * k / 8), 0.03 + r * 1.15 * math.sin(math.pi * k / 8)) for k in range(9)]
    for x in (-L / 2 + 0.04, 0.0, L / 2 - 0.04):
        m.tube(arc(x, 0.29), 0.018, 5, "meuble")
        m.boite((x - 0.025, -0.3, 0.03), (x + 0.025, 0.3, 0.055), "bois")
    for k in range(1, 8):
        a = math.pi * k / 8
        c = V(0, 0.315 * math.cos(a), 0.03 + 0.315 * 1.15 * math.sin(a))
        n_ = V(0, math.cos(a), math.sin(a)); t_ = V(0, -math.sin(a), math.cos(a))
        m.boite_orientee(c, V(L / 2, 0, 0), t_ * 0.026, n_ * 0.007, "bois")
    for sx in (-1, 1):      # bouts en filet : rayons et goulet
        x = sx * (L / 2 - 0.04)
        for k in range(1, 8):
            m.tube([V(x, 0.28 * math.cos(math.pi * k / 8), 0.03 + 0.32 * math.sin(math.pi * k / 8)), V(x - sx * 0.2, 0.06 * math.cos(math.pi * k / 8), 0.14 + 0.06 * math.sin(math.pi * k / 8))], 0.005, 3, "cordage")
        m.tube([V(x - sx * 0.2, 0.06 * math.cos(math.tau * k / 8), 0.15 + 0.06 * math.sin(math.tau * k / 8)) for k in range(9)], 0.01, 4, "meuble")
    main_courante(m, [V(0.15 * math.cos(k * 0.8) * (1 - 0.01 * k), 0.12 * math.sin(k * 0.8), 0.405 + 0.006 * k) for k in range(18)], 0.016, 0.1, False)
    return fini(m, [((-L / 2, -0.31, 0), (L / 2, 0.31, 0.4))])


def filet():
    """Filet en tas : nappe bosselée, plis, flotteurs de liège au bord, une ralingue qui traîne."""
    m = C.Maillage("obj_filet")
    n, mm = 9, 18
    P = []
    for i in range(n + 1):
        r = 0.95 * i / n
        z = 0.36 * (1 - (i / n) ** 1.6)
        P.append([V((r * (1 + 0.16 * math.sin(3 * a + i) + 0.08 * math.sin(7 * a))) * math.cos(a) * 1.25, (r * (1 + 0.16 * math.sin(3 * a + i))) * math.sin(a), max(0.005, z + 0.06 * math.sin(5 * a + i * 1.3) * (i / n) * (1 if i < n else 0.1))) for a in [math.tau * j / mm for j in range(mm)]])
    drap(m, list(reversed(P)), "filet_tas", V(0, 0, -0.012), True)
    for j in range(0, mm, 2):
        c = P[n - 1][j] + V(0, 0, 0.03)
        a = math.tau * j / mm
        d = V(-math.sin(a), math.cos(a), 0)
        m.tube([c - d * 0.06, c - d * 0.03, c + d * 0.03, c + d * 0.06], [0.03, 0.05, 0.05, 0.03], 6, "boiserie" if j % 4 else "meuble")
    main_courante(m, [P[n][j] + V(0, 0, 0.022) for j in range(0, mm, 1)] + [V(1.7, -0.2, 0.02), V(2.0, 0.1, 0.02), V(1.75, 0.5, 0.02)], 0.02, 0.14, False)
    return fini(m, [((-0.7, -0.5, 0), (0.7, 0.5, 0.25))])


def filet_seche():
    """Filet pendu à sécher entre trois perches, flotteurs en haut, plombs en bas (4 m)."""
    m = C.Maillage("obj_filet_seche")
    for x in (-2.0, 0.0, 2.0):
        m.tube([V(x, 0, 0), V(x + R.uniform(-0.05, 0.05), 0, 1.5), V(x + R.uniform(-0.08, 0.08), 0.02, 2.35)], [0.05, 0.045, 0.035], 7, "bois")
        for s in (-1, 1):
            m.tube([V(x, s * 0.55, 0.0), V(x, s * 0.03, 1.4)], 0.032, 5, "bois")
    hz = lambda u: 2.15 - 0.3 * (abs(math.sin(math.pi * u * 2)))
    P = [[V(-2.0 + 4.0 * i / 24, 0.1 + 0.1 * math.sin(i * 1.3) * (j / 6), hz(i / 24) - (1.65 + 0.2 * math.sin(i * 0.9)) * j / 6) for i in range(25)] for j in range(7)]
    m.grille(P, "filet")
    main_courante(m, [p + V(0, 0, 0.01) for p in P[0][::2]], 0.018, 0.12, False)
    for i in range(1, 24, 2):
        c = P[0][i]
        m.tube([c + V(-0.07, -0.02, 0.02), c + V(-0.03, -0.02, 0.02), c + V(0.03, -0.02, 0.02), c + V(0.07, -0.02, 0.02)], [0.03, 0.05, 0.05, 0.03], 6, "meuble")
    return fini(m, [((-2.1, -0.15, 0), (2.1, 0.25, 2.2))])


def bouees():
    """Bouées peintes pendues en grappe à un piquet."""
    m = C.Maillage("obj_bouees")
    m.tube([V(0, 0, 0), V(0.03, 0, 1.0), V(0, 0.02, 1.75)], [0.07, 0.06, 0.05], 8, "bois")
    for k, (a, z, mat) in enumerate(((0.2, 1.1, "boiserie"), (1.6, 0.95, "chaux"), (2.9, 1.15, "boiserie"), (4.2, 0.9, "chaux"), (5.4, 1.2, "boiserie"))):
        c = V(0.2 * math.cos(a), 0.2 * math.sin(a), z)
        d = V(0.12 * math.cos(a), 0.12 * math.sin(a), -1).normalized()
        m.tube([c, c + d * 0.06, c + d * 0.2, c + d * 0.32, c + d * 0.4], [0.03, 0.09, 0.115, 0.08, 0.03], 9, mat)
        m.tube([c + d * 0.17, c + d * 0.24], 0.121, 9, "chaux" if mat == "boiserie" else "boiserie")
        m.tube([V(0, 0, 1.62), c], 0.01, 4, "cordage")
    main_courante(m, [V(0.09 * math.cos(k * 0.9), 0.09 * math.sin(k * 0.9), 1.3 + 0.012 * k) for k in range(20)], 0.016, 0.1, False)
    return fini(m, [((-0.15, -0.15, 0), (0.15, 0.15, 1.7))])


def barque():
    """Plate de pêche tirée au sec, couchée sur le flanc : bordé à clins, membrures, bancs, avirons."""
    m = C.Maillage("obj_barque")
    L, B, H_ = 4.2, 1.5, 0.62
    T = Matrix.Translation((0, 0, 0.1)) @ Matrix.Rotation(math.radians(13), 4, "X")
    larg = lambda u: B / 2 * (math.sin(math.pi * min(1, max(0, (u + 0.16) / 1.22))) ** 0.6 if u < 0.999 else 0.02)
    ns, nc = 12, 5
    def pt(u, t, s, e=0.0):
        w = larg(u); q = H_ * (1 + 0.45 * (2 * u - 0.9) ** 2 * (1 if u > 0.45 else 0.35))
        y = s * (w * (0.5 + 0.5 * t ** 0.75) if t > 0 else w * 0.42) + s * e
        return T @ V((u - 0.45) * L, y, q * t)
    for s in (-1, 1):
        for c_ in range(nc):
            t0, t1 = c_ / nc, (c_ + 1.12) / nc
            secs = [[pt(k / ns, t0, s, 0.012), pt(k / ns, min(1, t1), s, 0.0), pt(k / ns, min(1, t1), s, -0.022), pt(k / ns, t0, s, -0.01)] for k in range(ns + 1)]
            m.loft(secs if s < 0 else [list(reversed(x)) for x in secs], "boiserie" if c_ >= nc - 1 else "bois")
        m.tube([pt(k / ns, 1.0, s, 0.02) + V(0, 0, 0.01) for k in range(ns + 1)], 0.028, 5, "meuble")
    m.loft([[T @ V((k / ns - 0.45) * L, s * larg(k / ns) * 0.43, z) for (s, z) in ((-1, -0.02), (1, -0.02), (1, 0.03), (-1, 0.03))] for k in range(ns, -1, -1)], "bois")
    m.boite_orientee(T @ V(-0.45 * L, 0, H_ * 0.52), (T.to_3x3() @ V(0.03, 0, 0)), (T.to_3x3() @ V(0, larg(0.0) * 0.98, 0)), (T.to_3x3() @ V(0, 0, H_ * 0.56)), "bois")
    for u in (0.2, 0.45, 0.7):
        w = larg(u) * 0.9
        m.boite_orientee(T @ V((u - 0.45) * L, 0, H_ * 0.62), T.to_3x3() @ V(0.12, 0, 0), T.to_3x3() @ V(0, w, 0), T.to_3x3() @ V(0, 0, 0.022), "meuble")
    for u in (0.1, 0.32, 0.56, 0.8):
        for s in (-1, 1):
            m.tube([pt(u, 0.02, s, -0.03), pt(u, 0.5, s, -0.04), pt(u, 0.97, s, -0.03)], 0.024, 5, "bois")
    for y, a in ((-0.2, 0.02), (0.15, -0.03)):      # avirons
        p0, p1 = T @ V(-1.6, y, H_ * 0.7), T @ V(1.5, y + a * 20, H_ * 0.78)
        m.tube([p0, p1], [0.02, 0.026], 6, "reparation")
        d = (p0 - p1).normalized()
        m.boite_orientee(p0 + d * 0.28, d * 0.3, (T.to_3x3() @ V(0, 0.075, 0)), (T.to_3x3() @ V(0, 0, 0.012)), "reparation")
    m.boite((-0.7, -0.95, 0.0), (-0.5, -0.5, 0.16), "bois"); m.boite((0.9, -0.95, 0.0), (1.1, -0.5, 0.16), "bois")
    return fini(m, [((-1.9, -0.72, 0), (1.9, 0.75, 0.72))])


def linge():
    """Corde à linge entre deux poteaux : deux chemises, un drap, un pantalon, gonflés par le vent (5 m)."""
    m = C.Maillage("obj_linge")
    for x in (-2.5, 2.5):
        m.tube([V(x, 0, 0), V(x, 0, 2.3)], [0.06, 0.045], 7, "bois"); m.boite((x - 0.04, -0.4, 2.15), (x + 0.04, 0.4, 2.22), "bois")
    zc = lambda x: 2.17 - 0.22 * (1 - (x / 2.5) ** 2)
    main_courante(m, [V(x, 0, zc(x)) for x in (-2.5, -1.25, 0, 1.25, 2.5)], 0.012, 0.09, False)
    def piece(x0, x1, h, mat, forme):
        n, q = 8, 7
        P = []
        for j in range(q + 1):
            v = j / q
            P.append([V(x0 + (x1 - x0) * (0.5 + (i / n - 0.5) * forme(v)), 0.02 + 0.34 * v * v + 0.06 * math.sin(i * 1.1 + v * 3) * v, zc((x0 + x1) / 2) - 0.02 - h * v * (1 - 0.1 * v)) for i in range(n + 1)])
        drap(m, P, mat, V(0, 0.012, 0))
        for x in (x0 + 0.06, x1 - 0.06):
            m.boite((x - 0.012, -0.02, zc(x) - 0.05), (x + 0.012, 0.025, zc(x) + 0.05), "reparation")
    piece(-2.1, -1.2, 0.95, "toile", lambda v: 1.0 if v < 0.3 else 0.68)
    piece(-0.9, 0.5, 1.25, "chaux", lambda v: 1.0)
    piece(0.75, 1.35, 1.05, "ardoise", lambda v: 1.0 - 0.1 * v)
    piece(1.5, 2.25, 0.85, "boiserie", lambda v: 1.0 if v < 0.3 else 0.66)
    return fini(m, [((-2.58, -0.08, 0), (-2.42, 0.08, 2.2)), ((2.42, -0.08, 0), (2.58, 0.08, 2.2))])


def lanterne(m, o, e=1.0):
    """Lanterne de marine : socle, quatre montants, vitre, chapeau, anneau. o : sous le socle."""
    m.tube([o, o + V(0, 0, 0.03 * e)], 0.1 * e, 8, "laiton")
    m.tube([o + V(0, 0, 0.03 * e), o + V(0, 0, 0.25 * e)], 0.07 * e, 8, "flamme")
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        m.tube([o + V(0.085 * e * math.cos(a), 0.085 * e * math.sin(a), 0.03 * e), o + V(0.085 * e * math.cos(a), 0.085 * e * math.sin(a), 0.26 * e)], 0.01 * e, 4, "laiton")
    m.tube([o + V(0, 0, 0.25 * e), o + V(0, 0, 0.28 * e), o + V(0, 0, 0.36 * e), o + V(0, 0, 0.4 * e)], [0.12 * e, 0.12 * e, 0.06 * e, 0.03 * e], 8, "laiton")
    m.tube([o + V(0.045 * e * math.cos(math.tau * k / 8), 0, 0.43 * e + 0.045 * e * math.sin(math.tau * k / 8)) for k in range(9)], 0.008 * e, 4, "metal")


def lanterne_poteau():
    m = C.Maillage("obj_lanterne")
    m.boite((-0.14, -0.14, 0), (0.14, 0.14, 0.22), "pierre")
    m.boite((-0.07, -0.07, 0.22), (0.07, 0.07, 2.75), "bois")
    m.boite((-0.06, -0.06, 2.6), (0.62, 0.06, 2.7), "bois"); m.tube([V(0.06, 0, 2.2), V(0.42, 0, 2.6)], 0.035, 5, "bois")
    m.tube([V(0.52, 0, 2.6), V(0.52, 0, 2.5)], 0.01, 4, "metal")
    lanterne(m, V(0.52, 0, 2.06))
    return fini(m, [((-0.14, -0.14, 0), (0.14, 0.14, 2.7))])


def panier():
    m = C.Maillage("obj_panier")
    n = 12
    S = [rond((0, 0), r, n, z) for (r, z) in ((0.22, 0.0), (0.27, 0.12), (0.3, 0.24), (0.31, 0.32))]
    m.grille(S, "chaume_sec", lisse=False, boucle_j=True); m.grille([rond((0, 0), 0.31, n, 0.32), rond((0, 0), 0.27, n, 0.3), rond((0, 0), 0.24, n, 0.2)], "chaume_sec", lisse=False, boucle_j=True)
    m.poly(list(reversed(rond((0, 0), 0.22, n, 0.0))), "chaume_sec")
    m.tube([V(0.31 * math.cos(math.tau * k / n), 0.31 * math.sin(math.tau * k / n), 0.32) for k in range(n + 1)], 0.022, 5, "chaume")
    m.tube([V(0.3 * math.cos(math.pi * k / 8), 0, 0.3 + 0.26 * math.sin(math.pi * k / 8)) for k in range(9)], 0.016, 5, "chaume")
    for k in range(9):      # poissons
        a, r = R.uniform(0, math.tau), R.uniform(0, 0.15)
        c = V(r * math.cos(a), r * math.sin(a), 0.26 + R.uniform(0, 0.06)); b = R.uniform(0, math.tau); d = V(math.cos(b), math.sin(b), R.uniform(-0.2, 0.3)).normalized()
        m.tube([c - d * 0.14, c - d * 0.1, c, c + d * 0.1, c + d * 0.13], [0.03, 0.012, 0.032, 0.022, 0.006], 5, "ciel" if k % 2 else "ardoise")
    return fini(m, [((-0.28, -0.28, 0), (0.28, 0.28, 0.32))])


def seau():
    m = C.Maillage("obj_seau")
    n = 11
    m.grille([rond((0, 0), 0.13, n, 0.0), rond((0, 0), 0.17, n, 0.28)], "meuble", lisse=False, boucle_j=True)
    m.grille([rond((0, 0), 0.17, n, 0.28), rond((0, 0), 0.15, n, 0.28), rond((0, 0), 0.14, n, 0.2)], "meuble", lisse=False, boucle_j=True)
    m.poly(rond((0, 0), 0.14, n, 0.2), "ciel"); m.poly(list(reversed(rond((0, 0), 0.13, n, 0.0))), "meuble")
    for z, r in ((0.06, 0.142), (0.22, 0.167)):
        m.grille([rond((0, 0), r + 0.008, n, z - 0.018), rond((0, 0), r + 0.01, n, z + 0.018)], "metal", lisse=False, boucle_j=True)
    m.tube([V(0.17 * math.cos(math.pi * k / 8), 0.02, 0.27 + 0.2 * math.sin(math.pi * k / 8)) for k in range(9)], 0.012, 4, "cordage")
    return fini(m, [((-0.15, -0.15, 0), (0.15, 0.15, 0.28))])


def cordage_love():
    m = C.Maillage("obj_cordage")
    main_courante(m, [V((0.34 - 0.0035 * (k % 20)) * math.cos(k * math.tau / 14), (0.34 - 0.0035 * (k % 20)) * math.sin(k * math.tau / 14), 0.035 + 0.065 * k / 14) for k in range(57)] + [V(0.55, 0.2, 0.06), V(0.8, 0.5, 0.035), V(1.1, 0.45, 0.035)], 0.034, 0.2, False)
    return fini(m, [((-0.3, -0.3, 0), (0.3, 0.3, 0.28))])


def ancre():
    m = C.Maillage("obj_ancre")
    T = Matrix.Rotation(math.radians(-72), 4, "X")
    f = lambda x, y, z: T @ V(x, y, z) + V(0, 0, 0.1)
    m.tube([f(0, 0, 0.1), f(0, 0, 1.35)], [0.055, 0.04], 7, "metal")
    m.tube([f(0.55 * math.sin(a), 0, 0.55 - 0.45 * math.cos(a)) for a in [math.radians(q) for q in range(-95, 96, 19)]], 0.05, 6, "metal")
    for s in (-1, 1):
        c = f(s * 0.55, 0, 0.6)
        m.loft([[f(s * 0.45, -0.1, 0.56), f(s * 0.68, -0.1, 0.5), f(s * 0.68, 0.1, 0.5), f(s * 0.45, 0.1, 0.56)], [f(s * 0.5, -0.01, 0.82), f(s * 0.54, -0.01, 0.82), f(s * 0.54, 0.01, 0.82), f(s * 0.5, 0.01, 0.82)]], "metal")
    m.boite_orientee(f(0, 0, 1.18), T.to_3x3() @ V(0.0, 0.5, 0), T.to_3x3() @ V(0.06, 0, 0), T.to_3x3() @ V(0, 0, 0.06), "bois")
    m.tube([f(0.09 * math.cos(math.tau * k / 8), 0, 1.44 + 0.09 * math.sin(math.tau * k / 8)) for k in range(9)], 0.022, 5, "metal")
    return fini(m, [((-0.6, 0.0, 0), (0.6, 1.3, 0.4))])


def brouette():
    m = C.Maillage("obj_brouette")
    for s in (-1, 1):
        m.tube([V(-0.95, s * 0.33, 0.5), V(0.75, s * 0.17, 0.26)], 0.032, 6, "bois")
        m.tube([V(-0.3, s * 0.3, 0.42), V(-0.36, s * 0.31, 0.0)], 0.03, 5, "bois")
    m.tube([V(0.75, -0.04, 0.24), V(0.75, 0.04, 0.24)], 0.24, 14, "meuble"); m.tube([V(0.75, -0.05, 0.24), V(0.75, 0.05, 0.24)], 0.05, 8, "metal")
    m.tube([V(0.75, -0.19, 0.24), V(0.75, 0.19, 0.24)], 0.018, 5, "metal")
    for k in range(5):
        y0 = -0.33 + 0.132 * k
        m.loft([[V(-0.55, y0 + 0.004, 0.48), V(-0.55, y0 + 0.128, 0.48), V(-0.55, y0 + 0.128, 0.455), V(-0.55, y0 + 0.004, 0.455)], [V(0.42, y0 * 0.8 + 0.004, 0.35), V(0.42, y0 * 0.8 + 0.1, 0.35), V(0.42, y0 * 0.8 + 0.1, 0.325), V(0.42, y0 * 0.8 + 0.004, 0.325)]], "bois")
    for s in (-1, 1):
        m.loft([[V(-0.55, s * 0.33, 0.48), V(0.42, s * 0.27, 0.35), V(0.46, s * 0.36, 0.64), V(-0.6, s * 0.43, 0.74)], [V(-0.55, s * 0.355, 0.48), V(0.42, s * 0.295, 0.35), V(0.46, s * 0.385, 0.64), V(-0.6, s * 0.455, 0.74)]] if s > 0 else [[V(-0.55, s * 0.355, 0.48), V(0.42, s * 0.295, 0.35), V(0.46, s * 0.385, 0.64), V(-0.6, s * 0.455, 0.74)], [V(-0.55, s * 0.33, 0.48), V(0.42, s * 0.27, 0.35), V(0.46, s * 0.36, 0.64), V(-0.6, s * 0.43, 0.74)]], "bois")
    for k in range(40):      # goémon
        a, r = R.uniform(0, math.tau), R.uniform(0, 0.3)
        p = V(-0.1 + r * math.cos(a) * 1.2, r * math.sin(a) * 0.8, 0.45 + 0.25 * (1 - r / 0.35))
        m.tube([p, p + V(R.uniform(-0.15, 0.15), R.uniform(-0.15, 0.15), 0.06), p + V(R.uniform(-0.3, 0.3), R.uniform(-0.25, 0.25), -0.12)], [0.03, 0.025, 0.006], 3, "mousse")
    return fini(m, [((-0.95, -0.42, 0), (0.95, 0.42, 0.7))])


# ---- dedans
def vaisselle():
    m = C.Maillage("obj_vaisselle")
    for (x, y, r) in ((0, 0, 0.13), (0.1, 0.6, 0.13)):
        m.grille([rond((x, y), 0.05, 10, 0.0), rond((x, y), r, 10, 0.03), rond((x, y), r - 0.015, 10, 0.028), rond((x, y), 0.06, 10, 0.012)], "chaux", boucle_j=True); m.poly(rond((x, y), 0.06, 10, 0.012), "chaux")
    m.grille([rond((0.3, 0.3), 0.07, 10, 0.0), rond((0.3, 0.3), 0.1, 10, 0.12), rond((0.3, 0.3), 0.06, 10, 0.2), rond((0.3, 0.3), 0.07, 10, 0.25)], "brique", boucle_j=True); m.poly(rond((0.3, 0.3), 0.068, 10, 0.245), "suie")
    m.tube([V(0.39, 0.3, 0.18), V(0.46, 0.3, 0.15), V(0.4, 0.3, 0.06)], 0.013, 5, "brique")
    for (x, y) in ((0.22, -0.02), (0.28, 0.62)):
        m.grille([rond((x, y), 0.035, 8, 0.0), rond((x, y), 0.045, 8, 0.1)], "ardoise", boucle_j=True); m.poly(rond((x, y), 0.043, 8, 0.095), "suie")
    m.tube([V(0.1, 0.28, 0.0), V(0.1, 0.28, 0.06)], [0.15, 0.12], 10, "reparation")      # miche
    m.boite((0.02, 0.75, 0.0), (0.24, 0.77, 0.008), "metal")
    return fini(m, [])


def lampe_table():
    m = C.Maillage("obj_lampe"); lanterne(m, V(0, 0, 0), 0.85)
    return fini(m, [])


def couverture():
    """Couverture rapiécée sur le lit clos (2,0 × 0,85 m), oreiller."""
    m = C.Maillage("obj_couverture")
    n = 12
    ys = [(-0.05, -0.13), (-0.035, -0.03), (-0.01, 0.025), (0.2, 0.03), (0.45, 0.03), (0.68, 0.03), (0.86, 0.015)]
    P = [[V(0.78 + 1.27 * i / n, y, z + (0.022 * abs(math.sin(i * 0.9) * math.cos(j * 1.1)) + 0.012 * abs(math.sin(i * 2.3 + j)) if j > 1 else 0.03 * math.sin(i * 1.7) * (j == 0))) for j, (y, z) in enumerate(ys)] for i in range(n + 1)]
    drap(m, P, "boiserie", V(0, 0, -0.012))
    for (i, j, mat) in ((2, 3, "ardoise"), (5, 4, "toile"), (8, 3, "chaume_sec"), (9, 4, "ardoise")):
        c = [P[i][j], P[i + 2][j], P[i + 2][j + 1], P[i][j + 1]]
        m.poly([p + V(0, 0, 0.008) for p in c], mat)
    m.loft([[V(0.12, 0.1 + 0.6 * k / 6, 0.02), V(0.5, 0.1 + 0.6 * k / 6, 0.02), V(0.5, 0.1 + 0.6 * k / 6, 0.06 + 0.1 * math.sin(math.pi * k / 6)), V(0.12, 0.1 + 0.6 * k / 6, 0.06 + 0.1 * math.sin(math.pi * k / 6))] for k in range(6, -1, -1)], "chaux")
    return fini(m, [])


def bottes():
    m = C.Maillage("obj_bottes")
    for (x, a) in ((0, 0.1), (0.2, -0.25)):
        T = Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(a, 4, "Z")
        S = [[T @ V(0.05 * math.cos(math.tau * k / 8) * e, (-0.02 + 0.06 * math.sin(math.tau * k / 8)) * e, z) for k in range(8)] for (e, z) in ((0.95, 0.1), (1.0, 0.2), (1.25, 0.38), (1.2, 0.4), (1.05, 0.36))]
        m.grille(S, "suie", boucle_j=True)
        m.loft([[T @ V(x_, y_, 0.0) for (x_, y_) in ((-0.045, -0.08), (0.045, -0.08), (0.05, 0.12), (0, 0.17), (-0.05, 0.12))], [T @ V(x_ * 0.95, y_ * 0.9, 0.11 - 0.05 * max(0, y_) / 0.17) for (x_, y_) in ((-0.045, -0.08), (0.045, -0.08), (0.05, 0.12), (0, 0.17), (-0.05, 0.12))]], "suie")
    return fini(m, [])


def etagere_garnie():
    """Ce qu'on range sur l'étagère du kit (1,35 × 0,35 m, rayons à 0,14, 0,69, 1,24 et 1,79) : bocaux, livres, pots, longue-vue."""
    m = C.Maillage("obj_etagere")
    for z in (0.142, 0.692, 1.242, 1.792):
        x = 0.14
        while x < 1.22:
            t = R.random()
            if t < 0.35:
                r, h = R.uniform(0.04, 0.07), R.uniform(0.12, 0.24)
                m.tube([V(x + r, 0.17, z), V(x + r, 0.17, z + h * 0.75), V(x + r, 0.17, z + h)], [r, r, r * 0.6], 8, R.choice(("ciel", "brique", "chaux", "ardoise"))); x += 2 * r + 0.03
            elif t < 0.6:
                for _ in range(R.randint(2, 5)):
                    w, h = R.uniform(0.025, 0.05), R.uniform(0.18, 0.27)
                    if x + w > 1.25:
                        break
                    m.boite((x, 0.06, z), (x + w - 0.003, 0.06 + R.uniform(0.15, 0.2), z + h), R.choice(("boiserie", "ardoise", "meuble", "chaume_sec"))); x += w
                x += 0.04
            elif t < 0.72:
                m.tube([V(x, 0.17, z + 0.04), V(x + 0.18, 0.15, z + 0.04), V(x + 0.181, 0.15, z + 0.04), V(x + 0.3, 0.14, z + 0.04)], [0.035, 0.035, 0.028, 0.028], 8, "laiton"); x += 0.34
            else:
                x += R.uniform(0.08, 0.2)
    return fini(m, [])


def atelier():
    """Coin de ramendeur : tabouret, filet en cours pendu au mur, navette, aiguille, pelotes (contre un mur, y = 0)."""
    m = C.Maillage("obj_atelier")
    m.tube([V(0, -0.75, 0.42), V(0, -0.75, 0.47)], 0.19, 12, "meuble")
    for k in range(3):
        a = math.tau * k / 3
        m.tube([V(0.1 * math.cos(a), -0.75 + 0.1 * math.sin(a), 0.42), V(0.19 * math.cos(a), -0.75 + 0.19 * math.sin(a), 0.0)], 0.022, 5, "meuble")
    m.boite((-0.8, -0.05, 1.75), (0.8, -0.005, 1.83), "bois")
    P = [[V(-0.75 + 1.5 * i / 10, -0.06 - 0.25 * (j / 6) ** 2 - 0.03 * math.sin(i * 1.4 + j), 1.74 - 1.5 * j / 6 + 0.1 * math.sin(i * 0.8) * (j / 6)) for i in range(11)] for j in range(7)]
    m.grille(P, "filet")
    for (x, y, q, mat) in ((0.45, -0.55, 0.08, "cordage"), (0.6, -0.45, 0.065, "chaume_sec"), (0.5, -0.35, 0.055, "boiserie")):
        m.tube([V(x, y, 0.0), V(x, y, q * 0.6), V(x, y, q * 1.4), V(x, y, q * 2)], [q * 0.5, q, q, q * 0.5], 8, mat)
    return fini(m, [((-0.2, -0.95, 0), (0.2, -0.55, 0.47))])


def coffre_ouvert():
    """Coffre de marin entrouvert : étoffes, carte roulée."""
    m = C.Maillage("obj_coffre")
    m.boite((0.02, 0.02, 0.0), (0.88, 0.1, 0.029), "meuble"); m.boite((0.02, 0.4, 0.0), (0.88, 0.48, 0.029), "meuble")
    for (a, b) in (((0, 0, 0.03), (0.9, 0.03, 0.42)), ((0, 0.47, 0.03), (0.9, 0.5, 0.42)), ((0, 0.031, 0.03), (0.03, 0.469, 0.42)), ((0.87, 0.031, 0.03), (0.9, 0.469, 0.42)), ((0.03, 0.031, 0.03), (0.87, 0.469, 0.06))):
        m.boite(a, b, "meuble")
    m.boite_orientee(V(0.45, 0.66, 0.6), V(0.46, 0, 0), V(0, 0.09, 0.22), V(0, 0.028, -0.012), "boiserie")
    for x in (0.16, 0.7):
        m.boite((x, -0.012, 0.03), (x + 0.05, 0.0, 0.42), "metal")
    P = [[V(0.05 + 0.8 * i / 8, 0.05 + 0.4 * j / 5, 0.36 + 0.05 * math.sin(i * 1.3 + j) * math.cos(j)) for j in range(6)] for i in range(9)]
    drap(m, P, "toile", V(0, 0, -0.08))
    m.tube([V(0.2, 0.12, 0.44), V(0.85, 0.4, 0.47)], 0.035, 7, "chaume_sec")
    main_courante(m, [V(0.3 + 0.1 * math.cos(k * 0.9), 0.3 + 0.08 * math.sin(k * 0.9), 0.44 + 0.004 * k) for k in range(14)], 0.014, 0.09, False)
    return fini(m, [((0, 0, 0), (0.9, 0.5, 0.5))])


def outils_mur():
    """Outils pendus : gaffe, aviron, hache, scie, filin (contre un mur, y = 0, 2,2 m de large)."""
    m = C.Maillage("obj_outils")
    for z in (1.75, 1.2):
        m.boite((-1.1, -0.03, z), (1.1, -0.004, z + 0.08), "bois")
    m.tube([V(-1.0, -0.07, 1.82), V(1.0, -0.07, 1.82)], 0.02, 6, "reparation"); m.tube([V(1.0, -0.07, 1.82), V(1.14, -0.07, 1.86), V(1.1, -0.07, 1.93)], 0.014, 4, "metal")
    m.tube([V(-0.8, -0.06, 1.6), V(-0.8, -0.06, 0.95)], 0.018, 5, "meuble"); m.loft([[V(-0.82, -0.07, 1.55), V(-0.78, -0.07, 1.55), V(-0.62, -0.065, 1.6), V(-0.62, -0.065, 1.42)], [V(-0.82, -0.05, 1.55), V(-0.78, -0.05, 1.55), V(-0.62, -0.055, 1.6), V(-0.62, -0.055, 1.42)]][::-1], "metal")
    m.loft([[V(-0.3, -0.05, 1.3), V(0.35, -0.05, 1.42), V(0.35, -0.05, 1.5), V(-0.3, -0.05, 1.5)], [V(-0.3, -0.045, 1.3), V(0.35, -0.045, 1.42), V(0.35, -0.045, 1.5), V(-0.3, -0.045, 1.5)]][::-1], "metal"); m.boite((-0.44, -0.065, 1.28), (-0.29, -0.03, 1.5), "meuble")
    main_courante(m, [V(0.75 + 0.15 * math.sin(k * 0.7), -0.06 - 0.002 * k, 1.45 + 0.24 * math.cos(k * 0.7)) for k in range(28)], 0.018, 0.11, False)
    return fini(m, [])


def pots(m, x, y, z, r, h, mat):
    m.tube([V(x, y, z), V(x, y, z + h * 0.15), V(x, y, z + h * 0.6), V(x, y, z + h * 0.85), V(x, y, z + h)], [r * 0.7, r, r * 0.95, r * 0.55, r * 0.65], 9, mat)


def manteau():
    """Sur la tablette de la cheminée (17 cm de profond, 1,9 m) : chandeliers, pot, assiette dressée, petit voilier de bois."""
    m = C.Maillage("obj_manteau")
    for x in (-0.82, 0.8):
        m.tube([V(x, 0, 0), V(x, 0, 0.02), V(x, 0, 0.03), V(x, 0, 0.15), V(x, 0, 0.16)], [0.055, 0.055, 0.015, 0.015, 0.03], 8, "laiton")
        m.tube([V(x, 0, 0.16), V(x, 0, 0.25)], 0.016, 6, "chaux"); m.tube([V(x, 0, 0.251), V(x, 0, 0.27), V(x, 0, 0.3)], [0.006, 0.013, 0.002], 5, "flamme")
    pots(m, -0.45, 0, 0, 0.06, 0.18, "brique"); pots(m, 0.52, 0.01, 0, 0.045, 0.12, "ciel")
    m.tube([V(-0.2, 0.06, 0.12), V(-0.2, 0.045, 0.12)], [0.12, 0.09], 14, "ciel")
    S = []
    for k in range(7):      # coque
        u = k / 6; w = 0.04 * math.sin(math.pi * min(1, u * 0.9 + 0.08)) ** 0.7; x = 0.08 + 0.26 * u
        S.append([V(x, -w, 0.065 + 0.02 * (2 * u - 1) ** 2), V(x, -w * 0.4, 0.02), V(x, w * 0.4, 0.02), V(x, w, 0.065 + 0.02 * (2 * u - 1) ** 2)])
    m.loft([list(reversed(q)) for q in S], "meuble"); m.boite((0.14, -0.03, 0), (0.17, 0.03, 0.02), "bois"); m.boite((0.25, -0.03, 0), (0.28, 0.03, 0.02), "bois")
    for x, h in ((0.17, 0.26), (0.25, 0.22)):
        m.tube([V(x, 0, 0.06), V(x, 0, h)], 0.005, 4, "bois")
        for s_ in (0, 1):
            q = [V(x - 0.04, 0.006, 0.1), V(x + 0.045, 0.006, 0.1), V(x + 0.03, 0.012, h - 0.02), V(x - 0.025, 0.012, h - 0.02)]
            m.poly(q if s_ else [p + V(0, 0.002, 0) for p in reversed(q)], "chaux")
    return fini(m, [])


def pateres():
    """Planche à patères : ciré, vareuse, chapeau, musette (contre un mur, y = 0, 1,1 m)."""
    m = C.Maillage("obj_pateres")
    m.boite((-0.55, -0.03, 1.7), (0.55, -0.004, 1.8), "bois")
    for x in (-0.42, -0.14, 0.14, 0.42):
        m.tube([V(x, -0.03, 1.74), V(x, -0.1, 1.76)], 0.014, 5, "meuble")

    def habit(x, w, h, mat, z1=1.75):
        n = 8; P = []
        for j in range(9):
            v = j / 8
            e = w * (0.35 + 0.65 * min(1, v * 2.2)) * (1 + 0.12 * v)
            P.append([V(x + e * (i / n - 0.5) * 2, -0.035 - 0.075 * math.sin(math.pi * i / n) * (0.7 + 0.3 * v) - 0.014 * math.sin(i * 2.4 + v * 2) * v, z1 - h * v + 0.02 * math.sin(i * 1.3) * v) for i in range(n + 1)])
        drap(m, P, mat, V(0, 0.012, 0))
        for s_ in (-1, 1):      # manches
            m.tube([V(x + s_ * w * 0.75, -0.08, z1 - 0.12), V(x + s_ * w * 0.98, -0.07, z1 - 0.4), V(x + s_ * w * 0.92, -0.06, z1 - 0.66)], [0.055, 0.052, 0.045], 6, mat)
    habit(-0.28, 0.2, 1.0, "chaume_sec"); habit(0.2, 0.17, 0.78, "ardoise")
    c = V(0.42, -0.09, 1.74)
    m.tube([c + V(0, 0.06, 0.0), c + V(0, 0.05, 0), c + V(0, 0.045, 0), c + V(0, -0.03, 0.01), c + V(0, -0.06, 0.02)], [0.17, 0.17, 0.1, 0.095, 0.05], 12, "meuble")
    return fini(m, [])


def casseroles():
    """Rail de cuisine : poêles, louche, écumoire, tresse d'ail (contre un mur, y = 0, 1,2 m)."""
    m = C.Maillage("obj_casseroles")
    m.boite((-0.6, -0.025, 1.8), (0.6, -0.004, 1.87), "bois")
    for x, r, mat in ((-0.45, 0.13, "suie"), (-0.14, 0.11, "laiton"), (0.12, 0.085, "laiton")):
        m.tube([V(x, -0.04, 1.82), V(x, -0.035, 1.6)], [0.008, 0.014], 5, "metal")
        c = V(x, 0, 1.6 - r)
        m.tube([c + V(0, -0.012, 0), c + V(0, -0.02, 0), c + V(0, -0.07, 0)], [r, r, r * 0.86], 14, mat)
    for x in (0.3, 0.4):
        m.tube([V(x, -0.035, 1.82), V(x, -0.035, 1.48)], 0.007, 4, "metal"); m.tube([V(x, -0.06, 1.46), V(x, -0.04, 1.42), V(x, -0.035, 1.4)], [0.045, 0.045, 0.02], 8, "metal")
    for k in range(9):
        a = k * 2.3
        c = V(0.53 + 0.035 * math.cos(a), -0.06 + 0.025 * math.sin(a), 1.75 - 0.045 * k)
        m.tube([c + V(0, 0, 0.035), c, c + V(0, 0, -0.03)], [0.01, 0.034, 0.012], 6, "chaux")
    m.tube([V(0.53, -0.06, 1.82), V(0.53, -0.06, 1.36)], 0.012, 4, "chaume_sec")
    return fini(m, [])


def poissons():
    """Poissons fendus mis à sécher sur une corde (contre un mur, y = 0, 1,8 m)."""
    m = C.Maillage("obj_poissons")
    for x in (-0.9, 0.9):
        m.tube([V(x, -0.004, 2.05), V(x, -0.14, 2.07)], 0.018, 5, "meuble")
    zc = lambda x: 2.07 - 0.09 * (1 - (x / 0.9) ** 2)
    main_courante(m, [V(x, -0.12, zc(x)) for x in (-0.9, -0.45, 0, 0.45, 0.9)], 0.01, 0.08, False)
    for k in range(8):
        x = -0.75 + 0.214 * k; h = 0.3 + 0.07 * math.sin(k * 2.1); z = zc(x)
        m.tube([V(x, -0.12, z - 0.0), V(x, -0.12, z - 0.05), V(x, -0.125, z - 0.1), V(x, -0.12, z - h * 0.6), V(x, -0.12, z - h)], [0.03, 0.012, 0.035, 0.05, 0.01], 6, "ciel" if k % 3 else "chaume_sec")
    return fini(m, [])


def tapis():
    """Tapis de lirette : bandes tissées de chiffons, bords qui gondolent, franges (2,0 × 1,3 m)."""
    m = C.Maillage("obj_tapis")
    b = 13
    coul = ["boiserie", "ardoise", "chaux", "boiserie", "chaume_sec", "ardoise", "toile"]
    z = lambda x, y: 0.012 + 0.006 * abs(math.sin(x * 4 + y * 2)) + 0.012 * max(0, abs(y) - 0.5)
    for k in range(b):
        x0, x1 = -1 + 2 * k / b, -1 + 2 * (k + 1) / b
        g = [[V(x, -0.65 + 1.3 * j / 8 + 0.012 * math.sin(k * 1.9), z(x, -0.65 + 1.3 * j / 8)) for j in range(9)] for x in (x0, x1)]
        drap(m, g, coul[k % 7], V(0, 0, -0.01))
    for s_ in (-1, 1):
        for k in range(22):
            y = -0.62 + 1.24 * k / 21
            m.tube([V(s_ * 1.0, y, 0.014), V(s_ * 1.07, y + 0.01 * math.sin(k * 2.0), 0.008)], 0.008, 3, "chaux")
        c = [V(s_ * 1.0, -0.65, 0), V(s_ * 1.0, 0.65, 0), V(s_ * 1.0, 0.65, 0.012), V(s_ * 1.0, -0.65, 0.012)]
        m.poly(c if s_ > 0 else c[::-1], "toile")
    return fini(m, [])


def bucher():
    """Réserve de bois près du feu (contre un mur, y = 0, 0,9 m de large)."""
    m = C.Maillage("obj_bucher")
    for x in (-0.45, 0.4):
        m.boite((x, -0.36, 0), (x + 0.05, -0.31, 0.75), "meuble"); m.boite((x, -0.06, 0), (x + 0.05, -0.01, 0.75), "meuble"); m.boite((x, -0.309, 0.02), (x + 0.05, -0.061, 0.07), "meuble")
    r_ = 0.066
    for g in range(5):
        for k in range(6 - g % 2):
            x = -0.33 + (0.066 if g % 2 else 0) + 0.132 * k; z_ = r_ + g * 0.115
            q = r_ * R.uniform(0.86, 0.99)
            m.tube([V(x, -0.34 - R.uniform(0, 0.05), z_), V(x, -0.03, z_)], q, 7, "bois" if R.random() < 0.6 else "reparation")
    m.tube([V(0.55, -0.16, 0.1), V(0.3, -0.16, 0.85)], 0.02, 5, "meuble") if False else None
    return fini(m, [((-0.45, -0.36, 0), (0.45, 0, 0.7))])


def rideaux():
    """Deux rideaux tirés de part et d'autre d'une fenêtre (contre un mur, y = 0, tringle de 1,6 m à 2,6 m)."""
    m = C.Maillage("obj_rideaux")
    m.tube([V(-0.85, -0.07, 2.6), V(0.85, -0.07, 2.6)], 0.016, 6, "meuble")
    for s_ in (-1, 1):
        m.boite((s_ * 0.8 - 0.02, -0.08, 2.58), (s_ * 0.8 + 0.02, -0.003, 2.62), "bois")
        P = []
        for j in range(9):
            v = j / 8
            l = 0.3 - 0.13 * math.sin(math.pi * min(1, v * 1.25)) ** 2
            P.append([V(s_ * (0.8 - l * i / 10), -0.07 - 0.03 * math.sin(i * 1.9) * (0.6 + 0.4 * v), 2.6 - 1.5 * v - 0.02 * math.sin(i * 1.1) * v) for i in range(11)])
        drap(m, P, "toile", V(0, 0.012, 0))
        m.tube([P[5][0] + V(-s_ * 0.0, -0.035, 0), P[5][5] + V(0, -0.05, 0), P[5][10] + V(0, -0.035, 0)], 0.018, 5, "cordage")
    return fini(m, [])


def tabouret():
    m = C.Maillage("obj_tabouret")
    m.tube([V(0, 0, 0.42), V(0, 0, 0.47)], 0.19, 12, "meuble")
    for k in range(3):
        a = math.tau * k / 3
        m.tube([V(0.1 * math.cos(a), 0.1 * math.sin(a), 0.42), V(0.19 * math.cos(a), 0.19 * math.sin(a), 0.0)], 0.022, 5, "meuble")
    return fini(m, [((-0.19, -0.19, 0), (0.19, 0.19, 0.47))])


manteau(); pateres(); casseroles(); poissons(); tapis(); bucher(); rideaux(); tabouret()
barrique(); barriques_tas(); caisse(); casier(); filet(); filet_seche(); bouees(); barque(); linge(); lanterne_poteau(); panier(); seau(); cordage_love(); ancre(); brouette()
vaisselle(); lampe_table(); couverture(); bottes(); etagere_garnie(); atelier(); coffre_ouvert(); outils_mur()
tri = {n: C.triangles(o) for n, o in pieces.items()}
print("OBJETS", len(pieces), "triangles", sum(tri.values()), tri)
# posés au sol : rien sous z = 0 (sauf ce qui pend), hauteurs lues
for n, o in pieces.items():
    zs = [v.co.z for v in o.data.vertices]
    print("OBJET %-18s z %.2f..%.2f  x %.2f..%.2f  y %.2f..%.2f" % (n, min(zs), max(zs), min(v.co.x for v in o.data.vertices), max(v.co.x for v in o.data.vertices), min(v.co.y for v in o.data.vertices), max(v.co.y for v in o.data.vertices)))
m = C.Maillage("obj_vide"); m.boite((0, 0, -0.02), (0.02, 0.02, 0.0), "bois"); fini(m, [])
if PEINT:
    peindre_kit.CORDES = CORDES
    print("OBJETS cuissons vides :", peindre_kit.peindre(pieces, TEX))


def pose(nom, x, y, z, rz=0.0):
    o = bpy.data.objects.new("o_%02d_%s" % (len(inst), nom), pieces[nom].data)
    sc.collection.objects.link(o)
    o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, "Z")
    o["piece"] = nom
    inst.append(o)
    return o


vide = pose("obj_vide", 0, 0, 0)
noms = [n for n in pieces if n != "obj_vide"]
mob = {}
for n in noms:
    o = pose(n, 0, 0, 0); mob[o] = (n, {"objet": n})
for n in noms:
    pieces[n].name = n + "_piece"
bpy.context.view_layer.update()
exporter("objets_port", inst, mob, [vide])
json.dump({"triangles": tri}, open(RAPPORT, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
# ---- planche : chaque objet posé sur un sol, mannequin au milieu
for o in list(sc.objects):
    if o.type == "MESH":
        o.hide_render = True
m = C.Maillage("sol"); m.boite((-9, -7, -0.05), (9, 6, -0.001), "pierre"); sol = m.objet(materiaux=mats)
x, y = -6.5, 3.2
lg = {"obj_linge": 5.8, "obj_filet_seche": 4.8, "obj_barque": 4.6, "obj_barriques": 2.8, "obj_filet": 3.4, "obj_outils": 2.6, "obj_couverture": 2.4, "obj_brouette": 2.4}
for n in sorted(noms, key=lambda q: -lg.get(q, 1.4)):
    l = lg.get(n, 1.45)
    if x + l > 8.2:
        x = -6.5; y -= 1.9
    o = bpy.data.objects.new("pl_" + n, pieces[n].data); sc.collection.objects.link(o); o.location = (x + l / 2, y, 0); x += l
rendu.mannequin((7.6, -1.5, 0.0), 0.4, mats, "mannequin")
for nom_, p_, c_, f_ in (("objets_a", (-3.5, -11, 5.6), (-2.8, 0, 0.5), 34), ("objets_b", (4.5, -11, 5.6), (4.0, 0, 0.5), 34), ("objets_pres", (-5.4, -5.8, 1.7), (-3.0, 1.0, 0.5), 30)):
    sc.camera = rendu.camera("c_" + nom_, p_, c_, f_)
    sc.render.filepath = os.path.join(D_REN, nom_ + ".png"); bpy.ops.render.render(write_still=True)
print("OBJETS fini")
