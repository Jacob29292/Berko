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
    AF = math.radians(142)      # fin du plancher : la tête passe en sortant de l'escalier
    for k in range(10):
        a0, a1 = AF * k / 10 + 0.002, AF * (k + 1) / 10 - 0.002
        q = lambda z: [V(rr_ * math.cos(a), rr_ * math.sin(a), z) for (rr_, a) in ((0.77, a0), (2.58, a0), (2.58, a1), (0.77, a1))]
        m.loft([q(-0.16), q(-0.004 - 0.004 * (k % 3))], "sol")
    bord = lambda d, z: V(d * math.cos(AF) + 0.05 * math.sin(AF), d * math.sin(AF) - 0.05 * math.cos(AF), z)
    for d in (2.45, 1.9, 1.3, 0.85):
        m.tube([bord(d, -0.004), bord(d, 1.05)], 0.03, 6, "metal")
    m.tube([bord(2.5, 1.08), bord(0.8, 1.08)], 0.04, 6, "metal")
    fini_copie(m)
    m = C.Maillage("phare_pupitre")
    m.boite((-0.06, -0.06, 0), (0.06, 0.06, 0.95), "meuble"); m.boite((-0.22, -0.18, 0), (0.22, 0.18, 0.05), "meuble")
    m.loft([[V(x, -0.2, 0.95), V(x, 0.2, 1.06), V(x, 0.2, 1.1), V(x, -0.2, 0.99)] for x in (-0.27, 0.27)], "meuble")
    m.boite((-0.27, -0.23, 0.985), (0.27, -0.2, 1.03), "boiserie")
    fini_copie(m)


def usee(m, xa, xb, ya, yb, za, zb, r, mat="pierre", mousse=0.4):
    """Pierre de sommet : arêtes du haut arrondies par l'usure, parfois un coussin de mousse ou une touffe."""
    c = min(0.14, 0.3 * min(xb - xa, yb - ya, zb - za)) * r.uniform(0.6, 1.0)

    def tour(i, z):      # boucle de 8 points, coins coupés
        d = c * 0.8
        x0, x1, y0, y1 = xa + i, xb - i, ya + i, yb - i
        return [V(x0 + d, y0, z), V(x1 - d, y0, z), V(x1, y0 + d, z), V(x1, y1 - d, z), V(x1 - d, y1, z), V(x0 + d, y1, z), V(x0, y1 - d, z), V(x0, y0 + d, z)]
    m.loft([tour(0, za), tour(0, zb - c), tour(0.3 * c, zb - 0.35 * c), tour(c, zb + r.uniform(-0.01, 0.0))], mat)
    if r.random() < mousse:
        cx, cy = (xa + xb) / 2 + r.uniform(-0.1, 0.1) * (xb - xa), (ya + yb) / 2
        rx, ry = 0.33 * (xb - xa), 0.33 * (yb - ya)
        an = lambda k_, z: [V(cx + rx * k_ * (0.9 + 0.2 * math.sin(3 * j + cx * 5)) * math.cos(math.tau * j / 9), cy + ry * k_ * math.sin(math.tau * j / 9), z) for j in range(9)]
        m.loft([an(1.0, zb - 0.03), an(0.95, zb + 0.015), an(0.55, zb + 0.045)], "mousse")
        if r.random() < 0.5:
            for _ in range(6):
                a = r.uniform(0, math.tau); p = V(cx, cy, zb)
                m.tube([p, p + V(0.06 * math.cos(a), 0.06 * math.sin(a), 0.14), p + V(0.16 * math.cos(a), 0.16 * math.sin(a), r.uniform(0.18, 0.3))], [0.014, 0.012, 0.002], 3, "mousse")


def profil(pts):
    def f(x):
        for (xa, za), (xb, zb) in zip(pts, pts[1:]):
            if x <= xb:
                return za + (zb - za) * max(0.0, x - xa) / (xb - xa)
        return pts[-1][1]
    return f


def mur_ruine(nom, graine, pts):
    r = random.Random(graine)
    m = C.Maillage(nom); f = profil(pts)
    mur_assises(m, J, 4 - J, 0, 1.0, 0, 7.14, r, ebreche=f)
    return fini(m, [((max(J, k * 0.5), 0, 0), (min(4 - J, k * 0.5 + 0.5), 1, max(0.4, f(k * 0.5 + 0.25) - 0.1))) for k in range(8)])


def pied():
    """Pierres tombées au pied des murs : 13 blocs usés, tournés, chacun posé sur son point le plus bas."""
    r = random.Random(97)
    m = C.Maillage("ruine_pied"); b = []; places = []
    for k in range(13):
        s = (r.uniform(0.28, 0.5), r.uniform(0.2, 0.34), r.uniform(0.16, 0.26)) if k < 5 else (r.uniform(0.14, 0.26), r.uniform(0.12, 0.2), r.uniform(0.1, 0.16))
        ry = math.sqrt(s[0] ** 2 + s[1] ** 2 + s[2] ** 2) * 0.98
        for _ in range(400):
            x, y = r.uniform(0.5, 3.5), 0.5 + 1.3 * r.random() ** 1.5
            if all(math.hypot(x - a, y - c_) > ry + d for (a, c_, d) in places):
                break
        else:
            continue
        places.append((x, y, ry))
        n = C.Maillage("t"); usee(n, -s[0], s[0], -s[1], s[1], -s[2], s[2], r, mousse=0.25 if k < 5 else 0.0)
        mx = Matrix.Rotation(r.uniform(0, 6.28), 3, "Z") @ Matrix.Rotation(r.uniform(-0.5, 0.5), 3, "X") @ Matrix.Rotation(r.uniform(-0.45, 0.45), 3, "Y")
        ps = [mx @ Vector(p) for p in n.v]; bas = min(p.z for p in ps); haut = max(p.z for p in ps) - bas
        bs = len(m.v)
        noms = {i: nm for nm, i in n.mats.items()} if isinstance(getattr(n, "mats", None), dict) else None
        for p in ps:
            m.v.append((p.x + x, p.y + y, p.z - bas + 0.003))
        for f_, l_, q_ in zip(n.f, n.lisse, n.mat):
            m.f.append(tuple(bs + i for i in f_)); m.lisse.append(l_); m.mat.append(m._m(nom_mat(n, q_)))
        if k < 5:
            e = 0.7 * min(s[0], s[1]); b.append(((x - e, y - e, 0.003), (x + e, y + e, haut * 0.9)))
    return fini(m, b)


def nom_mat(n, i):
    for attr in vars(n).values():
        if isinstance(attr, list) and attr and all(isinstance(t, str) for t in attr):
            return attr[i]
    raise SystemExit("matériaux du Maillage introuvables")


def mur_assises(m, x0, x1, y0, y1, z0, z1, r, trous=(), h0=0.42, ebreche=None):
    """Mur plein en assises croisées, entre deux plans ; « trous » : (x0, x1, z0, z1) en x ; « ebreche(x) » : sommet."""
    nr = max(1, round((z1 - z0) / h0)); h = (z1 - z0) / nr
    dessous = [(x0, x1)]
    for g in range(nr):
        za, zb = z0 + g * h, z0 + (g + 1) * h
        x = x0
        prem = True
        rang = []
        coeur = []
        while x < x1 - 1e-6:
            l = r.uniform(0.55, 0.95) * (0.6 if prem and g % 2 else 1.0)
            prem = False
            xb = x1 if x1 - (x + l) < 0.35 else x + l
            seg = [(x, xb)]
            for (a, b, c, d) in trous:
                if zb > c + 1e-6 and za < d - 1e-6:
                    seg = [t for (u, v_) in seg for t in ((u, min(v_, a)), (max(u, b), v_)) if t[1] - t[0] > 0.02]
            for (u, v_) in seg:
                if ebreche is not None:      # pierres entières : celles du sommet sont usées, en deux épaisseurs, parfois absentes
                    e_ = ebreche((u + v_) / 2) + r.uniform(-0.22, 0.22)
                    porte_ = sum(max(0.0, min(v_, q) - max(u, p_)) for (p_, q) in dessous)
                    if e_ < za + 0.5 * h or porte_ < 0.6 * (v_ - u):      # absente, ou rien dessous pour la porter
                        continue
                    rang.append((u, v_))
                    if e_ < zb + 0.9 * h:
                        ym = y0 + (y1 - y0) * r.uniform(0.4, 0.6)
                        la = r.random() < 0.85
                        for (ya_, yb_, ok_) in ((y0, ym - 0.006, la), (ym + 0.006, y1, (not la) or r.random() < 0.85)):
                            if ok_:
                                usee(m, u + (0.008 if u > x0 else 0), v_ - (0.008 if v_ < x1 - 1e-6 else 0), ya_, yb_, za, zb - 0.014 - r.uniform(0, 0.09), r)
                        continue
                som = zb
                coeur.append((u, v_))
                if som - za > 0.08:
                    m.boite((u + (0.008 if u > x0 else 0), y0 - r.uniform(0, 0.03), za), (v_ - (0.008 if v_ < x1 - 1e-6 else 0), y1 + (0.0 if u <= x0 + 1e-6 or v_ >= x1 - 1e-6 else r.uniform(0, 0.03)), som - 0.014), "pierre")
            x = xb
        suites = []
        for (u, v_) in sorted(coeur):
            if suites and abs(suites[-1][1] - u) < 1e-6:
                suites[-1][1] = v_
            else:
                suites.append([u, v_])
        for (u, v_) in suites:      # mortier plein, en retrait aux bouts cassés : aucun jour entre les pierres, rien ne dépasse
            m.boite((u + (0.004 if abs(u - x0) < 1e-6 else 0.03), y0 + 0.08, za - (0.024 if g else 0)),
                    (v_ - (0.004 if abs(v_ - x1) < 1e-6 else 0.03), y1 - 0.08, zb - (0.018 if ebreche is not None else -0.003 if g < nr - 1 else 0)), "joint")
        if ebreche is not None:
            dessous = rang + [(a, b) for (a, b, c, d) in trous if abs(zb - d) < h]      # le linteau porte aussi


def ruine_angle():
    r = random.Random(81)
    m = C.Maillage("ruine_angle")
    z = 0.0
    while z < 5.6:
        h = r.uniform(0.36, 0.5)
        if z + h >= 5.2:
            usee(m, -0.03, 1 - J, -0.03, 1 - J, z, z + h - 0.014, r)
            z += h
            continue
        m.boite((-r.uniform(0, 0.05), -r.uniform(0, 0.05), z), (1 - J, 1 - J, z + h - 0.014), "pierre")
        z += h
    return fini(m, [((0, 0, 0), (1 - J, 1 - J, z))])


def ruine_fenetre():
    """Mur de 4 m, 6 m de haut, baie de 1,2 × 2,6 m (appui à 2,0)."""
    r = random.Random(83)
    m = C.Maillage("ruine_fenetre")
    mur_assises(m, J, 4 - J, 0, 1.0, 0, 6.3, r, [(1.4, 2.6, 2.0, 4.6)], ebreche=profil([(0, 6.4), (1.0, 5.5), (2.2, 5.6), (3.0, 6.2), (4, 4.9)]))
    m.boite((1.2, -0.1, 4.6), (2.8, 1.02, 5.05), "claire"); m.boite((1.3, -0.12, 1.86), (2.7, 1.03, 2.0), "pierre")
    return fini(m, [((J, 0, 0), (4 - J, 1, 2.0)), ((J, 0, 2.0), (1.4, 1, 6)), ((2.6, 0, 2.0), (4 - J, 1, 6)), ((1.4, 0, 4.6), (2.6, 1, 6))])


def ruine_fenetre_b():
    """Même baie, effondrée : le linteau est tombé, un piédroit reste debout."""
    r = random.Random(84)
    m = C.Maillage("ruine_fenetre_b")
    mur_assises(m, J, 4 - J, 0, 1.0, 0, 6.3, r, [(1.4, 2.6, 2.0, 6.5)], ebreche=profil([(0, 4.6), (0.7, 5.4), (1.4, 5.2), (1.41, 2.2), (2.59, 2.2), (2.6, 3.4), (3.3, 2.6), (4, 3.2)]))
    m.boite((1.3, -0.12, 1.86), (2.7, 1.03, 2.0), "claire")
    return fini(m, [((J, 0, 0), (4 - J, 1, 2.0)), ((J, 0, 2.0), (1.4, 1, 4.8)), ((2.6, 0, 2.0), (4 - J, 1, 2.9))])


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


OUV = (14.0, 19.3, 5.0, 7.0)                 # trémie de la crypte dans le sol de la nef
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
                    m.boite((u + 0.008, y + 0.008, -0.3), (v_ - 0.008, y + h - 0.008, -r.uniform(0.002, 0.02)), "dallage")
            x += l
        y += h
    e = J
    for (a, b_) in (((-1.0, 4.82, -0.3), (-0.004, 7.18, -0.012)), ((0.82, 12.004, -0.3), (3.18, 13.1, -0.012))):      # seuils
        m.boite(a, b_, "dallage"); boites.append((a, b_))
    for b in (((0, 0, -0.3), (OUV[0], 12, 0)), ((OUV[1], 0, -0.3), (24, 12, 0)), ((OUV[0], 0, -0.3), (OUV[1], OUV[2], 0)), ((OUV[0], OUV[3], -0.3), (OUV[1], 12, 0))):
        boites.append(b)
        m.boite((b[0][0] + 0.02, b[0][1] + 0.02, -0.28), (b[1][0] - 0.02, b[1][1] - 0.02, -0.035), "joint")
    return fini(m, boites)


def voute(m, x0, y0, zs, rise):
    """Voûtes d'arêtes sur 3 × 3 travées (2,2 / 3,6 / 2,2 m) : claveaux sur fond de mortier, nervures et arcs clairs."""
    tr = ((0.0, 2.2, 6), (2.2, 5.8, 10), (5.8, 8.0, 6))
    b = lambda u: math.sqrt(max(0.0, 1 - (2 * u - 1) ** 2))
    for (xa, xb, nx) in tr:
        for (ya, yb, ny) in tr:
            n = 8
            p = lambda i, j, dz=0.0: V(x0 + xa + (xb - xa) * i / n, y0 + ya + (yb - ya) * j / n, zs + rise * max(b(i / n), b(j / n)) + dz)
            for i in range(n):
                for j in range(n):
                    q = [p(i, j), p(i, j + 1), p(i + 1, j + 1), p(i + 1, j)]      # normale vers le bas
                    g = sum(q, V(0, 0, 0)) / 4
                    r_ = [g + (v - g) * 0.965 for v in q]
                    f = [v + V(0, 0, 0.03) for v in q]
                    if i == j:
                        paires = [(0, 1, 2), (0, 2, 3)]
                    elif i + j == n - 1:
                        paires = [(0, 1, 3), (1, 2, 3)]
                    else:
                        paires = [(0, 1, 2, 3)]
                    for t in paires:
                        up = lambda vs, d: [v + V(0, 0, d) for v in vs]      # plaques fermées (une face seule peut se retourner)
                        a_ = [r_[k] for k in t]; m.loft([up(a_, 0.02), a_] if False else [a_, up(a_, 0.02)], "pierre")
                        g_ = [g + (f[k] - g) * 1.01 for k in t]; m.loft([g_, up(g_, 0.04)], "joint")
            for dg_ in (lambda k: (k, k), lambda k: (k, n - k)):                       # nervures diagonales
                m.tube([p(*dg_(k), -0.02) for k in range(n + 1)], 0.075, 6, "claire")
            m.tube([p(n / 2, n / 2, 0.02), p(n / 2, n / 2, -0.12)], [0.2, 0.15], 10, "claire")      # clé
    for (cx, cy) in [(c, w) for c in (2.2, 5.8) for w in (0, 8)] + [(w, c) for c in (2.2, 5.8) for w in (0, 8)] + [(p_, q_) for p_ in (0, 8) for q_ in (0, 8)]:
        sg = lambda t, v: (max(0.0, v - t), min(8.0, v + t))      # culots : reçoivent les nervures le long des murs
        sec = []
        for (t, z) in ((0.06, -0.5), (0.2, -0.2), (0.27, -0.12), (0.27, 0.06)):
            (xa, xb), (ya, yb) = sg(t, cx), sg(t, cy)
            sec.append([V(x0 + xa, y0 + ya, zs + z), V(x0 + xb, y0 + ya, zs + z), V(x0 + xb, y0 + yb, zs + z), V(x0 + xa, y0 + yb, zs + z)])
        m.loft(sec, "claire")
    for c in (2.2, 5.8):
        for (a, b_, _) in tr:
            n = 10
            for s in (0, 1):
                pts = []
                for k in range(n + 1):
                    u = k / n; w = a + (b_ - a) * u
                    z = zs + rise * b(u) - 0.02
                    pts.append(V(x0 + w, y0 + c, z) if s else V(x0 + c, y0 + w, z))
                m.tube(pts, 0.13, 8, "claire")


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
            m.boite((sx0 + i + 0.01, sy0 + j + 0.01, ZC - 0.2), (sx0 + i + 0.99, sy0 + j + 0.99, ZC - r.uniform(0.0, 0.012)), "dallage")
    voute(m, sx0, sy0, ZC + 2.5, 0.88)
    nv = 24      # tympan au-dessus de l'arc d'entrée : ferme le vide entre la voûte et la dalle de la nef
    for k in range(nv):
        ya, yb = sy0 + 2.2 + 3.6 * k / nv, sy0 + 2.2 + 3.6 * (k + 1) / nv
        za, zb = (ZC + 2.5 + 0.88 * math.sqrt(max(0, 1 - (2 * u - 1) ** 2)) for u in (k / nv, (k + 1) / nv))
        q_ = [(ya, za - 0.02), (yb, zb - 0.02), (yb, zt), (ya, zt)]
        m.loft([[V(x_, y_, z_) for (y_, z_) in q_] for x_ in (sx0 - 0.01, sx0 + 0.01)], "pierre")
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
        m.boite(c + V(-0.42, -0.42, 0), c + V(0.42, 0.42, 0.25), "claire")
        m.tube([c + V(0, 0, 0.25), c + V(0, 0, 2.1)], 0.3, 12, "claire")
        m.loft([[c + V(sx_ * t, sy_ * t, z) for (sx_, sy_) in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for (t, z) in ((0.3, 2.1), (0.44, 2.4), (0.44, 2.56))], "claire")
        b.append((tuple(c + V(-0.42, -0.42, 0)), tuple(c + V(0.42, 0.42, 3.49))))
    # tombeau au fond
    t = V(sx0 + 6.2, sy0 + 4, ZC)
    m.boite(t + V(-0.6, -1.1, 0), t + V(0.6, 1.1, 0.75), "claire"); m.boite(t + V(-0.72, -1.22, 0.75), t + V(0.72, 1.22, 0.95), "claire")
    b.append((tuple(t + V(-0.72, -1.22, 0)), tuple(t + V(0.72, 1.22, 0.95))))
    b += [((sx0, sy0, ZC - 0.2), (sx1, sy1, ZC)), ((sx0 - 0.6, sy0 - 0.6, zt), (sx1 + 0.6, sy1 + 0.6, zt + 0.3)), ((sx0, sy0 - 0.6, ZC), (sx1, sy0, zt)), ((sx0, sy1, ZC), (sx1, sy1 + 0.6, zt)),
          ((sx1, sy0, ZC), (sx1 + 0.6, sy1, zt)), ((sx0 - 0.6, sy0, ZC), (sx0, y0 - 0.6, zt)), ((sx0 - 0.6, y1 + 0.6, ZC), (sx0, sy1, zt))]
    ob = fini(m, b)
    return retirer(ob, lambda c, n, t: c.z > ZC + 2.4 and c.x > XC and (("pierre" in t and n.z > 0.2 and c.z < zt - 0.005) or ("joint" in t and n.z > -0.2)))


def dalle():
    """La dalle de l'autel : 5,5 × 2,2 m, 22 cm, posée sur le sol ; l'autel est dessus, à l'est. Glisse vers le nord (+y)."""
    m = C.Maillage("chapelle_dalle_autel")
    m.boite((-0.1, -0.1, 0.004), (2.48, 2.1, 0.22), "pierre"); m.boite((2.5, -0.1, 0.004), (5.4, 2.1, 0.22), "pierre")
    m.boite((3.4, 0.25, 0.22), (4.4, 1.75, 1.05), "claire"); m.boite((3.25, 0.05, 1.05), (4.55, 1.95, 1.25), "claire")
    for y in (0.3, 1.0, 1.7):                      # poignées de bronze : on voit qu'elle se pousse
        m.tube([V(-0.1, y - 0.12, 0.12), V(-0.2, y - 0.12, 0.12), V(-0.2, y + 0.12, 0.12), V(-0.1, y + 0.12, 0.12)], 0.025, 6, "metal")
    return fini(m, [((-0.1, -0.1, 0.004), (5.4, 2.1, 0.22)), ((3.25, 0.05, 0.22), (4.55, 1.95, 1.25))])


def banc_nef():
    m = C.Maillage("chapelle_banc")
    # assise de deux planches, dossier incliné de deux lisses, trois montants découpés, entretoise : on voit dessous
    m.boite((-0.02, 0, 0.42), (0.19, 2.6, 0.47), "meuble"); m.boite((0.2, 0.0, 0.42), (0.43, 2.6, 0.465), "meuble")
    pr_ = ((-0.12, 0), (0.44, 0), (0.44, 0.07), (0.33, 0.13), (0.31, 0.35), (0.4, 0.42), (-0.03, 0.42), (-0.16, 0.98), (-0.23, 0.98), (-0.1, 0.4), (-0.05, 0.13), (-0.12, 0.07))
    for y in (0.14, 1.27, 2.4):
        m.loft([[V(x, y + s, z) for (x, z) in pr_] for s in (0.035, -0.035)], "meuble")
    d = V(-0.13, 0, 0.56).normalized(); nn = V(d.z, 0, -d.x)
    for t in (0.2, 0.46):
        m.boite_orientee(V(-0.015, 1.3, 0.42) + d * t + nn * 0.02, nn * 0.018, V(0, 1.3, 0), d * 0.085, "meuble")
    m.boite((0.1, 0.14, 0.16), (0.16, 2.4, 0.23), "meuble")
    return fini_copie(m)


QZ, QH = 1.8, 4.25                 # dessus du quai, palier d'embarquement (au-dessus du pavois)
EX = -4.6                          # axe de la passerelle


def retirer(ob, cond):
    """Supprime des faces jamais vues (après la fermeture des volumes : les normales restent justes)."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    nom = lambda f: ob.data.materials[f.material_index].name if ob.data.materials else ""
    g = [f for f in bm.faces if cond(f.calc_center_median(), f.normal, nom(f))]
    bmesh.ops.delete(bm, geom=g, context="FACES"); bm.to_mesh(ob.data); bm.free()
    print("RETIRER", ob.name, len(g))
    return ob


def port_quai():
    """Module de quai de 10 m : parement en assises, couronnement de grosses dalles claires, dessus pavé."""
    r = random.Random(201)
    m = C.Maillage("port_quai")
    mur_assises(m, J, 10 - J, -2.25, 2.25, -1.3, 1.42, r, h0=0.45)
    m.boite((J, -2.15, -2.6), (10 - J, 2.15, -1.302), "pierre")
    x = J
    while x < 10 - J - 1e-6:                  # couronnement des deux bords
        l = r.uniform(1.3, 2.0)
        xb = 10 - J if 10 - J - (x + l) < 0.8 else x + l
        for (ya, yb) in ((-2.35, -1.75), (1.75, 2.35)):
            usee(m, x + 0.006, xb - 0.006, ya, yb, 1.424, QZ - r.uniform(0, 0.012), r, "claire", 0.0)
        x = xb
    nr = 6
    h = 3.48 / nr
    for g in range(nr):                       # pavage : rangs à joints décalés d'une demi-dalle
        y = -1.74 + g * h
        x = J
        prem = True
        while x < 10 - J - 1e-6:
            l = r.uniform(0.78, 1.0) * (0.5 if prem and g % 2 else 1.0)
            prem = False
            xb = 10 - J if 10 - J - (x + l) < 0.45 else x + l
            m.boite((x + 0.007, y + 0.007, 1.42), (xb - 0.007, y + h - 0.007, QZ - r.uniform(0.006, 0.016)), "pierre")
            if g in (0, nr - 1) and r.random() < 0.6:      # mousse dans le joint contre le couronnement
                yj = y if g == 0 else y + h
                a_, b_ = x + r.uniform(0.05, 0.2), xb - r.uniform(0.05, 0.3)
                if b_ - a_ > 0.12:
                    an = lambda t, z_: [V(a_, yj - t * 0.6, z_), V((a_ + b_) / 2, yj - t * r.uniform(0.8, 1.3), z_), V(b_, yj - t * 0.5, z_), V(b_, yj + t * 0.5, z_), V((a_ + b_) / 2, yj + t, z_), V(a_, yj + t * 0.6, z_)]
                    m.loft([an(0.06, QZ - 0.04), an(0.05, QZ - 0.004), an(0.02, QZ + 0.006)], "mousse")
            x = xb
    m.boite((J, -1.74, 1.3), (10 - J, 1.74, QZ - 0.024), "joint")
    ob = fini(m, [((J, -2.3, -2.6), (10 - J, 2.3, QZ))])
    return retirer(ob, lambda c, n, t: (abs(c.y) < 1.73 and c.z > 1.0 and "pierre" in t and n.z < 0.5) or (abs(c.y) < 2.2 and abs(n.y) < 0.5 and c.z < 1.4 and "pierre" in t) or ("joint" in t and c.z < 1.35 and abs(n.y) < 0.5) or ("claire" in t and n.z < -0.5))


def port_chaussee():
    """Chaussée en pente entre le quai (y 2,36) et la plage (y 23) : 6 m de large, pavée, bordée de pierres claires."""
    r = random.Random(203)
    m = C.Maillage("port_chaussee")
    za = lambda y: QZ - 0.012 - (QZ - 0.35) * max(0.0, (y - 3.0)) / 20.0
    y = 2.362
    g = 0
    while y < 23 - 1e-6:
        h = min(0.62, 23 - y)
        if 23 - (y + h) < 0.35:
            h = 23 - y
        coupes = [-3.0, -2.45] + [-2.45 + 0.49 * (2 * k + (g % 2)) + r.uniform(-0.05, 0.05) for k in range(1, 5)] + [2.45, 3.0]
        for x, xb in zip(coupes, coupes[1:]):
            e = r.uniform(0, 0.012)
            q = lambda yy: [V(x + 0.007, yy, za(yy) - 0.6 - e), V(xb - 0.007, yy, za(yy) - 0.6 - e), V(xb - 0.007, yy, za(yy) - e), V(x + 0.007, yy, za(yy) - e)]
            m.loft([q(y + h - 0.007), q(y + 0.007)], "claire" if (x < -2.9 or xb > 2.9) else "pierre")
        for xj in (-2.45, 2.45):
            if r.random() < 0.45:
                yy = y + r.uniform(0.05, 0.25); lg = r.uniform(0.2, 0.36)
                an = lambda t, dz: [V(xj - t, yy + lg / 2, za(yy + lg / 2) + dz), V(xj, yy, za(yy) + dz), V(xj + t, yy + lg / 2, za(yy + lg / 2) + dz), V(xj, yy + lg, za(yy + lg) + dz)]
                m.loft([an(0.07, -0.05), an(0.06, -0.006), an(0.02, 0.01)], "mousse")
        y += h; g += 1
    q = lambda yy, d: [V(-2.97, yy, -2.2), V(2.97, yy, -2.2), V(2.97, yy, za(yy) - d), V(-2.97, yy, za(yy) - d)]
    m.loft([q(22.97, 0.022), q(2.37, 0.022)], "joint")
    for sx in (-1, 1):                        # flancs : pierres entassées
        for g in range(2, 9):                    # assises en léger fruit, blocs inégaux, sommet usé
            z0_ = -2.2 + 0.44 * g
            yy = 2.5 + r.uniform(0, 0.3)
            while yy < 22.8:
                l = r.uniform(0.5, 1.0)
                haut = za(yy + l / 2) - 0.16
                if z0_ + 0.2 < haut:
                    ext = 3.5 - 0.055 * g + r.uniform(-0.05, 0.07)
                    der = z0_ + 0.44 > haut - 0.02
                    if der:
                        usee(m, *sorted((sx * 2.8, sx * ext)), yy + 0.008, min(22.9, yy + l) - 0.008, z0_, min(z0_ + 0.43, haut), r, "pierre", 0.35)
                    else:
                        m.boite(tuple(min(a, b) for a, b in zip((sx * 2.8, yy + 0.008, z0_), (sx * ext, min(22.9, yy + l) - 0.008, z0_ + 0.428))), tuple(max(a, b) for a, b in zip((sx * 2.8, yy + 0.008, z0_), (sx * ext, min(22.9, yy + l) - 0.008, z0_ + 0.428))), "pierre")
                yy += l
    ob = fini(m, [((-0.01, 3.0, -2.2), (0.01, 3.1, -2.1))])
    retirer(ob, lambda c, n, t: (abs(c.x) < 2.99 and n.z < 0.5 and c.y < 22.9 and ("pierre" in t or "claire" in t) and abs(c.x) < 2.79) or ("pierre" in t and n.z < -0.5) or ("joint" in t and n.z < 0.5))
    c = C.Maillage("c")
    q = lambda yy: [V(-3, yy, -2.2), V(3, yy, -2.2), V(3, yy, za(yy)), V(-3, yy, za(yy))]
    c.loft([q(23.0), q(3.0), q(2.362)], "pierre")
    bpy.data.objects.remove(cols["port_chaussee"], do_unlink=True)
    cols["port_chaussee"] = c.objet(materiaux=mats); cols["port_chaussee"].name = "port_chaussee_col"; cols["port_chaussee"].hide_render = True
    return ob


def corde(m, P, L, r, cotes=8):
    """Peau ronde et lisse ; les torons sont peints dans la tuile « corde_torsadee », déroulée le long de la corde (UV propres)."""
    if not hasattr(m, "cordes"):
        m.cordes = []
    secs = []
    for k, p in enumerate(P):
        d = (P[min(k + 1, len(P) - 1)] - P[max(k - 1, 0)]).normalized()
        u = d.cross(V(0, 0, 1) if abs(d.z) < 0.95 else V(1, 0, 0)).normalized(); w = u.cross(d)
        secs.append([p + (u * math.cos(math.tau * i_ / cotes) + w * math.sin(math.tau * i_ / cotes)) * r for i_ in range(cotes)])
    for i_ in range(len(secs) - 1):
        for j_ in range(cotes):
            j2 = (j_ + 1) % cotes
            m.cordes.append([(secs[i_][j_], (j_ / cotes, L[i_])), (secs[i_][j2], ((j_ + 1) / cotes, L[i_])), (secs[i_ + 1][j2], ((j_ + 1) / cotes, L[i_ + 1])), (secs[i_ + 1][j_], (j_ / cotes, L[i_ + 1]))])
    m.loft(secs, "corde")
    CORDES.setdefault(m.nom, []).extend(m.cordes); m.cordes = []


CORDES = {}


def main_courante(m, pts, r=0.035, pas=0.26, noeuds=True):
    """Cordage à trois torons : trois brins tordus autour d'une courbe lissée, et un nœud (tours serrés) à chaque attache."""
    P = []                                    # courbe lissée (Catmull-Rom)
    n = len(pts)
    for k in range(n - 1):
        a, b, c, d = pts[max(0, k - 1)], pts[k], pts[k + 1], pts[min(n - 1, k + 2)]
        q = max(3 if noeuds else 1, int((c - b).length / 0.22))
        for i_ in range(q):
            t = i_ / q
            P.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3))
    P.append(pts[-1].copy())
    L = [0.0]
    for a, b in zip(P, P[1:]):
        L.append(L[-1] + (b - a).length)
    corde(m, P, L, r)
    if noeuds:
        for k in (0, len(P) - 1):
            d = (P[1] - P[0] if k == 0 else P[-1] - P[-2]).normalized()
            for t in (0.02, 0.08):
                c = P[k] + d * (t if k == 0 else -t)
                u = d.cross(V(0, 0, 1) if abs(d.z) < 0.95 else V(1, 0, 0)).normalized(); w = u.cross(d)
                m.tube([c + (u * math.cos(math.tau * i_ / 8) + w * math.sin(math.tau * i_ / 8)) * r * 1.4 + d * 0.02 * i_ / 8 for i_ in range(9)], r * 0.6, 5, "corde")


def port_ponton():
    """Ponton flottant de 6 × 4 m (dessus à 0,55 m) sur six barriques, deux pieux de guidage, rampe à tasseaux depuis le quai."""
    r = random.Random(221)
    m = C.Maillage("port_ponton")
    x0, x1, y0, y1, zt = 36.0, 42.0, -7.2, -3.2, 0.55
    x = x0
    while x < x1 - 0.01:
        l = r.uniform(0.22, 0.34); xb = x1 if x1 - (x + l) < 0.15 else x + l
        m.boite((x + 0.006, y0 - r.uniform(0, 0.07), zt - 0.07), (xb - 0.006, y1 + r.uniform(0, 0.07), zt - r.uniform(0, 0.015)), "bois")
        x = xb
    for y in (y0 + 0.25, (y0 + y1) / 2, y1 - 0.25):
        m.boite((x0 + 0.05, y - 0.09, zt - 0.27), (x1 - 0.05, y + 0.09, zt - 0.075), "bois")
    for (cx, cy) in [(x_, y_) for x_ in (x0 + 0.9, (x0 + x1) / 2, x1 - 0.9) for y_ in (y0 + 0.95, y1 - 0.95)]:      # barriques couchées
        pr = [(-0.5, 0.24), (-0.44, 0.27), (-0.2, 0.325), (0.0, 0.34), (0.2, 0.325), (0.44, 0.27), (0.5, 0.24)]
        m.tube([V(cx, cy + t, zt - 0.62) for (t, _) in pr], [q for (_, q) in pr], 10, "meuble")
        for (t, q) in ((-0.36, 0.3), (-0.12, 0.342), (0.12, 0.342), (0.36, 0.3)):
            m.tube([V(cx, cy + t - 0.03, zt - 0.62), V(cx, cy + t + 0.03, zt - 0.62)], q, 10, "metal")
    for (px, py) in ((x0 - 0.2, y0 + 0.5), (x1 + 0.22, y0 + 0.5), (x1 + 0.22, y1 - 0.5)):      # pieux, têtes usées, colliers de corde
        m.tube([V(px, py, -2.6), V(px, py, 1.5), V(px + 0.02, py, 1.62), V(px, py, 1.68)], [0.17, 0.155, 0.14, 0.06], 10, "bois")
        for z in (0.62, 0.68, 0.74):
            m.tube([V(px + 0.185 * math.cos(math.tau * k / 14), py + 0.185 * math.sin(math.tau * k / 14), z + 0.004 * k) for k in range(15)], 0.028, 5, "cordage")
    # rampe : du quai (x 34, bord sud y -2,36, 1,8 m) au ponton, le long du quai
    a, b = V(33.0, -3.05, QZ - 0.02), V(37.4, -3.75, zt + 0.02)
    t = V(0, 1, 0)
    # petit palier en porte-à-faux contre le quai
    m.boite((32.2, -3.75, QZ - 0.1), (33.2, -2.37, QZ - 0.004), "bois")
    for yy in (-3.6, -2.55):
        m.boite((32.3, yy - 0.06, QZ - 0.55), (33.1, yy + 0.06, QZ - 0.101), "bois")
    a, b = V(33.205, -3.35, QZ - 0.004), V(37.4, -3.75, zt + 0.075)
    d = b - a
    for k in range(4):
        o0, o1 = -0.5 + k * 0.25 + 0.005, -0.5 + (k + 1) * 0.25 - 0.005
        m.loft([[p + V(0, o0, -0.06), p + V(0, o1, -0.06), p + V(0, o1, 0), p + V(0, o0, 0)] for p in (b, a)], "bois")
    n = 13
    for k in range(1, n):
        p = a + d * (k / n)
        m.boite((p.x - 0.025, p.y - 0.47, p.z - 0.004), (p.x + 0.025, p.y + 0.47, p.z + 0.02), "reparation")
    ob = fini(m, [((x0, y0, zt - 0.3), (x1, y1, zt)), ((32.2, -3.85, QZ - 0.2), (33.205, -2.37, QZ)), ((x0 - 0.37, y0 + 0.33, -2.6), (x0 - 0.03, y0 + 0.67, 1.6)), ((x1 + 0.05, y0 + 0.33, -2.6), (x1 + 0.39, y0 + 0.67, 1.6)), ((x1 + 0.05, y1 - 0.67, -2.6), (x1 + 0.39, y1 - 0.33, 1.6))])
    c = C.Maillage("c")
    c.loft([[p + V(0, -0.5, -0.2), p + V(0, 0.5, -0.2), p + V(0, 0.5, 0), p + V(0, -0.5, 0)] for p in (b, a)], "bois")
    bm = bmesh.new(); bm.from_mesh(cols["port_ponton"].data); o2 = c.objet(materiaux=mats); bm.from_mesh(o2.data); bm.to_mesh(cols["port_ponton"].data); bm.free()
    bpy.data.objects.remove(o2, do_unlink=True)
    return ob


def port_embarquement():
    """Escalier de bois sur le quai (14 marches de 17,5 cm, 1,7 m de large), palier, passerelle à tasseaux par-dessus le pavois."""
    r = random.Random(207)
    m = C.Maillage("port_embarquement")
    n, pas = 14, 0.32
    h = (QH - QZ) / n
    ya, yb = -1.7, 0.0
    x0 = EX - 0.9 - n * pas
    for k in range(n):
        xa, z = x0 + k * pas, QZ + (k + 1) * h
        e = r.uniform(0, 0.006)
        m.boite((xa + 0.055, ya + 0.07, z - 0.05), (xa + pas + 0.035, yb - 0.07, z - e), "bois")
        m.boite((xa, ya + 0.07, z - 0.05), (xa + 0.054, yb - 0.07, z - e - 0.003), "reparation")      # nez de marche, usé clair
    for y in (ya, yb - 0.07):                 # limons découpés : planche inclinée, posée sur une semelle
        d = V(n * pas, 0, n * h).normalized(); nn = V(-d.z, 0, d.x)
        a, b = V(x0 - 0.02, y, QZ + 0.02), V(x0 + n * pas, y, QH)
        m.loft([[a + V(0, t, 0) - nn * 0.0, a + V(0.25, t, 0), b + V(0.0, t, -0.2), b + V(0, t, 0.04), a + V(0, t, 0.2)] for t in (0.07, 0.0)], "bois")
    xs = [EX - 0.86, EX + 0.86]
    for x in xs:                              # poteaux du palier, croix de Saint-André
        for y in (ya + 0.07, yb - 0.07):
            m.boite((x - 0.07, y - 0.07, QZ), (x + 0.07, y + 0.07, QH + 1.05), "bois")
            m.loft([[V(x + a_, y + b_, z_) for (a_, b_) in ((-t, -t), (t, -t), (t, t), (-t, t))] for (t, z_) in ((0.09, QH + 1.05), (0.09, QH + 1.1), (0.02, QH + 1.18))], "boiserie")
    for y in (ya + 0.07, yb - 0.07):
        for (za, zb) in ((QZ + 0.2, QH - 0.35), (QH - 0.35, QZ + 0.2)):
            m.tube([V(xs[0], y, za), V(xs[1], y, zb)], 0.045, 6, "bois")
        m.boite((xs[0], y - 0.05, QH - 0.22), (xs[1], y + 0.05, QH - 0.06), "bois")
    for x in xs:
        m.boite((x - 0.05, ya, QH - 0.24), (x + 0.05, yb, QH - 0.08), "bois")
    x = EX - 0.9
    while x < EX + 0.9 - 0.01:                # plancher du palier, dans le sens de la marche vers le navire
        l = r.uniform(0.2, 0.26); xb = EX + 0.9 if EX + 0.9 - (x + l) < 0.12 else x + l
        m.boite((x, ya, QH - 0.06), (xb - 0.008, yb, QH - r.uniform(0, 0.006)), "bois")
        x = xb
    for k in range(6):                        # passerelle : 6 bordages, tasseaux, longerons
        xa = EX - 0.75 + k * 0.25
        m.boite((xa + 0.006, -3.3, QH - 0.055), (xa + 0.244, ya - 0.006, QH - r.uniform(0, 0.006)), "bois")
    for x in (EX - 0.6, EX + 0.56):
        m.boite((x, -3.3, QH - 0.15), (x + 0.06, ya - 0.006, QH - 0.056), "bois")
    for k in range(4):
        m.boite((EX - 0.72, -1.95 - k * 0.38, QH - 0.004), (EX + 0.72, -1.91 - k * 0.38, QH + 0.022), "reparation")
    for x in (EX - 0.79, EX + 0.79):          # chandeliers et filières de la passerelle
        for yy in (-1.85, -2.85):
            m.tube([V(x, yy, QH - 0.1), V(x, yy, QH + 1.0)], 0.03, 6, "metal")
        for z in (QH + 0.96, QH + 0.5):
            main_courante(m, [V(x + (0.06 if x < EX else -0.06), ya + 0.07, z + 0.02), V(x, -1.85, z), V(x, -2.35, z - 0.05), V(x, -2.85, z)], 0.022)
    for z in (QH + 0.96, QH + 0.5):           # garde-corps du palier : est et nord (pas devant l'escalier ni la passerelle)
        main_courante(m, [V(xs[1], yb - 0.07, z), V(xs[1], (ya + yb) / 2, z - 0.05), V(xs[1], ya + 0.07, z)])
        main_courante(m, [V(xs[0], yb - 0.07, z), V(EX, yb - 0.07, z - 0.05), V(xs[1], yb - 0.07, z)])
    for y in (ya + 0.035, yb - 0.035):        # rampes de corde le long de l'escalier
        for xx, zz in ((x0 + 0.1, QZ), (x0 + n * pas / 2, QZ + (QH - QZ) / 2)):
            m.boite((xx - 0.05, y - 0.05, zz), (xx + 0.05, y + 0.05, zz + 1.15), "bois")
        pts = [V(x0 + 0.1, y, QZ + 1.05), V(x0 + n * pas * 0.25, y, QZ + (QH - QZ) * 0.25 + 0.93), V(x0 + n * pas / 2, y, QZ + (QH - QZ) / 2 + 1.05), V(x0 + n * pas * 0.75, y, QZ + (QH - QZ) * 0.75 + 0.93), V(xs[0], y, QH + 0.98)]
        main_courante(m, pts)
    ob = fini(m, [((EX - 0.9, ya, QH - 0.15), (EX + 0.9, yb, QH)), ((EX - 0.8, -3.3, QH - 0.12), (EX + 0.8, ya, QH)),
                  ((EX + 0.83, ya, QH), (EX + 0.9, yb, QH + 1.0)), ((EX - 0.9, yb - 0.1, QH), (EX + 0.9, yb - 0.03, QH + 1.0)),
                  ((EX - 0.82, -2.95, QH), (EX - 0.76, ya, QH + 1.0)), ((EX + 0.76, -2.95, QH), (EX + 0.82, ya, QH + 1.0)),
                  ((EX - 0.95, ya, QZ), (EX - 0.79, ya + 0.14, QH + 1.0)), ((EX - 0.95, yb - 0.14, QZ), (EX - 0.79, yb, QH + 1.0)),
                  ((x0 + 0.03, ya - 0.0, QZ), (x0 + 0.17, ya + 0.07, QZ + 1.1)), ((x0 + 0.03, yb - 0.07, QZ), (x0 + 0.17, yb, QZ + 1.1))])
    c = C.Maillage("c")
    q = lambda x, z: [V(x, yb, z), V(x, ya, z), V(x, ya, z + 0.01), V(x, yb, z + 0.01)]
    c.loft([[V(x0 - 0.15, yb, QZ - 0.05), V(x0 - 0.15, ya, QZ - 0.05), V(x0 - 0.15, ya, QZ - 0.02), V(x0 - 0.15, yb, QZ - 0.02)], [V(EX - 0.88, yb, QZ - 0.05), V(EX - 0.88, ya, QZ - 0.05), V(EX - 0.88, ya, QH), V(EX - 0.88, yb, QH)]], "bois")
    bm = bmesh.new(); bm.from_mesh(cols["port_embarquement"].data); o2 = c.objet(materiaux=mats); bm.from_mesh(o2.data); bm.to_mesh(cols["port_embarquement"].data); bm.free()
    bpy.data.objects.remove(o2, do_unlink=True)
    return ob


def port_marches_bord():
    """Marches posées à bord : du palier intérieur (contre le pavois) au pont, le long du bord. Origine : celle du navire (x travers
    tribord, y vers l'avant, z=0 la flottaison)."""
    m = C.Maillage("port_marches_bord")
    r = random.Random(211)
    pont, ya = 2.96, 4.6                      # EMB_Z = -4,6 → y = 4,6
    for k in range(6):
        pass
    x = 1.88
    while x < 2.73:
        m.boite((x, ya - 0.75, QH - 0.05), (x + 0.207, ya + 0.75, QH - r.uniform(0, 0.005)), "bois"); x += 0.215
    n = 8
    h = (QH - pont) / n
    for k in range(n - 1):
        z = QH - (k + 1) * h; yb = ya - 0.76 - k * 0.3
        e = r.uniform(0, 0.005)
        m.boite((1.95, yb - 0.27, z - 0.045), (2.74, yb, z - e), "bois")
        m.boite((1.95, yb - 0.325, z - 0.045), (2.74, yb - 0.271, z - e - 0.003), "reparation")
    for x in (1.88, 2.74):
        m.loft([[V(x + t, ya - 0.76, QH - 0.02), V(x + t, ya - 0.76, QH - 0.25), V(x + t, ya - 0.76 - n * 0.3 + 0.25, pont + 0.005), V(x + t, ya - 0.76 - n * 0.3, pont + 0.005), V(x + t, ya - 0.76 - n * 0.3, pont + 0.12)] for t in (0.0, 0.06)], "bois")
    for (x, y) in ((1.9, ya + 0.72), (1.9, ya - 0.72), (2.72, ya + 0.72)):
        m.boite((x - 0.045, y - 0.045, pont + 0.005), (x + 0.045, y + 0.045, QH + (0.98 if x < 2 or y > ya else 0)), "bois")
    for z in (QH + 0.9, QH + 0.45):
        main_courante(m, [V(1.9, ya - 0.72, z), V(1.9, ya, z - 0.05), V(1.9, ya + 0.72, z)], 0.026)
        main_courante(m, [V(1.9, ya + 0.72, z), V(2.31, ya + 0.72, z - 0.03), V(2.72, ya + 0.72, z)], 0.026)
    m.boite((1.86, ya - n * 0.3 - 0.6, pont + 0.005), (1.94, ya - n * 0.3 - 0.52, pont + 1.0), "bois")
    main_courante(m, [V(1.9, ya - 0.72, QH + 0.9), V(1.9, ya - 0.72 - (n * 0.3 - 0.16) / 2, (QH + pont) / 2 + 0.83), V(1.9, ya - n * 0.3 - 0.56, pont + 0.95)], 0.026)
    ob = fini(m, [((1.86, ya - 0.76, QH - 0.1), (2.95, ya + 0.76, QH)), ((1.85, ya - 0.76, QH), (1.92, ya + 0.76, QH + 0.95)), ((1.86, ya + 0.69, QH), (2.95, ya + 0.76, QH + 0.95))])
    c = C.Maillage("c")
    c.loft([[V(1.88, ya - 0.74, pont - 0.03), V(2.95, ya - 0.74, pont - 0.03), V(2.95, ya - 0.74, QH + 0.003), V(1.88, ya - 0.74, QH + 0.003)],
            [V(1.88, ya - 0.76 - n * 0.3, pont - 0.03), V(2.95, ya - 0.76 - n * 0.3, pont - 0.03), V(2.95, ya - 0.76 - n * 0.3, pont), V(1.88, ya - 0.76 - n * 0.3, pont)]], "bois")
    bm = bmesh.new(); bm.from_mesh(cols["port_marches_bord"].data); o2 = c.objet(materiaux=mats); bm.from_mesh(o2.data); bm.to_mesh(cols["port_marches_bord"].data); bm.free()
    bpy.data.objects.remove(o2, do_unlink=True)
    return ob


def port_bitte():
    """Bitte d'amarrage : pieu de bois cerclé, cordage lové au pied."""
    m = C.Maillage("port_bitte")
    m.tube([V(0, 0, 0.002), V(0, 0, 0.55), V(0, 0, 0.62), V(0, 0, 0.72), V(0, 0, 0.76)], [0.17, 0.16, 0.2, 0.2, 0.14], 12, "bois")
    m.tube([V(0, 0, 0.3), V(0, 0, 0.36)], 0.175, 12, "metal")
    pts = []
    for k in range(43):
        a = k * math.tau / 14; rr = 0.27 + 0.004 * (k % 14) + 0.0 * k
        pts.append(V(0.75 + rr * math.cos(a), rr * math.sin(a), 0.038 + 0.062 * (k / 14)))
    main_courante(m, pts, 0.03, 0.17, False)
    return fini(m, [((-0.18, -0.18, 0), (0.18, 0.18, 0.75))])


garde = {"phare_chambranle", "phare_porte", "phare_lanterne", "ruine_arche", "ruine_colonne_cassee"}
for n_ in list(pieces):
    if n_ not in garde:
        bpy.data.objects.remove(pieces.pop(n_), do_unlink=True); bpy.data.objects.remove(cols.pop(n_), do_unlink=True)
parchemin("carte_morceau_1", 1); parchemin("carte_morceau_2", 2); phare_dessus()
for k in range(5):
    phare_module("phare_fut_%d" % k, k == 0, k)
mur_ruine("ruine_mur_b", 101, [(0, 5.6), (0.8, 5.2), (1.7, 2.0), (2.2, 1.3), (2.9, 3.4), (4, 4.6)])       # brèche en V
mur_ruine("ruine_mur_c", 102, [(0, 4.4), (0.9, 6.6), (1.8, 6.2), (2.6, 4.7), (3.3, 5.2), (4, 5.9)])
mur_ruine("ruine_mur_d", 103, [(0, 5.4), (0.7, 3.0), (1.6, 2.4), (2.6, 1.2), (3.4, 1.7), (4, 3.0)])       # pan presque tombé
pied(); ruine_fenetre_b()
port_quai(); port_chaussee(); port_embarquement(); port_marches_bord(); port_bitte(); port_ponton()
ruine_angle(); ruine_fenetre(); clocher(); sol_nef(); crypte(); dalle(); banc_nef()
PEINT = "--peint" in args
TEX = os.path.join(ICI, "..", "..", "..", "jeux", "carte-dechiree", "blender", "textures")
if PEINT:
    sys.path.insert(0, ICI)
    import peindre_kit
    peindre_kit.CORDES = CORDES
    rap["cuissons_vides"] = peindre_kit.peindre(pieces, TEX)
    rap["faces_noires"] = {k: v for k, v in peindre_kit.NOIRES.items() if v[0]}
    rap["faces_reprises"] = peindre_kit.REPRISES
    print("B9 faces noires :", rap["faces_noires"], "reprises :", {k: v for k, v in peindre_kit.REPRISES.items() if v})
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
    pose("phare_fut_%d" % k, 0, 0, k * H)
pose("phare_lanterne", 0, 0, 5 * H); pose("phare_plancher", 0, 0, 5 * H)
pose("phare_chambranle", 0, 0, 0, math.degrees(ap))
bph = pose("phare_porte", 0, 0, 0)
bph_base = Matrix.Rotation(ap, 4, "Z") @ Matrix.Translation((3.075, -0.92, 0))
bph.matrix_world = bph_base
pup = pose("phare_pupitre", 0, 2.1, 5 * H, 180)
carte1 = pose("carte_morceau_1", 0, 2.1, 5 * H + 1.075, 180)
carte1.matrix_world = Matrix.Translation((0, 2.1, 5 * H + 1.053)) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Rotation(math.atan2(0.11, 0.4), 4, "X") @ Matrix.Translation((0, 0, 0))
PHARE = list(inst); inst.clear()
# léger croche : au-dessus du rez-de-chaussée, le fût se courbe vers l'est (50 cm à la galerie)
COURBE = lambda z: 0.5 * (max(0.0, z - H) / (4 * H)) ** 2
COLDEF = {}
bpy.context.view_layer.update()


def courber(me, M):
    me = me.copy(); inv = M.inverted()
    for v in me.vertices:
        w = M @ v.co; w.x += COURBE(w.z); v.co = inv @ w
    return me


for o in PHARE:
    if o is carte1:
        o.matrix_world = Matrix.Translation((COURBE(o.matrix_world.translation.z), 0, 0)) @ o.matrix_world
    elif o.matrix_world.translation.z > 1:
        COLDEF[o.name] = courber(cols[o["piece"]].data, o.matrix_world); o.data = courber(o.data, o.matrix_world)
bpy.context.view_layer.update()
# ---- chapelle (dedans : x 0..24, y 0..12 ; façade à l'ouest)
for (k, nom_) in enumerate(("ruine_mur_c", "ruine_fenetre", "ruine_mur_b", "ruine_fenetre_b", "ruine_mur_d", "ruine_fenetre")):
    pose(nom_, 4 * k, -1, 0)                                                     # mur sud (parement vers -y)
for (k, nom_) in enumerate(("ruine_arche", "ruine_fenetre", "ruine_mur_d", "ruine_fenetre_b", "ruine_mur_b", "ruine_mur_c")):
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
for (x, y, a) in ((9.6, 0.02, 0), (16.5, 0.02, 0), (17.5, 11.98, 180), (23.98, 2.5, 90), (12.9, 11.98, 180), (12.2, -1.1, 180), (20.5, -1.1, 180), (16.0, 13.1, 0)):
    pose("ruine_pied", x, y, 0, a)
pose("ruine_pied", 25.1, 5.0, 0, -90)
pose("ruine_colonne_cassee", 12.4, 9.4, 0); pose("ruine_colonne_cassee", 20.8, 2.0, 0, 70)
carte2 = pose("carte_morceau_2", XC + 6.2, 6.0, ZC + 0.953)
CHAP = list(inst); inst.clear()
bpy.context.view_layer.update()


for k in range(7):
    pose("port_quai", -35 + 10 * k, 0, 0)
pose("port_chaussee", 0, 0, 0); pose("port_embarquement", 0, 0, 0); pose("port_ponton", 0, 0, 0)
mb = pose("port_marches_bord", 0, -120, 0)
for x in (-26, -15, 6, 17, 27):
    pose("port_bitte", x, -1.35, QZ)
PORT = list(inst); inst.clear()
bpy.context.view_layer.update()


def verif(nom, objs):
    inst[:] = objs
    r_ = chevauchements(objs)
    inst.clear()
    rap[nom + "_chevauchements"] = r_
    print("B9", nom, "chevauchements :", len(r_), dict(list(r_.items())[:12]))


verif("phare", PHARE); verif("chapelle", CHAP); verif("port", PORT)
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
pt = lambda r_, a, z: (r_ * math.cos(a) + COURBE(z), r_ * math.sin(a), z)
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
tem = {"corps dans le mur de la nef": len(passage([(2, 6, 0), (2, -0.5, 0)], CHAP)), "corps dans un pilier": len(passage([(XC + 2.2, 4.2, ZC), (XC + 2.3, 4.2, ZC)], CHAP)), "corps dans le pupitre": len(passage([(0.5, 1.5, 5 * H), (0.5, 2.1, 5 * H)], PHARE))}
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
                  "phare_tete_sous_plancher": rayon(pt(1.7, math.radians(142) - 0.15, 4 * H + 2.0), (0, 0, 1))}
print("B9 MESURES", rap["mesures"])


# =========================================================================================== export (atlas, allègement, collision)
def exporter(nom, objs, mobiles, col_objs):
    """mobiles : {objet: (nom, extras)} ; col_objs : pièces → collision du kit."""
    noms_p = sorted({o["piece"] for o in objs}, key=lambda n: (-(peindre_kit.TAILLES.get(n, 1024) if PEINT else 1024), n))
    U = 512
    ta = {n: (peindre_kit.TAILLES.get(n, 1024) if PEINT else 1024) // U for n in noms_p}
    aire = sum(t * t for t in ta.values())
    NU = 4
    while True:                               # quadrillage de cases de 512 : la plus petite image où tout tient
        occ, case = set(), {}
        ok = NU * NU >= aire
        for n in noms_p if ok else ():
            t = ta[n]
            pos = next(((x, y) for y in range(0, NU - t + 1, t) for x in range(0, NU - t + 1, t) if not any((x + a, y + b) in occ for a in range(t) for b in range(t))), None)
            if pos is None:
                ok = False
                break
            case[n] = pos
            occ |= {(pos[0] + a, pos[1] + b) for a in range(t) for b in range(t)}
        if ok:
            break
        NU += 2
    NA = NU * U
    atlas = np.ones((NA, NA, 4), dtype=np.float32) * 0.5
    for n in noms_p:
        if PEINT:
            px_ = ta[n] * U
            im = bpy.data.images.load(os.path.join(TEX, "kit", "kit_%s_lumiere.png" % n)); im.colorspace_settings.name = "Non-Color"
            if im.size[0] != px_:
                im.scale(px_, px_)
            cx, cy = case[n]
            atlas[cy * U:cy * U + px_, cx * U:cx * U + px_] = np.array(im.pixels[:], dtype=np.float32).reshape(px_, px_, 4)
    par = {}

    def prep(o, monde):
        t = o.data.copy()
        if monde:
            t.transform(o.matrix_world)
        if PEINT:
            cx, cy = case[o["piece"]]
            for l in t.uv_layers["lumiere"].data:
                t_ = ta[o["piece"]]
                l.uv = ((cx + t_ * min(1, max(0, l.uv[0]))) / NU, (cy + t_ * min(1, max(0, l.uv[1]))) / NU)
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
    dirs = [Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) for e in (0.15, 0.6, 1.1, 1.4) for a in [k * math.tau / 10 for k in range(10)]] + [Vector((0, 0, 1))]
    morts = []
    ijoint = {k for k, mt in enumerate(mts) if "joint" in mt.name}
    bary = [(a / 14.0, b / 14.0) for a in range(1, 14) for b in range(1, 14 - a)]

    def echantillon(f):
        if f.material_index not in ijoint:
            return [f.calc_center_median()] + [f.calc_center_median().lerp(v.co, 0.85) for v in f.verts]
        A, B, C_ = (v.co for v in f.verts)
        return [A + (B - A) * x + (C_ - A) * y for (x, y) in bary]

    for f in bm.faces:
        n = f.normal
        if n.length < 0.5:
            morts.append(f); continue
        tq = n.to_track_quat("Z", "Y").to_matrix(); c = f.calc_center_median()
        if not any(tb.ray_cast(q + n * 0.0015, tq @ d, 0.10)[0] is None for q in echantillon(f) for d in dirs):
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
    md = lod.modifiers.new("d", "DECIMATE"); md.ratio = min(1.0, max(0.75, 0.5 * len(me.polygons) / max(1, len(lod.data.polygons)))); bpy.ops.object.modifier_apply(modifier="d")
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
        t = COLDEF.get(o.name, cols[o["piece"]].data).copy(); t.transform(o.matrix_world); bm.from_mesh(t)
    mc = bpy.data.meshes.new(nom + "_collision"); bm.to_mesh(mc); bm.free(); mc.materials.clear()
    ob_c = bpy.data.objects.new(nom + "_collision", mc); sc.collection.objects.link(ob_c); ob_c.hide_render = True
    exp.append(ob_c)
    if PEINT:
        ia = bpy.data.images.new("atlas_" + nom, NA, NA); ia.colorspace_settings.name = "Non-Color"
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
                "materiaux": len(par), "atlas_px": NA, "collision_triangles": sum(len(p.vertices) - 2 for p in mc.polygons)}
    par_piece = {}
    for o in objs:
        par_piece[o["piece"]] = par_piece.get(o["piece"], 0) + sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("B9 TRI PIECES", nom, dict(sorted(par_piece.items(), key=lambda t: -t[1])[:8]))
    print("B9 EXPORT", nom, rap[nom])
    tc = [type("O", (), {"name": "col", "data": mc, "matrix_world": Matrix.Identity(4)})()]
    return tc, ob, lod


bph.matrix_world = bph_base; dl.matrix_world = d0; bpy.context.view_layer.update()
tcp, ph_o, ph_l = exporter("phare_complet", PHARE, {bph: ("phare_battant", {"charniere_axe": [0.0, 1.0, 0.0], "butee_deg": 90.0}), carte1: ("carte_morceau_1", {"objet": "morceau_1"})},
                           [o for o in PHARE if o not in (bph, carte1)])
tcc, ch_o, ch_l = exporter("chapelle_complete", CHAP, {dl: ("chapelle_dalle", {"glisse_axe": [0.0, 0.0, -1.0], "course_m": 2.6}), carte2: ("carte_morceau_2", {"objet": "morceau_2"})},
                           [o for o in CHAP if o not in (dl, carte2)])
def arrete(t, o_, d_):
    p_ = o_
    for _ in range(80):
        h = t.ray_cast(p_ + d_ * 1e-5, d_)
        if h[0] is None:
            return False
        if h[1].dot(d_) < 0:
            return True
        p_ = h[0]
    return False


def fuites(ob, extra, origines, permis, nom):
    t = [BVHTree.FromPolygons([o.matrix_world @ v.co for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons]) for o in [ob] + extra]
    r_ = random.Random(11); n_ = 0; ex = []
    for k in range(20000):
        o_ = Vector(origines[k % len(origines)]); d_ = Vector((r_.gauss(0, 1), r_.gauss(0, 1), r_.gauss(0, 1))).normalized()
        if all(not arrete(x, o_, d_) for x in t) and not permis(o_, d_):
            n_ += 1; ex.append(([round(v, 1) for v in o_], [round(v, 2) for v in d_]))
    rap["fuites_export_" + nom] = n_
    print("B9 FUITES maillage exporté", nom, n_, "sur 20000", ex[:3])


def sort_haut(o_, d_):      # sort par la lanterne (ou par le bas, où le sol de l'île ferme)
    if d_.z < 0:
        return (o_ + d_ * (o_.z / max(1e-6, -d_.z))).xy.length < 2.8
    t_ = (2.6 - math.hypot(o_.x, o_.y)) / max(1e-6, math.hypot(d_.x, d_.y))
    return o_.z + d_.z * t_ > 5 * H - 0.3


bph.matrix_world = bph_base; bpy.context.view_layer.update()
fuites(ph_o, [bph], [pt(1.7, a, z) for z in (2.2, 6.5, 10.8, 15.6, 19.5) for a in (0.4, 2.0, 3.6, 5.2)], sort_haut, "phare")
mb.matrix_world = Matrix.Identity(4); bpy.context.view_layer.update()
tcq, po_o, po_l = exporter("port_complet", PORT, {mb: ("marches_bord", {"objet": "marches_bord"})}, [o for o in PORT if o is not mb])
mb.matrix_world = Matrix.Translation((0, -120, 0)); bpy.context.view_layer.update()
QUAI_P = [(-34, 1.0, QZ), (-11.5, -0.85, QZ)] + [(EX - 0.9 - 14 * 0.32 + (k + 0.5) * 0.32, -0.85, QZ + (k + 1) * (QH - QZ) / 14) for k in range(14)] + [(EX, -0.85, QH), (EX, -3.0, QH)]
PONT_P = [(30, 1.0, QZ), (32.6, -3.0, QZ), (33.1, -3.3, QZ), (35.2, -3.55, 1.17), (37.6, -4.2, 0.55), (39, -5.2, 0.55)]
CHAUS = [(0, 22.0, 0.45), (0, 12, 1.2), (0, 4.0, QZ), (0, 1.2, QZ), (14, 1.2, QZ)]
for nm_, pp_ in (("port_embarquement", QUAI_P), ("port_chaussee", CHAUS), ("port_ponton", PONT_P)):
    rap["passage_" + nm_] = passage(pp_, PORT); print("B9 PASSAGE", nm_, len(rap["passage_" + nm_]), rap["passage_" + nm_][:4])
    t_ = passage(pp_, tcq); print("B9 PASSAGE collision", nm_, len(t_), t_[:3])
for n_, (p_, o_) in PARC.items():
    t_ = passage(p_, tcp if o_ is PHARE else tcc)
    rap["passage_collision_" + n_] = t_
    print("B9 PASSAGE collision", n_, len(t_), t_[:2])
json.dump(rap, open(RAPPORT, "w", encoding="utf-8"), ensure_ascii=False, indent=2)

# =========================================================================================== rendus
for o in list(pieces.values()) + list(cols.values()) + [ph_o, ph_l, ch_o, ch_l, po_o, po_l]:
    o.hide_render = True
for o in CHAP:
    o.location.x += 60
for o in PORT:
    o.location.x += 160
rendu.mannequin((160 + EX, -0.85, QH), -1.4, mats, "mannequin_palier"); rendu.mannequin((164, 1.0, QZ), 0.6, mats, "mannequin_quai")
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
lampe((1.9, 1.6, 5 * H + 3.0), 160, (0.9, 0.95, 1.0), 0.4)
for k in range(1, 5):
    lampe(pt(1.9, math.tau * 8.5 / 32, k * H + 2.6), 40, (0.8, 0.9, 1.0))
CAM = (("phare", (34, -24, 11), (0, 0, 13), 30), ("phare_pied", (9.5, -6.5, 2.2), (1.5, -0.6, 1.9), 28), ("phare_dedans", pt(2.2, 2.4, 9 + 4.0), pt(1.9, 1.2, 9 + 3.2), 14),
       ("phare_lanterne", (2.45, 1.0, 5 * H + 1.85), (0.1, 1.15, 5 * H + 1.45), 17), ("chapelle", (60 - 22, -20, 13), (72, 6, 3), 30), ("chapelle_nef", (60 + 0.8, 6, 1.7), (80, 6, 1.6), 22),
       ("chapelle_dalle", (60 + 9.5, 3.0, 3.4), (77, 7.0, 0.2), 26), ("crypte", (60 + XC + 0.5, 6, ZC + 1.65), (60 + XC + 6, 6, ZC + 1.1), 18), ("port_embarquement", (160 - 13, -9.5, 4.6), (160 - 5.6, -1.2, 3.0), 30), ("port_chaussee", (160 + 9, 26, 5), (160, 6, 1.0), 26), ("port_palier", (160 - 6.8, 1.6, 5.9), (160 - 4.6, -2.2, 4.4), 24), ("port_ponton", (160 + 30, -12.5, 4.2), (160 + 37, -4.2, 0.6), 28), ("port_cordage", (160 - 3.0, 0.9, 5.55), (160 - 4.6, -0.4, 5.1), 40), ("port_bord", (160 - 3.2, -122, 6.2), (160 + 2.4, -116.4, 3.4), 26), ("chapelle_dessus", (72, 6, 60), (72, 6, 0), 45))
for (n_, p_, c_, f_) in CAM:
    sc.camera = rendu.camera("c_" + n_, p_, c_, f_)
    if n_ == "chapelle_dessus":
        sc.camera.rotation_euler = (0, 0, 0)
    sc.render.filepath = os.path.join(D_REN, n_ + ".png"); bpy.ops.render.render(write_still=True)
print("B9 fini")
