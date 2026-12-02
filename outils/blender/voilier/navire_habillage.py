# Formes du navire remontées au niveau : château arrière bombé, tableau à fronton et trois fenêtres, préceintes et lisses
# épaisses, herpes sous le goéland, manchons de mât. Posé sur navire_peint.glb sans toucher ponts, postes ni collisions.
#   blender.exe --background --factory-startup --python navire_habillage.py -- <navire_peint.glb> <sortie.glb>
import math
import random
import sys

import bmesh
import bpy
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

SRC, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
V = lambda x, y, z: Vector((x, y, z))
R = random.Random(12)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
vs, fs = [], []
for o in bpy.context.scene.objects:
    if o.type == "MESH" and o.name == "voilier_navire_coque":
        vs += [o.matrix_world @ v.co for v in o.data.vertices]; fs += [tuple(p.vertices) for p in o.data.polygons]
BV = BVHTree.FromPolygons(vs, fs)
AXES = {}
for n_ in ("grand", "misaine", "tapecul"):
    l = [o.matrix_world @ v.co for o in bpy.data.objects if o.name in ("mat_%s_bas" % n_,) for v in o.data.vertices]
    def au(z, l=l):
        q = sorted(l, key=lambda p: abs(p.z - z))[:16]
        c = Vector((sum(p.x for p in q), sum(p.y for p in q), sum(p.z for p in q))) / len(q)
        return c, max(math.hypot(p.x - c.x, p.y - c.y) for p in q)
    zs_ = sorted({round(p.z, 1) for p in l})
    AXES[n_] = [(p, r) for p, r in (au(z) for z in (zs_[0] + 0.1, zs_[-1] - 0.1))]
    print("AXE", n_, AXES[n_])
GUIS = {}
for n_ in ("grand", "misaine", "tapecul"):
    o = bpy.data.objects["gui_" + n_]; l = [v.co.copy() for v in o.data.vertices]
    a = min(l, key=lambda p: p.y).y; b = max(l, key=lambda p: p.y).y
    moy = lambda y_: sum((p for p in l if abs(p.y - y_) < 0.25), Vector()) / max(1, len([p for p in l if abs(p.y - y_) < 0.25]))
    GUIS[n_] = (moy(b), moy(a))


def brut(y, z):
    h = BV.ray_cast(V(8, y, z), V(-1, 0, 0))
    return h[0].x if h[0] else None


_c = {}


def coque(y, z):
    """Demi-largeur lissée de la coque."""
    k = (round(y, 2), round(z, 2))
    if k not in _c:
        l = [q for q in (brut(y + dy, z) for dy in (-0.5, -0.25, 0, 0.25, 0.5)) if q]
        _c[k] = sorted(l)[len(l) // 2] if l else 0.15
    return _c[k]


def haut(y):      # dessus du pavois
    z = 2.5
    for k in range(60):
        if brut(y, 2.5 + k * 0.05):
            z = 2.5 + k * 0.05
    return z


MAT, FA = {}, []
VE = []


def face(l, mat):
    FA.append((tuple(l), mat))


def loft(secs, mat, ferme=True):
    n, b = len(secs[0]), len(VE)
    for s in secs:
        VE.extend(s)
    for i in range(len(secs) - 1):
        for j in range(n):
            a, c = b + i * n + j, b + i * n + (j + 1) % n
            face((a, c, c + n, a + n), mat)
    if ferme:
        face(range(b + n - 1, b - 1, -1), mat); face(range(b + (len(secs) - 1) * n, b + len(secs) * n), mat)


def ruban(pts, hors, haut_, w, h, mat, r=0.35):
    """Pièce de bois le long de pts : w vers le dehors, h en hauteur, arêtes rondes, bouts amincis."""
    secs = []
    for k, p in enumerate(pts):
        q = min(1.0, 0.35 + 0.65 * min(k, len(pts) - 1 - k) / 1.5)
        o, u = hors[k], haut_[k]
        e = 1 + 0.05 * math.sin(k * 1.7)
        secs.append([p + o * (w * a * q * e) + u * (h * 0.5 * c * q) for (a, c) in ((-0.5, -1), (0.6, -1), (1 - r * 0.3, -0.8), (1, -0.4), (1, 0.4), (1 - r * 0.3, 0.8), (0.6, 1), (-0.5, 1))])
    loft(secs, mat)


def deux(f):
    for s in (-1, 1):
        f(s)


sx = lambda s, p: V(s * p.x, p.y, p.z)
Ys = lambda a, b, n: [a + (b - a) * k / n for k in range(n + 1)]
# ------------------------------------------------------------------ préceintes : trois bandes épaisses, de l'étambot à l'étrave
for (z0, w, h, mat) in ((2.05, 0.16, 0.30, "ocre"), (2.62, 0.14, 0.24, "bois")):
    def f(s):
        ys = Ys(-12.6, 10.4, 60)
        tz = lambda y: z0 + 0.5 * max(0, (y - 2) / 9) ** 2 + 0.45 * max(0, (-y - 4) / 9) ** 2
        ruban([V(s * (coque(y, tz(y)) + 0.0), y, tz(y)) for y in ys], [V(s, 0, 0)] * 61, [V(0, 0, 1)] * 61, w, h, mat)
    deux(f)
# ------------------------------------------------------------------ lisse du pavois, ronde et épaisse
hy = {}


def zl(y):
    k = round(y, 1)
    if k not in hy:
        l = sorted(haut(k + d) for d in (-0.6, -0.3, 0, 0.3, 0.6)); hy[k] = l[2]
    return hy[k]


def f(s):
    ys = Ys(-6.1, 10.6, 44)
    ruban([V(s * (coque(y, zl(y) - 0.15) - 0.12), y, zl(y) + 0.02) for y in ys], [V(s, 0, 0)] * 45, [V(0, 0, 1)] * 45, 0.34, 0.2, "bois_neuf")
    for y in Ys(-5.6, 9.6, 14):      # jambettes extérieures, rondes
        if any(abs(y - q) < 0.9 for q in (-4.6,)) and s > 0:
            continue
        zt = zl(y) - 0.05
        pts = [V(s * (coque(y, z) + 0.01), y, z) for z in (2.2 + 0.12 * 0, 2.6, 3.0, 3.4, zt)]
        ruban(pts, [V(s, 0, 0)] * 5, [V(0, 1, 0)] * 5, 0.13, 0.24, "bois")


deux(f)
# ------------------------------------------------------------------ château arrière : bordés bombés, tonture, fin en volute
Y0, Y1 = -13.05, -6.3
lisse = lambda y: 6.35 + 0.95 * max(0.0, (Y1 - y) / (Y1 - Y0)) ** 1.6      # le haut remonte vers l'arrière


def peau(y, z):
    t = max(0.0, min(1.0, (z - 2.3) / 3.9))
    base = coque(max(-12.4, min(-6.6, y)), 2.3)
    ventre = 3.12 + 0.30 * math.sin(math.pi * min(1, t * 1.15) ** 0.8) - 0.12 * t * t
    k = min(1.0, t / 0.22); k = k * k * (3 - 2 * k)
    x = base + (max(ventre, base + 0.05) - base) * k
    ar = max(0.0, (-11.6 - y) / 1.45)      # l'arrière s'arrondit
    return x - 0.55 * ar ** 2.2


def f(s):
    n = 11
    for i in range(n):
        u0, u1 = i / n, (i + 1) / n
        sec = []
        sail = R.uniform(0.0, 0.035)
        avant = Y1 + (0.0 if i > 1 else 1.0)
        fin = avant - 0.35 * max(0, (i - 5) / 5) ** 2 * 1.2
        for y in Ys(Y0, fin, 18):
            zb = (2.36 + (lisse(y) - 2.36) * u0 + 0.012) if i else 1.95; zt = 2.36 + (lisse(y) - 2.36) * u1 - 0.012
            xb, xt, xm = peau(y, zb) + sail, peau(y, zt) + sail, peau(y, (zb + zt) / 2) + sail + 0.02
            if i == 0:      # le bas rejoint la coque
                xb = coque(max(-12.4, min(-5.4, y)), 1.95) + 0.03; xm = (xb + xt) / 2 - 0.02
            ep = 0.11
            sec.append([V(s * (xb - ep), y, zb), V(s * (xb - 0.03), y, zb), V(s * xb, y, zb + 0.04), V(s * xm, y, (zb + zt) / 2), V(s * xt, y, zt - 0.04), V(s * (xt - 0.03), y, zt), V(s * (xt - ep), y, zt)])
        loft(sec if s < 0 else [list(reversed(q)) for q in sec], "coque_verte" if i < 4 or i > 8 else "coque_blanche")
    for (u, w, h, mat) in ((0.365, 0.16, 0.26, "ocre"), (0.82, 0.15, 0.22, "ocre"), (1.0, 0.24, 0.26, "bois_neuf")):      # cordons
        ys = Ys(Y0 - 0.02, Y1 - (0.0 if u < 1 else 0.45), 24)
        ruban([V(s * (peau(y, 2.36 + (lisse(y) - 2.36) * u) - (0.06 if u == 1 else 0)), y, 2.36 + (lisse(y) - 2.36) * u) for y in ys], [V(s, 0, 0)] * 25, [V(0, 0, 1)] * 25, w, h, mat)
    for y in Ys(Y0 + 0.75, Y1 - 0.3, 4):      # pilastres
        zs = [2.4 + (lisse(y) - 2.4) * q for q in (0.36, 0.42, 0.55, 0.7, 0.85, 0.98)]
        ruban([V(s * (peau(y, z) + 0.05), y, z) for z in zs], [V(s, 0, 0)] * 6, [V(0, 1, 0)] * 6, 0.16, 0.3, "ocre")
    c = V(s * (peau(Y1, 5.6) - 0.02), Y1 + 0.02, 5.75)      # volute de l'avant du château
    pts, ray = [], []
    for k in range(26):
        a = -0.4 + k * 0.33; r = 0.62 * (1 - k / 29)
        pts.append(c + V(0, 0.15 + r * math.sin(a) * 0.9, 0.25 + r * math.cos(a) * 0.9)); ray.append(0.15 * (1 - k / 40))
    tube(pts, ray, "ocre")
    ruban([V(s * peau(Y1, z), Y1 + 0.02 + 0.5 * max(0, (4.4 - z) / 2.0) ** 2, z) for z in (2.5, 3.0, 3.5, 4.0, 4.6, 5.2, 5.8)], [V(s, 0, 0)] * 7, [V(0, 1, 0)] * 7, 0.18, 0.34, "bois_neuf")


def tube(pts, ray, mat, n=8):
    secs = []
    for k, p in enumerate(pts):
        d = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
        a = d.cross(V(1, 0, 0)) if abs(d.x) < 0.8 else d.cross(V(0, 0, 1)); a.normalize(); b = d.cross(a)
        r = ray[k] if isinstance(ray, list) else ray
        secs.append([p + (a * math.cos(q) + b * math.sin(q)) * r for q in [math.tau * j / n for j in range(n)]])
    loft(secs, mat)


deux(f)
# ------------------------------------------------------------------ tableau : planches cintrées, fronton, trois fenêtres éclairées
YT = -13.18
cren = lambda x: YT - 0.22 * (1 - (x / 2.6) ** 2)      # le tableau bombe vers l'arrière
bord = lambda z: (2.0 + (peau(Y0, 3.2) - 2.0) * max(0.0, (z - 2.0) / 1.2) if z < 3.2 else peau(Y0, z) if z < 6.8 else peau(Y0, 6.8) * math.sqrt(max(0.02, 1 - ((z - 6.8) / 1.35) ** 2)))
z = 2.1
k = 0
while z < 8.0:
    h = min(R.uniform(0.3, 0.4), 8.02 - z)
    b0, b1 = bord(z) - 0.02, bord(z + h - 0.02) - 0.02
    sec = []
    sail = R.uniform(0, 0.03)
    for q in range(13):
        u = -1 + 2 * q / 12
        x0, x1 = u * b0, u * b1
        sec.append([V(x0, cren(x0) + 0.12, z), V(x0, cren(x0) - sail + 0.02, z), V(x0, cren(x0) - sail, z + 0.04), V(x1, cren(x1) - sail, z + h - 0.06), V(x1, cren(x1) - sail + 0.02, z + h - 0.02), V(x1, cren(x1) + 0.12, z + h - 0.02)])
    loft(sec, "coque_verte" if z < 3.5 or z > 6.2 else "coque_blanche")
    z += h; k += 1
fr = [V(-bord(6.2), cren(2.6), 6.2)] + [V(math.copysign(peau(Y0, 6.8), math.cos(a)) * abs(math.cos(a)), cren(peau(Y0, 6.8) * math.cos(a)), 6.8 + 1.35 * math.sin(a)) for a in [math.pi - math.pi * q / 22 for q in range(23)]] + [V(bord(6.2), cren(2.6), 6.2)]
tube(fr, 0.17, "ocre", 10)
for zz, w, h in ((3.5, 0.2, 0.28), (6.15, 0.2, 0.26), (2.3, 0.16, 0.26)):
    ys = [-1 + 2 * q / 16 for q in range(17)]
    ruban([V(u * (bord(zz) - 0.02), cren(u * 2.6), zz) for u in ys], [V(0, -1, 0)] * 17, [V(0, 0, 1)] * 17, w, h, "ocre")
for cx, l, zb, zt in ((0.0, 0.62, 3.85, 5.5), (-1.62, 0.5, 3.85, 5.3), (1.62, 0.5, 3.85, 5.3)):
    yy = cren(cx) - 0.05
    arc = [V(cx - l, yy, zb)] + [V(cx + l * math.cos(a), yy, zt - l * 0.7 + l * 0.7 * math.sin(a) + 0.0) for a in [math.pi - math.pi * q / 12 for q in range(13)]] + [V(cx + l, yy, zb)]
    n0 = len(VE); VE.extend([p + V(0, -0.01, 0) for p in arc]); VE.extend([p + V(0, 0.05, 0) for p in arc])
    m = len(arc)
    face(range(n0, n0 + m), "vitre"); face(range(n0 + 2 * m - 1, n0 + m - 1, -1), "vitre")
    for j in range(m):
        face((n0 + j, n0 + (j + 1) % m, n0 + m + (j + 1) % m, n0 + m + j), "vitre")
    tube(arc + [arc[0]], 0.12, "ocre", 8)
    tube([V(cx, yy - 0.03, zb), V(cx, yy - 0.03, zt)], 0.05, "ocre", 6); tube([V(cx - l, yy - 0.03, (zb + zt) / 2), V(cx + l, yy - 0.03, (zb + zt) / 2)], 0.05, "ocre", 6)
    ruban([V(cx - l - 0.2 + (2 * l + 0.4) * q / 6, yy - 0.02, zb - 0.12) for q in range(7)], [V(0, -1, 0)] * 7, [V(0, 0, 1)] * 7, 0.26, 0.2, "bois_neuf")
# soleil levant d'écailles au fronton : rayons en pétales, un motif à nous
for q in range(9):
    a = math.pi * (q + 0.5) / 9
    d, p = V(math.cos(a), 0, math.sin(a)), V(0, 0, 6.5)
    lat = V(-math.sin(a), 0, math.cos(a))
    secs = []
    L_ = 0.95 + 0.12 * (q % 2)
    for (t, w, e) in ((0.3, 0.05, 0.05), (0.45, 0.13, 0.11), (0.75, 0.19, 0.14), (0.95, 0.12, 0.08), (1.0, 0.03, 0.03)):
        c = p + d * (t * L_); c.y = cren(c.x)
        secs.append([c + lat * w * u + V(0, -e * v_, 0) for (u, v_) in ((-1, -0.4), (-1, 0.3), (-0.5, 0.9), (0, 1), (0.5, 0.9), (1, 0.3), (1, -0.4))])
    loft(secs, "goeland" if q % 2 else "ocre")
tube([V(0.34 * math.cos(a), cren(0) - 0.05, 6.5 + 0.34 * math.sin(a)) for a in [math.pi * q / 12 for q in range(13)]], 0.11, "ocre", 8)


def f(s):      # grosses lanternes de poupe
    c = V(s * 2.2, YT + 0.1, 7.95)
    tube([c + V(0, 0, -0.5), c + V(0, -0.12, -0.2), c], [0.1, 0.08, 0.07], "metal")
    tube([c, c + V(0, 0, 0.06), c + V(0, 0, 0.1)], [0.2, 0.28, 0.24], "ocre", 8)
    tube([c + V(0, 0, 0.1), c + V(0, 0, 0.38), c + V(0, 0, 0.62)], [0.2, 0.25, 0.2], "vitre", 8)
    for j in range(6):
        a = math.tau * j / 6
        tube([c + V(0.22 * math.cos(a), 0.22 * math.sin(a), 0.1), c + V(0.275 * math.cos(a), 0.275 * math.sin(a), 0.38), c + V(0.22 * math.cos(a), 0.22 * math.sin(a), 0.64)], 0.03, "metal", 5)
    tube([c + V(0, 0, 0.62), c + V(0, 0, 0.68), c + V(0, 0, 0.82), c + V(0, 0, 0.95), c + V(0, 0, 1.08)], [0.3, 0.3, 0.17, 0.06, 0.02], "ocre", 8)


deux(f)


# ------------------------------------------------------------------ étrave : herpes courbes sous le goéland
def f(s):
    for (za, zb, w) in ((2.2, 2.75, 0.15),):
        pts = []
        for q in range(13):
            t = q / 12; y = 9.6 + 4.6 * t
            x = (coque(9.6, za) + 0.04) * (1 - t) ** 1.25 + 0.2
            pts.append(V(s * x, y, za + (zb - za) * t * t - 0.22 * math.sin(math.pi * t)))
        ruban(pts, [V(s, 0.2, 0).normalized()] * 13, [V(0, 0, 1)] * 13, w, 0.26, "ocre")
    o = V(s * (coque(9.9, 3.3) + 0.06), 9.9, 3.45)      # bossoir : gros bois sculpté
    tube([V(s * (coque(9.4, 3.5) - 0.2), 9.4, 3.95), o + V(s * 0.1, 0.1, 0.35), o + V(s * 0.6, 0.35, 0.3)], [0.17, 0.17, 0.14], "bois_neuf", 8)


deux(f)
# ------------------------------------------------------------------ mâts : pied évasé, colliers, cercles de fer
for n_, z0 in (("grand", 2.9), ("misaine", 2.9), ("tapecul", 6.25)):
    (pa, ra), (pb, rb) = AXES[n_]
    m = lambda z: pa.lerp(pb, (z - pa.z) / (pb.z - pa.z))
    rr = lambda z: min(0.5, ra + (rb - ra) * (z - pa.z) / (pb.z - pa.z)) if ra < 0.75 else 0.42
    r = max(0.3, min(0.46, rr(z0)))
    n0 = [(z0 - 0.02, r + 0.3), (z0 + 0.12, r + 0.32), (z0 + 0.22, r + 0.17), (z0 + 0.5, r + 0.05), (z0 + 0.62, r + 0.08), (z0 + 0.74, r + 0.05), (z0 + 0.8, r - 0.05)]
    tube([m(q) for q, _ in n0], [w for _, w in n0], "bois_neuf", 14)
print("HABILLAGE", len(FA))


def serre(n_):
    """Voile serrée sur le gui : gros boudin de toile à plis, pris dans des garcettes."""
    g0, g1 = GUIS[n_]
    secs = []
    N_ = 34
    for k in range(N_ + 1):
        u = k / N_
        c = g0.lerp(g1, 0.04 + 0.92 * u)
        lie = abs(math.sin(math.pi * u * 7)) ** 0.5      # étranglé à chaque garcette
        r = (0.2 + 0.2 * math.sin(math.pi * min(1, u * 1.25)) ** 0.6) * (0.78 + 0.3 * lie) * (0.45 if k in (0, N_) else 1)
        ring = []
        for j in range(14):
            a = math.tau * j / 14
            e = 1 + 0.10 * math.sin(a * 3 + u * 5) + 0.07 * math.sin(a * 5 - u * 17)
            ring.append(c + V(math.cos(a) * r * 0.85 * e, 0, 0.16 + r * 0.8 + math.sin(a) * r * 1.05 * e))
        secs.append(ring)
    loft(secs, "toile")
    for k in range(1, 7):
        u = k / 7; c = g0.lerp(g1, 0.04 + 0.92 * u); r = 0.33 * (0.75 + 0.4 * math.sin(math.pi * u))
        tube([c + V(math.cos(a) * r * 0.95, 0, 0.1 + r * 0.75 + math.sin(a) * r * 1.2) for a in [math.tau * q / 14 for q in range(15)]], 0.035, "cordage", 6)


# ------------------------------------------------------------------ proue : guibre (courbe pleine sous le goéland), jottereaux
for s_ in (0,):
    pts = [V(0, 11.2, 1.2), V(0, 11.9, 1.75), V(0, 12.6, 2.25), V(0, 13.4, 2.75), V(0, 14.2, 3.25), V(0, 14.9, 3.75)]
    secs = []
    for k, p in enumerate(pts):
        w = 0.24 - 0.025 * k; h = 0.75 - 0.09 * k
        secs.append([p + V(x * w, 0, z_ * h) for (x, z_) in ((-1, -0.5), (-0.6, -1), (0.6, -1), (1, -0.5), (1, 0.3), (0.5, 0.5), (-0.5, 0.5), (-1, 0.3))])
    loft(secs, "coque_verte")
    tube([p + V(0, 0.12, -0.62 + 0.07 * k) for k, p in enumerate(pts)], [0.15, 0.15, 0.14, 0.13, 0.12, 0.1], "ocre", 8)
# ------------------------------------------------------------------ le goéland : taillé plume par plume
def plume(base, bout, n_, w, ep, mat, creux=True):
    """Plume : deux pans de part et d'autre d'une nervure, bout arrondi, dos épais."""
    d = bout - base; L_ = d.length; d = d / L_; lat = n_.cross(d).normalized(); n_ = d.cross(lat).normalized()
    secs = []
    for (t, q) in ((0.0, 0.5), (0.18, 0.82), (0.45, 1.0), (0.7, 0.96), (0.88, 0.68), (0.97, 0.34), (1.0, 0.08)):
        c = base + d * (L_ * t) + n_ * (0.10 * L_ * t * t * 0.4)
        l = w * q; e = ep * (1 - 0.55 * t)
        secs.append([c + lat * l - n_ * e * 0.5, c + lat * l, c + lat * l * 0.55 + n_ * e * 0.75, c + lat * 0.14 * l + n_ * e * 0.45, c + n_ * e * 0.95, c - lat * 0.14 * l + n_ * e * 0.45, c - lat * l * 0.55 + n_ * e * 0.75, c - lat * l, c - lat * l - n_ * e * 0.5])
    loft(secs, mat)


def ovale(chemin, mat, n=16):
    secs = []
    for k, (c, rx, rz) in enumerate(chemin):
        p0, p1 = chemin[max(0, k - 1)][0], chemin[min(len(chemin) - 1, k + 1)][0]
        d = (p1 - p0).normalized(); u = V(1, 0, 0); v_ = d.cross(u).normalized(); v_ = v_ if v_.z > 0 else -v_
        secs.append([c + u * (rx * math.cos(q)) + v_ * (rz * math.sin(q)) for q in [math.tau * j / n for j in range(n)]])
    loft(secs, mat)


DOS = [V(0, 10.9, 2.75), V(0, 11.9, 2.85), V(0, 12.8, 3.02), V(0, 13.6, 3.25), V(0, 14.2, 3.58), V(0, 14.62, 3.98)]
ovale([(p, rx, rz) for p, rx, rz in zip(DOS, (0.2, 0.36, 0.46, 0.5, 0.42, 0.33), (0.25, 0.4, 0.5, 0.55, 0.45, 0.34))], "goeland")
T0 = V(0, 14.95, 4.16)      # tête, front bombé, joues
ovale([(T0 + V(0, -0.45, -0.2), 0.3, 0.3), (T0 + V(0, -0.25, -0.02), 0.37, 0.38), (T0, 0.39, 0.41), (T0 + V(0, 0.22, -0.02), 0.33, 0.34), (T0 + V(0, 0.4, -0.07), 0.22, 0.22), (T0 + V(0, 0.47, -0.09), 0.1, 0.1)], "goeland")
B0 = T0 + V(0, 0.36, -0.06)      # bec crochu, deux mandibules entrouvertes
ovale([(B0, 0.17, 0.15), (B0 + V(0, 0.25, 0.0), 0.15, 0.13), (B0 + V(0, 0.5, -0.02), 0.12, 0.11), (B0 + V(0, 0.68, -0.09), 0.08, 0.1), (B0 + V(0, 0.74, -0.2), 0.04, 0.05)], "ocre", 12)
ovale([(B0 + V(0, 0.02, -0.14), 0.13, 0.07), (B0 + V(0, 0.28, -0.17), 0.11, 0.06), (B0 + V(0, 0.5, -0.19), 0.07, 0.04), (B0 + V(0, 0.58, -0.19), 0.02, 0.02)], "ocre", 10)


def f(s):
    o = T0 + V(s * 0.33, 0.16, 0.08)      # œil : orbite, iris, pupille
    tube([o + V(s * e, 0, 0) for e in (-0.06, 0.0, 0.03, 0.05)], [0.13, 0.135, 0.11, 0.06], "ocre", 14)
    tube([o + V(s * e, 0, 0) for e in (0.02, 0.06, 0.085)], [0.075, 0.07, 0.03], "metal", 12)
    tube([o + V(s * 0.02, -0.16 + 0.3 * q, 0.15 + 0.05 * math.sin(math.pi * q)) for q in (0, 0.33, 0.66, 1)], [0.03, 0.06, 0.06, 0.03], "goeland", 8)      # sourcil
    # aile couchée le long de l'étrave : bord d'attaque, puis quatre rangs de plumes
    ep = lambda t: V(s * (0.42 + (coque(9.4, 3.0) + 0.18 - 0.42) * t ** 1.25), 13.7 - 4.3 * t, 3.5 + 0.12 * math.sin(math.pi * t) - 0.05 * t)
    tube([ep(q / 9) for q in range(10)], [0.2, 0.21, 0.2, 0.19, 0.18, 0.16, 0.14, 0.12, 0.1, 0.05], "goeland", 10)
    for rg, (nb, dz, lg, w, mat, ec) in enumerate(((7, -0.34, 1.75, 0.2, "goeland", 0.05), (9, -0.24, 1.25, 0.17, "goeland", 0.12), (10, -0.13, 0.85, 0.14, "goeland", 0.18), (11, -0.02, 0.5, 0.11, "goeland", 0.23))):
        for k in range(nb):
            t = (k + 0.5) / nb
            p = ep(t * 0.93); q = ep(min(1, t * 0.93 + 0.02)); dr = (q - p).normalized()
            hors = V(s, 0.25, 0.0).normalized()
            b_ = p + V(0, 0, dz) + hors * (ec - 0.07)
            fin = b_ + dr * lg * (0.72 + 0.45 * t) + V(0, 0, -lg * (0.62 - 0.42 * t)) + hors * 0.05
            if fin.z < 1.75:
                fin.z = 1.75
            plume(b_, fin, hors, w * (1.1 - 0.2 * t), 0.085, mat)
    # plastron et cou : écailles de plumes, du bas vers le haut
    for rg in range(7):
        u = rg / 6
        c = DOS[1].lerp(DOS[3], u * 1.6) if u < 0.625 else DOS[3].lerp(DOS[5], (u - 0.625) / 0.375)
        r = 0.47 - 0.1 * u
        for k in range(4):
            a = -1.35 + k * 0.62 + (0.31 if rg % 2 else 0)
            n_ = V(s * math.cos(a), 0.25, math.sin(a)).normalized()
            b_ = c + V(s * math.cos(a) * r * 0.9, 0.1, math.sin(a) * r) + n_ * 0.02
            plume(b_ + V(0, 0.12, 0.05), b_ + V(0, -0.42, -0.16) + n_ * 0.05, n_, 0.16, 0.07, "goeland")
    # serre posée sur la guibre
    for k in range(3):
        tube([V(s * 0.22, 12.6, 2.7), V(s * (0.3 + 0.05 * k), 12.75 + 0.14 * k, 2.4), V(s * (0.26 + 0.05 * k), 12.95 + 0.2 * k, 2.2), V(s * 0.24, 13.0 + 0.2 * k, 2.08)], [0.09, 0.075, 0.06, 0.02], "ocre", 8)


deux(f)
PIECES = {"navire_habillage": (VE, FA)}
for n_ in GUIS:
    VE, FA = [], []
    serre(n_)
    PIECES["serree_" + n_] = (VE, FA)
TOUT = []
for NOM_P, (VE, FA) in PIECES.items():
    TOUT.append((NOM_P, VE, FA))
print("HABILLAGE", len(FA), "faces")

# ------------------------------------------------------------------ maillage : biseaux par normales pondérées, UV en mètres, teinte par pièce
for mt in list(bpy.data.materials):
    bpy.data.materials.remove(mt)
OBS = []
for NOM_P, VE, FA in TOUT:
    noms = sorted({m for _, m in FA})
    me = bpy.data.meshes.new(NOM_P); me.from_pydata([tuple(p) for p in VE], [], [l for l, _ in FA])
    for n_ in noms:
        me.materials.append((bpy.data.materials.get("peint_tuile_%s" % n_) or bpy.data.materials.new("peint_tuile_%s" % n_)))
    for p, (_, m_) in zip(me.polygons, FA):
        p.material_index = noms.index(m_)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.triangulate(bm, faces=[f_ for f_ in bm.faces if len(f_.verts) > 4])
    for f_ in bm.faces:
        f_.smooth = True
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(3) < math.radians(50)
    uv = bm.loops.layers.uv.new("UVMap"); col = bm.loops.layers.float_color.new("Color")
    vu = set()
    for f0 in list(bm.faces):
        if f0 in vu:
            continue
        pile, il = [f0], []; vu.add(f0)
        while pile:
            g = pile.pop(); il.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in vu:
                        vu.add(h); pile.append(h)
        co = [v.co for g in il for v in g.verts]
        dim = [max(c[k] for c in co) - min(c[k] for c in co) for k in range(3)]; lg = max(range(3), key=lambda k: dim[k])
        t = R.uniform(0.9, 1.05); ox, oy = R.random() * 3, R.random() * 3
        zb = min(c.z for c in co)
        for g in il:
            ax = max(range(3), key=lambda k: abs(g.normal[k])); au = [k for k in range(3) if k != lg and k != ax] or [k for k in range(3) if k != lg]
            for l in g.loops:
                p = l.vert.co
                l[uv].uv = (p[lg] + ox, p[au[0]] + oy) if noms[g.material_index] != "vitre" else (p.x * 0.8 + 1.0, (p.z - 3.8) * 0.9 + 0.2)
                if noms[g.material_index] == "goeland" and len(il) < 70:      # plumes : du blanc au gris perle, bout plus sombre
                    k_ = max(0, min(1, (p.y - min(q.y for q in co)) / max(0.05, dim[1])))
                    c = (0.74 + 0.30 * k_) * t
                    l[col] = (min(1, c * 0.97), min(1, c * 0.985), min(1, c), 1); continue
                if noms[g.material_index] == "vitre":
                    l[col] = (0.34, 0.5, 0.62, 1); continue
                c = t * (0.86 + 0.2 * max(0, min(1, (p.z - 1.5) / 5))) * (0.82 if g.normal.z < -0.4 else 1.08 if g.normal.z > 0.5 else 1.0)
                if noms[g.material_index] == "ocre":
                    l[col] = (c * 0.80, c * 0.62, c * 0.42, 1); continue
                l[col] = (min(1, c), min(1, c * 0.97), min(1, c * 0.92), 1)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(NOM_P, me); OBS.append(ob)
for o in list(bpy.data.objects):
    if o not in OBS:
        bpy.data.objects.remove(o)
tt = 0
for ob in OBS:
    bpy.context.scene.collection.objects.link(ob); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    md = ob.modifiers.new("w", "WEIGHTED_NORMAL"); md.weight = 60; md.keep_sharp = True
    ob.data.color_attributes.active_color_index = 0; ob.data.color_attributes.render_color_index = 0
    ob.data.calc_loop_triangles(); tt += len(ob.data.loop_triangles)
# ------------------------------------------------------------------ cuisson : creux violets, arêtes crème usées, dégradé, et normales aux arêtes arrondies
if "--cuire" in sys.argv:
    import os
    DOSS = os.path.join(os.path.dirname(OUT), "navire_textures")
    hab = OBS[0]
    # la coque et les ponts font de l'ombre dans les creux
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.import_scene.gltf(filepath=SRC)
    for o in list(bpy.data.objects):
        if o not in OBS and o.type == "MESH" and o.name.split(".")[0] not in ("voilier_navire_coque", "voilier_navire_ponts", "voilier_navire_cabine"):
            bpy.data.objects.remove(o)
    for ob in OBS[1:]:
        ob.hide_render = True
    bpy.ops.object.select_all(action="DESELECT"); hab.select_set(True); bpy.context.view_layer.objects.active = hab
    bpy.ops.object.modifier_apply(modifier="w")
    u2 = hab.data.uv_layers.new(name="lumiere"); hab.data.uv_layers.active = u2
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0006, area_weight=0.3)
    bpy.ops.object.mode_set(mode="OBJECT")
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 24
    try:
        pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "OPTIX"; pr.get_devices()
        for d_ in pr.devices:
            d_.use = True
        sc.cycles.device = "GPU"
    except Exception as e_:
        print("CPU", e_)
    T = 4096
    anc = list(hab.data.materials)
    def cuire(nom, normale):
        img = bpy.data.images.new(nom, T, T); img.colorspace_settings.name = "Non-Color"
        for k, mt in enumerate(anc):
            nm = mt.name.replace("peint_tuile_", "")
            b = bpy.data.materials.new("cuit"); b.use_nodes = True; nt = b.node_tree; nt.nodes.clear(); N, L = nt.nodes.new, nt.links.new
            out = N("ShaderNodeOutputMaterial"); bev = N("ShaderNodeBevel"); bev.samples = 8; bev.inputs["Radius"].default_value = 0.035
            if normale:
                bs = N("ShaderNodeBsdfDiffuse"); L(bev.outputs[0], bs.inputs["Normal"]); L(bs.outputs[0], out.inputs[0])
            else:
                def mr(src, x0, x1, y0, y1):
                    r_ = N("ShaderNodeMapRange"); r_.interpolation_type = "SMOOTHSTEP"
                    for kk, vv in zip(("From Min", "From Max", "To Min", "To Max"), (x0, x1, y0, y1)):
                        r_.inputs[kk].default_value = vv
                    L(src, r_.inputs["Value"]); return r_.outputs[0]
                def mix(fa, c1, c2, mode="MIX"):
                    x = N("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = mode
                    for i_, v_ in ((0, fa), (6, c1), (7, c2)):
                        if hasattr(v_, "node"):
                            L(v_, x.inputs[i_])
                        else:
                            x.inputs[i_].default_value = v_ if i_ == 0 else (*v_, 1)
                    return x.outputs[2]
                def mul(p, q):
                    x = N("ShaderNodeMath"); x.operation = "MULTIPLY"; L(p, x.inputs[0]); L(q, x.inputs[1]); return x.outputs[0]
                geo = N("ShaderNodeNewGeometry"); ao = N("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 0.22; ao.samples = 16
                ao2 = N("ShaderNodeAmbientOcclusion"); ao2.inputs["Distance"].default_value = 1.2; ao2.samples = 16
                bev.inputs["Radius"].default_value = 0.06
                dp = N("ShaderNodeVectorMath"); dp.operation = "DOT_PRODUCT"; L(bev.outputs[0], dp.inputs[0]); L(geo.outputs["True Normal"], dp.inputs[1])
                def bruit(e, sx=1, sy=1, sz=1, d=2):
                    mp = N("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (sx, sy, sz); L(geo.outputs["Position"], mp.inputs["Vector"])
                    x = N("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = e; x.inputs["Detail"].default_value = d; L(mp.outputs[0], x.inputs["Vector"]); return x.outputs[0]
                sep = N("ShaderNodeSeparateXYZ"); L(geo.outputs["Position"], sep.inputs[0])
                col = mix(mr(sep.outputs["Z"], 1.2, 6.8, 0, 1), (0.72, 0.68, 0.8), (1.1, 1.05, 0.97))
                for e, f0, c_ in ((1.1, 0.5, (0.86, 0.88, 1.0)), (2.4, 0.55, (1.14, 1.06, 0.92)), (5.0, 0.58, (0.84, 0.78, 0.8))):      # coups de pinceau à bord net
                    col = mix(1.0, col, mix(mr(bruit(e, 1, 0.45, 1), f0, f0 + 0.05, 0, 0.75), (1, 1, 1), c_), "MULTIPLY")
                col = mix(mul(mr(bruit(3.0, 1, 1, 0.1), 0.55, 0.68, 0, 0.6), mr(ao2.outputs["AO"], 0.95, 0.6, 0, 1)), col, (0.45, 0.36, 0.34))      # coulures sous les bandes
                col = mix(1.0, col, mix(mr(ao.outputs["AO"], 0.25, 0.9, 0, 1), (0.34, 0.25, 0.38), (1, 1, 1)), "MULTIPLY")
                col = mix(1.0, col, mix(mr(ao2.outputs["AO"], 0.15, 0.9, 0, 1), (0.58, 0.52, 0.68), (1, 1, 1)), "MULTIPLY")
                ar = mul(mul(mr(dp.outputs["Value"], 0.985, 0.85, 0, 1), mr(bruit(6.0), 0.38, 0.52, 0.1, 1)), mr(ao.outputs["AO"], 0.55, 0.9, 0, 1))
                col = mix(ar, col, (1.75, 1.6, 1.3) if nm != "goeland" else (1.25, 1.2, 1.15))
                col = mix(1.0, col, (0.5, 0.5, 0.5), "MULTIPLY")
                em = N("ShaderNodeEmission"); L(col, em.inputs[0]); L(em.outputs[0], out.inputs[0])
            t_ = N("ShaderNodeTexImage"); t_.image = img; uv_ = N("ShaderNodeUVMap"); uv_.uv_map = "lumiere"; L(uv_.outputs[0], t_.inputs[0]); nt.nodes.active = t_
            hab.data.materials[k] = b
        sc.render.bake.margin = 6; sc.render.bake.use_selected_to_active = False
        bpy.ops.object.bake(type="NORMAL" if normale else "EMIT")
        img.scale(2048, 2048); img.filepath_raw = os.path.join(DOSS, nom + ".png"); img.file_format = "PNG"; img.save()
        print("CUIT", nom)
    cuire("navire_habillage_lumiere", False)
    for k, mt in enumerate(anc):
        hab.data.materials[k] = mt
        mt.name = mt.name + "__habillage"
    for ob in OBS[1:]:      # les voiles serrées n'ont pas d'image cuite
        for k, mt in enumerate(ob.data.materials):
            n_ = bpy.data.materials.new(mt.name.replace("__habillage", "")); ob.data.materials[k] = n_
        ob.hide_render = False
    for o in list(bpy.data.objects):
        if o not in OBS:
            bpy.data.objects.remove(o)
    hab.data.uv_layers.active = hab.data.uv_layers["UVMap"]
    bpy.ops.object.select_all(action="DESELECT")
    for ob in OBS:
        ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
print("HABILLAGE triangles", tt)
