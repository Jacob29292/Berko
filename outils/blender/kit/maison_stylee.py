# Passe « langage de formes » (polissage.md § 1 bis) sur la maison longue : mêmes pièces, mêmes baies, même dedans que
# maisons.py, mais formes trapues et gonflées, gros biseaux, normales pondérées, et une peinture couleur cuite (dégradé,
# creux violets, arêtes crème, coups de pinceau). Remplace maison_longue.glb ; mêmes contrôles.
#   blender.exe --background --factory-startup --python maison_stylee.py -- <glb> <rendus> <rapport.json> --peint --maison=longue
import os

_ICI = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(_ICI, "maisons.py"), encoding="utf-8").read().replace("os.path.abspath(__file__)", "%r" % os.path.join(_ICI, "maisons.py"))
_i = _src.index("# =========================================================================================== les quatre maisons")
_j = _src.index("# =========================================================================================== fabrication")
exec(compile(_src[:_i], "maisons (outils)", "exec"))
assert QUI == "longue"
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


def mur_s(T, L, h, trous=(), etend=0.0):
    t = C.Maillage("t")
    for (a, b, u, v) in pans(L, 0, h, trous):
        a_, b_ = (a, b) if etend else (max(a, 0.11), min(b, L - 0.11))
        t.boite((a_, 0.12, u), (b_, EPM - 0.04, v), "joint"); t.boite((a, EPM - 0.05, u), (b, EPM, v), "chaux")
        boite_col(T, (a, -0.1, u), (b, EPM, v))
    ajouter(t, T)
    t = C.Maillage("t"); T = T @ Matrix.Translation((-etend, 0, 0)); L = L + 2 * etend
    trous = tuple((a + etend, b + etend, *q) for (a, b, *q) in trous)
    portes = [tt for tt in trous if tt[4] == "porte"]

    def pied(x):      # près de la porte, le mur est d'aplomb : les jambages restent devant
        q = 1.0
        for tt in portes:
            q = min(q, max(0.0, min(1.0, (max(tt[0] - x, x - tt[1]) - 0.45) / 0.9)))
        return q * q * (3 - 2 * q)
    fy = lambda x, z: -0.02 - fruit(z, h) * pied(x) - (0.055 * sn(x * 0.55, z * 0.55, 2.0, len(trous) + L) + 0.02 * sn(x * 1.6, z * 1.6, 5.0)) * (0.25 + 0.75 * pied(x))
    Xs = sorted({0.0, L} | {tt[k] for tt in trous for k in (0, 1)}); Zs = sorted({0.0, h} | {tt[k] for tt in trous for k in (2, 3)})
    cou = lambda A: [a + (b - a) * k / max(1, round((b - a) / 0.5)) for a, b in zip(A, A[1:]) for k in range(max(1, round((b - a) / 0.5)))] + [A[-1]]
    X, Z = cou(Xs), cou(Zs)

    def pt(x, z):
        f = fruit(z, h)
        return V(-f, -0.02 - f, z) if x < 1e-4 else V(L + f, -0.02 - f, z) if x > L - 1e-4 else V(x, fy(x, z), z)
    mc_, b0 = t._m("chaux"), len(t.v)
    for z in Z:
        for x in X:
            t.v.append(tuple(pt(x, z)))
    nx_ = len(X)
    for k in range(len(Z) - 1):      # une seule peau : plus de couture d'un panneau à l'autre
        for q in range(nx_ - 1):
            xm, zm = (X[q] + X[q + 1]) / 2, (Z[k] + Z[k + 1]) / 2
            if any(tt[0] < xm < tt[1] and tt[2] < zm < tt[3] for tt in trous):
                continue
            a = b0 + k * nx_ + q
            t.f.append((a, a + 1, a + nx_ + 1, a + nx_)); t.lisse.append(True); t.mat.append(mc_)
    libre = lambda x0, x1, z0, z1, e=0.1: not any(x0 < tt[1] + e and x1 > tt[0] - e and z0 < tt[3] + e and z1 > tt[2] - e for tt in trous)
    # soubassement : deux rangs de gros galets équarris, sommet irrégulier, qui sortent de l'enduit
    z = -0.12
    for rg, (hm, prob) in enumerate(((0.72, 1.0), (0.4, 0.6))):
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
    for _ in range(max(1, int(L / 4.0))):
        cx, cz = R.uniform(1.0, L - 1.0), R.choice((R.uniform(1.4, 1.8), R.uniform(h - 1.1, h - 0.7)))
        for (dx, dz) in ((-0.5, 0.03), (0.02, 0.0), (0.5, 0.06), (-0.25, 0.36), (0.3, 0.38), (-0.1, -0.34)):
            l, q = R.uniform(0.38, 0.52), R.uniform(0.24, 0.33)
            x, zz = cx + dx - l / 2, cz + dz - q / 2
            if R.random() < 0.8 and x > 0.6 and x + l < L - 0.6 and zz > 0.95 and zz + q < h - 0.1 and libre(x, x + l, zz, zz + q, 0.42):
                y = fy(x + l / 2, zz + q / 2) - 0.045
                boite_r(t, (x, y, zz), (x + l, 0.12, zz + q), 0.07, "pierre", 0.025)
    for (xa, xb, za, zb, sorte) in trous:
        yf = min(fy((xa + xb) / 2, zz) for zz in (max(0.3, za), zb)) - 0.06
        if sorte == "porte":
            yf = -0.12
            for x0_, x1_, s_ in ((xa - 0.36, xa, -1), (xb, xb + 0.36, 1)):      # jambages : deux troncs équarris, évasés au pied
                e = 0.09
                bloc(t, [((x1_ if i & 1 else x0_) + (s_ * e if not i & 4 and ((i & 1) if s_ > 0 else not (i & 1)) else 0), EPM + 0.08 if i & 2 else yf - (0.05 if not i & 4 else 0.0) + (0.05 if not i & 4 else 0.0), zb + 0.02 if i & 4 else -0.05) for i in range(8)], 0.06, "boiserie")
            poutre(t, [V(xa - 0.66 + (xb - xa + 1.32) * k / 6, (yf - 0.22 + EPM + 0.1) / 2, zb + 0.25 + 0.1 * math.sin(math.pi * k / 6) + 0.02 * (k - 3) / 3) for k in range(7)], EPM + 0.32 - yf, 0.5, 0.08, "boiserie")
            for (a_, b_) in (((xa, 0.06, 0), (xa + 0.07, 0.14, zb)), ((xb - 0.07, 0.06, 0), (xb, 0.14, zb)), ((xa, 0.06, zb - 0.07), (xb, 0.14, zb)), ((xa, 0.06, 0), (xb, 0.14, 0.034))):
                t.boite(a_, b_, "boiserie")      # feuillure : le battant ferme dessus
            boite_r(t, (xa - 0.32, -0.75, -0.2), (xb + 0.3, -0.16, 0.0), 0.06, "claire", 0.02)
            t.boite((xa - 0.01, -0.17, -0.14), (xb + 0.01, EPM, 0.004), "claire")
        else:
            c = 0.19
            for x0_, x1_ in ((xa - c, xa + 0.012), (xb - 0.012, xb + c)):
                boite_r(t, (x0_, yf, za), (x1_, EPM + 0.08, zb), 0.045, "boiserie", 0.008)
            poutre(t, [V(xa - 0.38 + (xb - xa + 0.76) * k / 4, (yf - 0.06 + EPM + 0.1) / 2, zb + 0.15 + 0.055 * math.sin(math.pi * k / 4) + R.uniform(-0.012, 0.012)) for k in range(5)], EPM + 0.16 - yf, 0.32, 0.06, "boiserie")
            boite_r(t, (xa - 0.34, yf - 0.13, za - 0.2), (xb + 0.34, EPM + 0.08, za + 0.012), 0.05, "claire", 0.012)
            t.boite((xa, 0.26, za), (xb, 0.285, zb), "ciel")
            xm, zm = (xa + xb) / 2, (za + zb) / 2 + 0.06
            boite_r(t, (xm - 0.05, 0.19, za), (xm + 0.05, 0.315, zb), 0.02, "boiserie"); boite_r(t, (xa, 0.195, zm - 0.045), (xb, 0.315, zm + 0.045), 0.02, "boiserie")
            for sx, xg in ((-1, xa - c), (1, xb + c)):      # volets épais de 7 cm, jamais ouverts pareil, un peu pendus
                a_ = math.radians(R.uniform(22, 62)); d = V(sx * math.cos(a_), -math.sin(a_), R.uniform(-0.05, 0.02)); nn = V(d.y, -d.x, 0).normalized()
                if nn.y > 0:
                    nn = -nn
                w = (xb - xa) / 2 + 0.04; o = V(xg + sx * 0.03, yf - 0.06, za + 0.0); hh = (zb - za) / 2
                n_ = 3
                for k in range(n_):
                    x0_, x1_ = w * k / n_ + 0.012, w * (k + 1) / n_ - 0.012
                    dz = R.uniform(-0.035, 0.035); e = R.uniform(-0.02, 0.02)
                    bloc(t, [o + d * ((x1_ if i & 1 else x0_) + (e if i & 4 else 0)) + nn * (-0.035 if i & 2 else 0.035) + V(0, 0, (2 * hh if i & 4 else 0) + dz) for i in range(8)], 0.024, "boiserie", 0.006)
                for z_ in (0.24, 2 * hh - 0.24):
                    bloc(t, [o + d * ((w - 0.03) if i & 1 else 0.03) + nn * (0.03 if i & 2 else 0.085) + V(0, 0, z_ + (0.085 if i & 4 else -0.085)) for i in range(8)], 0.022, "bois", 0.008)
    ajouter(t, T)


def angle(x, y, sx, sy, h):
    """Chaîne d'angle : gros blocs qui retournent le coin, longs et courts en alternance, évasés comme le mur."""
    z, k = -0.14, 0
    t = C.Maillage("t")
    while z < h - 0.3:
        q = min(R.uniform(0.46, 0.64), h - z)
        if h - (z + q) < 0.3:
            q = h - z
        la, lb = (R.uniform(0.85, 1.0), R.uniform(0.5, 0.62)) if k % 2 else (R.uniform(0.5, 0.62), R.uniform(0.85, 1.0))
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


# ------------------------------------------------------------------------------------------- la maison longue
W, D, HM, MO = 13.0, 6.0, 3.5, 3.9
px = 5.6
TR = (((px, px + PORTE_L, 0, PORTE_HS, "porte"), (2.0, 3.1, 1.15, 2.4, "fenetre"), (9.4, 10.5, 1.15, 2.4, "fenetre"), (12.1, 13.0, 1.15, 2.3, "fenetre")),
      ((2.4, 3.5, 1.2, 2.4, "fenetre"),), ((3.2, 4.2, 1.2, 2.3, "fenetre"), (9.2, 10.2, 1.2, 2.3, "fenetre")), ())
Tr, Rz = Matrix.Translation, lambda a: Matrix.Rotation(math.radians(a), 4, "Z")
mur_s(Tr((-EPM, -EPM, 0)), W + 2 * EPM, HM, TR[0])
mur_s(Tr((W + EPM, 0, 0)) @ Rz(90), D, HM, TR[1], EPM)
mur_s(Tr((W + EPM, D + EPM, 0)) @ Rz(180), W + 2 * EPM, HM, TR[2])
mur_s(Tr((-EPM, D, 0)) @ Rz(-90), D, HM, TR[3], EPM)
for (x, y, sx, sy) in ((-EPM, -EPM, 1, 1), (W + EPM, -EPM, -1, 1), (W + EPM, D + EPM, -1, -1), (-EPM, D + EPM, 1, -1)):
    angle(x, y, sx, sy, HM - 0.05)
porte_pos = (px - EPM, -EPM - 0.065)

# ---- battant : cinq grosses planches bombées, deux pentures, un anneau
bpy.data.objects.remove(pieces.pop("cabane_porte"), do_unlink=True); bpy.data.objects.remove(cols.pop("cabane_porte"), do_unlink=True)
mp = C.Maillage("cabane_porte")
w_ = PORTE_L - 0.024
for k in range(5):
    x0_, x1_ = 0.012 + w_ * k / 5, 0.012 + w_ * (k + 1) / 5 - 0.014
    boite_r(mp, (x0_, 0.0, 0.03), (x1_, 0.1, PORTE_HS - 0.03 - (0.02 if k in (0, 4) else 0)), 0.03, "bois", 0.004)
for z in (0.5, 2.0):
    boite_r(mp, (0.06, -0.035, z - 0.075), (w_ * 0.82, 0.01, z + 0.075), 0.018, "metal")
    mp.tube([V(w_ * 0.82, -0.02, z - 0.0), V(w_ * 0.9, -0.02, z)], [0.1, 0.02], 8, "metal")
    boite_r(mp, (0.05, 0.095, z - 0.12), (w_ - 0.05, 0.17, z + 0.12), 0.03, "bois", 0.006)
mp.tube([V(w_ - 0.2 + 0.09 * math.sin(math.tau * k / 10), -0.05, 1.2 + 0.09 * math.cos(math.tau * k / 10)) for k in range(11)], 0.022, 6, "metal")
mp.tube([V(w_ - 0.2, 0.0, 1.29), V(w_ - 0.2, -0.06, 1.29)], 0.03, 6, "metal")
fini(mp, [((0.012, 0.0, 0.03), (w_, 0.12, PORTE_HS - 0.03))])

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
nsx = 54
secs = []
for k in range(nsx + 1):
    u = k / nsx; x = X0 + (X1 - X0) * u
    rive = min(1.0, min(u, 1 - u) * nsx / 2.2)
    rond = math.sqrt(max(0.0, 1 - (1 - rive) ** 2))
    rows = []
    for e in range(4):
        a, b = lim[e], lim[e + 1]
        ond = lambda bb: bb + (0.03 * sn(x * 0.9, bb * 9.0, 0, 3) + 0.016 * math.sin(x * 3.6 + bb * 14)) * (1 if 0.1 < bb < 0.95 else 0)
        a_, b_ = ond(a) - (0.0 if e == 0 else 0.004), ond(b)
        for (q, hh) in ((0.0 if e else 0.06, -0.02), (0.5, 0.09), (0.9, 0.19), (1.0, 0.15)):
            rows.append((a_ + (b_ - a_) * q, hh if e else hh + 0.05))
    def ligne(sy):
        out = []
        for (v, hh) in rows:
            dy = sy * v * demi
            paq = 0.05 * math.sin(x * 5.2 + 3 * sn(x, v * 2, 0, 7)) * min(1, v * 2)
            ep = (0.3 + 0.34 * rond) * (1.0 - 0.06 * v) + hh * (0.4 + 0.6 * rond) + paq * 0.6 + 0.05 * sn(x * 0.6, dy * 0.6, 1, 4)
            z0 = dessous(x, dy)
            out.append(V(x + 0.08 * sn(dy * 0.8, x, 3, 9), D / 2 + dy * (1 + 0.012 * (hh > 0.12)), z0 + ep))
        return out
    s_, n_ = ligne(-1), ligne(1)
    haut = list(reversed(s_)) + n_
    bas = []
    for v in (1.0, 0.97, 0.8, 0.5, 0.2, 0.0, -0.2, -0.5, -0.8, -0.97, -1.0):
        dy = v * demi
        paq = 0.06 * math.sin(x * 5.2 + v)
        bas.append(V(x, D / 2 + dy * (0.985 if abs(v) == 1 else 1), dessous(x, dy) + (0.16 + 0.04 * (1 - rond) if abs(v) == 1 else 0.02 + paq * 0.3 * (abs(v) > 0.9))))
    secs.append(haut + bas)
i0 = len(m.f)
m.loft(list(reversed(secs)), "chaume")
for k in range(i0, len(m.f)):
    m.lisse[k] = True
# faîtière : selle épaisse à festons, liée par des croisillons
secs = []
nf = 72
hz = lambda x, dy: dessous(x, dy) + 0.66 + 0.16 * min(1, abs(dy) / 0.9)
for k in range(nf + 1):
    u = k / nf; x = X0 - 0.06 + (X1 - X0 + 0.12) * u
    fest = 1.12 + 0.2 * abs(math.sin(math.pi * (x - X0) / 0.95)) ** 0.7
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
for sy in (-1, 1):
    for dy in (0.42, 0.98):
        m.tube([V(x, D / 2 + sy * dy, hz(x, dy) + (0.2 + 0.16 * (1 - dy / 1.22) ** 0.7) + 0.03) for x in [X0 + 0.1 + (X1 - X0 - 0.2) * k / 16 for k in range(17)]], 0.05, 6, "bois")
    n_c = 15
    for k in range(n_c):
        xa, xb = X0 + 0.3 + (X1 - X0 - 0.6) * k / n_c, X0 + 0.3 + (X1 - X0 - 0.6) * (k + 1) / n_c
        for (p, q) in (((xa, 0.42), (xb, 0.98)), ((xb, 0.42), (xa, 0.98))):
            f = lambda c: V(c[0], D / 2 + sy * c[1], hz(c[0], c[1]) + 0.24 + 0.16 * max(0, 1 - c[1] / 1.22) ** 0.7)
            m.tube([f(p), (f(p) + f(q)) / 2 + V(0, 0, 0.02), f(q)], 0.028, 5, "cordage")
# triangles des pignons : murs qui montent dans le chaume
for xg0, xg1, xe in ((-EPM, 0.0, -EPM - 0.02), (W, W + EPM, W + EPM + 0.02)):
    def prof(x):
        pts = [V(x, D / 2 + dy, dessous(x, dy) + 0.1) for dy in [(D / 2 + EPM - 0.02) * q / 6 for q in range(-6, 7)]]
        return [V(x, -EPM + 0.02, HM - 0.06), V(x, D + EPM - 0.02, HM - 0.06)] + list(reversed(pts))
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
# ---- cheminée : un gros fût de pignon, évasé, deux épaules, penché vers le large
def fut(z):
    if z < 3.0:
        return 1.35 - 0.12 * z / 3.0, 1.15 - 0.1 * z / 3.0
    if z < 4.2:
        q = (z - 3.0) / 1.2
        return 1.23 - 0.37 * q, 1.05 - 0.1 * q
    return 0.86 - 0.06 * min(1, (z - 4.2) / 4), 0.95 - 0.05 * min(1, (z - 4.2) / 4)
ZC = HM + MO + 1.75
pen = lambda z: V(-0.045 * max(0, z - 2), 0.03 * max(0, z - 2), 0)
t = C.Maillage("t")
cor = []
for z in [-0.1, 1.0, 2.0, 3.0, 3.6, 4.2, 6.0, ZC - 0.1]:
    a, d = fut(z); a -= 0.07; d -= 0.07
    o = pen(z); cor.append([V(-EPM - d, 3 - a, z) + o, V(-EPM + 0.1, 3 - a, z) + o, V(-EPM + 0.1, 3 + a, z) + o, V(-EPM - d, 3 + a, z) + o])
t.loft(cor, "joint")
z, k = -0.12, 0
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
            pts.append(V((-EPM + 0.12) if i & 1 else (-EPM - d - sail), 3 - a + 2 * a * u_ + (-g if i & 2 else g), z + (q - 0.022 if i & 4 else 0)) + pen(z + (q if i & 4 else 0)))
        bloc(t, pts, 0.09, "pierre" if R.random() < 0.72 else "claire", 0.025)
    z += q; k += 1
o = pen(ZC)
for (zz, e, hh, mt_) in ((ZC, 0.2, 0.24, "claire"), (ZC + 0.22, 0.08, 0.2, "pierre")):
    a, d = fut(ZC)
    bloc(t, [V((-EPM + 0.12 + e) if i & 1 else (-EPM - d - e), (3 + a + e) if i & 2 else (3 - a - e), zz + (hh if i & 4 else 0)) + o for i in range(8)], 0.08, mt_, 0.03)
c = V(-EPM - 0.34, 2.75, ZC + 0.4) + o
t.tube([c, c + V(0, 0, 0.12), c + V(-0.02, 0, 0.5), c + V(-0.03, 0.01, 0.62), c + V(-0.03, 0.01, 0.74)], [0.25, 0.27, 0.19, 0.27, 0.25], 10, "brique")
c = c + V(0.02, 0.55, 0)
t.tube([c, c + V(0, 0, 0.1), c + V(0.02, 0, 0.3), c + V(0.02, 0, 0.42)], [0.2, 0.22, 0.16, 0.21], 10, "brique")
ajouter(t, Matrix.Identity(4))
BC.append(((-EPM - 1.15, 1.7, 0), (-EPM, 4.3, 4.0)))
# ---- dedans : comme avant, poutres plus grosses
atre(Tr((0.0, 3.0, 0.06)) @ Rz(90), HM + 1.6)
sol_bois(0, W, 0, D, 0.06)
poutres("x", 0, W, -0.1, D + 0.1, HM, 2.2, 0.19)
MEUB = [("meuble_table", 3.4, 3.4, 0), ("meuble_banc", 4.5, 3.5, 0), ("meuble_lit_clos", 10.6, 4.75, 0), ("meuble_coffre", 11.6, 0.3, 0), ("meuble_etagere", 7.2, 5.6, 0)]
PARCOURS = [(px + 0.3, -3.6, 0), (px + 0.3, 1.2, 0.06), (px + 0.3, 3.2, 0.06), (9.6, 3.0, 0.06), (px + 0.3, 2.6, 0.06), (2.6, 2.3, 0.06)]
INT = [(0, W, 0, D, HM + 2.2)]; HAUT = HM + MO

# ------------------------------------------------------------------------------------------- peinture couleur cuite
if PEINT:
    peindre_kit.TUILES.update({"pierre": "style_pierre", "claire": "style_pierre_claire", "chaux": "style_chaux", "chaume": "style_chaume", "chaume_sec": "style_chaume_sec", "bois": "style_bois", "boiserie": "style_boiserie", "meuble": "style_meuble", "sol": "style_sol"})
    peindre_kit.taille_lumiere = lambda n, g: 4096 if n > 5000 else 1024 if n > 300 else 512
    _prep0 = peindre_kit.preparer
    PAL = {"pierre": [(1.02, 0.95, 0.86), (0.92, 0.9, 1.0), (0.8, 0.8, 0.86), (1.0, 0.88, 0.78), (0.86, 0.9, 0.84), (0.72, 0.7, 0.8)],
           "claire": [(1, 0.97, 0.9), (0.95, 0.9, 0.85), (0.92, 0.93, 0.95)],
           "bois": [(1, 0.92, 0.85), (0.85, 0.8, 0.8), (0.95, 0.82, 0.7), (0.78, 0.74, 0.76)],
           "boiserie": [(1, 1, 1), (0.86, 0.95, 0.95), (0.9, 0.92, 1.0), (0.82, 0.86, 0.9)],
           "chaux": [(1, 0.98, 0.95)], "chaume": [(1, 1, 1)], "chaume_sec": [(1, 1, 1)]}

    def preparer_s(ob, rnd):
        _prep0(ob, rnd)
        me = ob.data
        car, att = me.uv_layers["carreaux"].data, me.color_attributes["teinte"].data
        bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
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
                    if teinte:
                        att[l.index].color = (*[max(0, min(1, q * va * 0.92)) for q in teinte], 1.0)
                    if nm in ("bois", "boiserie", "meuble"):      # le fil suit la pièce
                        ax = max(range(3), key=lambda k: abs(n[k]))
                        aut = [k for k in range(3) if k != lg and k != ax] or [k for k in range(3) if k != lg]
                        car[l.index].uv = (v[lg] + dec_[0], v[aut[0]] + dec_[1])
                    elif nm in ("chaume", "chaume_sec"):      # le brin descend la pente
                        car[l.index].uv = (v.x, math.copysign(math.hypot(v.y - D / 2, (HM + MO - v.z)), v.y - D / 2)) if abs(n.x) < 0.75 else (v.y, v.z)
                    elif nm in ("pierre", "claire"):
                        car[l.index].uv = (car[l.index].uv[0] + dec_[0], car[l.index].uv[1] + dec_[1])
        bm.free()
    peindre_kit.preparer = preparer_s

    def cuire_s(ob, taille, dossier):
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
                if nm in ("chaume", "chaume_sec"):
                    g = mr(z, 2.6, 7.6, 0, 1, True)
                    col = mi(g, (0.62, 0.5, 0.52), (1.2, 1.1, 0.92))
                else:
                    g = mr(z, -0.1, 2.3, 0, 1, True)
                    col = mi(g, (0.6, 0.56, 0.68), (1.08, 1.03, 0.97))
                    # mousse et humidité au ras du sol
                    mo = op("MULTIPLY", mr(z, 0.0, 0.75, 1, 0, True), mr(bruit(1.6, 1, 1, 1, 2, 3), 0.42, 0.56, 0, 0.75, True))
                    col = mi(mo, col, (0.5, 0.66, 0.36))
            # 2. température et coups de pinceau : larges plages posées, à bord net
            s_ = (1, 1, 0.28) if nm in ("chaux",) else (1.6, 0.5, 0.5) if nm in ("chaume", "chaume_sec") else (1, 1, 1)
            chaud = mr(bruit(0.55, 1, 1, 1, 1, 7), 0.4, 0.6, 0, 1, True)
            col = mi(1.0, col, mi(chaud, (0.93, 0.97, 1.07), (1.07, 1.0, 0.91)), "MULTIPLY")
            for ech, dec_, f_, c_ in ((2.2, 1.0, 0.55, (0.84, 0.82, 0.9)), (3.4, 5.0, 0.6, (1.13, 1.08, 0.98)), (6.5, 9.0, 0.62, (1.1, 1.06, 1.0))):
                masque = mr(bruit(ech, *s_, 0.6, dec_), f_, f_ + 0.025, 0, 0.8)
                col = mi(1.0, col, mi(masque, (1, 1, 1), c_), "MULTIPLY")
            if nm in ("chaume", "chaume_sec") and maison_:      # mousse au nord et en plaques, franges sombres sous chaque étage
                mo = op("MULTIPLY", mr(bruit(0.42, 1, 1, 1, 2, 2), 0.5, 0.6, 0, 1, True), mr(sep.outputs["Y"], -3, 8, 0.35, 0.95))
                col = mi(mo, col, (0.58, 0.76, 0.34))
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
        sc_.render.bake.use_selected_to_active = False; sc_.render.bake.margin = 3
        bpy.ops.object.bake(type="EMIT")
        a = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
        moy = float(a[:, 0].mean())
        ch = os.path.join(dossier, "kit_%s_lumiere.png" % ob.name)
        img.filepath_raw = ch; img.file_format = "PNG"; img.save()
        for k, x in enumerate(anciens):
            ob.data.materials[k] = x
        uvl = ob.data.uv_layers["lumiere"].data; A = a.reshape(taille, taille, 4); n_ = 0
        for p in ob.data.polygons:
            u = sum(uvl[li].uv[0] for li in p.loop_indices) / len(p.loop_indices); v = sum(uvl[li].uv[1] for li in p.loop_indices) / len(p.loop_indices)
            if p.area > 0.002 and A[min(taille - 1, max(0, int(v * taille))), min(taille - 1, max(0, int(u * taille))), :3].max() < 0.04:
                n_ += 1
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
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(3.2) < math.radians(52) and e.link_faces[0].material_index == e.link_faces[1].material_index
    bm.to_mesh(me); bm.free()
    for x in sc.objects:
        x.select_set(False)
    ob.hide_set(False); ob.hide_viewport = False; ob.select_set(True); bpy.context.view_layer.objects.active = ob
    md = ob.modifiers.new("wn", "WEIGHTED_NORMAL"); md.mode = "FACE_AREA"; md.weight = 60; md.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier="wn")


_e = open(os.path.join(_ICI, "phare_chapelle.py"), encoding="utf-8").read()
_e = _e[_e.index("def exporter("):_e.index("bph.matrix_world = bph_base; dl")]
_e = _e.replace("    for p in lod.data.polygons:\n        p.use_smooth = False\n", "").replace("    bpy.ops.export_scene.gltf(", "    for o_ in exp:\n        if o_.type == \"MESH\" and not o_.name.endswith(\"_collision\"):\n            adoucir(o_)\n    for x in sc.objects:\n        x.select_set(False)\n    for o in exp:\n        o.hide_viewport = False; o.select_set(True)\n    bpy.ops.export_scene.gltf(")
exec(compile(_e, "exporter adouci", "exec"))
_f = _src[_j:]
_d = _f.index("    att = maison.data.color_attributes[\"teinte\"].data"); _g = _f.index("pieces[NOM].name = NOM + \"_piece\"")
_f = _f[:_d] + _f[_g:]      # le dégradé est dans la peinture cuite
exec(compile(_f, "maisons (fabrication)", "exec"))
print("STYLE triangles", C.triangles(o_exp), "loin", C.triangles(o_lod))
