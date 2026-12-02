# B9 — phare et chapelle bâtis avec le kit (kit_modulaire.py), intérieurs visitables, morceaux de carte 1 et 2.
# Phare : 5 étages + lanterne (plancher d'arrivée, garde-corps, sortie sur la galerie), morceau 1 sur un pupitre.
# Chapelle : nef de 12 × 24 m sans toit, façade à arche, clocher cassé de 18 m où l'on entre, dalle d'autel qui glisse de
# côté, escalier de 2,0 m, crypte de 8 × 8 m, morceau 2 sur le tombeau.
# Contrôles : chevauchements sans liste d'exceptions, corps de 1,80 m, dalle et porte balayées, témoins, rayons.
#   blender.exe --background --factory-startup --python outils/blender/kit/phare_chapelle.py -- <glb> <rendus> <rapport.json> [--peint]
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(ICI, "kit_modulaire.py"), encoding="utf-8").read()
_src = _src.replace("os.path.abspath(__file__)", "%r" % os.path.join(ICI, "kit_modulaire.py"))
_i = _src.index("vides = []\nif \"--peint\" in args")
exec(compile(_src[:_i], "kit_modulaire.py (pièces)", "exec"))
_a = _src.index("def arbre(o):"); _b = _src.index("rap = {", _a)
inst = []
exec(compile(_src[_a:_b], "kit_modulaire.py (contrôles)", "exec"))
_a = _src.index("def corps(x, y, z):"); _b = _src.index("battant.matrix_world", _a)
exec(compile(_src[_a:_b], "kit_modulaire.py (passage)", "exec"))
import numpy as np  # noqa: E402

rap = {}


# =========================================================================================== pièces propres à B9
def parchemin(nom, graine):
    """Morceau de carte déchiré, 0,30 × 0,40 m, un peu gondolé ; quest object tenu en main (texture dédiée plus tard)."""
    r = random.Random(graine)
    m = C.Maillage(nom)
    nx, ny = 8, 10
    P = []
    for i in range(ny + 1):
        l = []
        for k in range(nx + 1):
            x, y = 0.30 * (k / nx - 0.5), 0.40 * (i / ny - 0.5)
            if i == ny:
                y -= r.uniform(0, 0.035)
            if k == nx:
                x -= r.uniform(0, 0.025)
            l.append(V(x, y, 0.006 + 0.006 * math.sin(3 * k / nx + 2 * i / ny)))
        P.append(l)
    m.grille(P, "toile"); m.grille([[p - V(0, 0, 0.002) for p in l] for l in P], "toile", inverse=True)
    return fini_copie(m)


def phare_dessus():
    """Plancher de la lanterne : demi-disque (0 à 180°) entre le noyau et la galerie ; l'autre moitié reste ouverte pour
    l'escalier (2,05 m de passage au plus bas). Garde-corps au bord du vide, pupitre à 90°."""
    m = C.Maillage("phare_plancher")
    for k in range(13):
        a0, a1 = math.pi * k / 13 + 0.002, math.pi * (k + 1) / 13 - 0.002
        q = lambda z: [V(rr_ * math.cos(a), rr_ * math.sin(a), z) for (rr_, a) in ((0.77, a0), (2.58, a0), (2.58, a1), (0.77, a1))]
        m.loft([q(-0.16), q(-0.004 - 0.004 * (k % 3))], "sol")
    for x in (-2.45, -1.9, -1.3, -0.85):
        m.tube([V(x, -0.03, -0.004), V(x, -0.03, 1.05)], 0.03, 6, "metal")
    m.tube([V(-2.5, -0.03, 1.08), V(-0.8, -0.03, 1.08)], 0.04, 6, "metal")
    fini_copie(m)
    m = C.Maillage("phare_pupitre")
    m.boite((-0.06, -0.06, 0), (0.06, 0.06, 0.95), "meuble"); m.boite((-0.22, -0.18, 0), (0.22, 0.18, 0.05), "meuble")
    m.loft([[V(x, -0.2, 0.95), V(x, 0.2, 1.06), V(x, 0.2, 1.1), V(x, -0.2, 0.99)] for x in (-0.27, 0.27)], "meuble")
    m.boite((-0.27, -0.23, 0.985), (0.27, -0.2, 1.03), "boiserie")
    fini_copie(m)


def mur_assises(m, x0, x1, y0, y1, z0, z1, r, trous=(), h0=0.42, ebreche=None):
    """Mur plein en assises croisées, entre deux plans ; « trous » : (x0, x1, z0, z1) en x ; « ebreche(x) » : sommet."""
    nr = max(1, round((z1 - z0) / h0)); h = (z1 - z0) / nr
    for g in range(nr):
        za, zb = z0 + g * h, z0 + (g + 1) * h
        x = x0
        prem = True
        while x < x1 - 1e-6:
            l = r.uniform(0.55, 0.95) * (0.6 if prem and g % 2 else 1.0)
            prem = False
            xb = x1 if x1 - (x + l) < 0.35 else x + l
            seg = [(x, xb)]
            for (a, b, c, d) in trous:
                if zb > c + 1e-6 and za < d - 1e-6:
                    seg = [t for (u, v_) in seg for t in ((u, min(v_, a)), (max(u, b), v_)) if t[1] - t[0] > 0.02]
            for (u, v_) in seg:
                som = zb if ebreche is None else min(zb, ebreche((u + v_) / 2) + r.uniform(-0.2, 0.2))
                if som - za > 0.08:
                    m.boite((u + (0.008 if u > x0 else 0), y0 - r.uniform(0, 0.03), za), (v_ - (0.008 if v_ < x1 - 1e-6 else 0), y1 + (0.0 if u <= x0 + 1e-6 or v_ >= x1 - 1e-6 else r.uniform(0, 0.03)), som - 0.014), "pierre")
            x = xb


def ruine_angle():
    r = random.Random(81)
    m = C.Maillage("ruine_angle")
    z = 0.0
    while z < 6.3:
        h = r.uniform(0.36, 0.5)
        m.boite((-r.uniform(0, 0.05), -r.uniform(0, 0.05), z), (1 - J, 1 - J, z + h - 0.014), "pierre")
        z += h
    return fini(m, [((0, 0, 0), (1 - J, 1 - J, z))])


def ruine_fenetre():
    """Mur de 4 m, 6 m de haut, baie de 1,2 × 2,6 m (appui à 2,0)."""
    r = random.Random(83)
    m = C.Maillage("ruine_fenetre")
    mur_assises(m, J, 4 - J, 0, 1.0, 0, 6.0, r, [(1.4, 2.6, 2.0, 4.6)])
    m.boite((1.2, -0.1, 4.6), (2.8, 1.02, 5.0), "pierre"); m.boite((1.3, -0.12, 1.86), (2.7, 1.03, 2.0), "pierre")
    return fini(m, [((J, 0, 0), (4 - J, 1, 2.0)), ((J, 0, 2.0), (1.4, 1, 6)), ((2.6, 0, 2.0), (4 - J, 1, 6)), ((1.4, 0, 4.6), (2.6, 1, 6))])


def clocher():
    """Tour carrée de 5 × 5 m (dedans 3 × 3), 18 m, cassée côté large (nord-ouest) ; porte de 1,8 × 3,0 m au sud ;
    baies hautes. Origine : coin sud-ouest, dehors."""
    r = random.Random(87)
    m = C.Maillage("chapelle_clocher")
    casse_ = lambda cx, cy: 18.0 - 6.5 * max(0.0, (cy - 1.5) / 3.5) * max(0.0, 1 - cx / 4.5) ** 0.7
    H_ = 18.0
    mur_assises(m, 0, 5, 0.0, 1.0, 0, H_, r, [(1.6, 3.4, 0, 3.0), (2.0, 3.0, 13, 15.6)], ebreche=lambda x: casse_(x, 0.5))
    mur_assises(m, 0, 5, 4.0, 5.0, 0, H_, r, [(2.0, 3.0, 13, 15.6)], ebreche=lambda x: casse_(x, 4.5))
    for (xa, xb) in ((0.0, 1.0), (4.0, 5.0)):      # murs est et ouest : mêmes assises, en y
        n = C.Maillage("t")
        mur_assises(n, 1.04, 3.96, 0, 1, 0, H_, r, [(2.0, 3.0, 13, 15.6)], ebreche=lambda y, xc=(xa + xb) / 2: casse_(xc, y))
        base_ = len(m.v)
        for p in n.v:
            m.v.append((xa + p[1], p[0], p[2]))
        mi = m._m("pierre")
        for f in n.f:
            m.f.append(tuple(base_ + k for k in reversed(f))); m.lisse.append(True); m.mat.append(mi)
    m.boite((1.3, -0.08, 3.0), (3.7, 1.04, 3.4), "pierre")
    m.boite((1.02, 1.02, 0.0), (3.98, 3.98, 0.04), "joint")
    return fini(m, [((0, 0, 0), (1.6, 1, 18)), ((3.4, 0, 0), (5, 1, 18)), ((1.6, 0, 3.0), (3.4, 1, 18)), ((0, 4, 0), (5, 5, 12)), ((0, 1, 0), (1, 4, 12)), ((4, 1, 0), (5, 4, 17)), ((1, 1, -0.1), (4, 4, 0.04))])


OUV = (14.0, 18.9, 5.0, 7.0)                 # trémie de la crypte dans le sol de la nef
NM, HM, GI = 25, 4.4 / 25, 0.35               # 25 marches de 17,6 cm
XC = OUV[0] + NM * GI + 0.1                   # début de la salle
ZC = -4.4


def sol_nef():
    r = random.Random(89)
    m = C.Maillage("chapelle_sol")
    boites = []
    y = 0.0
    while y < 12 - 1e-6:
        h = min(r.uniform(0.8, 1.2), 12 - y)
        if 12 - (y + h) < 0.6:
            h = 12 - y
        for c in (OUV[2], OUV[3]):              # les rangs s'arrêtent aux bords de la trémie
            if y < c - 0.01 < y + h - 0.02:
                h = c - y
        x = r.uniform(-0.6, 0)
        while x < 24 - 1e-6:
            l = r.uniform(0.9, 1.7)
            xa, xb = max(0.0, x), min(24.0, x + l)
            seg = [(xa, xb)]
            if y + h > OUV[2] + 0.005 and y < OUV[3] - 0.005:
                seg = [(xa, min(xb, OUV[0])), (max(xa, OUV[1]), xb)]
            for (u, v_) in seg:
                if v_ - u > 0.05:
                    m.boite((u + 0.008, y + 0.008, -0.3), (v_ - 0.008, y + h - 0.008, -r.uniform(0.002, 0.02)), "pierre")
            x += l
        y += h
    e = J
    for b in (((0, 0, -0.3), (OUV[0], 12, 0)), ((OUV[1], 0, -0.3), (24, 12, 0)), ((OUV[0], 0, -0.3), (OUV[1], OUV[2], 0)), ((OUV[0], OUV[3], -0.3), (OUV[1], 12, 0))):
        boites.append(b)
    return fini(m, boites)


def crypte():
    """Escalier sous la nef, couloir, salle de 8 × 8 m (3,5 m sous plafond), 4 piliers, tombeau, niches."""
    r = random.Random(91)
    m = C.Maillage("chapelle_crypte")
    b = []
    y0, y1 = OUV[2], OUV[3]
    for k in range(NM):
        x, z = OUV[0] + k * GI, -(k + 1) * HM
        m.boite((x, y0 + 0.01, z - 0.2), (x + GI + 0.02, y1 - 0.01, z - 0.004 * (k % 2)), "pierre")
        b.append(((x, y0, z - 0.2), (x + GI, y1, z)))
    # murs de l'escalier et du couloir (assises), dessous de la nef compris
    for (ya, yb) in ((y0 - 0.6, y0), (y1, y1 + 0.6)):
        mur_assises(m, OUV[0] - 0.4, XC, ya, yb - 0.03 if yb == y0 else yb, ZC - 0.2, -0.32, r, h0=0.4)
        b.append(((OUV[0] - 0.4, ya, ZC - 0.2), (XC, yb, -0.32)))
    m.boite((OUV[0] - 0.4, y0, -0.32 - 3.8), (OUV[0], y1, -0.32), "pierre")
    m.boite((OUV[1], y0, -0.44), (XC, y1, -0.32), "pierre"); b.append(((OUV[1], y0, -0.44), (XC, y1, -0.32)))
    m.boite((OUV[0] - 0.4, y0 - 0.4, ZC - 0.2), (XC, y0 - 0.15, -0.34), "joint"); m.boite((OUV[0] - 0.4, y1 + 0.15, ZC - 0.2), (XC, y1 + 0.4, -0.34), "joint")
    # salle
    sx0, sx1, sy0, sy1 = XC, XC + 8.0, 2.0, 10.0
    zt = ZC + 3.5
    m.boite((sx0 - 0.5, sy0 - 0.5, ZC - 0.22), (sx1 + 0.5, sy1 + 0.5, ZC - 0.06), "joint")      # sous les dalles et derrière les
    m.boite((sx0 - 0.5, sy0 - 0.4, ZC - 0.2), (sx1 + 0.5, sy0 - 0.2, zt), "joint")               # murs : aucun jour
    m.boite((sx0 - 0.5, sy1 + 0.2, ZC - 0.2), (sx1 + 0.5, sy1 + 0.4, zt), "joint")
    m.boite((sx1 + 0.2, sy0 - 0.5, ZC - 0.2), (sx1 + 0.4, sy1 + 0.5, zt), "joint")
    m.boite((sx0 - 0.4, sy0 - 0.5, ZC - 0.2), (sx0 - 0.2, y0 - 0.1, zt), "joint")
    m.boite((sx0 - 0.4, y1 + 0.1, ZC - 0.2), (sx0 - 0.2, sy1 + 0.5, zt), "joint")
    for i in range(8):
        for j in range(8):
            m.boite((sx0 + i + 0.01, sy0 + j + 0.01, ZC - 0.2), (sx0 + i + 0.99, sy0 + j + 0.99, ZC - r.uniform(0.0, 0.012)), "pierre")
    m.boite((sx0 - 0.6, sy0 - 0.6, zt), (sx1 + 0.6, sy1 + 0.6, zt + 0.3), "joint")
    mur_assises(m, sx0 - 0.6, sx1 + 0.6, sy0 - 0.6, sy0 - 0.035, ZC - 0.2, zt, r)
    mur_assises(m, sx0 - 0.6, sx1 + 0.6, sy1 + 0.035, sy1 + 0.6, ZC - 0.2, zt, r)
    for (xa, xb, tr) in ((sx0 - 0.6, sx0, True), (sx1, sx1 + 0.6, False)):
        n = C.Maillage("t")
        mur_assises(n, sy0 + 0.01, sy1 - 0.01, 0.0, 0.565, ZC - 0.2, zt, r, [(y0 - 0.62, y1 + 0.62, ZC - 0.2, -0.3)] if tr else [])
        bs = len(m.v)
        for p in n.v:
            m.v.append((xa + (0.0 if tr else 0.035) + p[1], p[0], p[2]))
        mi = m._m("pierre")
        for f in n.f:
            m.f.append(tuple(bs + k for k in reversed(f))); m.lisse.append(True); m.mat.append(mi)
    for (px, py) in ((2.2, 2.2), (5.8, 2.2), (2.2, 5.8), (5.8, 5.8)):
        c = V(sx0 + px, sy0 + py, ZC)
        m.boite(c + V(-0.42, -0.42, 0), c + V(0.42, 0.42, 0.25), "pierre")
        m.tube([c + V(0, 0, 0.25), c + V(0, 0, 2.9)], 0.3, 12, "pierre")
        m.loft([[c + V(sx_ * t, sy_ * t, z) for (sx_, sy_) in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for (t, z) in ((0.3, 2.9), (0.5, 3.2), (0.5, 3.49))], "pierre")
        b.append((tuple(c + V(-0.42, -0.42, 0)), tuple(c + V(0.42, 0.42, 3.49))))
    # tombeau au fond
    t = V(sx0 + 6.2, sy0 + 4, ZC)
    m.boite(t + V(-0.6, -1.1, 0), t + V(0.6, 1.1, 0.75), "pierre"); m.boite(t + V(-0.72, -1.22, 0.75), t + V(0.72, 1.22, 0.95), "pierre")
    b.append((tuple(t + V(-0.72, -1.22, 0)), tuple(t + V(0.72, 1.22, 0.95))))
    b += [((sx0, sy0, ZC - 0.2), (sx1, sy1, ZC)), ((sx0 - 0.6, sy0 - 0.6, zt), (sx1 + 0.6, sy1 + 0.6, zt + 0.3)), ((sx0, sy0 - 0.6, ZC), (sx1, sy0, zt)), ((sx0, sy1, ZC), (sx1, sy1 + 0.6, zt)),
          ((sx1, sy0, ZC), (sx1 + 0.6, sy1, zt)), ((sx0 - 0.6, sy0, ZC), (sx0, y0 - 0.6, zt)), ((sx0 - 0.6, y1 + 0.6, ZC), (sx0, sy1, zt))]
    return fini(m, b)


def dalle():
    """La dalle de l'autel : 5,1 × 2,2 m, 22 cm, posée sur le sol ; l'autel est dessus, à l'est. Glisse vers le nord (+y)."""
    m = C.Maillage("chapelle_dalle_autel")
    m.boite((-0.1, -0.1, 0.004), (2.48, 2.1, 0.22), "pierre"); m.boite((2.5, -0.1, 0.004), (5.0, 2.1, 0.22), "pierre")
    m.boite((3.4, 0.25, 0.22), (4.4, 1.75, 1.05), "pierre"); m.boite((3.25, 0.05, 1.05), (4.55, 1.95, 1.25), "pierre")
    for y in (0.3, 1.0, 1.7):                      # poignées de bronze : on voit qu'elle se pousse
        m.tube([V(-0.1, y - 0.12, 0.12), V(-0.2, y - 0.12, 0.12), V(-0.2, y + 0.12, 0.12), V(-0.1, y + 0.12, 0.12)], 0.025, 6, "metal")
    return fini(m, [((-0.1, -0.1, 0.004), (5.0, 2.1, 0.22)), ((3.25, 0.05, 0.22), (4.55, 1.95, 1.25))])


def banc_nef():
    m = C.Maillage("chapelle_banc")
    m.boite((0, 0, 0.42), (0.4, 2.6, 0.48), "meuble"); m.boite((-0.05, 0, 0.0), (0.0, 2.6, 0.95), "meuble")
    for y in (0.0, 2.5):
        m.boite((0.0, y, 0.0), (0.4, y + 0.1, 0.42), "meuble")
    return fini_copie(m)


garde = {"phare_tour", "phare_tour_porte", "phare_chambranle", "phare_porte", "phare_lanterne", "ruine_mur_b", "ruine_mur_c", "ruine_arche", "ruine_eboulis", "ruine_colonne_cassee"}
for n_ in list(pieces):
    if n_ not in garde:
        bpy.data.objects.remove(pieces.pop(n_), do_unlink=True); bpy.data.objects.remove(cols.pop(n_), do_unlink=True)
parchemin("carte_morceau_1", 1); parchemin("carte_morceau_2", 2); phare_dessus()
ruine_angle(); ruine_fenetre(); clocher(); sol_nef(); crypte(); dalle(); banc_nef()
PEINT = "--peint" in args
TEX = os.path.join(ICI, "..", "..", "..", "jeux", "carte-dechiree", "blender", "textures")
if PEINT:
    sys.path.insert(0, ICI)
    import peindre_kit
    rap["cuissons_vides"] = peindre_kit.peindre(pieces, TEX)
    rap["faces_noires"] = {k: v for k, v in peindre_kit.NOIRES.items() if v[0]}
    print("B9 faces noires :", rap["faces_noires"])
tri = {n: C.triangles(o) for n, o in pieces.items()}


# =========================================================================================== assemblages
def pose(nom, x, y, z, rz=0.0):
    o = bpy.data.objects.new("b9_%03d_%s" % (len(sc.objects), nom), pieces[nom].data)
    sc.collection.objects.link(o)
    o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, "Z")
    o["piece"] = nom
    inst.append(o)
    return o


# ---- phare (axe à l'origine)
ap = -math.tau * 2 / 32
for k in range(5):
    pose("phare_tour" if k else "phare_tour_porte", 0, 0, k * H)
pose("phare_lanterne", 0, 0, 5 * H); pose("phare_plancher", 0, 0, 5 * H)
pose("phare_chambranle", 0, 0, 0, math.degrees(ap))
bph = pose("phare_porte", 0, 0, 0)
bph_base = Matrix.Rotation(ap, 4, "Z") @ Matrix.Translation((3.075, -0.92, 0))
bph.matrix_world = bph_base
pup = pose("phare_pupitre", 0, 2.1, 5 * H, 180)
carte1 = pose("carte_morceau_1", 0, 2.1, 5 * H + 1.075, 180)
carte1.matrix_world = Matrix.Translation((0, 2.1, 5 * H + 1.053)) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Rotation(math.atan2(0.11, 0.4), 4, "X") @ Matrix.Translation((0, 0, 0))
PHARE = list(inst); inst.clear()
# ---- chapelle (dedans : x 0..24, y 0..12 ; façade à l'ouest)
for (k, nom_) in enumerate(("ruine_mur_c", "ruine_fenetre", "ruine_mur_c", "ruine_fenetre", "ruine_mur_b", "ruine_fenetre")):
    pose(nom_, 4 * k, -1, 0)                                                     # mur sud (parement vers -y)
for (k, nom_) in enumerate(("ruine_arche", "ruine_fenetre", "ruine_mur_b", "ruine_fenetre", "ruine_mur_c", "ruine_mur_c")):
    pose(nom_, 4 * k + 4, 13, 0, 180)                                            # mur nord
for (k, nom_) in enumerate(("ruine_mur_c", "ruine_arche", "ruine_mur_c")):
    pose(nom_, -1, 4 * k + 4, 0, -90)                                            # façade ouest
for (k, nom_) in enumerate(("ruine_mur_c", "ruine_fenetre", "ruine_mur_b")):
    pose(nom_, 25, 4 * k, 0, 90)                                                 # chevet
pose("ruine_angle", -1, -1, 0); pose("ruine_angle", 25, -1, 0, 90); pose("ruine_angle", 25, 13, 0, 180); pose("ruine_angle", -1, 13, 0, -90)
pose("chapelle_clocher", 0.03, 13.14, 0)
pose("chapelle_sol", 0, 0, 0); pose("chapelle_crypte", 0, 0, 0)
dl = pose("chapelle_dalle_autel", OUV[0], OUV[2], 0)
for (x, y) in ((4.5, 1.6), (6.5, 1.6), (8.5, 1.6), (4.5, 7.8), (8.5, 7.8)):
    pose("chapelle_banc", x, y, 0)
pose("ruine_eboulis", 11.0, 2.4, 0); pose("ruine_colonne_cassee", 12.4, 9.4, 0); pose("ruine_colonne_cassee", 20.8, 2.0, 0, 70)
carte2 = pose("carte_morceau_2", XC + 6.2, 6.0, ZC + 0.953)
CHAP = list(inst); inst.clear()
bpy.context.view_layer.update()


def verif(nom, objs):
    inst[:] = objs
    r_ = chevauchements(objs)
    inst.clear()
    rap[nom + "_chevauchements"] = r_
    print("B9", nom, "chevauchements :", len(r_), dict(list(r_.items())[:12]))


verif("phare", PHARE); verif("chapelle", CHAP)
# portes et dalle balayées
rap["phare_porte"] = {}
for a in range(0, 91, 5):
    bph.matrix_world = bph_base @ Matrix.Rotation(math.radians(-a), 4, "Z"); bpy.context.view_layer.update()
    inst[:] = PHARE; c_ = chevauchements([bph]); inst.clear()
    if c_:
        rap["phare_porte"][a] = c_
d0 = dl.matrix_world.copy()
rap["dalle"] = {}
for k in range(0, 27):
    dl.matrix_world = Matrix.Translation((0, k * 0.1, 0)) @ d0; bpy.context.view_layer.update()
    inst[:] = CHAP; c_ = chevauchements([dl]); inst.clear()
    if c_:
        rap["dalle"][round(k * 0.1, 1)] = c_
print("B9 porte du phare en contact :", rap["phare_porte"], " dalle en contact :", rap["dalle"])
# passages (dalle ouverte : 2,6 m ; porte du phare à 90°)
bph.matrix_world = bph_base @ Matrix.Rotation(math.radians(-90), 4, "Z")
dl.matrix_world = Matrix.Translation((0, 2.6, 0)) @ d0
bpy.context.view_layer.update()
pt = lambda r_, a, z: (r_ * math.cos(a), r_ * math.sin(a), z)
HEL = [pt(5, ap, 0), pt(1.7, ap, 0)] + [pt(1.7, math.tau * (k + 0.5) / 26, (k + 1) * H / 26) for k in range(130)]
HAUT = [pt(1.7, math.tau, 5 * H), pt(1.7, math.tau + math.pi / 4, 5 * H), pt(2.3, math.pi / 4, 5 * H), pt(2.66, math.pi / 4, 5 * H + 0.25), pt(3.5, math.pi / 4, 5 * H + 0.25)]
PUP = [pt(1.7, math.pi / 4, 5 * H), pt(1.55, math.pi * 0.42, 5 * H)]
NEF = [(-4, 6, 0), (2.2, 6, 0), (10, 6, 0), (13.0, 6, 0)]
DESC = [(OUV[0] + (k + 0.5) * GI, 6.0, -(k + 1) * HM) for k in range(NM)]
SALLE = [(XC + 0.6, 6, ZC), (XC + 3.2, 6, ZC), (XC + 4.8, 6, ZC), (XC + 4.8, 4.0, ZC)]
CLO = [(2.4, 8.0, 0), (2.4, 11, 0), (2.4, 14.6, 0.04), (2.4, 15.6, 0.04)]
PARC = {"phare_montee": (HEL, PHARE), "phare_galerie": (HAUT, PHARE), "phare_pupitre": (PUP, PHARE), "nef": (NEF, CHAP), "descente": (DESC, CHAP), "salle": (SALLE, CHAP), "clocher": (CLO, CHAP)}
for n_, (p_, o_) in PARC.items():
    rap["passage_" + n_] = passage(p_, o_)
    print("B9 PASSAGE", n_, len(rap["passage_" + n_]), rap["passage_" + n_][:3])
tem = {"corps dans le mur de la nef": len(passage([(2, 6, 0), (2, -0.5, 0)], CHAP)), "corps dans un pilier": len(passage([(XC + 2.2, 4.2, ZC), (XC + 2.3, 4.2, ZC)], CHAP)), "corps dans le pupitre": len(passage([(0, 1.5, 5 * H), (0, 2.1, 5 * H)], PHARE))}
dl.matrix_world = d0; bpy.context.view_layer.update()
tem["dalle fermée barre la descente"] = len(passage(DESC[:10], CHAP))
print("B9 TEMOINS", tem)
rap["temoins"] = tem
# trous de la crypte : rayons depuis la salle ; seuls ceux qui ressortent par la trémie (dalle ouverte) sont permis
dl.matrix_world = d0; bpy.context.view_layer.update()
for o in list(pieces.values()) + list(cols.values()):
    o.hide_viewport = True
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
rr = random.Random(3); f_ = 0; ex_ = []
for n_ in range(20000):
    o_ = Vector((XC + rr.uniform(0.8, 7.2), rr.uniform(2.6, 9.4), ZC + rr.uniform(0.4, 3.0)))
    d_ = Vector((rr.gauss(0, 1), rr.gauss(0, 1), rr.gauss(0, 1))).normalized()
    ok, p_, *_ = sc.ray_cast(dg, o_, d_)
    if not ok or p_.z > 0.5 or p_.z < ZC - 0.6:
        f_ += 1; ex_.append([[round(v, 1) for v in o_], [round(v, 2) for v in d_]])
rap["crypte_fuites"] = f_
print("B9 crypte : %d rayons sur 20000 sortent (dalle fermée)" % f_, ex_[:4])


def rayon(o, d):
    ok, p, *_ = sc.ray_cast(dg, Vector(o), Vector(d))
    return round((p - Vector(o)).length, 2) if ok else None


rap["mesures"] = {"crypte_plafond": (rayon((XC + 4.3, 6.3, ZC + 1), (0, 0, 1)) or 0) + (rayon((XC + 4.3, 6.3, ZC + 1), (0, 0, -1)) or 0),
                  "escalier_largeur": (rayon((20.5, 6, -2.2), (0, 1, 0)) or 0) + (rayon((20.5, 6, -2.2), (0, -1, 0)) or 0),
                  "escalier_tete_a_la_tremie": (rayon((OUV[1] + 0.05, 6, -2.0), (0, 0, 1)) or 0) + (rayon((OUV[1] + 0.05, 6, -2.0), (0, 0, -1)) or 0),
                  "phare_tete_sous_plancher": rayon(pt(1.7, math.pi - 0.15, 4 * H + 2.3), (0, 0, 1))}
print("B9 MESURES", rap["mesures"])


# =========================================================================================== export (atlas, allègement, collision)
def exporter(nom, objs, mobiles, col_objs):
    """mobiles : {objet: (nom, extras)} ; col_objs : pièces → collision du kit."""
    NC = 1
    noms_p = sorted({o["piece"] for o in objs})
    while NC * NC < len(noms_p):
        NC += 1
    TC = 1024
    atlas = np.ones((NC * TC, NC * TC, 4), dtype=np.float32) * 0.5
    case = {}
    for k, n in enumerate(noms_p):
        case[n] = (k % NC, k // NC)
        if PEINT:
            im = bpy.data.images.load(os.path.join(TEX, "kit", "kit_%s_lumiere.png" % n)); im.colorspace_settings.name = "Non-Color"; im.scale(TC, TC)
            cx, cy = case[n]
            atlas[cy * TC:(cy + 1) * TC, cx * TC:(cx + 1) * TC] = np.array(im.pixels[:], dtype=np.float32).reshape(TC, TC, 4)
    par = {}

    def prep(o, monde):
        t = o.data.copy()
        if monde:
            t.transform(o.matrix_world)
        if PEINT:
            cx, cy = case[o["piece"]]
            for l in t.uv_layers["lumiere"].data:
                l.uv = ((cx + min(1, max(0, l.uv[0]))) / NC, (cy + min(1, max(0, l.uv[1]))) / NC)
            for k, mt in enumerate(t.materials):
                tu = mt.name[12:].split("__")[0]
                if tu not in par:
                    par[tu] = mt.copy(); par[tu].name = "peint_tuile_%s__%s" % (tu, nom)
                t.materials[k] = par[tu]
        return t

    bm = bmesh.new(); mts = []
    for o in objs:
        if o in mobiles:
            continue
        t = prep(o, True)
        ix = []
        for mt in t.materials:
            if mt not in mts:
                mts.append(mt)
            ix.append(mts.index(mt))
        for p in t.polygons:
            p.material_index = ix[p.material_index] if ix else 0
        bm.from_mesh(t)
    bmesh.ops.triangulate(bm, faces=list(bm.faces)); bm.faces.ensure_lookup_table()
    n0 = len(bm.faces)
    tb = BVHTree.FromBMesh(bm)
    dirs = [Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) for e in (0.15, 0.6, 1.1) for a in [k * math.tau / 10 for k in range(10)]]
    morts = []
    for f in bm.faces:
        n = f.normal
        if n.length < 0.5:
            morts.append(f); continue
        tq = n.to_track_quat("Z", "Y").to_matrix(); c = f.calc_center_median()
        if not any(tb.ray_cast(q + n * 0.0015, tq @ d, 0.10)[0] is None for q in [c] + [c.lerp(v.co, 0.85) for v in f.verts] for d in dirs):
            morts.append(f)
    bmesh.ops.delete(bm, geom=morts, context="FACES")
    me = bpy.data.meshes.new(nom); bm.to_mesh(me); bm.free()
    for mt in mts:
        me.materials.append(mt)
    ob = bpy.data.objects.new(nom, me); sc.collection.objects.link(ob)
    exp = [ob]
    # LOD1
    lod = bpy.data.objects.new(nom + "_lod1", me.copy()); sc.collection.objects.link(lod)
    # au loin, seulement ce qui se voit du dehors (39 directions, toits ouverts et baies compris)
    bm = bmesh.new(); bm.from_mesh(lod.data); tb = BVHTree.FromBMesh(bm)
    ciel_ = [Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) for e in (-0.12, 0.15, 0.5) for a in [k * math.tau / 13 for k in range(13)]]
    caches = []
    for f in bm.faces:
        n = f.normal; c = f.calc_center_median()
        pts_ = [c] + [c.lerp(v.co, 0.85) for v in f.verts]
        if not any(tb.ray_cast(q + n * 0.002, d, 300)[0] is None for d in ciel_ if d.dot(n) > 0.02 for q in pts_):
            caches.append(f)
    bmesh.ops.delete(bm, geom=caches, context="FACES")
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005); bm.to_mesh(lod.data); bm.free()
    vus = [v.co.copy() for v in lod.data.vertices]
    for x in sc.objects:
        x.select_set(False)
    lod.select_set(True); bpy.context.view_layer.objects.active = lod
    md = lod.modifiers.new("d", "DECIMATE"); md.ratio = min(1.0, max(0.9, 0.5 * len(me.polygons) / max(1, len(lod.data.polygons)))); bpy.ops.object.modifier_apply(modifier="d")
    for p in lod.data.polygons:
        p.use_smooth = False
    tl = BVHTree.FromPolygons([v.co for v in lod.data.vertices], [tuple(p.vertices) for p in lod.data.polygons])
    el = sorted(tl.find_nearest(v)[3] for v in vus)
    exp.append(lod)
    for o in mobiles:
        nm, extra = mobiles[o]
        o.name += "_pose" if o.name.startswith(nm) else ""
        pieces.get(nm, o).name += "_source"
        mo = bpy.data.objects.new(nm, prep(o, False)); sc.collection.objects.link(mo)
        mo.matrix_world = o.matrix_world
        for k, v in extra.items():
            mo[k] = v
        cb = bpy.data.objects.new(nm + "_collision", cols[o["piece"]].data.copy()); sc.collection.objects.link(cb)
        cb.parent = mo; cb.hide_render = True
        mo.hide_render = True
        exp += [mo, cb]
    bm = bmesh.new()
    for o in col_objs:
        t = cols[o["piece"]].data.copy(); t.transform(o.matrix_world); bm.from_mesh(t)
    mc = bpy.data.meshes.new(nom + "_collision"); bm.to_mesh(mc); bm.free(); mc.materials.clear()
    ob_c = bpy.data.objects.new(nom + "_collision", mc); sc.collection.objects.link(ob_c); ob_c.hide_render = True
    exp.append(ob_c)
    if PEINT:
        ia = bpy.data.images.new("atlas_" + nom, NC * TC, NC * TC); ia.colorspace_settings.name = "Non-Color"
        ia.pixels[:] = atlas.ravel().tolist()
        ia.filepath_raw = os.path.join(TEX, "kit", "kit_%s_lumiere.png" % nom); ia.file_format = "PNG"; ia.save()
        for mt in par.values():
            for nd in mt.node_tree.nodes:
                if nd.type == "TEX_IMAGE" and nd.image and "lumiere" in nd.image.name:
                    nd.image = ia
    for o in exp:
        if o.type == "MESH" and "teinte" in o.data.color_attributes:
            o.data.color_attributes.active_color = o.data.color_attributes["teinte"]
            o.data.color_attributes.render_color_index = o.data.color_attributes.find("teinte")
    for x in sc.objects:
        x.select_set(False)
    for o in exp:
        o.hide_viewport = False; o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(D_GLB, nom + ".glb"), export_format="GLB", export_image_format="NONE", use_selection=True, export_extras=True,
                              export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
    rap[nom] = {"triangles_avant": n0, "triangles": len(me.polygons), "lod1": sum(len(p.vertices) - 2 for p in lod.data.polygons), "lod1_ecart_p95": round(el[int(len(el) * .95)], 3), "lod1_ecart_max": round(el[-1], 3),
                "materiaux": len(par), "atlas_px": NC * TC, "collision_triangles": sum(len(p.vertices) - 2 for p in mc.polygons)}
    print("B9 EXPORT", nom, rap[nom])
    tc = [type("O", (), {"name": "col", "data": mc, "matrix_world": Matrix.Identity(4)})()]
    return tc, ob, lod


bph.matrix_world = bph_base; dl.matrix_world = d0; bpy.context.view_layer.update()
tcp, ph_o, ph_l = exporter("phare_complet", PHARE, {bph: ("phare_battant", {"charniere_axe": [0.0, 1.0, 0.0], "butee_deg": 90.0}), carte1: ("carte_morceau_1", {"objet": "morceau_1"})},
                           [o for o in PHARE if o not in (bph, carte1)])
tcc, ch_o, ch_l = exporter("chapelle_complete", CHAP, {dl: ("chapelle_dalle", {"glisse_axe": [0.0, 0.0, -1.0], "course_m": 2.6}), carte2: ("carte_morceau_2", {"objet": "morceau_2"})},
                           [o for o in CHAP if o not in (dl, carte2)])
for n_, (p_, o_) in PARC.items():
    t_ = passage(p_, tcp if o_ is PHARE else tcc)
    rap["passage_collision_" + n_] = t_
    print("B9 PASSAGE collision", n_, len(t_), t_[:2])
json.dump(rap, open(RAPPORT, "w", encoding="utf-8"), ensure_ascii=False, indent=2)

# =========================================================================================== rendus
for o in list(pieces.values()) + list(cols.values()) + [ph_o, ph_l, ch_o, ch_l]:
    o.hide_render = True
for o in CHAP:
    o.location.x += 60
bph.matrix_world = bph_base @ Matrix.Rotation(math.radians(-90), 4, "Z")
dl.location.y += 2.6
rendu.mannequin((62.0, 4.2, 0.0), -1.2, mats, "mannequin_nef")
rendu.mannequin((60 + XC + 3.4, 7.2, ZC), 1.2, mats, "mannequin_crypte")
rendu.mannequin(pt(1.9, math.pi * 0.72, 5 * H), 0.0, mats, "mannequin_lanterne")
rendu.mannequin(pt(5.4, ap + 0.15, 0), 0.0, mats, "mannequin_porte")


def lampe(p, e, c, r_=0.1):
    ld = bpy.data.lights.new("l", "POINT"); ld.energy = e; ld.color = c; ld.shadow_soft_size = r_
    lo_ = bpy.data.objects.new("l", ld); lo_.location = p; sc.collection.objects.link(lo_)


for (x, y) in ((1.0, 1.0), (1.0, 7.0), (7.2, 4.0)):
    lampe((60 + XC + x, 2 + y, ZC + 2.2), 90, (1.0, 0.72, 0.42))
lampe((60 + 17, 6, 0.8), 150, (0.7, 0.8, 1.0))
lampe((0, 0, 5 * H + 1.9), 200, (1.0, 0.8, 0.5), 0.4)
for k in range(1, 5):
    lampe(pt(1.9, math.tau * 8.5 / 32, k * H + 2.6), 40, (0.8, 0.9, 1.0))
CAM = (("phare", (34, -24, 11), (0, 0, 13), 30), ("phare_pied", (9.5, -6.5, 2.2), (1.5, -0.6, 1.9), 28), ("phare_dedans", pt(2.2, 2.4, 9 + 4.0), pt(1.9, 1.2, 9 + 3.2), 14),
       ("phare_lanterne", (1.75, 0.5, 5 * H + 1.85), (-0.2, 2.1, 5 * H + 0.95), 16), ("chapelle", (60 - 22, -20, 13), (72, 6, 3), 30), ("chapelle_nef", (60 + 0.8, 6, 1.7), (80, 6, 1.6), 22),
       ("chapelle_dalle", (60 + 9.5, 3.0, 3.4), (77, 7.0, 0.2), 26), ("crypte", (60 + XC + 0.5, 6, ZC + 1.65), (60 + XC + 6, 6, ZC + 1.1), 18), ("chapelle_dessus", (72, 6, 60), (72, 6, 0), 45))
for (n_, p_, c_, f_) in CAM:
    sc.camera = rendu.camera("c_" + n_, p_, c_, f_)
    if n_ == "chapelle_dessus":
        sc.camera.rotation_euler = (0, 0, 0)
    sc.render.filepath = os.path.join(D_REN, n_ + ".png"); bpy.ops.render.render(write_still=True)
print("B9 fini")
