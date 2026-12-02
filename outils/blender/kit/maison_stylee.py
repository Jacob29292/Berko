# Passe « langage de formes » (polissage.md § 1 bis) sur les maisons longue et trapue : mêmes pièces, mêmes baies, même dedans que
# maisons.py, mais formes trapues et gonflées, gros biseaux, normales pondérées, et une peinture couleur cuite (dégradé,
# creux violets, arêtes crème, coups de pinceau). Remplace maison_longue.glb ; mêmes contrôles.
#   blender.exe --background --factory-startup --python maison_stylee.py -- <glb> <rendus> <rapport.json> --peint --maison=longue
import os

_ICI = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(_ICI, "maisons.py"), encoding="utf-8").read().replace("os.path.abspath(__file__)", "%r" % os.path.join(_ICI, "maisons.py"))
_i = _src.index("# =========================================================================================== les quatre maisons")
_j = _src.index("# =========================================================================================== fabrication")
exec(compile(_src[:_i], "maisons (outils)", "exec"))
assert QUI in ("longue", "trapue", "ell", "etage")
R = random.Random(777)
PORTE_HS = 2.55
sn = lambda x, y, z, g=0.0: noise.noise(Vector((x + g * 17.3, y - g * 5.1, z + g * 3.7)))


# ------------------------------------------------------------------------------------------- formes rondes
def bloc(t, coins, r, mat, jeu=0.0):
    """Bloc à huit coins quelconques (ordre : x puis y puis z croissants), toutes arêtes chanfreinées de r."""
    c = [Vector(p) + Vector((R.uniform(-jeu, jeu), R.uniform(-jeu, jeu), R.uniform(-jeu, jeu))) for p in coins]
    cen = sum(c, Vector()) / 8
    P = {}
    for i in range(8):
        vois = [i ^ 1, i ^ 2, i ^ 4]
        d = [(c[v] - c[i]) for v in vois]
        q = [min(r, 0.4 * x.length) for x in d]
        u = [x.normalized() for x in d]
        for k in range(3):      # sommet de la face perpendiculaire à l'axe k : décalé selon les deux autres
            a, b = [w for w in range(3) if w != k]
            P[(i, k)] = c[i] + u[a] * q[a] + u[b] * q[b]
    base = len(t.v); ix = {}
    for cle, p in P.items():
        ix[cle] = len(t.v); t.v.append(tuple(p))
    mi = t._m(mat)

    def face(l):
        pts = [Vector(t.v[ix[q]]) for q in l]
        n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        m_ = sum(pts, Vector()) / len(pts)
        l = [ix[q] for q in l]
        t.f.append(tuple(l if n.dot(m_ - cen) > 0 else reversed(l))); t.lisse.append(True); t.mat.append(mi)
    for k in range(3):
        a, b = [w for w in range(3) if w != k]
        for s in (0, 1):
            o = s << k
            face([(o, k), (o | 1 << a, k), (o | 1 << a | 1 << b, k), (o | 1 << b, k)])
    for k in range(3):          # arêtes parallèles à l'axe k
        a, b = [w for w in range(3) if w != k]
        for sa in (0, 1):
            for sb in (0, 1):
                i = sa << a | sb << b; j = i | 1 << k
                face([(i, a), (j, a), (j, b), (i, b)])
    for i in range(8):
        face([(i, 0), (i, 1), (i, 2)])
    return base


HERO = QUI == "longue"      # 3e saut : la qualité de chaque élément, essayée sur la maison longue
RP = random.Random(4242)


def roc(t, coins, mat, arr=0.42, eclats=3):
    """Pierre taillée : boîte subdivisée, arrondie, un peu bosselée, coins abattus par des plans (coups de ciseau)."""
    c = [Vector(p) for p in coins]
    tri = lambda u, v, w: sum((c[i] * ((u if i & 1 else 1 - u) * (v if i & 2 else 1 - v) * (w if i & 4 else 1 - w)) for i in range(8)), Vector())
    h = Vector(((c[1] - c[0]).length / 2, (c[2] - c[0]).length / 2, (c[4] - c[0]).length / 2))
    r = arr * min(h)
    T_ = (0.0, 0.2, 0.8, 1.0)
    g = RP.random() * 50
    pl = []
    for _ in range(eclats):
        k = RP.randrange(3)
        d = Vector([(RP.choice((-1, 1)) * RP.uniform(0.6, 1.0)) if q != k else RP.uniform(-0.35, 0.35) for q in range(3)])
        d = Vector((d.x / h.x, d.y / h.y, d.z / h.z)) * min(h); d.normalize()
        pl.append((d, RP.uniform(0.80, 0.93)))
    ix, mi = {}, t._m(mat)

    def som(i, j, k):
        if (i, j, k) in ix:
            return ix[(i, j, k)]
        p = Vector((2 * T_[i] - 1, 2 * T_[j] - 1, 2 * T_[k] - 1))
        q = Vector((p.x * h.x, p.y * h.y, p.z * h.z))
        n = Vector([max(-h[a] + r, min(h[a] - r, q[a])) for a in range(3)])
        d = q - n
        if d.length > r:
            q = n + d.normalized() * r
        q = q + q.normalized() * 0.07 * min(h) * noise.noise(q * (1.1 / max(0.15, min(h))) + Vector((g, g, g)))
        for (d_, lim_) in pl:
            s_ = sum(abs(d_[a]) * h[a] for a in range(3)) * lim_ - r * 0.35
            e = q.dot(d_) - s_
            if e > 0:
                q = q - d_ * e
        ix[(i, j, k)] = len(t.v)
        t.v.append(tuple(tri((q.x / h.x + 1) / 2, (q.y / h.y + 1) / 2, (q.z / h.z + 1) / 2)))
        return ix[(i, j, k)]
    cen = sum(c, Vector()) / 8
    for ax in range(3):
        for s_ in (0, 3):
            for a in range(3):
                for b in range(3):
                    l = []
                    for (da, db) in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        o = [0, 0, 0]; o[ax] = s_; o[(ax + 1) % 3] = a + da; o[(ax + 2) % 3] = b + db
                        l.append(som(*o))
                    pts = [Vector(t.v[q]) for q in l]
                    nn = (pts[1] - pts[0]).cross(pts[2] - pts[0]) + (pts[2] - pts[0]).cross(pts[3] - pts[0])
                    t.f.append(tuple(l if nn.dot(sum(pts, Vector()) / 4 - cen) > 0 else l[::-1])); t.lisse.append(True); t.mat.append(mi)


_bloc0 = bloc


ARR = 0.42


def bloc(t, coins, r, mat, jeu=0.0):
    c = [Vector(p) for p in coins]
    if HERO and mat in ("pierre", "claire") and min((c[1] - c[0]).length, (c[2] - c[0]).length, (c[4] - c[0]).length) > 0.11 and (c[4] - c[0]).length < 1.6:
        return roc(t, [p + Vector((RP.uniform(-jeu, jeu), RP.uniform(-jeu, jeu), RP.uniform(-jeu, jeu))) for p in c], mat, ARR)
    return _bloc0(t, coins, r, mat, jeu)


def boite_r(t, a, b, r, mat, jeu=0.0):
    bloc(t, [(b[0] if i & 1 else a[0], b[1] if i & 2 else a[1], b[2] if i & 4 else a[2]) for i in range(8)], r, mat, jeu)


def poutre(t, pts, w, h, r, mat, cote=(0, 1, 0)):
    """Pièce de bois courbe à section chanfreinée : pts de long en long, w selon « cote », h perpendiculaire."""
    secs = []
    for k, p in enumerate(pts):
        d = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
        u = Vector(cote); n = d.cross(u).normalized()
        e = 1.0 + 0.05 * math.sin(k * 2.3)
        bout = 0.85 if k in (0, len(pts) - 1) else 1.0
        W_, H_ = w / 2 * e * bout, h / 2 * e * bout
        secs.append([p + u * x + n * y for (x, y) in ((W_ - r, H_), (W_, H_ - r), (W_, -H_ + r), (W_ - r, -H_), (-W_ + r, -H_), (-W_, -H_ + r), (-W_, H_ - r), (-W_ + r, H_))])
    i0 = len(t.f)
    c0 = sum(secs[0], Vector()) / 8
    f0 = (secs[0][1] - secs[0][0]).cross(secs[1][0] - secs[0][0]).dot((secs[0][0] + secs[0][1]) / 2 - c0)
    t.loft(secs if f0 > 0 else [list(reversed(s)) for s in secs], mat)
    for k in range(i0, len(t.f)):
        t.lisse[k] = True


# ------------------------------------------------------------------------------------------- mur épais, évasé au pied
FRUIT = 0.24
fruit = lambda z, h: FRUIT * max(0.0, 1 - z / h) ** 1.7


def decoupe(u, v, z0, z1, trous, e=0.0):
    seg = [(u, v)]
    for (a, b, c, d, *_) in trous:
        if z1 > c + 0.01 and z0 < d - 0.01:
            seg = [q for (x, y) in seg for q in ((x, min(y, a - e)), (max(x, b + e), y)) if q[1] - q[0] > 0.14]
    return seg


def peau(t, X, Z, trous, f, mat, inverse=False):
    """Nappe continue, fermée par un dos caché (une nappe ouverte se fait retourner au recalcul des normales)."""
    mi, b0, nx_ = t._m(mat), len(t.v), len(X)
    pts = [Vector(f(x, z)) for z in Z for x in X]
    dy = 0.03 if not inverse else -0.03
    for p in pts:
        t.v.append(tuple(p))
    for p in pts:
        t.v.append((p.x, p.y + dy, p.z))
    n, vu = len(pts), {}

    def add(l):
        t.f.append(tuple(l)); t.lisse.append(True); t.mat.append(mi)
    for k in range(len(Z) - 1):
        for q in range(nx_ - 1):
            xm, zm = (X[q] + X[q + 1]) / 2, (Z[k] + Z[k + 1]) / 2
            if any(tt[0] < xm < tt[1] and tt[2] < zm < tt[3] for tt in trous):
                continue
            a = b0 + k * nx_ + q
            l = [a, a + 1, a + nx_ + 1, a + nx_]
            l = l[::-1] if inverse else l
            add(l); add([v + n for v in reversed(l)])
            for e in zip(l, l[1:] + l[:1]):
                vu[e] = vu.get(e, 0) + 1
    for (a, b) in vu:
        if (b, a) not in vu:
            add([b, a, a + n, b + n])


def mailles(A, pas=0.5):
    return [a + (b - a) * k / max(1, round((b - a) / pas)) for a, b in zip(A, A[1:]) for k in range(max(1, round((b - a) / pas)))] + [A[-1]]


# ------------------------------------------------------------------------------------------- enduit : fissures en creux, plaques tombées
from mathutils.geometry import delaunay_2d_cdt
RW = random.Random(31)


def d_seg(p, a, b):
    ab = (b[0] - a[0], b[1] - a[1]); n2 = ab[0] ** 2 + ab[1] ** 2
    k = max(0.0, min(1.0, ((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1]) / n2)) if n2 > 1e-12 else 0.0
    return math.hypot(p[0] - a[0] - ab[0] * k, p[1] - a[1] - ab[1] * k), k


def dans(p, poly):
    o = False
    for (x0, z0), (x1, z1) in zip(poly, poly[1:] + poly[:1]):
        if (z0 > p[1]) != (z1 > p[1]) and p[0] < (x1 - x0) * (p[1] - z0) / (z1 - z0) + x0:
            o = not o
    return o


def fissure(x, z, a, n, w):
    """Trait brisé qui part de (x, z) dans la direction a et s'éteint ; largeur décroissante."""
    P = [(x, z, w)]
    for k in range(n):
        a += RW.uniform(-0.75, 0.75) if k else 0
        l = RW.uniform(0.1, 0.22)
        x, z = x + math.cos(a) * l, z + math.sin(a) * l
        P.append((x, z, w * (1 - (k + 1) / n) ** 0.7 * RW.uniform(0.75, 1.15)))
    return P


def peau2(t, L, h, trous, prof, pos, fissures, plaques, bas, pas):
    """pos(x, z) : point de l'enduit ; fissures : [(x, z, largeur)] ; plaques : contours ; bas(x) : bord usé du pied (None = aucun)."""
    xs = mailles([0.0, L], pas)
    cont = [(x, 0.0) for x in xs] + [(L, z) for z in mailles([0.0, prof(L)], pas)[1:]] + [(x, prof(x)) for x in reversed(mailles([0.0, L], 0.45))][1:-1] + [(0.0, z) for z in reversed(mailles([0.0, prof(0.0)], pas)[1:])]
    pts, ar = [], []

    def ligne(l, ferme=False):
        b = len(pts); pts.extend(l)
        ar.extend((b + k, b + k + 1) for k in range(len(l) - 1))
        if ferme:
            ar.append((b + len(l) - 1, b))
    ligne(cont, True)
    for (a, b, c, d, *_) in trous:
        ligne([(x, c) for x in mailles([a, b], pas)] + [(b, z) for z in mailles([c, d], pas)[1:-1]] + [(x, d) for x in reversed(mailles([a, b], pas))] + [(a, z) for z in reversed(mailles([c, d], pas)[1:-1])], True)
    trous_ = [(a - 0.001, b + 0.001, c - 0.001, d + 0.001) for (a, b, c, d, *_) in trous]
    hors = lambda p: p[0] < 0.02 or p[0] > L - 0.02 or p[1] < 0.02 or p[1] > prof(p[0]) - 0.04 or any(a - 0.02 < p[0] < b + 0.02 and c - 0.02 < p[1] < d + 0.02 for (a, b, c, d) in trous_)
    fis = []
    for F in fissures:
        F = [q for q in F]
        k = next((i for i, q in enumerate(F) if hors(q)), len(F))
        F = F[:k]
        if len(F) < 3:
            continue
        F[-1] = (F[-1][0], F[-1][1], 0.0)
        nn = []
        for i, q in enumerate(F):
            p0, p1 = F[max(0, i - 1)], F[min(len(F) - 1, i + 1)]
            d = Vector((p1[0] - p0[0], p1[1] - p0[1])).normalized(); nn.append((-d.y, d.x))
        for s_ in (-1, 0, 1):
            l = [(q[0] + s_ * n[0] * q[2], q[1] + s_ * n[1] * q[2]) for q, n in zip(F, nn)]
            ligne(l if s_ == 0 else l[:-1] + [(F[-1][0], F[-1][1])])
        fis.append(F)
    pla = []
    for P in plaques:
        cx, cz = sum(q[0] for q in P) / len(P), sum(q[1] for q in P) / len(P)
        Q = [(cx + (x - cx) * 0.93, cz + (z - cz) * 0.93) for (x, z) in P]
        ligne(P, True); ligne(Q, True); pla.append((P, Q))
    if bas:
        for dz in (0.0, -0.045):
            m_ = [(x, bas(x) + dz) for x in mailles([0.0, L], 0.16)]
            l = []
            for q in m_:
                if any(a - 0.02 < q[0] < b + 0.02 and c - 0.02 < q[1] < d + 0.02 for (a, b, c, d) in trous_):
                    if len(l) > 1:
                        ligne(l)
                    l = []
                else:
                    l.append(q)
            if len(l) > 1:
                ligne(l)
    segs = [(pts[a], pts[b]) for (a, b) in ar]
    z, j = pas * 0.5, 0
    while z < max(prof(x) for x in xs):
        x = pas * (0.5 if j % 2 else 0.25)
        while x < L:
            q = (x + RW.uniform(-.06, .06), z + RW.uniform(-.06, .06))
            if not hors(q) and min(d_seg(q, a, b)[0] for (a, b) in segs) > 0.09:
                pts.append(q)
            x += pas
        z += pas * 0.87; j += 1
    vs, es, fs = delaunay_2d_cdt([Vector(q) for q in pts], ar, [], 0, 1e-5)[:3]

    def creux(p):
        c = 0.0
        for F in fis:
            for q0, q1 in zip(F, F[1:]):
                d, k = d_seg(p, q0, q1)
                w = max(0.004, q0[2] + (q1[2] - q0[2]) * k)
                if d < w * 0.6:
                    c = max(c, min(0.06, 2.4 * w))
                elif d < w + 0.16 and c <= 0:
                    c = min(c, -0.018 * (w / 0.03) * max(0.0, 1 - max(0, d - w) / 0.16))
        for P, Q in pla:
            if dans(p, Q) or min(d_seg(p, a, b)[0] for a, b in zip(Q, Q[1:] + Q[:1])) < 1e-3:
                c = max(c, 0.06)
            elif c <= 0:
                d = min(d_seg(p, a, b)[0] for a, b in zip(P, P[1:] + P[:1]))
                c = min(c, -0.028 * max(0.0, 1 - d / 0.3))
        if bas and p[1] < bas(p[0]) - 0.04:
            c = max(c, 0.07)
        elif bas and c <= 0:
            c = min(c, -0.03 * max(0.0, 1 - abs(p[1] - bas(p[0])) / 0.3))
        return c
    mc, mj, b0 = t._m("chaux"), t._m("joint"), len(t.v)
    for v in vs:
        p = pos(v.x, v.y); bord = v.x < 1e-3 or v.x > L - 1e-3
        t.v.append((p.x, p.y + (0.0 if bord else creux((v.x, v.y))), p.z))
    n = len(vs)
    for v in vs:
        p = pos(v.x, v.y); t.v.append((p.x, p.y + 0.13, p.z))
    vu = {}
    for f in fs:
        c = sum((vs[i] for i in f), Vector((0, 0))) / 3
        sens = (vs[f[1]] - vs[f[0]]).cross(vs[f[2]] - vs[f[0]])
        if c.y > prof(c.x) or any(a < c.x < b and cc < c.y < d for (a, b, cc, d) in trous_) or abs(sens) < 1e-9:
            continue
        l = list(f)
        if sens < 0:
            l.reverse()
        j_ = any(dans(c, Q) for _, Q in pla) or (bas and c.y < bas(c.x) - 0.045)
        l = [b0 + i for i in l]
        t.f.append(tuple(l)); t.lisse.append(True); t.mat.append(mj if j_ else mc)
        t.f.append(tuple(i + n for i in reversed(l))); t.lisse.append(True); t.mat.append(mc)
        for e in zip(l, l[1:] + l[:1]):
            vu[e] = 1
    for (a, b) in vu:
        if (b, a) not in vu:
            t.f.append((b, a, a + n, b + n)); t.lisse.append(True); t.mat.append(mc)


def mur_s(T, L, h, trous=(), etend=0.0, style="chaux", fr=1.0, prof=None):
    EN = HERO and style == "chaux"
    fruit = lambda z, h_: fr * FRUIT * max(0.0, 1 - z / h_) ** 1.7
    t = C.Maillage("t")
    for (a, b, u, v) in pans(L, 0, h, trous):
        a_, b_ = (a, b) if etend else (max(a, 0.11), min(b, L - 0.11))
        t.boite((a_, 0.22 if EN else 0.12, u), (b_, EPM - 0.05, v), "joint")
        boite_col(T, (a, -0.1, u), (b, EPM, v))
    X0_, Z0_ = mailles(sorted({0.0, L} | {tt[k] for tt in trous for k in (0, 1)})), mailles(sorted({0.0, h} | {tt[k] for tt in trous for k in (2, 3)}))
    peau(t, X0_, Z0_, trous, lambda x, z: V(x, EPM - 0.018 + 0.016 * sn(x * 0.8, z * 0.8, 4.0, L), z), "chaux", True)      # dedans : enduit posé à la main
    ajouter(t, T)
    t = C.Maillage("t"); T = T @ Matrix.Translation((-etend, 0, 0)); L = L + 2 * etend
    trous = tuple((a + etend, b + etend, *q) for (a, b, *q) in trous)
    portes = [tt for tt in trous if tt[4] == "porte"]

    def pied(x):      # près de la porte, le mur est d'aplomb : les jambages restent devant
        q = 1.0
        for tt in portes:
            q = min(q, max(0.0, min(1.0, (max(tt[0] - x, x - tt[1]) - 0.45) / 0.9)))
        return q * q * (3 - 2 * q)
    def rebord(x, z):      # l'enduit s'arrondit vers les baies
        q = 0.0
        for tt in trous:
            d = math.hypot(max(tt[0] - x, 0, x - tt[1]), max(tt[2] - z, 0, z - tt[3]))
            q = max(q, 1 - min(1, d / 0.55))
        return q * q
    fy = lambda x, z: -0.02 - fruit(z, h) * pied(x) - (0.055 * sn(x * 0.55, z * 0.55, 2.0, len(trous) + L) + 0.02 * sn(x * 1.6, z * 1.6, 5.0)) * (0.25 + 0.75 * pied(x)) - ((0.095 * sn(x * 0.5, z * 0.6, 8.0, L) + 0.03 * sn(x * 1.5, z * 1.7, 11.0, L) - 0.05 * rebord(x, z)) * (0.3 + 0.7 * pied(x)) if EN else 0.0)
    pas_ = 0.27 if HERO and style == "chaux" else 0.5
    X = mailles(sorted({0.0, L} | {tt[k] for tt in trous for k in (0, 1)}), pas_); Z = mailles(sorted({0.0, h} | {tt[k] for tt in trous for k in (2, 3)}), pas_)

    def pt(x, z):
        f = fruit(z, h)
        return V(-f, -0.02 - f, z) if x < 1e-4 else V(L + f, -0.02 - f, z) if x > L - 1e-4 else V(x, fy(x, z), z)
    plaques, fissures = [], []
    if not EN:
        peau(t, X, Z, trous, pt, "chaux" if style in ("chaux", "colombage") else "joint")
    libre = lambda x0, x1, z0, z1, e=0.1: not any(x0 < tt[1] + e and x1 > tt[0] - e and z0 < tt[3] + e and z1 > tt[2] - e for tt in trous)
    # soubassement : deux rangs de gros galets équarris, sommet irrégulier, qui sortent de l'enduit
    z = -0.12
    for rg, (hm, prob) in enumerate(((0.72, 1.0), (0.4, 0.6)) if style == "chaux" else ()):
        x = 0.45 + 0.3 * rg
        while x < L - 0.5:
            l = R.uniform(0.6, 1.15); l = min(l, L - 0.45 - x)
            hh = hm * R.uniform(0.85, 1.2)
            if l > 0.3 and R.random() < prob and libre(x, x + l, z, z + hh, 0.42):
                y = -fruit(z + hh / 2, h) * pied(x + l / 2) - R.uniform(0.15, 0.22) + 0.06 * rg
                e = R.uniform(0.0, 0.025)
                bloc(t, [(x + (l - 0.015 if i & 1 else 0.0) + (e if i & 4 and not i & 1 else -e if i & 4 else 0), 0.12 if i & 2 else y + (0.05 if i & 4 else 0.0), z + (hh if i & 4 else 0)) for i in range(8)], 0.1, "pierre", 0.02)
            x += l
        z += hm - 0.03
    # enduit tombé : grappes de grosses pierres
    if style in ("pierre", "bardage"):      # gros moellons, sur toute la hauteur ou en soubassement
        z, ht = -0.12, h if style == "pierre" else 1.02
        while z < ht - 0.02:
            q = min(R.uniform(0.5, 0.72) if QUI == "trapue" else R.uniform(0.6, 0.86), ht - z)
            q = ht - z if ht - (z + q) < 0.36 else q
            x = 0.3 + R.uniform(0, 0.3)
            while x < L - 0.3:
                l = R.uniform(0.7, 1.25) if QUI == "trapue" else R.uniform(0.85, 1.5); xb = L - 0.25 if L - 0.25 - (x + l) < 0.4 else x + l
                for (u, v) in decoupe(x, xb, z, z + q, [tt if tt[4] != "porte" else (tt[0] - 0.36, tt[1] + 0.36, *tt[2:]) for tt in trous], 0.02):
                    sa = R.uniform(0.03, 0.12)
                    fb, fh = fruit(max(0, z), h), fruit(z + q, h)
                    bloc(t, [(v - 0.014 if i_ & 1 else u + 0.014, 0.1 if i_ & 2 else -(fh if i_ & 4 else fb) * pied((u + v) / 2) - 0.03 - sa, z + (q - 0.022 if i_ & 4 else 0.0)) for i_ in range(8)], 0.085, "pierre", 0.02)
                x = xb
            z += q
    if style == "colombage":      # gros bois posés sur l'enduit, jamais d'équerre
        poutre(t, [V(x_, -0.06, 0.15) for x_ in mailles([-0.05, L + 0.05], 1.4)], 0.3, 0.32, 0.06, "bois")
        poutre(t, [V(x_, -0.06, h - 0.13) for x_ in mailles([-0.05, L + 0.05], 1.4)], 0.28, 0.28, 0.06, "bois")
        n_ = max(2, round(L / 1.7)); xs_ = [0.14 + (L - 0.28) * k_ / n_ for k_ in range(n_ + 1)]
        pot = [x_ for x_ in xs_ if libre(x_ - 0.15, x_ + 0.15, 0.3, h - 0.3, 0.2)]
        for x_ in pot:
            e_ = R.uniform(-0.05, 0.05)
            poutre(t, [V(x_, -0.05, 0.28), V(x_ + e_, -0.06, h * 0.5), V(x_ + e_ * 0.4, -0.05, h - 0.24)], 0.22, 0.28, 0.05, "bois")
        for xa_, xb_ in zip(xs_, xs_[1:]):
            if xa_ in pot and xb_ in pot and libre(xa_, xb_, 0.3, h - 0.3, 0.1):
                if R.random() < 0.6:      # écharpe courbe
                    a_, b_ = (xa_ + 0.12, xb_ - 0.12) if R.random() < 0.5 else (xb_ - 0.12, xa_ + 0.12)
                    poutre(t, [V(a_, -0.04, 0.32), V((a_ + b_) / 2 + 0.12 * (1 if b_ > a_ else -1), -0.05, h * 0.46), V(b_, -0.04, h - 0.3)], 0.2, 0.24, 0.05, "bois")
                else:
                    poutre(t, [V(xa_ + 0.1, -0.04, h * 0.5), V(xb_ - 0.1, -0.04, h * 0.54)], 0.2, 0.22, 0.05, "bois")
    if style == "bardage":      # larges planches debout, inégales, sur une sablière
        zs = 1.06
        poutre(t, [V(x_, -fruit(zs, h) - 0.07, zs + 0.02 * math.sin(x_ * 1.3)) for x_ in mailles([0.15] + sorted(q for tt in trous if tt[4] == "porte" for q in (tt[0] - 0.36, tt[1] + 0.36)) + [L - 0.15], 1.0)][:2] if False else [V(x_, -fruit(zs, h) * pied(x_) - 0.06, zs) for x_ in mailles([0.1, (min([tt[0] for tt in trous if tt[4] == "porte"] + [L + 0.2]) - 0.3)], 0.8)], 0.22, 0.2, 0.05, "bois")
        for tt in trous:
            if tt[4] == "porte":
                poutre(t, [V(x_, -fruit(zs, h) * pied(x_) - 0.06, zs) for x_ in mailles([tt[1] + 0.3, L - 0.1], 0.8)], 0.22, 0.2, 0.05, "bois")
        x, xf = (0.12, L - 0.12) if QUI != "trapue" else (0.12, L - 0.5) if etend else (0.5, L - 0.12)      # les planches s'arrêtent à la chaîne d'angle
        while x < xf - 0.02:
            l = R.uniform(0.26, 0.46); xb = xf if xf - (x + l) < 0.18 else x + l
            for (z0, z1) in [(zs + 0.06, h - 0.02)]:
                morceaux = [(z0, z1)]
                for (a, b, c_, d, *_) in trous:
                    if xb > a - 0.12 and x < b + 0.12:
                        morceaux = [q for (u, v) in morceaux for q in ((u, min(v, c_ - 0.06)), (max(u, d + 0.12), v)) if q[1] - q[0] > 0.15]
                for (u, v) in morceaux:
                    sa, e = R.uniform(0.03, 0.09), R.uniform(-0.02, 0.02)
                    bloc(t, [((xb - 0.012 if i_ & 1 else x + 0.012) + (e if i_ & 4 else 0), 0.08 if i_ & 2 else -(fruit(v, h) if i_ & 4 else fruit(u, h)) * pied((x + xb) / 2) - sa, v if i_ & 4 else u) for i_ in range(8)], 0.032, "bardeau", 0.006)
            x = xb
    for _ in range(max(1, int(L / 4.0)) if style == "chaux" else 0):
        cx, cz = R.uniform(1.0, L - 1.0), R.choice((R.uniform(1.4, 1.8), R.uniform(h - 1.1, h - 0.7)))
        grp = []
        for (dx, dz) in ((-0.5, 0.03), (0.02, 0.0), (0.5, 0.06), (-0.25, 0.36), (0.3, 0.38), (-0.1, -0.34)):
            l, q = R.uniform(0.38, 0.52), R.uniform(0.24, 0.33)
            x, zz = cx + dx - l / 2, cz + dz - q / 2
            if R.random() < 0.8 and x > 0.6 and x + l < L - 0.6 and zz > 0.95 and zz + q < h - 0.1 and libre(x, x + l, zz, zz + q, 0.42):
                y = fy(x + l / 2, zz + q / 2) - 0.045
                if EN:
                    y += 0.028
                    grp.append((x, zz, x + l, zz + q))
                boite_r(t, (x, y, zz), (x + l, 0.12 if not EN else 0.2, zz + q), 0.07, "pierre", 0.025)
        if EN and grp:      # contour de la plaque tombée : tout autour des pierres, bord déchiqueté
            cx = sum(g[0] + g[2] for g in grp) / 2 / len(grp); cz = sum(g[1] + g[3] for g in grp) / 2 / len(grp)
            P = []
            for k in range(26):
                a = math.tau * k / 26; r_ = 0.16
                for q_ in range(1, 60):
                    px_, pz_ = cx + math.cos(a) * q_ * 0.02, cz + math.sin(a) * q_ * 0.02
                    if any(g[0] - 0.035 < px_ < g[2] + 0.035 and g[1] - 0.035 < pz_ < g[3] + 0.035 for g in grp):
                        r_ = q_ * 0.02
                P.append(r_)
            P = [max(P[k], (P[k - 1] + P[k] + P[(k + 1) % 26]) / 3) + RW.uniform(-0.01, 0.05) for k in range(26)]
            plaques.append([(cx + math.cos(math.tau * k / 26) * r_, max(0.62, min(h - 0.08, cz + math.sin(math.tau * k / 26) * r_))) for k, r_ in enumerate(P)])
    if EN:
        for (a, b, c_, d, so) in trous:      # les fissures partent des coins des baies, là où un mur travaille
            for (x_, z_, an, pr) in ((b + 0.3, d + 0.42, 0.9, 0.9), (a - 0.3, d + 0.42, 2.2, 0.5), (b + 0.34, c_ - 0.24, -0.9, 0.7), (a - 0.34, c_ - 0.24, -2.3, 0.6)):
                if so == "fenetre" and RW.random() < pr or so == "porte" and z_ > d:
                    fissures.append(fissure(x_, z_, an + RW.uniform(-.3, .3), RW.randint(5, 9), RW.uniform(0.018, 0.03)))
        for k in range(3 if prof else 1):
            fissures.append(fissure(RW.uniform(0.25, 0.75) * L, h * RW.uniform(0.8, 1.0) + (0.8 * k if prof else 0), RW.choice((-1.2, -1.9, 1.2, 1.9)), 9, 0.03))
        for F in list(fissures):
            if len(F) > 5:      # une branche
                q_ = F[RW.randint(2, 3)]; a_ = math.atan2(F[4][1] - F[2][1], F[4][0] - F[2][0])
                fissures.append(fissure(q_[0], q_[1], a_ + RW.choice((-0.9, 0.9)), RW.randint(3, 4), q_[2] * 0.7))
        g_ = RW.uniform(0, 50)
        peau2(t, L, h, trous, prof or (lambda x: h), pt, fissures, plaques, lambda x: 0.12 + (0.3 + 0.17 * sn(x * 0.7, g_, 0) + 0.07 * sn(x * 3.1, g_, 4)) * min([1.0] + [max(0.0, min(1.0, (max(tt[0] - x, x - tt[1]) - 1.2) / 0.5)) for tt in portes]), 0.52)
    for (xa, xb, za, zb, sorte) in trous:
        yf = min(fy((xa + xb) / 2, zz) for zz in (max(0.3, za), zb)) - 0.06
        if HERO and sorte == "fenetre":
            yf = min(fy(xa - 0.2 + (xb - xa + 0.4) * q / 6, za + (zb - za) * w_ / 4) for q in range(7) for w_ in range(5)) - 0.03
        if sorte == "porte":
            yf = -0.12
            for x0_, x1_, s_ in ((xa - 0.36, xa, -1), (xb, xb + 0.36, 1)):      # jambages : deux troncs équarris, évasés au pied
                e = 0.09
                bloc(t, [((x1_ if i & 1 else x0_) + (s_ * e if not i & 4 and ((i & 1) if s_ > 0 else not (i & 1)) else 0), EPM + 0.08 if i & 2 else yf - (0.05 if not i & 4 else 0.0) + (0.05 if not i & 4 else 0.0), zb + 0.02 if i & 4 else -0.05) for i in range(8)], 0.06, "boiserie")
            poutre(t, [V(xa - 0.66 + (xb - xa + 1.32) * k / 6, (yf - 0.22 + EPM + 0.1) / 2, zb + 0.25 + 0.1 * math.sin(math.pi * k / 6) + 0.02 * (k - 3) / 3) for k in range(7)], EPM + 0.32 - yf, 0.5, 0.08, "boiserie")
            for (a_, b_) in (((xa, 0.06, 0), (xa + 0.11, 0.14, zb)), ((xb - 0.11, 0.06, 0), (xb, 0.14, zb)), ((xa, 0.06, zb - 0.13), (xb, 0.14, zb)), ((xa, 0.06, 0), (xb, 0.14, 0.034))):
                t.boite(a_, b_, "boiserie")      # feuillure : le battant ferme dessus
            boite_r(t, (xa - 0.32, -0.75, -0.2), (xb + 0.3, -0.16, 0.0), 0.06, "claire", 0.02)
            t.boite((xa - 0.01, -0.17, -0.14), (xb + 0.01, EPM, 0.004), "claire")
        elif sorte == "passage":
            for x0_, x1_ in ((xa - 0.2, xa), (xb, xb + 0.2)):
                boite_r(t, (x0_, -0.2, 0.0), (x1_, EPM + 0.08, zb + 0.02), 0.05, "boiserie", 0.008)
            poutre(t, [V(xa - 0.4 + (xb - xa + 0.8) * k / 4, EPM / 2 - 0.06, zb + 0.15 + 0.05 * math.sin(math.pi * k / 4)) for k in range(5)], EPM + 0.34, 0.32, 0.06, "boiserie")
        else:
            c = 0.19
            for x0_, x1_ in ((xa - c, xa + 0.012), (xb - 0.012, xb + c)):
                boite_r(t, (x0_, yf, za), (x1_, EPM + 0.08, zb), 0.045, "boiserie", 0.008)
            poutre(t, [V(xa - 0.38 + (xb - xa + 0.76) * k / 4, (yf - 0.06 + EPM + 0.1) / 2, zb + 0.15 + 0.055 * math.sin(math.pi * k / 4) + R.uniform(-0.012, 0.012)) for k in range(5)], EPM + 0.16 - yf, 0.32, 0.06, "boiserie")
            boite_r(t, (xa - 0.34, yf - 0.13, za - 0.2), (xb + 0.34, EPM + 0.08, za + 0.012), 0.05, "claire", 0.012)
            t.boite((xa, 0.26 if not HERO else 0.37, za), (xb, 0.285 if not HERO else 0.39, zb), "ciel")
            xm, zm = (xa + xb) / 2, (za + zb) / 2 + 0.06
            if HERO:      # carreaux un par un, jamais d'aplomb : chacun prend le ciel à sa façon ; petits bois épais
                for (x0_, x1_) in ((xa, xm), (xm, xb)):
                    for (z0_, z1_) in ((za, zm), (zm, zb)):
                        a1_, a2_ = R.uniform(-0.035, 0.035), R.uniform(-0.035, 0.035)
                        ax_ = V((x1_ - x0_) / 2, a1_ * (x1_ - x0_) / 2, 0); az_ = V(0, a2_ * (z1_ - z0_) / 2, (z1_ - z0_) / 2)
                        t.boite_orientee(V((x0_ + x1_) / 2, 0.315, (z0_ + z1_) / 2), ax_, V(0, 0.006, 0), az_, "vitre")
                poutre(t, [V(xm + 0.008 * math.sin(q), 0.285, za - 0.01 + (zb - za + 0.02) * q / 4) for q in range(5)], 0.11, 0.15, 0.035, "boiserie", (1, 0, 0))
                poutre(t, [V(xa - 0.01 + (xb - xa + 0.02) * q / 4, 0.28, zm + 0.012 * math.sin(q * 1.7)) for q in range(5)], 0.16, 0.1, 0.035, "boiserie")
                for (x0_, x1_) in ((xa, xa + 0.06), (xb - 0.06, xb)):      # dormant
                    boite_r(t, (x0_, 0.22, za), (x1_, 0.36, zb), 0.022, "boiserie", 0.004)
                boite_r(t, (xa, 0.22, zb - 0.07), (xb, 0.36, zb), 0.022, "boiserie"); boite_r(t, (xa, 0.2, za), (xb, 0.36, za + 0.07), 0.022, "boiserie")
            if not HERO:
                boite_r(t, (xm - 0.05, 0.19, za), (xm + 0.05, 0.315, zb), 0.02, "boiserie"); boite_r(t, (xa, 0.195, zm - 0.045), (xb, 0.315, zm + 0.045), 0.02, "boiserie")
            for sx, xg in ((-1, xa - c), (1, xb + c)):      # volets épais de 7 cm, jamais ouverts pareil, un peu pendus
                a_ = math.radians(R.uniform(22, 62)); d = V(sx * math.cos(a_), -math.sin(a_), R.uniform(-0.05, 0.02)); nn = V(d.y, -d.x, 0).normalized()
                if nn.y > 0:
                    nn = -nn
                w = (xb - xa) / 2 + 0.04; o = V(xg + sx * 0.03, yf - 0.06, za + 0.0); hh = (zb - za) / 2
                n_ = 3
                lg_ = [R.uniform(0.75, 1.3) for _ in range(n_)]
                for k in range(n_):
                    x0_, x1_ = w * k / n_ + 0.012, w * (k + 1) / n_ - 0.012
                    if HERO:      # planches inégales : largeur, épaisseur, bouts usés
                        x0_, x1_ = w * sum(lg_[:k]) / sum(lg_) + 0.004, w * sum(lg_[:k + 1]) / sum(lg_) - 0.004
                        e_, f1_, f2_ = R.uniform(0.0, 0.032), R.uniform(0, 0.05), R.uniform(0, 0.05)
                        sec = [[(x0_ - (0.014 if k else 0), -0.03 - 0.003 * k), (x1_ + (0.014 if k < n_ - 1 else 0), -0.03 - 0.003 * k), (x1_, 0.03 + e_ * 0.6), ((x0_ + x1_) / 2, 0.042 + e_), (x0_, 0.03 + e_ * 0.6)]]
                        zs_ = [(f1_, 0.82), (0.05 + f1_, 1.0), (2 * hh * 0.5, 1.0 + R.uniform(-0.03, 0.03)), (2 * hh - 0.05 - f2_, 1.0), (2 * hh - f2_, 0.82)]
                        xm_ = (x0_ + x1_) / 2
                        S2 = [[o + d * (xm_ + (a - xm_) * (0.93 if j in (0, 4) else 1.0)) + nn * (b * s_) + V(0, 0, z_ + dz0) for (a, b) in sec[0]] for j, (z_, s_) in enumerate(zs_) for dz0 in (0.0,)]
                        n0 = (S2[0][1] - S2[0][0]).cross(S2[0][2] - S2[0][0]).dot(V(0, 0, 1))
                        i0 = len(t.f); t.loft(S2 if n0 > 0 else [list(reversed(q)) for q in S2], "boiserie")
                        for q in range(i0, len(t.f)):
                            t.lisse[q] = True
                        continue
                    dz = R.uniform(-0.035, 0.035); e = R.uniform(-0.02, 0.02)
                    bloc(t, [o + d * ((x1_ if i & 1 else x0_) + (e if i & 4 else 0)) + nn * (-0.035 if i & 2 else 0.035) + V(0, 0, (2 * hh if i & 4 else 0) + dz) for i in range(8)], 0.024, "boiserie", 0.006)
                for z_ in (0.22, 2 * hh - 0.22) if HERO else ():      # pentures forgées : ruban qui s'affine, volute, clous
                    bd = [o + d * (-0.03 + w * 0.92 * q / 5) + nn * 0.085 + V(0, 0, z_ + 0.012 * math.sin(q * 1.3)) for q in range(6)]
                    secs_ = [[p + V(0, 0, lz) * (1 - 0.1 * q) + nn * en for (lz, en) in ((-0.05, -0.02), (0.05, -0.02), (0.035, 0.014), (-0.035, 0.014))] for q, p in enumerate(bd)]
                    n0 = (secs_[0][1] - secs_[0][0]).cross(secs_[0][2] - secs_[0][0]).dot(d)
                    t.loft(secs_ if n0 > 0 else [list(reversed(q)) for q in secs_], "metal")
                    for sz in (-1, 1):
                        t.tube([bd[-1] + d * (0.02 + 0.055 * math.sin(a)) + V(0, 0, sz * (0.055 - 0.055 * math.cos(a))) for a in (0, 1.2, 2.4, 3.6)], [0.02, 0.02, 0.015, 0.008], 4, "metal")
                    for q in (1, 2.4, 4):
                        p = bd[int(q)].lerp(bd[int(q) + 1], q % 1) + nn * 0.016
                        t.loft([[p + (d * math.cos(a) + V(0, 0, math.sin(a))) * r_ + nn * e_ for a in [math.tau * j / 5 for j in range(5)]] for (r_, e_) in ((0.023, -0.004), (0.011, 0.016))], "metal")
                for z_ in (0.24, 2 * hh - 0.24) if not HERO else ():
                    bloc(t, [o + d * ((w - 0.03) if i & 1 else 0.03) + nn * (0.03 if i & 2 else 0.085) + V(0, 0, z_ + (0.085 if i & 4 else -0.085)) for i in range(8)], 0.022, "bois", 0.008)
    ajouter(t, T)


def angle(x, y, sx, sy, h, la_=None, lb_=None):
    """Chaîne d'angle : gros blocs qui retournent le coin, longs et courts en alternance, évasés comme le mur."""
    z, k = -0.14, 0
    t = C.Maillage("t")
    while z < h - 0.3:
        q = min(R.uniform(0.46, 0.64), h - z)
        if h - (z + q) < 0.3:
            q = h - z
        la, lb = (R.uniform(0.85, 1.0), R.uniform(0.44, 0.52)) if k % 2 else (R.uniform(0.44, 0.52), R.uniform(0.85, 1.0))
        la, lb = la_ or la, lb_ or lb      # du côté des planches, la chaîne s'arrête net
        o0, o1 = fruit(max(0, z), h) + 0.09, fruit(z + q, h) + 0.08
        if z < 0:
            o0 += 0.05
        xs = lambda i: (la if i & 1 else 0); ys = lambda i: (lb if i & 2 else 0)
        pts = []
        for i in range(8):
            o = o1 if i & 4 else o0
            pts.append((x + sx * (xs(i) - (0 if i & 1 else o) - (o * 0 if i & 1 else 0)), y + sy * (ys(i) - (0 if i & 2 else o)), z + (q - 0.025 if i & 4 else 0)))
        bloc(t, pts, 0.1, "pierre" if R.random() < 0.6 else "claire", 0.025)
        z += q; k += 1
    ajouter(t, Matrix.Identity(4))


def pan_tuiles(P, rangs, mat, l0=0.5, l1=0.9, ep=0.2):
    """Couverture en gros blocs : P(u, v) point du dessus de charpente, u le long, v du faîte (0) à l'égout (1)."""
    for g in range(rangs):
        v1, v0 = 1.0 - g / rangs, max(0.0, 1.0 - (g + 1) / rangs - 0.05)
        larg = (P(1, v1) - P(0, v1)).length
        x = -R.uniform(0.0, 0.2)
        while x < larg - 0.05:
            l = R.uniform(l0, l1); xb = larg if larg - (x + l) < l0 * 0.7 else x + l
            u0, u1 = max(0, x) / larg, xb / larg
            A, B, A2, B2 = P(u0, v1), P(u1, v1), P(u0, v0), P(u1, v0)
            n = (B - A).cross(A2 - A).normalized(); n = n if n.z > 0 else -n
            d = (A - A2).normalized(); jx = (B - A).normalized() * 0.013
            A = A + d * (R.uniform(-0.02, 0.08) + (0.12 if g == 0 else 0)); B = B + d * (R.uniform(-0.02, 0.08) + (0.12 if g == 0 else 0))
            lv = R.uniform(0.0, 0.05)
            pts = []
            for i_ in range(8):
                p = ((B2 - jx) if i_ & 1 else (A2 + jx)) if i_ & 2 else ((B - jx) if i_ & 1 else (A + jx))
                pts.append(p + n * ((ep * 1.0 + 0.02 if i_ & 2 else ep * 1.75 + lv) if i_ & 4 else (ep * 0.5 if i_ & 2 else ep * 0.95)))
            bloc(m, pts, 0.045, mat, 0.01)
            x = xb


def coque(P, nu, nv, ep=0.14, mat="sol"):
    """Charpente pleine sous la couverture (et plafond vu du dedans)."""
    secs = []
    for i in range(nu + 1):
        h = [P(i / nu, j / nv) for j in range(nv + 1)]
        secs.append([p + V(0, 0, ep) for p in h] + [p.copy() for p in reversed(h)])
    c0 = sum(secs[0], Vector()) / len(secs[0])
    a = sum(((secs[0][k] - c0).cross(secs[0][(k + 1) % len(secs[0])] - c0) for k in range(len(secs[0]))), Vector())
    ok = a.dot(secs[1][0] - secs[0][0]) < 0
    m.loft([list(reversed(q)) for q in secs] if not ok else secs, mat)
    m.f[-1], m.f[-2] = m.f[-1], m.f[-2]


def pignon_s(T, L, prof, style):
    """Pignon : prof(x) = hauteur sous le toit. Cœur plein, puis moellons ou grosses planches."""
    xs = [0.02 + (L - 0.04) * k / 14 for k in range(15)]
    t = C.Maillage("t")
    for (y0, y1, mt) in ((0.14, 0.32, "joint"), (0.3, EPM, "chaux")):
        q = lambda y: [V(L - 0.02, y, -0.02), V(0.02, y, -0.02)] + [V(x, y, max(0.0, prof(x)) + 0.08) for x in xs]
        t.loft([q(y0), q(y1)], mt)
    zm = max(prof(x) for x in xs)
    if style == "pierre":
        z = -0.02
        while z < zm - 0.15:
            q = R.uniform(0.62, 0.86)
            vue = [x for x in [L * k / 60 for k in range(61)] if prof(x) > z + q * 0.45]
            if vue:
                x, xf = vue[0], vue[-1]
                while x < xf - 0.2:
                    l = R.uniform(0.85, 1.5); xb = xf if xf - (x + l) < 0.4 else x + l
                    zt = [min(z + q - 0.02, prof(w) + 0.1) for w in (x + 0.014, xb - 0.014)]
                    if min(zt) > z + 0.12:
                        sa = R.uniform(0.05, 0.12)
                        bloc(t, [(xb - 0.014 if i_ & 1 else x + 0.014, 0.16 if i_ & 2 else -sa, (zt[i_ & 1]) if i_ & 4 else z) for i_ in range(8)], 0.08, "pierre", 0.018)
                    x = xb
            z += q
    else:
        x = 0.06
        while x < L - 0.06:
            l = R.uniform(0.28, 0.46); xb = min(L - 0.04, x + l)
            a_, b_ = prof(x) + 0.1, prof(xb) + 0.1
            if min(a_, b_) > 0.2 and xb - x > 0.1:
                sa = R.uniform(0.03, 0.08)
                bloc(t, [(xb - 0.012 if i_ & 1 else x + 0.012, 0.16 if i_ & 2 else -sa, (b_ if i_ & 1 else a_) if i_ & 4 else -R.uniform(0.0, 0.1)) for i_ in range(8)], 0.032, "bardeau", 0.006)
            x = xb
    ajouter(t, T)
    CP.append([[T @ V(0, y, 0), T @ V(L, y, 0), T @ V(L / 2, y, zm)] for y in (0.0, EPM)])


def faitiere(pts, mat, w=0.42):
    """Chapeaux de faîtage, à cheval, qui se recouvrent."""
    n = max(4, round((pts[-1] - pts[0]).length / 0.75))
    at = lambda u: pts[min(len(pts) - 2, int(u * (len(pts) - 1)))].lerp(pts[min(len(pts) - 1, int(u * (len(pts) - 1)) + 1)], u * (len(pts) - 1) - min(len(pts) - 2, int(u * (len(pts) - 1))))
    for k in range(n):
        p0, p1 = at(k / n), at(min(1.0, (k + 1.12) / n))
        d = (p1 - p0).normalized(); lat = d.cross(V(0, 0, 1)).normalized(); up = lat.cross(d); up = up if up.z > 0 else -up
        secs = [[p - lat * w - up * 0.34, p - lat * w - up * 0.2, p - lat * 0.12 + up * (0.1 + e), p + lat * 0.12 + up * (0.1 + e), p + lat * w - up * 0.2, p + lat * w - up * 0.34, p - up * 0.12] for p, e in ((p0, 0.06), (p1, 0.0))]
        n0 = (secs[0][1] - secs[0][0]).cross(secs[1][0] - secs[0][0]).dot(-lat)
        m_ = C.Maillage("t"); m_.loft(secs if n0 > 0 else [list(reversed(q)) for q in secs], mat); ajouter(m_, Matrix.Identity(4))


_ligne = lambda cle: next(l for l in _src[_src.index('elif QUI == "%s"' % cle if cle != "trapue" else "\nelse:\n    W, D"):].splitlines() if l.startswith("    PARCOURS = "))
MEUBH, ZBAS = [], -0.12
# ------------------------------------------------------------------------------------------- les maisons
Tr, Rz = Matrix.Translation, lambda a: Matrix.Rotation(math.radians(a), 4, "Z")
if QUI == "longue":
    W, D, HM, MO = 13.0, 6.0, 3.5, 3.9
    px = 5.6
    TR = (((px, px + PORTE_L, 0, PORTE_HS, "porte"), (2.0, 3.1, 1.15, 2.4, "fenetre"), (9.4, 10.5, 1.15, 2.4, "fenetre"), (12.1, 13.0, 1.15, 2.3, "fenetre")),
          ((2.4, 3.5, 1.2, 2.4, "fenetre"),), ((3.2, 4.2, 1.2, 2.3, "fenetre"), (9.2, 10.2, 1.2, 2.3, "fenetre")), ())
    deb, ex = 1.15, 0.95
    demi = D / 2 + EPM + deb
    X0, X1 = -EPM - ex, W + EPM + ex
    sag = lambda u: 0.5 * max(0.0, math.sin(math.pi * u)) ** 1.5 - 0.32 * abs(2 * u - 1) ** 4

    def dessous(x, dy):
        u = (x - X0) / (X1 - X0); v = abs(dy) / demi
        sour = 0.42 * math.exp(-((x - 5.9) / 1.25) ** 2) * v ** 3 if dy < 0 else 0.0
        return HM + MO + 0.15 - (MO + deb * 0.92) * v - sag(u) * (1 - 0.35 * v) + 0.12 * v ** 8 + sour
    mur_s(Tr((-EPM, -EPM, 0)), W + 2 * EPM, HM, TR[0])
    mur_s(Tr((W + EPM, 0, 0)) @ Rz(90), D, HM, TR[1], EPM, prof=lambda x: max(HM, dessous(W + EPM, x - EPM - D / 2) + 0.08))
    mur_s(Tr((W + EPM, D + EPM, 0)) @ Rz(180), W + 2 * EPM, HM, TR[2])
    mur_s(Tr((-EPM, D, 0)) @ Rz(-90), D, HM, TR[3], EPM, prof=lambda x: max(HM, dessous(-EPM, D / 2 + EPM - x) + 0.08))
    for (x, y, sx, sy) in ((-EPM, -EPM, 1, 1), (W + EPM, -EPM, -1, 1), (W + EPM, D + EPM, -1, -1), (-EPM, D + EPM, 1, -1)):
        angle(x, y, sx, sy, HM - 0.05)
    porte_pos = (px - EPM, -EPM - 0.065)

elif QUI == "ell":
    W, D, HM, MO = 8.0, 8.0, 4.0, 4.1
    px = 3.4
    TR = (((px, px + PORTE_L, 0, PORTE_HS, "porte"), (6.6, 7.8, 1.2, 2.6, "fenetre")), ((3.0, 4.2, 1.2, 2.6, "fenetre"),), ((2.0, 3.2, 1.2, 2.6, "fenetre"), (6.0, 7.2, 1.2, 2.6, "fenetre")), ((1.6, 3.4, 0, 2.6, "passage"),))
    mur_s(Tr((-EPM, -EPM, 0)), W + 2 * EPM, HM, TR[0], 0.0, "pierre")
    mur_s(Tr((W + EPM, 0, 0)) @ Rz(90), D, HM, TR[1], EPM, "pierre")
    mur_s(Tr((W + EPM, D + EPM, 0)) @ Rz(180), W + 2 * EPM, HM, TR[2], 0.0, "pierre")
    mur_s(Tr((-EPM, D, 0)) @ Rz(-90), D, HM, TR[3], EPM, "pierre", 0.0)
    for (x, y, sx, sy) in ((-EPM, -EPM, 1, 1), (W + EPM, -EPM, -1, 1), (W + EPM, D + EPM, -1, -1)):
        angle(x, y, sx, sy, HM - 0.05)
    ax0, ax1, ay0, ay1, ha = -EPM - 4.0, -EPM, 3.0, 8.0, 2.75
    mur_s(Tr((ax0 - EPM, ay0 - EPM, 0)), 4.0 + EPM, ha, ((1.6, 2.6, 1.2, 2.2, "fenetre"),), 0.0, "bardage")
    mur_s(Tr((ax1, ay1 + EPM, 0)) @ Rz(180), 4.0 + EPM, ha, (), 0.0, "bardage")
    mur_s(Tr((ax0 - EPM, ay1, 0)) @ Rz(-90), 5.0, ha, ((1.8, 2.8, 1.2, 2.1, "fenetre"),), EPM, "bardage")
    for (x, y, sy) in ((ax0 - EPM, ay0 - EPM, 1), (ax0 - EPM, ay1 + EPM, -1)):
        f_ = lambda z: fruit(z, ha) + 0.13
        bloc(m, [(x + (0.28 if i_ & 1 else -f_(0.6 if not i_ & 4 else ha)), y + sy * (0.28 if i_ & 2 else -f_(0.6 if not i_ & 4 else ha)), ha if i_ & 4 else 0.55) for i_ in range(8)], 0.06, "bois", 0.01)
        bloc(m, [(x + (0.46 if i_ & 1 else -f_(0) - 0.08), y + sy * (0.46 if i_ & 2 else -f_(0) - 0.08), 0.6 if i_ & 4 else -0.14) for i_ in range(8)], 0.1, "pierre", 0.02)
    porte_pos = (px - EPM, -EPM - 0.065)
elif QUI == "etage":
    W, D, H1, H2, SA = 7.0, 7.0, 3.6, 2.9, 0.35
    HM, MO, HT = H1, 4.2, H1 + H2
    px = 4.0
    # la fenêtre nord du bas était derrière la cheminée : murée
    TR = (((px, px + PORTE_L, 0, PORTE_HS, "porte"), (1.4, 2.6, 1.2, 2.5, "fenetre")), ((2.6, 3.8, 1.2, 2.5, "fenetre"),), (), ((3.4, 4.6, 1.2, 2.5, "fenetre"),))
    mur_s(Tr((-EPM, -EPM, 0)), W + 2 * EPM, H1, TR[0], 0.0, "pierre")
    mur_s(Tr((W + EPM, 0, 0)) @ Rz(90), D, H1, TR[1], EPM, "pierre")
    mur_s(Tr((W + EPM, D + EPM, 0)) @ Rz(180), W + 2 * EPM, H1, TR[2], 0.0, "pierre")
    mur_s(Tr((-EPM, D, 0)) @ Rz(-90), D, H1, TR[3], EPM, "pierre")
    for (x, y, sx, sy) in ((-EPM, -EPM, 1, 1), (W + EPM, -EPM, -1, 1), (W + EPM, D + EPM, -1, -1), (-EPM, D + EPM, 1, -1)):
        angle(x, y, sx, sy, H1 - 0.3)
    y0 = -SA
    for k in range(6):      # corbeaux de l'encorbellement
        x = -EPM + 0.3 + (W + 2 * EPM - 0.6) * k / 5
        poutre(m, [V(x, 0.1, H1 - 0.16), V(x, -EPM - 0.2, H1 - 0.16), V(x, -EPM - SA - 0.16, H1 - 0.1)], 0.3, 0.3, 0.06, "bois", (1, 0, 0))
    mur_s(Tr((-EPM, y0 - EPM, H1)), W + 2 * EPM, H2, ((1.5, 2.6, 0.9, 2.1, "fenetre"), (5.6, 6.7, 0.9, 2.1, "fenetre")), 0.0, "colombage", 0.0)
    mur_s(Tr((W + EPM, y0, H1)) @ Rz(90), D + SA, H2, ((3.0, 4.0, 0.9, 2.1, "fenetre"),), EPM, "colombage", 0.0)
    mur_s(Tr((W + EPM, D + EPM, H1)) @ Rz(180), W + 2 * EPM, H2, ((4.4, 5.4, 0.9, 2.1, "fenetre"),), 0.0, "colombage", 0.0)
    mur_s(Tr((-EPM, D, H1)) @ Rz(-90), D + SA, H2, (), EPM, "colombage", 0.0)
    for (x, y) in ((-EPM, y0 - EPM), (W + EPM, y0 - EPM), (W + EPM, D + EPM), (-EPM, D + EPM)):      # poteaux corniers
        poutre(m, [V(x + 0.1 * (1 if x < 0 else -1), y + 0.1 * (1 if y < 0 else -1), z) for z in (H1 + 0.02, H1 + 1.4, HT)], 0.36, 0.36, 0.07, "bois")
    porte_pos = (px - EPM, -EPM - 0.065)
else:
    W, D, HM, MO = 6.4, 6.4, 4.0, 4.5
    px = 2.4
    TR = (((px, px + PORTE_L, 0, PORTE_HS, "porte"), (5.6, 6.6, 1.25, 2.4, "fenetre")), ((2.6, 3.7, 1.25, 2.4, "fenetre"),), ((1.0, 2.0, 1.25, 2.4, "fenetre"),), ((2.6, 3.7, 1.25, 2.4, "fenetre"),))
    mur_s(Tr((-EPM, -EPM, 0)), W + 2 * EPM, HM, TR[0], 0.0, "bardage")
    mur_s(Tr((W + EPM, 0, 0)) @ Rz(90), D, HM, TR[1], EPM, "bardage")
    mur_s(Tr((W + EPM, D + EPM, 0)) @ Rz(180), W + 2 * EPM, HM, TR[2], 0.0, "pierre")
    mur_s(Tr((-EPM, D, 0)) @ Rz(-90), D, HM, TR[3], EPM, "pierre")
    angle(-EPM, -EPM, 1, 1, HM - 0.05, 0.52); angle(W + EPM, D + EPM, -1, -1, HM - 0.05, None, 0.52); angle(-EPM, D + EPM, 1, -1, HM - 0.05)
    x, y = W + EPM, -EPM      # angle de planches : un gros poteau équarri, évasé, sur un dé de pierre
    bloc(m, [(x + (fruit(0.6 if not i_ & 4 else HM, HM) + 0.14 if i_ & 1 else -0.3), y + (0.3 if i_ & 2 else -fruit(0.6 if not i_ & 4 else HM, HM) - 0.14), HM + 0.02 if i_ & 4 else 0.58) for i_ in range(8)], 0.06, "bois", 0.01)
    bloc(m, [(x + (fruit(0, HM) + 0.22 if i_ & 1 else -0.5), y + (0.5 if i_ & 2 else -fruit(0, HM) - 0.22), 0.62 if i_ & 4 else -0.14) for i_ in range(8)], 0.1, "pierre", 0.02)
    porte_pos = (px - EPM, -EPM - 0.065)
# ---- battant : cinq grosses planches bombées, deux pentures, un anneau
bpy.data.objects.remove(pieces.pop("cabane_porte"), do_unlink=True); bpy.data.objects.remove(cols.pop("cabane_porte"), do_unlink=True)
mp = C.Maillage("cabane_porte")
w_ = PORTE_L - 0.024
lg_ = [R.uniform(0.75, 1.3) for _ in range(6)]
for k in range(6) if HERO else ():      # planches inégales, bombées, bouts usés
    x0_, x1_ = 0.012 + w_ * sum(lg_[:k]) / sum(lg_), 0.012 + w_ * sum(lg_[:k + 1]) / sum(lg_) - 0.012
    e_, f1_, f2_ = R.uniform(0.0, 0.024), R.uniform(0.03, 0.06), R.uniform(0.02, 0.07)
    xm_ = (x0_ + x1_) / 2
    S2 = [[V(xm_ + (a - xm_) * lr, 0.05 + (b - 0.05) * s_, z_) for (a, b) in ((x0_, 0.1), (x0_, 0.028 - e_ * 0.5), (xm_ - 0.03, 0.006 - e_ * 0.2 + 0.008), (xm_ + 0.03, 0.004 + 0.01), (x1_, 0.028 - e_ * 0.5), (x1_, 0.1))] for (z_, s_, lr) in ((f1_, 0.7, 0.9), (f1_ + 0.05, 1, 1), (0.9, 1, R.uniform(0.97, 1.0)), (1.7, 1, R.uniform(0.97, 1.0)), (PORTE_HS - f2_ - 0.05, 1, 1), (PORTE_HS - f2_, 0.7, 0.9))]
    n0 = (S2[0][1] - S2[0][0]).cross(S2[0][2] - S2[0][0]).dot(V(0, 0, 1))
    i0 = len(mp.f); mp.loft(S2 if n0 > 0 else [list(reversed(q)) for q in S2], "bois")
    for q in range(i0, len(mp.f)):
        mp.lisse[q] = True
for k in range(5) if not HERO else ():
    x0_, x1_ = 0.012 + w_ * k / 5, 0.012 + w_ * (k + 1) / 5 - 0.014
    boite_r(mp, (x0_, 0.0, 0.03), (x1_, 0.1, PORTE_HS - 0.03 - (0.02 if k in (0, 4) else 0)), 0.03, "bois", 0.004)
mp.boite((0.02, 0.04, 0.035), (w_ - 0.005, 0.07, PORTE_HS - 0.06), "bois")      # doublage : pas de jour entre les planches
for z in (0.5, 2.0):
    if not HERO:
        boite_r(mp, (0.06, -0.035, z - 0.075), (w_ * 0.82, 0.01, z + 0.075), 0.018, "metal")
        mp.tube([V(w_ * 0.82, -0.02, z - 0.0), V(w_ * 0.9, -0.02, z)], [0.1, 0.02], 8, "metal")
    else:      # penture forgée : ruban bombé qui s'affine, deux volutes, fleur de lance, gros clous
        bd = [(0.05 + w_ * 0.76 * q / 7, 0.1 - 0.045 * q / 7 + (0.018 if q in (0, 4) else 0)) for q in range(8)]
        S2 = [[V(x, y_, z + l_ * k_) for (k_, y_) in ((1, 0.02), (1, -0.012), (0.45, -0.036), (-0.45, -0.036), (-1, -0.012), (-1, 0.02))] for (x, l_) in bd]
        n0 = (S2[0][1] - S2[0][0]).cross(S2[0][2] - S2[0][0]).dot(V(1, 0, 0))
        mp.loft(S2 if n0 > 0 else [list(reversed(q)) for q in S2], "metal")
        xb_ = bd[-1][0]
        mp.tube([V(xb_ - 0.01, -0.014, z), V(xb_ + 0.07, -0.016, z), V(xb_ + 0.13, -0.016, z), V(xb_ + 0.22, -0.012, z)], [0.03, 0.034, 0.06, 0.006], 8, "metal")
        for sz in (-1, 1):
            mp.tube([V(xb_ + 0.02 + 0.09 * math.sin(a), -0.02, z + sz * (0.02 + 0.085 - 0.085 * math.cos(a))) for a in (0, 0.6, 1.2, 1.8, 2.4, 3.1, 3.9)], [0.026, 0.026, 0.024, 0.022, 0.018, 0.014, 0.008], 6, "metal")
        for q in (0, 1.5, 3, 4.5, 6):
            x = bd[0][0] + w_ * 0.76 * q / 7 + 0.05
            mp.loft([[V(x + r_ * math.cos(a), -0.034 - e_, z + r_ * math.sin(a)) for a in [math.tau * j / 8 for j in range(8)]][::-1] for (r_, e_) in ((0.032, -0.006), (0.03, 0.01), (0.012, 0.022))], "metal")
    boite_r(mp, (0.05, 0.095, z - 0.12), (w_ - 0.05, 0.17, z + 0.12), 0.03, "bois", 0.006)
if HERO:      # platine de serrure
    S2 = [[V(w_ - 0.2 + x, y_, 1.2 + zz) for (x, zz) in ((0, 0.25), (0.07, 0.17), (0.1, 0.02), (0.06, -0.16), (0, -0.22), (-0.06, -0.16), (-0.1, 0.02), (-0.07, 0.17))] for y_ in (0.02, -0.012)]
    mp.loft(S2, "metal")
mp.tube([V(w_ - 0.2 + 0.09 * math.sin(math.tau * k / 10), -0.05, 1.2 + 0.09 * math.cos(math.tau * k / 10)) for k in range(11)], 0.022, 6, "metal")
mp.tube([V(w_ - 0.2, 0.0, 1.29), V(w_ - 0.2, -0.06, 1.29)], 0.03, 6, "metal")
fini(mp, [((0.012, 0.0, 0.03), (w_, 0.12, PORTE_HS - 0.03))])

if QUI == "longue":
    # ---- chaume : une masse ronde à quatre étages, égouts épais en paquets, pignons retroussés, sourcil au-dessus de la porte
    deb, ex = 1.15, 0.95
    demi = D / 2 + EPM + deb
    X0, X1 = -EPM - ex, W + EPM + ex
    sag = lambda u: 0.5 * max(0.0, math.sin(math.pi * u)) ** 1.5 - 0.32 * abs(2 * u - 1) ** 4
    pente = lambda v: MO + deb * 1.0


    def dessous(x, dy):
        u = (x - X0) / (X1 - X0); v = abs(dy) / demi
        sour = 0.42 * math.exp(-((x - 5.9) / 1.25) ** 2) * v ** 3 if dy < 0 else 0.0
        return HM + MO + 0.15 - (MO + deb * 0.92) * v - sag(u) * (1 - 0.35 * v) + 0.12 * v ** 8 + sour


    lim = [0.0, 0.3, 0.55, 0.79, 1.0]
    # plafond et dessous du débord : une coque lisse ; par-dessus, quatre couches qui se chevauchent, en mèches
    secs = []
    for k in range(31):
        x = X0 + 0.05 + (X1 - X0 - 0.1) * k / 30
        pr = [(v, dessous(x, v * demi)) for v in (-0.985, -0.8, -0.5, -0.2, 0.0, 0.2, 0.5, 0.8, 0.985)]
        secs.append([V(x, D / 2 + v * demi, z + 0.24) for (v, z) in pr] + [V(x, D / 2 + v * demi, z) for (v, z) in reversed(pr)])
    i0 = len(m.f)
    m.loft(list(reversed(secs)), "chaume")
    for k in range(i0, len(m.f)):
        m.lisse[k] = True
    for _ in range(8 * 2 * 75):      # garde la suite du hasard : les fleurs et les pierres ne bougent pas
        R.uniform(-1, 1)
    RT = random.Random(909)
    bomb = lambda x, dy: 0.05 * sn(x * 0.5, dy * 0.5, 1, 4) + 0.03 * sn(x * 1.3, dy * 1.1, 6, 4)

    def dessus(x, v, sy):      # peau du manteau de paille : épaisse, ronde aux rives et à l'égout
        u = (x - X0) / (X1 - X0)
        rond = math.sqrt(max(0.0, 1 - (1 - min(1.0, min(u, 1 - u) * 16)) ** 2))
        ep = (0.32 + 0.32 * rond) * (1.0 - 0.06 * max(0, v - 0.9) / 0.1)
        dy = sy * v * demi
        return V(x, D / 2 + dy, dessous(min(X1, max(X0, x)), dy) + ep + bomb(x, dy))
    for sy in (-1, 1):
        secs = []
        for k in range(45):
            x = X0 + (X1 - X0) * k / 44
            l_ = [dessus(x, v, sy) for v in (0.0, 0.2, 0.4, 0.6, 0.8, 0.93, 0.985)]
            bas = dessous(x, demi if sy > 0 else -demi)
            l_ += [V(x, D / 2 + sy * demi * 1.0, bas + 0.3), V(x, D / 2 + sy * demi * 0.985, bas + 0.03), V(x, D / 2 + sy * demi * 0.9, dessous(x, sy * demi * 0.9) + 0.02), V(x, D / 2 + sy * demi * 0.45, dessous(x, sy * demi * 0.45) + 0.24), V(x, D / 2, dessous(x, 0) + 0.24)]
            secs.append(l_)
        i0 = len(m.f)
        m.loft(list(reversed(secs)) if sy > 0 else secs, "chaume")
        for k in range(i0, len(m.f)):
            m.lisse[k] = True

    def gerbe(rac, bout, lat, n_, w, dents, mat):
        """Poignée de paille : de la racine (enfoncée) au bout effiloché ; peau bombée et dos, fermés."""
        tw = t_tuile
        col, b0, mi = 3, len(tw.v), tw._m(mat)
        arc = lambda q: 1 - (2 * q - 1) ** 2
        H = [rac + lat * w * 0.8 * (q / col - 0.5) + n_ * 0.03 * arc(q / col) for q in range(col + 1)]
        dr = (bout - rac).normalized()
        B = []
        for q in range(2 * col + 1):
            f = q / (2 * col)
            B.append(bout + lat * (w * (f - 0.5) + RT.uniform(-0.015, 0.015)) + dr * (dents[q]) + n_ * (0.055 * arc(f) + (0.02 if q % 2 else 0.0)))
        for P_ in (H, B, [p - n_ * 0.05 for p in H], [p - n_ * (0.05 if k % 2 == 0 else 0.03) for k, p in enumerate(B)]):
            tw.v += [tuple(p) for p in P_]
        h, b_, h2, b2 = b0, b0 + col + 1, b0 + 3 * col + 2, b0 + 4 * col + 3
        s0 = (B[0] - H[0]).cross(H[1] - H[0]).dot(n_) > 0

        def add(l):
            tw.f.append(tuple(l if s0 else l[::-1])); tw.lisse.append(True); tw.mat.append(mi)
        for q in range(col):
            for (x_, y_, z_) in ((h + q, b_ + 2 * q, b_ + 2 * q + 1), (h + q, b_ + 2 * q + 1, h + q + 1), (h + q + 1, b_ + 2 * q + 1, b_ + 2 * q + 2)):
                add([x_, y_, z_])
            for (x_, y_, z_) in ((h2 + q, b2 + 2 * q, b2 + 2 * q + 1), (h2 + q, b2 + 2 * q + 1, h2 + q + 1), (h2 + q + 1, b2 + 2 * q + 1, b2 + 2 * q + 2)):
                add([x_, z_, y_])
        for q in range(2 * col):
            add([b_ + q, b2 + q, b2 + q + 1, b_ + q + 1])
        for q in range(col):
            add([h + q, h + q + 1, h2 + q + 1, h2 + q])
        add([h, h2, b2, b_]); add([h + col, b_ + 2 * col, b2 + 2 * col, h2 + col])
    t_tuile = m
    rangs = 4
    for sy in (-1, 1):
        for g in range(rangs):      # grandes nappes continues, posées l'une sur l'autre, bord effiloché
            v1 = (1.012, 0.765, 0.53, 0.30)[g]; lg = 0.27
            nc = 150
            fin = [RT.random() for _ in range(nc + 1)]
            secs = []
            for k in range(nc + 1):
                x = X0 - 0.03 + (X1 - X0 + 0.06) * k / nc
                tip = (0.05 if k % 2 else -0.05) * (0.4 + fin[k]) + 0.24 * sn(x * 0.45, g * 3.0, sy, 2) + 0.08 * sn(x * 2.0, g * 3.0, sy, 6)
                v = v1 + tip / demi
                r = []
                xx = min(X1 - 0.001, max(X0 + 0.001, x))
                for (q, h_) in ((0.0, -0.03), (0.5, 0.035), (0.86, 0.10), (1.0, 0.115)):
                    w_ = v - lg * (1 - q)
                    pt_ = dessus(xx, min(w_, 1.0), sy)
                    if w_ > 1.0:
                        pt_ = pt_ + (pt_ - dessus(xx, 0.95, sy)).normalized() * (w_ - 1) * demi
                    pt_ = pt_ + V(0, sy * 0.35, 0.93) * (h_ + (0.016 if k % 2 else -0.012) * q + 0.02 * sn(x * 1.1, g * 5.0, sy, 9) * q)
                    r.append(V(x + (0.03 * sn(q * 3, g * 2.0, k) if k not in (0, nc) else 0), pt_.y, pt_.z))
                r += [r[-1] + V(0, -sy * 0.03, -0.085), r[0] + V(0, 0, -0.05)]
                secs.append(r)
            i0 = len(m.f)
            m.loft(list(reversed(secs)) if sy > 0 else secs, "chaume")
            for k in range(i0, len(m.f)):
                m.lisse[k] = True
    for xr, sx in ((X0, -1), (X1, 1)):      # rives : bouts de paille qui dépassent du pignon
        for sy in (-1, 1):
            v = 0.06
            while v < 0.99:
                dy = sy * v * demi; w = RT.uniform(0.3, 0.46)
                c = V(xr, D / 2 + dy, dessous(xr, dy))
                al = (V(0, sy * 0.03 * demi, dessous(xr, sy * (v + 0.03) * demi) - dessous(xr, dy))).normalized()
                up = V(0, -al.z * sy, abs(al.y)) if False else (V(sx, 0, 0).cross(al)).normalized(); up = up if up.z > 0 else -up
                for (h0, h1) in ((0.34, 0.16), (0.2, 0.02)):
                    rac = c - V(sx * 0.12, 0, 0) + up * h0; bout = c + V(sx * RT.uniform(0.03, 0.07), 0, 0) + up * (h1 - RT.uniform(0, 0.03)) + al * 0.1
                    dr = (bout - rac).normalized(); n_ = al.cross(dr); n_ = n_ if n_.x * sx > 0 else -n_
                    gerbe(rac, bout, al, n_.normalized(), w, [(RT.uniform(0.0, 0.05) if q % 2 else RT.uniform(-0.05, 0)) for q in range(7)], "chaume")
                v += w * 0.7 / demi / 1.25
    # faîtière : selle épaisse à festons, liée par des croisillons
    secs = []
    nf = 58
    hz = lambda x, dy: dessous(x, dy) + 0.74 + 0.12 * min(1, abs(dy) / 0.9)
    for k in range(nf + 1):
        u = k / nf; x = X0 - 0.06 + (X1 - X0 + 0.12) * u
        fest = 1.1 + 0.24 * abs(math.sin(math.pi * (x - X0) / 0.95)) ** 0.7 + (0.05 if k % 2 else -0.04)
        q = 0.75 if k in (0, nf) else 1.0
        pr = []
        for a in (-1.0, -0.985, -0.75, -0.4, 0.0, 0.4, 0.75, 0.985, 1.0):
            dy = a * fest
            pr.append(V(x, D / 2 + dy * q, hz(x, dy) + (0.2 + 0.16 * (1 - abs(a)) ** 0.7 if abs(a) < 0.99 else 0.0) * q - 0.05 * (abs(a) > 0.97)))
        secs.append(pr + [V(x, D / 2 + fest * 0.6 * q, hz(x, 0.6) - 0.3), V(x, D / 2 - fest * 0.6 * q, hz(x, 0.6) - 0.3)])
    i0 = len(m.f)
    m.loft(list(reversed(secs)), "chaume_sec")
    for k in range(i0, len(m.f)):
        m.lisse[k] = True
    for q in range(3):      # faîtage tressé : trois torons de paille qui se croisent
        ph = math.tau * q / 3
        nt_ = 92
        tr_ = []
        for k in range(nt_ + 1):
            x = X0 - 0.05 + (X1 - X0 + 0.1) * k / nt_
            a = math.tau * (x - X0) / 1.75 + ph
            tr_.append(V(x, D / 2 + 0.22 * math.sin(a), hz(x, 0) + 0.4 + 0.11 * math.sin(2 * a)))
        m.tube(tr_, [0.17 + 0.012 * math.sin(k * 0.9) for k in range(nt_ + 1)], 7, "chaume_sec")
    for sy in (-1, 1):
        for dy in (0.42, 0.98):
            m.tube([V(x, D / 2 + sy * dy, hz(x, dy) + (0.2 + 0.16 * (1 - dy / 1.22) ** 0.7) + 0.03) for x in [X0 + 0.1 + (X1 - X0 - 0.2) * k / 16 for k in range(17)]], 0.05, 6, "bois")
        n_c = 15
        for k in range(n_c):
            xa, xb = X0 + 0.3 + (X1 - X0 - 0.6) * k / n_c, X0 + 0.3 + (X1 - X0 - 0.6) * (k + 1) / n_c
            for (p, q) in (((xa, 0.42), (xb, 0.98)), ((xb, 0.42), (xa, 0.98))):
                f = lambda c: V(c[0], D / 2 + sy * c[1], hz(c[0], c[1]) + 0.24 + 0.16 * max(0, 1 - c[1] / 1.22) ** 0.7)
                m.tube([f(p), (f(p) + f(q)) / 2 + V(0, 0, 0.02), f(q)], 0.03, 4, "cordage")
    # triangles des pignons : murs qui montent dans le chaume
    for xg0, xg1, xe in ((-EPM, 0.0, -EPM + 0.2), (W, W + EPM, W + EPM - 0.2)):
        def prof(x):
            pts = [V(x, D / 2 + dy, dessous(x, dy) + 0.1) for dy in [(D / 2 + EPM - 0.02) * q / 6 for q in range(-6, 7)]]
            return [V(x, -EPM + 0.02, HM), V(x, D + EPM - 0.02, HM)] + list(reversed(pts))
        a, b = (prof(xe), prof(xg1)) if xg0 < 0 else (prof(xg0), prof(xe))
        m.loft([list(reversed(b)), list(reversed(a))] if False else [a, b][::-1] if False else [a, b], "chaux")
        CP.append([[V(x, -EPM, HM), V(x, D + EPM, HM), V(x, D / 2, HM + MO)] for x in (xg0, xg1)])
        # poutre de rive apparente sous le chaume : deux arbalétriers épais
        s_ = -1 if xg0 < 0 else 1
        xb_ = (xg0 if s_ < 0 else xg1) + s_ * 0.42
        for sy in (-1, 1):
            poutre(m, [V(xb_, D / 2 + sy * dy, dessous(xb_, dy) - 0.1) for dy in [0.05 + (demi - 0.5) * q / 6 for q in range(7)]], 0.26, 0.3, 0.06, "bois", (1, 0, 0))
        poutre(m, [V(xb_ + s_ * 0.02, D / 2 - 1.35, dessous(xb_, 1.1) - 0.5), V(xb_, D / 2, dessous(xb_, 1.1) - 0.42), V(xb_, D / 2 + 1.35, dessous(xb_, 1.1) - 0.5)], 0.2, 0.26, 0.05, "bois", (1, 0, 0))
        for sy in (-1, 1):      # corbeaux
            poutre(m, [V(xb_, D / 2 + sy * (D / 2 + EPM - 0.1), HM - 0.95), V(xb_, D / 2 + sy * (D / 2 + EPM + 0.05), HM - 0.4), V(xb_, D / 2 + sy * (D / 2 + EPM - 0.2), dessous(xb_, D / 2 + EPM - 0.2) - 0.2)], 0.24, 0.24, 0.05, "bois", (1, 0, 0))
            boite_r(m, tuple(min(p, q) for p, q in zip((xb_ - s_ * 0.5, D / 2 + sy * (D / 2 + EPM - 0.25), HM - 0.5), (xb_ + s_ * 0.2, D / 2 + sy * (D / 2 + EPM + 0.0), HM - 0.24))), tuple(max(p, q) for p, q in zip((xb_ - s_ * 0.5, D / 2 + sy * (D / 2 + EPM - 0.25), HM - 0.5), (xb_ + s_ * 0.2, D / 2 + sy * (D / 2 + EPM), HM - 0.24))), 0.05, "bois", 0.01)
    zt_ = HM + MO + 0.9
    for sy in (-1, 1):
        q = [V(X0, D / 2 + sy * demi, dessous(6.5, demi)), V(X1, D / 2 + sy * demi, dessous(6.5, demi)), V(X1, D / 2, zt_ - 0.3), V(X0, D / 2, zt_ - 0.3)]
        q2 = [p + V(0, 0, 0.5) for p in q]
        CP.append([q, q2] if sy < 0 else [list(reversed(q)), list(reversed(q2))])
    ZCH, TCH = HM + MO + 1.75, Tr((-EPM, 3, 0))
elif QUI == "ell":
    # ---- deux pans d'ardoises épaisses, faîte creusé, égouts qui se relèvent ; annexe en bardeaux
    Y0_, Y1_, dm = -EPM - 0.75, D + EPM + 0.75, W / 2 + EPM + 0.95
    sag = lambda u: 0.42 * math.sin(math.pi * u) - 0.26 * abs(2 * u - 1) ** 4
    zt = lambda u, v: HM + MO + 0.1 - (MO + 0.5) * (1.2 * v - 0.2 * v * v) - sag(u) * (1 - 0.4 * v) + 0.14 * max(0, v - 0.75)
    pan = lambda sx: (lambda u, v: V(W / 2 + sx * dm * v, Y0_ + (Y1_ - Y0_) * u, zt(u, v)))
    for sx in (-1, 1):
        coque(pan(sx), 8, 6); pan_tuiles(pan(sx), 7, "ardoise", 0.7, 1.2)
        P_ = pan(sx)
        poutre(m, [P_(q / 6, 0.985) + V(0, 0, -0.1) for q in range(7)], 0.2, 0.26, 0.05, "bois", (1, 0, 0))
        for u in (0.004, 0.996):      # rives : planches épaisses
            poutre(m, [P_(u, q / 6) + V(0, 0, -0.02) for q in range(7)], 0.2, 0.42, 0.05, "boiserie", (0, 1, 0))
        A, B, A2, B2 = P_(0, 0), P_(1, 0), P_(0, 1), P_(1, 1)
        CP.append([[A, B, B2, A2], [p + V(0, 0, 0.3) for p in (A, B, B2, A2)]] if sx > 0 else [[A2, B2, B, A], [p + V(0, 0, 0.3) for p in (A2, B2, B, A)]])
    faitiere([V(W / 2, Y0_ - 0.1 + (Y1_ - Y0_ + 0.2) * q / 10, zt(q / 10, 0) + 0.42) for q in range(11)], "ardoise")
    for (y, a) in ((-EPM, 0), (D + EPM, 180)):
        u_ = ((y + (0.3 if a == 0 else -0.3)) - Y0_) / (Y1_ - Y0_)
        pignon_s(Tr((-EPM if a == 0 else W + EPM, y, HM)) @ Rz(a), W + 2 * EPM, lambda x, u_=u_: zt(u_, min(1, abs(x - EPM - W / 2) / dm)) - HM, "pierre")
    zp = lambda x, u=0.5: ha + 0.12 + 0.62 * ((x - ax0 + EPM) / (4.0 + EPM)) ** 1.3 - 0.1 * math.sin(math.pi * u)
    X0a, X1a, Ya, Yb = ax0 - EPM - 0.7, ax1 + 0.06, ay0 - EPM - 0.5, ay1 + EPM + 0.5
    Pa = lambda u, v: V(X1a + (X0a - X1a) * v, Ya + (Yb - Ya) * u, zp(max(ax0 - EPM, X1a + (X0a - X1a) * v), u) - 0.06 * max(0, v - 0.85) * 4)
    coque(Pa, 6, 5); pan_tuiles(Pa, 6, "bardeau", 0.55, 0.95)
    poutre(m, [Pa(q / 6, 0.985) + V(0, 0, -0.1) for q in range(7)], 0.2, 0.24, 0.05, "bois", (1, 0, 0))
    for u in (0.006, 0.994):
        poutre(m, [Pa(u, q / 5) + V(0, 0, -0.04) for q in range(6)], 0.2, 0.36, 0.05, "boiserie", (0, 1, 0))
    CP.append([[Pa(0, 1), Pa(1, 1), Pa(1, 0), Pa(0, 0)], [p + V(0, 0, 0.3) for p in (Pa(0, 1), Pa(1, 1), Pa(1, 0), Pa(0, 0))]])
    for y in (ay0 - EPM, ay1):      # joues
        m.loft([[V(ax1 + 0.05, y, ha - 0.05), V(ax1 + 0.05, y + EPM, ha - 0.05), V(ax1 + 0.05, y + EPM, zp(ax1) + 0.05), V(ax1 + 0.05, y, zp(ax1) + 0.05)], [V(ax0 - EPM + 0.05, y, ha - 0.05), V(ax0 - EPM + 0.05, y + EPM, ha - 0.05), V(ax0 - EPM + 0.05, y + EPM, ha + 0.1), V(ax0 - EPM + 0.05, y, ha + 0.1)]], "bois")
    # mur de refend derrière l'âtre
    m.boite((2.95, 4.97, 0.06), (5.05, 5.33, 2.4), "joint"); BC.append(((2.9, 4.95, 0), (5.1, 5.5, 2.4)))
    z = 0.04
    while z < 2.4:
        q = min(R.uniform(0.45, 0.6), 2.42 - z); q = 2.42 - z if 2.42 - (z + q) < 0.3 else q
        c_ = R.uniform(3.6, 4.4)
        for (a, b) in ((2.86, c_ - 0.012), (c_ + 0.012, 5.14)):
            boite_r(m, (a, 4.99, z), (b, 5.5 + R.uniform(0, 0.04), z + q - 0.02), 0.07, "pierre", 0.015)
        z += q
    ZCH, ZBAS, TCH = HM + MO + 1.35, HM + 0.25, Tr((4.45, 4.6, 0))
elif QUI == "etage":
    # ---- deux pans raides, faîte creusé le long de x, lucarne ventrue
    X0_, X1_, ym = -EPM - 0.75, W + EPM + 0.75, (y0 + D) / 2
    dm = (D + SA) / 2 + EPM + 0.75
    sag = lambda u: 0.4 * math.sin(math.pi * u) - 0.26 * abs(2 * u - 1) ** 4
    zt = lambda u, v: HT + MO + 0.1 - (MO + 0.5) * (1.2 * v - 0.2 * v * v) - sag(u) * (1 - 0.4 * v) + 0.14 * max(0, v - 0.75)
    pan = lambda sy: (lambda u, v: V(X0_ + (X1_ - X0_) * u, ym + sy * dm * v, zt(u, v)))
    for sy in (-1, 1):
        P_ = pan(sy)
        coque(P_, 8, 6); pan_tuiles(P_, 7, "ardoise", 0.7, 1.2)
        poutre(m, [P_(q / 6, 0.985) + V(0, 0, -0.1) for q in range(7)], 0.2, 0.26, 0.05, "bois", (0, 1, 0))
        for u in (0.004, 0.996):
            poutre(m, [P_(u, q / 6) + V(0, 0, -0.02) for q in range(7)], 0.2, 0.42, 0.05, "boiserie", (1, 0, 0))
        A, B, A2, B2 = P_(0, 0), P_(1, 0), P_(0, 1), P_(1, 1)
        CP.append([[A, B, B2, A2], [p + V(0, 0, 0.3) for p in (A, B, B2, A2)]])
    faitiere([V(X0_ - 0.1 + (X1_ - X0_ + 0.2) * q / 10, ym, zt(q / 10, 0) + 0.42) for q in range(11)], "ardoise")
    for (x, a) in ((-EPM, -90), (W + EPM, 90)):
        u_ = ((x + (0.3 if a < 0 else -0.3)) - X0_) / (X1_ - X0_)
        T = Tr((x, D + EPM if a == -90 else y0 - EPM, HT)) @ Rz(a)
        pignon_s(T, D + SA + 2 * EPM, lambda w, u_=u_: zt(u_, min(1, abs(w - (D + SA) / 2 - EPM) / dm)) - HT, "bardage")
    lx = 3.5; yl = ym - dm + 1.15; zl0, zl1 = HT + 0.95, HT + 2.25
    for sx in (-1, 1):
        boite_r(m, (lx + sx * 0.82 - 0.14, yl - 0.02, zl0 - 0.55), (lx + sx * 0.82 + 0.14, ym - 0.9, zl1 + 0.05), 0.05, "bois", 0.01)
    boite_r(m, (lx - 0.86, yl - 0.1, zl0 - 0.45), (lx + 0.86, yl + 0.16, zl0 + 0.14), 0.05, "bois"); boite_r(m, (lx - 0.86, yl - 0.06, zl1 - 0.14), (lx + 0.86, yl + 0.16, zl1 + 0.06), 0.05, "boiserie")
    m.boite((lx - 0.71, yl + 0.1, zl0 + 0.1), (lx + 0.71, yl + 0.13, zl1 - 0.1), "ciel")
    boite_r(m, (lx - 0.05, yl, zl0 + 0.1), (lx + 0.05, yl + 0.17, zl1 - 0.1), 0.02, "boiserie"); boite_r(m, (lx - 0.7, yl, (zl0 + zl1) / 2 - 0.04), (lx + 0.7, yl + 0.17, (zl0 + zl1) / 2 + 0.05), 0.02, "boiserie")
    m.loft([[V(lx - 0.95, yl + 0.04, zl1), V(lx + 0.95, yl + 0.04, zl1), V(lx, yl + 0.04, zl1 + 0.95)], [V(lx - 0.95, yl + 0.2, zl1), V(lx + 0.95, yl + 0.2, zl1), V(lx, yl + 0.2, zl1 + 0.95)]][::-1], "chaux")
    for sx in (-1, 1):
        Pl = lambda u, v, sx=sx: V(lx + sx * 1.3 * v, (yl - 0.35) + (ym - 0.5 - yl + 0.35) * u, zl1 + 0.98 - 1.12 * v + 0.12 * v * v)
        coque(Pl, 2, 3, 0.1); pan_tuiles(Pl, 3, "ardoise", 0.45, 0.75, 0.16)
        poutre(m, [Pl(0.01, q / 3) + V(0, 0, -0.02) for q in range(4)], 0.16, 0.3, 0.04, "boiserie", (0, 1, 0))
    faitiere([V(lx, yl - 0.4, zl1 + 1.3), V(lx, ym - 0.6, zl1 + 1.3)], "ardoise", 0.34)
    ZCH, TCH = HT + MO - 0.2, Tr((5.9, D + EPM, 0)) @ Rz(-90)
else:
    # ---- toit à quatre pans en chapeau : creusé, égouts qui se relèvent, pointe penchée, gros bardeaux
    cx, cy, E_ = W / 2, D / 2, W / 2 + EPM + 1.0
    zb, zh = HM - 0.52, HM + MO
    fq = lambda q: 0.5 * q + 0.5 * q ** 2.0
    cen = lambda q: V(cx + 0.5 * q ** 2.5, cy - 0.2 * q ** 2.5, 0)
    coin = lambda k, q, r=0.0: cen(q) + V((E_ * (1 - q) + r) * (1 if k in (1, 2) else -1), (E_ * (1 - q) + r) * (1 if k in (2, 3) else -1), zb + (zh - zb) * fq(q) + 0.14 * max(0, 1 - q * 4) * 1.0)
    ring = [0.0, 0.12, 0.28, 0.45, 0.62, 0.8, 0.985]
    for k in range(4):      # sous-face et dessus de la charpente : quatre coques épaisses
        secs = []
        for q in ring:
            a, b = coin(k, q), coin((k + 1) % 4, q)
            secs.append([a, b, b + V(0, 0, 0.16), a + V(0, 0, 0.16)])
        c0 = sum(secs[0], Vector()) / 4
        n0 = (secs[0][1] - secs[0][0]).cross(secs[1][0] - secs[0][0])
        m.loft([list(reversed(x_)) for x_ in secs] if n0.z > 0 else secs, "sol")
    rangs = 8
    for k in range(4):
        for g in range(rangs):
            q0, q1 = g / rangs * 0.97, min(0.985, (g + 1) / rangs * 0.97 + 0.045)
            a0, b0_, a1, b1_ = coin(k, q0), coin((k + 1) % 4, q0), coin(k, q1), coin((k + 1) % 4, q1)
            nrm = (b0_ - a0).cross(a1 - a0).normalized()
            nrm = nrm if nrm.z > 0 else -nrm
            larg = (b0_ - a0).length
            x = -R.uniform(0.0, 0.2)
            while x < larg - 0.05:
                l = R.uniform(0.55, 0.95); xb = larg if larg - (x + l) < 0.38 else x + l
                u0, u1 = max(0, x) / larg, xb / larg
                d_ = (a0 - a1).normalized()
                long_ = R.uniform(-0.02, 0.09) + (0.12 if g == 0 else 0)
                leve = 0.17 + R.uniform(0.0, 0.05)
                pa, pb = a0.lerp(b0_, u0) + d_ * long_, a0.lerp(b0_, u1) + d_ * (long_ + R.uniform(-0.05, 0.05))
                pc, pd = a1.lerp(b1_, u0), a1.lerp(b1_, u1)
                jx = (b0_ - a0).normalized() * 0.013
                pts = []
                for i_ in range(8):
                    bas_, haut_ = (pb - jx if i_ & 1 else pa + jx), (pd - jx if i_ & 1 else pc + jx)
                    pts.append((haut_ if i_ & 2 else bas_) + nrm * ((leve + 0.2 if not i_ & 2 else 0.27) if i_ & 4 else (0.2 if not i_ & 2 else 0.13)))
                bloc(m, pts, 0.05, "bardeau", 0.012)
                x = xb
        poutre(m, [coin(k, q) + V(0, 0, 0.26) for q in (0.0, 0.12, 0.28, 0.45, 0.62, 0.8, 0.95)], 0.42, 0.34, 0.08, "bois", tuple((coin(k, 0.5) - coin(k, 0.0)).cross(V(0, 0, 1)).normalized()))
        for g in range(11):      # arêtiers : chapeaux en dos d'âne
            q0, q1 = g / 11 * 0.95, (g + 1) / 11 * 0.95 + 0.05
            p0, p1 = coin(k, q0) + V(0, 0, 0.5), coin(k, min(0.99, q1)) + V(0, 0, 0.44)
            dd = (p1 - p0).normalized(); lat = dd.cross(V(0, 0, 1)).normalized(); up = lat.cross(dd); up = up if up.z > 0 else -up
            w0 = 0.3 - 0.12 * q0
            p0 = p0 - dd * (0.15 if g == 0 else 0.04) + up * 0.05
            m_ = C.Maillage("t")
            secs = [[p - lat * w0 - up * 0.2, p - lat * w0 - up * 0.1, p - lat * 0.09 + up * 0.06, p + lat * 0.09 + up * 0.06, p + lat * w0 - up * 0.1, p + lat * w0 - up * 0.2, p - up * 0.1] for p in (p0, p1)]
            n0 = (secs[0][1] - secs[0][0]).cross(secs[1][0] - secs[0][0]).dot(-lat)
            m_.loft(secs if n0 > 0 else [list(reversed(x_)) for x_ in secs], "bardeau"); ajouter(m_, Matrix.Identity(4))
        a, b = coin(k, 0.03), coin((k + 1) % 4, 0.03)
        poutre(m, [a.lerp(b, q / 6) + V(0, 0, -0.08) for q in range(7)], 0.2, 0.26, 0.05, "bois", tuple((b - a).normalized().cross(V(0, 0, 1))))
        a, b, S_ = coin(k, 0), coin((k + 1) % 4, 0), coin(0, 0.98)
        CP.append([[a, b, S_], [a + V(0, 0, 0.3), b + V(0, 0, 0.3), S_ + V(0, 0, 0.3)]])
    S_ = cen(1) + V(0, 0, zh)
    m.tube([S_ + V(0, 0, -0.25), S_ + V(0, 0, 0.15), S_ + V(0.01, 0, 0.3), S_ + V(0.02, 0, 0.55), S_ + V(0.03, 0, 0.75), S_ + V(0.05, 0, 1.05)], [0.34, 0.3, 0.13, 0.22, 0.15, 0.02], 10, "bois")
    for k, (xa, ya) in enumerate(((0.9, -EPM), (W - 0.9, -EPM), (W + EPM, 0.9), (W + EPM, D - 0.9), (-EPM, 0.9), (-EPM, D - 0.9))):      # jambes de force sous l'égout
        o_ = V(0, -1, 0) if ya == -EPM else V(1, 0, 0) if xa > W else V(-1, 0, 0)
        p = V(xa, ya, 0)
        poutre(m, [p + o_ * 0.08 + V(0, 0, HM - 1.1), p + o_ * 0.2 + V(0, 0, HM - 0.7), p + o_ * 0.72 + V(0, 0, HM - 0.36)], 0.24, 0.24, 0.05, "bois", tuple(o_.cross(V(0, 0, 1))))
    ZCH, TCH = HM + 3.2, Tr((3.2, D + EPM, 0)) @ Rz(-90)
# ---- cheminée : un gros fût de pignon, évasé, deux épaules, penché vers le large
def fut(z):
    if z < 3.0:
        return 1.35 - 0.12 * z / 3.0, 1.15 - 0.1 * z / 3.0
    if z < 4.2:
        q = (z - 3.0) / 1.2
        return 1.23 - 0.37 * q, 1.05 - 0.1 * q
    return 0.86 - 0.06 * min(1, (z - 4.2) / 4), 0.95 - 0.05 * min(1, (z - 4.2) / 4)
ZC = ZCH
pen = lambda z: V(-0.045 * max(0, z - 2), 0.03 * max(0, z - 2), 0)
t = C.Maillage("t")
ARR = 0.62 if HERO else 0.42
cor = []
for z in [q_ for q_ in [-0.1, 1.0, 2.0, 3.0, 3.6, 4.2, 6.0, ZC - 0.1] if q_ > ZBAS - 0.01]:
    a, d = fut(z); a -= 0.125 if HERO else 0.07; d -= 0.125 if HERO else 0.07
    o = pen(z); cor.append([V(-d, -a, z) + o, V(0.1, -a, z) + o, V(0.1, a, z) + o, V(-d, a, z) + o])
t.loft(cor, "joint")
z, k = ZBAS, 0
while z < ZC - 0.1:
    q = min(R.uniform(0.5, 0.68), ZC - z)
    if ZC - (z + q) < 0.35:
        q = ZC - z
    (a0, d0), (a1, d1) = fut(z), fut(z + q)
    nb = max(1, round(2 * a0 / 0.85)); dec_ = [0.0] + sorted(((j_ + R.uniform(-0.16, 0.16) + (0.22 if k % 2 else -0.12)) / nb) for j_ in range(1, nb)) + [1.0]
    for ua, ub in zip(dec_, dec_[1:]):
        g = 0.012
        pts = []
        sail = R.uniform(0, 0.06)
        for i in range(8):
            a, d = (a1, d1) if i & 4 else (a0, d0)
            u_ = ub if i & 2 else ua
            pts.append(V((0.12) if i & 1 else (-d - sail), -a + 2 * a * u_ + (-g if i & 2 else g), z + (q - 0.022 if i & 4 else 0)) + pen(z + (q if i & 4 else 0)))
        bloc(t, pts, 0.09, "pierre" if R.random() < 0.72 else "claire", 0.025)
    z += q; k += 1
o = pen(ZC)
for (zz, e, hh, mt_) in ((ZC, 0.2, 0.24, "claire"), (ZC + 0.22, 0.08, 0.2, "pierre")) if not HERO else ():
    a, d = fut(ZC)
    bloc(t, [V((0.12 + e) if i & 1 else (-d - e), (a + e) if i & 2 else (-a - e), zz + (hh if i & 4 else 0)) + o for i in range(8)], 0.08, mt_, 0.03)
if HERO:      # couronnement : deux rangs de pierres rondes en encorbellement, puis une chape bombée
    a, d = fut(ZC)
    for (zz, e, hh, nx_, ny_, dc) in ((ZC - 0.02, 0.1, 0.3, 2, 3, 0.0), (ZC + 0.25, 0.24, 0.32, 2, 3, 0.5)):
        xa, xb, ya, yb = -d - e, 0.12 + e, -a - e, a + e
        for (n_, p0, p1, hor, lng) in ((ny_, ya, yb, xa, True), (ny_, ya, yb, xb, True), (nx_, xa, xb, ya, False), (nx_, xa, xb, yb, False)):
            co = [p0 + (p1 - p0) * q / n_ + (RW.uniform(-0.05, 0.05) + 0.06 * dc if 0 < q < n_ else 0) for q in range(n_ + 1)]
            for u0, u1 in zip(co, co[1:]):
                pr = 0.4 + RW.uniform(-0.03, 0.04); s_ = 1 if hor in (xa, ya) else -1; sl = RW.uniform(-0.02, 0.03)
                h0, h1 = sorted((hor - s_ * sl, hor + s_ * pr))
                P = [V(h1 if i & 1 else h0, u1 - 0.008 if i & 2 else u0 + 0.008, zz + (hh + RW.uniform(-.02, .03) if i & 4 else 0)) if lng else V(u1 - 0.008 if i & 1 else u0 + 0.008, h1 if i & 2 else h0, zz + (hh if i & 4 else 0)) for i in range(8)]
                roc(t, [p + o for p in P], "claire" if RW.random() < 0.4 else "pierre", 0.85, 2)
    cx_, rx, ry = (0.12 - d) / 2, (0.12 + d) / 2 + 0.1, a + 0.1
    sup = lambda q, z_: [V(cx_ + rx * q * math.copysign(abs(math.cos(w_)) ** 0.55, math.cos(w_)), ry * q * math.copysign(abs(math.sin(w_)) ** 0.55, math.sin(w_)), z_) + o for w_ in [math.tau * k_ / 20 for k_ in range(20)]]
    i0 = len(t.f); t.loft([sup(0.9, ZC + 0.4), sup(1.0, ZC + 0.58), sup(0.97, ZC + 0.66), sup(0.82, ZC + 0.77), sup(0.5, ZC + 0.84), sup(0.12, ZC + 0.86)], "claire")
    for k_ in range(i0, len(t.f)):
        t.lisse[k_] = True
ARR = 0.42
c = V(-0.34, -0.25, ZC + (0.78 if HERO else 0.4)) + o
t.tube([c, c + V(0, 0, 0.12), c + V(-0.02, 0, 0.5), c + V(-0.03, 0.01, 0.62), c + V(-0.03, 0.01, 0.74)], [0.25, 0.27, 0.19, 0.27, 0.25], 10, "brique")
c = c + V(0.02, 0.55, 0)
t.tube([c, c + V(0, 0, 0.1), c + V(0.02, 0, 0.3), c + V(0.02, 0, 0.42)], [0.2, 0.22, 0.16, 0.21], 10, "brique")
ajouter(t, TCH)
if ZBAS < 0:
    boite_col(TCH, (-1.15, -1.3, 0), (0, 1.3, 4.0))
if QUI == "longue":
    MEUB = [("meuble_table", 3.4, 3.4, 0), ("meuble_banc", 4.5, 3.5, 0), ("meuble_lit_clos", 10.6, 4.75, 0), ("meuble_coffre", 11.6, 0.3, 0), ("meuble_etagere", 7.2, 5.6, 0)]
    PARCOURS = [(px + 0.3, -3.6, 0), (px + 0.3, 1.2, 0.06), (px + 0.3, 3.2, 0.06), (9.6, 3.0, 0.06), (px + 0.3, 2.6, 0.06), (2.6, 2.3, 0.06)]
    INT = [(0, W, 0, D, HM + 2.2)]; HAUT = HM + MO
    FOYER, AXP, HF = Tr((0.0, 3.0, 0.06)) @ Rz(90), "x", HM + 1.6
elif QUI == "ell":
    MEUB = [("meuble_table", 0.5, 0.5, 0), ("meuble_banc", 1.6, 0.7, 0), ("meuble_lit_clos", 5.7, 6.75, 0), ("meuble_coffre", 6.8, 0.2, 0), ("meuble_etagere", -2.2, 7.6, 0)]
    exec(_ligne("ell").strip())
    INT = [(0, W, 0, D, HM + 2.5), (ax0, ax1 + EPM, ay0, ay1, 3.0)]; HAUT = HM + MO
    FOYER, AXP, HF = Tr((4.0, 4.95, 0.06)), "y", HM + 0.4
    sol_bois(ax0, ax1 + EPM, ay0, ay1, 0.06)
elif QUI == "etage":
    MEUB = [("meuble_table", 2.6, 2.6, 0), ("meuble_banc", 3.8, 2.8, 0), ("meuble_coffre", 2.0, 0.2, 0), ("meuble_etagere", 2.4, 6.6, 0)]
    ZE = H1 + 0.06
    n, pas = 19, 0.262
    hm = (ZE - 0.06) / n
    exec(_ligne("etage").strip())
    INT = [(0, W, y0, D, HT + 2.0)]; HAUT = HT + MO
    FOYER, AXP, HF = Tr((5.9, D, 0.06)), "y", H1 - 0.05
    boite_r(m, (5.4, D - 0.6, H1), (6.4, D + 0.1, HT + 0.2), 0.08, "chaux", 0.01); BC.append(((5.45, D - 0.55, H1), (6.35, D, HT)))
    sol_bois(0, W, y0 + 0.02, D, ZE, (0.02, 1.25, 0.6, 5.3))
    for k in range(n):                        # monte vers le sud, marches épaisses
        ya = 5.55 - k * pas
        boite_r(m, (0.05, ya - pas - 0.05, 0.06 + (k + 1) * hm - 0.1), (1.21, ya, 0.06 + (k + 1) * hm), 0.03, "meuble", 0.004)
    for x in (0.0, 1.2):
        poutre(m, [V(x + 0.03, 5.5, 0.18), V(x + 0.03, 3.0, 0.18 + (ZE - 0.3) * 2.5 / 4.98 - 0.02), V(x + 0.03, 5.5 - n * pas, ZE - 0.16)], 0.12, 0.36, 0.04, "bois", (1, 0, 0))
    CP.append([[V(0.03, 5.75, 0.02), V(1.22, 5.75, 0.02), V(1.22, 5.75, 0.05), V(0.03, 5.75, 0.05)], [V(0.03, 5.55 - n * pas, ZE - 0.3), V(1.22, 5.55 - n * pas, ZE - 0.3), V(1.22, 5.55 - n * pas, ZE), V(0.03, 5.55 - n * pas, ZE)]])
    for q in range(6):
        yy = 0.8 + 4.5 * q / 5
        m.tube([V(1.3, yy, z_) for z_ in (ZE - 0.02, ZE + 0.1, ZE + 0.2, ZE + 0.5, ZE + 0.7, ZE + 0.88)], [0.07, 0.075, 0.045, 0.065, 0.045, 0.06], 8, "boiserie")
    poutre(m, [V(1.3, 0.74, ZE + 0.94), V(1.3, 2.9, ZE + 0.91), V(1.3, 5.4, ZE + 0.94)], 0.14, 0.11, 0.03, "meuble", (1, 0, 0)); BC.append(((1.24, 0.62, ZE), (1.34, 5.3, ZE + 0.98)))
else:
    MEUB = [("meuble_table", 4.6, 2.2, 0), ("meuble_lit_clos", 0.15, 3.6, 0), ("meuble_coffre", 0.2, 0.2, 0), ("meuble_etagere", 4.9, 0.2, 0)]
    PARCOURS = [(px + 0.3, -3.6, 0), (px + 0.3, 1.2, 0.06), (3.2, 2.6, 0.06), (3.2, 4.4, 0.06)]
    INT = [(0, W, 0, D, HM + 2.4)]; HAUT = HM + MO
    FOYER, AXP, HF = Tr((3.2, D, 0.06)), "y", HM + 0.9
# ---- dedans : foyer, poutres courbes, meubles gonflés (mêmes cotes utiles que le kit : les objets posés dessus ne bougent pas)
def atre_s(T, h):
    t = C.Maillage("t")
    for sx in (-1, 1):
        z = 0.06
        while z < 1.15:
            q = min(R.uniform(0.34, 0.42), 1.18 - z); q = 1.18 - z if 1.18 - (z + q) < 0.2 else q
            e = R.uniform(0.0, 0.04)
            boite_r(t, (min(sx * 0.55, sx * (0.93 + e)), -0.87, z), (max(sx * 0.55, sx * (0.93 + e)), 0.02, z + q - 0.016), 0.055, "claire", 0.012); z += q
    t.boite((-0.56, -0.08, 0.06), (0.56, 0.0, 1.5), "suie")
    for rg in range(5):
        x = -0.53 - (0.18 if rg % 2 else 0)
        while x < 0.53:
            a, b = max(x, -0.53), min(x + 0.36, 0.53)
            if b - a > 0.06:
                boite_r(t, (a + 0.008, -0.13, 0.1 + 0.2 * rg), (b - 0.008, -0.06, 0.1 + 0.2 * rg + 0.185), 0.025, "brique")
            x += 0.36
    boite_r(t, (-1.02, -1.25, -0.02), (1.02, 0.0, 0.1), 0.05, "claire", 0.015)
    poutre(t, [V(x, -0.83, 1.3 + 0.03 * math.cos(x * 1.4)) for x in (-1.08, -0.5, 0.0, 0.5, 1.08)], 0.32, 0.27, 0.05, "bois")
    boite_r(t, (-1.1, -1.02, 1.425), (1.1, -0.6, 1.48), 0.018, "meuble")
    n = 4
    for k in range(n):
        f_, g_ = k / n, (k + 1) / n
        co = lambda f, z, i_: (((0.92 - 0.42 * f) * (1 if i_ & 1 else -1)), (0.02 if i_ & 2 else -(0.83 - 0.28 * f)), z)
        bloc(t, [co(g_ if i_ & 4 else f_, 1.48 + (h - 1.48) * (g_ if i_ & 4 else f_) - (0.02 if i_ & 4 else 0), i_) for i_ in range(8)], 0.07, "claire", 0.012)
    for (x, z, a) in ((-0.1, 0.2, 0.1), (0.14, 0.21, -0.1), (0.0, 0.36, 0.04)):
        t.tube([V(x - 0.34, -0.42 + a, z), V(x + 0.34, -0.38 - a, z)], 0.095, 9, "bois")
    ajouter(t, T)
    boite_col(T, (-0.9, -0.85, 0), (-0.55, 0, 1.2)); boite_col(T, (0.55, -0.85, 0), (0.9, 0, 1.2)); boite_col(T, (-0.9, -0.95, 1.18), (0.9, 0, h)); boite_col(T, (-0.55, -0.2, 0), (0.55, 0, 1.2))


def poutres_s(axe, a0, a1, b0, b1, z, pas=2.2, nus=()):
    n = max(1, round((a1 - a0) / pas))
    P_ = (lambda c, y, zz: V(c, y, zz)) if axe == "x" else (lambda c, y, zz: V(y, c, zz))
    cote = (1, 0, 0) if axe == "x" else (0, 1, 0)
    for k in range(1, n):
        c = a0 + (a1 - a0) * k / n
        poutre(m, [P_(c + 0.03 * math.sin(q * 1.3 + k), b0 + (b1 - b0) * q / 6, z - 0.22 - 0.1 * math.sin(math.pi * q / 6)) for q in range(7)], 0.44, 0.46, 0.08, "bois", cote)
        for (bb, s_, mur_) in ((b0 + 0.1, 1, 0 if axe == "x" else 3), (b1 - 0.1, -1, 2 if axe == "x" else 1)):      # corbeaux courbes, sauf au-dessus d'une baie
            pos = {0: lambda u: u - EPM, 1: lambda u: u, 2: lambda u: W + EPM - u, 3: lambda u: D - u}[mur_]
            if mur_ in nus or any(min(pos(tt[0]), pos(tt[1])) - 0.6 < c < max(pos(tt[0]), pos(tt[1])) + 0.6 for tt in TR[mur_]):
                continue
            poutre(m, [P_(c, bb - s_ * 0.06, z - 0.95), P_(c, bb + s_ * 0.1, z - 0.72), P_(c, bb + s_ * 0.4, z - 0.48)], 0.26, 0.26, 0.05, "bois", cote)


def meuble(nom, x0, y0, z0=0.066):
    t = C.Maillage("t")
    if nom == "meuble_table":
        for k in range(3):
            boite_r(t, (-0.02 + k * 0.305, -0.05 + R.uniform(-0.03, 0.03), 0.675), (0.275 + k * 0.305, 2.05 + R.uniform(-0.03, 0.03), 0.776), 0.035, "meuble", 0.004)
        for (x, y) in ((0.16, 0.28), (0.74, 0.28), (0.16, 1.72), (0.74, 1.72)):      # pieds tournés
            e = 0.05 * (1 if x > 0.4 else -1)
            t.tube([V(x + e, y, 0.0), V(x + e, y, 0.07), V(x + e * 0.8, y, 0.12), V(x, y, 0.38), V(x, y, 0.52), V(x, y, 0.69)], [0.075, 0.085, 0.06, 0.1, 0.065, 0.085], 10, "meuble")
        boite_r(t, (0.06, 0.2, 0.55), (0.84, 0.34, 0.68), 0.03, "meuble"); boite_r(t, (0.06, 1.66, 0.55), (0.84, 1.8, 0.68), 0.03, "meuble")
        poutre(t, [V(0.45, 0.28, 0.6), V(0.45, 1.0, 0.63), V(0.45, 1.72, 0.6)], 0.13, 0.12, 0.03, "meuble", (1, 0, 0))
        BC.append(((x0, y0, 0), (x0 + 0.9, y0 + 2, 0.8)))
    elif nom == "meuble_banc":
        boite_r(t, (-0.02, -0.03, 0.385), (0.37, 1.83, 0.47), 0.035, "meuble", 0.006)
        for y in (0.22, 1.44):
            bloc(t, [((0.33 if i_ & 1 else 0.02) + (0.0 if i_ & 4 else (0.04 if i_ & 1 else -0.04)), y + (0.15 if i_ & 2 else 0), 0.39 if i_ & 4 else 0.0) for i_ in range(8)], 0.03, "meuble")
        BC.append(((x0, y0, 0), (x0 + 0.34, y0 + 1.8, 0.47)))
    elif nom == "meuble_coffre":
        boite_r(t, (0.02, 0.02, 0.03), (0.98, 0.53, 0.4), 0.04, "meuble", 0.006)
        secs = [[V(x, 0.275 + 0.32 * math.cos(a) * e, 0.41 + 0.19 * math.sin(a) * e) for a in [math.pi * q / 7 for q in range(8)]] for (x, e) in ((-0.03, 0.9), (-0.01, 1.0), (0.5, 1.02), (1.01, 1.0), (1.03, 0.9))]
        i0 = len(t.f); t.loft([list(reversed(q)) for q in secs] if False else secs, "boiserie")
        for k in range(i0, len(t.f)):
            t.lisse[k] = True
        for x in (0.13, 0.74):
            boite_r(t, (x, -0.02, 0.02), (x + 0.12, 0.03, 0.42), 0.015, "metal")
            poutre(t, [V(x + 0.06, 0.275 + 0.335 * math.cos(a), 0.41 + 0.205 * math.sin(a)) for a in [math.pi * q / 6 for q in range(7)]], 0.12, 0.02, 0.005, "metal", (1, 0, 0))
        boite_r(t, (0.43, -0.03, 0.3), (0.57, 0.03, 0.46), 0.02, "metal")
        BC.append(((x0, y0, 0), (x0 + 1.0, y0 + 0.55, 0.6)))
    elif nom == "meuble_etagere":
        for x in (-0.03, 1.33):
            bloc(t, [((x + 0.1 if i_ & 1 else x), (0.37 if i_ & 2 else -0.02), (2.02 + 0.05 * (x > 0) if i_ & 4 else 0)) for i_ in range(8)], 0.03, "meuble", 0.006)
        for z in (0.1, 0.65, 1.2, 1.75):
            boite_r(t, (0.06, 0.0, z - 0.03), (1.34, 0.35, z + 0.04), 0.02, "meuble")
        poutre(t, [V(-0.1 + 1.6 * q / 4, 0.17, 2.1 + 0.07 * math.sin(math.pi * q / 4)) for q in range(5)], 0.42, 0.13, 0.04, "boiserie")
        t.boite((0.06, 0.33, 0.1), (1.34, 0.35, 2.0), "meuble")
        BC.append(((x0, y0, 0), (x0 + 1.4, y0 + 0.35, 2.0)))
    else:      # lit clos
        boite_r(t, (-0.02, -0.02, 0.0), (2.22, 1.1, 0.5), 0.05, "meuble", 0.006)
        boite_r(t, (0.06, 0.03, 0.49), (2.14, 1.03, 0.66), 0.06, "toile", 0.004)
        for x in (-0.04, 2.06):
            t.tube([V(x + 0.04 + (0.1 if x > 1 else 0), 0.07, z) for z in (0.48, 0.62, 0.68, 0.95, 1.2, 1.3, 1.45, 1.9, 2.02, 2.1)], [0.11, 0.11, 0.07, 0.095, 0.075, 0.1, 0.07, 0.075, 0.11, 0.11], 10, "boiserie")
        for k in range(4):
            boite_r(t, (0.0 + 0.55 * k, 1.03, 0.5), (0.54 + 0.55 * k, 1.1, 2.1), 0.02, "meuble")
        for k in range(2):
            boite_r(t, (0.12 + 0.31 * k, 0.03, 0.5), (0.42 + 0.31 * k, 0.1, 2.08), 0.025, "meuble")
        boite_r(t, (-0.08, -0.08, 2.22), (2.28, 1.12, 2.3), 0.03, "boiserie")
        poutre(t, [V(-0.08 + 2.36 * q / 6, 0.02, 2.13 + 0.08 * abs(math.sin(math.pi * q / 3))) for q in range(7)], 0.13, 0.2, 0.04, "boiserie")
        boite_r(t, (-0.06, 1.0, 2.04), (2.26, 1.1, 2.24), 0.03, "boiserie"); boite_r(t, (-0.06, 0.08, 2.06), (0.04, 1.02, 2.24), 0.03, "boiserie"); boite_r(t, (2.16, 0.08, 2.06), (2.26, 1.02, 2.24), 0.03, "boiserie")
        BC.append(((x0, y0, 0), (x0 + 2.2, y0 + 1.1, 0.66))); BC.append(((x0, y0 + 1.0, 0), (x0 + 2.2, y0 + 1.1, 2.2)))
        for x in (x0, x0 + 2.08):
            BC.append(((x, y0, 0), (x + 0.12, y0 + 0.12, 2.2)))
        BC.append(((x0 + 0.12, y0, 0), (x0 + 0.75, y0 + 0.1, 2.1)))
    ajouter(t, Tr((x0, y0, z0)))


for (n_, x_, y_, _) in MEUB:
    meuble(n_, x_, y_)
if QUI == "etage":
    for (n_, x_, y_) in (("meuble_lit_clos", 2.4, 5.85), ("meuble_coffre", 5.6, 0.4)):
        k0 = len(BC); meuble(n_, x_, y_, ZE + 0.006)
        BC[k0:] = [((a[0], a[1], a[2] + ZE), (b[0], b[1], b[2] + ZE)) for (a, b) in BC[k0:]]
MEUB = []
sol_bois(0, W, 0, D, 0.06)

atre_s(FOYER, HF)
if QUI == "etage":
    poutres_s("y", 0, D, 1.28, W + 0.1, H1 - 0.06, 2.2, (3,))
else:
    poutres_s(AXP, 0, W if AXP == "x" else D, -0.1, (D if AXP == "x" else W) + 0.1, HM, 2.7 if QUI == "ell" else 2.2, (3,) if QUI == "ell" else ())

# ------------------------------------------------------------------------------------------- ancrage et récit (2e saut)
def lame(t, p, d, h, w, mat):
    """Brin ou feuille : triangle plié vu des deux côtés."""
    lat = d.cross(V(0, 0, 1)); lat = lat.normalized() if lat.length > 0.01 else V(1, 0, 0)
    q = [p - lat * w, p + lat * w, p + d * 0.35 * h + V(0, 0, h * 0.6) - lat * w * 0.7, p + d * 0.35 * h + V(0, 0, h * 0.6) + lat * w * 0.7, p + d * h * 0.75 + V(0, 0, h)]
    b = len(t.v); t.v += [tuple(x) for x in q]; mi = t._m(mat)
    for f in ((0, 1, 3, 2), (2, 3, 4)):
        t.f.append(tuple(b + i for i in f)); t.lisse.append(True); t.mat.append(mi)
        t.f.append(tuple(b + i for i in reversed(f))); t.lisse.append(True); t.mat.append(mi)


def feuille(t, p, n, u, l, mat):
    """Feuille en losange bombé, vue des deux côtés ; n vers l'extérieur, u vers la pointe."""
    lat = n.cross(u).normalized()
    q = [p, p + u * l * 0.5 + lat * l * 0.38 + n * l * 0.02, p + u * l - n * l * 0.06, p + u * l * 0.5 - lat * l * 0.38 + n * l * 0.02, p + u * l * 0.5 + n * l * 0.12]
    b = len(t.v); t.v += [tuple(x) for x in q]; mi = t._m(mat)
    for f in ((0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)):
        t.f.append(tuple(b + i for i in f)); t.lisse.append(True); t.mat.append(mi)
    t.f.append((b + 3, b + 2, b + 1, b)); t.lisse.append(True); t.mat.append(mi)


def fleur(t, p, n, r, mat):
    u = n.cross(V(0.3, 0.2, 1)).normalized(); w = n.cross(u)
    for k in range(5):
        a = math.tau * k / 5
        feuille(t, p + n * 0.01, (n + (u * math.cos(a) + w * math.sin(a)) * -0.4).normalized(), (u * math.cos(a) + w * math.sin(a) + n * 0.35).normalized(), r, mat)
    boite_r(t, tuple(p - V(r, r, r) * 0.22 + n * r * 0.3), tuple(p + V(r, r, r) * 0.22 + n * r * 0.3), r * 0.1, "fleur_jaune")


def liane(t, pts, r0, r1, nf, n, taille, fleurs=0.0):
    """Tige qui grimpe, feuilles couchées sur le mur (n : vers l'extérieur), fleurs semées."""
    P_ = []
    for a, b in zip(pts, pts[1:]):
        for k in range(3):
            P_.append(a.lerp(b, k / 3) + V(R.uniform(-0.04, 0.04), 0, 0) * (abs(n.y) > 0.5) + V(0, R.uniform(-0.04, 0.04), 0) * (abs(n.x) > 0.5))
    P_.append(pts[-1])
    t.tube(P_, [r0 + (r1 - r0) * k / (len(P_) - 1) for k in range(len(P_))], 5, "bois")
    for k in range(nf):
        q = R.random() ** 0.8 * (len(P_) - 1); i_ = min(len(P_) - 2, int(q))
        p = P_[i_].lerp(P_[i_ + 1], q - i_)
        lat = n.cross(V(0, 0, 1)).normalized()
        o = lat * R.gauss(0, 0.16) + V(0, 0, R.gauss(0, 0.14))
        u = (lat * R.uniform(-1, 1) + V(0, 0, R.uniform(-1.0, 0.25)) + n * R.uniform(0.05, 0.45)).normalized()
        m_ = (n + u.cross(lat) * 0.2 + V(0, 0, 0.3)).normalized(); m_ = (m_ - u * m_.dot(u)).normalized()
        if R.random() < fleurs:
            fleur(t, p + o + n * R.uniform(0.06, 0.12), (n + V(R.uniform(-.4, .4), R.uniform(-.4, .4), 0.3)).normalized(), R.uniform(0.07, 0.1), "fleur")
        else:
            feuille(t, p + o + n * R.uniform(0.02, 0.1), m_, u, taille * R.uniform(0.7, 1.25), "feuille" if R.random() < 0.65 else "feuille_claire")


if QUI == "longue":
    t = C.Maillage("t")
    sol_ = lambda x, y: 0.0
    porte_x = lambda x: 4.2 < x < 7.6
    # terre tassée autour des murs, rigole creusée par l'eau du toit
    tour = []
    for (x0_, y0_, x1_, y1_) in ((-0.6, -0.6, 13.6, -0.6), (13.6, -0.6, 13.6, 6.6), (13.6, 6.6, -0.6, 6.6), (-0.6, 6.6, -0.6, -0.6)):
        n_ = round(max(abs(x1_ - x0_), abs(y1_ - y0_)) / 0.5)
        tour += [(x0_ + (x1_ - x0_) * k / n_, y0_ + (y1_ - y0_) * k / n_) for k in range(n_)]
    rangs_ = [(-0.1, 0.1), (0.3, 0.06), (0.62, 0.0), (0.85, -0.06), (1.1, -0.16)]
    G_ = []
    for (e, z_) in rangs_:
        l_ = []
        for (x, y) in tour:
            d = V(max(0, x - 13.0) - max(0, -x), max(0, y - 6.0) - max(0, -y), 0)
            dx = (1 if x > 13.5 else -1 if x < -0.5 else 0); dy = (1 if y > 6.5 else -1 if y < -0.5 else 0)
            v_ = V(dx, dy, 0); v_ = v_ / max(1, v_.length) * (1.2 if dx and dy else 1)
            o_ = e + (0.28 * sn(x * 0.6, y * 0.6, 4) if e > 0.5 else 0) + (0.2 if e > 1.4 else 0)
            zz = z_ * (0.15 if porte_x(x) and y < 0 and z_ > 0 else 1.0) + 0.02 * sn(x * 1.7, y * 1.7, e)
            l_.append(V(x + v_.x * o_, y + v_.y * o_, zz))
        G_.append(l_)
    b_, mi_, nt_ = len(t.v), t._m("terre"), len(tour)
    for l_ in G_ + [[V(p.x, p.y, -0.25) for p in G_[-1]], [V(p.x, p.y, -0.25) for p in G_[0]]]:
        t.v += [tuple(p) for p in l_]
    nr_ = len(G_) + 2
    for i in range(nr_):
        for j in range(nt_):
            a, b = b_ + i * nt_ + j, b_ + i * nt_ + (j + 1) % nt_
            c, d = b_ + ((i + 1) % nr_) * nt_ + (j + 1) % nt_, b_ + ((i + 1) % nr_) * nt_ + j
            t.f.append((a, d, c, b)); t.lisse.append(True); t.mat.append(mi_)

    def au_pied(e0, e1):
        while True:
            c = R.random()
            x, y = (R.uniform(-0.8, 13.8), -0.6 - R.uniform(e0, e1)) if c < 0.45 else (R.uniform(-0.8, 13.8), 6.6 + R.uniform(e0, e1)) if c < 0.7 else (13.6 + R.uniform(e0, e1), R.uniform(-0.6, 6.6)) if c < 0.87 else (-0.6 - R.uniform(e0, e1), R.uniform(-0.6, 6.6))
            if y < 0 and porte_x(x) or x < -0.5 and 1.4 < y < 4.6 or y < 0 and 7.1 < x < 8.6:
                continue
            return x, y
    for k in range(46):      # cailloux, surtout dans la rigole
        x, y = au_pied(0.85, 1.25) if k < 30 else au_pied(0.3, 1.6)
        r_ = R.uniform(0.04, 0.12)
        _bloc0(t, [(x + (r_ if i & 1 else -r_) * R.uniform(0.8, 1.2), y + (r_ if i & 2 else -r_) * R.uniform(0.8, 1.2), (r_ * 0.8 if i & 4 else -0.08)) for i in range(8)], r_ * 0.5, "pierre", r_ * 0.15)
    for k in range(150):      # herbes hautes et fleurs contre le mur
        x, y = au_pied(0.28, 0.75)
        hh = R.uniform(0.28, 0.62)
        for _ in range(4):
            a = R.uniform(0, math.tau)
            lame(t, V(x + R.gauss(0, 0.07), y + R.gauss(0, 0.07), 0.02), V(math.cos(a), math.sin(a), 0) * 0.5, hh * R.uniform(0.6, 1.1), R.uniform(0.018, 0.03), "feuille" if R.random() < 0.5 else "feuille_claire")
        if k % 2 == 0:
            h2 = hh * 1.15
            t.tube([V(x, y, 0), V(x + 0.03, y, h2)], 0.009, 3, "feuille")
            fleur(t, V(x + 0.03, y, h2), V(R.uniform(-.3, .3), R.uniform(-.6, .1), 1).normalized(), R.uniform(0.07, 0.11), R.choice(("fleur", "fleur_jaune", "chaux")))
    # rosier à l'angle sud-est, lierre sur la cheminée, jeune lierre au nord
    sud = lambda x, z, e=0.06: V(x, -EPM - 0.03 - fruit(z, HM) - e - (0.1 if z < 0.8 else 0), z)
    liane(t, [sud(12.75, 0.0, 0.2), sud(12.65, 0.8, 0.12), sud(12.8, 1.7), sud(12.55, 2.4), sud(12.2, 2.85), sud(11.2, 2.9), sud(10.4, 2.75)], 0.06, 0.02, 210, V(0, -1, 0), 0.25, 0.2)
    liane(t, [sud(12.85, 0.0, 0.22), sud(13.0, 1.1, 0.14), sud(13.05, 2.0, 0.12), sud(12.95, 2.8, 0.1)], 0.045, 0.02, 110, V(0, -1, 0), 0.24, 0.2)
    chm = lambda y, z: V(-EPM - fut(z)[1] - 0.07, 3 + y, z) + pen(z)
    liane(t, [chm(-0.9, 0.0), chm(-0.7, 1.2), chm(-0.4, 2.4), chm(-0.35, 3.6), chm(-0.1, 4.8), chm(0.1, 6.0)], 0.06, 0.015, 230, V(-1, 0, 0), 0.25)
    liane(t, [chm(0.9, 0.0), chm(0.8, 1.2), chm(0.5, 2.6), chm(0.4, 4.0)], 0.05, 0.015, 130, V(-1, 0, 0), 0.24)
    # mousse en coussins : pied des chaînes, épaule de cheminée, appuis
    for (x, y, z, r_) in [(-0.72 - 0.2, -0.95, 0.34, 0.2), (13.95, -0.9, 0.4, 0.22), (-1.5, 1.85, 3.46, 0.22), (-1.52, 4.12, 3.56, 0.2), (13.9, 6.9, 0.5, 0.2), (3.1, -1.0, 0.62, 0.16), (9.2, -1.0, 0.64, 0.16)]:
        S_ = [[V(x + r_ * q * math.cos(a) * (1 + 0.2 * math.sin(3 * a)), y + r_ * q * math.sin(a), z + r_ * 0.45 * h_) for a in [math.tau * k / 8 for k in range(8)]] for (q, h_) in ((1.0, 0), (0.95, 0.45), (0.65, 0.85), (0.1, 1.0))]
        i0 = len(t.f); t.loft([list(S) for S in S_], "mousse")
        for k in range(i0, len(t.f)):
            t.lisse[k] = True
    # gouttière de bois sous l'égout sud, crochets, descente dans un tonneau
    ye = D / 2 - demi - 0.05
    ga = lambda x: V(x, ye - 0.1, dessous(x, -demi) + 0.2 - 0.008 * (x - 6.5))
    xs_ = [X0 + 0.15 + (X1 - X0 + 0.1) * k / 22 for k in range(23)]
    arc = [(0.11, 0.05), (0.105, -0.05), (0.06, -0.1), (-0.06, -0.1), (-0.105, -0.05), (-0.11, 0.05), (-0.085, 0.05), (-0.085, -0.04), (-0.04, -0.08), (0.04, -0.08), (0.085, -0.04), (0.095, 0.05)]
    sec_ = [[ga(x) + V(0, u, w) for (u, w) in arc] for x in xs_]
    n0 = (sec_[0][1] - sec_[0][0]).cross(sec_[1][0] - sec_[0][0]).dot(V(0, 1, 0))
    t.loft(sec_ if n0 > 0 else [list(reversed(q)) for q in sec_], "bois")
    for x in (1.0, 3.2, 8.4, 10.8, 13.0):
        p = ga(x)
        t.tube([p + V(0, 0.16, 0.1), p + V(0, 0.15, -0.08), p + V(0, 0, -0.16), p + V(0, -0.15, -0.06), p + V(0, -0.15, 0.07)], 0.018, 5, "metal")
    pe = ga(xs_[-1] - 0.08)
    t.tube([pe + V(0, 0, -0.06), pe + V(-0.05, 0.1, -0.3), V(14.25, -1.35, 1.6), V(14.22, -1.32, 1.12)], 0.06, 7, "bois")
    c = V(14.2, -1.3, 0)
    pr_ = [(0.0, 0.3), (0.12, 0.35), (0.45, 0.4), (0.78, 0.36), (0.95, 0.31)]
    t.loft([[c + V(q * math.cos(a), q * math.sin(a), z) for a in [math.tau * k / 14 for k in range(14)]] for (z, q) in pr_], "meuble")
    for (z, q) in ((0.14, 0.362), (0.34, 0.395), (0.6, 0.395), (0.82, 0.358)):
        t.loft([[c + V((q + e) * math.cos(a), (q + e) * math.sin(a), z + dz) for a in [math.tau * k / 14 for k in range(14)]] for (e, dz) in ((-0.01, -0.045), (0.022, -0.035), (0.022, 0.035), (-0.01, 0.045))], "metal")
    t.poly([c + V(0.28 * math.cos(a), 0.28 * math.sin(a), 0.952) for a in [math.tau * k / 12 for k in range(12)]], "verre"); BC.append(((13.85, -1.65, 0), (14.55, -0.95, 0.95)))
    # rapiéçage du chaume : une pièce de paille neuve, cousue
    def tois(x, v, h_):
        dy = -v * demi
        n_ = V(0, -(MO + deb * 0.92) / demi, 1).normalized()
        return V(x, D / 2 + dy, dessous(x, dy) + 0.76) + n_ * h_
    for (xa_, xb_, va_, vb_) in ((8.6, 10.5, 0.36, 0.56), (1.2, 2.3, 0.6, 0.76)):
        N_ = 7
        gr = [[tois(xa_ + (xb_ - xa_) * i / N_ + 0.05 * math.sin(j * 2.1), va_ + (vb_ - va_) * j / 5 + (0.015 * math.sin(i * 2.6) if j == 5 else 0), 0.07 * math.sin(math.pi * min(1, (i + 0.35) / (N_ + 0.7))) + 0.035) for j in range(6)] for i in range(N_ + 1)]
        sec_ = [l_ + [p - V(0, 0, 0.3) for p in reversed(l_)] for l_ in gr]
        n0 = (sec_[0][1] - sec_[0][0]).cross(sec_[0][-1] - sec_[0][0]).dot(V(1, 0, 0))
        i0 = len(t.f); t.loft(sec_ if n0 < 0 else [list(reversed(q)) for q in sec_], "chaume_sec")
        for k in range(i0, len(t.f)):
            t.lisse[k] = True
        for j in (1, 4):      # couture
            for i in range(N_):
                a_, b2_ = gr[i][j] + V(0, -0.02, 0.03), gr[i + 1][j] + V(0, -0.02, 0.03)
                t.tube([a_, (a_ + b2_) / 2 + V(0, -0.03, 0.05), b2_], 0.02, 4, "cordage")
    # bacs à fleurs sous trois fenêtres
    for (xa_, xb_) in ((1.35, 2.55), (8.75, 9.95), (11.45, 12.45)):
        yb_ = -EPM - 0.42
        z_ = 0.66
        boite_r(t, (xa_, yb_ - 0.14, z_), (xb_, yb_ - 0.08, z_ + 0.27), 0.022, "boiserie", 0.006); boite_r(t, (xa_, yb_ + 0.14, z_), (xb_, yb_ + 0.2, z_ + 0.27), 0.022, "boiserie", 0.006)
        for x in (xa_ - 0.03, xb_ - 0.03):
            boite_r(t, (x, yb_ - 0.15, z_ - 0.01), (x + 0.07, yb_ + 0.21, z_ + 0.29), 0.022, "bois", 0.006)
        t.boite((xa_ + 0.03, yb_ - 0.08, z_ + 0.02), (xb_ - 0.03, yb_ + 0.14, z_ + 0.22), "terre")
        for x in (xa_ + 0.15, xb_ - 0.15):
            poutre(t, [V(x, yb_ + 0.3, z_ - 0.35), V(x, yb_ + 0.12, z_ - 0.18), V(x, yb_ - 0.05, z_ - 0.02)], 0.09, 0.09, 0.02, "bois", (1, 0, 0))
        for k in range(40):
            x = R.uniform(xa_ + 0.1, xb_ - 0.1); y = yb_ + R.uniform(-0.12, 0.12)
            a = R.uniform(0, math.tau); u = V(math.cos(a), math.sin(a) - 0.5, R.uniform(0.1, 1.2)).normalized(); n_ = (V(0, 0, 1) - u * u.z); n_ = n_.normalized() if n_.length > 0.05 else V(0, -1, 0)
            feuille(t, V(x, y, z_ + 0.26), n_, u, R.uniform(0.2, 0.32), "feuille" if k % 2 else "feuille_claire")
        for k in range(11):
            p = V(R.uniform(xa_ + 0.12, xb_ - 0.12), yb_ + R.uniform(-0.2, 0.08), z_ + R.uniform(0.36, 0.52))
            fleur(t, p, V(R.uniform(-.3, .3), -0.8, 0.8).normalized(), R.uniform(0.08, 0.11), R.choice(("fleur", "fleur", "fleur_jaune", "chaux")))
    # lanterne sur potence à droite de la porte
    p = V(7.42, -EPM - 0.1, 2.25)
    boite_r(t, (p.x - 0.07, p.y - 0.03, 1.95), (p.x + 0.07, p.y + 0.14, 2.45), 0.025, "bois")
    t.tube([p + V(0, 0, 0.1), p + V(0, -0.3, 0.2), p + V(0, -0.52, 0.14), p + V(0, -0.55, 0.06)], 0.024, 6, "metal"); t.tube([p + V(0, 0, -0.18), p + V(0, -0.2, 0.0), p + V(0, -0.32, 0.18)], 0.018, 5, "metal")
    o = p + V(0, -0.55, -0.36)
    t.tube([o, o + V(0, 0, 0.035)], 0.13, 8, "laiton"); t.tube([o + V(0, 0, 0.035), o + V(0, 0, 0.28)], 0.085, 8, "flamme")
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        t.tube([o + V(0.105 * math.cos(a), 0.105 * math.sin(a), 0.03), o + V(0.105 * math.cos(a), 0.105 * math.sin(a), 0.29)], 0.015, 4, "laiton")
    t.tube([o + V(0, 0, 0.28), o + V(0, 0, 0.31), o + V(0, 0, 0.39), o + V(0, 0, 0.43)], [0.155, 0.155, 0.075, 0.03], 8, "laiton")
    # bûches sous la fenêtre, gaffe et pelle appuyées, filet qui sèche au mur
    for g in range(4):
        for k in range(5 - g % 2):
            q = R.uniform(0.11, 0.135); x = 7.25 + (0.14 if g % 2 else 0) + 0.27 * k
            t.tube([V(x, -EPM - 0.34, q + g * 0.225), V(x + R.uniform(-.02, .02), -EPM - 1.0 - R.uniform(0, 0.1), q + g * 0.225)], q, 8, "bois" if R.random() < 0.6 else "meuble")
    BC.append(((7.1, -1.65, 0), (8.5, -EPM, 0.9)))
    t.tube([V(4.12, -EPM - 0.95, 0.02), V(4.3, -EPM - 0.26, 2.5)], 0.032, 7, "meuble"); t.tube([V(4.3, -EPM - 0.26, 2.5), V(4.31, -EPM - 0.2, 2.68)], [0.03, 0.005], 6, "metal"); t.tube([V(4.295, -EPM - 0.27, 2.44), V(4.24, -EPM - 0.39, 2.5), V(4.2, -EPM - 0.41, 2.4)], 0.016, 5, "metal")
    t.tube([V(4.42, -EPM - 0.75, 0.3), V(4.38, -EPM - 0.3, 1.55)], 0.026, 7, "meuble"); boite_r(t, (4.28, -EPM - 0.9, 0.02), (4.58, -EPM - 0.76, 0.36), 0.03, "metal", 0.01)
    boite_r(t, (3.5, -EPM - 0.2, 2.42), (4.45, -EPM - 0.1, 2.52), 0.025, "bois", 0.008)
    gr = [[V(3.55 + 0.63 * i / 8, -EPM - 0.24 - fruit(2.4 - 1.5 * j / 6, HM) - 0.05 * math.sin(i * 1.5 + j) - 0.1 * (j / 6), 2.42 - 1.45 * j / 6 + 0.16 * math.sin(i * 0.8) * (j / 6)) for i in range(9)] for j in range(7)]
    for l_a, l_b in zip(gr, gr[1:]):
        for i in range(8):
            t.poly([l_a[i], l_a[i + 1], l_b[i + 1], l_b[i]], "filet", True)
    for i in range(0, 9, 2):
        t.tube([gr[0][i] + V(-0.07, -0.02, 0.03), gr[0][i] + V(-0.03, -0.02, 0.03), gr[0][i] + V(0.03, -0.02, 0.03), gr[0][i] + V(0.07, -0.02, 0.03)], [0.035, 0.055, 0.055, 0.035], 6, "brique")
    ajouter(t, Matrix.Identity(4))

# ------------------------------------------------------------------------------------------- peinture couleur cuite
if PEINT:
    peindre_kit.TUILES.update({"pierre": "style_pierre", "claire": "style_pierre_claire", "chaux": "style_chaux", "chaume": "style_chaume", "chaume_sec": "style_chaume_sec", "bois": "style_bois", "boiserie": "style_boiserie", "meuble": "style_meuble", "sol": "style_sol", "bardeau": "style_bardeau", "brique": "style_brique", "vitre": "style_vitre", "feuille": "style_feuille", "feuille_claire": "style_feuille_claire", "fleur": "style_fleur", "fleur_jaune": "style_fleur_jaune", "terre": "style_terre"})
    if QUI == "trapue":
        peindre_kit.TUILES["boiserie"] = "style_boiserie_ocre"
    peindre_kit.TUILES["ardoise"] = "style_ardoise"
    if QUI in ("ell", "etage"):
        peindre_kit.TUILES["boiserie"] = {"ell": "style_boiserie_rouge", "etage": "style_boiserie_verte"}[QUI]
    peindre_kit.taille_lumiere = lambda n, g: 2048 if n > 5000 else 512
    _prep0 = peindre_kit.preparer
    PAL = {"pierre": [(1.02, 0.95, 0.86), (0.92, 0.91, 0.94), (0.82, 0.81, 0.82), (1.0, 0.88, 0.78), (0.86, 0.9, 0.84), (0.76, 0.73, 0.72)],
           "claire": [(1, 0.97, 0.9), (0.95, 0.9, 0.85), (0.92, 0.93, 0.95)],
           "bois": [(1, 0.92, 0.85), (0.85, 0.8, 0.8), (0.95, 0.82, 0.7), (0.78, 0.74, 0.76)],
           "boiserie": [(1, 1, 1), (0.86, 0.95, 0.95), (0.9, 0.92, 1.0), (0.82, 0.86, 0.9)],
           "chaux": [(1, 0.98, 0.95)], "ardoise": [(1, 1, 1), (0.86, 0.9, 1.0), (1.0, 0.94, 0.9), (0.78, 0.8, 0.86), (0.9, 0.98, 0.94)], "bardeau": [(1, 0.95, 0.88), (0.84, 0.82, 0.88), (1.0, 0.82, 0.68), (0.76, 0.72, 0.78), (0.9, 0.96, 0.8)], "meuble": [(1, 0.95, 0.9), (0.88, 0.84, 0.82), (1.0, 0.88, 0.76)], "chaume": [(1, 1, 1), (0.95, 0.94, 0.92), (1.03, 0.99, 0.93)], "chaume_sec": [(0.97, 0.95, 0.92)]}

    def ilots_vitre(bm, ivit):
        vu, r = set(), []
        for f in bm.faces:
            if f.material_index not in ivit or f.index in vu:
                continue
            pile, vs = [f], set(); vu.add(f.index)
            while pile:
                g = pile.pop(); vs |= set(g.verts)
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in vu:
                            vu.add(h.index); pile.append(h)
            r.append(list(vs))
        return r

    def preparer_s(ob, rnd):
        _prep0(ob, rnd)
        me = ob.data
        car, att = me.uv_layers["carreaux"].data, me.color_attributes["teinte"].data
        bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
        ivit = {k for k, mt in enumerate(me.materials) if "vitre" in mt.name}
        VITRES = [sum((v.co for v in q), Vector()) / len(q) for q in ilots_vitre(bm, ivit)]
        vu = set()
        for f in bm.faces:
            if f.index in vu:
                continue
            pile, ilot = [f], []
            vu.add(f.index)
            while pile:
                g = pile.pop(); ilot.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in vu:
                            vu.add(h.index); pile.append(h)
            nm = me.materials[f.material_index].name.replace("argile_", "").split(".")[0]
            vs = [v.co for g in ilot for v in g.verts]
            dim = [max(v[k] for v in vs) - min(v[k] for v in vs) for k in range(3)]
            lg = max(range(3), key=lambda k: dim[k])
            dec_ = (rnd.random() * 3, rnd.random() * 3)
            teinte = rnd.choice(PAL[nm]) if nm in PAL else None
            va = 1.0 if nm == "chaux" else rnd.uniform(0.9, 1.06)
            for g in ilot:
                n = g.normal
                for l in g.loops:
                    v = l.vert.co
                    if teinte and globals().get("HERO") and nm in ("chaume", "chaume_sec", "chaux"):      # chaque mèche, chaque passage de truelle a sa teinte
                        n1, n2 = noise.noise(Vector((v.x * 2.1, v.y * 0.35, v.z * 0.35 + len(nm)))), noise.noise(Vector((v.x * 0.45, v.y * 0.45, v.z * 0.45 + 9)))
                        k_ = 0.2 if nm != "chaux" else 0.05
                        att[l.index].color = (*[max(0, min(1, q * 0.92 * (1 + k_ * n1) * (1 + h_ * n2))) for q, h_ in zip(teinte, (0.04, 0.02, -0.05))], 1.0)
                    elif teinte:
                        att[l.index].color = (*[max(0, min(1, q * va * 0.92)) for q in teinte], 1.0)
                    if nm in ("bois", "boiserie", "meuble", "bardeau", "ardoise"):      # le fil suit la pièce
                        ax = max(range(3), key=lambda k: abs(n[k]))
                        aut = [k for k in range(3) if k != lg and k != ax] or [k for k in range(3) if k != lg]
                        car[l.index].uv = (v[lg] + dec_[0], v[aut[0]] + dec_[1])
                    elif nm == "chaux" and globals().get("HERO"):
                        ax = max(range(3), key=lambda k: abs(n[k])); h_, w_ = [(1, 2), (0, 2), (0, 1)][ax]
                        a_, b_ = v[h_] * 0.94 + v[w_] * 0.34, v[w_] * 0.94 - v[h_] * 0.34
                        car[l.index].uv = (a_ * 0.46 + 0.35 * noise.noise(Vector((a_ * 0.33, b_ * 0.33, 2.0 + ax))), b_ * 0.46 + 0.35 * noise.noise(Vector((a_ * 0.33, b_ * 0.33, 12.0 + ax))))
                    elif nm == "vitre":      # les quatre carreaux d'une fenêtre : 0 à 2, pour que la lueur du dedans les traverse
                        hx = 0 if dim[0] > dim[1] else 1
                        c_ = sum(vs, Vector()) / len(vs)
                        pr = [q for q in VITRES if (q - c_).length < 0.9]
                        mn, mx = [min(q[k] for q in pr) - dim[k] / 2 for k in (hx, 2)], [max(q[k] for q in pr) + dim[k] / 2 for k in (hx, 2)]
                        car[l.index].uv = tuple(2 * (v[k] - a_) / max(0.01, b_ - a_) for k, a_, b_ in zip((hx, 2), mn, mx))
                    elif nm in ("chaume", "chaume_sec"):      # le brin descend la pente
                        car[l.index].uv = (v.x, math.copysign(math.hypot(v.y - D / 2, (HM + MO - v.z)), v.y - D / 2) + (dec_[1] if globals().get("HERO") else 0)) if abs(n.x) < 0.75 else (v.y, v.z)
                    elif nm in ("pierre", "claire"):
                        car[l.index].uv = (car[l.index].uv[0] + dec_[0], car[l.index].uv[1] + dec_[1])
        bm.free()
    peindre_kit.preparer = preparer_s

    HERO_P = globals().get("HERO", False)

    def cuire_s(ob, taille, dossier):
        fin_, taille = taille, taille * 2      # cuit deux fois plus fin, puis réduit : bords doux
        sc_ = bpy.context.scene
        img = bpy.data.images.new("lum_" + ob.name, taille, taille); img.colorspace_settings.name = "Non-Color"
        anciens = list(ob.data.materials)
        maison_ = ob.name == NOM
        for k, mt in enumerate(anciens):
            nm = mt.name.replace("argile_", "").split(".")[0]
            b = bpy.data.materials.new("cuit_" + nm); b.use_nodes = True
            nt = b.node_tree; nt.nodes.clear(); N, L = nt.nodes.new, nt.links.new

            def mr(src, a, c, x, y, lisse=False):
                r = N("ShaderNodeMapRange"); r.interpolation_type = "SMOOTHSTEP" if lisse else "LINEAR"
                for kk, vv in zip(("From Min", "From Max", "To Min", "To Max"), (a, c, x, y)):
                    r.inputs[kk].default_value = vv
                L(src, r.inputs["Value"]); return r.outputs["Result"]

            def mi(f, a, c, mode="MIX"):
                x = N("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = mode
                for idx, v in ((0, f), (6, a), (7, c)):
                    if hasattr(v, "node"):
                        L(v, x.inputs[idx])
                    else:
                        x.inputs[idx].default_value = v if idx == 0 else (*v, 1)
                return x.outputs[2]

            def op(o_, a, c):
                x = N("ShaderNodeMath"); x.operation = o_
                for kk, v in enumerate((a, c)):
                    if hasattr(v, "node"):
                        L(v, x.inputs[kk])
                    else:
                        x.inputs[kk].default_value = v
                return x.outputs[0]

            def bruit(ech, sx, sy, sz, detail=1.0, dec_=0.0):
                mp_ = N("ShaderNodeMapping"); mp_.inputs["Scale"].default_value = (sx, sy, sz); mp_.inputs["Location"].default_value = (dec_, dec_ * 2, dec_)
                L(geo.outputs["Position"], mp_.inputs["Vector"])
                x = N("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = ech; x.inputs["Detail"].default_value = detail
                L(mp_.outputs[0], x.inputs["Vector"]); return x.outputs[0]
            geo, ao, ao2, sep, sepn, bev, dp = N("ShaderNodeNewGeometry"), N("ShaderNodeAmbientOcclusion"), N("ShaderNodeAmbientOcclusion"), N("ShaderNodeSeparateXYZ"), N("ShaderNodeSeparateXYZ"), N("ShaderNodeBevel"), N("ShaderNodeVectorMath")
            L(geo.outputs["Position"], sep.inputs[0]); L(geo.outputs["Normal"], sepn.inputs[0])
            ao.inputs["Distance"].default_value = 0.28; ao2.inputs["Distance"].default_value = 1.3; ao.samples = ao2.samples = 12
            bev.inputs["Radius"].default_value = 0.07; bev.samples = 6
            dp.operation = "DOT_PRODUCT"; L(bev.outputs[0], dp.inputs[0]); L(geo.outputs["True Normal"], dp.inputs[1])
            col = mi(0.0, (1, 1, 1), (1, 1, 1))
            if maison_:      # 1. grand dégradé : violet sombre au pied, crème chaud en haut
                z = op("ADD", sep.outputs["Z"], mr(bruit(0.7, 1, 1, 1), 0.3, 0.7, -0.35, 0.35))
                if nm in ("chaume", "chaume_sec") or (nm == "bardeau" and QUI == "trapue" or nm == "ardoise"):
                    g = mr(z, 2.6, 7.6, 0, 1, True)
                    col = mi(g, (0.62, 0.5, 0.52), (1.2, 1.1, 0.92))
                else:
                    g = mr(z, -0.1, 2.3, 0, 1, True)
                    col = mi(g, (0.6, 0.56, 0.68), (1.08, 1.03, 0.97))
                    # mousse et humidité au ras du sol
                    mo = op("MULTIPLY", mr(z, 0.0, 0.75, 1, 0, True), mr(bruit(1.6, 1, 1, 1, 2, 3), 0.42, 0.56, 0, 0.75, True))
                    col = mi(mo, col, (0.5, 0.66, 0.36))
            else:      # meuble ou objet : petit dégradé de bas en haut
                zs_ = [v.co.z for v in ob.data.vertices]
                col = mi(mr(sep.outputs["Z"], min(zs_), min(zs_) + 0.75 * (max(zs_) - min(zs_)) + 0.01, 0, 1, True), (0.72, 0.68, 0.76), (1.1, 1.06, 0.99))
            if HERO_P and nm == "joint":
                col = mi(1.0, col, (1.45, 1.38, 1.3), "MULTIPLY")
            # 2. température et coups de pinceau : larges plages posées, à bord net
            s_ = (1, 1, 0.28) if nm in ("chaux",) else (1.6, 0.5, 0.5) if nm in ("chaume", "chaume_sec") else (1, 1, 1)
            chaud = mr(bruit(0.55, 1, 1, 1, 1, 7), 0.4, 0.6, 0, 1, True)
            col = mi(1.0, col, mi(chaud, (0.93, 0.97, 1.07), (1.07, 1.0, 0.91)), "MULTIPLY")
            if HERO_P and maison_:      # grandes plages de couleur : rose, ocre, gris-bleu, vert, propres à chaque matière
                for dec_, f_, c_ in (((2.0, 0.5, (1.05, 0.96, 0.92)), (6.0, 0.52, (0.92, 0.97, 1.03)), (11.0, 0.53, (1.03, 1.0, 0.88)), (15.0, 0.54, (0.93, 0.98, 0.9))) if nm in ("chaux", "pierre", "claire") else ((2.0, 0.54, (1.04, 0.92, 0.84)), (6.0, 0.55, (0.84, 0.9, 0.96)), (11.0, 0.56, (1.05, 1.06, 0.9)))):
                    col = mi(1.0, col, mi(mr(bruit(0.8, 1, 1, 1, 2, dec_), f_, f_ + 0.2, 0, 0.9, True), (1, 1, 1), c_), "MULTIPLY")
            for ech, dec_, f_, c_ in (((2.2, 1.0, 0.53, (0.78, 0.75, 0.87)), (3.4, 5.0, 0.58, (1.2, 1.13, 0.98)), (6.5, 9.0, 0.6, (1.14, 1.08, 1.0)), (5.2, 13.0, 0.61, (0.86, 0.8, 0.86))) if HERO_P else ((2.2, 1.0, 0.55, (0.84, 0.82, 0.9)), (3.4, 5.0, 0.6, (1.13, 1.08, 0.98)), (6.5, 9.0, 0.62, (1.1, 1.06, 1.0)))):
                masque = mr(bruit(ech, *s_, 0.6, dec_), f_, f_ + 0.025, 0, 0.8 if not (HERO_P and "chaume" in nm) else 0.35)
                col = mi(1.0, col, mi(masque, (1, 1, 1), c_), "MULTIPLY")
            if (nm in ("chaume", "chaume_sec") or (nm == "bardeau" and QUI == "trapue" or nm == "ardoise")) and maison_:      # mousse au nord et en plaques, franges sombres sous chaque étage
                mo = op("MULTIPLY", mr(bruit(0.42, 1, 1, 1, 2, 2), 0.5, 0.6, 0, 1, True), mr(sep.outputs["Y"], -3, 8, 0.35, 0.95))
                col = mi(mo, col, (0.58, 0.76, 0.34))
            if HERO_P and maison_ and nm == "chaux":      # coulures de pluie : sous le toit et sous les appuis, verdies au pied
                cr_ = op("MULTIPLY", mr(bruit(1.9, 1, 1, 0.09, 2, 23), 0.52, 0.66, 0, 1, True), mr(sep.outputs["Z"], 1.2, 3.3, 0.15, 0.6, True))
                col = mi(cr_, col, (0.72, 0.64, 0.6))
                bl_ = mr(bruit(0.9, 1, 1, 1, 3, 51), 0.56, 0.62, 0, 0.55, True)      # badigeon refait par plaques
                col = mi(1.0, col, mi(bl_, (1, 1, 1), (1.14, 1.12, 1.06)), "MULTIPLY")
            if HERO_P and maison_ and nm in ("pierre", "claire", "brique"):      # suie du couronnement
                su_ = op("MULTIPLY", mr(sep.outputs["Z"], ZC - 1.3, ZC + 0.7, 0, 1, True), mr(bruit(2.6, 1, 1, 0.16, 2, 17), 0.36, 0.56, 0.35, 1, True))
                su_ = op("MULTIPLY", su_, mr(sep.outputs["X"], 0.3, 0.0, 0, 0.8))
                col = mi(su_, col, (0.27, 0.22, 0.26))
                co_ = op("MULTIPLY", mr(sep.outputs["Z"], ZC + 0.25, ZC - 2.4, 1, 0, True), mr(bruit(2.4, 1, 1, 0.07, 1, 41), 0.55, 0.64, 0, 0.75, True))      # coulures sous le couronnement
                co_ = op("MULTIPLY", op("MULTIPLY", co_, mr(sep.outputs["Z"], ZC - 2.6, ZC - 2.0, 0, 1)), mr(sep.outputs["X"], 0.3, 0.0, 0, 1))
                col = mi(co_, col, (0.36, 0.3, 0.34))
            # 3. orientation : dessus au soleil, dessous violet
            col = mi(mr(sepn.outputs["Z"], -0.2, -0.9, 0, 0.75, True), col, (0.55, 0.45, 0.62)); col = mi(1.0, col, mi(mr(sepn.outputs["Z"], 0.1, 1, 0, 1), (1, 1, 1), (1.12, 1.07, 0.96)), "MULTIPLY")
            # 4. creux peints : petits et serrés, puis larges
            col = mi(1.0, col, mi(mr(ao.outputs["AO"], 0.25, 0.85, 0, 1, True), (0.42, 0.33, 0.46), (1, 1, 1)), "MULTIPLY")
            col = mi(1.0, col, mi(mr(ao2.outputs["AO"], 0.15, 0.9, 0, 1), (0.6, 0.54, 0.68), (1, 1, 1)), "MULTIPLY")
            # 5. arêtes usées, crème, interrompues
            ar = op("MULTIPLY", mr(dp.outputs["Value"], 0.985, 0.86, 0, 1, True), mr(bruit(4.0, 1, 1, 1, 1, 4), 0.36, 0.5, 0.15, 1, True))
            ar = op("MULTIPLY", ar, mr(ao.outputs["AO"], 0.6, 0.9, 0, 1))
            col = mi(ar, col, mi(1.0, col, (1.75, 1.62, 1.35), "MULTIPLY"))
            hsv = N("ShaderNodeHueSaturation"); hsv.inputs["Saturation"].default_value = 1.05; L(col, hsv.inputs["Color"])
            fin = mi(1.0, hsv.outputs[0], (0.5, 0.5, 0.5), "MULTIPLY")
            em, out = N("ShaderNodeEmission"), N("ShaderNodeOutputMaterial")
            L(fin, em.inputs[0]); L(em.outputs[0], out.inputs[0])
            tex, uv = N("ShaderNodeTexImage"), N("ShaderNodeUVMap")
            tex.image = img; uv.uv_map = "lumiere"; L(uv.outputs[0], tex.inputs[0]); nt.nodes.active = tex
            ob.data.materials[k] = b
        # les normales de cuisson sont celles du jeu : lisses et pondérées
        sc_.render.bake.use_selected_to_active = False; sc_.render.bake.margin = 8
        bpy.ops.object.bake(type="EMIT")
        a = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
        moy = float(a[:, 0].mean())
        ch = os.path.join(dossier, "kit_%s_lumiere.png" % ob.name)
        B_ = a.reshape(taille // 2, 2, taille // 2, 2, 4).mean(axis=(1, 3))
        im2 = bpy.data.images.new("lr_" + ob.name, fin_, fin_); im2.colorspace_settings.name = "Non-Color"
        im2.pixels[:] = B_.ravel().tolist(); im2.filepath_raw = ch; im2.file_format = "PNG"; im2.save()
        for k, x in enumerate(anciens):
            ob.data.materials[k] = x
        uvl = ob.data.uv_layers["lumiere"].data; A = a.reshape(taille, taille, 4); n_ = 0
        ob.data.calc_loop_triangles()
        for p in ob.data.loop_triangles:
            u, v = (sum(uvl[li].uv[k_] for li in p.loops) / 3 for k_ in (0, 1))
            if p.area > 0.002 and A[min(taille - 1, max(0, int(v * taille))), min(taille - 1, max(0, int(u * taille))), :3].max() < 0.04:
                n_ += 1; print("NOIRE", ob.data.materials[p.material_index].name, [round(q, 2) for q in p.center], round(p.area, 4))
        print("FACES NOIRES", ob.name, n_, "sur", len(ob.data.polygons))
        peindre_kit.NOIRES[ob.name] = [n_, len(ob.data.polygons)]
        return ch, moy
    peindre_kit.cuire = cuire_s


def adoucir(ob):
    """Normales pondérées par l'aire : les grandes faces restent plates, les biseaux arrondissent."""
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(3.2) < math.radians(80 if "chaume" in me.materials[e.link_faces[0].material_index].name else 52) and e.link_faces[0].material_index == e.link_faces[1].material_index
    bm.to_mesh(me); bm.free()
    for x in sc.objects:
        x.select_set(False)
    ob.hide_set(False); ob.hide_viewport = False; ob.select_set(True); bpy.context.view_layer.objects.active = ob
    md = ob.modifiers.new("wn", "WEIGHTED_NORMAL"); md.mode = "FACE_AREA"; md.weight = 60; md.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier="wn")


DECOR = ("feuille", "fleur", "tuile_filet", "cordage")


def separer(ob, exp):
    """Ce qu'on ne peut voir d'aucun côté du dehors (murs intérieurs, meubles, poutres) devient « _dedans », dessiné de près seulement."""
    me = ob.data
    tb = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    dirs = [Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) for e in (-1.0, -0.5, -0.12, 0.15, 0.5, 1.0) for a in [k * math.tau / 16 + e for k in range(16)]]
    ded = set()
    for p in me.polygons:
        n, c = p.normal, p.center
        pts = [c] + [c.lerp(me.vertices[i].co, 0.85) for i in p.vertices]
        dans = any(a - 0.7 + PX * c.z < c.x < b + 0.7 + PX * c.z and e - 0.7 + PY * c.z < c.y < g + 0.7 + PY * c.z for (a, b, e, g, _) in INT)
        if dans and not any(tb.ray_cast(q + n * 0.002, d, 300)[0] is None for d in dirs if d.dot(n) > 0.02 for q in pts):
            ded.add(p.index)
    # points de vue : dedans à hauteur d'œil et sous le toit, dehors tout autour, au ras du sol et de haut
    yeux = [Vector((x + PX * z, y + PY * z, z)) for (a, b, e, g, hh) in INT for z in [q_ for q_ in (0.35, 1.0, 1.7, 2.6, 3.4, 4.4, 5.2, 6.2) if q_ < hh] for x in [a + 0.4 + (b - a - 0.8) * k / 5 for k in range(6)] for y in [e + 0.4 + (g - e - 0.8) * k / 3 for k in range(4)]]
    bx0, bx1, by0, by1 = (f_(v.co[k] for v in me.vertices) for k, f_ in ((0, min), (0, max), (1, min), (1, max)))
    for r_ in (0.35, 1.6, 4.0):
        for z in (0.25, 1.2, 2.2, 3.2, 5.0, 8.0):
            for k in range(44):
                w = math.tau * k / 44
                yeux.append(Vector(((bx0 + bx1) / 2 + ((bx1 - bx0) / 2 + r_) * max(-1, min(1, 1.35 * math.cos(w))), (by0 + by1) / 2 + ((by1 - by0) / 2 + r_) * max(-1, min(1, 1.35 * math.sin(w))), z)))
    morts_, gardes_ = set(), 0
    for p in me.polygons:
        n = p.normal; co = [me.vertices[i].co for i in p.vertices]; c = p.center
        pts = [c] + [c.lerp(q, 0.9) for q in co] + [c.lerp((co[i] + co[(i + 1) % len(co)]) / 2, 0.9) for i in range(len(co))]
        nb_ = min(22, int(math.sqrt(p.area / (0.0009 if "joint" in me.materials[p.material_index].name else 0.006))))
        if nb_ > 2 and len(co) == 3:
            pts += [co[0] + (co[1] - co[0]) * (a / nb_) + (co[2] - co[0]) * (b / nb_) for a in range(1, nb_) for b in range(1, nb_ - a)]
        if any(tb.ray_cast(q + n * 0.002, d, 300)[0] is None for d in dirs if d.dot(n) > 0.02 for q in pts):
            continue
        vu_ = False
        for o_ in yeux:
            if (o_ - c).dot(n) <= 0.01:
                continue
            for q in pts:
                d = o_ - q; l_ = d.length
                if tb.ray_cast(q + n * 0.002, d / l_, l_)[0] is None:
                    vu_ = True; break
            if vu_:
                break
        if not vu_:
            morts_.add(p.index)
    print("INVISIBLES", len(morts_), "sur", len(me.polygons))
    if HERO:
        bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
        ly = bm.faces.layers.int.new("ded")
        for f in bm.faces:
            f[ly] = 1 if f.index in ded else 0
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index in morts_], context="FACES")
        bm.faces.index_update(); ded = {f.index for f in bm.faces if f[ly]}
        bm.faces.layers.int.remove(ly)
        bm.to_mesh(me); bm.free()
    o2 = bpy.data.objects.new(NOM + "_dedans", me.copy()); sc.collection.objects.link(o2)
    for o_, garde in ((ob, False), (o2, True)):
        bm = bmesh.new(); bm.from_mesh(o_.data); bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.index in ded) != garde], context="FACES")
        bm.to_mesh(o_.data); bm.free()
    exp.append(o2)
    dec_ = {k for k, mt in enumerate(ob.data.materials) if any(q in mt.name for q in DECOR)}
    if any(p.material_index in dec_ for p in ob.data.polygons):      # plantes et filets : dessinés de près seulement
        o3 = bpy.data.objects.new(NOM + "_decor", ob.data.copy()); sc.collection.objects.link(o3)
        for o_, garde in ((ob, False), (o3, True)):
            bm = bmesh.new(); bm.from_mesh(o_.data)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.material_index in dec_) != garde], context="FACES")
            bm.to_mesh(o_.data); bm.free()
        exp.append(o3); rap["triangles_decor"] = len(o3.data.polygons)
        print("SEPARE plantes %d" % len(o3.data.polygons))
    print("SEPARE dehors %d, dedans %d triangles" % (len(ob.data.polygons), len(o2.data.polygons)))
    rap["triangles_dehors"], rap["triangles_dedans"] = len(ob.data.polygons), len(o2.data.polygons)


_e = open(os.path.join(_ICI, "phare_chapelle.py"), encoding="utf-8").read()
_e = _e[_e.index("def exporter("):_e.index("bph.matrix_world = bph_base; dl")]
_e = _e.replace("    for p in lod.data.polygons:\n        p.use_smooth = False\n", "").replace("    bpy.ops.export_scene.gltf(", "    separer(ob, exp)\n    for o_ in exp:\n        if o_.type == \"MESH\" and not o_.name.endswith(\"_collision\"):\n            adoucir(o_)\n    for x in sc.objects:\n        x.select_set(False)\n    for o in exp:\n        o.hide_viewport = False; o.select_set(True)\n    bpy.ops.export_scene.gltf(")
_a = _e.index("    noms_p = sorted("); _b = _e.index("    par = {}\n")
_e = _e[:_a] + '''    NA = 2048
    noms_p = sorted({o["piece"] for o in objs})
    rect = {n: (0.0, 0.125, 1.0, 0.875) if n == NOM else (0.0, 0.0, 0.25, 0.125) for n in noms_p}      # x, y, largeur, hauteur
    assert len(noms_p) == 2, noms_p
    atlas = np.ones((NA, NA, 4), dtype=np.float32) * 0.5
    for n in noms_p:
        x_, y_, w_, h_ = (int(round(q * NA)) for q in rect[n])
        im = bpy.data.images.load(os.path.join(TEX, "kit", "kit_%s_lumiere.png" % n)); im.colorspace_settings.name = "Non-Color"
        im.scale(w_, h_)
        atlas[y_:y_ + h_, x_:x_ + w_] = np.array(im.pixels[:], dtype=np.float32).reshape(h_, w_, 4)
''' + _e[_b:]
_a = _e.index("            cx, cy = case[o["); _b = _e.index("            for k, mt in enumerate(t.materials):")
_e = _e[:_a] + '''            x_, y_, w_, h_ = rect[o["piece"]]
            for l in t.uv_layers["lumiere"].data:
                l.uv = (x_ + w_ * min(0.998, max(0.002, l.uv[0])), y_ + h_ * min(0.998, max(0.002, l.uv[1])))
''' + _e[_b:]
_e = _e.replace("vus = [v.co.copy() for v in lod.data.vertices]", "vus = [lod.data.vertices[i_].co.copy() for i_ in {i_ for p_ in lod.data.polygons for i_ in p_.vertices}]")
_e = _e.replace("    caches = []\n", "    caches = []\n    dec_ = {k for k, mt in enumerate(lod.data.materials) if any(q in mt.name for q in DECOR)}\n").replace("        n = f.normal; c = f.calc_center_median()\n        pts_ =", "        n = f.normal; c = f.calc_center_median()\n        if f.material_index in dec_:\n            caches.append(f); continue\n        pts_ =")
_a = _e.index("    md = lod.modifiers.new("); _b = _e.index("    tl = BVHTree.FromPolygons([v.co for v in lod")
_e = _e[:_a] + '''    plein = lod.data.copy()
    for ratio in (0.5, 0.58, 0.66, 0.75, 0.85, 1.0):      # la plus légère qui ne s'écarte nulle part de plus de 10 cm
        lod.data = plein.copy()
        md = lod.modifiers.new("d", "DECIMATE"); md.ratio = ratio; bpy.ops.object.modifier_apply(modifier="d")
        tl = BVHTree.FromPolygons([v.co for v in lod.data.vertices], [tuple(p.vertices) for p in lod.data.polygons])
        pire = max(((tl.find_nearest(v)[3], v) for v in vus), key=lambda q: q[0])
        print("LOIN", ratio, len(lod.data.polygons), round(pire[0], 3), [round(q, 2) for q in pire[1]])
        if pire[0] < (0.2 if HERO else 0.1):
            break
''' + _e[_b:]
exec(compile(_e, "exporter adouci", "exec"))
_f = _src[_j:]
_d = _f.index("    att = maison.data.color_attributes[\"teinte\"].data"); _g = _f.index("pieces[NOM].name = NOM + \"_piece\"")
_f = _f[:_d] + _f[_g:]      # le dégradé est dans la peinture cuite
exec(compile(_f, "maisons (fabrication)", "exec"))
print("STYLE triangles", C.triangles(o_exp), "loin", C.triangles(o_lod))
