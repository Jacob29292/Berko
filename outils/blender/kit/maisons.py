# P2 bis (polissage.md) : quatre maisons du village, quatre plans, quatre murs, quatre toits. Même porte et mêmes meubles que le kit.
#   longue : maison de pêcheur de 13 × 6 m, chaulée, chaume arrondi, cheminée au pignon ouest
#   ell    : corps de 8 × 8 m en pierre, ardoise, souche au milieu, annexe de 4 × 5 m en appentis (plan en L), bardage et bardeaux
#   etage  : 7 × 7 m, rez-de-chaussée en pierre, étage en colombage en encorbellement, ardoise raide, lucarne, escalier
#   trapue : 6,4 × 6,4 m, pierre et bardage, toit à quatre pans en bardeaux, cheminée au milieu du pignon nord
#   blender.exe --background --factory-startup --python outils/blender/kit/maisons.py -- <glb> <rendus> <rapport.json> [--peint] --maison=longue
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
_s = open(os.path.join(ICI, "kit_modulaire.py"), encoding="utf-8").read()
_s = _s.replace("os.path.abspath(__file__)", "%r" % os.path.join(ICI, "kit_modulaire.py"))
exec(compile(_s[:_s.index("vides = []\nif \"--peint\" in args")], "kit (pièces)", "exec"))
inst = []
_a = _s.index("def arbre(o):"); exec(compile(_s[_a:_s.index("rap = {", _a)], "kit (contrôles)", "exec"))
_a = _s.index("def corps(x, y, z):"); exec(compile(_s[_a:_s.index("battant.matrix_world", _a)], "kit (passage)", "exec"))
import numpy as np  # noqa: E402
from mathutils import noise  # noqa: E402

_p = open(os.path.join(ICI, "phare_chapelle.py"), encoding="utf-8").read()
exec(compile(_p[_p.index("def usee("):_p.index("def profil(")], "usee", "exec"))
PEINT = "--peint" in args
TEX = os.path.join(ICI, "..", "..", "..", "jeux", "carte-dechiree", "blender", "textures")
COLDEF, rap = {}, {}
_a = _p.index("def exporter("); exec(compile(_p[_a:_p.index("bph.matrix_world = bph_base; dl", _a)], "exporter", "exec"))
if PEINT:
    sys.path.insert(0, ICI)
    import peindre_kit
QUI = next(a.split("=")[1] for a in args if a.startswith("--maison="))
NOM = "maison_" + QUI
EPM = 0.6
R = random.Random({"longue": 401, "ell": 402, "etage": 403, "trapue": 404}[QUI])
garde = {"cabane_porte", "meuble_table", "meuble_banc", "meuble_coffre", "meuble_etagere", "meuble_lit_clos"}
for n_ in list(pieces):
    if n_ not in garde:
        bpy.data.objects.remove(pieces.pop(n_), do_unlink=True); bpy.data.objects.remove(cols.pop(n_), do_unlink=True)
m = C.Maillage(NOM)
BC = []                                        # collision : boîtes (min, max)
CP = []                                        # collision : lofts (sections)


def ajouter(t, T):
    """Recopie un maillage local dans la maison (rotation + translation)."""
    b = len(m.v)
    for p in t.v:
        m.v.append(tuple(T @ Vector(p)))
    for f_, l_, q_ in zip(t.f, t.lisse, t.mat):
        m.f.append(tuple(b + i for i in f_)); m.lisse.append(l_); m.mat.append(m._m(t.materiaux[q_]))


def boite_col(T, a, b):
    ps = [T @ Vector((x, y, z)) for x in (a[0], b[0]) for y in (a[1], b[1]) for z in (a[2], b[2])]
    BC.append((tuple(min(p[k] for p in ps) for k in range(3)), tuple(max(p[k] for p in ps) for k in range(3))))


def pans(L, z0, z1, trous):
    xs = sorted({0.0, L} | {t[k] for t in trous for k in (0, 1)})
    for a, b in zip(xs, xs[1:]):
        if b - a < 0.01:
            continue
        zs = [(z0, z1)]
        for (xa, xb, za, zb, *_) in trous:
            if xa < (a + b) / 2 < xb:
                zs = [q for (u, v) in zs for q in ((u, min(v, za)), (max(u, zb), v)) if q[1] - q[0] > 0.02]
        for (u, v) in zs:
            yield a, b, u, v


def eclat(t, a, b, mat, p=0.2):
    """Pierre à arêtes ébréchées : boîte dont un ou deux coins de devant sont coupés."""
    x0, y0, z0 = a; x1, y1, z1 = b
    cs = [0.0] * 4
    for k in range(4):
        if R.random() < p:
            cs[k] = R.uniform(0.12, 0.3) * min(x1 - x0, z1 - z0)
    pts = []
    for k, (x, z, sx, sz) in enumerate(((x0, z0, 1, 1), (x1, z0, -1, 1), (x1, z1, -1, -1), (x0, z1, 1, -1))):
        c = cs[k]
        if c:
            q = [(x, z + sz * c), (x + sx * c, z)]
            pts += q if k in (0, 2) else q[::-1]
        else:
            pts.append((x, z))
    t.poly([V(x, y0, z) for (x, z) in pts], mat)                    # face avant
    n = len(pts)
    for k in range(n):
        (xa, za), (xb, zb) = pts[k], pts[(k + 1) % n]
        t.poly([V(xb, y0, zb), V(xa, y0, za), V(xa, y1, za), V(xb, y1, zb)], mat)


def assises(t, L, z0, z1, trous, mat="pierre", dep=0.0, h0=0.38, dx0=0.0, dx1=0.0):
    """Assises de pierres irrégulières sur le parement (y = -dep..0,13)."""
    niveaux = sorted({z0, z1} | {round(q, 3) for tt in trous for q in (tt[2], tt[3] + (0.3 if tt[4] == "porte" else 0.0)) if z0 + 0.12 < q < z1 - 0.12})
    rangs = []
    for za_, zb_ in zip(niveaux, niveaux[1:]):      # les assises s'arrêtent juste aux appuis et aux linteaux
        n_ = max(1, round((zb_ - za_) / h0)); c_ = [za_ + (zb_ - za_) * (k + (R.uniform(-0.14, 0.14) if 0 < k < n_ else 0)) / n_ for k in range(n_ + 1)]
        rangs += list(zip(c_, c_[1:]))
    for (z, zt_) in rangs:
        h = zt_ - z
        x = -dx0
        while x < L + dx1 - 1e-6:
            l = R.uniform(0.36, 0.8); xb = L + dx1 if L + dx1 - (x + l) < 0.28 else x + l
            seg = [(x, xb)]
            for (a, b, c, d, *_) in trous:
                if z + h > c + 0.01 and z < d - 0.01:
                    seg = [q for (u, v) in seg for q in ((u, min(v, a)), (max(u, b), v)) if q[1] - q[0] > 0.06]
            for (u, v) in seg:
                pp = any(tt[4] == "porte" and u < tt[1] + 0.5 and v > tt[0] - 0.5 for tt in trous)      # près de la porte : au nu, le battant passe
                eclat(t, (u + 0.009, 0.0 if pp else -dep - R.uniform(0, 0.045) - 0.03 * max(0, 1 - z), z + 0.007), (v - 0.009, 0.13, z + h - 0.007), mat)
            x = xb


def enduit(t, L, z0, z1, trous, y=0.02, amp=0.022):
    """Enduit à la chaux : panneaux bosselés (grille de 0,6 m), continus, retournés aux baies."""
    f = lambda x, z: y - amp * noise.noise(Vector((x * 0.9 + 31 * hash(QUI) % 7, z * 0.9, 3.1))) - 0.4 * amp * noise.noise(Vector((x * 2.7, z * 2.7, 9)))
    for (a, b, u, v) in pans(L, z0, z1, trous):
        nx, nz = max(1, round((b - a) / 0.75)), max(1, round((v - u) / 0.75))
        P = [[V(a + (b - a) * i / nx, f(a + (b - a) * i / nx, u + (v - u) * k / nz), u + (v - u) * k / nz) for i in range(nx + 1)] for k in range(nz + 1)]
        t.loft([[p for p in (P[k][0],)] + [P[k][i] for i in range(1, nx + 1)] + [V(b, 0.14, P[k][0].z), V(a, 0.14, P[k][0].z)] for k in range(nz + 1)], "chaux")


def mur(T, L, h, style, trous=(), col=True, epais=EPM, etend=0.0):
    """Mur : x le long, y = 0 dehors, y = épaisseur dedans. trous : (x0, x1, z0, z1, sorte)."""
    t = C.Maillage("t")
    for (a, b, u, v) in pans(L, 0, h, trous):
        a_, b_ = (a, b) if etend else (max(a, 0.11), min(b, L - 0.11))      # la tranche reste en retrait du parement voisin
        t.boite((a_, 0.12, u), (b_, epais - 0.04, v), "joint")
        t.boite((a, epais - 0.05, u), (b, epais, v), "chaux")
        if col:
            boite_col(T, (a, 0, u), (b, epais, v))
    if etend:                                 # le parement couvre aussi la tranche des murs voisins : pas de mortier nu aux angles
        ajouter(t, T)
        t = C.Maillage("t"); T = T @ Matrix.Translation((-etend, 0, 0)); L = L + 2 * etend
        trous = tuple((a + etend, b + etend, *q) for (a, b, *q) in trous)
    if style == "pierre":
        assises(t, L, 0, h, trous)
    elif style == "chaux":
        assises(t, L, 0, 0.85, trous, dep=0.05)
        enduit(t, L, 0.85, h, trous)
        for _ in range(max(1, int(L / 3.2))):      # enduit tombé : quelques pierres apparentes
            x, z = R.uniform(0.5, L - 1.2), R.choice((R.uniform(0.9, 1.5), R.uniform(h - 1.1, h - 0.5)))
            for k in range(R.randint(2, 5)):
                a, b_ = x + R.uniform(-0.4, 0.4), z + R.uniform(-0.22, 0.22)
                l, q = R.uniform(0.2, 0.4), R.uniform(0.14, 0.22)
                if 0.1 < a and a + l < L - 0.1 and not any(a < tt[1] + 0.15 and a + l > tt[0] - 0.15 and b_ < tt[3] + 0.2 and b_ + q > tt[2] - 0.15 for tt in trous) and b_ + q < h - 0.05:
                    eclat(t, (a, -0.012, b_), (a + l, 0.1, b_ + q), "pierre", 0.7)
    elif style == "bardage":
        s = 1.1
        assises(t, L, 0, s, trous, dep=0.04)
        for (a, b, u, v) in pans(L, s, h, trous):
            x = a
            while x < b - 0.02:
                l = R.uniform(0.12, 0.36); xb = b if b - (x + l) < 0.1 else x + l
                d = R.uniform(0, 0.05)
                z0_ = u - (R.uniform(0.0, 0.07) if u < s + 0.01 else 0)
                zz_ = [z0_] + ([R.uniform(u + 0.8, v - 0.5)] if v - u > 2.2 and R.random() < 0.35 else []) + [v]
                for za, zb in zip(zz_, zz_[1:]):      # planches d'inégale longueur, joints décalés, champ un peu de biais
                    e = R.uniform(-0.012, 0.012)
                    t.loft([[V(x + 0.004, -d, za), V(xb - 0.004, -d, za), V(xb - 0.004, 0.13, za), V(x + 0.004, 0.13, za)], [V(x + 0.004 + e, -d - R.uniform(0, 0.012), zb - 0.006), V(xb - 0.004 + e, -d, zb - 0.006), V(xb - 0.004, 0.13, zb - 0.006), V(x + 0.004, 0.13, zb - 0.006)]], "bois")
                x = xb
        t.boite((0, -0.07, s - 0.02), (L, 0.02, s + 0.09), "bois") if not any(tt[2] < s for tt in trous) else None
    elif style == "colombage":
        enduit(t, L, 0, h, trous, 0.05, 0.016)
        bois = lambda a, b, l=0.1: t.boite_orientee((a + b) / 2, (b - a) / 2, V(0, 0.065, 0), (b - a).cross(V(0, 1, 0)).normalized() * l, "boiserie_bois")
        y = 0.02
        t.boite((0, -0.06, 0), (L, 0.1, 0.22), "bois"); t.boite((0, -0.06, h - 0.22), (L, 0.1, h), "bois")
        n = max(2, round(L / 1.5))
        xs = [0.1 + (L - 0.2) * k / n for k in range(n + 1)]
        libre = lambda x, w=0.12: not any(tt[0] - w < x < tt[1] + w for tt in trous)
        for x in xs:
            if libre(x):
                t.boite((x - 0.1, -0.05 - R.uniform(0, 0.02), 0.22), (x + 0.1, 0.1, h - 0.22), "bois")
        for (x0_, x1_, _, _, *_) in trous:
            for x in (x0_ - 0.2, x1_ + 0.2):
                t.boite((x - 0.08, -0.05, 0.22), (x + 0.08, 0.1, h - 0.22), "bois")
        for k, (xa, xb) in enumerate(zip(xs, xs[1:])):
            if any(tt[0] - 0.3 < xb and tt[1] + 0.3 > xa for tt in trous):
                continue
            if k in (0, n - 1):      # écharpes aux angles
                a, b = (V(xa + 0.1, y, 0.22), V(xb - 0.1, y, h - 0.22)) if k == 0 else (V(xb - 0.1, y, 0.22), V(xa + 0.1, y, h - 0.22))
                d = (b - a); nn = V(-d.z, 0, d.x).normalized() * 0.085
                t.loft([[p + nn + V(0, -0.06, 0), p - nn + V(0, -0.06, 0), p - nn + V(0, 0.08, 0), p + nn + V(0, 0.08, 0)] for p in ((b, a) if d.x * 1 > 0 else (b, a))], "bois")
            else:
                t.boite((xa + 0.1, -0.045, h * 0.5 - 0.09), (xb - 0.1, 0.1, h * 0.5 + 0.09), "bois")
    for (xa, xb, za, zb, sorte) in trous:
        c = 0.16
        if sorte == "porte":
            for x in (xa - c, xb - 0.012):
                t.boite((x, -0.045, 0), (x + c + 0.012, epais + 0.01, zb), "boiserie")
            t.loft([[V(xa - c + (xb - xa + 2 * c) * k / 6, yy, zz_) for (yy, zz_) in ((-0.045, zb - 0.01), (epais + 0.01, zb - 0.01), (epais + 0.01, zb + 0.3 - 0.05 * math.sin(math.pi * k / 6)), (-0.045, zb + 0.3 - 0.05 * math.sin(math.pi * k / 6)))] for k in range(7)], "boiserie")
            t.boite((xa, -0.03, -0.14), (xb, epais, 0.004), "claire")
        elif sorte == "fenetre":
            for x in (xa - 0.1, xb - 0.012):
                t.boite((x, -0.04, za), (x + 0.112, epais + 0.01, zb), "boiserie")
            t.boite((xa - 0.14, -0.06, zb - 0.012), (xb + 0.14, epais + 0.01, zb + 0.15), "boiserie" if style != "pierre" else "claire")
            t.boite((xa - 0.12, -0.11, za - 0.1), (xb + 0.12, epais + 0.01, za + 0.012), "claire")
            t.boite((xa, 0.26, za), (xb, 0.285, zb), "ciel")
            t.boite(((xa + xb) / 2 - 0.028, 0.23, za), ((xa + xb) / 2 + 0.028, 0.315, zb), "boiserie")
            t.boite((xa, 0.23, (za + zb) / 2 - 0.025), (xb, 0.315, (za + zb) / 2 + 0.025), "boiserie")
            for sx, xg in ((-1, xa - 0.1), (1, xb + 0.1)):      # volets, jamais ouverts pareil
                a_ = math.radians(R.uniform(35, 80)); d = V(sx * math.cos(a_), -math.sin(a_), 0); nn = V(d.y, -d.x, 0)
                w = (xb - xa) / 2 + 0.04; o = V(xg + sx * 0.02, -0.075, za + 0.02); hh = (zb - za) / 2 - 0.02
                x = 0.02
                while x < w - 0.02:
                    l = R.uniform(0.11, 0.2); x2 = w if w - (x + l) < 0.09 else x + l
                    t.boite_orientee(o + d * (x + x2) / 2 + V(0, 0, hh + R.uniform(-0.012, 0.012)), d * ((x2 - x) / 2 - 0.004), nn * 0.018, V(0, 0, hh), "boiserie"); x = x2
                for z in (0.16, 2 * hh - 0.16):
                    t.boite_orientee(o + d * w / 2 + V(0, 0, z) + nn * 0.028, d * (w / 2 - 0.03), nn * 0.009, V(0, 0, 0.045), "boiserie")
    ajouter(t, T)


def rectangle(x0, x1, y0, y1, h, z=0.0, styles=("pierre",) * 4, trous=((), (), (), ())):
    """Quatre murs autour d'un intérieur ; sud, est, nord, ouest."""
    W, D = x1 - x0, y1 - y0
    Rz = lambda a: Matrix.Rotation(math.radians(a), 4, "Z")
    T = Matrix.Translation
    mur(T((x0 - EPM, y0 - EPM, z)), W + 2 * EPM, h, styles[0], trous[0])
    mur(T((x1 + EPM, y0, z)) @ Rz(90), D, h, styles[1], trous[1], etend=EPM)
    mur(T((x1 + EPM, y1 + EPM, z)) @ Rz(180), W + 2 * EPM, h, styles[2], trous[2])
    mur(T((x0 - EPM, y1, z)) @ Rz(-90), D, h, styles[3], trous[3], etend=EPM)


def chainage(x, y, sx, sy, h, z0=0.0):
    z = z0
    k = 0
    while z < h - 0.05:
        q = min(R.uniform(0.32, 0.48), h - z)
        if h - (z + q) < 0.18:
            q = h - z
        la, lb = (0.62, 0.36) if k % 2 else (0.36, 0.62)
        t = C.Maillage("t")
        eclat(t, (0.0, -0.05, z + 0.006), (la, 0.1, z + q - 0.006), "claire", 0.4)
        ajouter(t, Matrix.Translation((x, y, 0)) @ Matrix.Diagonal((sx, sy, 1, 1)) if sx * sy > 0 else Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Translation((-la if sx > 0 else 0, 0, 0)) if False else Matrix.Translation((x + min(0, sx * la), y, 0)) @ (Matrix.Identity(4) if sy > 0 else Matrix.Translation((la, 0, 0)) @ Matrix.Rotation(math.pi, 4, "Z")))
        t = C.Maillage("t")
        eclat(t, (0.0, -0.05, z + 0.006), (lb, 0.1, z + q - 0.006), "claire", 0.4)
        # retour sur l'autre face
        if sx > 0:      # angle ouest : face tournée vers -x
            ajouter(t, Matrix.Translation((x, y + (lb if sy > 0 else 0), 0)) @ Matrix.Rotation(math.radians(-90), 4, "Z"))
        else:
            ajouter(t, Matrix.Translation((x, y - (0 if sy > 0 else lb), 0)) @ Matrix.Rotation(math.radians(90), 4, "Z"))
        z += q; k += 1


def rampant(A, B, A2, B2, sorte, pureau=0.36, saut=None):
    """Pan de toit : faîte A→B, égout A2→B2 (mêmes sens). Rangs d'ardoises ou de bardeaux ; la largeur varie le long de la pente
    (pans triangulaires). saut(p) : vrai là où il y a une souche ou une lucarne."""
    L = (A2 - A).length
    n = max(2, round(L / pureau))
    nrm = (B2 - A2 if (B2 - A2).length > 0.1 else B - A).cross(A - A2).normalized()
    if nrm.z < 0:
        nrm = -nrm
    ep = 0.035 if sorte == "ardoise" else 0.05
    P = lambda u, v: (A.lerp(B, u)).lerp(A2.lerp(B2, u), v)
    t = C.Maillage("t")
    q = [P(0, 0) - nrm * 0.1, P(1, 0) - nrm * 0.1, P(1, 1) - nrm * 0.1, P(0, 1) - nrm * 0.1]
    t.loft([q, [p + nrm * 0.1 for p in q]] if (q[1] - q[0]).cross(q[2] - q[0]).dot(nrm) > 0 or (q[1] - q[0]).length < 0.01 and (q[2] - q[1]).cross(q[3] - q[1]).dot(nrm) > 0 else [list(reversed(q)), [p + nrm * 0.1 for p in reversed(q)]], "sol")
    for g in range(n):
        va, vb = g / n, min(1.0 + 0.06 / L * 2, (g + 1) / n + (0.07 + R.uniform(-0.02, 0.03)) / L + (R.uniform(0, 0.16) / L if g == n - 1 else 0))
        larg = (P(1, (va + vb) / 2) - P(0, (va + vb) / 2)).length
        if larg < 0.1:
            continue
        x = -R.uniform(0.02, 0.1)
        while x < larg + 0.05:
            l = R.uniform(0.28, 0.52) if sorte == "ardoise" else R.uniform(0.13, 0.34)
            x2 = larg + R.uniform(0.02, 0.1) if larg + 0.06 - (x + l) < 0.12 else x + l
            ua, ub = (x + 0.004) / larg, (x2 - 0.004) / larg
            c_ = P((ua + ub) / 2, (va + vb) / 2)
            if saut is None or not saut(c_):
                j, e = R.uniform(-0.03, 0.03) / L, R.uniform(0, 0.02)
                a, b, c, d = P(ua, va) + nrm * 0.004, P(ub, va) + nrm * 0.004, P(ub, vb + j) + nrm * (0.042 + e), P(ua, vb + j) + nrm * (0.042 + e)
                o = nrm * ep
                mat = "ardoise" if sorte == "ardoise" else "bardeau"
                flip = (b - a).cross(d - a).dot(nrm) > 0
                q_ = lambda l_: t.poly(l_ if flip else list(reversed(l_)), mat)
                q_([a + o, b + o, c + o, d + o]); q_([d, d + o, c + o, c][::-1] if False else [d + o, c + o, c, d]); q_([a, a + o, d + o, d]); q_([b + o, b, c, c + o])
            x = x2
    ajouter(t, Matrix.Identity(4))


def pignon_mur(T, L, montee, style, trous=()):
    """Triangle de mur au-dessus du long d'un mur (x 0..L), sommet au milieu."""
    t = C.Maillage("t")
    n = max(3, round(montee / 0.4))
    for k in range(n):
        z0, z1 = montee * k / n, montee * (k + 1) / n
        a, b = L / 2 * z0 / montee, L / 2 * z1 / montee
        a += 0.2; b += 0.14
        t.loft([[V(a, 0.12, z0), V(L - a, 0.12, z0), V(L - a, EPM, z0), V(a, EPM, z0)], [V(min(L / 2 - 0.01, b + 0.06), 0.12, z1), V(max(L / 2 + 0.01, L - b - 0.06), 0.12, z1), V(max(L / 2 + 0.01, L - b - 0.06), EPM, z1), V(min(L / 2 - 0.01, b + 0.06), EPM, z1)]], "chaux")
        if style == "pierre":
            x = a + 0.1
            while x < L - a - 0.1:
                l = R.uniform(0.35, 0.75); xb = L - a - 0.05 if L - a - (x + l) < 0.3 else x + l
                eclat(t, (x + 0.008, -R.uniform(0, 0.03), z0 + 0.006), (xb - 0.008, 0.13, z1 - 0.006 - (0.1 if x < b or xb > L - b else 0)), "pierre")
                x = xb
        elif style == "bardage":
            pass
    if style == "bardage":
        x = 0.15
        while x < L - 0.15:
            l = R.uniform(0.14, 0.34); xb = min(L - 0.12, x + l)
            zt = lambda q: montee * (1 - abs(q - L / 2) / (L / 2)) - 0.08
            if min(zt(x), zt(xb)) > 0.05:
                d = R.uniform(0, 0.05)
                t.loft([[V(x + 0.004, -d, -R.uniform(0, 0.08)), V(xb - 0.004, -d, -R.uniform(0, 0.08)), V(xb - 0.004, 0.13, 0), V(x + 0.004, 0.13, 0)], [V(x + 0.004, -d, zt(x)), V(xb - 0.004, -d, zt(xb)), V(xb - 0.004, 0.13, zt(xb)), V(x + 0.004, 0.13, zt(x))]], "bois")
            x = xb
    elif style == "chaux":
        q = lambda y: [V(0.3, y, -0.02), V(L - 0.3, y, -0.02), V(L / 2, y, montee - 0.22)]
        t.loft([q(0.14), q(0.02)], "chaux")
    ajouter(t, T)
    ps = [T @ V(0, 0.1, 0), T @ V(L, 0.1, 0), T @ V(L / 2, 0.1, montee)]; qs = [T @ V(0, EPM, 0), T @ V(L, EPM, 0), T @ V(L / 2, EPM, montee)]
    CP.append([ps, qs])


def souche(x, y, z0, z1, w, d, pench=(0.04, 0.0), mitre=2):
    z = z0
    while z < z1 - 0.05:
        q = min(R.uniform(0.26, 0.4), z1 - z)
        if z1 - (z + q) < 0.14:
            q = z1 - z
        o = V(pench[0] * max(0, z - z0), pench[1] * max(0, z - z0), 0)
        c = R.uniform(-0.2, 0.2) * w
        for (a, b) in ((-w / 2, c - 0.006), (c + 0.006, w / 2)):
            m.boite(tuple(V(x + a, y - d / 2 - R.uniform(0, 0.025), z) + o), tuple(V(x + b, y + d / 2 + R.uniform(0, 0.025), z + q - 0.014) + o), "pierre")
        z += q
    o = V(pench[0] * (z1 - z0), pench[1] * (z1 - z0), 0)
    m.boite(tuple(V(x - w / 2 - 0.1, y - d / 2 - 0.1, z1) + o), tuple(V(x + w / 2 + 0.1, y + d / 2 + 0.1, z1 + 0.13) + o), "claire")
    for k in range(mitre):
        c = V(x + (k - (mitre - 1) / 2) * 0.42, y, z1 + 0.13) + o
        m.tube([c, c + V(0.02, 0, 0.3 + 0.12 * k), c + V(0.03, 0, 0.42 + 0.12 * k)], [0.15, 0.12, 0.15], 9, "brique")


def atre(T, h):
    """Âtre : piédroits, linteau, hotte jusqu'au plafond ; foyer ouvert vers -y local, dos en y = 0."""
    t = C.Maillage("t")
    for sx in (-1, 1):
        z = 0.06
        while z < 1.15:
            q = min(R.uniform(0.26, 0.36), 1.18 - z); q = 1.18 - z if 1.18 - (z + q) < 0.13 else q
            t.boite((min(sx * 0.55, sx * 0.88), -0.85, z), (max(sx * 0.55, sx * 0.88), 0.0, z + q - 0.012), "pierre"); z += q
    t.boite((-0.55, -0.08, 0.06), (0.55, 0.0, 1.5), "suie")
    for rg in range(8):
        x = -0.53 - (0.13 if rg % 2 else 0)
        while x < 0.53:
            a, b = max(x, -0.53), min(x + 0.26, 0.53)
            if b - a > 0.04:
                t.boite((a + 0.004, -0.12 - R.uniform(0, 0.008), 0.1 + 0.125 * rg), (b - 0.004, -0.07, 0.1 + 0.125 * rg + 0.119), "brique")
            x += 0.26
    t.boite((-0.95, -1.25, 0.0), (0.95, 0.0, 0.1), "claire")
    t.boite((-1.0, -0.95, 1.18), (1.0, -0.7, 1.42), "bois"); t.boite((-1.06, -1.02, 1.42), (1.06, -0.66, 1.48), "bois")
    sec = lambda a, b, z: [V(-a, -b, z), V(a, -b, z), V(a, 0, z), V(-a, 0, z)]
    n = 5
    for k in range(n):
        f_, g_ = k / n, (k + 1) / n
        t.loft([sec(0.88 - 0.4 * f_, 0.85 - 0.3 * f_, 1.48 + (h - 1.48) * f_), sec(0.88 - 0.4 * g_, 0.85 - 0.3 * g_, 1.48 + (h - 1.48) * g_ - 0.012)], "pierre")
    for (x, z, a) in ((-0.1, 0.19, 0.1), (0.14, 0.2, -0.1), (0.0, 0.33, 0.04)):
        t.tube([V(x - 0.34, -0.42 + a, z), V(x + 0.34, -0.38 - a, z)], 0.075, 7, "bois")
    ajouter(t, T)
    boite_col(T, (-0.9, -0.85, 0), (-0.55, 0, 1.2)); boite_col(T, (0.55, -0.85, 0), (0.9, 0, 1.2)); boite_col(T, (-0.9, -0.95, 1.18), (0.9, 0, h)); boite_col(T, (-0.55, -0.2, 0), (0.55, 0, 1.2))


def sol_bois(x0, x1, y0, y1, z, trou=None, ep=0.09):
    if trou is None:
        m.boite((x0, y0, z - ep - 0.02), (x1, y1, z - ep + 0.03), "joint")
    x = x0
    while x < x1 - 0.01:
        l = R.uniform(0.2, 0.34); xb = x1 if x1 - (x + l) < 0.13 else x + l
        segs = [(y0, y1)] if trou is None or xb <= trou[0] or x >= trou[1] else [(y0, trou[2]), (trou[3], y1)]
        for (a, b) in segs:
            if b - a > 0.05:
                m.boite((x + 0.003, a, z - ep), (xb - 0.003, b, z - R.uniform(0, 0.006)), "sol")
        x = xb
    if trou is None:
        BC.append(((x0, y0, z - ep - 0.1), (x1, y1, z)))
    else:
        BC.append(((x0, y0, z - 0.2), (trou[0], y1, z))); BC.append(((trou[1], y0, z - 0.2), (x1, y1, z)))
        BC.append(((trou[0], y0, z - 0.2), (trou[1], trou[2], z))); BC.append(((trou[0], trou[3], z - 0.2), (trou[1], y1, z)))


def poutres(axe, a0, a1, b0, b1, z, pas=2.2, s=0.15):
    n = max(1, round((a1 - a0) / pas))
    for k in range(1, n):
        c = a0 + (a1 - a0) * k / n
        f = 0.05 * 1
        if axe == "x":
            m.loft([[V(c - s, y, z - 2 * s - f * math.sin(math.pi * u)), V(c + s, y, z - 2 * s - f * math.sin(math.pi * u)), V(c + s, y, z - f * math.sin(math.pi * u)), V(c - s, y, z - f * math.sin(math.pi * u))] for u, y in ((q / 4, b1 + (b0 - b1) * q / 4) for q in range(5))], "sol")
        else:
            m.loft([[V(x, c - s, z - 2 * s - f * math.sin(math.pi * u)), V(x, c + s, z - 2 * s - f * math.sin(math.pi * u)), V(x, c + s, z - f * math.sin(math.pi * u)), V(x, c - s, z - f * math.sin(math.pi * u))] for u, x in ((q / 4, b0 + (b1 - b0) * q / 4) for q in range(5))], "sol")


PA, PB = 0.0, PORTE_L
porte_pos = None
MEUB = []
FLE = 0.25
# =========================================================================================== les quatre maisons
if QUI == "longue":
    W, D, HM = 13.0, 6.0, 3.5
    px = 5.6
    rectangle(0, W, 0, D, HM, styles=("chaux",) * 4, trous=(
        ((px, px + PORTE_L, 0, PORTE_H, "porte"), (2.0, 3.1, 1.15, 2.4, "fenetre"), (9.4, 10.5, 1.15, 2.4, "fenetre"), (12.1, 13.0, 1.15, 2.3, "fenetre")),
        ((2.4, 3.5, 1.2, 2.4, "fenetre"),), ((3.2, 4.2, 1.2, 2.3, "fenetre"), (9.2, 10.2, 1.2, 2.3, "fenetre")), ()))
    porte_pos = (px - EPM, -EPM)
    MO = 3.3
    for (x, a) in ((0 - EPM, -90), (W + EPM, 90)):
        T = Matrix.Translation((x, D + EPM if a == -90 else -EPM, HM)) @ Matrix.Rotation(math.radians(a), 4, "Z")
        pignon_mur(T, D + 2 * EPM, MO, "chaux")
    # chaume : une seule peau épaisse et ronde, égouts retroussés, rives gonflées, faîtage en torsades
    ns, demi, deb = 22, D / 2 + EPM, 0.75
    secs = []
    for k in range(ns + 1):
        u = k / ns
        x = -EPM - 0.45 + (W + 2 * EPM + 0.9) * u
        bord = min(1.0, min(u, 1 - u) * ns / 1.6)
        sag = 0.22 * math.sin(math.pi * u) ** 2
        ep = 0.3 + 0.16 * bord
        pr = []
        nn = 9
        for j in range(2 * nn + 1):      # dessus, de l'égout sud à l'égout nord
            v = (j - nn) / nn
            y = D / 2 + v * (demi + deb)
            z = HM + MO + 0.22 - (MO + deb * 0.5) * (abs(v) ** 1.25) * 0.985 - 0.06 + 0.16 * abs(v) ** 6
            pr.append(V(x + 0.05 * noise.noise(Vector((v * 3, u * 4, 1))), y, z + ep * (0.62 + 0.38 * (1 - abs(v) ** 3)) - sag + 0.05 * noise.noise(Vector((u * 9, v * 4, 2)))))
        bas = []
        for j in range(2 * nn, -1, -1):
            v = (j - nn) / nn
            y = D / 2 + v * (demi + deb - 0.04)
            z = HM + MO + 0.2 - (MO + deb * 0.5) * abs(v) * 1.0 - 0.02
            bas.append(V(x, y, min(z, pr[j].z - 0.16) - sag))
        secs.append([V(p.x, p.y, p.z) for p in pr] + bas)
    m.loft(list(reversed(secs)), "chaume")
    xs = -EPM - 0.3
    n_ = 26
    for k in range(n_):                      # bourrelet de faîtage : boudins croisés, baguettes
        u = (k + 0.5) / n_
        x = xs + (W + 2 * EPM + 0.6) * u
        zf = HM + MO + 0.22 + 0.4 - 0.22 * math.sin(math.pi * u) ** 2
        pass
    nf = 30
    rf = lambda k: 0.3 + 0.025 * math.sin(k * 1.9) + 0.015 * math.sin(k * 0.7)
    zl = lambda u: HM + MO + 0.62 - 0.22 * math.sin(math.pi * u) ** 2
    secs = []
    for k in range(nf + 1):      # boudin de faîtage : un bourrelet aplati, resserré par les liens
        u = k / nf; x = xs - 0.1 + (W + 2 * EPM + 0.8) * u
        q = rf(k) * (0.86 if k % 5 == 0 else 1.0) * (0.7 if k in (0, nf) else 1.0)
        secs.append([V(x, D / 2 + 1.75 * q * math.cos(math.tau * j / 12), zl(u) - 0.18 + 0.85 * q * math.sin(math.tau * j / 12) - 0.34 * (math.cos(math.tau * j / 12) ** 2)) for j in range(12)])
    m.loft(secs, "chaume_sec")
    for k in range(5, nf, 5):
        u = k / nf; x = xs - 0.1 + (W + 2 * EPM + 0.8) * u; q = rf(k) * 0.9
        m.tube([V(x, D / 2 + 1.75 * q * math.cos(math.pi * j / 8), zl(u) - 0.16 + 0.85 * q * math.sin(math.pi * j / 8) - 0.34 * (math.cos(math.pi * j / 8) ** 2)) for j in range(9)], 0.03, 5, "cordage")
    for y in (-0.62, 0.62):
        m.tube([V(xs + (W + 2 * EPM + 0.6) * k / 10, D / 2 + y, HM + MO + 0.22 + 0.22 - 0.22 * math.sin(math.pi * k / 10) ** 2) for k in range(11)], 0.04, 5, "bois")
    CP.append([[V(-1, -EPM - deb, HM - 0.15), V(W + 1, -EPM - deb, HM - 0.15), V(W + 1, D / 2, HM + MO + 0.5), V(-1, D / 2, HM + MO + 0.5)][::-1], [V(-1, -EPM - deb, HM - 0.45), V(W + 1, -EPM - deb, HM - 0.45), V(W + 1, D / 2, HM + MO + 0.2), V(-1, D / 2, HM + MO + 0.2)][::-1]])
    CP.append([[V(-1, D + EPM + deb, HM - 0.15), V(W + 1, D + EPM + deb, HM - 0.15), V(W + 1, D / 2, HM + MO + 0.5), V(-1, D / 2, HM + MO + 0.5)], [V(-1, D + EPM + deb, HM - 0.45), V(W + 1, D + EPM + deb, HM - 0.45), V(W + 1, D / 2, HM + MO + 0.2), V(-1, D / 2, HM + MO + 0.2)]])
    atre(Matrix.Translation((0.0, 3.0, 0.06)) @ Matrix.Rotation(math.radians(90), 4, "Z"), HM + 1.6)
    souche(-0.15, 3.0, HM + 1.4, HM + MO + 1.7, 0.75, 1.1, (-0.03, 0.02))
    sol_bois(0, W, 0, D, 0.06)
    poutres("x", 0, W, -0.1, D + 0.1, HM)
    MEUB = [("meuble_table", 3.4, 3.4, 0), ("meuble_banc", 4.5, 3.5, 0), ("meuble_lit_clos", 10.6, 4.75, 0), ("meuble_coffre", 11.6, 0.3, 0), ("meuble_etagere", 7.2, 5.6, 0)]
    PARCOURS = [(px + 0.3, -3.6, 0), (px + 0.3, 1.2, 0.06), (px + 0.3, 3.2, 0.06), (9.6, 3.0, 0.06), (px + 0.3, 2.6, 0.06), (2.6, 2.3, 0.06)]
    INT = [(0, W, 0, D, HM + 2.2)]; HAUT = HM + MO
elif QUI == "ell":
    W, D, HM = 8.0, 8.0, 4.0
    px = 3.4
    rectangle(0, W, 0, D, HM, styles=("pierre",) * 4, trous=(
        ((px, px + PORTE_L, 0, PORTE_H, "porte"), (6.6, 7.8, 1.2, 2.6, "fenetre")), ((3.0, 4.2, 1.2, 2.6, "fenetre"),),
        ((2.0, 3.2, 1.2, 2.6, "fenetre"), (6.0, 7.2, 1.2, 2.6, "fenetre")), ((1.6, 3.4, 0, 2.6, "passage"),)))
    porte_pos = (px - EPM, -EPM)
    MO = 3.6
    for (y, a) in ((-EPM, 0), (D + EPM, 180)):
        T = Matrix.Translation((-EPM if a == 0 else W + EPM, y, HM)) @ Matrix.Rotation(math.radians(a), 4, "Z")
        pignon_mur(T, W + 2 * EPM, MO, "pierre")
    ch = lambda p: abs(p.x - 4.0) < 0.6 and abs(p.y - 4.6) < 0.52
    z_e = HM - 0.45
    for sx in (-1, 1):
        A, B = V(W / 2, -EPM - 0.45, HM + MO + 0.12), V(W / 2, D + EPM + 0.45, HM + MO + 0.12)
        A2, B2 = V(W / 2 + sx * (W / 2 + EPM + 0.55), A.y, z_e), V(W / 2 + sx * (W / 2 + EPM + 0.55), B.y, z_e)
        rampant(A, B, A2, B2, "ardoise", 0.42, ch)
        CP.append([[A, B, B2, A2], [p + V(0, 0, 0.14) for p in (A, B, B2, A2)]] if sx > 0 else [[A2, B2, B, A], [p + V(0, 0, 0.14) for p in (A2, B2, B, A)]])
    for k in range(9):
        y0 = -EPM - 0.5 + (D + 2 * EPM + 1.0) * k / 9
        m.loft([[V(W / 2 - 0.26, y, HM + MO), V(W / 2, y, HM + MO + 0.2), V(W / 2 + 0.26, y, HM + MO), V(W / 2 + 0.26, y, HM + MO + 0.06), V(W / 2, y, HM + MO + 0.28), V(W / 2 - 0.26, y, HM + MO + 0.06)] for y in (y0 + (D + 2 * EPM + 1.0) / 9 + 0.03, y0)], "ardoise")
    # annexe en appentis contre le mur ouest : 4 × 5 m dedans, bardage, bardeaux (le plan fait un L)
    ax0, ax1, ay0, ay1, ha = -EPM - 4.0, -EPM, 3.0, 8.0, 2.7
    T = Matrix.Translation; Rz = lambda a: Matrix.Rotation(math.radians(a), 4, "Z")
    mur(T((ax0 - EPM, ay0 - EPM, 0)), 4.0 + EPM, ha, "bardage", ((1.6, 2.6, 1.2, 2.2, "fenetre"),))
    mur(T((ax1, ay1 + EPM, 0)) @ Rz(180), 4.0 + EPM, ha, "bardage")
    mur(T((ax0 - EPM, ay1, 0)) @ Rz(-90), 5.0, ha, "bardage", ((1.8, 2.8, 1.2, 2.1, "fenetre"),), etend=EPM)
    zp = lambda x: ha + 0.15 + (3.75 - ha - 0.15) * (x - (ax0 - EPM)) / (4.0 + EPM)
    for (y, s_) in ((ay0 - EPM, 0), (ay1, 0)):      # joues du toit
        m.loft([[V(ax1 - 0.01, y, ha), V(ax1 - 0.01, y + EPM, ha), V(ax1 - 0.01, y + EPM, zp(ax1) - 0.1), V(ax1 - 0.01, y, zp(ax1) - 0.1)], [V(ax0, y, ha), V(ax0, y + EPM, ha), V(ax0, y + EPM, zp(ax0) - 0.12), V(ax0, y, zp(ax0) - 0.12)]], "bois")
    A, B = V(ax1 - 0.02, ay0 - EPM - 0.35, zp(ax1) + 0.02), V(ax1 - 0.02, ay1 + EPM + 0.35, zp(ax1) + 0.02)
    A2, B2 = V(ax0 - EPM - 0.5, A.y, zp(ax0 - EPM - 0.5)), V(ax0 - EPM - 0.5, B.y, zp(ax0 - EPM - 0.5))
    rampant(A, B, A2, B2, "bardeau", 0.34)
    CP.append([[A2, B2, B, A], [p + V(0, 0, 0.12) for p in (A2, B2, B, A)]])
    # souche au milieu : âtre contre un mur de refend bas
    m.boite((2.9, 4.95, 0.06), (5.1, 5.35, 2.4), "joint"); t_ = C.Maillage("t"); assises(t_, 2.2, 0.06, 2.4, ()); ajouter(t_, T((5.1, 5.48, 0)) @ Rz(180)); BC.append(((2.9, 4.95, 0), (5.1, 5.48, 2.4)))
    atre(T((4.0, 4.95, 0.06)), HM + 0.4)
    souche(4.0, 4.6, HM + 0.2, HM + MO + 1.5, 1.0, 0.8, (0.02, 0.03), 2)
    sol_bois(0, W, 0, D, 0.06); sol_bois(ax0, ax1 + EPM, ay0, ay1, 0.06)
    poutres("y", 0, D, -0.1, W + 0.1, HM, 2.7)
    for (x, y, sx, sy) in ((-EPM, -EPM, 1, 1), (W + EPM, -EPM, -1, 1), (W + EPM, D + EPM, -1, -1)):
        chainage(x, y, sx, sy, HM)
    MEUB = [("meuble_table", 0.5, 0.5, 0), ("meuble_banc", 1.6, 0.7, 0), ("meuble_lit_clos", 5.7, 6.75, 0), ("meuble_coffre", 6.8, 0.2, 0), ("meuble_etagere", -2.2, 7.6, 0)]
    PARCOURS = [(px + 0.3, -3.6, 0), (px + 0.3, 1.2, 0.06), (6.2, 2.8, 0.06), (6.6, 5.2, 0.06), (6.4, 2.6, 0.06), (2.6, 2.4, 0.06), (1.0, 4.4, 0.06), (1.0, 5.5, 0.06), (-2.4, 5.5, 0.06), (-2.4, 6.6, 0.06)]
    INT = [(0, W, 0, D, HM + 2.5), (ax0, ax1 + EPM, ay0, ay1, 3.0)]; HAUT = HM + MO
elif QUI == "etage":
    W, D, H1, H2, SA = 7.0, 7.0, 3.6, 2.9, 0.35
    px = 4.0
    rectangle(0, W, 0, D, H1, styles=("pierre",) * 4, trous=(
        ((px, px + PORTE_L, 0, PORTE_H, "porte"), (1.4, 2.6, 1.2, 2.5, "fenetre")), ((2.6, 3.8, 1.2, 2.5, "fenetre"),), ((1.2, 2.2, 1.3, 2.4, "fenetre"),), ((3.4, 4.6, 1.2, 2.5, "fenetre"),)))
    porte_pos = (px - EPM, -EPM)
    for k in range(9):                        # abouts de solives de l'encorbellement
        x = -EPM + 0.25 + (W + 2 * EPM - 0.5) * k / 8
        m.boite((x - 0.09, -EPM - SA - 0.1, H1 - 0.2), (x + 0.09, 0.2, H1 - 0.005), "bois")
    Tz = Matrix.Translation; Rz = lambda a: Matrix.Rotation(math.radians(a), 4, "Z")
    y0 = -SA
    mur(Tz((-EPM, y0 - EPM, H1)), W + 2 * EPM, H2, "colombage", ((1.5, 2.6, 0.9, 2.1, "fenetre"), (5.6, 6.7, 0.9, 2.1, "fenetre")))
    mur(Tz((W + EPM, y0, H1)) @ Rz(90), D + SA, H2, "colombage", ((3.0, 4.0, 0.9, 2.1, "fenetre"),), etend=EPM)
    mur(Tz((W + EPM, D + EPM, H1)) @ Rz(180), W + 2 * EPM, H2, "colombage", ((4.4, 5.4, 0.9, 2.1, "fenetre"),))
    mur(Tz((-EPM, D, H1)) @ Rz(-90), D + SA, H2, "colombage", etend=EPM)
    HT, MO = H1 + H2, 4.2
    ym = (y0 + D) / 2
    for (x, a) in ((-EPM, -90), (W + EPM, 90)):
        T = Matrix.Translation((x, D + EPM if a == -90 else y0 - EPM, HT)) @ Rz(a)
        pignon_mur(T, D + SA + 2 * EPM, MO, "bardage")
    lx = 3.5
    luc = lambda p: abs(p.x - lx) < 0.95 and p.y < ym - 0.6 and HT + 0.35 < p.z < HT + 2.5
    ch = lambda p: abs(p.x - 5.9) < 0.5 and abs(p.y - (D - 0.75)) < 0.5
    dem = (D + SA) / 2 + EPM + 0.5
    for sy in (-1, 1):
        A, B = V(-EPM - 0.5, ym, HT + MO + 0.1), V(W + EPM + 0.5, ym, HT + MO + 0.1)
        A2, B2 = V(A.x, ym + sy * dem, HT - 0.42), V(B.x, ym + sy * dem, HT - 0.42)
        rampant(A, B, A2, B2, "ardoise", 0.42, lambda p: luc(p) or ch(p))
        CP.append([[A, B, B2, A2], [p + V(0, 0, 0.14) for p in (A, B, B2, A2)]])
    for k in range(8):
        x0 = -EPM - 0.55 + (W + 2 * EPM + 1.1) * k / 8
        m.loft([[V(x, ym - 0.25, HT + MO), V(x, ym, HT + MO + 0.2), V(x, ym + 0.25, HT + MO), V(x, ym + 0.25, HT + MO + 0.06), V(x, ym, HT + MO + 0.28), V(x, ym - 0.25, HT + MO + 0.06)] for x in (x0, x0 + (W + 2 * EPM + 1.1) / 8 + 0.03)], "ardoise")
    # lucarne : deux joues, une fenêtre, un petit toit à deux pans
    yl = ym - dem + 1.05
    zl0, zl1 = HT + 0.5, HT + 1.85
    for sx in (-1, 1):
        m.boite((lx + sx * 0.8 - 0.09, yl, zl0 - 0.3), (lx + sx * 0.8 + 0.09, ym - 0.9, zl1), "bois")
    m.boite((lx - 0.71, yl + 0.08, zl0 - 0.3), (lx + 0.71, yl + 0.16, zl0 + 0.15), "bois"); m.boite((lx - 0.71, yl + 0.08, zl1 - 0.12), (lx + 0.71, yl + 0.16, zl1), "boiserie")
    m.boite((lx - 0.71, yl + 0.1, zl0 + 0.15), (lx + 0.71, yl + 0.13, zl1 - 0.12), "ciel")
    for x in (lx - 0.71, lx - 0.03, lx + 0.63):
        m.boite((x, yl + 0.05, zl0 + 0.15), (x + (0.06 if x < lx else 0.08), yl + 0.17, zl1 - 0.12), "boiserie")
    m.loft([[V(lx - 0.89, yl + 0.04, zl1), V(lx + 0.89, yl + 0.04, zl1), V(lx, yl + 0.04, zl1 + 0.75)], [V(lx - 0.89, yl + 0.16, zl1), V(lx + 0.89, yl + 0.16, zl1), V(lx, yl + 0.16, zl1 + 0.75)]][::-1], "chaux")
    for sx in (-1, 1):
        A, B = V(lx, yl - 0.25, zl1 + 0.86), V(lx, ym - 0.35, zl1 + 0.86)
        rampant(A, B, V(lx + sx * 1.15, yl - 0.25, zl1 - 0.08), V(lx + sx * 1.15, ym - 1.0, zl1 - 0.08), "ardoise", 0.36)
    atre(Tz((6.4, D, 0.06)) if False else Tz((5.9, D, 0.06)), H1 - 0.05)
    m.boite((5.45, D - 0.55, H1), (6.35, D - 0.02, HT + 0.2), "chaux"); BC.append(((5.45, D - 0.55, H1), (6.35, D, HT)))
    souche(6.4 - 0.5, D - 0.75, HT + 0.1, HT + MO + 1.1, 0.85, 0.85, (0.03, -0.02), 1)
    # étage : plancher à trémie, escalier droit contre le mur ouest (19 marches de 19 cm, 1,15 m de large)
    ZE = H1 + 0.06
    tr = (0.02, 1.25, 0.6, 5.3)
    sol_bois(0, W, 0, D, 0.06)
    sol_bois(0, W, y0 + 0.02, D, ZE, tr)
    poutres("y", 0.0, D, 1.35, W + 0.1, H1 - 0.03, 2.2, 0.12)
    n, pas = 19, 0.262
    hm = (ZE - 0.06) / n
    for k in range(n):                        # monte vers le sud (y décroissant)
        ya = 5.55 - k * pas
        m.boite((0.06, ya - pas - 0.03, 0.06 + (k + 1) * hm - 0.05), (1.2, ya, 0.06 + (k + 1) * hm), "meuble")
    for x in (0.02, 1.2):
        m.loft([[V(x + e, 5.6, 0.06), V(x + e, 5.25, 0.06), V(x + e, 5.55 - n * pas, ZE - 0.28), V(x + e, 5.55 - n * pas, ZE), V(x + e, 5.6, 0.3)] for e in (0.0, 0.05)][::-1], "bois")
    CP.append([[V(0.03, 5.75, 0.02), V(1.22, 5.75, 0.02), V(1.22, 5.75, 0.05), V(0.03, 5.75, 0.05)], [V(0.03, 5.55 - n * pas, ZE - 0.3), V(1.22, 5.55 - n * pas, ZE - 0.3), V(1.22, 5.55 - n * pas, ZE), V(0.03, 5.55 - n * pas, ZE)]])
    for (x, ya, yb) in ((1.28, 0.62, 5.3),):
        for q in range(6):
            yy = ya + (yb - ya) * q / 5
            m.boite((x - 0.03, yy - 0.03, ZE), (x + 0.03, yy + 0.03, ZE + 0.95), "bois")
        m.boite((x - 0.04, ya, ZE + 0.9), (x + 0.04, yb, ZE + 0.98), "meuble"); BC.append(((x - 0.04, ya, ZE), (x + 0.04, yb, ZE + 0.98)))
    for (x, y, sx, sy) in ((-EPM, -EPM, 1, 1), (W + EPM, -EPM, -1, 1), (W + EPM, D + EPM, -1, -1), (-EPM, D + EPM, 1, -1)):
        chainage(x, y, sx, sy, H1 - 0.3)
    MEUB = [("meuble_table", 2.6, 2.6, 0), ("meuble_banc", 3.8, 2.8, 0), ("meuble_coffre", 2.0, 0.2, 0), ("meuble_etagere", 2.4, 6.6, 0)]
    MEUBH = [("meuble_lit_clos", 2.4, 5.85, ZE), ("meuble_coffre", 5.6, 0.4, ZE)]
    PARCOURS = [(px + 0.3, -3.6, 0), (px + 0.3, 1.2, 0.06), (5.2, 4.6, 0.06), (5.2, 5.3, 0.06), (1.7, 5.9, 0.06), (0.65, 6.2, 0.06)] + [(0.65, 5.55 - (k + 0.5) * pas, 0.06 + (k + 1) * hm) for k in range(n)] + [(0.65, 0.25, ZE), (2.2, 0.2, ZE), (3.6, 2.6, ZE), (4.6, 4.4, ZE)]
    INT = [(0, W, y0, D, HT + 2.0)]; HAUT = HT + MO
else:
    W, D, HM = 6.4, 6.4, 4.0
    px = 2.4
    st = ("bardage", "bardage", "pierre", "pierre")
    rectangle(0, W, 0, D, HM, styles=st, trous=(
        ((px, px + PORTE_L, 0, PORTE_H, "porte"), (5.6, 6.6, 1.25, 2.4, "fenetre")), ((2.6, 3.7, 1.25, 2.4, "fenetre"),), ((1.0, 2.0, 1.25, 2.4, "fenetre"),), ((2.6, 3.7, 1.25, 2.4, "fenetre"),)))
    porte_pos = (px - EPM, -EPM)
    MO = 3.3
    cx, cy, e = W / 2, D / 2, W / 2 + EPM + 0.75
    zb, zh = HM - 0.42, HM + MO
    S = V(cx, cy, zh)
    co = [V(cx - e, cy - e, zb), V(cx + e, cy - e, zb), V(cx + e, cy + e, zb), V(cx - e, cy + e, zb)]
    ch = lambda p: abs(p.x - 3.2) < 0.55 and abs(p.y - (D - 0.25)) < 0.45
    for k in range(4):
        a, b = co[k], co[(k + 1) % 4]
        d = (b - a).normalized() * 0.12
        rampant(S - d, S + d, a, b, "bardeau", 0.34, ch)
        CP.append([[a, b, S + V(0.05, 0, 0)], [a + V(0, 0, 0.14), b + V(0, 0, 0.14), S + V(0.05, 0, 0.14)]])
        n_ = 9                                # arêtiers : bardeaux posés en chapeau
        for q in range(n_):
            p0, p1 = S.lerp(a, q / n_), S.lerp(a, (q + 1) / n_ + 0.03)
            dd = (p1 - p0).normalized(); lat = dd.cross(V(0, 0, 1)).normalized(); up = lat.cross(dd)
            if up.z < 0:
                up = -up
            m.loft([[p - lat * 0.2 - up * 0.02 + V(0, 0, w), p + up * 0.09 + V(0, 0, w), p + lat * 0.2 - up * 0.02 + V(0, 0, w), p + lat * 0.2 - up * 0.07 + V(0, 0, w), p + up * 0.03 + V(0, 0, w), p - lat * 0.2 - up * 0.07 + V(0, 0, w)] for p, w in ((p1, 0.07), (p0, 0.03))], "bardeau")
    m.tube([S + V(0, 0, 0.0), S + V(0, 0, 0.2), S + V(0, 0, 0.5), S + V(0, 0, 0.62)], [0.2, 0.14, 0.16, 0.02], 8, "bois")
    atre(Matrix.Translation((3.2, D, 0.06)), HM + 0.9)
    souche(3.2, D - 0.25, HM + 0.7, HM + MO + 0.9, 0.95, 0.75, (0.05, 0.03), 2)
    sol_bois(0, W, 0, D, 0.06)
    poutres("y", 0, D, -0.1, W + 0.1, HM, 2.2)
    for (x, y, sx, sy) in ((-EPM, D + EPM, 1, -1), (W + EPM, D + EPM, -1, -1)):
        chainage(x, y, sx, sy, HM)
    for x in (-EPM - 0.04, W + EPM - 0.2):
        m.boite((x, -EPM - 0.06, 0.0), (x + 0.24, -EPM + 0.2, HM - 0.02), "bois")
    MEUB = [("meuble_table", 4.6, 2.2, 0), ("meuble_lit_clos", 0.15, 3.6, 0), ("meuble_coffre", 0.2, 0.2, 0), ("meuble_etagere", 4.9, 0.2, 0)]
    PARCOURS = [(px + 0.3, -3.6, 0), (px + 0.3, 1.2, 0.06), (3.2, 2.6, 0.06), (3.2, 4.4, 0.06)]
    INT = [(0, W, 0, D, HM + 2.4)]; HAUT = HM + MO

# =========================================================================================== fabrication : croche, peinture, contrôles
BOIS_V = {"longue": "boiserie_bleue", "ell": "boiserie_usee", "etage": "boiserie_verte", "trapue": "boiserie_ocre"}[QUI]
AR = {"longue": (1, 1, 1), "ell": (1.0, 0.98, 0.97), "etage": (0.95, 0.98, 1.04), "trapue": (1.0, 0.98, 0.95)}[QUI]
PX, PY = {"longue": (0.6, 0.9), "ell": (1.6, 0.4), "etage": (-2.2, 0.5), "trapue": (2.0, -0.8)}[QUI]
PX, PY = math.tan(math.radians(PX)), math.tan(math.radians(PY))
m.materiaux = ["bois" if x == "boiserie_bois" else x for x in m.materiaux]
champ = lambda p: V(p[0] + PX * p[2], p[1] + PY * p[2], p[2])
AXE = V(PX, PY, 1).normalized()
m.v = [tuple(champ(p)) for p in m.v]
ob = fini(m, [])
c = C.Maillage(NOM + "_col")
for (a, b) in BC:
    c.boite(a, b, "bois")
for s_ in CP:
    c.loft([list(x) for x in s_], "bois")
c.v = [tuple(champ(p)) for p in c.v]
bpy.data.objects.remove(cols[NOM], do_unlink=True)
cols[NOM] = c.objet(materiaux=mats); cols[NOM].name = NOM + "_col"; cols[NOM].hide_render = True
print("MAISON", QUI, "triangles bruts", C.triangles(ob))
ob["bords"] = 1
if PEINT:
    print("MAISON cuissons vides :", peindre_kit.peindre(pieces, TEX))


def pose(nom, x, y, z, rz=0.0):
    o = bpy.data.objects.new("m_%02d_%s" % (len(inst), nom), pieces[nom].data)
    sc.collection.objects.link(o)
    o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, "Z")
    o["piece"] = nom
    inst.append(o)
    return o


maison = pose(NOM, 0, 0, 0)
bat = pose("cabane_porte", porte_pos[0], porte_pos[1] - 0.055, 0)
# le battant se cisaille comme sa baie : sa charnière penche avec le mur
me_ = bat.data.copy()
for v in me_.vertices:
    v.co = v.co + V(PX * v.co.z, PY * v.co.z, 0)
bat.data = me_
for (n_, x, y, z) in MEUB + (MEUBH if QUI == "etage" else []):
    pose(n_, x + PX * z, y + PY * z, (0.066 if z == 0 else z + 0.006))
bpy.context.view_layer.update()
rap["chevauchements"] = chevauchements(inst)
print("MAISON chevauchements :", rap["chevauchements"])
base = bat.matrix_world.copy()
libre = 0
for a in range(0, 91, 5):
    bat.matrix_world = base @ Matrix.Rotation(math.radians(-a), 4, AXE); bpy.context.view_layer.update()
    x_ = chevauchements([bat])
    if x_:
        print("MAISON porte", a, x_)
        ta_, tb_ = arbre(bat), arbre(maison)
        for (i_, j_) in ta_.overlap(tb_)[:3]:
            p1 = bat.matrix_world @ bat.data.polygons[i_].center; p2 = maison.data.polygons[j_]
            print("   contact", [round(v, 3) for v in p1], [round(v, 3) for v in p2.center], maison.data.materials[p2.material_index].name[:24])
        break
    libre = a
rap["porte_libre_deg"] = libre
print("MAISON porte libre jusqu'à", libre)
bat.matrix_world = base @ Matrix.Rotation(math.radians(-max(60, libre)), 4, AXE); bpy.context.view_layer.update()
dec = lambda p: (p[0] + PX * (p[2] + 0.9), p[1] + PY * (p[2] + 0.9), p[2])
PARCOURS = [dec(p) for p in PARCOURS]
rap["passage"] = passage(PARCOURS, inst)
print("MAISON PASSAGE", len(rap["passage"]), rap["passage"][:4])
tem = len(passage([dec((2.0, 1.0, 0.06)), dec((2.0, -0.3, 0.06))], inst))
print("MAISON témoin (corps dans le mur) :", tem)
# fuites : depuis l'intérieur, porte fermée, faces de dos comprises
bat.matrix_world = base; bpy.context.view_layer.update()
T_ = [arbre(o) for o in inst]


def arrete(o_, d_):
    p_ = o_
    for _ in range(60):
        h_ = min((x for x in (t.ray_cast(p_ + d_ * 1e-5, d_) for t in T_) if x[0] is not None), key=lambda x: x[3], default=None)
        if h_ is None:
            return False
        if h_[1].dot(d_) < 0:
            return True
        p_ = h_[0]
    return False


rr = random.Random(8); f_ = 0; ex_ = []
for k in range(8000):
    x0, x1, y0_, y1_, zh_ = INT[k % len(INT)]
    o_ = V(*dec((rr.uniform(x0 + 0.5, x1 - 0.5), rr.uniform(y0_ + 0.6, y1_ - 0.6), rr.uniform(0.5, 2.2))))
    d_ = V(rr.gauss(0, 1), rr.gauss(0, 1), rr.gauss(0, 1)).normalized()
    if d_.z < -0.02 and (o_ + d_ * (o_.z / -d_.z) - V((x0 + x1) / 2, (y0_ + y1_) / 2, 0)).length < 9 and o_.z > 0:
        pass
    if not arrete(o_, d_):
        f_ += 1; ex_.append(([round(v, 1) for v in o_], [round(v, 2) for v in d_]))
rap["fuites"] = f_
print("MAISON FUITES", f_, "sur 8000", ex_[:4])
# ---- dégradés, boiseries, export
if PEINT:
    for o_ in inst:
        for mt in o_.data.materials:
            if mt and mt.name.startswith("peint_tuile_boiserie_usee") and BOIS_V != "boiserie_usee" and not o_["piece"].startswith("meuble"):
                mt.name = mt.name.replace("boiserie_usee", BOIS_V)
                for nd in mt.node_tree.nodes:
                    if nd.type == "TEX_IMAGE" and nd.image and "tuile_boiserie_usee" in nd.image.filepath:
                        nd.image = bpy.data.images.load(os.path.join(TEX, "tuiles", "tuile_%s.png" % BOIS_V), check_existing=True)
    att = maison.data.color_attributes["teinte"].data
    for p_ in maison.data.polygons:
        tu_ = maison.data.materials[p_.material_index].name[12:].split("__")[0]
        c0 = p_.center
        ded = any(a - 0.25 + PX * c0.z < c0.x < b + 0.25 + PX * c0.z and e_ - 0.25 + PY * c0.z < c0.y < g_ + 0.25 + PY * c0.z and c0.z < hh_ for (a, b, e_, g_, hh_) in INT) and tu_ not in ("ardoise", "bardeau", "chaume")
        if ded or tu_ in ("ciel", "brique", "suie", "cendre", "bois_sol"):
            continue
        for li in p_.loop_indices:
            q = maison.data.vertices[maison.data.loops[li].vertex_index].co
            n1 = noise.noise(Vector((q.x * 0.5, q.y * 0.5, q.z * 0.35))); n2 = noise.noise(Vector((q.x * 1.7, q.y * 1.7, q.z * 0.5 + 7)))
            cc = list(att[li].color[:3])
            if tu_ in ("ardoise", "bardeau", "chaume", "chaume_sec"):
                nord = max(0.0, min(1.0, (q.y - 1) / 6))
                mo = 0.0 if p_.normal.z < -0.05 else max(0.0, min(1.0, 2.6 * (n1 * 0.6 + n2 * 0.4) + 0.8 * nord - 0.15))
                k = 0.8 + 0.22 * max(0.0, min(1.0, (q.z - 3) / max(1, HAUT - 3))) + 0.07 * n2
                cc = [x * w * k for x, w in zip(cc, AR)]
                cc = [cc[0] * (1 - 0.34 * mo), cc[1] * (1 - 0.06 * mo), cc[2] * (1 - 0.5 * mo)]
            else:
                h_ = q.z + 0.4 * n1 + 0.15 * n2
                bas = max(0.0, min(1.0, 1 - h_ / 1.6)); bas = bas * bas * (3 - 2 * bas)
                vert = max(0.0, min(1.0, 1 - h_ / 0.8))
                coul = max(0.0, n2 - 0.2) * max(0.0, min(1.0, (q.z - 0.7) / 2)) * 0.6
                k = (1 - 0.32 * bas) * (1 - 0.3 * coul) * (1 + 0.07 * n1)
                cc = [cc[0] * k * (1 - 0.2 * vert), cc[1] * k * (1 - 0.06 * vert), cc[2] * k * (1 - 0.32 * vert)]
            att[li].color = [max(0.0, min(1.0, x)) for x in cc] + [1.0]
pieces[NOM].name = NOM + "_piece"      # le nom du bâtiment est pour l'objet exporté
tc, o_exp, o_lod = exporter(NOM, inst, {bat: ("battant_a", {"charniere_axe": [AXE.x, AXE.z, -AXE.y], "butee_deg": float(libre)})}, [o for o in inst if o is not bat])
print("MAISON PASSAGE collision", len(passage(PARCOURS, tc)), passage(PARCOURS, tc)[:3])
json.dump(rap, open(RAPPORT, "w", encoding="utf-8"), ensure_ascii=False, indent=2, default=str)
# ---- rendus du bâtiment exporté
for o in list(pieces.values()) + list(cols.values()) + [o_lod] + inst:
    o.hide_render = True
o_exp.hide_render = False
bat.hide_render = False
bat.matrix_world = base @ Matrix.Rotation(math.radians(-75), 4, AXE)
rendu.mannequin((porte_pos[0] + 2.6, -2.6, 0.0), 0.3, mats, "mannequin")
x_, y_ = (INT[0][0] + INT[0][1]) / 2, (INT[0][2] + INT[0][3]) / 2
for (p, e_, col_) in (((x_ + 1.5, y_ - 1.0, 2.3), 160, (0.9, 0.95, 1)), ((x_ - 1.8, y_ + 0.5, 2.3), 160, (1, 0.85, 0.7))):
    lp = bpy.data.lights.new("l", "POINT"); lp.energy = e_; lp.color = col_; lp.shadow_soft_size = 0.4; lo = bpy.data.objects.new("l", lp); lo.location = p; sc.collection.objects.link(lo)
dist = max(INT[0][1] - INT[0][0], HAUT) * 1.15 + 7
for nom_, dx, dy, dz, f__ in (("sud_est", 0.75, -1, 5.0, 30), ("sud_ouest", -0.8, -1, 4.0, 30), ("nord_ouest", -0.7, 1.0, 6.5, 30)):
    d_ = V(dx, dy, 0).normalized()
    sc.camera = rendu.camera("c_" + nom_, (x_ + d_.x * dist, y_ + d_.y * dist, dz), (x_, y_, HAUT * 0.46), f__)
    sc.render.filepath = os.path.join(D_REN, "%s_%s.png" % (NOM, nom_)); bpy.ops.render.render(write_still=True)
sc.camera = rendu.camera("c_pres", (porte_pos[0] + 4.6, -6.2, 1.9), (porte_pos[0] + 0.9, 0, 2.3), 26)
sc.render.filepath = os.path.join(D_REN, NOM + "_pres.png"); bpy.ops.render.render(write_still=True)
sc.camera = rendu.camera("c_int", (INT[0][0] + 0.6 + (1.0 if QUI == "etage" else 0), INT[0][2] + 0.7, 2.0), (INT[0][1] - 1.5, INT[0][3] - 0.6, 1.5), 17)
sc.render.filepath = os.path.join(D_REN, NOM + "_dedans.png"); bpy.ops.render.render(write_still=True)
print("MAISON finie", QUI)
