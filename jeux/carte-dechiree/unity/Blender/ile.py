# Enez Hir, refaite a neuf pour Unity (rien de la version Godot) : relief sculpte, falaises en blocs, plage, chemins.
#   blender.exe --background --factory-startup --python ile.py -- <dossier images> <ile.blend>
import math
import sys

import bpy
import numpy as np
from mathutils import Vector

REN, SORTIE = sys.argv[sys.argv.index("--") + 1:][:2]
rng = np.random.default_rng(7)
COTE = [(-320, 40), (-310, 92), (-265, 125), (-215, 108), (-170, 152), (-110, 166), (-70, 138), (-20, 176), (40, 162), (75, 188), (130, 158), (180, 168), (235, 134), (285, 122), (330, 70), (346, 20), (308, -22), (270, -34), (240, -82), (185, -94), (152, -142), (112, -148), (90, -178), (64, -172), (60, -150), (44, -134), (14, -126), (-20, -130), (-46, -148), (-62, -174), (-96, -164), (-130, -128), (-185, -126), (-228, -90), (-250, -50), (-300, -36), (-326, 0)]


def catmull(P, n):
    P = np.array(P, float); r = []
    for i in range(len(P)):
        p0, p1, p2, p3 = P[i - 1], P[i], P[(i + 1) % len(P)], P[(i + 2) % len(P)]
        for k in range(n):
            t = k / n
            r.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    return np.array(r)


def reparam(P, pas):
    Q = np.vstack([P, P[:1]]); s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(Q, axis=0).T))])
    u = np.linspace(0, s[-1], int(s[-1] / pas), endpoint=False)
    return np.stack([np.interp(u, s, Q[:, 0]), np.interp(u, s, Q[:, 1])], 1)


C = reparam(catmull(COTE, 24), 1.1)


def hach(ix, iy, g=0):
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + g * 974711) & 0x7fffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
    return ((n ^ (n >> 16)) & 0xffff) / 65535.0


def bruit(x, y, g=0):
    ix, iy = np.floor(x), np.floor(y); fx, fy = x - ix, y - iy
    u, v = fx ** 3 * (fx * (fx * 6 - 15) + 10), fy ** 3 * (fy * (fy * 6 - 15) + 10)
    a, b, c, d = hach(ix, iy, g), hach(ix + 1, iy, g), hach(ix, iy + 1, g), hach(ix + 1, iy + 1, g)
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v


def fbm(x, y, g=0, n=4):
    s, a, t = 0, 0.5, 0
    for k in range(n):
        s = s + a * bruit(x * 2 ** k + 17 * k, y * 2 ** k - 9 * k, g + k); t += a; a *= 0.5
    return s / t


def st(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def dist_poly(x, y, P, ferme=True):
    A = P if ferme else P[:-1]; B = np.roll(P, -1, 0) if ferme else P[1:]
    d = np.full(x.shape, 1e9)
    for a, b in zip(A[::1], B[::1]):
        ab = b - a; l2 = ab @ ab + 1e-9
        t = np.clip(((x - a[0]) * ab[0] + (y - a[1]) * ab[1]) / l2, 0, 1)
        d = np.minimum(d, np.hypot(x - a[0] - ab[0] * t, y - a[1] - ab[1] * t))
    return d


def dans(x, y, P):
    o = np.zeros(x.shape, bool)
    for a, b in zip(P, np.roll(P, -1, 0)):
        m = ((a[1] > y) != (b[1] > y))
        with np.errstate(divide="ignore", invalid="ignore"):
            o ^= m & (x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0])
    return o


CS = C[::6]
def dist_cote(x, y):
    d = dist_poly(x, y, CS)
    return np.where(dans(x, y, CS), d, -d)


# ---- plan garde : village, port, phare a l'ouest, chapelle a l'est, sommet au nord
PLATS = [((25, -82), 66, 5.6), ((-270, 55), 15, 27.0), ((247, 52), 27, 19.0), ((-72, 70), 15, 50.0)]
CHEMINS = [[(2, -128), (20, -121), (26, -104), (27, -86)], [(27, -86), (20, -40), (-15, -4)], [(-15, -4), (-70, -18), (-140, 0), (-205, 22), (-270, 55)], [(-15, -4), (-58, 2), (-104, 24), (-128, 62), (-116, 100), (-84, 112), (-50, 100), (-42, 74), (-60, 56), (-72, 70)], [(20, -40), (80, -22), (140, 14), (200, 24), (247, 52)]]
CH = [catmull_ouvert for catmull_ouvert in []]


def lisse(P, n=14):
    P = np.array(P, float); P = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); r = []
    for i in range(1, len(P) - 2):
        for k in range(n):
            t = k / n; p0, p1, p2, p3 = P[i - 1:i + 3]
            r.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    return np.array(r + [P[-2]])


CH = [lisse(c) for c in CHEMINS]
COLLINES = [((-72, 70), 120, 34, 1.6), ((-72, 70), 70, 10, 1.4), ((-190, 66), 78, 15, 1.3), ((-235, -20), 60, 9, 1.4), ((110, 92), 84, 24, 1.4), ((180, 110), 50, 12, 1.2), ((118, -62), 58, 13, 1.3), ((-120, -70), 66, 13, 1.3), ((10, 112), 62, 13, 1.4), ((300, 40), 44, 6, 1.3), ((-20, 40), 46, -3, 1.2)]


def falaise(x, y):
    abri = 1 - st(46, 118, np.hypot(x, y + 146))
    o = 9 + 13 * st(-60, -260, x) + 12 * st(20, 150, y) + 4 * st(150, 320, x)
    o = np.clip(o, 8, 30) + 3.5 * (bruit(x * 0.021, y * 0.021, 5) - 0.5) * 2
    return o * (1 - abri), abri


def relief_brut(x, y, d):
    hf, abri = falaise(x, y)
    plage = np.minimum(np.maximum(d, 0) * 0.085, 3.6) + 5.0 * st(30, 62, d)
    h = hf + abri * plage
    h = h + (1 - abri) * 2.5 * st(10, 60, d) + 2.5 * st(60, 130, d)
    m = st(14, 60, d)
    for (c, r, a, p) in COLLINES:
        wx = x + 14 * (bruit(x * 0.02, y * 0.02, 21) - 0.5); wy = y + 14 * (bruit(x * 0.02, y * 0.02, 22) - 0.5)
        t = np.clip(1 - np.hypot(wx - c[0], wy - c[1]) / r, 0, 1)
        h = h + a * t ** p * (3 - 2 * t) / (3 - 2) * 0.62 * m * (1 - 0.8 * abri)
    # ressauts : le relief tient par paliers, adoucis, ou la roche perce
    pal = 7.0; q = h / pal + 0.35 * (fbm(x * 0.018, y * 0.018, 31) - 0.5); f = q - np.floor(q)
    cran = st(0.60, 0.84, f) - f
    h = h + pal * 0.62 * cran * st(26, 90, d) * st(0.42, 0.62, fbm(x * 0.012, y * 0.012, 33)) * (1 - abri)
    return h + 0.9 * (fbm(x * 0.05, y * 0.05, 41) - 0.5) * st(4, 24, d)


NOEUDS = {(-15, -4): 14.0, (20, -40): 7.4}


def poser_plats(h, x, y, d):
    for (c, r, z) in PLATS:
        k = (1 - st(r * 0.58, r * 1.25, np.hypot(x - c[0], y - c[1]))) * st(0, 13, d)
        h = h * (1 - k) + z * k
    return h


def profil(P):
    """Altitude le long d'un chemin : calee aux noeuds et sur les plats, pente constante entre deux."""
    d = np.maximum(dist_cote(P[:, 0], P[:, 1]), 0)
    z = poser_plats(relief_brut(P[:, 0], P[:, 1], d), P[:, 0], P[:, 1], d)
    fixe = np.zeros(len(P), bool); fixe[0] = fixe[-1] = True
    for (c, r, zz) in PLATS:
        q = np.hypot(P[:, 0] - c[0], P[:, 1] - c[1]) < r * 0.58; z = np.where(q, zz, z); fixe |= q
    for (c, zz) in NOEUDS.items():
        q = np.argmin(np.hypot(P[:, 0] - c[0], P[:, 1] - c[1]))
        if np.hypot(P[q, 0] - c[0], P[q, 1] - c[1]) < 2:
            z[q] = zz; fixe[q] = True
    u = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))])
    z = np.interp(u, u[fixe], z[fixe])
    for _ in range(12):
        z[1:-1] = np.where(fixe[1:-1] & (np.arange(1, len(z) - 1) > len(z)), z[1:-1], (z[:-2] + 2 * z[1:-1] + z[2:]) / 4)
    return z


PROFILS = [profil(P) for P in CH]


def relief(x, y, d):
    h = poser_plats(relief_brut(x, y, d), x, y, d)
    for P, pr in zip(CH, PROFILS):
        dd = np.full(x.shape, 1e9); zz = np.zeros(x.shape)
        for a, b, za, zb in zip(P[:-1], P[1:], pr[:-1], pr[1:]):
            ab = b - a; t = np.clip(((x - a[0]) * ab[0] + (y - a[1]) * ab[1]) / (ab @ ab + 1e-9), 0, 1)
            e = np.hypot(x - a[0] - ab[0] * t, y - a[1] - ab[1] * t)
            zz = np.where(e < dd, za + (zb - za) * t, zz); dd = np.minimum(dd, e)
        k = 1 - st(2.8, 14.0, dd)
        h = h * (1 - k) + (zz - 0.12) * k
    return h


def dchemin(x, y):
    return np.min([dist_poly(x, y, P, False) for P in CH], 0)


# ---------------------------------------------------------------- dessus : grille serree, decoupee a la cote
PAS = 2.6
gx = np.arange(-340, 362, PAS); gy = np.arange(-196, 206, PAS)
X, Y = np.meshgrid(gx, gy); X = X + (rng.random(X.shape) - .5) * 0.5; Y = Y + (rng.random(Y.shape) - .5) * 0.5
Dg = dist_cote(X, Y)
REC = 2.0      # recul du dessus par rapport au pied de falaise
hf0, ab0 = falaise(X, Y)
Z = relief(X, Y, np.maximum(Dg, 0))
Z = np.where(Dg < 0, np.maximum(Dg * 0.10, -5), Z)
nx = len(gx); ny = len(gy)
V = [np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)]
lim = np.where(ab0 > 0.55, -40.0, 7.0)
ok = (Dg > lim)
F = []
idx = np.arange(nx * ny).reshape(ny, nx)
for j in range(ny - 1):
    for i in range(nx - 1):
        if ok[j, i] and ok[j, i + 1] and ok[j + 1, i] and ok[j + 1, i + 1]:
            F.append((idx[j, i], idx[j, i + 1], idx[j + 1, i + 1], idx[j + 1, i]))
Vt = V[0]


def maillage(nom, v, f, lissee=True):
    me = bpy.data.meshes.new(nom); me.from_pydata([tuple(p) for p in v], [], [tuple(int(q) for q in t) for t in f])
    me.validate(); me.update()
    for p in me.polygons:
        p.use_smooth = lissee
    o = bpy.data.objects.new(nom, me); bpy.context.scene.collection.objects.link(o); return o


bpy.ops.wm.read_factory_settings(use_empty=True)
sol = maillage("sol", Vt, F)
# ---------------------------------------------------------------- falaises : ruban sculpte en blocs, bancs et colonnes casses
n = len(C)
T = np.roll(C, -1, 0) - np.roll(C, 1, 0); T /= np.hypot(*T.T)[:, None]
N = np.stack([T[:, 1], -T[:, 0]], 1)
e = C + N * 2
if dans(e[:, 0], e[:, 1], CS).mean() > 0.5:
    N = -N      # vers le large
for _ in range(10):
    N = (np.roll(N, 1, 0) + N * 2 + np.roll(N, -1, 0)); N /= np.hypot(*N.T)[:, None]
hf, ab = falaise(C[:, 0], C[:, 1])
B = C - N * 2.6
ztop = relief(B[:, 0], B[:, 1], np.maximum(dist_cote(B[:, 0], B[:, 1]), 0.5))
s = np.arange(n) * 1.1
SUP = [(1.2, 0.0), (3.2, 0.05), (6.0, 0.05), (9.5, 0.04), (13.0, -0.5)]      # levre d'herbe : le ruban rentre sous le dessus
NF = 34


def taille(s_, z_):
    """Blocs de falaise : cellules de 8 x 4,5 m, chacune avance, penche et s'arrondit ; fissures profondes entre elles."""
    u, v_ = s_ / 8.5 + 0.9 * (bruit(s_ * 0.03, z_ * 0.05, 201) - .5), z_ / 4.6 + 0.8 * (bruit(s_ * 0.025, z_ * 0.02 + 7, 202) - .5) + s_ * 0.006
    iu, iv = np.floor(u), np.floor(v_); m1 = np.full(u.shape, 9.0); m2 = m1.copy(); cu = u * 0; cv = u * 0; du = u * 0; dv = u * 0
    for a_ in (-1, 0, 1):
        for b_ in (-1, 0, 1):
            x_, y_ = iu + a_, iv + b_
            px = x_ + 0.15 + 0.7 * hach(x_, y_, 211); py = y_ + 0.15 + 0.7 * hach(x_, y_, 212)
            d_ = np.maximum(np.abs(u - px) * 1.0 + 0.25 * np.abs(v_ - py), np.abs(v_ - py) * 1.15 + 0.2 * np.abs(u - px))      # plutot carres
            q = d_ < m1; m2 = np.where(q, m1, np.minimum(m2, d_)); cu = np.where(q, x_, cu); cv = np.where(q, y_, cv); du = np.where(q, u - px, du); dv = np.where(q, v_ - py, dv); m1 = np.where(q, d_, m1)
    bord = m2 - m1
    av = (hach(cu, cv, 221) - .5) * 2.6 + (hach(cu, cv * 0, 222) - .5) * 1.4
    tu, tv = (hach(cu, cv, 223) - .5) * 2.2, (hach(cu, cv, 224) - .62) * 1.9
    return av + tu * du + tv * dv - 1.5 * (1 - st(0.0, 0.22, bord)) - 0.25 * m1 ** 2, bord, hach(cu, cv, 225)


rows, tons = [], []
for k in range(NF):
    t = k / (NF - 1)
    z = -4.0 + (ztop + 4.0) * t
    q, bd, ton = taille(s, z)
    grand = 7.0 * (fbm(s * 0.011, s * 0 + 9, 71, 3) - 0.5) + 2.4 * (fbm(s * 0.05, z * 0.04, 72, 2) - .5)
    grotte = -4.0 * st(0.60, 0.80, bruit(s * 0.024, s * 0 + 4, 81)) * (1 - st(1.0, 7.5, np.abs(z - 1.5)))
    surpl = 1.1 * st(0.55, 0.9, t) * (1 - st(0.93, 1.0, t))
    talus = 4.2 * (1 - t) ** 2.4
    fin = st(0.90, 1.0, t)
    pr = (q + grand + talus + grotte + surpl) * (1 - 0.75 * fin) * (1 - st(0.25, 0.75, ab)) - 1.2 * fin
    p = C + N * pr[:, None]
    rows.append(np.stack([p[:, 0], p[:, 1], z - 0.35 * fin * (1 - t)], 1)); tons.append(ton)
for (rec, dz) in SUP:
    p = C - N * (1.2 + rec)[..., None] if False else C - N * (1.2 + rec)
    zz = relief(p[:, 0], p[:, 1], np.maximum(dist_cote(p[:, 0], p[:, 1]), 0.5)) + dz
    if rec < 2:
        zz = np.minimum(zz, ztop + 0.25)
    rows.append(np.stack([p[:, 0], p[:, 1], zz], 1)); tons.append(np.full(n, 0.5))
NR = len(rows)
v = np.concatenate(rows)
f = []
for k in range(NR - 1):
    for i in range(n):
        if ab[i] > 0.75:
            continue
        j = (i + 1) % n
        f.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
TON = np.concatenate(tons)
fal = maillage("falaise", v, f, True)
bpy.context.view_layer.objects.active = fal; fal.select_set(True)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
# sens : les faces doivent regarder le large
me = fal.data
so = sum(Vector((N[p.vertices[0] % n][0], N[p.vertices[0] % n][1], 0)).dot(p.normal) for p in me.polygons[:4000])
if so < 0:
    me.flip_normals()
for e_ in me.edges:
    e_.use_edge_sharp = False
me.set_sharp_from_angle(angle=math.radians(38)) if hasattr(me, 'set_sharp_from_angle') else None
# ---------------------------------------------------------------- couleurs d'essai (la vraie peinture viendra ensuite)


def couleurs(o, fn):
    me = o.data; at = me.color_attributes.new("c", "FLOAT_COLOR", "POINT")
    co = np.array([v.co[:] for v in me.vertices]); no = np.array([v.normal[:] for v in me.vertices])
    c = fn(co, no); at.data.foreach_set("color", np.hstack([c, np.ones((len(c), 1))]).astype("f4").ravel())
    m = bpy.data.materials.new(o.name); m.use_nodes = True; nt = m.node_tree; a = nt.nodes.new("ShaderNodeVertexColor"); a.layer_name = "c"; b = nt.nodes["Principled BSDF"]
    nt.links.new(a.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .95; b.inputs["Specular IOR Level"].default_value = 0.05; o.data.materials.append(m)


def csol(p, n_):
    x, y, z = p.T; g = fbm(x * 0.02, y * 0.02, 91)[:, None]; g2 = fbm(x * 0.11, y * 0.11, 92)[:, None]
    c = np.array([.06, .17, .05]) * (1 - st(.4, .6, g)) + np.array([.17, .31, .05]) * st(.4, .6, g)
    c = c + (np.array([.34, .38, .08]) - c) * (st(.52, .66, g2) * 0.7)
    roc = st(0.10, 0.24, 1 - n_[:, 2])[:, None]; c = c + (np.array([.40, .34, .29]) * (0.75 + 0.5 * bruit(x * 0.3, z * 0.9, 93))[:, None] - c) * roc
    _, a = falaise(x, y); d = dist_cote(x, y)
    sa = (st(0.3, 0.7, a) * (1 - st(2.6, 4.4, z)))[:, None]; c = c + (np.array([.72, .56, .34]) - c) * sa
    ch = (1 - st(1.7, 2.5, dchemin(x, y) + 0.9 * (bruit(x * 0.5, y * 0.5, 94) - .5)))[:, None]; c = c + (np.array([.44, .32, .19]) - c) * ch * (1 - sa)
    return np.clip(c, 0, 1)


def cfal(p, n_):
    x, y, z = p.T; zb = z / 3.3; b = hach(np.floor(zb + 0.4 * bruit(x * .05, y * .05, 52)), np.floor(x / 9) + np.floor(y / 9) * 7, 95)
    c = np.array([.30, .26, .27]) + np.array([.26, .20, .13]) * b[:, None]
    c = c * (0.72 + 0.42 * st(-2, 22, z))[:, None]; c = c + (np.array([.10, .12, .07]) - c) * ((1 - st(0.2, 1.8, z)) * 0.8)[:, None]
    c = c + (np.array([.16, .28, .06]) - c) * (st(0.45, 0.8, n_[:, 2]) * 0.85)[:, None]
    return np.clip(c, 0, 1)


couleurs(sol, csol); couleurs(fal, cfal)
print("ILE sol", len(sol.data.polygons) * 2, "triangles ; falaise", len(fal.data.polygons) * 2, "; hauteur max %.1f" % Z[Dg > 5].max())
for (c, r, z) in PLATS:
    q = np.hypot(X - c[0], Y - c[1]) < r * 0.5
    print("PLAT", c, "ecart %.2f m" % (Z[q].max() - Z[q].min()), "altitude %.2f" % Z[q].mean())
for k, P in enumerate(CH):
    z = relief(P[:, 0], P[:, 1], np.maximum(dist_cote(P[:, 0], P[:, 1]), 0)); L = np.hypot(*np.diff(P, axis=0).T)
    print("CHEMIN", k, "longueur %.0f m, pente max %.0f %%" % (L.sum(), 100 * np.max(np.abs(np.diff(z)) / np.maximum(L, .3))))
def masques(o, est_falaise):
    me = o.data; co = np.array([v_.co[:] for v_ in me.vertices]); no = np.array([v_.normal[:] for v_ in me.vertices]); x, y, z = co.T
    _, a_ = falaise(x, y)
    sa = st(0.3, 0.7, a_) * (1 - st(2.8, 4.6, z + 1.2 * (bruit(x * .2, y * .2, 301) - .5)))
    ch = 1 - st(1.5, 2.6, dchemin(x, y)); ro = st(0.12, 0.26, 1 - no[:, 2]) if not est_falaise else st(0.25, 0.5, 1 - no[:, 2])
    at = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); at.data.foreach_set("color", np.stack([sa, ch * (1 - sa), ro, np.ones(len(x))], 1).astype("f4").ravel()); me.color_attributes.active_color = at


masques(sol, False); masques(fal, True)
for o in (sol, fal):
    for m_ in list(o.data.materials):
        pass
TM = 2048; ECH = 800.0
u_ = (np.arange(TM) + .5) / TM * ECH - ECH / 2
MX, MY = np.meshgrid(u_, u_)
MX = -MX; MY = -MY      # repere Unity : x -> -x, z -> -y
dc = dist_cote(MX[::4, ::4], MY[::4, ::4]); dc = np.kron(dc, np.ones((4, 4)))
dp = np.full(MX.shape, 99.0)
pr_ = np.zeros(MX.shape, bool)
for P in CH:
    for a, b in zip(P[:-1], P[1:]):
        x0, x1 = min(a[0], b[0]) - 9, max(a[0], b[0]) + 9; y0, y1 = min(a[1], b[1]) - 9, max(a[1], b[1]) + 9
        m_ = (MX > x0) & (MX < x1) & (MY > y0) & (MY < y1)
        ab_ = b - a; X_, Y_ = MX[m_], MY[m_]; t_ = np.clip(((X_ - a[0]) * ab_[0] + (Y_ - a[1]) * ab_[1]) / (ab_ @ ab_ + 1e-9), 0, 1)
        dp[m_] = np.minimum(dp[m_], np.hypot(X_ - a[0] - ab_[0] * t_, Y_ - a[1] - ab_[1] * t_))
_, am = falaise(MX, MY)
im = np.stack([np.clip(dp / 8, 0, 1), np.clip((dc + 60) / 120, 0, 1), am, np.ones_like(dp)], -1).astype("f4")
img = bpy.data.images.new("masque", TM, TM, float_buffer=False); img.colorspace_settings.name = "Non-Color"; img.pixels.foreach_set(im.ravel())
import os as _os
img.filepath_raw = _os.path.join(_os.path.dirname(SORTIE), "..", "Assets", "Textures", "masque_ile_lumiere.png"); img.file_format = "PNG"; img.save()
bpy.ops.object.select_all(action="DESELECT")
for o in (sol, fal):
    o.select_set(True)
import os
DFBX = os.path.join(os.path.dirname(SORTIE), "..", "Assets", "Modeles", "ile.fbx")
bpy.ops.export_scene.fbx(filepath=DFBX, use_selection=True, object_types={"MESH"}, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y", bake_space_transform=True, mesh_smooth_type="OFF", colors_type="LINEAR", prioritize_active_color=True, bake_anim=False)
bpy.ops.wm.save_as_mainfile(filepath=SORTIE)
# ---------------------------------------------------------------- images
sc = bpy.context.scene
bpy.ops.mesh.primitive_plane_add(size=4000); me_ = bpy.context.object; m = bpy.data.materials.new("mer"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (.02, .25, .38, 1); b.inputs["Roughness"].default_value = .35; me_.data.materials.append(m)
bpy.ops.mesh.primitive_cylinder_add(radius=.3, depth=1.77, location=(27, -86, 8.9)); bpy.context.object.data.materials.append(bpy.data.materials.new("repere"))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; nb = w.node_tree.nodes.get("Background") or w.node_tree.nodes.new("ShaderNodeBackground"); ow = w.node_tree.nodes.get("World Output") or w.node_tree.nodes.new("ShaderNodeOutputWorld"); w.node_tree.links.new(nb.outputs[0], ow.inputs[0]); nb.inputs[0].default_value = (.36, .56, .85, 1); nb.inputs[1].default_value = .75
su = bpy.data.lights.new("s", "SUN"); su.energy = 3.6; su.color = (1, .92, .78); su.angle = .01; so_ = bpy.data.objects.new("s", su); so_.rotation_euler = (math.radians(50), 0, math.radians(-40)); sc.collection.objects.link(so_)
sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32; sc.render.resolution_x, sc.render.resolution_y = 1280, 720; sc.view_settings.view_transform = "Standard"
for (nom, p, c, l) in (("ensemble", (150, -520, 210), (0, 0, 5), 30), ("falaise_ouest", (-420, -70, 16), (-285, 40, 16), 30), ("village", (70, -190, 22), (10, -20, 18), 26), ("nord", (-60, 330, 60), (-40, 90, 20), 28), ("sentier", (24, -60, 10.6), (-50, 40, 34), 24), ("anse", (4, -215, 12), (10, -90, 8), 24)):
    cam = bpy.data.cameras.new(nom); cam.lens = l; cam.clip_end = 5000; co = bpy.data.objects.new(nom, cam); sc.collection.objects.link(co); co.location = p; co.rotation_euler = (Vector(c) - Vector(p)).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.filepath = REN + "/ile_" + nom + ".png"; bpy.ops.render.render(write_still=True)
print("FIN")
