# B8 — kit modulaire (kit-modulaire.md) : pièces sur la grille de 2 m, étage de 4,5 m, murs de 0,7 m ; origine au bas, au
# coin avant-gauche ; porte séparée, origine sur la charnière ; collision simplifiée « <piece>_col » à la vraie forme.
# « Croche » avec une raison : pierres de base inégales et qui débordent (poids), planches de largeurs différentes, linteau
# et entraits qui fléchissent, chaînage d'angle irrégulier. Les bords d'assemblage (x = 0 et x = L) restent droits.
# Cabane d'essai (8 × 10 m dedans) : contrôle SANS liste d'exceptions (0 triangle d'une pièce dans une autre, jeu de 2 mm
# aux joints), porte balayée de 0 à 90° (butée : à 95° elle touche le cadre), mesures d'espace prises au rayon.
#   blender.exe --background --factory-startup --python outils/blender/kit/kit_modulaire.py -- <dossier_glb> <dossier_rendus> <rapport.json>
import json
import math
import os
import random
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "..", "voilier"))
import bmesh  # noqa: E402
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
J = 0.001                       # jeu aux joints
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
    m.boite((x0, y0 + 0.09, z0), (x1, y1 - 0.02, z1), "joint")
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
            a = 0.018
            # bords d'assemblage droits : seul le parement (y) varie
            m.boite((x + a if x > x0 else x0, y0 - deb, z + a if z > 0 else z), (x + l - a if x + l < x1 - 1e-6 else x1, y0 + 0.11, z + h - a), "pierre")
            x += l
        z += h


def planches(m, x0, x1, z0, z1, rnd):
    """Bardage vertical de planches inégales (dehors et dedans), sur une âme pleine."""
    m.boite((x0, 0.14, z0), (x1, EP - 0.06, z1), "bois")
    m.boite((x0, EP - 0.07, z0), (x1, EP - 0.02 - rnd.uniform(0, 0.006), z1), "chaux")
    for (ya, yb) in ((0.08, 0.15),):
        x = x0
        while x < x1 - 0.02:
            l = min(rnd.uniform(0.15, 0.42), x1 - x)
            if x1 - (x + l) < 0.12:
                l = x1 - x
            s = rnd.uniform(0, 0.05)
            d = -s if ya < 0.3 else 0.0
            m.boite((x + (0.008 if x > x0 else 0), ya + d, z0), (x + l - (0.008 if x + l < x1 - 1e-6 else 0), yb + d, z1), "bois")
            x += l


def lambris(m, x0, x1, z1, rnd):
    """Bas des murs, côté intérieur : planches sur toute la hauteur du socle, et une plinthe."""
    x = x0
    while x < x1 - 0.02:
        l = min(rnd.uniform(0.15, 0.36), x1 - x)
        if x1 - (x + l) < 0.12:
            l = x1 - x
        m.boite((x + (0.008 if x > x0 else 0), EP - 0.03, 0.18), (x + l - (0.008 if x + l < x1 - 1e-6 else 0), EP - 0.005 - rnd.uniform(0, 0.012), z1), "bois")
        x += l
    m.boite((x0, EP - 0.03, 0.0), (x1, EP, 0.18), "sol")


def mur_plein(nom, L=2.0, graine=1):
    r = random.Random(graine)
    m = C.Maillage(nom)
    x0, x1 = J, L - J
    pierres(m, x0, x1, 0, SOCLE, r, 0.0, EP - 0.02)
    lambris(m, x0, x1, SOCLE, r)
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
        pierres(m, x0, x1, 0, SOCLE, r, 0.0, EP - 0.02)
        lambris(m, x0, x1, SOCLE, r)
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
        secs.append([V(x, -0.06, PORTE_H), V(x, EP, PORTE_H), V(x, EP, zt), V(x, -0.06, zt)])
    m.loft(secs, "boiserie")
    m.boite((J, 0.02, H - 0.25), (L - J, EP, H), "bois")
    return fini(m, [((J, 0, 0), (a, EP, H)), ((b, 0, 0), (L - J, EP, H)), ((a, 0, PORTE_H), (b, EP, H))])


def porte():
    """Battant, origine sur la charnière (bord gauche, face extérieure) ; s'ouvre vers l'extérieur."""
    m = C.Maillage("cabane_porte")
    r = random.Random(3)
    w = PORTE_L + 0.04          # recouvre le cadre de 4 cm du côté libre et en haut (plus de jour autour)
    x = 0.0
    while x < w - 0.02:
        l = min(r.uniform(0.22, 0.32), w - x)
        if w - (x + l) < 0.14:
            l = w - x
        m.boite((x, -0.08, 0.01), (x + l - 0.004, -0.004, PORTE_H + 0.04), "bois")
        x += l
    for z in (0.45, 1.5, 2.55):
        m.boite((0.08, -0.004, z - 0.11), (w - 0.12, 0.04, z + 0.11), "bois")
        m.boite((0.015, -0.095, z - 0.04), (w * 0.7, -0.08, z + 0.04), "metal")       # penture
    m.boite((w - 0.2, -0.16, 1.15), (w - 0.12, -0.08, 1.45), "metal")                  # poignée
    return fini(m, [((0.0, -0.095, 0.01), (w, 0.04, PORTE_H + 0.04))])


def mur_fenetre():
    r = random.Random(11)
    m = C.Maillage("cabane_mur_fenetre")
    L, a, b, z0, z1, c = 2.0, 0.4, 1.6, 1.1, 2.5, 0.12
    pierres(m, J, L - J, 0, z0 - 0.1, r, 0.0, EP - 0.02)
    lambris(m, J, L - J, z0 - 0.1, r)
    m.boite((J, -0.12, z0 - 0.1), (L - J, EP, z0), "pierre")                              # appui débordant (goutte d'eau)
    planches(m, J, a - c, z0, H - 0.25, r); planches(m, b + c, L - J, z0, H - 0.25, r)
    planches(m, a - c, b + c, z1 + c, H - 0.25, r)
    m.boite((a - c, -0.05, z0), (a, EP, z1), "boiserie"); m.boite((b, -0.05, z0), (b + c, EP, z1), "boiserie")
    m.boite((a - c, -0.05, z1), (b + c, EP, z1 + c), "boiserie")
    m.boite((a, 0.3, z0), (b, 0.33, z1), "ciel")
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
        if z + h >= H - 0.01:      # sous l'égout : en retrait, le toit pentu passe à ras
            dx = dy = -0.05
        m.boite((-dx, -dy, z), (EP - J, EP - J, z + h - 0.012 if z + h < H else H), "pierre")
        z += h
    return fini(m, [((0, 0, 0), (EP - J, EP - J, H))])


# Quatre maisons du village, quatre silhouettes : pente du toit, flèche du faîte, sens du faux aplomb, ajouts, volets.
VAR = next((a.split("=")[1] for a in args if a.startswith("--variante=")), "a")
#          montée  penche x  penche y  flèche  ajouts                    boiserie        ardoise (teinte)
VARIANTES = {"a": (3.4, 2.4, 0.8, 0.38, ("bois",), "boiserie_usee", (1.0, 1.0, 1.0)),
             "b": (4.7, -1.8, 0.5, 0.2, ("appentis",), "boiserie_bleue", (0.92, 0.97, 1.06)),
             "c": (2.5, 1.4, -0.6, 0.48, ("porche", "bois"), "boiserie_verte", (1.06, 1.0, 0.93)),
             "d": (3.9, -2.8, 0.3, 0.3, ("appentis_est", "porche"), "boiserie_ocre", (0.9, 0.95, 0.95))}[VAR]
NOM = "cabane_croche_" + VAR
DEMI, DEB, MONTEE = 4.7, 0.85, VARIANTES[0]                         # demi-portée (dehors), débord, hauteur du faîte
PENTE = MONTEE / DEMI


def z_toit(d):
    """Dessous du toit à la distance d (horizontale) du faîte."""
    return H + MONTEE - d * PENTE


TREMIE = (0.06, 1.02, 0.62, 1.78)      # x0, x1, d0, d1 : le passage de la cheminée (souche de 1,0 × 0,8 m, 8 cm de jeu)


def toit_pan(nom, graine, rive=0, tremie=False):
    """Pan de 2 m : x le long du faîte, y = distance au faîte. Repère : z = 0 au dessus des murs. Rangs d'ardoises."""
    r = random.Random(graine)
    m = C.Maillage(nom)
    L = 2.0
    n_rangs = 11
    d0, d1 = 0.02, DEMI + DEB
    zz = lambda d: MONTEE - d * PENTE
    voliges = [(J, L - J, d0, d1)] if not tremie else [(J, L - J, d0, TREMIE[2]), (J, L - J, TREMIE[3], d1), (J, TREMIE[0], TREMIE[2], TREMIE[3]), (TREMIE[1], L - J, TREMIE[2], TREMIE[3])]
    for (xa_, xb_, da_, db_) in voliges:
        m.loft([[V(x, da_, zz(da_) + 0.03), V(x, db_, zz(db_) + 0.03), V(x, db_, zz(db_) + 0.13), V(x, da_, zz(da_) + 0.13)] for x in (xa_, xb_)], "sol")
    if tremie:      # solin de zinc autour de la souche : rien ne laisse voir le voligeage
        t0, t1, t2, t3 = TREMIE
        for (xa_, xb_, da_, db_) in ((J, L - J if t1 + 0.5 > L else t1 + 0.4, t2 - 0.4, t2), (J, t1 + 0.4, t3, t3 + 0.45), (J, t0, t2, t3), (t1, t1 + 0.4, t2, t3)):
            m.loft([[V(x, da_, zz(da_) + 0.132), V(x, db_, zz(db_) + 0.132), V(x, db_, zz(db_) + 0.168), V(x, da_, zz(da_) + 0.168)] for x in (xa_, xb_)], "metal")
    for k in range(n_rangs):
        a, b = d0 + (d1 - d0) * k / n_rangs, d0 + (d1 - d0) * (k + 1) / n_rangs
        x = J
        while x < L - J - 0.02:
            l = min(r.uniform(0.28, 0.5), L - J - x)
            if L - J - (x + l) < 0.2:
                l = L - J - x
            s = r.uniform(0, 0.025)
            bb = b + (r.uniform(0.0, 0.26) if k == n_rangs - 1 else 0.06 + r.uniform(-0.03, 0.03))   # égout et pureaux irréguliers
            sec = lambda xx: [V(xx, a, zz(a) + 0.135), V(xx, bb, zz(bb) + 0.17), V(xx, bb, zz(bb) + 0.21 + s), V(xx, a, zz(a) + 0.17)]
            xa, xb = x, x + l - (0.008 if x + l < L - J - 1e-6 else 0)
            if rive < 0 and x <= J + 1e-6:
                xa -= r.uniform(0.0, 0.24)
            if rive > 0 and x + l >= L - J - 1e-6:
                xb += r.uniform(0.0, 0.24)
            if tremie and b + 0.12 > TREMIE[2] and a - 0.02 < TREMIE[3]:      # ardoises coupées au droit de la souche
                for (u, v_) in ((xa, min(xb, TREMIE[0])), (max(xa, TREMIE[1]), xb)):
                    if v_ - u > 0.03:
                        m.loft([sec(u), sec(v_)], "ardoise")
            else:
                m.loft([sec(xa), sec(xb)], "ardoise")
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


def plancher_long():
    r = random.Random(20)
    m = C.Maillage("cabane_plancher_8x10")
    m.boite((J, J, 0), (8 - J, 10 - J, 0.02), "joint")
    x = J
    while x < 8 - J - 0.02:
        l = min(r.uniform(0.2, 0.34), 8 - J - x)
        if 8 - J - (x + l) < 0.16:
            l = 8 - J - x
        y = J
        reste = r.uniform(1.0, 4.0)
        while y < 10 - J - 0.02:
            ll = min(reste, 10 - J - y)
            if 10 - J - (y + ll) < 0.8:
                ll = 10 - J - y
            m.boite((x, y, 0.02), (x + l - 0.008, y + ll - (0.006 if y + ll < 10 - J - 1e-6 else 0), 0.06 - r.uniform(0, 0.005)), "sol")
            y += ll
            reste = r.uniform(2.6, 4.6)
        x += l
    return fini(m, [((J, J, 0), (8 - J, 10 - J, 0.06))])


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
    m.loft(secs, "sol")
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
            bt = 0.0 if x <= J + 1e-6 or x + l >= L - J - 1e-6 else 1.0
            m.boite((x, -r.uniform(0, 0.05), z), (x + l - 0.012, ep + bt * r.uniform(0, 0.05), z + hh - 0.012), "pierre")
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


def fruit_phare(z):
    """Rayon extérieur du fût : 4,2 m au sol, 3,3 m sous la galerie (22,5 m) ; l'intérieur reste à 2,6 m."""
    return 3.3 + 0.9 * (1 - min(1.0, z / (5 * H))) ** 1.7


def phare_module(nom, porte_=False, etage=None):
    """Ø 7 m, 4,5 m : mur en 32 secteurs de 0,9 m d'épaisseur, noyau, escalier tournant de 1,85 m, un tour par étage.
    Avec porte : trois secteurs ouverts (2,0 × 3,0 m) là où l'escalier passe déjà au-dessus."""
    m = C.Maillage(nom)
    R, ep, n = 3.5, 0.9, 32
    nr = 10
    # etage=None : fût droit de l'ancien kit ; sinon : fruit, socle élargi (2 assises), consoles au dernier étage
    Rz = (lambda z, rg=9: R) if etage is None else (lambda z, rg=9: fruit_phare(etage * H + z) + (0.35 if etage == 0 and rg < 2 else 0.0))
    # ouvertures : (secteur début, fin, rang début, fin)
    baies = [(28, 32, 0, 3.0 / H * nr)] if porte_ else [(8, 9, 4, 7), (24, 25, 2, 5)]
    for rg in range(nr):
        z0_, z1_ = rg * H / nr, (rg + 1) * H / nr - (J if rg == nr - 1 else 0.0)
        for k in range(n):
            dec = 0.5 if rg % 2 else 0.0
            morceaux = [(k + dec, k + 1 + dec, z0_)]
            for (b0, b1, r0, r1) in baies:
                if not (r0 <= rg < r1):
                    continue
                nv = []
                for (u0, u1, zb) in morceaux:
                    if rg + 1 > r1:                      # rang à cheval sur le linteau : la pierre commence au-dessus
                        if u1 > b0 and u0 < b1:
                            nv.append((u0, u1, r1 * H / nr))
                        else:
                            nv.append((u0, u1, zb))
                        continue
                    if u1 <= b0 or u0 >= b1:
                        nv.append((u0, u1, zb))
                    else:
                        if u0 < b0:
                            nv.append((u0, b0, zb))
                        if u1 > b1:
                            nv.append((b1, u1, zb))
                morceaux = nv
            for (u0, u1, zb) in morceaux:
                a0, a1 = math.tau * u0 / n, math.tau * u1 / n
                da = 0.012 * (((k * 7 + rg * 13) % 5) - 2) / 2
                qq = lambda z: [V(rr * math.cos(a), rr * math.sin(a), z) for (rr, a) in ((R - ep, a0 + 0.003), (Rz(z, rg) + da, a0 + 0.003), (Rz(z, rg) + da, a1 - 0.003), (R - ep, a1 - 0.003))]
                m.loft([qq(zb), qq(z1_ - (0.014 if rg < nr - 1 else 0))], "pierre")
            ferme = all(not (b0 <= k < b1 and r0 <= rg < r1) for (b0, b1, r0, r1) in baies)
            if ferme:
                vide = lambda j: any(b0 <= j % n < b1 and r0 <= rg < r1 for (b0, b1, r0, r1) in baies)
                a0, a1 = math.tau * k / n + (0.012 if vide(k - 1) else -0.002), math.tau * (k + 1) / n - (0.012 if vide(k + 1) else -0.002)      # le mortier ne dépasse pas dans l'embrasure
                qj = lambda z: [V(rr * math.cos(a), rr * math.sin(a), z) for (rr, a) in ((R - ep + 0.03, a0), (Rz(z) - 0.05, a0), (Rz(z) - 0.05, a1), (R - ep + 0.03, a1))]
                # volumes fermés qui se recouvrent de 2 mm : soudés bord à bord, leurs normales se retournaient (faces invisibles en jeu)
                m.loft([qj(z0_ - (0.002 if rg and not any(b0 <= k < b1 and r0 <= rg - 1 < r1 for (b0, b1, r0, r1) in baies) else 0)),
                        qj(z1_ + (0.002 if rg < nr - 1 and not any(b0 <= k < b1 and r0 <= rg + 1 < r1 for (b0, b1, r0, r1) in baies) else 0))], "joint")
    if not porte_:
        for (b0, b1, r0, r1) in baies:
            am, zc_, hz = math.tau * (b0 + 0.5) / n, (r0 + r1) / 2 * H / nr, (r1 - r0) / 2 * H / nr - 0.01
            u_, t_ = V(math.cos(am), math.sin(am), 0), V(-math.sin(am), math.cos(am), 0)
            m.boite_orientee(u_ * 3.1 + V(0, 0, zc_), u_ * 0.015, t_ * 0.29, V(0, 0, hz), "ciel")
            m.boite_orientee(u_ * 3.1 + V(0, 0, zc_), u_ * 0.04, t_ * 0.025, V(0, 0, hz), "boiserie")
            m.boite_orientee(u_ * 3.1 + V(0, 0, zc_), u_ * 0.04, t_ * 0.29, V(0, 0, 0.025), "boiserie")
    m.tube([V(0, 0, 0), V(0, 0, H - J)], 0.75, 16, "pierre")
    for k in range(26):
        a0, a1 = math.tau * k / 26, math.tau * (k + 1) / 26
        z = (k + 1) * H / 26 - (J if k == 25 else 0)
        q = [V(rr * math.cos(a), rr * math.sin(a), 0) for (rr, a) in ((0.74, a0), (2.61, a0), (2.61, a1), (0.74, a1))]
        m.loft([[p + V(0, 0, max(0.0, z - 0.14)) for p in q], [p + V(0, 0, z) for p in q]], "pierre")
    if etage == 4:              # corniche et 16 consoles en encorbellement sous la galerie
        for k in range(32):
            a0, a1 = math.tau * k / 32, math.tau * (k + 1) / 32
            qc = lambda re, z: [V(rr * math.cos(a), rr * math.sin(a), z) for (rr, a) in ((3.2, a0 + 0.004), (re, a0 + 0.004), (re, a1 - 0.004), (3.2, a1 - 0.004))]
            m.loft([qc(3.4, 3.0), qc(3.5, 3.08), qc(3.5, 3.22), qc(3.4, 3.28)], "claire")
            m.loft([qc(3.6, H - 0.3), qc(3.72, H - 0.22), qc(3.72, H - J)], "claire")
        for k in range(16):
            a = math.tau * (k + 0.5) / 16
            u_, t_ = V(math.cos(a), math.sin(a), 0), V(-math.sin(a), math.cos(a), 0)
            pr_ = ((3.2, 3.3), (3.4, 3.3), (3.52, 3.62), (3.72, 3.95), (4.02, 4.16), (4.08, 4.28), (4.08, H - J), (3.2, H - J))
            m.loft([[u_ * r_ + V(0, 0, z_) + t_ * s_ for (r_, z_) in pr_] for s_ in (0.17, -0.17)], "claire")
    ob = fini_copie(m)
    # dedans, les murs sont chaulés (valeurs séparées : murs clairs, marches de pierre, bois foncé)
    ob.data.materials.append(mats["chaux"]); ic = len(ob.data.materials) - 1
    for p in ob.data.polygons:
        rc = math.hypot(p.center.x, p.center.y)
        if 2.5 < rc < 2.64 and p.normal.x * p.center.x + p.normal.y * p.center.y < -0.5 * rc:
            p.material_index = ic
    c = C.Maillage("c")
    for k in range(n):
        a0, a1 = math.tau * k / n, math.tau * (k + 1) / n
        q = lambda z: [V(rr * math.cos(a), rr * math.sin(a), z) for (rr, a) in ((R - ep, a0), (Rz(z), a0), (Rz(z), a1), (R - ep, a1))]
        z_ = 3.0 if porte_ and k >= 28 else 0.0
        c.loft([q(z_), q(H)], "pierre")
        if etage == 0 and not (porte_ and k >= 28):
            c.loft([[v * (1 + 0.35 / 4.2 if (v.x ** 2 + v.y ** 2) > 9 else 1) for v in q(0)], [V(v.x * 1.085, v.y * 1.085, v.z) if (v.x ** 2 + v.y ** 2) > 9 else v for v in q(0.9)]], "pierre")
    c.tube([V(0, 0, 0), V(0, 0, H)], 0.75, 12, "pierre")
    for k in range(26):
        a0, a1 = math.tau * k / 26, math.tau * (k + 1) / 26
        z = (k + 1) * H / 26
        q = [V(rr * math.cos(a), rr * math.sin(a), 0) for (rr, a) in ((0.74, a0), (2.61, a0), (2.61, a1), (0.74, a1))]
        c.loft([[p + V(0, 0, max(0.0, z - 0.14)) for p in q], [p + V(0, 0, z) for p in q]], "pierre")
    bpy.data.objects.remove(cols[nom], do_unlink=True)
    cols[nom] = c.objet(materiaux=mats); cols[nom].name = nom + "_col"; cols[nom].hide_render = True
    return ob


def phare_entree():
    """Chambranle et battant du phare, dans l'axe de la baie (x local = vers dehors) ; battant : origine sur la charnière."""
    m = C.Maillage("phare_chambranle")
    for sy in (-1, 1):
        m.boite((2.95, min(sy * 0.93, sy * 1.21), 0), (3.07, max(sy * 0.93, sy * 1.21), 2.99), "boiserie")
    m.boite((2.95, -0.93, 2.96), (3.07, 0.93, 2.99), "boiserie")
    fini_copie(m)
    m = C.Maillage("phare_porte")
    for k in range(6):
        m.boite((0.0, 0.015 + k * 0.303, 0.03), (0.07, 0.015 + (k + 1) * 0.303 - 0.008, 2.93), "bois")
    for z in (0.5, 1.5, 2.5):
        m.boite((0.07, 0.015, z - 0.05), (0.085, 1.4, z + 0.05), "metal")
    fini_copie(m)


def fini_copie(m):
    """Collision = la forme exacte (pièces simples)."""
    ob = m.objet(materiaux=mats)
    pieces[ob.name] = ob
    c = bpy.data.objects.new(ob.name + "_col", ob.data.copy()); sc.collection.objects.link(c)
    c.hide_render = True
    cols[ob.name] = c
    return ob


def lanterne():
    """Lanterne du phare : galerie, garde-corps de 1,1 m, cage vitrée à 12 montants, coupole ; trémie au-dessus de l'escalier."""
    m = C.Maillage("phare_lanterne")
    for k in range(32):
        a0, a1 = math.tau * k / 32, math.tau * (k + 1) / 32
        q = lambda r0, r1, z: [V(rr * math.cos(a), rr * math.sin(a), z) for (rr, a) in ((r0, a0), (r1, a0), (r1, a1), (r0, a1))]
        m.loft([q(2.62, 4.2, 0), q(2.62, 4.2, 0.25)], "pierre")                       # galerie : le vide central laisse l'escalier
        if k % 2 == 0:
            m.tube([V(4.1 * math.cos(a0), 4.1 * math.sin(a0), 0.25), V(4.1 * math.cos(a0), 4.1 * math.sin(a0), 1.35)], 0.03, 6, "metal")
        m.tube([V(4.1 * math.cos(a), 4.1 * math.sin(a), 1.35) for a in (a0, a1)], 0.035, 6, "metal")
    for k in range(12):
        a = math.tau * k / 12
        p = V(2.72 * math.cos(a), 2.72 * math.sin(a), 0.25)
        m.tube([p, p + V(0, 0, 3.2)], 0.07, 6, "metal")
        a2 = math.tau * (k + 1) / 12
        if k != 1:                                                        # un pan ouvert : la sortie sur la galerie
            q = [V(2.70 * math.cos(b), 2.70 * math.sin(b), z) for (b, z) in ((a + 0.018, 0.935), (a2 - 0.018, 0.935), (a2 - 0.018, 3.455), (a + 0.018, 3.455))]
            nrm = V(math.cos((a + a2) / 2), math.sin((a + a2) / 2), 0) * 0.02
            m.loft([[v - nrm for v in q], [v + nrm for v in q]], "ciel")
            q = [V(2.70 * math.cos(b), 2.70 * math.sin(b), z) for (b, z) in ((a + 0.018, 0.25), (a2 - 0.018, 0.25), (a2 - 0.018, 0.935), (a + 0.018, 0.935))]
            m.loft([[v - nrm * 2 for v in q], [v + nrm * 2 for v in q]], "pierre")
    prof = lambda rr, z: [V(rr * math.cos(math.tau * k / 24), rr * math.sin(math.tau * k / 24), z) for k in range(24)]
    m.loft([prof(3.0, 3.46), prof(3.0, 3.62), prof(2.5, 4.2), prof(1.5, 4.75), prof(0.25, 5.0)], "metal")
    m.tube([V(0, 0, 5.0), V(0, 0, 5.9)], [0.12, 0.02], 8, "metal")
    m.tube([V(0, 0, 0), V(0, 0, 1.1)], 0.75, 16, "pierre")                             # socle du feu, dans l'axe du noyau
    # appareil d'éclairage éteint : table de laiton, lampe à huile, lentille à échelons (tambour et couronnes de prismes),
    # ouverte de deux pans vers l'arrivée : la porte de service, par où on voit la lampe
    m.tube([V(0, 0, 1.1), V(0, 0, 1.16)], 0.7, 24, "laiton")
    m.tube([V(0, 0, 1.16), V(0, 0, 1.2), V(0, 0, 1.42), V(0, 0, 1.46)], [0.1, 0.17, 0.17, 0.06], 12, "laiton")      # réservoir
    m.tube([V(0, 0, 1.46), V(0, 0, 1.56), V(0, 0, 1.6)], [0.06, 0.06, 0.08], 10, "laiton")
    m.tube([V(0, 0, 1.6), V(0, 0, 1.68), V(0, 0, 1.78), V(0, 0, 2.0)], [0.05, 0.09, 0.07, 0.045], 10, "ciel")        # verre de lampe
    ns, libres = 24, (2, 3, 4, 5)
    an = lambda r_, z_, k: V(r_ * math.cos(math.tau * k / ns), r_ * math.sin(math.tau * k / ns), z_)
    prismes = [(1.24 + 0.085 * i, 0.50 + 0.016 * i) for i in range(4)] + [(1.6, 0.62)] + [(2.02 + 0.085 * i, 0.55 - 0.05 * i) for i in range(6)]
    for (z_, r_) in prismes:
        hz = 0.36 if abs(z_ - 1.6) < 1e-6 else 0.07
        for k in range(ns):
            if k in libres:
                continue
            m.loft([[an(r_ - 0.05, z_, j), an(r_, z_, j), an(r_ + (0.06 if hz > 0.1 else 0.045), z_ + hz / 2, j), an(r_, z_ + hz, j), an(r_ - 0.05, z_ + hz, j)] for j in (k + 1, k)], "ciel")
    for k in (6, 12, 18, 24, 2):
        m.tube([an(0.6, 1.16, k), an(0.7, 1.6, k), an(0.7, 1.98, k), an(0.4, 2.4, k), an(0.16, 2.56, k)], 0.022, 6, "laiton")
    for (z_, r_) in ((1.585, 0.64), (1.985, 0.64)):
        for k in range(ns):
            if k not in libres:
                m.tube([an(r_, z_, k), an(r_, z_, k + 1)], 0.018, 6, "laiton")
    m.tube([V(0, 0, 2.54), V(0, 0, 2.62), V(0, 0, 2.7)], [0.22, 0.2, 0.04], 16, "laiton")
    return fini_copie(m)


def quai(nom, graine):
    r = random.Random(graine)
    m = C.Maillage(nom)
    x = J
    while x < 2 - J - 0.02:
        l = min(r.uniform(0.16, 0.34), 2 - J - x)
        if 2 - J - (x + l) < 0.13:
            l = 2 - J - x
        m.boite((x, r.uniform(-0.06, 0.04), -0.07 - r.uniform(0, 0.02)), (x + l - (0.01 if x + l < 2 - J - 1e-6 else 0), 4.5 + r.uniform(-0.04, 0.06), r.uniform(-0.012, 0)), "bois")
        x += l
    for y in (0.35, 2.25, 4.15):
        m.boite((J, y - 0.1, -0.3), (2 - J, y + 0.1, -0.092), "bois")
    return fini(m, [((J, 0, -0.09), (2 - J, 4.5, 0))])


def pieu():
    m = C.Maillage("quai_pieu")
    m.tube([V(0, 0, -4), V(0.03, 0.01, -2), V(0.08, 0.03, 0), V(0.1, 0.04, 1.0)], [0.24, 0.225, 0.21, 0.2], 10, "bois")
    for z in (0.62, 0.7, 0.78):
        m.tube([V(0.09 + 0.23 * math.cos(math.tau * k / 12), 0.035 + 0.23 * math.sin(math.tau * k / 12), z) for k in range(13)], 0.035, 5, "cordage", fermer=False)
    return fini_copie(m)


def cheminee():
    """Cheminée adossée au pignon (dos en +y, foyer ouvert vers la pièce en -y) : âtre au sol, ouverture de 1,1 × 1,0 m,
    linteau de bois, hotte qui se resserre, conduit, trémie, souche penchée d'environ 5° vers l'est (+x), solin. Suie dans
    le foyer et en traînée sous la hotte. Origine : axe du conduit, au sol ; +x vers le faîte."""
    r = random.Random(51)
    m = C.Maillage("cabane_cheminee")
    ex, ey, dos = 0.5, 0.4, 0.38
    zt = H + MONTEE - 1.2 * PENTE
    haut = zt + 2.6
    # âtre et foyer
    m.boite((-0.9, -1.1, 0.065), (0.9, -0.5, 0.12), "pierre")
    m.boite((-0.9, -0.5, 0.065), (0.9, dos, 0.12), "suie")
    m.boite((-0.55, dos - 0.1, 0.12), (0.55, dos, 1.5), "suie")
    for rg in range(10):                                                        # briques réfractaires, joints croisés
        zb = 0.12 + rg * 0.1
        x = -0.53 - (0.11 if rg % 2 else 0.0)
        while x < 0.53:
            a_, b_ = max(x, -0.53), min(x + 0.22, 0.53)
            if b_ - a_ > 0.03:
                m.boite((a_ + 0.004, dos - 0.13 - r.uniform(0, 0.008), zb + 0.004), (b_ - 0.004, dos - 0.095, zb + 0.096), "brique")
            x += 0.22
        for sx in (-1, 1):
            y = -0.46 - (0.11 if rg % 2 else 0.0)
            while y < dos - 0.14:
                a_, b_ = max(y, -0.46), min(y + 0.22, dos - 0.14)
                if b_ - a_ > 0.03:
                    m.boite((min(sx * 0.505, sx * 0.535), a_ + 0.004, zb + 0.004), (max(sx * 0.505, sx * 0.535), b_ - 0.004, zb + 0.096), "brique")
                y += 0.22
    an_ = lambda f, z: [V(0.46 * f * math.cos(math.tau * k / 14) * (1 + 0.12 * math.sin(k * 2.3)), -0.05 + 0.27 * f * math.sin(math.tau * k / 14) * (1 + 0.1 * math.cos(k * 1.7)), z) for k in range(14)]
    m.loft([an_(1.0, 0.118), an_(0.75, 0.145), an_(0.3, 0.16)], "cendre")
    for sx in (-1, 1):
        z = 0.12
        while z < 1.1:
            h = min(r.uniform(0.26, 0.36), 1.12 - z)
            if 1.12 - (z + h) < 0.14:
                h = 1.12 - z
            m.boite((min(sx * 0.56, sx * 0.9), -0.5 - r.uniform(0, 0.03), z), (max(sx * 0.56, sx * 0.9), dos, z + h - 0.014), "pierre")
            z += h
        m.boite((min(sx * 0.53, sx * 0.56), -0.48, 0.12), (max(sx * 0.53, sx * 0.56), dos, 1.12), "suie")
    m.boite((-1.0, -0.6, 1.12), (1.0, -0.36, 1.36), "bois")                     # linteau
    m.boite((-1.05, -0.68, 1.36), (1.05, -0.3, 1.42), "bois")                    # tablette
    # hotte : se resserre de 1,8 × 0,9 m à la section du conduit
    sec = lambda x, y0, z: [V(-x, y0, z), V(x, y0, z), V(x, dos, z), V(-x, dos, z)]
    def anneau(x, y0, z):      # avant divisé en 12 pour porter le dégradé de suie
        return [V(-x + 2 * x * k / 12, y0, z) for k in range(13)] + [V(x, dos, z), V(-x, dos, z)]
    prof_ = [(1.42, 0.9, 0.5), (1.6, 0.86, 0.5)] + [(1.6 + 1.3 * k / 5, 0.86 + (ex - 0.86) * k / 5, 0.5 + (ey - 0.5) * k / 5) for k in range(1, 6)]
    for (za, xa, ya), (zb, xb, yb) in zip(prof_, prof_[1:]):
        m.loft([anneau(xa, -ya, za), anneau(xb, -yb, zb - 0.014)], "pierre")
    m.boite((-0.5, -0.36, 1.12), (0.5, dos, 1.42), "suie")
    # bûches et chenets
    for (x, z, a) in ((-0.1, 0.2, 0.1), (0.12, 0.21, -0.12), (0.0, 0.34, 0.05)):
        m.tube([V(x - 0.36, -0.05 + a, z), V(x + 0.34, 0.02 - a, z)], 0.08, 7, "bois")
    for x in (-0.3, 0.3):
        m.boite((x - 0.02, -0.3, 0.12), (x + 0.02, 0.2, 0.15), "metal"); m.boite((x - 0.02, -0.3, 0.12), (x + 0.02, -0.26, 0.42), "metal")
    # conduit et souche
    z = 2.9
    while z < haut - 0.05:
        h = min(r.uniform(0.28, 0.4), haut - z)
        if haut - (z + h) < 0.15:
            h = haut - z
        o = 0.09 * max(0.0, z - zt - 0.5)
        c = r.uniform(-0.12, 0.12)
        for (xa, xb) in ((-ex, c - 0.006), (c + 0.006, ex)):
            m.boite((xa + o, -ey, z), (xb + o, dos, z + h - 0.016), "pierre")
        z += h
    o = 0.09 * (haut - zt - 0.5)
    m.boite((-0.62 + o, -0.52, haut), (0.62 + o, 0.5, haut + 0.14), "ardoise")
    m.tube([V(o, 0, haut + 0.14), V(o + 0.05, 0, haut + 0.6)], [0.18, 0.14], 10, "pierre")
    zs = lambda x: zt + x * PENTE + 0.29
    for (xa, xb, y0, y1) in ((-0.78, -ex, -0.6, 0.6), (ex, 0.78, -0.6, 0.6), (-ex, ex, -0.6, -ey), (-ex, ex, dos, 0.6)):
        m.loft([[V(xa, y, zs(xa)), V(xb, y, zs(xb)), V(xb, y, zs(xb) + 0.035), V(xa, y, zs(xa) + 0.035)] for y in (y0, y1)], "ardoise")
    return fini(m, [((-0.9, -0.5, 0.065), (-0.56, dos, 1.12)), ((0.56, -0.5, 0.065), (0.9, dos, 1.12)), ((-0.9, -0.6, 1.12), (0.9, dos, 1.6)), ((-ex, -ey, 1.6), (ex, dos, haut)), ((-0.55, 0.0, 0.065), (0.55, dos, 1.12))])


def couvre_joint(nom="cabane_couvre_joint", dedans=True):
    """Cache la couture entre deux modules de mur, comme un charpentier : poteau dehors, pilier de pierre au socle, latte
    dedans. Origine : la couture, face extérieure du mur (même repère que les murs)."""
    m = C.Maillage(nom)
    for (z0_, z1_, a_, b_) in ((0.0, 0.36, -0.15, 0.16), (0.372, 0.66, -0.11, 0.13), (0.672, 0.985, -0.14, 0.12)):
        m.boite((a_, -0.135, z0_), (b_, -0.076, z1_), "pierre")
    m.boite((-0.085, -0.07, 1.345), (0.09, 0.027, 4.245), "bois")
    if dedans:
        m.boite((-0.06, EP + 0.003, 0.066), (0.06, EP + 0.04, 4.24), "bois")
    return fini(m, [((-0.13, -0.135, 0.0), (0.15, -0.076, 0.985)), ((-0.085, -0.07, 1.345), (0.09, 0.027, 4.245))] + ([((-0.06, EP + 0.003, 0.066), (0.06, EP + 0.04, 4.24))] if dedans else []))


def couvre_angle():
    """Baguette dans l'angle intérieur (origine : l'angle ; +x et +y vers la pièce)."""
    m = C.Maillage("cabane_couvre_angle")
    m.boite((0.004, 0.004, 0.066), (0.075, 0.075, 4.42), "bois")
    return fini(m, [((0.004, 0.004, 0.066), (0.075, 0.075, 4.42))])


def muret():
    r = random.Random(53)
    m = C.Maillage("muret_pierre_seche")
    z = 0.0
    while z < 1.0:
        h = r.uniform(0.18, 0.28)
        x = J
        f = 0.1 * z
        while x < 2 - J - 0.02:
            l = min(r.uniform(0.25, 0.5), 2 - J - x)
            if 2 - J - (x + l) < 0.18:
                l = 2 - J - x
            m.boite((x, f + r.uniform(0, 0.03), z), (x + l - (0.012 if x + l < 2 - J - 1e-6 else 0), 0.7 - f - r.uniform(0, 0.03), z + h - 0.01 + r.uniform(-0.02, 0)), "pierre")
            x += l
        z += h
    return fini(m, [((J, 0, 0), (2 - J, 0.7, z))])


def eboulis():
    r = random.Random(57)
    m = C.Maillage("ruine_eboulis")
    poses = []
    for _ in range(46):
        a, d = r.uniform(0, math.tau), 1.45 * math.sqrt(r.random())
        t = r.uniform(0.16, 0.36)
        z = 0.75 * (1 - d / 1.5) * r.uniform(0.5, 1.0)
        ax = Matrix.Rotation(r.uniform(0, 3), 3, "Z") @ Matrix.Rotation(r.uniform(-0.4, 0.4), 3, "X")
        m.boite_orientee((d * math.cos(a), d * math.sin(a), z + t * 0.76), ax @ V(t, 0, 0), ax @ V(0, t * 0.7, 0), ax @ V(0, 0, t * 0.5), "pierre")
    ob = fini(m, [])
    c = C.Maillage("c")
    an = lambda rr, z: [V(rr * math.cos(math.tau * k / 12), rr * math.sin(math.tau * k / 12), z) for k in range(12)]
    c.loft([an(1.75, 0), an(0.9, 0.6), an(0.3, 0.95)], "pierre")
    v = cols[ob.name]; bpy.data.objects.remove(v, do_unlink=True)
    cols[ob.name] = c.objet(materiaux=mats); cols[ob.name].name = ob.name + "_col"; cols[ob.name].hide_render = True
    return ob


def colonne():
    m = C.Maillage("ruine_colonne_cassee")
    m.boite((-0.55, -0.55, 0), (0.55, 0.55, 0.25), "claire")
    r = random.Random(59)
    z, ox, oy = 0.25, 0.0, 0.0
    for k in range(4):
        h = r.uniform(0.6, 0.75)
        m.tube([V(ox, oy, z), V(ox, oy, z + h - 0.015)], 0.4 - 0.008 * k, 16, "claire")
        z += h; ox += r.uniform(-0.02, 0.03); oy += r.uniform(-0.02, 0.02)
    an = [V(ox + 0.36 * math.cos(math.tau * k / 16), oy + 0.36 * math.sin(math.tau * k / 16), z) for k in range(16)]
    m.loft([an, [p_ + V(0, 0, 0.05 + 0.4 * max(0, math.cos(math.tau * k / 16)) + r.uniform(0, 0.08)) for k, p_ in enumerate(an)]], "claire")
    return fini_copie(m)


def volets():
    """Deux volets de planches entrouverts (70°), pentures, posés sur l'encadrement de la fenêtre (même repère que le mur)."""
    m = C.Maillage("cabane_volets")
    for sx, xg in ((-1, 0.275), (1, 1.725)):
        d = V(sx * math.cos(math.radians(66)), -math.sin(math.radians(66)), 0); nn = V(d.y, -d.x, 0)
        o = V(xg + sx * 0.02, -0.075, 1.12)
        for k in range(3):
            c = o + d * (0.02 + 0.2 * k + 0.095) + V(0, 0, 0.69)
            m.boite_orientee(c, d * 0.094, nn * 0.02, V(0, 0, 0.685 - 0.012 * (k % 2)), "boiserie")
        for z in (0.2, 1.15):
            m.boite_orientee(o + d * 0.31 + V(0, 0, z) + nn * 0.031, d * 0.28, nn * 0.01, V(0, 0, 0.05), "boiserie")
            m.boite_orientee(o + d * 0.2 + V(0, 0, z + 0.09) - nn * 0.026, d * 0.2, nn * 0.005, V(0, 0, 0.022), "metal")
    return fini(m, [])


def tas_de_bois():
    """Bûches refendues empilées entre deux piquets, sous un bout de voile (2,4 m de long)."""
    r = random.Random(301)
    m = C.Maillage("cabane_bois")
    for x in (0.0, 2.4):
        m.boite((x - 0.05, 0.02, 0.0), (x + 0.05, 0.1, 1.35), "bois"); m.boite((x - 0.05, 0.5, 0.0), (x + 0.05, 0.58, 1.3), "bois")
    z = 0.085
    for g in range(6):
        x = 0.15 + (0.09 if g % 2 else 0)
        while x < 2.25:
            q = r.uniform(0.07, 0.095)
            dx = r.uniform(-0.01, 0.01)
            m.tube([V(x + q, 0.03 + r.uniform(0, 0.06), z), V(x + q + dx, 0.5 + r.uniform(0, 0.07), z)], q, 7, "bois" if r.random() < 0.7 else "reparation")
            x += 2 * q + 0.005
        z += 0.158
    P = [[V(-0.08 + 0.32 * i, -0.06 + 0.12 * j, z - 0.02 + 0.03 * math.sin(i * 1.7 + j) - 0.22 * max(0, (j - 4)) - (0.16 if j == 0 else 0)) for j in range(7)] for i in range(9)]
    m.grille(P, "toile"); m.grille([[p - V(0, 0, 0.012) for p in l] for l in P], "toile", inverse=True)
    return fini(m, [((-0.05, 0.0, 0), (2.45, 0.6, 1.2))])


def appentis():
    """Appentis de 5 m contre un long mur : trois poteaux à contrefiches, sablière, voliges et ardoises ; dessous : bois et casiers.
    Repère : y = 0 la face du mur (vers l'extérieur = -y), x le long."""
    r = random.Random(307)
    m = C.Maillage("cabane_appentis")
    L, prof, zh, zb = 5.0, 2.3, 3.05, 2.3
    zt = lambda y: zh + (zb - zh) * (-y) / prof
    for x in (0.2, L / 2, L - 0.2):
        m.boite((x - 0.09, -prof + 0.12, 0.28), (x + 0.09, -prof + 0.3, zt(-prof + 0.2) - 0.22), "bois")
        m.boite((x - 0.17, -prof + 0.04, 0.0), (x + 0.17, -prof + 0.38, 0.28), "pierre")
        for sx in ((1,) if x < 1 else (-1,) if x > L - 1 else (-1, 1)):
            a, b = V(x, -prof + 0.21, 1.55), V(x + sx * 0.5, -prof + 0.21, zt(-prof + 0.2) - 0.24)
            m.tube([a, b], 0.05, 6, "bois")
    m.boite((0.0, -prof + 0.1, zt(-prof + 0.2) - 0.22), (L, -prof + 0.32, zt(-prof + 0.2) - 0.02), "bois")
    for k in range(9):
        x = 0.15 + (L - 0.3) * k / 8
        m.loft([[V(x - 0.05, y, zt(y) - 0.12), V(x + 0.05, y, zt(y) - 0.12), V(x + 0.05, y, zt(y)), V(x - 0.05, y, zt(y))] for y in (-0.16, -prof - 0.25)], "bois")
    x = -0.15
    while x < L + 0.14:
        l = r.uniform(0.2, 0.32); xb = min(L + 0.15, x + l)
        m.loft([[V(x + 0.004, y, zt(y) + 0.002), V(xb - 0.004, y, zt(y) + 0.002), V(xb - 0.004, y, zt(y) + 0.03), V(x + 0.004, y, zt(y) + 0.03)] for y in (-0.16, -prof - 0.2)], "sol")
        x = xb
    n = 7
    for g in range(n):
        ya, yb = -0.16 - (prof + 0.12) * g / n, -0.16 - (prof + 0.12) * (g + 1) / n - 0.07 - r.uniform(0, 0.04)
        x = -0.2
        while x < L + 0.19:
            l = r.uniform(0.28, 0.5); xb = L + 0.2 if L + 0.2 - (x + l) < 0.2 else x + l
            e = r.uniform(0, 0.02)
            m.loft([[V(x + 0.004, y, zt(y) + z0_), V(xb - 0.004, y, zt(y) + z0_), V(xb - 0.004, y, zt(y) + z0_ + 0.035), V(x + 0.004, y, zt(y) + z0_ + 0.035)] for (y, z0_) in ((ya, 0.034), (yb, 0.066 + e))], "ardoise")
            x = xb
    b = [((x - 0.17, -prof + 0.04, 0), (x + 0.17, -prof + 0.38, zb)) for x in (0.2, L / 2, L - 0.2)]
    return fini(m, b + [((-0.2, -prof - 0.4, zb - 0.2), (L + 0.2, -prof * 0.5, zb + 0.5)), ((-0.2, -prof * 0.5, zb + 0.3), (L + 0.2, -0.16, zh + 0.12))])


def porche():
    """Porche devant la porte : deux poteaux tournés, sablière, petit toit d'ardoises à une pente. Repère de la façade (y < 0 dehors)."""
    r = random.Random(311)
    m = C.Maillage("cabane_porche")
    x0, x1, y1 = 0.45, 3.62, -1.75
    zt = lambda y: 3.78 + 0.38 * y / 1.0 * 1.0
    zt = lambda y: 3.8 + 0.28 * (y + 0.1)
    for x in (x0 + 0.1, x1 - 0.1):
        m.boite((x - 0.16, y1 - 0.06, 0.0), (x + 0.16, y1 + 0.26, 0.3), "pierre")
        m.boite((x - 0.085, y1 + 0.015, 0.3), (x + 0.085, y1 + 0.185, zt(y1 + 0.1) - 0.24), "bois")
        m.tube([V(x, y1 + 0.1, 2.5), V(x + (0.45 if x < 2 else -0.45), y1 + 0.1, zt(y1 + 0.1) - 0.2)], 0.05, 6, "bois")
    m.boite((x0 - 0.1, y1, zt(y1 + 0.1) - 0.24), (x1 + 0.1, y1 + 0.2, zt(y1 + 0.1) - 0.04), "boiserie")
    for k in range(6):
        x = x0 + (x1 - x0) * k / 5
        m.loft([[V(x - 0.045, y, zt(y) - 0.1), V(x + 0.045, y, zt(y) - 0.1), V(x + 0.045, y, zt(y)), V(x - 0.045, y, zt(y))] for y in (-0.16, y1 - 0.25)], "bois")
    n = 5
    for g in range(n):
        ya, yb = -0.16 + (y1 - 0.1 + 0.16) * g / n, -0.16 + (y1 - 0.1 + 0.16) * (g + 1) / n - 0.08
        x = x0 - 0.25
        while x < x1 + 0.24:
            l = r.uniform(0.28, 0.48); xb = x1 + 0.25 if x1 + 0.25 - (x + l) < 0.2 else x + l
            e = r.uniform(0, 0.02)
            m.loft([[V(x + 0.004, y, zt(y) + q), V(xb - 0.004, y, zt(y) + q), V(xb - 0.004, y, zt(y) + q + 0.035), V(x + 0.004, y, zt(y) + q + 0.035)] for (y, q) in ((ya, 0.03), (yb, 0.062 + e))], "ardoise")
            x = xb
    m.loft([[V(x0 - 0.22, y, zt(y) + 0.002), V(x1 + 0.22, y, zt(y) + 0.002), V(x1 + 0.22, y, zt(y) + 0.027), V(x0 - 0.22, y, zt(y) + 0.027)] for y in (-0.16, y1 - 0.2)], "sol")
    return fini(m, [((x0 - 0.06, y1 - 0.06, 0), (x0 + 0.26, y1 + 0.26, 3.2)), ((x1 - 0.26, y1 - 0.06, 0), (x1 + 0.06, y1 + 0.26, 3.2)), ((x0 - 0.25, y1 - 0.3, zt(y1) - 0.1), (x1 + 0.25, -0.16, zt(-0.16) + 0.1))])


def meubles():
    r = random.Random(61)
    m = C.Maillage("meuble_table")
    for k in range(4):
        m.boite((0.005 + k * 0.22, r.uniform(-0.03, 0.02), 0.72), (0.215 + k * 0.22, 2.0 + r.uniform(-0.02, 0.04), 0.77 + r.uniform(0, 0.008)), "meuble")
    for (x, y) in ((0.08, 0.2), (0.72, 0.2), (0.08, 1.7), (0.72, 1.7)):
        m.boite((x, y, 0), (x + 0.09, y + 0.09, 0.72), "meuble")
    m.boite((0.12, 0.23, 0.55), (0.76, 0.27, 0.65), "meuble"); m.boite((0.12, 1.73, 0.55), (0.76, 1.77, 0.65), "meuble")
    fini_copie(m)
    m = C.Maillage("meuble_banc")
    m.boite((0, 0, 0.41), (0.34, 1.8, 0.47), "meuble")
    for y in (0.2, 1.5):
        m.boite((0.04, y, 0), (0.3, y + 0.08, 0.41), "meuble")
    fini_copie(m)
    m = C.Maillage("meuble_coffre")
    m.boite((0, 0, 0.04), (1.0, 0.55, 0.45), "meuble"); m.boite((-0.02, -0.02, 0.45), (1.02, 0.57, 0.6), "boiserie")
    for x in (0.15, 0.78):
        m.boite((x, -0.03, 0.04), (x + 0.07, -0.005, 0.6), "metal")
    fini_copie(m)
    m = C.Maillage("meuble_etagere")
    for x in (0, 1.35):
        m.boite((x, 0, 0), (x + 0.05, 0.35, 2.0), "meuble")
    for z in (0.1, 0.65, 1.2, 1.75):
        m.boite((0.05, 0, z), (1.35, 0.35, z + 0.04), "meuble")
    fini_copie(m)
    m = C.Maillage("meuble_lit_clos")
    m.boite((0, 0, 0), (2.2, 1.1, 0.5), "meuble"); m.boite((0.08, 0.1, 0.5), (2.12, 1.0, 0.66), "toile")
    for x in (0, 2.08):
        m.boite((x, 0, 0.5), (x + 0.12, 0.12, 2.1), "boiserie")
    m.boite((0, 1.02, 0.5), (2.2, 1.1, 2.1), "meuble"); m.boite((-0.03, -0.03, 2.1), (2.23, 1.1, 2.25), "boiserie")
    m.boite((0.12, 0.03, 0.5), (0.75, 0.08, 2.1), "meuble")
    fini_copie(m)


# ---- fabrication
mur_plein("cabane_mur_plein", 2.0, 1); mur_porte(); porte(); mur_fenetre(); angle()
toit_pan("cabane_toit_pan_a", 31); toit_pan("cabane_toit_pan_b", 32); toit_pan("cabane_toit_tremie", 35, 1, True); toit_pan("cabane_toit_rive_g", 33, -1); toit_pan("cabane_toit_rive_d", 34, 1); pignon(); faitage(); plancher(); plancher_long(); poutre(); escalier()
ruine_mur("ruine_mur_a", 2.0, 41); ruine_mur("ruine_mur_b", 4.0, 42); ruine_mur("ruine_mur_c", 6.0, 43); arche(); phare_module("phare_tour"); phare_module("phare_tour_porte", True); phare_entree(); lanterne()
couvre_joint(); couvre_joint("cabane_couvre_joint_ext", False); couvre_angle(); quai("quai_planche_a", 71); quai("quai_planche_b", 72); pieu(); cheminee(); muret(); eboulis(); colonne(); meubles()
volets(); tas_de_bois(); appentis(); porche()
bpy.context.view_layer.update()
tri = {n: C.triangles(o) for n, o in pieces.items()}
for n, t in sorted(tri.items()):
    print("PIECE %-22s %5d triangles" % (n, t))

vides = []
if "--peint" in args:
    sys.path.insert(0, ICI)
    import peindre_kit
    vides = peindre_kit.peindre(pieces, os.path.join(ICI, "..", "..", "..", "jeux", "carte-dechiree", "blender", "textures"))

# ---- cabane d'essai : dedans x 0..8, y 0..10 ; murs dehors.
inst = []


def pose(nom, x, y, z, rz=0.0):
    o = bpy.data.objects.new("essai_%02d_%s" % (len(inst), nom), pieces[nom].data)
    sc.collection.objects.link(o)
    o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, "Z")
    inst.append(o)
    return o


# sud (façade, y = -0,7..0) : porte à gauche (charnière à gauche), mur plein, puis la fenêtre : le battant ouvert ne la cache pas
pose("cabane_mur_porte", 0, -EP, 0); pose("cabane_mur_plein", 4, -EP, 0); pose("cabane_mur_fenetre", 6, -EP, 0)
battant = pose("cabane_porte", 1.1, -EP - 0.06, 0)
for k in range(4):   # nord : parement vers +y
    pose("cabane_mur_plein", 2 * k + 2, 10 + EP, 0, 180)
for k in range(5):   # ouest (parement vers -x) et est
    pose("cabane_mur_fenetre" if k == 2 else "cabane_mur_plein", -EP, 2 * k + 2, 0, -90)
    pose("cabane_mur_fenetre" if k == 2 else "cabane_mur_plein", 8 + EP, 2 * k, 0, 90)
pose("cabane_angle", -EP, -EP, 0); pose("cabane_angle", 8 + EP, -EP, 0, 90)
pose("cabane_angle", 8 + EP, 10 + EP, 0, 180); pose("cabane_angle", -EP, 10 + EP, 0, -90)
pose("cabane_plancher_8x10", 0, 0, 0)
for k in range(3):
    pose("cabane_poutre", 0, 2.35 + 2.5 * k, 4.06)
for k in range(6):   # pans : le faîte court en y (x = 4) ; 6 tronçons de 2 m = 12 m (débord de 0,3 au-delà de chaque pignon)
    y = -1.0 + 2 * k
    v = "cabane_toit_pan_a" if k % 2 else "cabane_toit_pan_b"
    vo = v
    # rotation -90 : x local va vers -y ; rotation 90 : x local va vers +y
    pose({0: "cabane_toit_rive_d", 5: "cabane_toit_rive_g"}.get(k, v), 4, y + 2, H, -90)
    pose({0: "cabane_toit_rive_g", 5: "cabane_toit_tremie"}.get(k, vo), 4, y, H, 90)
    pose("cabane_faitage", 4, y, H, 90)
pose("cabane_pignon", -EP, -EP, H); pose("cabane_pignon", 8 + EP, 10 + EP, H, 180)
# mobilier (2 m de passage), cheminée contre le pignon nord, à l'extérieur
pose("cabane_cheminee", 2.8, 9.54, 0, 0)
for x in (4, 6):
    pose("cabane_couvre_joint", x, -EP, 0)
for x in (2, 4, 6):
    pose("cabane_couvre_joint_ext" if x == 2 else "cabane_couvre_joint", x, 10 + EP, 0, 180)
for (x, y, a) in ((0, 0, 0), (8, 0, 90), (8, 10, 180), (0, 10, -90)):
    pose("cabane_couvre_angle", x, y, 0, a)
for y in (2, 4, 6, 8):
    pose("cabane_couvre_joint", -EP, y, 0, -90); pose("cabane_couvre_joint", 8 + EP, y, 0, 90)
for (x, y, a) in ((6, -EP, 0), (-EP, 6, -90), (8 + EP, 4, 90)):
    if not (a == -90 and "appentis" in VARIANTES[4]) and not (a == 90 and "appentis_est" in VARIANTES[4]):
        pose("cabane_volets", x, y, 0, a)
if "bois" in VARIANTES[4]:
    pose("cabane_bois", 8 + EP + 0.86, 6.9, 0, 90)
if "appentis" in VARIANTES[4]:
    pose("cabane_appentis", -EP - 0.0, 7.5, 0, -90)
    pose("cabane_bois", -EP - 0.86, 7.3, 0, -90)
if "appentis_est" in VARIANTES[4]:
    pose("cabane_appentis", 8 + EP, 2.5, 0, 90)
    pose("cabane_bois", 8 + EP + 0.86, 2.7, 0, 90)
if "porche" in VARIANTES[4]:
    pose("cabane_porche", 0, -EP, 0)
pose("meuble_table", 4.6, 5.2, 0.062); pose("meuble_banc", 5.9, 5.3, 0.062); pose("meuble_coffre", 6.6, 0.4, 0.062)
pose("meuble_etagere", 0.3, 9.5, 0.062); pose("meuble_lit_clos", 5.4, 8.7, 0.062)
bpy.context.view_layer.update()

# ---- le « croche » : un champ continu appliqué au bâtiment entier (les joints se déforment ensemble). Logique : le vent
# d'ouest pousse la maison vers l'est (2,4° de faux aplomb) et un peu vers le nord (0,8°) ; le faîte fléchit de 38 cm entre
# ses deux pignons ; les longs murs se bombent de 7 cm au milieu. Coupes aux mêmes plans pour toutes les pièces.
PENCHE_X, PENCHE_Y, FLECHE, BOMBE = math.tan(math.radians(VARIANTES[1])), math.tan(math.radians(VARIANTES[2])), VARIANTES[3], 0.07
DROIT = "--droit" in args


def champ(p):
    q = p.copy()
    u = min(1.0, max(0.0, (p.y + 0.7) / 11.4))
    if p.z > H:
        q.z -= FLECHE * math.sin(math.pi * u) ** 2 * min(1.0, (p.z - H) / MONTEE)
    if 0 < p.z < H and 0 < p.y < 10:
        q.x += BOMBE * math.sin(math.pi * p.y / 10) * math.sin(math.pi * p.z / H) ** 2
    q.x += PENCHE_X * p.z
    q.y += PENCHE_Y * p.z
    return q


def deformer(o):
    M = o.matrix_world.copy()
    if o is battant:      # le battant ne se bombe pas (façade : y < 0) : cisaillé comme sa baie, charnière penchée
        pass
    bm = bmesh.new(); bm.from_mesh(o.data); bm.transform(M)
    if not o.name.endswith("cabane_porte"):
        zs_ = [v.co.z for v in bm.verts]; ys_ = [v.co.y for v in bm.verts]
        coupes = []
        if min(ys_) < 9.99 and max(ys_) > 0.01 and max(zs_) > 0.3 and min(zs_) < H:      # murs courbes et ce qui est dedans
            coupes += [(2, H / 6, 0.0, H), (1, 1.0, 0.0, 10.0)]
        if max(zs_) > H + 0.01:                                                              # toit, pignons, souche
            coupes += [(2, H, H, H), (1, 0.5, -1.0, 11.0)]
        for axe, pas, lo, hi in coupes:
            k = lo
            while k <= hi:
                n = Vector((0, 0, 0)); n[axe] = 1
                c = Vector((0, 0, 0)); c[axe] = k
                bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=c, plane_no=n)
                k += pas
    for v in bm.verts:
        v.co = champ(v.co)
    bm.transform(M.inverted())
    me = bpy.data.meshes.new(o.name); bm.to_mesh(me); bm.free()
    for mt in o.data.materials:
        me.materials.append(mt)
    o.data = me


if not DROIT:
    for o in inst:
        deformer(o)
AXE = Vector((PENCHE_X, PENCHE_Y, 1.0)).normalized() if not DROIT else Vector((0, 0, 1))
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


rap = {"triangles": tri, "cuissons_vides": vides, "cabane_chevauchements": chevauchements(inst), "porte": {}}
base = battant.matrix_world.copy()
for a in range(0, 91, 5):
    battant.matrix_world = base @ Matrix.Rotation(math.radians(-a), 4, AXE)
    bpy.context.view_layer.update()
    r_ = chevauchements([battant])
    rap["porte"][str(a)] = r_
battant.matrix_world = base @ Matrix.Rotation(math.radians(-75), 4, AXE)
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()


def rayon(o, d):
    ok, p, *_ = sc.ray_cast(dg, Vector(o), Vector(d))
    return round((p - Vector(o)).length, 3) if ok else None


for o in list(pieces.values()) + list(cols.values()):   # les modèles (à l'origine) ne doivent pas gêner les rayons
    o.hide_viewport = True
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
def ouverture(o, d):
    a_, b_ = rayon(o, d), rayon(o, [-v for v in d])
    return round((a_ or 0) + (b_ or 0), 3) if a_ and b_ else None


ox = lambda z: PENCHE_X * z if not DROIT else 0.0
rap["mesures"] = {
    "porte_largeur_mini": min(ouverture((2.0 + ox(z), -0.35, z), (1, 0, 0)) or 0 for z in (0.3, 1.0, 1.8, 2.8)),
    "sous_poutre_mini": min((rayon((x, 2.49, 1.5), (0, 0, 1)) or 9) + 1.5 - 0.06 for x in (0.8, 2.0, 4.0, 6.0, 7.4)),
    "largeur_dedans": ouverture((4, 3.3, 1.0), (1, 0, 0)), "longueur_dedans": ouverture((2.2, 5, 1.0), (0, 1, 0)),
}
def touche(o, d):
    ok, p, n, _i, ob_, _m = sc.ray_cast(dg, Vector(o), Vector(d))
    return (round((p - Vector(o)).length, 3), ob_.name, [round(v, 2) for v in n]) if ok else None


rap["porte_hauteur"] = {str(x): touche((x, -0.35, 0.3), (0, 0, 1)) for x in (1.2, 1.3, 1.6, 2.0, 2.4, 2.8)}
rap["porte_hauteur_penchee"] = {str(x): touche((x, -0.35, 0.3), tuple(AXE)) for x in (1.2, 1.3, 1.6, 2.0, 2.4, 2.8)}
rap["longueur"] = [touche((6.3, 4, 2.6), (0, 1, 0)), touche((6.3, 4, 2.6), (0, -1, 0))]
print("HAUTEUR PORTE verticale", rap["porte_hauteur"])
print("HAUTEUR PORTE le long du montant", rap["porte_hauteur_penchee"])
print("LONGUEUR", rap["longueur"])
# Trous : porte fermée, sol et plafond compris ; 40 000 rayons depuis 5 points du volume ; combien s'échappent ?
battant.matrix_world = base
sol_me = bpy.data.meshes.new("sol"); sol_me.from_pydata([(-30, -30, -0.001), (40, -30, -0.001), (40, 40, -0.001), (-30, 40, -0.001)], [], [(0, 1, 2, 3)])
sol = bpy.data.objects.new("sol", sol_me); sc.collection.objects.link(sol)
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
rr = random.Random(5)
fuites = []
for n_ in range(40000):
    o_ = Vector(((1.5, 2, 1.2), (6, 3, 2), (4, 5, 3.2), (2, 8, 1.8), (4, 5, 6.0))[n_ % 5])
    d_ = Vector((rr.gauss(0, 1), rr.gauss(0, 1), rr.gauss(0, 1))).normalized()
    ok, p_, *_ = sc.ray_cast(dg, o_, d_)
    if not ok or p_.x < -1.4 or p_.x > 9.6 or p_.y < -2 or p_.y > 12:
        fuites.append((o_, d_))
rap["fuites"] = len(fuites)
# Par où sort chaque rayon : le point du rayon le plus serré entre deux pièces (somme des deux plus petites distances).
bat = [(o.name, arbre(o)) for o in inst]
par = {}
for (o_, d_) in fuites:
    meil = None
    for k in range(20, 900):
        p_ = o_ + d_ * (k * 0.01)
        ds = []
        for nm_, t_ in bat:
            x_ = t_.find_nearest(p_, 0.3)
            if x_[0] is not None:
                ds.append((x_[3], nm_))
        ds.sort()
        if len(ds) >= 2 and (meil is None or ds[0][0] + ds[1][0] < meil[0]):
            meil = (ds[0][0] + ds[1][0], ds[0][1][9:], ds[1][1][9:], [round(v, 2) for v in p_])
    if meil:
        c_ = " / ".join(sorted(meil[1:3]))
        par.setdefault(c_, []).append([round(meil[0] * 1000, 1), meil[3]])
rap["fuites_par_joint"] = par
print("TROUS : %d rayons sur 40000 sortent" % len(fuites))
for c_, l_ in sorted(par.items(), key=lambda t: -len(t[1])):
    print("TROU %3d  jeu %.1f à %.1f mm  %s  ex. %s" % (len(l_), min(x[0] for x in l_), max(x[0] for x in l_), c_, l_[0][1]))
bpy.data.objects.remove(sol, do_unlink=True)


# Passage d'un personnage de 1,80 m (cylindre de 0,35 m de rayon, de 0,40 à 1,80 m : sous 0,40 c'est la hauteur de marche)
def corps(x, y, z):
    an = lambda h: [Vector((x + 0.35 * math.cos(math.tau * k / 12), y + 0.35 * math.sin(math.tau * k / 12), z + h)) for k in range(12)]
    v = an(0.4) + an(1.1) + an(1.8)
    f = [(a + k, a + (k + 1) % 12, a + 12 + (k + 1) % 12, a + 12 + k) for a in (0, 12) for k in range(12)] + [tuple(range(12)), tuple(range(24, 36))]
    return BVHTree.FromPolygons(v, f)


def passage(pts, objets_):
    ar = [(o.name, arbre(o)) for o in objets_]
    touche = []
    for a_, b_ in zip(pts, pts[1:]):
        a_, b_ = Vector(a_), Vector(b_)
        n_ = max(1, int((b_ - a_).length / 0.1))
        for k in range(n_ + 1):
            p_ = a_.lerp(b_, k / n_)
            c_ = corps(*p_)
            for nm_, t_ in ar:
                if c_.overlap(t_):
                    touche.append([nm_, [round(v, 2) for v in p_]])
    return touche


battant.matrix_world = base @ Matrix.Rotation(math.radians(-90), 4, AXE)
bpy.context.view_layer.update()
rap["passage_cabane"] = passage([(2.02, -4, 0), (2.02, 2, 0.06), (2.2, 4.2, 0.06), (2.6, 6.4, 0.06), (3.9, 7.6, 0.06), (4.3, 8.6, 0.06)], inst)
esc = bpy.data.objects.new("esc", pieces["cabane_escalier"].data); sc.collection.objects.link(esc); esc.location = (60, 0, 0)
marche = []
yy = 0.0
for k in range(26):
    pr = 0.35 if k != 12 else 1.0
    marche.append((61.0, yy + pr / 2, (k + 1) * H / 26)); yy += pr
tours = []
for k, nm_ in enumerate(("phare_tour_porte", "phare_tour", "phare_tour", "phare_tour", "phare_tour", "phare_lanterne")):
    o = bpy.data.objects.new("ph_%d" % k, pieces[nm_].data); sc.collection.objects.link(o); o.location = (40, 0, k * H); tours.append(o)
bpy.context.view_layer.update()
rap["passage_escalier"] = passage(marche, [esc])
ap = -math.tau * 2 / 32
helice = [(40 + 5 * math.cos(ap), 5 * math.sin(ap), 0), (40 + 1.7 * math.cos(ap), 1.7 * math.sin(ap), 0)]
helice += [(40 + 1.7 * math.cos(math.tau * (k + 0.5) / 26), 1.7 * math.sin(math.tau * (k + 0.5) / 26), (k + 1) * H / 26) for k in range(26 * 5)]
def mat_entree(a_deg=0.0):
    return Matrix.Translation((40, 0, 0)) @ Matrix.Rotation(ap, 4, "Z") @ Matrix.Translation((3.075, -0.92, 0)) @ Matrix.Rotation(math.radians(-a_deg), 4, "Z")


chb = bpy.data.objects.new("ph_chambranle", pieces["phare_chambranle"].data); sc.collection.objects.link(chb)
chb.matrix_world = Matrix.Translation((40, 0, 0)) @ Matrix.Rotation(ap, 4, "Z"); tours.append(chb)
bph = bpy.data.objects.new("ph_battant", pieces["phare_porte"].data); sc.collection.objects.link(bph); tours.append(bph)
inst_, inst[:] = list(inst), tours
rap["phare_porte"] = {}
for a in range(0, 91, 5):
    bph.matrix_world = mat_entree(a); bpy.context.view_layer.update()
    c_ = chevauchements([bph])
    if c_:
        rap["phare_porte"][a] = c_
inst[:] = inst_
print("PHARE porte en contact", rap["phare_porte"])
bph.matrix_world = mat_entree(0); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
nf = 0; nb = 0
for n_ in range(20000):
    a_ = rr.uniform(0, math.tau); z_ = rr.uniform(1, 21)
    o_ = Vector((40 + 2.4 * math.cos(a_), 2.4 * math.sin(a_), z_)); d_ = Vector((math.cos(a_ + rr.uniform(-0.9, 0.9)), math.sin(a_ + rr.uniform(-0.9, 0.9)), rr.uniform(-0.3, 0.3))).normalized()
    ok, p_, *_ = sc.ray_cast(dg, o_, d_)
    nb += 1
    if not ok or (Vector((p_.x - 40, p_.y, 0))).length > 3.7:
        nf += 1
rap["phare_fuites"] = [nf, nb]
print("PHARE rayons qui sortent (portes fermées, vitres comptées pleines) :", nf, "sur", nb)
bph.matrix_world = mat_entree(90); bpy.context.view_layer.update()
rap["passage_phare"] = passage(helice, tours)
inst_, inst[:] = list(inst), tours
rap["phare_chevauchements"] = chevauchements(tours)
inst[:] = inst_
# Témoins : ces fautes fabriquées exprès DOIVENT être trouvées, sinon les « 0 » ne valent rien.
tem = {"corps dans le mur": len(passage([(2.02, -4, 0), (6.8, 2, 0.06)], inst)), "corps trop haut sous la porte": len(passage([(2.02, -2, 1.6), (2.02, 1, 1.6)], inst)),
       "corps dans le noyau du phare": len(passage([(43, 0, 4.5), (40, 0, 4.5)], tours))}
_mp = inst[4].matrix_world.copy()
inst[4].matrix_world = Matrix.Translation((0.05, 0.05, 0)) @ _mp
bpy.context.view_layer.update()
tem["mur décalé de 5 cm"] = len(chevauchements([inst[4]]))
inst[4].matrix_world = _mp
bpy.context.view_layer.update()
rap["temoins"] = tem
print("TEMOINS", tem)
print("CABANE chevauchements :", len(rap["cabane_chevauchements"]), dict(list(rap["cabane_chevauchements"].items())[:10]))
print("PORTE angles en contact :", {a: list(v.items())[:2] for a, v in rap["porte"].items() if v})
print("MESURES", rap["mesures"])
for c_ in ("passage_cabane", "passage_escalier", "passage_phare"):
    print("PASSAGE", c_, len(rap[c_]), rap[c_][:4])
print("PHARE chevauchements", rap["phare_chevauchements"])
json.dump(rap, open(RAPPORT, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
battant.matrix_world = base @ Matrix.Rotation(math.radians(-75), 4, AXE)

# ---- export : un .glb par pièce (la pièce et sa collision)
if "--sans-export" not in args:
    for n, o in pieces.items() if VAR == "a" else ():
        for x in sc.objects:
            x.select_set(False)
        o.hide_viewport = False; cols[n].hide_viewport = False
        o.select_set(True); cols[n].select_set(len(cols[n].data.polygons) > 0)
        bpy.ops.export_scene.gltf(filepath=os.path.join(D_GLB, n + ".glb"), export_format="GLB", use_selection=True, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
        o.hide_viewport = True; cols[n].hide_viewport = True
    print("EXPORT", len(pieces), "pièces")
    # Bâtiment croche : un maillage (battant à part, origine sur la charnière) et sa collision déformée par le même champ.
    battant.matrix_world = base
    bpy.context.view_layer.update()
    import numpy as np
    dtex = os.path.join(ICI, "..", "..", "..", "jeux", "carte-dechiree", "blender", "textures", "kit")
    U = 256
    noms_p = sorted({o.name[9:] for o in inst}, key=lambda n: (-min(1024, peindre_kit.TAILLES.get(n, 512)) if "--peint" in args else -512, n))
    ta = {n: min(1024, peindre_kit.TAILLES.get(n, 512)) // U if "--peint" in args else 2 for n in noms_p}
    NU = 8
    while True:
        occ, cases = set(), {}
        for n in noms_p:
            t = ta[n]
            pos = next(((x, y) for y in range(0, NU - t + 1, t) for x in range(0, NU - t + 1, t) if not any((x + a, y + b) in occ for a in range(t) for b in range(t))), None)
            if pos is None:
                break
            cases[n] = pos
            occ |= {(pos[0] + a, pos[1] + b) for a in range(t) for b in range(t)}
        if len(cases) == len(noms_p):
            break
        NU += 2
    NC, TC = NU, U
    atlas = np.ones((NC * TC, NC * TC, 4), dtype=np.float32) * 0.5
    if "--peint" in args:
        for n in noms_p:
            im = bpy.data.images.load(os.path.join(dtex, "kit_%s_lumiere.png" % n)); im.colorspace_settings.name = "Non-Color"
            q = ta[n] * U
            if im.size[0] != q:
                im.scale(q, q)
            cx, cy = cases[n]
            atlas[cy * U:cy * U + q, cx * U:cx * U + q] = np.array(im.pixels[:], dtype=np.float32).reshape(q, q, 4)

    def case(nom_p):
        return cases[nom_p]

    PAR_TUILE = {}

    def regrouper(t_, nom_p):
        cx, cy = case(nom_p)
        for l in t_.uv_layers["lumiere"].data:
            l.uv = ((cx + ta[nom_p] * min(1, max(0, l.uv[0]))) / NC, (cy + ta[nom_p] * min(1, max(0, l.uv[1]))) / NC)
        for k, mt in enumerate(t_.materials):
            tu = mt.name[12:].split("__")[0]
            if tu not in PAR_TUILE:
                PAR_TUILE[tu] = mt.copy(); PAR_TUILE[tu].name = "peint_tuile_%s__%s" % (VARIANTES[5] if tu == "boiserie_usee" else tu, NOM)
                if tu == "boiserie_usee" and VARIANTES[5] != tu:
                    for nd in PAR_TUILE[tu].node_tree.nodes:
                        if nd.type == "TEX_IMAGE" and nd.image and "tuile_boiserie_usee" in nd.image.filepath:
                            nd.image = bpy.data.images.load(os.path.join(dtex, "..", "tuiles", "tuile_%s.png" % VARIANTES[5]), check_existing=True)
            t_.materials[k] = PAR_TUILE[tu]
        return t_

    def salir(me_):
        """Dégradés peints du bâtiment : bas des murs assombri et verdi (éclaboussures, mousse), coulures sous l'avant-toit et sous les
        appuis, dessus délavé, mousse sur le versant nord et l'égout. Grandes formes d'abord, bords irréguliers."""
        from mathutils import noise
        att = me_.color_attributes["teinte"].data
        ar = VARIANTES[6]
        for p_ in me_.polygons:
            tu_ = me_.materials[p_.material_index].name[12:].split("__")[0]
            c0 = p_.center
            dedans = -0.3 < c0.x < 8.3 and -0.3 < c0.y < 10.3 and c0.z < H + MONTEE - abs(c0.x - 4) * PENTE - 0.1
            if dedans or tu_ in ("ciel", "brique", "suie", "cendre"):
                continue
            for li in p_.loop_indices:
                q = me_.vertices[me_.loops[li].vertex_index].co
                n1 = noise.noise(Vector((q.x * 0.55, q.y * 0.55, q.z * 0.3))); n2 = noise.noise(Vector((q.x * 1.9, q.y * 1.9, q.z * 0.5 + 7)))
                c = list(att[li].color[:3])
                if tu_ == "ardoise":
                    nord = max(0.0, min(1.0, (q.y - 4) / 7))
                    mo = max(0.0, min(1.0, 2.2 * (n1 * 0.6 + n2 * 0.4) + 0.55 * nord - 0.2))
                    k = 0.82 + 0.2 * max(0.0, min(1.0, (q.z - H) / MONTEE)) + 0.06 * n2
                    c = [c[0] * ar[0] * k, c[1] * ar[1] * k, c[2] * ar[2] * k]
                    c = [c[0] * (1 - 0.16 * mo), c[1] * (1 + 0.02 * mo), c[2] * (1 - 0.3 * mo)]
                else:
                    h_ = q.z + 0.35 * n1 + 0.12 * n2
                    bas = max(0.0, min(1.0, 1 - h_ / 1.5)); bas = bas * bas * (3 - 2 * bas)
                    vert = max(0.0, min(1.0, 1 - h_ / 0.75))
                    avant = max(0.0, min(1.0, (q.z - 3.7 - 0.4 * n2) / 0.7)) * (1 if q.z < H + 0.05 else 0)
                    coul = max(0.0, n2 - 0.25) * max(0.0, min(1.0, (q.z - 0.8) / 2)) * 0.5
                    k = (1 - 0.3 * bas) * (1 - 0.2 * avant) * (1 - 0.25 * coul) * (1.0 + 0.05 * n1)
                    c = [x * k for x in c]
                    c = [c[0] * (1 - 0.2 * vert), c[1] * (1 - 0.06 * vert), c[2] * (1 - 0.3 * vert)]
                att[li].color = [max(0.0, min(1.0, x)) for x in c] + [1.0]

    peint_ = "--peint" in args
    bm = bmesh.new(); mts = []
    for o in inst:
        if o is battant:
            continue
        t_ = o.data.copy(); t_.transform(o.matrix_world)
        if peint_:
            regrouper(t_, o.name[9:])
        idx = []
        for mt in t_.materials:
            if mt not in mts:
                mts.append(mt)
            idx.append(mts.index(mt))
        for p_ in t_.polygons:
            p_.material_index = idx[p_.material_index] if idx else 0
        bm.from_mesh(t_)
    me = bpy.data.meshes.new(NOM); bm.to_mesh(me); bm.free()
    for mt in mts:
        me.materials.append(mt)
    if peint_:
        salir(me)
    cab = bpy.data.objects.new(NOM, me); sc.collection.objects.link(cab)
    # Allègement de l'export (les contrôles ci-dessus portent sur les pièces complètes) : une face dont tous les points
    # d'essai sont bouchés à moins de 10 cm dans toutes les directions n'est jamais vue.
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=list(bm.faces)); bm.faces.ensure_lookup_table()
    avant_ = len(bm.faces)
    tb = BVHTree.FromBMesh(bm)
    dirs = [Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) for e in (0.15, 0.6, 1.1, 1.4) for a in [k * math.tau / 10 for k in range(10)]] + [Vector((0, 0, 1))]
    morts = []
    for f in bm.faces:
        n = f.normal
        if n.length < 0.5:
            morts.append(f); continue
        tq = n.to_track_quat("Z", "Y").to_matrix()
        c = f.calc_center_median()
        vue_ = False
        for pt in [c] + [c.lerp(v.co, 0.85) for v in f.verts]:
            for d in dirs:
                h_ = tb.ray_cast(pt + n * 0.0015, tq @ d, 0.10)
                if h_[0] is None:
                    vue_ = True
                    break
            if vue_:
                break
        if not vue_:
            morts.append(f)
    bmesh.ops.delete(bm, geom=morts, context="FACES")
    bm.to_mesh(me); bm.free()
    print("ALLEGEMENT", avant_, "->", len(me.polygons), "triangles")
    bm = bmesh.new()
    for o in inst:
        if o is battant:
            continue
        nom_p = o.name[9:]
        t_ = cols[nom_p].data.copy(); t_.transform(o.matrix_world); bm.from_mesh(t_)
    for v in bm.verts:
        v.co = champ(v.co) if not DROIT else v.co
    mc = bpy.data.meshes.new(NOM + "_collision"); bm.to_mesh(mc); bm.free()
    cabc = bpy.data.objects.new(NOM + "_collision", mc); sc.collection.objects.link(cabc)
    # écart entre la collision et la forme : chaque sommet de collision à sa distance de la forme
    tv = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p_.vertices) for p_ in me.polygons])
    ec = sorted(tv.find_nearest(v.co)[3] for v in mc.vertices)
    rap["collision_ecart_m"] = {"mediane": round(ec[len(ec) // 2], 3), "p95": round(ec[int(len(ec) * 0.95)], 3), "max": round(ec[-1], 3)}
    pire = max(mc.vertices, key=lambda v: tv.find_nearest(v.co)[3])
    print("COLLISION pire écart en", [round(x, 2) for x in pire.co])
    print("COLLISION cabane : écart", rap["collision_ecart_m"], "triangles", sum(len(p_.vertices) - 2 for p_ in me.polygons))
    rap["cabane_triangles"] = sum(len(p_.vertices) - 2 for p_ in me.polygons)
    tbat = BVHTree.FromPolygons([base @ v.co for v in battant.data.vertices], [tuple(p_.vertices) for p_ in battant.data.polygons])
    rr = random.Random(5)
    ft = 0
    for n_ in range(40000):
        o_ = Vector(((1.5, 2, 1.2), (6, 3, 2), (4, 5, 3.2), (2, 8, 1.8), (4, 5, 6.0))[n_ % 5])
        d_ = Vector((rr.gauss(0, 1), rr.gauss(0, 1), rr.gauss(0, 1))).normalized()
        if tv.ray_cast(o_, d_)[0] is None and tbat.ray_cast(o_, d_)[0] is None:
            ft += 1
    sol_ = BVHTree.FromPolygons([(-30, -30, 0), (40, -30, 0), (40, 40, 0), (-30, 40, 0)], [(0, 1, 2, 3)])
    tcomplet = [arbre(o) for o in inst if o is not battant]
    rr = random.Random(5)
    ft = fc = 0
    for n_ in range(40000):
        o_ = Vector(((1.5, 2, 1.2), (6, 3, 2), (4, 5, 3.2), (2, 8, 1.8), (4, 5, 6.0))[n_ % 5])
        d_ = Vector((rr.gauss(0, 1), rr.gauss(0, 1), rr.gauss(0, 1))).normalized()
        if tbat.ray_cast(o_, d_)[0] is not None or sol_.ray_cast(o_, d_)[0] is not None:
            continue
        if tv.ray_cast(o_, d_)[0] is None:
            ft += 1
            if all(t_.ray_cast(o_, d_)[0] is None for t_ in tcomplet):
                fc += 1
    rap["export_fuites_deja_dans_les_pieces"] = fc
    print("dont déjà présents dans les pièces complètes :", fc)
    rap["export_fuites"] = ft
    print("TROUS dans le maillage exporté :", ft, "rayons sur 40000")
    tc = [type("O", (), {"name": "col", "data": mc, "matrix_world": Matrix.Identity(4)})()]
    rap["passage_collision"] = passage([(2.02, -4, 0), (2.02, 2, 0.06), (2.2, 4.2, 0.06), (2.6, 6.4, 0.06), (3.9, 7.6, 0.06), (4.3, 8.6, 0.06)], tc)
    print("PASSAGE collision", len(rap["passage_collision"]), rap["passage_collision"][:3])
    for x in sc.objects:
        x.select_set(False)
    bc = bpy.data.objects.new("battant_a_collision", cols["cabane_porte"].data.copy()); sc.collection.objects.link(bc)
    for v in bc.data.vertices:
        v.co = base.inverted() @ (champ(base @ v.co) if not DROIT else base @ v.co)
    bc.hide_render = True
    bc.parent = battant; bc.matrix_parent_inverse = Matrix.Identity(4); bc.matrix_basis = Matrix.Identity(4)
    battant.name = "battant_a"
    battant["charniere_axe"] = [AXE.x, AXE.z, -AXE.y]      # repère Godot (y en haut)
    battant["butee_deg"] = float(max([int(a_) for a_ in rap["porte"] if all(not rap["porte"][b_] for b_ in rap["porte"] if int(b_) <= int(a_))] or [0]))
    ancien_bat = battant.data
    if peint_:
        battant.data = regrouper(battant.data.copy(), "cabane_porte")
        ia = bpy.data.images.new("atlas", NC * TC, NC * TC); ia.colorspace_settings.name = "Non-Color"
        ia.pixels[:] = atlas.ravel().tolist()
        ia.filepath_raw = os.path.join(dtex, "kit_%s_lumiere.png" % NOM); ia.file_format = "PNG"; ia.save()
        print("ATLAS", NC * TC, "px,", len(cases), "pièces,", len(PAR_TUILE), "matériaux")
        for mt in PAR_TUILE.values():          # les rendus utilisent l'atlas aussi
            for nd in mt.node_tree.nodes:
                if nd.type == "TEX_IMAGE" and nd.image and "lumiere" in nd.image.name:
                    nd.image = ia
    # LOD1 : réduction à 40 %, écart mesuré
    lod = bpy.data.objects.new(NOM + "_lod1", me.copy()); sc.collection.objects.link(lod)
    bm = bmesh.new(); bm.from_mesh(lod.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004); bm.to_mesh(lod.data); bm.free()
    for x in sc.objects:
        x.select_set(False)
    lod.select_set(True); bpy.context.view_layer.objects.active = lod
    md = lod.modifiers.new("d", "DECIMATE"); md.ratio = 0.4
    bpy.ops.object.modifier_apply(modifier="d")
    for p_ in lod.data.polygons:      # facettes : la soudure lissait les arêtes et assombrissait les murs
        p_.use_smooth = False
    nl = sum(len(p_.vertices) - 2 for p_ in lod.data.polygons)
    tl = BVHTree.FromPolygons([v.co for v in lod.data.vertices], [tuple(p_.vertices) for p_ in lod.data.polygons])
    el = sorted(tl.find_nearest(v.co)[3] for v in me.vertices)
    rap["lod1"] = {"triangles": nl, "ecart_p95_m": round(el[int(len(el) * 0.95)], 3), "ecart_max_m": round(el[-1], 3)}
    print("LOD1", rap["lod1"])
    for o in (cab, battant):      # la teinte doit être la couleur active, sinon l'export écrit du blanc en COLOR_0
        if "teinte" in o.data.color_attributes:
            o.data.color_attributes.active_color = o.data.color_attributes["teinte"]
            o.data.color_attributes.render_color_index = o.data.color_attributes.find("teinte")
    if "teinte" in lod.data.color_attributes:
        lod.data.color_attributes.active_color = lod.data.color_attributes["teinte"]
        lod.data.color_attributes.render_color_index = lod.data.color_attributes.find("teinte")
    for o in (cab, cabc, battant, bc, lod):
        o.hide_viewport = False; o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(D_GLB, NOM + ".glb"), export_format="GLB", export_image_format="NONE", use_selection=True, export_extras=True, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
    cab.hide_render = cabc.hide_render = lod.hide_render = True
    json.dump(rap, open(RAPPORT, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    battant.matrix_world = base @ Matrix.Rotation(math.radians(-75), 4, AXE)
# ---- rendus
bpy.data.objects.remove(esc, do_unlink=True)
for n in pieces:
    pieces[n].hide_render = True
def perso(pos, rot, nom):
    avant = set(bpy.data.objects)
    h = rendu.mannequin(pos, rot, mats, nom)
    print("PERSONNAGE", nom, "hauteur %.2f m (modèle du kit)" % h)


perso((2.0, -2.6, 0.0), 0.0, "mannequin_dehors")
perso((3.0, 5.0, 0.06), math.pi, "mannequin_dedans")
for (p_, e_, c_) in (((7.3, 5.0, 2.2), 130, (0.85, 0.93, 1.0)), ((0.7, 5.0, 2.2), 130, (0.85, 0.93, 1.0)), ((7.0, 0.7, 2.2), 110, (0.85, 0.93, 1.0)), ((2.8, 8.7, 0.6), 60, (1.0, 0.6, 0.28)), ((4, 5, 3.6), 60, (1, 0.95, 0.85))):
    lp = bpy.data.lights.new("dedans", "POINT"); lp.energy = e_; lp.color = c_; lp.shadow_soft_size = 0.4; lo = bpy.data.objects.new("dedans", lp); lo.location = p_; sc.collection.objects.link(lo)
for nom, p, c, f in (("cabane_facade", (14, -15, 6), (4, 2, 3), 32), ("cabane_porte", (6.5, -8.0, 2.2), (3, 0, 1.9), 30), ("cabane_interieur", (0.6, 0.6, 2.0), (6.5, 9, 2.2), 18), ("cabane_foyer", (2.0, 3.4, 1.7), (2.8, 9.5, 1.5), 24), ("cabane_toit", (18, 16, 13), (4, 5, 5), 35), ("cabane_loin", (30, -26, 7), (4, 4, 4), 40), ("cabane_profil", (26, 5, 4.0), (4, 5, 4.2), 35)):
    sc.camera = rendu.camera("c_" + nom, p, c, f)
    sc.render.filepath = os.path.join(D_REN, nom + ".png"); bpy.ops.render.render(write_still=True)
if "--sans-export" not in args:
    for o in inst:
        o.hide_render = o is not battant
    cab.hide_render = False
    for nom_, p_, c_, f_ in (("sud_est", (17, -13, 5.5), (4, 3.5, 3.4), 32), ("sud_ouest", (-9.5, -13, 4.0), (3.6, 3.5, 3.4), 32), ("pres", (6.8, -6.8, 1.9), (2.6, 0, 2.2), 26), ("nord", (-8, 22, 5), (4, 6, 3.6), 32)):
        sc.camera = rendu.camera("c_exp_" + nom_, p_, c_, f_)
        sc.render.filepath = os.path.join(D_REN, "%s_%s.png" % (NOM, nom_)); bpy.ops.render.render(write_still=True)
    cab.hide_render = True
    if VAR != "a":
        print("KIT fini", NOM)
        sys.exit(0)
if "--sans-export" not in args:      # comparaison des LOD à 25 et 60 m, et rendu de la cabane exportée (atlas)
    for o in inst:
        o.hide_render = o is not battant
    for nom_, ob_ in (("lod0", cab), ("lod1", lod)):
        ob_.hide_render = False
        for dist in (25, 60):
            sc.camera = rendu.camera("c_%s_%d" % (nom_, dist), (4 + dist * 0.6, 5 - dist * 0.8, 3.5), (4, 5, 3.5), 40)
            sc.render.filepath = os.path.join(D_REN, "cabane_%s_%dm.png" % (nom_, dist)); bpy.ops.render.render(write_still=True)
        ob_.hide_render = True
for o in inst:
    o.hide_render = True
perso((40 + 5.2 * math.cos(ap), 5.2 * math.sin(ap), 0.0), 0.0, "mannequin_phare")
sc.camera = rendu.camera("c_phare", (85, -22, 16), (40, 0, 14), 35)
sc.render.filepath = os.path.join(D_REN, "phare_assemble.png"); bpy.ops.render.render(write_still=True)
for o in tours:
    o.hide_render = True
x, y_ = 0.0, 60
for n, l in (("ruine_mur_a", 5), ("ruine_mur_b", 5), ("ruine_mur_c", 5), ("ruine_arche", 5), ("muret_pierre_seche", 3.5), ("ruine_eboulis", 3), ("ruine_colonne_cassee", 2.5)):
    o = pieces[n]; o.hide_render = False; o.hide_viewport = False; o.location = (x + 1, y_, 0); x += l
x = 0.0
for n, l in (("quai_planche_a", 2), ("quai_planche_b", 3.5), ("quai_pieu", 2.5), ("meuble_table", 2.5), ("meuble_banc", 2), ("meuble_coffre", 2.5), ("meuble_etagere", 2.8), ("meuble_lit_clos", 4), ("cabane_escalier", 4)):
    o = pieces[n]; o.hide_render = False; o.hide_viewport = False; o.location = (x + 1, 48, 0); x += l
perso((-1.0, 60, 0.0), 0.0, "mannequin_kit"); perso((-1.0, 48, 0.0), 0.0, "mannequin_kit2")
sc.camera = rendu.camera("c_pieces", (13, 22, 14), (13, 55, 1), 28)
sc.render.filepath = os.path.join(D_REN, "pieces.png"); bpy.ops.render.render(write_still=True)
print("KIT fini")
