# B8 — kit modulaire (kit-modulaire.md) : pièces sur la grille de 2 m, étage de 4,5 m, murs de 0,7 m ; origine au bas, au
# coin avant-gauche ; porte séparée, origine sur la charnière ; collision simplifiée « <piece>_col » à la vraie forme.
# « Croche » avec une raison : pierres de base inégales et qui débordent (poids), planches de largeurs différentes, linteau
# et entraits qui fléchissent, chaînage d'angle irrégulier. Les bords d'assemblage (x = 0 et x = L) restent droits.
# Cabane d'essai (8 × 10 m dedans) : contrôle SANS liste d'exceptions (0 triangle d'une pièce dans une autre, jeu de 2 mm
# aux joints), porte balayée de 0 à 95° (butée : à 100° elle touche le chambranle), mesures d'espace prises au rayon.
#   blender.exe --background --factory-startup --python outils/blender/kit/kit_modulaire.py -- <dossier_glb> <dossier_rendus> <rapport.json>
import json
import math
import os
import random
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "..", "voilier"))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import coque as C  # noqa: E402
import rendu  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
D_GLB, D_REN, RAPPORT = (os.path.abspath(a) for a in args[:3])
os.makedirs(D_GLB, exist_ok=True); os.makedirs(D_REN, exist_ok=True)
sc = rendu.scene_vide()
mats = rendu.materiaux_argile()
J = 0.002                       # jeu aux joints
EP, H, SOCLE = 0.7, 4.5, 1.2     # épaisseur, étage, socle de pierre
PORTE_L, PORTE_H = 1.8, 3.0
pieces, cols = {}, {}


def V(x, y, z):
    return Vector((x, y, z))


def fini(m, boites_col):
    ob = m.objet(materiaux=mats)
    pieces[ob.name] = ob
    c = C.Maillage(ob.name + "_col")
    for b in boites_col:
        c.boite(b[0], b[1], "bois")
    cols[ob.name] = c.objet(materiaux=mats)
    cols[ob.name].hide_render = True
    return ob


def pierres(m, x0, x1, z0, z1, rnd, y0=0.0, y1=EP):
    """Assises de pierres : longueurs et hauteurs inégales, joints creux, les plus basses débordent vers l'extérieur."""
    m.boite((x0, y0 + 0.05, z0), (x1, y1 - 0.02, z1), "pierre")
    z = z0
    while z < z1 - 0.05:
        h = min(rnd.uniform(0.28, 0.42), z1 - z)
        if z1 - (z + h) < 0.15:
            h = z1 - z
        x = x0
        while x < x1 - 0.05:
            l = min(rnd.uniform(0.35, 0.75), x1 - x)
            if x1 - (x + l) < 0.2:
                l = x1 - x
            deb = 0.02 + 0.05 * (1 - z / max(SOCLE, z1)) * rnd.random()
            a = 0.012
            # bords d'assemblage droits : seul le parement (y) varie
            m.boite((x + a if x > x0 else x0, y0 - deb, z + a if z > 0 else z), (x + l - a if x + l < x1 - 1e-6 else x1, y0 + 0.06, z + h - a), "pierre")
            x += l
        z += h


def planches(m, x0, x1, z0, z1, rnd):
    """Bardage vertical de planches inégales (dehors et dedans), sur une âme pleine."""
    m.boite((x0, 0.14, z0), (x1, EP - 0.06, z1), "bois")
    for (ya, yb) in ((0.08, 0.15), (EP - 0.07, EP - 0.02)):
        x = x0
        while x < x1 - 0.02:
            l = min(rnd.uniform(0.18, 0.34), x1 - x)
            if x1 - (x + l) < 0.12:
                l = x1 - x
            s = rnd.uniform(0, 0.02)
            d = -s if ya < 0.3 else 0.0
            m.boite((x + (0.008 if x > x0 else 0), ya + d, z0), (x + l - (0.008 if x + l < x1 - 1e-6 else 0), yb + d, z1), "bois")
            x += l


def mur_plein(nom, L=2.0, graine=1):
    r = random.Random(graine)
    m = C.Maillage(nom)
    x0, x1 = J, L - J
    pierres(m, x0, x1, 0, SOCLE, r)
    m.boite((x0, -0.04, SOCLE), (x1, EP, SOCLE + 0.14), "bois")
    planches(m, x0, x1, SOCLE + 0.14, H - 0.25, r)
    m.boite((x0, 0.02, H - 0.25), (x1, EP, H), "bois")
    return fini(m, [((x0, 0, 0), (x1, EP, H))])


def mur_porte():
    r = random.Random(7)
    m = C.Maillage("cabane_mur_porte")
    L, a, b = 4.0, 1.1, 1.1 + PORTE_L
    c = 0.2                                      # chambranle
    for (x0, x1) in ((J, a - c), (b + c, L - J)):
        pierres(m, x0, x1, 0, SOCLE, r)
        m.boite((x0, -0.04, SOCLE), (x1, EP, SOCLE + 0.14), "bois")
        planches(m, x0, x1, SOCLE + 0.14, H - 0.25, r)
    planches(m, a - c, b + c, PORTE_H + 0.35, H - 0.25, r)
    m.boite((a - c, -0.06, 0), (a, EP, PORTE_H), "boiserie")
    m.boite((b, -0.06, 0), (b + c, EP, PORTE_H), "boiserie")
    # Linteau massif : son dessous reste à 3,0 m, son dessus fléchit de 5 cm au milieu (il porte le mur).
    n = 8
    secs = []
    for k in range(n + 1):
        u = k / n
        x = a - c + (b - a + 2 * c) * u
        zt = PORTE_H + 0.35 - 0.05 * math.sin(math.pi * u)
        secs.append([V(x, -0.08, PORTE_H), V(x, EP, PORTE_H), V(x, EP, zt), V(x, -0.08, zt)])
    m.loft(secs, "boiserie")
    m.boite((J, 0.02, H - 0.25), (L - J, EP, H), "bois")
    return fini(m, [((J, 0, 0), (a, EP, H)), ((b, 0, 0), (L - J, EP, H)), ((a, 0, PORTE_H), (b, EP, H))])


def porte():
    """Battant, origine sur la charnière (bord gauche, face extérieure) ; s'ouvre vers l'extérieur."""
    m = C.Maillage("cabane_porte")
    r = random.Random(3)
    w = PORTE_L - 0.03
    x = 0.015
    while x < w - 0.02:
        l = min(r.uniform(0.22, 0.32), w - x)
        if w - (x + l) < 0.14:
            l = w - x
        m.boite((x, -0.08, 0.03), (x + l - 0.008, -0.01, PORTE_H - 0.03), "bois")
        x += l
    for z in (0.45, 1.5, 2.55):
        m.boite((0.06, -0.01, z - 0.11), (w - 0.06, 0.04, z + 0.11), "bois")
        m.boite((0.015, -0.095, z - 0.04), (w * 0.7, -0.08, z + 0.04), "metal")       # penture
    m.boite((w - 0.2, -0.16, 1.15), (w - 0.12, -0.08, 1.45), "metal")                  # poignée
    return fini(m, [((0.015, -0.095, 0.03), (w, 0.04, PORTE_H - 0.03))])


def mur_fenetre():
    r = random.Random(11)
    m = C.Maillage("cabane_mur_fenetre")
    L, a, b, z0, z1, c = 2.0, 0.4, 1.6, 1.1, 2.5, 0.12
    pierres(m, J, L - J, 0, z0 - 0.1, r)
    m.boite((J, -0.12, z0 - 0.1), (L - J, EP, z0), "pierre")                              # appui débordant (goutte d'eau)
    planches(m, J, a - c, z0, H - 0.25, r); planches(m, b + c, L - J, z0, H - 0.25, r)
    planches(m, a - c, b + c, z1 + c, H - 0.25, r)
    m.boite((a - c, -0.05, z0), (a, EP, z1), "boiserie"); m.boite((b, -0.05, z0), (b + c, EP, z1), "boiserie")
    m.boite((a - c, -0.05, z1), (b + c, EP, z1 + c), "boiserie")
    m.boite((a, 0.3, z0), (b, 0.33, z1), "verre")
    m.boite((0.97, 0.26, z0), (1.03, 0.37, z1), "boiserie"); m.boite((a, 0.26, 1.77), (b, 0.37, 1.83), "boiserie")
    m.boite((J, 0.02, H - 0.25), (L - J, EP, H), "bois")
    return fini(m, [((J, 0, 0), (L - J, EP, H))])


def angle():
    r = random.Random(13)
    m = C.Maillage("cabane_angle")
    z = 0.0
    while z < H - 0.05:                                # chaînage : pierres alternées, débord dehors seulement (x<0, y<0)
        h = min(r.uniform(0.35, 0.55), H - z)
        if H - (z + h) < 0.2:
            h = H - z
        dx, dy = r.uniform(0, 0.04), r.uniform(0, 0.04)
        m.boite((-dx, -dy, z), (EP - J, EP - J, z + h - 0.012 if z + h < H else H), "pierre")
        z += h
    return fini(m, [((0, 0, 0), (EP - J, EP - J, H))])


DEMI, DEB, MONTEE = 4.7, 0.6, 3.4                         # demi-portée (dehors), débord, hauteur du faîte
PENTE = MONTEE / DEMI


def z_toit(d):
    """Dessous du toit à la distance d (horizontale) du faîte."""
    return H + MONTEE - d * PENTE


def toit_pan(nom, graine, flache=0.0):
    """Pan de 2 m : x le long du faîte, y = distance au faîte. Repère : z = 0 au dessus des murs. Rangs d'ardoises."""
    r = random.Random(graine)
    m = C.Maillage(nom)
    L = 2.0
    n_rangs = 11
    d0, d1 = 0.02, DEMI + DEB
    zz = lambda d: MONTEE - d * PENTE
    m.loft([[V(x, d0, zz(d0) + 0.03), V(x, d1, zz(d1) + 0.03), V(x, d1, zz(d1) + 0.13), V(x, d0, zz(d0) + 0.13)] for x in (J, L - J)], "bois")
    for k in range(n_rangs):
        a, b = d0 + (d1 - d0) * k / n_rangs, d0 + (d1 - d0) * (k + 1) / n_rangs
        x = J
        while x < L - J - 0.02:
            l = min(r.uniform(0.28, 0.5), L - J - x)
            if L - J - (x + l) < 0.2:
                l = L - J - x
            s = r.uniform(0, 0.025)
            sec = lambda xx: [V(xx, a, zz(a) + 0.135), V(xx, b + 0.06, zz(b + 0.06) + 0.17), V(xx, b + 0.06, zz(b + 0.06) + 0.21 + s), V(xx, a, zz(a) + 0.17)]
            m.loft([sec(x), sec(x + l - (0.008 if x + l < L - J - 1e-6 else 0))], "ardoise")
            x += l
    ob = fini(m, [])
    c = C.Maillage(nom + "_col")
    c.loft([[V(x, d0, zz(d0) + 0.03), V(x, d1, zz(d1) + 0.03), V(x, d1, zz(d1) + 0.22), V(x, d0, zz(d0) + 0.22)] for x in (J, L - J)], "bois")
    vieux = cols[nom]; cols[nom] = c.objet(materiaux=mats); cols[nom].hide_render = True
    bpy.data.objects.remove(vieux, do_unlink=True); cols[nom].name = nom + "_col"
    return ob


def pignon():
    """Triangle de pierre sous les deux pans, au-dessus du mur : 9,4 m de large, posé sur H. Origine au coin gauche."""
    r = random.Random(17)
    m = C.Maillage("cabane_pignon")
    W = 2 * DEMI
    n = 8
    for k in range(n):
        z0, z1 = MONTEE * k / n + J, MONTEE * (k + 1) / n
        demi = DEMI * (1 - (k + 1) / n) - 0.02
        if demi < 0.1:
            continue
        x = DEMI - demi
        while x < DEMI + demi - 0.02:
            l = min(r.uniform(0.5, 0.95), DEMI + demi - x)
            if DEMI + demi - (x + l) < 0.25:
                l = DEMI + demi - x
            m.boite((x + 0.01, -0.03 * r.random(), z0), (x + l - 0.01, EP, z1 - 0.012), "pierre")
            x += l
    tri_ = lambda y: [V(0.04, y, J), V(W - 0.04, y, J), V(DEMI, y, MONTEE - 0.03)]   # âme jusque sous le toit (pas de jour)
    m.loft([tri_(0.03), tri_(EP - 0.03)], "pierre")
    return fini(m, [((DEMI - DEMI * (1 - (k + 1) / n), 0, MONTEE * k / n + J), (DEMI + DEMI * (1 - (k + 1) / n), EP, MONTEE * (k + 1) / n)) for k in range(n - 1)])


def faitage():
    """Tronçon de 2 m : tuile faîtière, posée sur les ardoises."""
    m = C.Maillage("cabane_faitage")
    z = MONTEE + 0.21
    m.loft([[V(x, -0.28, z - 0.11), V(x, 0, z + 0.06), V(x, 0.28, z - 0.11), V(x, 0.28, z - 0.02), V(x, 0, z + 0.17), V(x, -0.28, z - 0.02)] for x in (J, 1.0, 2.0 - J)], "ardoise")
    return fini(m, [((J, -0.28, z - 0.11), (2 - J, 0.28, z + 0.17))])


def plancher():
    r = random.Random(19)
    m = C.Maillage("cabane_plancher")
    y = J
    while y < 2 - J - 0.02:
        l = min(r.uniform(0.2, 0.32), 2 - J - y)
        if 2 - J - (y + l) < 0.15:
            l = 2 - J - y
        m.boite((J, y, 0), (2 - J, y + l - 0.006, 0.06 + r.uniform(-0.004, 0)), "bois")
        y += l
    return fini(m, [((J, J, 0), (2 - J, 2 - J, 0.06))])


def poutre():
    """Entrait de 8 m, section 0,30 × 0,35 : équarri à la main, il fléchit de 4 cm (dessous jamais sous 4,0 m)."""
    m = C.Maillage("cabane_poutre")
    secs = []
    for k in range(9):
        u = k / 8
        f = 0.04 * math.sin(math.pi * u)
        x = J + (8.0 - 2 * J) * u
        g = 0.01 * math.sin(k * 2.1)
        secs.append([V(x, 0.0 - g, 0.04 - f), V(x, 0.3 + g, 0.04 - f), V(x, 0.28, 0.39 - f), V(x, 0.02, 0.39 - f)])
    m.loft(secs, "bois")
    return fini(m, [((J, 0, 0), (8 - J, 0.3, 0.39))])


def escalier():
    """2,0 m de large ; 26 marches de 4,5/26 = 0,173 m, giron 0,35 ; palier d'un mètre à mi-montée (2,25 m)."""
    m = C.Maillage("cabane_escalier")
    n, hm, g = 26, H / 26, 0.35
    boites = []
    y = 0.0
    for k in range(n):
        prof = g if k != n // 2 - 1 else 1.0
        z = (k + 1) * hm
        creux = 0.008
        m.boite((0.1, y - 0.02, z - 0.06), (1.9, y + prof, z - creux), "usure")
        m.boite((0.1, y, z - hm), (1.9, y + 0.03, z - 0.06), "bois")
        boites.append(((0, y, z - hm), (2.0, y + prof, z)))
        y += prof
    for x in (0.0, 1.9):
        yy = 0.0
        for k in range(n):
            prof = g if k != n // 2 - 1 else 1.0
            z = (k + 1) * hm
            m.boite((x, yy, max(0.0, z - 0.4)), (x + 0.1, yy + prof, z), "bois")
            yy += prof
    return fini(m, boites)


def ruine_mur(nom, h, graine):
    r = random.Random(graine)
    m = C.Maillage(nom)
    L, ep = 4.0, 1.0
    boites = []
    x = J
    while x < L - J - 0.05:
        l = min(r.uniform(0.4, 0.7), L - J - x)
        if L - J - (x + l) < 0.25:
            l = L - J - x
        u = (x + l / 2) / L
        sommet = h * (1 - 0.45 * max(0, (u - 0.45) / 0.55) ** 1.3) - r.uniform(0, 0.2)      # cassé d'un côté : il s'est effondré vers l'aval
        z = 0.0
        while z < sommet - 0.1:
            hh = min(r.uniform(0.3, 0.5), sommet - z)
            m.boite((x, -r.uniform(0, 0.05), z), (x + l - 0.012, ep + r.uniform(0, 0.05), z + hh - 0.012), "pierre")
            z += hh
        boites.append(((x, 0, 0), (x + l, ep, sommet)))
        x += l
    return fini(m, boites)


def arche():
    """Porte romane : baie de 2,4 × 4,0 m (clé à 4,0), claveaux ; linteau plein au-dessus."""
    m = C.Maillage("ruine_arche")
    L, HT, ep, R, naiss = 4.0, 6.0, 1.0, 1.2, 2.8
    r = random.Random(23)
    for (x0, x1) in ((J, 0.8), (3.2, L - J)):
        pierres(m, x0, x1, 0, naiss, r, 0.0, ep)
        m.boite((x0, 0.04, naiss), (x1, ep, HT), "pierre")
    n = 11
    for k in range(n):
        a0, a1 = math.pi * k / n + 0.012, math.pi * (k + 1) / n - 0.012
        s = 0.05 if k == n // 2 else 0.0
        q = [V(2 - R * math.cos(a), 0, naiss + R * math.sin(a)) for a in (a0, a1)] + [V(2 - 1.6 * math.cos(a), 0, naiss + 1.6 * math.sin(a)) for a in (a1, a0)]
        m.loft([[p + V(0, -0.05 - s, 0) for p in q], [p + V(0, ep, 0) for p in q]], "pierre")
    for k in range(n):   # écoinçons : maçonnerie entre les claveaux et le mur du dessus
        a0, a1 = math.pi * k / n, math.pi * (k + 1) / n
        bas = [V(max(0.8, min(3.2, 2 - 1.55 * math.cos(a))), 0, naiss + 1.55 * math.sin(a)) for a in (a0, a1)]
        if abs(bas[1].x - bas[0].x) < 0.01:
            continue
        q = bas + [V(b_.x, 0, naiss + 1.63) for b_ in reversed(bas)]
        m.loft([[p_ + V(0, 0.06, 0) for p_ in q], [p_ + V(0, ep - 0.02, 0) for p_ in q]], "pierre")
    m.boite((0.8, 0.06, naiss + 1.62), (3.2, ep - 0.02, HT - r.uniform(0, 0.2)), "pierre")
    return fini(m, [((J, 0, 0), (0.8, ep, HT)), ((3.2, 0, 0), (L - J, ep, HT)), ((0.8, 0, 4.0), (3.2, ep, HT))])


def phare_module():
    """Ø 7 m, 4,5 m : mur en anneau de 0,9 m, escalier tournant de 1,8 m de large autour d'un noyau, un tour par étage."""
    m = C.Maillage("phare_tour")
    R, ep, n = 3.5, 0.9, 32
    prof = lambda rr, z: [V(rr * math.cos(math.tau * k / n), rr * math.sin(math.tau * k / n), z) for k in range(n)]
    m.grille([prof(R, 0), prof(R - 0.03, H)], "pierre", boucle_j=True)
    m.grille([prof(R - ep, 0), prof(R - ep, H)], "pierre", boucle_j=True, inverse=True)
    m.grille([prof(R - ep, 0), prof(R, 0)], "pierre", boucle_j=True)
    m.grille([prof(R - 0.03, H), prof(R - ep, H)], "pierre", boucle_j=True)
    m.tube([V(0, 0, 0), V(0, 0, H)], 0.75, 16, "pierre")
    nm = 26
    for k in range(nm):
        a0, a1 = math.tau * k / nm, math.tau * (k + 1) / nm
        z = (k + 1) * H / nm
        q = [V(rr * math.cos(a), rr * math.sin(a), 0) for (rr, a) in ((0.74, a0), (2.61, a0), (2.61, a1), (0.74, a1))]
        m.loft([[p + V(0, 0, z - 0.14) for p in q], [p + V(0, 0, z) for p in q]], "pierre")
    return fini(m, [])


# ---- fabrication
mur_plein("cabane_mur_plein", 2.0, 1); mur_porte(); porte(); mur_fenetre(); angle()
toit_pan("cabane_toit_pan_a", 31); toit_pan("cabane_toit_pan_b", 32); pignon(); faitage(); plancher(); poutre(); escalier()
ruine_mur("ruine_mur_a", 2.0, 41); ruine_mur("ruine_mur_b", 4.0, 42); ruine_mur("ruine_mur_c", 6.0, 43); arche(); phare_module()
bpy.context.view_layer.update()
tri = {n: C.triangles(o) for n, o in pieces.items()}
for n, t in sorted(tri.items()):
    print("PIECE %-22s %5d triangles" % (n, t))

# ---- cabane d'essai : dedans x 0..8, y 0..10 ; murs dehors.
inst = []


def pose(nom, x, y, z, rz=0.0):
    o = bpy.data.objects.new("essai_%02d_%s" % (len(inst), nom), pieces[nom].data)
    sc.collection.objects.link(o)
    o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, "Z")
    inst.append(o)
    return o


# sud (façade, y = -0,7..0) : parement vers -y
pose("cabane_mur_fenetre", 0, -EP, 0); pose("cabane_mur_porte", 2, -EP, 0); pose("cabane_mur_fenetre", 6, -EP, 0)
battant = pose("cabane_porte", 2 + 1.1, -EP - 0.06, 0)
for k in range(4):   # nord : parement vers +y
    pose("cabane_mur_plein", 2 * k + 2, 10 + EP, 0, 180)
for k in range(5):   # ouest (parement vers -x) et est
    pose("cabane_mur_fenetre" if k == 2 else "cabane_mur_plein", -EP, 2 * k + 2, 0, -90)
    pose("cabane_mur_fenetre" if k == 2 else "cabane_mur_plein", 8 + EP, 2 * k, 0, 90)
pose("cabane_angle", -EP, -EP, 0); pose("cabane_angle", 8 + EP, -EP, 0, 90)
pose("cabane_angle", 8 + EP, 10 + EP, 0, 180); pose("cabane_angle", -EP, 10 + EP, 0, -90)
for i in range(4):
    for j in range(5):
        pose("cabane_plancher", 2 * i, 2 * j, 0)
for k in range(3):
    pose("cabane_poutre", 0, 2.35 + 2.5 * k, 4.06)
for k in range(6):   # pans : le faîte court en y (x = 4) ; 6 tronçons de 2 m = 12 m (débord de 0,3 au-delà de chaque pignon)
    y = -1.0 + 2 * k
    v = "cabane_toit_pan_a" if k % 2 else "cabane_toit_pan_b"
    pose(v, 4, y + 2, H, -90); pose(v, 4, y, H, 90)
    pose("cabane_faitage", 4, y, H, 90)
pose("cabane_pignon", -EP, -EP, H); pose("cabane_pignon", 8 + EP, 10 + EP, H, 180)
bpy.context.view_layer.update()


def arbre(o):
    me = o.data
    return BVHTree.FromPolygons([o.matrix_world @ v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])


def boite_m(o):
    ps = [o.matrix_world @ Vector(c) for c in o.bound_box]
    return [min(p[k] for p in ps) for k in range(3)], [max(p[k] for p in ps) for k in range(3)]


def chevauchements(sujets):
    arb = {o.name: arbre(o) for o in inst}
    bx = {o.name: boite_m(o) for o in inst}
    res, vus = {}, set()
    for a in sujets:
        for b in inst:
            if a is b or (b.name, a.name) in vus:
                continue
            vus.add((a.name, b.name))
            if any(bx[a.name][0][k] > bx[b.name][1][k] or bx[b.name][0][k] > bx[a.name][1][k] for k in range(3)):
                continue
            n = len(arb[a.name].overlap(arb[b.name]))
            if n:
                res["%s x %s" % (a.name, b.name)] = n
    return res


rap = {"triangles": tri, "cabane_chevauchements": chevauchements(inst), "porte": {}}
base = battant.matrix_world.copy()
for a in range(0, 96, 5):
    battant.matrix_world = base @ Matrix.Rotation(math.radians(-a), 4, "Z")
    bpy.context.view_layer.update()
    r_ = chevauchements([battant])
    rap["porte"][str(a)] = r_
battant.matrix_world = base @ Matrix.Rotation(math.radians(-75), 4, "Z")
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()


def rayon(o, d):
    ok, p, *_ = sc.ray_cast(dg, Vector(o), Vector(d))
    return round((p - Vector(o)).length, 3) if ok else None


for o in list(pieces.values()) + list(cols.values()):   # les modèles (à l'origine) ne doivent pas gêner les rayons
    o.hide_viewport = True
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
rap["mesures"] = {
    "porte_largeur": (rayon((4, -0.35, 1.5), (1, 0, 0)) or 0) + (rayon((4, -0.35, 1.5), (-1, 0, 0)) or 0),
    "porte_hauteur": (rayon((4, -0.35, 1.5), (0, 0, 1)) or 0) + (rayon((4, -0.35, 1.5), (0, 0, -1)) or 1.5),
    "sous_poutre": (rayon((4.31, 2.47, 1.5), (0, 0, 1)) or 0) + (rayon((4.31, 2.47, 1.5), (0, 0, -1)) or 0),
    "largeur_dedans": (rayon((4, 1, 3.0), (1, 0, 0)) or 0) + (rayon((4, 1, 3.0), (-1, 0, 0)) or 0),
    "longueur_dedans": (rayon((1, 5, 3.0), (0, 1, 0)) or 0) + (rayon((1, 5, 3.0), (0, -1, 0)) or 0),
}
# escalier du phare : hauteur libre au-dessus d'une marche (deux modules empilés)
t1 = bpy.data.objects.new("t1", pieces["phare_tour"].data); t2 = bpy.data.objects.new("t2", pieces["phare_tour"].data)
for o, z in ((t1, 0), (t2, H)):
    sc.collection.objects.link(o); o.location = (40, 0, z)
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
a = math.tau * 12.5 / 26
zm = 13 * H / 26
rap["mesures"]["phare_hauteur_libre"] = rayon((40 + 1.7 * math.cos(a), 1.7 * math.sin(a), zm + 0.01), (0, 0, 1))
rap["mesures"]["phare_marche_largeur"] = (rayon((40 + 1.7 * math.cos(a), 1.7 * math.sin(a), zm + 1), (math.cos(a), math.sin(a), 0)) or 0) + (rayon((40 + 1.7 * math.cos(a), 1.7 * math.sin(a), zm + 1), (-math.cos(a), -math.sin(a), 0)) or 0)
print("CABANE chevauchements :", len(rap["cabane_chevauchements"]), dict(list(rap["cabane_chevauchements"].items())[:14]))
print("PORTE angles en contact :", {a: list(v.items())[:2] for a, v in rap["porte"].items() if v})
print("MESURES", rap["mesures"])
json.dump(rap, open(RAPPORT, "w", encoding="utf-8"), ensure_ascii=False, indent=2)

# ---- export : un .glb par pièce (la pièce et sa collision)
if "--sans-export" not in args:
    for n, o in pieces.items():
        for x in sc.objects:
            x.select_set(False)
        o.hide_viewport = False; cols[n].hide_viewport = False
        o.select_set(True); cols[n].select_set(len(cols[n].data.polygons) > 0)
        bpy.ops.export_scene.gltf(filepath=os.path.join(D_GLB, n + ".glb"), export_format="GLB", use_selection=True, export_animations=False)
        o.hide_viewport = True; cols[n].hide_viewport = True
    print("EXPORT", len(pieces), "pièces")
# ---- rendus
for o in (t1, t2):
    bpy.data.objects.remove(o, do_unlink=True)
for n in pieces:
    pieces[n].hide_render = True
rendu.mannequin((4.0, -3.2, 0.0), 0.0, mats, "mannequin_dehors")
rendu.mannequin((4.0, 5.0, 0.06), math.pi, mats, "mannequin_dedans")
lp = bpy.data.lights.new("dedans", "POINT"); lp.energy = 400; lo = bpy.data.objects.new("dedans", lp); lo.location = (4, 5, 3.4); sc.collection.objects.link(lo)
for nom, p, c, f in (("cabane_facade", (14, -15, 6), (4, 2, 3), 32), ("cabane_porte", (7.5, -7.5, 2.2), (4, 0, 1.9), 32), ("cabane_interieur", (0.6, 0.6, 2.0), (6.5, 9, 2.2), 18), ("cabane_toit", (18, 16, 13), (4, 5, 5), 35)):
    sc.camera = rendu.camera("c_" + nom, p, c, f)
    sc.render.filepath = os.path.join(D_REN, nom + ".png"); bpy.ops.render.render(write_still=True)
for o in inst:
    o.hide_render = True
x = 0.0
ordre = ["ruine_mur_a", "ruine_mur_b", "ruine_mur_c", "ruine_arche", "phare_tour", "cabane_escalier", "cabane_poutre"]
for n in ordre:
    o = pieces[n]; o.hide_render = False; o.hide_viewport = False
    o.location = (x + (3.5 if n == "phare_tour" else 0), 60 + (3.5 if n == "phare_tour" else 0), 0)
    x += {"phare_tour": 8.5, "cabane_poutre": 8, "cabane_escalier": 3.5}.get(n, 5.0)
rendu.mannequin((-1.5, 60, 0.0), 0.0, mats, "mannequin_kit")
sc.camera = rendu.camera("c_pieces", (15, 28, 14), (15, 62, 2), 30)
sc.render.filepath = os.path.join(D_REN, "pieces_ruines_phare.png"); bpy.ops.render.render(write_still=True)
print("KIT fini")
