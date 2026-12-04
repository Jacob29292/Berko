# Le navire à 2 ponts comme VRAI ASSET DE JEU : pièces séparées avec pivots et états, voiles à formes, cordages courants
# en points d'attache, vérification BVH de toute la course de chaque pièce (0 traversée, 0 bout libre), rendus
# d'amplitude, export .glb avec la hiérarchie. Coque, bordé, cabine et goéland repris des formes finales.
#   blender.exe --background --factory-startup --python outils/blender/voilier/navire_asset.py -- <dossier_rendus> <navire_asset.blend> <navire_asset.glb>
#
# Logique (pas de décor gratuit) :
#   - bordé à franc-bord (planches jointives, joints en creux) de 0,3 m de large, épaisseur réelle 0,07 m ; deux
#     préceintes (bandes de renfort) ; quille, étrave et étambot ; tableau arrière en planches ;
#   - pavois avec jambettes tous les 0,9 m et lisse (main courante) ; membrures dans l'entrepont tous les 0,6 m,
#     barrots sous le pont tous les 0,9 m, épontilles ; les pieds des mâts descendent jusqu'à l'entrepont ;
#   - sabords encadrés là où l'entrepont a besoin de jour et d'un poste pour la gaffe ;
#   - cabine à murs épais (0,25 m), fenêtres encadrées, porte encadrée, barrots apparents ; dunette à balustres ;
#   - escaliers de 2,2 m à vraies marches (giron 0,27, hauteur 0,19), limons et rampes ;
#   - barre à roue (une barre franche ne passerait pas la cabine), cabestan à barres, guindeau, taquets, poulies ;
#   - haubans sur caps de mouton, enfléchures pour grimper, drisses et écoutes qui vont à la barre ;
#   - voiles au tiers creusées, laizes cousues, deux bandes de ris avec garcettes ;
#   - usure là où l'on marche, tient et frotte ; réparations : une planche de bordé, une latte de pont, un rapiéçage.
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import coque as C  # noqa: E402
import audit_cordes  # noqa: E402
import navire_rendu  # noqa: E402
import rendu  # noqa: E402
from navire_plan import (BEAUPRE, CABESTAN, CABINE, DUNETTE, ENTREPONT, ESC, ESC_DUNETTE, MATS, PLAFOND_CABINE,  # noqa: E402
                         PONT, ROUE, TROU_ESC, K, largeur_cabine)

args = sys.argv[sys.argv.index("--") + 1:]
# Gréement : voiles à corne (par défaut depuis le 2 déc. 2026 : la toile est derrière le mât, tenue par des cercles,
# entre une corne et un gui) ou voiles au tiers (lougre, option --tiers ; version gardée sous le tag git
# navire-voile-au-tiers).
GREEMENT = "tiers" if "--tiers" in args else "corne"
dossier, blend, glb = args[0], args[1], args[2]
ANCIEN = "--ancien-greement" in args   # reproduit le gréement d'avant la correction (pour compter ses défauts)
rendu.scene_vide()
mats = rendu.materiaux_argile()
objets = {}
BUDGET = {"coque": 21000, "ponts": 9000, "cabine_escaliers": 5000, "greement": 6500, "cordages": 5000, "voiles": 6000,
          "figure": 3000, "canot": 1500, "total": 50000}
# Budget : un navire de héros, toujours à l'écran, dans un jeu indépendant en 3D stylisée : 40 à 60 k triangles est
# l'ordre de grandeur courant (personnage principal 15-30 k). On vise 50 k au plus, LOD1 à 40 % au-delà de 60 m.


def finir(m):
    objets[m.nom] = m.objet(materiaux=mats)
    return objets[m.nom]


def normale(s, t, cote):
    e = 1e-3
    b0, z0 = K.section(s, max(0.0, t - e))
    b1, z1 = K.section(s, min(1.0, t + e))
    db, dz = b1 - b0, z1 - z0
    n = math.hypot(db, dz) or 1.0
    return Vector((cote * dz / n, 0.0, -db / n))


def decale(s, t, d, cote):
    return K.point(s, t, cote) + normale(s, t, cote) * d


def t_de_z(s, z):
    zk, zs = K.fond(s), K.livet(s)
    return min(1.0, max(0.0, (z - zk) / (zs - zk)))


def stations(n, s0=0.0, s1=0.993, serre=1.3):
    return [s0 + (s1 - s0) * (1.0 - (1.0 - k / n) ** serre) for k in range(n + 1)]


# =========================================================================================== coque
co = C.Maillage("voilier_navire_coque")   # préfixe « voilier » : reconnu par les outils de rendu et de traversée
N_VIR = 22
EP = 0.07
JOINT = 0.012   # joint en creux entre deux planches (calfatage)
ts = [0.02 + 0.98 * k / N_VIR for k in range(N_VIR + 1)]
S_LONG = stations(36)
REPAR = (K.s_de(-3.0), K.s_de(-0.4), 9)   # une planche remplacée, tribord, juste au-dessus de la flottaison


def virure(i, cote, liste_s, materiau="bois", saillie=0.0):
    girth = ts[i + 1] - ts[i]
    ta, tb = ts[i] + girth * JOINT / 0.3, ts[i + 1]
    secs = []
    for s in liste_s:
        secs.append([decale(s, ta, saillie, cote), decale(s, tb, saillie, cote),
                     decale(s, tb, saillie - EP, cote), decale(s, ta, saillie - EP, cote)])
    if cote < 0:
        secs = [list(reversed(q)) for q in secs]
    co.loft(secs, materiau)


# Panneaux de bordé remplaçables (dégâts) : 3 zones par bord autour de la flottaison. Le bordé de la coque s'arrête aux
# bords de chaque zone ; la zone est un objet à part, en trois états (intact, troué, réparé).
DEGATS = [(c, y) for c in (1, -1) for y in (-7.0, 1.5, 6.5)]
PANNEAUX = {k: {"intact": C.Maillage("degat_%d_intact" % k), "troue": C.Maillage("degat_%d_troue" % k),
                "repare": C.Maillage("degat_%d_repare" % k)} for k in range(len(DEGATS))}


def virure_dans(m, i, cote, liste_s, materiau="bois", saillie=0.0):
    girth = ts[i + 1] - ts[i]
    ta, tb = ts[i] + girth * JOINT / 0.3, ts[i + 1]
    secs = []
    for s in liste_s:
        secs.append([decale(s, ta, saillie, cote), decale(s, tb, saillie, cote),
                     decale(s, tb, saillie - EP, cote), decale(s, ta, saillie - EP, cote)])
    if cote < 0:
        secs = [list(reversed(q)) for q in secs]
    m.loft(secs, materiau)


ZONE_Z = (-0.45, 0.85)   # hauteur des zones de dégâts (autour de la flottaison)
ZONE_DEMI = 1.3          # demi-longueur d'une zone


def z_virure(i, s):
    return [K.fond(s) + t * (K.livet(s) - K.fond(s)) for t in (ts[i], ts[i + 1])]


def zone_touche(i, y):
    z0, z1 = z_virure(i, K.s_de(y))
    return z1 > ZONE_Z[0] and z0 < ZONE_Z[1]


def planche_sur(m, y0, y1, z0, z1, cote, saillie, materiau="reparation"):
    """Planche clouée par-dessus le bordé, qui épouse la coque (de y0 à y1, de z0 à z1)."""
    ss = [K.s_de(y0 + (y1 - y0) * f / 6) for f in range(7)]
    secs = []
    for s_ in ss:
        ta, tb = t_de_z(s_, z0), t_de_z(s_, z1)
        secs.append([decale(s_, ta, saillie + 0.04, cote), decale(s_, tb, saillie + 0.04, cote),
                     decale(s_, tb, saillie, cote), decale(s_, ta, saillie, cote)])
    if cote < 0:
        secs = [list(reversed(q)) for q in secs]
    m.loft(secs, materiau)


def eclats(m, s_bout, i, cote, vers):
    """Bout de planche arraché : 3 à 4 échardes de longueurs inégales qui dépassent dans le trou, tordues vers
    l'intérieur (le choc vient du dehors)."""
    n_e = _rnd.choice((3, 4))
    for e in range(n_e):
        t = ts[i] + (ts[i + 1] - ts[i]) * (e + 0.5) / n_e
        p0 = decale(s_bout, t, -EP / 2, cote)
        n0 = normale(s_bout, t, cote)
        lg = _rnd.uniform(0.08, 0.38)
        larg = (ts[i + 1] - ts[i]) * (K.livet(s_bout) - K.fond(s_bout)) / n_e * 0.42
        bout = p0 + Vector((0, vers * lg, 0)) - n0 * lg * _rnd.uniform(0.15, 0.5)
        mil = (p0 + bout) / 2
        ax = (bout - p0)
        m.boite_orientee(mil, n0 * 0.018, ax / 2, Vector((0, 0, larg * _rnd.uniform(0.5, 1.0))), "bois")


import random as _rnd  # noqa: E402
_rnd.seed(29)
for cote in (1, -1):
    for i in range(N_VIR):
        coupes = []   # (sa, sb, k)
        for k, (c, y) in enumerate(DEGATS):
            if c == cote and zone_touche(i, y):
                coupes.append((K.s_de(y - ZONE_DEMI), K.s_de(y + ZONE_DEMI), k))
        if cote == 1 and i == REPAR[2]:
            coupes.append((REPAR[0], REPAR[1], "repar"))
        coupes.sort(key=lambda z: z[0])
        debut = S_LONG[0]
        for (sa, sb, k) in coupes:
            run = [debut] + [s for s in S_LONG if debut < s < sa] + [sa]
            virure_dans(co, i, cote, run)
            mil = [sa] + [s for s in S_LONG if sa < s < sb] + [sb]
            if k == "repar":
                virure_dans(co, i, cote, mil, "reparation", 0.006)
            else:
                P = PANNEAUX[k]
                virure_dans(P["intact"], i, cote, mil)
                virure_dans(P["repare"], i, cote, mil)
                # Troué : un trou en ovale (1,9 m sur 0,9 m), plus long sur les virures du milieu ; chaque planche est
                # arrachée entre deux bouts éclatés, à des longueurs différentes.
                yc = DEGATS[k][1]
                zm = sum(z_virure(i, K.s_de(yc))) / 2
                zc, hz = 0.15, 0.48
                q = 1 - ((zm - zc) / hz) ** 2
                if q <= 0.02:
                    virure_dans(P["troue"], i, cote, mil)
                else:
                    demi = 0.95 * math.sqrt(q) * _rnd.uniform(0.8, 1.15)
                    y1, y2 = yc - demi + _rnd.uniform(-0.12, 0.12), yc + demi + _rnd.uniform(-0.12, 0.12)
                    s1, s2 = K.s_de(y1), K.s_de(y2)
                    virure_dans(P["troue"], i, cote, [sa] + [x for x in S_LONG if sa < x < s1] + [s1])
                    virure_dans(P["troue"], i, cote, [s2] + [x for x in S_LONG if s2 < x < sb] + [sb])
                    eclats(P["troue"], s1, i, cote, +1)
                    eclats(P["troue"], s2, i, cote, -1)
            debut = sb
        virure_dans(co, i, cote, [debut] + [s for s in S_LONG if s > debut])
# Derrière le trou : deux membrures et le vaigrage intérieur dans l'ombre (le trou se lit comme un trou, pas comme du vide).
# Réparé : trois planches neuves clouées en travers par-dessus le trou rebouché, avec leurs clous.
for k, (c, y) in enumerate(DEGATS):
    s = K.s_de(y)
    t_c = t_de_z(s, 0.2)
    n = normale(s, t_c, c)
    p_c = K.point(s, t_c, c)
    for dy in (-0.45, 0.45):
        sm = K.s_de(y + dy)
        pm = decale(sm, t_de_z(sm, 0.2), -EP - 0.09, c)
        PANNEAUX[k]["troue"].boite_orientee(pm, n * 0.08, Vector((0, 0.09, 0)), Vector((0, 0, 0.62)), "bois")
    PANNEAUX[k]["troue"].boite_orientee(p_c - n * (EP + 0.22), n * 0.02, Vector((0, 1.05, 0)), Vector((0, 0, 0.6)), "metal")
    for (za, zb, ya, yb) in ((-0.36, -0.12, -1.05, 0.95), (-0.06, 0.18, -0.9, 1.1), (0.24, 0.48, -1.1, 0.85)):
        planche_sur(PANNEAUX[k]["repare"], y + ya, y + yb, za, zb, c, 0.035)
        for yy in (y + ya + 0.08, y + yb - 0.08):
            sy = K.s_de(yy)
            for zz in (za + 0.06, zb - 0.06):
                cl = decale(sy, t_de_z(sy, zz), 0.035 + 0.04, c)
                PANNEAUX[k]["repare"].boite(cl - Vector((0.015, 0.015, 0.015)), cl + Vector((0.015, 0.015, 0.015)), "metal")
for s in REPAR[:2]:   # les clous aux abouts de la planche neuve
    for k in range(3):
        t = ts[REPAR[2]] + (ts[REPAR[2] + 1] - ts[REPAR[2]]) * (0.2 + 0.3 * k)
        p = decale(s, t, 0.012, 1)
        co.boite(p - Vector((0.01, 0.025, 0.025)), p + Vector((0.02, 0.025, 0.025)), "metal")
# Préceintes : deux bandes de renfort saillantes, sous le pont et au niveau des sabords.
for tz, haut in ((PONT - 0.15, 0.22), (0.5, 0.18)):
    for cote in (1, -1):
        secs = []
        for s in S_LONG[1:-2]:
            t0, t1 = t_de_z(s, tz - haut / 2), t_de_z(s, tz + haut / 2)
            secs.append([decale(s, t0, 0.0, cote), decale(s, t1, 0.0, cote), decale(s, t1, 0.09, cote), decale(s, t0, 0.09, cote)])
        if cote < 0:
            secs = [list(reversed(q)) for q in secs]
        co.loft(secs, "bois")
# Quille, étrave, étambot.
K.quille(co)
etr = []
for k in range(11):
    p = K.point(0.993, k / 10, 1); p.x = 0
    etr.append([p + Vector((-0.12, -0.25, 0)), p + Vector((0.12, -0.25, 0)), p + Vector((0.09, 0.12, 0)), p + Vector((-0.09, 0.12, 0))])
co.loft(etr, "bois")
# Tableau arrière : planches horizontales + deux montants, avec une lisse de couronnement.
for k in range(7):
    t_a, t_b = 0.12 + 0.88 * k / 7, 0.12 + 0.88 * (k + 1) / 7 - 0.004
    bord = [K.point(0.0, t_a + (t_b - t_a) * j / 3, 1) for j in range(4)]
    contour = bord + [Vector((-p.x, p.y, p.z)) for p in reversed(bord)]
    dos = [p + Vector((0, 0.08, 0)) for p in contour]
    co.poly(list(reversed(contour)), "bois")
    co.poly(dos, "bois")
    for j in range(len(contour)):
        co.poly([contour[j], contour[(j + 1) % len(contour)], dos[(j + 1) % len(contour)], dos[j]], "bois")
# Plat-bord (lisse) sur le pavois, usé là où l'on se tient aux enfléchures.
S_PB = stations(40, 0.0, 0.985)
zones_usees = [(MATS[m][0] - 1.2, MATS[m][0] + 0.4) for m in ("misaine", "grand")]
for cote in (1, -1):
    run, mat_run = [], None
    for s in S_PB:
        y = K.y_coque(s, 1.0)
        m_ici = "usure" if any(a < y < b for a, b in zones_usees) else "bois"
        if mat_run is not None and m_ici != mat_run:
            run.append(s)
        if mat_run is not None and m_ici != mat_run and len(run) > 1:
            secs = []
            for ss in run:
                p = K.point(ss, 1.0, cote)
                secs.append([p + Vector((cote * 0.04, 0, 0)), p + Vector((-cote * 0.22, 0, 0)), p + Vector((-cote * 0.22, 0, 0.08)), p + Vector((cote * 0.04, 0, 0.08))])
            if cote < 0:
                secs = [list(reversed(q)) for q in secs]
            co.loft(secs, mat_run)
            run = [s]
        else:
            run.append(s)
        mat_run = m_ici
    secs = []
    for ss in run:
        p = K.point(ss, 1.0, cote)
        secs.append([p + Vector((cote * 0.04, 0, 0)), p + Vector((-cote * 0.22, 0, 0)), p + Vector((-cote * 0.22, 0, 0.08)), p + Vector((cote * 0.04, 0, 0.08))])
    if len(secs) > 1:
        if cote < 0:
            secs = [list(reversed(q)) for q in secs]
        co.loft(secs, mat_run)
# Jambettes du pavois (montants intérieurs, du pont à la lisse) tous les 0,9 m.
y = K.y_arriere + 0.6
while y < K.y_avant - 1.6:
    s = K.s_de(y)
    if not (CABINE[0] - 0.2 < y < CABINE[1] + 0.1):
        for cote in (1, -1):
            p0, p1 = decale(s, t_de_z(s, PONT), -EP - 0.07, cote), decale(s, 1.0, -EP - 0.07, cote)
            co.boite_orientee((p0 + p1) / 2, Vector((0.07, 0, 0)), Vector((0, 0.08, 0)), (p1 - p0) / 2, "bois")
    y += 0.9
# Membrures de l'entrepont (tous les 0,6 m), du plancher aux barrots, à l'intérieur du bordé.
y = -10.8
while y < 9.6:
    s = K.s_de(y)
    for cote in (1, -1):
        pts = [decale(s, t, -EP - 0.09, cote) for t in [t_de_z(s, ENTREPONT + k * (PONT - 0.3 - ENTREPONT) / 4) for k in range(5)]]
        co.tube(pts, 0.09, 4, "bois", lisse=False)
    y += 0.6
# Sabords encadrés (jour et poste de gaffe de l'entrepont) ; leurs mantelets sont des pièces mobiles (plus bas).
SABORDS = []
for y in (-9.0, -5.6, -2.2, 3.6, 7.0):
    s = K.s_de(y)
    for cote in (1, -1):
        c = decale(s, t_de_z(s, 1.3), 0.04, cote)
        n = normale(s, t_de_z(s, 1.3), cote)
        haut = Vector((0, 0, 1)).cross(Vector((0, 1, 0)))  # x
        for (dy, dz, ly, lz) in ((0, 0.42, 0.55, 0.06), (0, -0.42, 0.55, 0.06), (0.52, 0, 0.06, 0.42), (-0.52, 0, 0.06, 0.42)):
            co.boite_orientee(c + Vector((0, dy, dz)), n * 0.05, Vector((0, ly, 0)), Vector((0, 0, lz)), "bois")
        co.boite_orientee(c - n * 0.02, n * 0.015, Vector((0, 0.48, 0)), Vector((0, 0, 0.37)), "metal")   # l'ouverture, sombre
        tg = (decale(K.s_de(y + 0.3), t_de_z(K.s_de(y + 0.3), 1.3), 0.04, cote) - decale(K.s_de(y - 0.3), t_de_z(K.s_de(y - 0.3), 1.3), 0.04, cote)).normalized()
        SABORDS.append((c.copy(), n.copy(), cote, tg))
finir(co)

# =========================================================================================== ponts
pt = C.Maillage("voilier_navire_ponts")


def lattes(m, z, s0, s1, n_st, largeur, trous=(), usees=None, neuves=None, ep=0.08, marge=0.2):
    """Pont en lattes qui suivent la coque (fractions de la largeur) ; trous : rectangles (xa, xb, ya, yb) ;
    usees(x, y) / neuves(k, y) : matière de chaque morceau."""
    sts = [s0 + (s1 - s0) * k / n_st for k in range(n_st + 1)]
    # stations calées sur les bords des trous : sans elles, le pont recouvrait les deux dernières marches de l'écoutille
    for t in trous:
        for yb_ in (t[2], t[3]):
            for e_ in (-0.004, 0.004):
                lo, hi = min(s0, s1), max(s0, s1)
                f_ = lambda q: K.y_coque(q, t_de_z(q, z)) - (yb_ + e_)
                if f_(lo) * f_(hi) < 0:
                    for _ in range(50):
                        mi_ = (lo + hi) / 2
                        if f_(lo) * f_(mi_) <= 0:
                            hi = mi_
                        else:
                            lo = mi_
                    sts.append((lo + hi) / 2)
    sts.sort(reverse=s1 < s0)
    w_max = max(K.largeur_a(s, z) for s in sts) - marge   # lattes de largeur réelle au plus large, qui se resserrent vers les bouts
    n = max(4, int(2 * w_max / largeur))
    for k in range(n):
        fa, fb = -1 + 2 * k / n, -1 + 2 * (k + 1) / n
        run, mat_run = [], None

        def sortir(run, mat_run):
            if len(run) < 2:
                return
            secs = []
            for s in run:
                w = K.largeur_a(s, z) - marge
                xa, xb = fa * w + 0.006, fb * w - 0.006
                y = K.y_coque(s, t_de_z(s, z))
                hz = lambda x: z + 0.06 * (1 - (x / max(w, 0.1)) ** 2)
                secs.append([Vector((xa, y, hz(xa) - ep)), Vector((xb, y, hz(xb) - ep)), Vector((xb, y, hz(xb))), Vector((xa, y, hz(xa)))])
            m.loft(secs, mat_run)

        for s in sts:
            w = K.largeur_a(s, z) - marge
            y = K.y_coque(s, t_de_z(s, z))
            xc = (fa + fb) / 2 * w
            dedans = any(t[0] < xc < t[1] and t[2] < y < t[3] for t in trous)
            if dedans:
                if run:
                    run.append(s)
                    sortir(run, mat_run)
                run, mat_run = [], None
                continue
            m_ici = "bois"
            if usees and usees(xc, y):
                m_ici = "usure"
            if neuves and neuves(k, y):
                m_ici = "reparation"
            if mat_run is not None and m_ici != mat_run:
                run.append(s)
                sortir(run, mat_run)
                run = [s]
            else:
                run.append(s)
            mat_run = m_ici
        sortir(run, mat_run)


trou = (TROU_ESC[0] - 0.05, TROU_ESC[1] + 0.05, TROU_ESC[2], TROU_ESC[3])
use_pont = lambda x, y: (abs(x - ROUE[0]) < 1.2 and ROUE[1] - 1 < y < CABESTAN[1] + 1) or (abs(x) < 1.6 and -1.5 < y < 2.2) or \
    (ESC_DUNETTE[0] - 0.2 < x < ESC_DUNETTE[1] + 0.2 and CABINE[1] < y < CABINE[1] + 5.2)
lattes(pt, PONT, K.s_de(K.y_arriere + 0.3), K.s_de(K.y_avant - 1.4), 22, 0.24, trous=[trou], usees=use_pont,
       neuves=lambda k, y: k == 20 and 9.0 < y < 10.8)
lattes(pt, ENTREPONT, K.s_de(-11.0), K.s_de(9.6), 18, 0.26, usees=lambda x, y: abs(x) < 1.3 and -10 < y < 7)
# Barrots sous le pont principal (tous les 0,9 m) et épontilles dans l'axe.
y = -11.8
while y < 10.0:
    s = K.s_de(y)
    w = K.largeur_a(s, PONT - 0.3) - EP - 0.1
    if not (TROU_ESC[2] - 0.1 < y < TROU_ESC[3] + 0.1):
        pt.boite((-w, y - 0.11, PONT - 0.08 - 0.32), (w, y + 0.11, PONT - 0.08), "bois")
    else:
        for sx in (-1, 1):
            pt.boite((min(sx * w, sx * (ESC / 2 + 0.1)), y - 0.11, PONT - 0.4), (max(sx * w, sx * (ESC / 2 + 0.1)), y + 0.11, PONT - 0.08), "bois")
    y += 0.9
for yy in (-9.0, -6.3, -3.6, 8.2):
    pt.tube([Vector((0, yy, ENTREPONT)), Vector((0, yy, PONT - 0.4))], 0.13, 8, "bois")
# Encadrement de l'écoutille de l'escalier (hiloire de 0,3 m) et garde-corps.
xa, xb, y0, y1 = TROU_ESC
pt.boite((xa - 0.2, y0 - 0.2, PONT), (xb + 0.2, y0, PONT + 0.3), "bois")
for x in (xa - 0.2, xb):
    pt.boite((x, y0, PONT), (x + 0.2, y1 + 0.2, PONT + 0.3), "bois")
    pt.tube([Vector((x + 0.1, y0, PONT + 1.0)), Vector((x + 0.1, y1, PONT + 1.0))], 0.04, 6, "usure")
    for yy in (y0 + 0.1, (y0 + y1) / 2, y1):
        pt.tube([Vector((x + 0.1, yy, PONT + 0.3)), Vector((x + 0.1, yy, PONT + 1.0))], 0.04, 6, "bois")
finir(pt)

# =========================================================================================== cabine, dunette, escaliers
ca = C.Maillage("voilier_navire_cabine")
ya, yb = CABINE
w_av, w_ar = largeur_cabine()
H = PLAFOND_CABINE
E = 0.25
# Façade : morceaux de mur autour de la porte (1,8 × 2,6) et de deux fenêtres (1,0 × 0,9, appui à 1,1 m).
fen = [(-2.2, -1.2), (1.2, 2.2)]
z0 = PONT
ca.boite((-w_av, yb - E, z0), (-2.2, yb, z0 + H), "bois")
ca.boite((2.2, yb - E, z0), (w_av, yb, z0 + H), "bois")
ca.boite((-1.2, yb - E, z0), (-0.9, yb, z0 + H), "bois")
ca.boite((0.9, yb - E, z0), (1.2, yb, z0 + H), "bois")
ca.boite((-0.9, yb - E, z0 + 2.6), (0.9, yb, z0 + H), "bois")
for (a, b) in fen:
    ca.boite((a, yb - E, z0), (b, yb, z0 + 1.1), "bois")
    ca.boite((a, yb - E, z0 + 2.0), (b, yb, z0 + H), "bois")
    for (xa_, xb_, za, zb) in ((a, b, 1.05, 1.15), (a, b, 1.95, 2.05), (a - 0.05, a + 0.05, 1.05, 2.05), (b - 0.05, b + 0.05, 1.05, 2.05), ((a + b) / 2 - 0.03, (a + b) / 2 + 0.03, 1.1, 2.0)):
        ca.boite((xa_, yb - 0.02, z0 + za), (xb_, yb + 0.06, z0 + zb), "boiserie")   # encadrement + meneau, peints
    ca.boite((a, yb - E / 2 - 0.01, z0 + 1.1), (b, yb - E / 2 + 0.01, z0 + 2.0), "metal")   # vitre sombre
for (xa_, xb_, za, zb) in ((-1.0, 1.0, 2.6, 2.75), (-1.0, -0.85, 0, 2.75), (0.85, 1.0, 0, 2.75)):
    ca.boite((xa_, yb - 0.02, z0 + za), (xb_, yb + 0.08, z0 + zb), "boiserie")   # encadrement de la porte
# Lecture de la façade (vue de loin, elle se lisait comme une boîte lisse) : couvre-joints verticaux tous les 35 cm
# (planches), poteaux d'angle, corniche sous la dunette, plinthe.
xs_ = -w_av + 0.3
while xs_ < w_av - 0.25:
    if not any(a - 0.1 < xs_ < b + 0.1 for (a, b) in fen + [(-1.0, 1.0)]):
        ca.boite((xs_ - 0.035, yb - 0.01, z0 + 0.2), (xs_ + 0.035, yb + 0.035, z0 + H - 0.2), "bois")
    xs_ += 0.35
for sx in (-1, 1):
    ca.boite((min(sx * w_av, sx * (w_av - 0.22)), yb - 0.05, z0), (max(sx * w_av, sx * (w_av - 0.22)), yb + 0.12, z0 + H), "boiserie")
ca.boite((-w_av, yb - 0.02, z0 + H - 0.2), (w_av, yb + 0.16, z0 + H + 0.05), "boiserie")      # corniche
ca.boite((-w_av, yb - 0.02, z0 + H + 0.05), (w_av, yb + 0.1, z0 + H + 0.22), "bois")        # bandeau sous la dunette
ca.boite((-w_av, yb - 0.02, z0), (-1.0, yb + 0.07, z0 + 0.2), "boiserie")                   # plinthe
ca.boite((1.0, yb - 0.02, z0), (w_av, yb + 0.07, z0 + 0.2), "boiserie")
# Côtés et fond : murs épais (doublant le pavois), deux fenêtres de poupe au fond.
for sx in (-1, 1):
    ca.boite((min(sx * w_av, sx * (w_av - E)), ya, z0), (max(sx * w_av, sx * (w_av - E)), yb, z0 + H), "bois")
for (a, b) in ((-2.0, -0.6), (0.6, 2.0)):
    ca.boite((a, ya, z0 + 1.0), (b, ya + 0.06, z0 + 2.0), "metal")
    for (xa_, xb_, za, zb) in ((a - 0.08, b + 0.08, 0.92, 1.0), (a - 0.08, b + 0.08, 2.0, 2.08), (a - 0.08, a, 0.92, 2.08), (b, b + 0.08, 0.92, 2.08)):
        ca.boite((xa_, ya - 0.06, z0 + za), (xb_, ya + 0.01, z0 + zb), "boiserie")   # encadrements des fenêtres de poupe
ca.boite((-w_ar, ya, z0), (w_ar, ya + E, z0 + 1.0), "bois")
ca.boite((-w_ar, ya, z0 + 2.0), (w_ar, ya + E, z0 + H), "bois")
for (a, b) in ((-w_ar, -2.0), (-0.6, 0.6), (2.0, w_ar)):
    ca.boite((a, ya, z0 + 1.0), (b, ya + E, z0 + 2.0), "bois")
# Barrots apparents sous la dunette.
yy = ya + 0.6
while yy < yb - 0.3:
    ca.boite((-w_av + E, yy - 0.1, z0 + H - 0.0), (w_av - E, yy + 0.1, z0 + H + 0.3 - 0.02), "bois")
    yy += 0.8
# Dunette : lattes + garde-corps à balustres (1,0 m), sauf l'arrivée de l'escalier.
lattes(ca, DUNETTE, K.s_de(ya - 0.1), K.s_de(yb), 6, 0.24, usees=lambda x, y: abs(x) < 1.2)
for sx in (-1, 1):
    ca.boite((sx * w_av - 0.07, ya, DUNETTE + 0.92), (sx * w_av + 0.07, yb, DUNETTE + 1.02), "usure")
    yy = ya + 0.1
    while yy < yb:
        ca.boite((sx * w_av - 0.04, yy - 0.04, DUNETTE), (sx * w_av + 0.04, yy + 0.04, DUNETTE + 0.92), "bois")
        yy += 0.3
xs = -w_av
while xs < ESC_DUNETTE[0] - 0.1:
    ca.boite((xs - 0.04, yb - 0.04, DUNETTE), (xs + 0.04, yb + 0.04, DUNETTE + 0.92), "bois")
    xs += 0.3
ca.boite((-w_av, yb - 0.07, DUNETTE + 0.92), (ESC_DUNETTE[0] - 0.1, yb + 0.07, DUNETTE + 1.02), "usure")
# Mobilier de la cabine (espacé de 2 m) : table à cartes, couchette, coffre, étagère.
ca.boite((-1.2, ya + 2.0, z0 + 0.82), (1.2, ya + 3.2, z0 + 0.9), "usure")
for (px, py) in ((-1.1, ya + 2.1), (1.1, ya + 2.1), (-1.1, ya + 3.1), (1.1, ya + 3.1)):
    ca.boite((px - 0.05, py - 0.05, z0), (px + 0.05, py + 0.05, z0 + 0.82), "bois")
ca.boite((-w_ar + E, ya + 0.4, z0), (-w_ar + E + 0.9, ya + 2.4, z0 + 0.55), "bois")
ca.boite((w_ar - E - 0.6, ya + 0.4, z0), (w_ar - E, ya + 1.4, z0 + 0.6), "bois")


def escalier(m, x0, x1, y_haut, z_haut, y_bas, z_bas):
    n = max(2, int(round((z_haut - z_bas) / 0.19)))
    for k in range(n):
        za = z_haut - (k + 1) * (z_haut - z_bas) / n
        ya_ = y_haut + k * (y_bas - y_haut) / n
        yb_ = y_haut + (k + 1) * (y_bas - y_haut) / n
        m.boite((x0, min(ya_, yb_) - 0.03, za - 0.05), (x1, max(ya_, yb_) + 0.03, za), "usure")          # marche (giron)
        yr = yb_ if y_bas > y_haut else yb_
        m.boite((x0, min(yr, yr) - 0.02, za - (z_haut - z_bas) / n), (x1, yr + 0.02, za - 0.05), "bois")  # contremarche
    for x in (x0 - 0.1, x1):   # limons
        a = Vector((x + 0.05, y_haut, z_haut)); b = Vector((x + 0.05, y_bas, z_bas))
        d = (b - a)
        m.boite_orientee((a + b) / 2 + Vector((0, 0, -0.15)), Vector((0.05, 0, 0)), d / 2, Vector((0, 0, 0.18)), "bois")
        m.tube([a + Vector((0, 0, 0.95)), b + Vector((0, 0, 0.95))], 0.045, 6, "usure")                   # rampe
        for f in (0.0, 0.5, 1.0):
            p = a.lerp(b, f)
            m.tube([p, p + Vector((0, 0, 0.95))], 0.04, 6, "bois")


escalier(ca, ESC_DUNETTE[0], ESC_DUNETTE[1], yb, DUNETTE, yb + 4.6, PONT)
escalier(ca, TROU_ESC[0], TROU_ESC[1], TROU_ESC[2], PONT, TROU_ESC[3] - 0.1, ENTREPONT)
finir(ca)

# =========================================================================================== figure de proue : le goéland
# Une vraie figure de proue : une seule masse continue (support sculpté, corps, cou, tête), ailes repliées collées au
# corps avec 3 grandes masses de plumes superposées, tête fière tournée vers l'avant, bec épais et crochu. La cage est
# arrondie par une subdivision douce (Catmull-Clark) ; les plumes fines viendront de la sculpture haute définition.
fp = C.Maillage("voilier_navire_figure")


def etrave_y(z):
    """Position en long de l'étrave à la hauteur z (l'étrave est élancée : elle recule vers le bas)."""
    t = t_de_z(0.993, z)
    return K.y_coque(0.993, t)


# L'oiseau s'adosse à l'étrave : son ventre touche l'étrave à 2,6 m ; tout est placé par rapport à ce point.
y_e = etrave_y(2.6) - 0.45


def contre_coque(p, ecart=0.07):
    """Repousse un point des ailes sur la surface extérieure de la coque (les ailes épousent les joues de l'avant)."""
    s_ = K.s_de(min(p.y, K.y_avant - 0.02))
    w = K.largeur_a(s_, min(p.z, K.livet(s_))) + ecart
    if abs(p.x) < w and p.y < etrave_y(p.z) + 0.05:
        return Vector((math.copysign(w, p.x if p.x != 0 else 1.0), p.y, p.z))
    return p


def section_ellipse(c, d, rx, rz, n=10, aplati_bas=1.0):
    d = d.normalized()
    haut = Vector((0, -d.z, d.y)).normalized()
    pts = []
    for a in range(n):
        ang = a * math.tau / n
        z = math.sin(ang) * rz * (aplati_bas if math.sin(ang) < 0 else 1.0)
        pts.append(c + Vector((math.cos(ang) * rx, 0, 0)) + haut * z)
    return pts


def loft_courbe(m, chemin, rayons, materiau, n=10):
    secs = []
    for k, (c, (rx, rz)) in enumerate(zip(chemin, rayons)):
        d = chemin[min(k + 1, len(chemin) - 1)] - chemin[max(k - 1, 0)]
        secs.append(section_ellipse(c, d, rx, rz, n))
    m.loft(secs, materiau)


# Support sculpté : une console en volute qui part de l'étrave et porte le ventre de l'oiseau.
support = [Vector((0, etrave_y(1.7) - 0.05, 1.7)), Vector((0, etrave_y(1.95) + 0.1, 1.95)), Vector((0, etrave_y(2.25) + 0.3, 2.25)),
           Vector((0, y_e + 0.75, 2.55))]
loft_courbe(fp, support, [(0.16, 0.14), (0.2, 0.18), (0.24, 0.22), (0.3, 0.26)], "reparation", 8)
# Petite volute à la base du support, enroulée contre l'étrave (pas un crochet : elle reste dans l'épaisseur du bois).
vol = [Vector((0, etrave_y(1.7) + 0.02 + 0.12 * math.sin(a), 1.62 + 0.12 * math.cos(a))) for a in [i * 0.9 for i in range(6)]]
fp.tube(vol, [0.12 - 0.012 * i for i in range(6)], 8, "reparation", fermer=True)
# Corps, cou et tête d'un seul tenant, en courbe douce (de la queue contre l'étrave au bout de la tête).
dos = [Vector((0, y_e + 0.2, 2.25)), Vector((0, y_e + 0.7, 2.6)), Vector((0, y_e + 1.4, 3.0)), Vector((0, y_e + 2.05, 3.35)),
       Vector((0, y_e + 2.55, 3.7)), Vector((0, y_e + 2.85, 3.92)), Vector((0, y_e + 3.15, 4.02)), Vector((0, y_e + 3.45, 4.0))]
r_dos = [(0.12, 0.1), (0.42, 0.36), (0.62, 0.55), (0.55, 0.52), (0.3, 0.32), (0.24, 0.27), (0.29, 0.29), (0.17, 0.18)]
loft_courbe(fp, dos, r_dos, "reparation", 12)
tete = dos[6]
# Bec épais, légèrement crochu, et une ligne de commissure ; yeux sous une arcade (regard fier vers l'avant).
bec = [tete + Vector((0, 0.28, -0.02)), tete + Vector((0, 0.6, -0.04)), tete + Vector((0, 0.86, -0.02)), tete + Vector((0, 0.95, -0.1))]
loft_courbe(fp, bec, [(0.12, 0.11), (0.09, 0.08), (0.05, 0.05), (0.015, 0.02)], "metal", 8)
for sx in (-1, 1):
    fp.tube([tete + Vector((sx * 0.24, 0.05, 0.08)), tete + Vector((sx * 0.27, 0.09, 0.08))], 0.055, 6, "metal")       # œil
    fp.tube([tete + Vector((sx * 0.2, -0.05, 0.17)), tete + Vector((sx * 0.22, 0.14, 0.15))], 0.05, 6, "reparation")  # arcade
    # Aile repliée, collée au flanc : une grande masse lisse (les couvertures) qui épouse le corps…
    aile = [Vector((sx * 0.5, y_e + 2.1, 3.42)), Vector((sx * 0.62, y_e + 1.5, 3.08)), Vector((sx * 0.58, y_e + 0.9, 2.72)),
            Vector((sx * 0.46, y_e + 0.35, 2.4)), Vector((sx * 0.3, y_e - 0.15, 2.15))]
    secs = []
    for k, (c, (h, e)) in enumerate(zip(aile, [(0.18, 0.08), (0.36, 0.14), (0.4, 0.15), (0.3, 0.12), (0.12, 0.06)])):
        n_out = Vector((sx, 0, 0))
        secs.append([c + Vector((0, 0, h)), c + n_out * e, c + Vector((0, 0, -h * 0.8)), c - n_out * e * 0.3])
    secs = [[contre_coque(p) for p in q] for q in secs]
    fp.loft(secs if sx > 0 else [list(reversed(q)) for q in secs], "reparation")
    # …puis 3 grandes masses de plumes (rémiges) superposées, qui débordent vers l'arrière le long de l'étrave.
    for k in range(3):
        dz = -0.12 - 0.2 * k
        mass = [Vector((sx * (0.6 + 0.03 * k), y_e + 1.3, 2.95 + dz)), Vector((sx * (0.56 + 0.03 * k), y_e + 0.5, 2.6 + dz)),
                Vector((sx * (0.42 + 0.03 * k), y_e - 0.3, 2.3 + dz)), Vector((sx * (0.28 + 0.03 * k), y_e - 0.85 - 0.15 * k, 2.12 + dz))]
        secs = []
        for c, (h, e) in zip(mass, [(0.16, 0.07), (0.2, 0.09), (0.15, 0.07), (0.04, 0.03)]):
            n_out = Vector((sx, 0, 0))
            secs.append([c + Vector((0, 0, h)), c + n_out * e, c + Vector((0, 0, -h)), c - n_out * e * 0.3])
        secs = [[contre_coque(p, 0.07 + 0.04 * k) for p in q] for q in secs]
        fp.loft(secs if sx > 0 else [list(reversed(q)) for q in secs], "reparation")
ob_fp = finir(fp)
# Arrondi doux de la sculpture (comme un bois taillé et poncé), appliqué : c'est la basse résolution du jeu.
sd = ob_fp.modifiers.new("Arrondi", "SUBSURF")
sd.levels = sd.render_levels = 1
bpy.context.view_layer.objects.active = ob_fp
for o in bpy.context.scene.objects:
    o.select_set(o == ob_fp)
bpy.ops.object.modifier_apply(modifier=sd.name)

# =========================================================================================== pièces séparées, pivots, états
# Chaque pièce mobile ou cassable est un objet à part, enfant d'un « pivot » (empty) placé sur son point de rotation,
# axe local Z = axe de mouvement. Hiérarchie : navire > pièces. Voir le cahier des charges (navire-fiche.md § 7).
from mathutils import Matrix  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

sc = bpy.context.scene
racine = bpy.data.objects.new("navire", None)
sc.collection.objects.link(racine)
PIVOTS = {}      # nom -> empty
PIECES = {}      # nom de l'objet maillé -> catégorie
CORDAGES = []    # (nom de l'objet, [points en coordonnées monde]) : cordages dormants
SOCKETS = {}     # nom -> empty (points d'attache des cordages courants)
CORDES_DYN = []  # (nom, [noms de sockets])
mats["toile"].use_backface_culling = False
# Toile translucide (comme une vraie voile de coton) : la face à l'ombre reçoit la lumière qui traverse, elle reste
# claire avec ses laizes quel que soit l'angle de la vergue (avant, la face à l'ombre devenait gris foncé et plate).
_nt = mats["toile"].node_tree
_bsdf = _nt.nodes.get("Principled BSDF")
_sortie = _nt.nodes.get("Material Output")
_tr = _nt.nodes.new("ShaderNodeBsdfTranslucent")
_lien = _bsdf.inputs["Base Color"].links[0].from_socket
_nt.links.new(_lien, _tr.inputs["Color"])
_att = _nt.nodes.new("ShaderNodeMix")
_att.data_type = "RGBA"; _att.blend_type = "MULTIPLY"; _att.inputs[0].default_value = 1.0
_nt.links.new(_lien, _att.inputs[6]); _att.inputs[7].default_value = (0.6, 0.6, 0.6, 1.0)
_nt.links.new(_att.outputs[2], _tr.inputs["Color"])
_add = _nt.nodes.new("ShaderNodeAddShader")
_nt.links.new(_bsdf.outputs[0], _add.inputs[0])
_nt.links.new(_tr.outputs[0], _add.inputs[1])
_nt.links.new(_add.outputs[0], _sortie.inputs["Surface"])


def vu():
    bpy.context.view_layer.update()


def pivot(nom, point, axe=Vector((0, 0, 1)), parent=None, haut="Y"):
    e = bpy.data.objects.new("pivot_" + nom, None)
    e.empty_display_size = 0.3
    sc.collection.objects.link(e)
    axe = axe.normalized()
    if haut == "Y" and abs(axe.y) > 0.95:
        haut = "X"
    q = axe.to_track_quat("Z", haut)
    monde = Matrix.Translation(point) @ q.to_matrix().to_4x4()
    parent = parent or racine
    vu()
    e.parent = parent
    e.matrix_basis = parent.matrix_world.inverted() @ monde
    vu()
    PIVOTS[nom] = e
    return e


def enfant(m, nom, parent=None, categorie="mobile"):
    """Maillage construit en coordonnées monde → objet enfant de parent, sommets exprimés dans son repère."""
    parent = parent or racine
    ob = m.objet(materiaux=mats)
    ob.name = nom
    ob.data.name = nom
    vu()
    ob.data.transform(parent.matrix_world.inverted())
    ob.parent = parent
    ob.matrix_basis = Matrix.Identity(4)
    objets[nom] = ob
    PIECES[nom] = categorie
    return ob


def socket(nom, point, parent=None):
    e = bpy.data.objects.new("corde_" + nom, None)
    e.empty_display_size = 0.08
    sc.collection.objects.link(e)
    parent = parent or racine
    vu()
    e.parent = parent
    e.matrix_basis = parent.matrix_world.inverted() @ Matrix.Translation(point)
    SOCKETS[nom] = e
    return e


# Les grandes pièces fixes (coque, ponts, cabine, figure) sous la racine.
for nom in ("voilier_navire_coque", "voilier_navire_ponts", "voilier_navire_cabine", "voilier_navire_figure"):
    objets[nom].parent = racine
    PIECES[nom] = "fixe"
ya, yb = CABINE
w_av, w_ar = largeur_cabine()

# ------------------------------------------------------------------ ferrures fixes : porte-haubans, cadènes, bossoirs…
fx = C.Maillage("greement_fixe")
cd_fixe = C.Maillage("cordages_fixes")


def redecouper(points, pas=0.6):
    """Découpe un cordage en tronçons courts (la vérification juge chaque tronçon près ou loin de ses attaches)."""
    sortie = [points[0]]
    for a, b in zip(points, points[1:]):
        n = max(1, int((b - a).length / pas))
        sortie += [a.lerp(b, (i + 1) / n) for i in range(n)]
    return sortie


def cordage_fixe(m, nom_obj, points, r, cotes=4):
    points = redecouper([Vector(p) for p in points])
    m.tube(points, r, cotes, "cordage", fermer=True, lisse=False)
    CORDAGES.append((nom_obj, points))


tete_beaupre = Vector((0, K.y_avant + BEAUPRE, PONT + 2.4))
fx.tube([Vector((0, K.y_avant - 2.2, PONT + 0.8)), Vector((0, K.y_avant, PONT + 1.3)), tete_beaupre], [0.34, 0.3, 0.16], 10, "bois")
etrave_bas = Vector((0, K.y_coque(0.993, t_de_z(0.993, 0.6)) + 0.2, 0.6))
fx.boite(etrave_bas - Vector((0.08, 0.08, 0.08)), etrave_bas + Vector((0.08, 0.08, 0.08)), "metal")   # piton de sous-barbe
cordage_fixe(cd_fixe, "cordages_fixes", [tete_beaupre + Vector((0, -0.3, -0.2)), etrave_bas + Vector((0, 0.05, 0))], 0.03)
# Barre à roue : socle et palier (fixes) ; guindeau et bittes ; linguet du cabestan.
r0 = Vector((ROUE[0], ROUE[1], PONT))
fx.boite(r0 + Vector((-0.25, -0.3, 0)), r0 + Vector((0.25, 0.22, 1.05)), "bois")
fx.boite(r0 + Vector((-0.08, 0.05, 1.05)), r0 + Vector((0.08, 0.2, 1.28)), "bois")   # palier de l'axe
c0 = Vector((CABESTAN[0], CABESTAN[1], PONT))
fx.tube([c0, c0 + Vector((0, 0, 0.06))], 0.78, 16, "metal")                         # cercle à linguets
fx.tube([Vector((-1.0, 10.9, PONT + 0.55)), Vector((1.0, 10.9, PONT + 0.55))], 0.3, 10, "bois")   # guindeau
for sx in (-1.15, 1.15):
    fx.boite((sx - 0.12, 10.6, PONT), (sx + 0.12, 11.2, PONT + 0.9), "bois")
# Bossoir d'ancre (bâbord avant) : poutre qui dépasse de 1,2 m, avec son réa.
y_bos = 10.0
x_bos = K.largeur_a(K.s_de(y_bos), PONT + 1.1)
bout_bossoir = Vector((-(x_bos + 1.2), y_bos, PONT + 1.15))
fx.boite((-(x_bos + 1.25), y_bos - 0.13, PONT + 1.0), (-(x_bos - 0.6), y_bos + 0.13, PONT + 1.25), "bois")
ecubier = Vector((-(K.largeur_a(K.s_de(y_bos), PONT + 0.5) + 0.02), y_bos, PONT + 0.5))

galoche = Vector((-0.9, 10.2, PONT + 0.2))   # à l'avant le pont n'a plus que 1,4 m de demi-largeur
fx.boite(galoche - Vector((0.12, 0.12, 0.2)), galoche + Vector((0.12, 0.12, 0.06)), "metal")
# Bossoirs du canot (fixes) et leurs réas.
bossoirs_canot = []
for sx in (-1, 1):
    a = Vector((sx * 1.6, ya + 0.3, DUNETTE + 0.4))
    b = Vector((sx * 1.6, ya - 1.2, DUNETTE + 1.7))
    c = Vector((sx * 1.6, ya - 2.0, DUNETTE + 1.3))
    fx.tube([a, b, c], 0.08, 6, "metal", fermer=True)
    bossoirs_canot.append(c - Vector((0, 0, 0.1)))
# Mât de rechange saisi sur ses chantiers (tribord, entre le grand mât et la misaine).
fx.tube([Vector((2.35, 1.8, PONT + 0.42)), Vector((2.35, 8.0, PONT + 0.42))], [0.24, 0.18], 10, "bois")
for yy in (2.4, 7.4):
    fx.boite((2.0, yy - 0.12, PONT), (2.7, yy + 0.12, PONT + 0.2), "bois")
# Lanternes (fixes ; leur lumière est un point nommé « lumiere_* »).
LANTERNES = {"poupe_babord": Vector((-w_av + 0.07, ya + 0.15, DUNETTE + 1.35)), "poupe_tribord": Vector((w_av - 0.07, ya + 0.15, DUNETTE + 1.35)),
             "cabine": Vector((0, ya + 2.6, PONT + PLAFOND_CABINE - 0.6)), "entrepont_av": Vector((0, 4.6, PONT - 0.95)),
             "entrepont_ar": Vector((0, -4.5, PONT - 0.95))}
for nom_l, p in LANTERNES.items():
    fx.boite(p - Vector((0.14, 0.14, 0.2)), p + Vector((0.14, 0.14, 0.15)), "metal")
    fx.tube([p + Vector((0, 0, 0.15)), p + Vector((0, 0, 0.35 if "entrepont" in nom_l or nom_l == "cabine" else 0.25))], 0.02, 4, "metal")
SABORD_PIVOTS = []

# ------------------------------------------------------------------ mâts (préfracturés), vergues, voiles, haubans
SAIL = {}
X_VOILE = -0.6   # au repos, les voiles sont bordées à bâbord (sous le vent du mât), décalées de 0,6 m par le racage
RAYONS = {}
for nom, (y, hm) in MATS.items():
    z0 = DUNETTE if nom == "tapecul" else PONT
    pied = Vector((0, y, z0))
    d = Vector((0, -math.sin(math.radians(4)), math.cos(math.radians(4))))
    haut = pied + d * hm
    r_bas = 0.36 if nom != "tapecul" else 0.26
    RAYONS[nom] = r_bas
    rayon = lambda h: r_bas * (1.0 - 0.45 * h / hm)
    f_casse = 0.42 * hm
    mb = C.Maillage("mat_%s_bas" % nom)
    if nom != "tapecul":
        mb.tube([Vector((0, y, ENTREPONT)), pied], r_bas + 0.02, 12, "bois")
    mb.tube([pied + d * h for h in (0, f_casse * 0.5, f_casse)], [rayon(0), rayon(f_casse * 0.5), rayon(f_casse)], 12, "bois")
    mb.tube([pied, pied + Vector((0, 0, 0.18))], r_bas + 0.25, 12, "bois")
    enfant(mb, "mat_%s_bas" % nom, categorie="mat")
    p_haut = pivot("mat_%s_haut" % nom, pied + d * f_casse, d)
    mh = C.Maillage("mat_%s_haut" % nom)
    mh.tube([pied + d * h for h in (f_casse, hm * 0.6, hm * 0.85, hm)], [rayon(f_casse), rayon(hm * 0.6), rayon(hm * 0.85), rayon(hm)], 12, "bois")
    mh.tube([haut, haut + Vector((0, 0, 0.25))], rayon(hm) * 1.2, 10, "bois")
    for f in (0.55, 0.78):
        mh.tube([pied + d * hm * f, pied + d * (hm * f + 0.12)], rayon(hm * f) + 0.03, 12, "metal")
    capelage = pied + d * hm * 0.82
    mh.tube([capelage - d * 0.1, capelage + d * 0.25], rayon(hm * 0.82) + 0.06, 10, "bois")
    bloc_haut = haut - d * 0.6 + Vector((0, 0.4, 0))
    mh.boite_orientee(bloc_haut, Vector((0.07, 0, 0)), Vector((0, 0.1, 0)), Vector((0, 0, 0.16)), "bois")
    mh.boite_orientee(bloc_haut + Vector((0, -0.2, 0.1)), Vector((0.03, 0, 0)), Vector((0, 0.14, 0)), Vector((0, 0, 0.03)), "metal")
    enfant(mh, "mat_%s_haut" % nom, p_haut, "mat")
    # Éclats du mât cassé (visibles seulement à l'état « cassé »), sur le tronçon qui reste.
    ec = C.Maillage("eclats_%s" % nom)
    for k in range(9):
        a = k * math.tau / 9
        rr = rayon(f_casse) * 0.85
        base = pied + d * (f_casse - 0.05) + Vector((math.cos(a) * rr, math.sin(a) * rr, 0))
        h_e = 0.25 + 0.35 * ((k * 37) % 5) / 4
        ec.tube([base, base + d * h_e + Vector((math.cos(a) * 0.03, math.sin(a) * 0.03, 0))], [0.06, 0.005], 4, "bois")
    enfant(ec, "eclats_%s" % nom, categorie="etat")
    if GREEMENT == "tiers":
        # Vergue : pivote autour de l'axe du mât (pivot_vergue_*), se hisse le long de lui ; « bord_* » retourne la voile.
        vh, vl, bo, hb = {"misaine": (16.5, 7.0, 6.5, 3.2), "grand": (18.5, 9.4, 8.5, 3.2), "tapecul": (10.0, 6.0, 5.0, 2.8)}[nom]   # la grand-voile s'arrête 1 m avant la dunette
        xv = {"misaine": -1.3, "grand": -0.6, "tapecul": -0.5}[nom]   # misaine plus au large : sa chute passe dehors du guindant de la grand-voile
        p_vergue = pivot("vergue_%s" % nom, pied + d * vh, d, p_haut)
        bord = bpy.data.objects.new("bord_%s" % nom, None)
        sc.collection.objects.link(bord)
        bord.parent = p_vergue
        bord.matrix_basis = Matrix.Identity(4)
        PIVOTS["bord_%s" % nom] = bord
        vu()
        point_drisse = pied + d * vh
        v_av = point_drisse + Vector((xv, 0.3 * vl, -0.4))
        v_ar = point_drisse + Vector((xv, -0.7 * vl, 1.8))
        vg = C.Maillage("vergue_%s" % nom)
        vg.tube([v_av + Vector((0, 0.3, -0.1)), (v_av + v_ar) / 2, v_ar + Vector((0, -0.3, 0.1))], [0.08, 0.13, 0.07], 8, "bois")
        # Racage : un anneau autour du mât (rayon plus grand que le mât à sa base : il glisse sur toute la hauteur), relié
        # à la vergue par une estrope ; l'anneau tourne autour de l'axe du mât sans jamais le toucher.
        anneau_c = point_drisse
        ring = [anneau_c + (r_bas + 0.12) * Vector((math.cos(a * math.tau / 14), math.sin(a * math.tau / 14), 0)) for a in range(15)]
        vg.tube(ring, 0.03, 4, "metal", fermer=False)
        vg.tube([anneau_c + Vector((-(r_bas + 0.12), 0, 0)), point_drisse + Vector((xv + 0.04, 0, 0))], 0.035, 4, "metal")
        p_dr = point_drisse + Vector((xv, 0, 0.3))
        vg.boite_orientee(p_dr, Vector((0.07, 0, 0)), Vector((0, 0.1, 0)), Vector((0, 0, 0.16)), "bois")
        enfant(vg, "vergue_%s" % nom, bord, "vergue")
        base = pied + d * hb
        amure = base + Vector((xv, 0.25 * bo, 0))
        ecoute = base + Vector((xv, -0.75 * bo, 0))
        SAIL[nom] = dict(amure=amure, ecoute=ecoute, v_av=v_av, v_ar=v_ar, d=d, pied=pied, bord=bord, p_vergue=p_vergue,
                         chute=(v_av.z - 0.2) - (z0 + 2.1), hm=hm, f_casse=f_casse, p_haut=p_haut, haut=haut)
        # Sockets des cordages courants : drisse (tête de mât → vergue), écoute (point d'écoute → poulie de pont → taquet).
        socket("drisse_%s_a" % nom, bloc_haut + Vector((0, 0, -0.12)), p_haut)
        socket("drisse_%s_b" % nom, p_dr + Vector((0, 0, 0.14)), objets["vergue_%s" % nom])
        socket("ecoute_%s_a" % nom, ecoute + Vector((0, 0, -0.05)), bord)
        if nom != "tapecul":
            yt = ROUE[1] + 3.0 + (1.5 if nom == "grand" else 3.0)
            taquet = Vector((-K.largeur_a(K.s_de(yt), PONT + 0.7) + 0.3, yt, PONT + 0.7))
            fx.boite(taquet - Vector((0.08, 0.25, 0.05)), taquet + Vector((0.08, 0.25, 0.05)), "metal")
            bloc_pont = Vector((ecoute.x - 1.2, ecoute.y, PONT + 0.2)) if nom == "misaine" else Vector((ecoute.x - 1.8, ecoute.y + 1.8, PONT + 0.2))   # en avant de la roue : l'écoute passe au-dessus
        else:
            taquet = Vector((-w_av + 0.15, ya + 0.6, DUNETTE + 0.95))
            fx.boite(taquet - Vector((0.08, 0.25, 0.05)), taquet + Vector((0.08, 0.25, 0.05)), "metal")
            # Queue de malet : espar qui dépasse de l'arrière pour border le tapecul (le point d'écoute est hors du navire).
            fx.tube([Vector((ecoute.x, ya + 0.6, DUNETTE + 0.12)), Vector((ecoute.x, ecoute.y - 0.2, DUNETTE + 0.45))], [0.12, 0.08], 8, "bois")
            bloc_pont = Vector((ecoute.x, ecoute.y + 0.05, DUNETTE + 0.62))
        fx.boite(bloc_pont - Vector((0.1, 0.1, 0.2)), bloc_pont + Vector((0.1, 0.1, 0.08)), "metal")
        socket("ecoute_%s_b" % nom, bloc_pont + Vector((0, 0, 0.08)))
        socket("ecoute_%s_c" % nom, taquet + Vector((0.09, 0, 0)))
        CORDES_DYN.append(("drisse_%s" % nom, ["drisse_%s_a" % nom, "drisse_%s_b" % nom]))
        CORDES_DYN.append(("ecoute_%s" % nom, ["ecoute_%s_a" % nom, "ecoute_%s_b" % nom, "ecoute_%s_c" % nom]))
    else:
        # Voile à corne : guindant le long du mât (côté arrière), tenu par des cercles en bois ; corne en haut (pivote
        # autour du mât et se hisse par la drisse de mât et la drisse de pic) ; gui en bas (pivote, ne se hisse pas).
        # Toute la voilure tourne autour de l'axe du mât (pivot_vergue_*) ; « bord_* » retourne le creux de la toile.
        hb_c, gl, hg, cl, ang = {"misaine": (2.45, 5.6, 13.5, 5.0, 35.0), "grand": (3.0, 4.8, 15.0, 4.8, 38.0),
                                 "tapecul": (2.3, 4.0, 8.6, 3.6, 32.0)}[nom]
        p_vergue = pivot("vergue_%s" % nom, pied + d * hg, d, p_haut)
        bord = bpy.data.objects.new("bord_%s" % nom, None)
        sc.collection.objects.link(bord)
        bord.parent = p_vergue
        bord.matrix_basis = Matrix.Identity(4)
        PIVOTS["bord_%s" % nom] = bord
        vu()
        arr = Vector((0, -1, 0))
        r_g = rayon(hb_c) + 0.12          # mâchoires de corne : écartées du mât (assez pour passer en bas, où il est plus gros)
        r_b = rayon(hb_c) + 0.12
        gorge = pied + d * hg + arr * r_g                                   # point de drisse (mâchoires de la corne)
        pic = gorge + Vector((0, -math.cos(math.radians(ang)) * cl, math.sin(math.radians(ang)) * cl))
        vg = C.Maillage("vergue_%s" % nom)                                  # la corne
        vg.tube([gorge, gorge.lerp(pic, 0.5), pic], [0.1, 0.09, 0.06], 8, "bois")
        for sx in (1, -1):   # mâchoires : deux joues de part et d'autre du mât, sans le toucher
            j0 = gorge + Vector((sx * (rayon(hb_c) + 0.07), 0, 0))
            vg.boite_orientee(j0 + Vector((0, r_g * 0.55, 0)), Vector((0.025, 0, 0)), Vector((0, r_g * 0.55, 0)), Vector((0, 0, 0.09)), "bois")
        p_pic = gorge.lerp(pic, 0.62) + Vector((0, 0, 0.1))
        vg.boite_orientee(p_pic, Vector((0.05, 0, 0)), Vector((0, 0.08, 0)), Vector((0, 0, 0.05)), "metal")
        enfant(vg, "vergue_%s" % nom, bord, "vergue")
        amure = pied + d * hb_c + arr * r_b
        bout_gui = amure + Vector((0, -gl, 0))
        gu = C.Maillage("gui_%s" % nom)
        gu.tube([amure, amure.lerp(bout_gui, 0.6), bout_gui], [0.11, 0.12, 0.08], 8, "bois")
        for sx in (1, -1):
            j0 = amure + Vector((sx * (rayon(hb_c) + 0.06), 0, 0))
            gu.boite_orientee(j0 + Vector((0, r_b * 0.55, 0)), Vector((0.025, 0, 0)), Vector((0, r_b * 0.55, 0)), Vector((0, 0, 0.1)), "bois")
        enfant(gu, "gui_%s" % nom, bord, "vergue")
        # Collier de gui sur le mât, sous le gui (le gui y repose et tourne au-dessus).
        fx.tube([pied + d * (hb_c - 0.32), pied + d * (hb_c - 0.2)], rayon(hb_c) + 0.08, 12, "bois")
        ecoute = bout_gui
        SAIL[nom] = dict(amure=amure + Vector((0, -0.05, 0.12)), ecoute=ecoute + Vector((0, 0.15, 0.12)),
                         v_av=gorge + Vector((0, -0.05, -0.12)), v_ar=pic + Vector((0, 0.15, -0.1)),
                         d=d, pied=pied, bord=bord, p_vergue=p_vergue, chute=(hg - hb_c) - 0.75, hm=hm, f_casse=f_casse,
                         p_haut=p_haut, haut=haut, hb=hb_c, hg=hg, rayon=rayon, corne=True, guindant=hg - hb_c, R_cercle=rayon(hb_c) + 0.1,
                         gorge_l=gorge.copy(), ang=ang)
        # Poulies de drisse sur le mât (côté arrière) : drisse de mât sous le capelage, drisse de pic en tête de mât.
        b_mat = capelage - d * 0.35 + arr * (rayon(hm * 0.8) + 0.12)
        b_pic = haut - d * 0.45 + arr * (rayon(hm) + 0.12)
        mp = C.Maillage("mat_%s_poulies" % nom)
        for bp in (b_mat, b_pic):
            mp.boite_orientee(bp, Vector((0.06, 0, 0)), Vector((0, 0.09, 0)), Vector((0, 0, 0.14)), "bois")
            mp.tube([bp + Vector((0, 0.09, 0)), bp - arr * 0.12], 0.025, 4, "metal")
        enfant(mp, "mat_%s_poulies" % nom, p_haut, "mat")
        socket("drisse_%s_a" % nom, b_mat + Vector((0, 0, -0.16)), p_haut)
        socket("drisse_%s_b" % nom, gorge + Vector((0, 0, 0.12)), objets["vergue_%s" % nom])
        socket("pic_%s_a" % nom, b_pic + Vector((0, -0.02, -0.16)), p_haut)
        socket("pic_%s_b" % nom, p_pic + Vector((0, 0, 0.06)), objets["vergue_%s" % nom])
        socket("ecoute_%s_a" % nom, bout_gui + Vector((0, 0.25, -0.13)), objets["gui_%s" % nom])
        if nom == "misaine":
            bloc_pont = Vector((1.6, bout_gui.y + 0.2, PONT + 0.2))      # à côté du panneau de l'escalier
            taquet = Vector((1.6, bout_gui.y + 1.0, PONT + 0.45))       # taquet sur une bitte, à côté de la poulie
        elif nom == "grand":
            # Gui haut (3 m) : il passe au-dessus de la rampe de l'escalier de dunette. Écoute bordée à bâbord (l'escalier
            # est à tribord).
            bloc_pont = Vector((-0.3, bout_gui.y + 0.5, PONT + 0.2))
            taquet = Vector((-(K.largeur_a(K.s_de(bout_gui.y + 0.5), PONT + 0.7) - 0.3), bout_gui.y + 0.5, PONT + 0.7))
        else:
            # Queue de malet : espar qui dépasse de l'arrière ; l'écoute du tapecul y est bordée.
            fx.tube([Vector((0, ya + 0.6, DUNETTE + 0.12)), Vector((0, bout_gui.y - 0.4, DUNETTE + 0.45))], [0.12, 0.08], 8, "bois")
            bloc_pont = Vector((0, bout_gui.y + 0.05, DUNETTE + 0.62))
            taquet = Vector((w_av - 0.15, ya + 0.6, DUNETTE + 0.95))
        fx.boite(taquet - Vector((0.08, 0.25, 0.05)), taquet + Vector((0.08, 0.25, 0.05)), "metal")
        fx.boite(bloc_pont - Vector((0.1, 0.1, 0.2)), bloc_pont + Vector((0.1, 0.1, 0.08)), "metal")
        socket("ecoute_%s_b" % nom, bloc_pont + Vector((0, 0, 0.08)))
        socket("ecoute_%s_c" % nom, taquet + Vector((-0.09 if taquet.x > 0 else 0.09, 0, 0)))
        CORDES_DYN.append(("drisse_%s" % nom, ["drisse_%s_a" % nom, "drisse_%s_b" % nom]))
        CORDES_DYN.append(("pic_%s" % nom, ["pic_%s_a" % nom, "pic_%s_b" % nom]))
        CORDES_DYN.append(("ecoute_%s" % nom, ["ecoute_%s_a" % nom, "ecoute_%s_b" % nom, "ecoute_%s_c" % nom]))
    # Porte-haubans, cadènes et caps de mouton du bas (fixes, des deux bords) ; haubans raidis / largués (états).
    n_h = 3 if nom == "tapecul" else 5
    for cote in (1, -1):
        if nom != "tapecul":
            s_ = K.s_de(y - 0.5)
            p_ = K.point(s_, 1.0, cote)
            z_ph = p_.z - 0.42
            x_in = max(K.largeur_a(K.s_de(yy_), zz_) for yy_ in (y - 1.9, y - 0.55, y + 0.8) for zz_ in (z_ph, z_ph + 0.6)) - 0.02
            dy_ph = 0.0 if GREEMENT == "tiers" else (1.0 if nom != "misaine" else 0.0)
            fx.boite((min(cote * x_in, cote * (x_in + 0.6)), y - 1.9 + dy_ph, z_ph), (max(cote * x_in, cote * (x_in + 0.6)), y + 0.8 + dy_ph, z_ph + 0.14), "bois")
            for yy in (y - 1.6 + dy_ph, y - 0.55 + dy_ph, y + 0.5 + dy_ph):
                xb = K.largeur_a(K.s_de(yy), z_ph - 0.6)
                fx.boite((min(cote * xb, cote * (x_in + 0.45)), yy - 0.05, z_ph - 0.6), (max(cote * xb, cote * (x_in + 0.45)), yy + 0.05, z_ph), "bois")
            bord_ext = lambda yc, x_in=x_in, z_ph=z_ph, cote=cote: Vector((cote * (x_in + 0.5), yc, z_ph + 0.14))
            portee = 2.2
        else:
            x_in = w_av + 0.07
            z_ph = DUNETTE + 0.5
            dy_ph = 0.0 if GREEMENT == "tiers" else 1.0
            fx.boite((min(cote * x_in, cote * (x_in + 0.45)), y - 1.4 + dy_ph, z_ph), (max(cote * x_in, cote * (x_in + 0.45)), y + 0.7 + dy_ph, z_ph + 0.12), "bois")
            bord_ext = lambda yc, x_in=x_in, z_ph=z_ph, cote=cote: Vector((cote * (x_in + 0.38), yc, z_ph + 0.12))
            portee = 1.8
        raidis = C.Maillage("haubans_%s_%s_raidis" % (nom, "tribord" if cote > 0 else "babord"))
        largues = C.Maillage("haubans_%s_%s_largues" % (nom, "tribord" if cote > 0 else "babord"))
        nom_r = raidis.nom
        bas_list, haut_list = [], []
        for k in range(n_h):
            # Corne : haubans en avant du mât (de +1,6 m à -0,2 m), pour laisser le gui et la toile tourner.
            avance = 1.6 if nom != "misaine" else 0.5     # misaine : moins en avant (le bossoir d'ancre est juste devant)
            yc = (y + 0.6 - k * (portee / (n_h - 1))) if GREEMENT == "tiers" else (y + avance - k * (1.8 / (n_h - 1)))
            pl = bord_ext(yc)
            if nom != "tapecul":
                bas_cad = Vector((cote * (K.largeur_a(K.s_de(yc), pl.z - 1.2) + 0.04), yc, pl.z - 1.2))
            else:
                bas_cad = Vector((cote * (w_av + 0.02), yc, pl.z - 0.5))
            fx.tube([bas_cad, pl - Vector((0, 0, 0.14)), pl + Vector((0, 0, 0.04))], 0.03, 4, "metal", lisse=False)   # cadène
            capb = pl + Vector((0, 0, 0.05))
            h_top = capelage + Vector((cote * (rayon(hm * 0.82) + 0.06), 0, 0))
            dd = (h_top - capb).normalized()
            fx.tube([capb, capb + dd * 0.07], 0.11, 8, "bois")                       # cap de mouton du bas (posé)
            caph = capb + dd * 0.45
            raidis.tube([caph, caph + dd * 0.07], 0.11, 8, "bois")                   # cap de mouton du haut
            cordage_fixe(raidis, nom_r, [capb + dd * 0.035, caph + dd * 0.035], 0.025)   # ridoir
            cordage_fixe(raidis, nom_r, [caph + dd * 0.035, h_top], 0.03)              # hauban → capelage
            bas_list.append(caph + dd * 0.07)
            haut_list.append(h_top)
            # Largué : cap du haut et glène posés sur le porte-hauban, à côté du cap du bas.
            largues.tube([capb + Vector((0, 0.24, 0.0)), capb + Vector((0, 0.24, 0.07))], 0.11, 8, "bois")
            glene = [capb + Vector((cote * 0.0, -0.22, 0.03)) + 0.12 * Vector((math.cos(a * math.tau / 10), math.sin(a * math.tau / 10), 0)) for a in range(11)]
            largues.tube(glene, 0.03, 4, "cordage", fermer=False)
        zz = bas_list[0].z + 0.4
        z_fin = haut_list[0].z - 2.0
        while zz < z_fin:
            for k in range(n_h - 1):
                pa = bas_list[k].lerp(haut_list[k], (zz - bas_list[k].z) / (haut_list[k].z - bas_list[k].z))
                pb = bas_list[k + 1].lerp(haut_list[k + 1], (zz - bas_list[k + 1].z) / (haut_list[k + 1].z - bas_list[k + 1].z))
                q1 = pa.lerp(pb, 0.5) - Vector((0, 0, 0.05 + 0.08 * (pa - pb).length))
                raidis.tube([pa, q1, pb], 0.013, 3, "cordage", fermer=False, lisse=False)
                CORDAGES.append((nom_r, [pa, q1, pb]))
            zz += 0.42
        enfant(raidis, raidis.nom, categorie="hauban")
        enfant(largues, largues.nom, categorie="hauban")

# ------------------------------------------------------------------ voiles : maillage à formes (morph targets)
COUTURES = [k / 8 for k in range(1, 8)]
US = sorted(set([0.0, 0.03, 0.97, 1.0, 0.42, 0.55] + [round(c + e, 4) for c in COUTURES for e in (-0.01, 0.0, 0.01)]))
VS = sorted(set([0.0, 0.04, 0.12, 0.24, 0.96, 1.0, 0.5, 0.62] + [round(k / 6, 4) for k in range(1, 6)]))


def construire_voile(nom):
    S = SAIL[nom]
    amure, ecoute, v_av, v_ar, d = S["amure"], S["ecoute"], S["v_av"], S["v_ar"], S["d"]
    nv = (ecoute - amure).cross(v_av - amure).normalized()
    if nv.x > 0:
        nv = -nv   # le creux se fait vers bâbord (sous le vent, loin du mât)
    T = -d * S["chute"]
    patch = (nom == "grand")

    def point(u, v, face, etat):
        bas = amure.lerp(ecoute, u)
        haut = v_av.lerp(v_ar, u)
        corde = (ecoute - amure).length * (1 - v) + (v_ar - v_av).length * v
        g = (u ** 0.6) * (1 - u) / 0.3274
        creux = 0.075 * corde * g * (0.7 + 0.3 * math.sin(math.pi * v))
        creux += 0.03 * math.sin(math.pi * ((u * 8) % 1.0)) * (1 - abs(2 * v - 1) ** 3) * (0.3 + 0.7 * g)
        ep = 0.012
        if u < 0.03 or u > 0.97 or v < 0.04 or v > 0.96:
            ep += 0.015
        if any(abs(u - c) < 1e-6 for c in COUTURES):
            ep += 0.02
        if abs(v - 0.12) < 1e-6 or abs(v - 0.24) < 1e-6:
            ep += 0.025
        if patch and 0.42 <= u <= 0.55 and 0.5 <= v <= 0.62:
            ep += 0.012
        pli = 0.0
        if S.get("corne") and etat == "affalee":
            # Corne amenée : la corne descend et se couche sur le gui ; la toile est roulée en boudin entre les deux.
            haut = v_av.lerp(v_av + Vector((0, -(v_ar - v_av).length, 0)), u) + T
            plis = 0.05 * math.sin(math.pi * v * 7) + 0.04 * math.sin(math.pi * u * 11)
            p_f = haut - d * (0.12 + 0.2 * (1 - v)) + nv * (0.08 * math.sin(math.pi * v * 3) + plis)
            return p_f + nv * face * ep
        if S.get("corne") and etat in ("ris_1", "ris_2"):
            # Ris : la corne descend de la hauteur de la bande ; la toile sous la bande est roulée sur le gui.
            r = 0.12 if etat == "ris_1" else 0.24
            haut_r = haut - d * (r * S["guindant"])
            if v < r:
                p_r = bas + d * (0.12 + 0.1 * (v / r)) + nv * (0.1 + 0.05 * math.sin(v * 80))
                return p_r + nv * face * ep
            return bas.lerp(haut_r, (v - r) / (1 - r)) + nv * (creux + face * ep)
        if etat == "affalee":
            # Ferlée : toute la toile est roulée en un boudin sous la vergue descendue (au-dessus des têtes).
            haut = haut + T
            plis = 0.06 * math.sin(math.pi * v * 7) + 0.04 * math.sin(math.pi * u * 11)
            p_f = haut - d * (0.14 + 0.16 * (1 - v)) + nv * (0.1 * math.sin(math.pi * v * 3) + plis)
            return p_f + nv * face * ep
        elif etat in ("ris_1", "ris_2"):
            r = 0.12 if etat == "ris_1" else 0.24
            vv = r + (v - r) * 1.0 if v >= r else r - 0.002 * (r - v) * 40
            if v < r:
                pli = 0.1 + 0.06 * math.sin(v * 80)
            v = max(v, r * 0.999) if v < r else v
            vv = v
        else:
            vv = v
        if etat == "faseye":
            creux = creux * 0.15 + 0.12 * math.sin(math.pi * u * 7 + v * 3) * math.sin(math.pi * v)
        if etat == "vent_fort":
            creux *= 1.6
        p = bas.lerp(haut, vv)
        return p + nv * (creux + pli + face * ep)

    etats = ["base", "affalee", "ris_1", "ris_2", "faseye", "vent_fort"]
    sommets = {e: [] for e in etats}
    for face in (1, -1):
        for v in VS:
            for u in US:
                for e in etats:
                    sommets[e].append(point(u, v, face, None if e == "base" else e))
    nu, nvv = len(US), len(VS)
    idx = lambda f, i, j: (0 if f > 0 else nu * nvv) + i * nu + j
    faces_cercles = []
    if S.get("corne"):
        R = S["R_cercle"]
        hs = []
        h = S["hb"] + 0.45
        while h < S["hg"] - 0.35:
            hs.append(h)
            h += 0.75
        n_seg, sect = 8, [(0.0, 0.035), (0.035, -0.025), (-0.035, -0.025)]
        for k, hk in enumerate(hs):
            base_i = len(sommets["base"])
            for e in etats:
                if e == "affalee":
                    hc = S["hb"] + 0.3 + k * 0.08
                elif e in ("ris_1", "ris_2"):
                    rr = 0.12 if e == "ris_1" else 0.24
                    hc = hk - rr * S["guindant"] if hk - rr * S["guindant"] > S["hb"] + 0.3 + k * 0.08 else S["hb"] + 0.3 + k * 0.08
                else:
                    hc = hk
                c = S["pied"] + d * hc
                for a in range(n_seg):
                    ang = a * math.tau / n_seg
                    radial = Vector((math.cos(ang), math.sin(ang), 0))
                    for (dr, dz) in sect:
                        sommets[e].append(c + radial * (R + dr) + Vector((0, 0, dz)))
            for a in range(n_seg):
                ns = len(sect)
                for q in range(ns):
                    i0 = base_i + a * ns + q
                    i1 = base_i + a * ns + (q + 1) % ns
                    j0 = base_i + ((a + 1) % n_seg) * ns + q
                    j1 = base_i + ((a + 1) % n_seg) * ns + (q + 1) % ns
                    faces_cercles.append([i0, i1, j1, j0])
    faces, mat_faces = [], []
    iu = (US.index(0.42), US.index(0.55)); iv = (VS.index(0.5), VS.index(0.62))
    for f in (1, -1):
        for i in range(nvv - 1):
            for j in range(nu - 1):
                q = [idx(f, i, j), idx(f, i, j + 1), idx(f, i + 1, j + 1), idx(f, i + 1, j)]
                faces.append(q if f > 0 else list(reversed(q)))
                mat_faces.append(1 if patch and iv[0] <= i < iv[1] and iu[0] <= j < iu[1] else 0)
    bordure = [(i, 0) for i in range(nvv)] + [(nvv - 1, j) for j in range(1, nu)] + [(i, nu - 1) for i in range(nvv - 2, -1, -1)] + [(0, j) for j in range(nu - 2, 0, -1)]
    for k in range(len(bordure)):
        a, b = bordure[k], bordure[(k + 1) % len(bordure)]
        faces.append([idx(1, *a), idx(-1, *a), idx(-1, *b), idx(1, *b)])
        mat_faces.append(0)
    for fcz in faces_cercles:
        faces.append(fcz)
        mat_faces.append(2)
    me = bpy.data.meshes.new("voile_" + nom)
    me.from_pydata([tuple(p) for p in sommets["base"]], [], faces)
    me.update()
    me.materials.append(mats["toile"])
    me.materials.append(mats["reparation"])
    me.materials.append(mats["bois"])
    for k, p in enumerate(me.polygons):
        p.material_index = mat_faces[k]
        p.use_smooth = True
    ob = bpy.data.objects.new("voile_" + nom, me)
    sc.collection.objects.link(ob)
    inv = S["bord"].matrix_world.inverted()
    me.transform(inv)
    ob.parent = S["bord"]
    ob.matrix_basis = Matrix.Identity(4)
    ob.shape_key_add(name="base")
    for e in etats[1:]:
        cle = ob.shape_key_add(name=e)
        for k, p in enumerate(sommets[e]):
            cle.data[k].co = inv @ p
    objets["voile_" + nom] = ob
    PIECES["voile_" + nom] = "voile"
    return ob


for nom in MATS:
    construire_voile(nom)

# ------------------------------------------------------------------ étais, drailles et voiles d'avant (foc, trinquette)
# Une goélette porte ses voiles d'avant sur des drailles : la trinquette sur l'étai de misaine (tête de mât → étrave), le
# foc sur la draille de foc (haut du mât de misaine → bout du beaupré). Chaque voile pivote autour de sa draille
# (pivot_foc_*) : son point d'écoute passe d'un bord à l'autre ; elle se hisse le long de la draille (forme « affalee »),
# et deux écoutes, une par bord, vont du point d'écoute aux poulies posées sur la lisse.
FOCS = {}
if GREEMENT == "corne":
    Sm = SAIL["misaine"]
    rmis = Sm["rayon"]
    avant_mat = lambda h: Sm["pied"] + Sm["d"] * h + Vector((0, rmis(h) + 0.08, 0))
    pied_etai = Vector((0, K.y_avant + 1.0, PONT + 1.45 + 0.3))
    fx.tube([pied_etai - Vector((0, 0.08, 0.32)), pied_etai - Vector((0, -0.08, 0.32))], 0.33, 10, "metal")   # collier d'étai
    DRAILLES = {"trinquette": (avant_mat(Sm["hm"] * 0.78), pied_etai, 0.10, 0.70, 3.4, 0.9),
                "foc": (avant_mat(Sm["hm"] * 0.9), tete_beaupre + Vector((0, -0.25, 0.14)), 0.06, 0.74, 8.2, 5.6)}   # foc à bordure relevée : il passe au-dessus de la trinquette
    mp_f = C.Maillage("mat_misaine_poulies_focs")
    et_m = C.Maillage("etais_misaine")
    for nom_f, (haut_d, bas_d, f_amure, f_tete, bordure, monte) in DRAILLES.items():
        cordage_fixe(et_m, "etais_misaine", [haut_d, bas_d], 0.025)         # la draille (étai)
        axe = (haut_d - bas_d).normalized()
        L = (haut_d - bas_d).length
        perp = axe.cross(Vector((1, 0, 0))).normalized()
        if perp.y > 0:
            perp = -perp
        # Le guindant court 7 cm derrière la draille (l'épaisseur des mousquetons) : la toile ne touche pas l'étai.
        amure = bas_d + axe * (L * f_amure) + perp * 0.07
        tete = bas_d + axe * (L * f_tete) + perp * 0.07
        ecoute = amure + Vector((0, -bordure, monte))
        p_f = pivot("foc_" + nom_f, amure, axe)
        b_f = bpy.data.objects.new("bord_foc_" + nom_f, None)
        sc.collection.objects.link(b_f)
        b_f.parent = p_f
        b_f.matrix_basis = Matrix.Identity(4)
        PIVOTS["bord_foc_" + nom_f] = b_f
        vu()
        # Toile triangulaire : u le long du guindant (amure → tête), w du guindant vers la chute.
        nv = Vector((-1, 0, 0))
        UF, WF = [k / 10 for k in range(11)], [k / 6 for k in range(7)]
        etats_f = ["base", "affalee", "faseye", "vent_fort"]
        sommets = {e: [] for e in etats_f}

        def pt_f(u, w, face, etat):
            lu = amure.lerp(tete, u)
            p = lu.lerp(ecoute.lerp(tete, u), w)
            creux = 0.06 * (ecoute - amure).length * math.sin(math.pi * w) * (1 - u) * (0.6 + 0.4 * math.sin(math.pi * u))
            if etat == "vent_fort":
                creux *= 1.6
            if etat == "faseye":
                creux = 0.15 * creux + 0.1 * math.sin(math.pi * w * 5 + u * 4) * (1 - u) * math.sin(math.pi * w)
            if etat == "affalee":
                # Amenée : la toile glisse en bas de la draille, en tas sur l'amure.
                q = amure + axe * (0.15 + 0.5 * u) + Vector((0, -0.3 * w, -0.05 * w))
                return q + nv * (0.08 * math.sin(math.pi * u * 5) + face * 0.012)
            return p + nv * (creux + face * 0.012)
        for face in (1, -1):
            for u in UF:
                for w in WF:
                    for e in etats_f:
                        sommets[e].append(pt_f(u, w, face, e))
        nu_, nw_ = len(UF), len(WF)
        ix = lambda f, i, j: (0 if f > 0 else nu_ * nw_) + i * nw_ + j
        faces_f = []
        for f in (1, -1):
            for i in range(nu_ - 1):
                for j in range(nw_ - 1):
                    q = [ix(f, i, j), ix(f, i, j + 1), ix(f, i + 1, j + 1), ix(f, i + 1, j)]
                    faces_f.append(q if f > 0 else list(reversed(q)))
        for i in range(nu_ - 1):
            for j0, j1 in ((0, 0), (nw_ - 1, nw_ - 1)):
                faces_f.append([ix(1, i, j0), ix(1, i + 1, j0), ix(-1, i + 1, j0), ix(-1, i, j0)])
        me = bpy.data.meshes.new("voile_foc_" + nom_f)
        me.from_pydata([tuple(p) for p in sommets["base"]], [], faces_f)
        me.update()
        me.materials.append(mats["toile"])
        for poly in me.polygons:
            poly.use_smooth = True
        ob = bpy.data.objects.new("voile_foc_" + nom_f, me)
        sc.collection.objects.link(ob)
        inv = b_f.matrix_world.inverted()
        me.transform(inv)
        ob.parent = b_f
        ob.matrix_basis = Matrix.Identity(4)
        ob.shape_key_add(name="base")
        for e in etats_f[1:]:
            cle = ob.shape_key_add(name=e)
            for k, p in enumerate(sommets[e]):
                cle.data[k].co = inv @ p
        objets[ob.name] = ob
        PIECES[ob.name] = "voile"
        # Mousquetons sur la draille (bagues autour de l'étai, le long du guindant) : partie de la toile, ils glissent avec.
        # Poulies d'écoute sur la lisse, une par bord ; drisse de la tête à une poulie sur l'avant du mât.
        # Poulies d'écoute : la trinquette juste derrière son point d'écoute ; le foc plus en arrière, pour que ses
        # écoutes passent dehors de la chute de la trinquette (comme à bord).
        y_p = ecoute.y - 0.5 if nom_f == "trinquette" else 9.45
        for cote in (1, -1):
            x_l = cote * (K.largeur_a(K.s_de(y_p), PONT + 1.0) - 0.15)
            bp = Vector((x_l, y_p, PONT + 1.15))
            fx.boite(bp - Vector((0.08, 0.1, 0.12)), bp + Vector((0.08, 0.1, 0.06)), "metal")
            socket("ecoute_foc_%s_%s" % (nom_f, "tribord" if cote > 0 else "babord"), bp + Vector((0, 0, 0.06)))
            # Écoute au vent larguée : lovée en glène sur le pont, sous sa poulie (visible quand le foc est bordé de
            # l'autre bord ; l'écoute sous le vent, elle, est tendue).
            gl_m = C.Maillage("glene_foc_%s_%s" % (nom_f, "tribord" if cote > 0 else "babord"))
            c_g = Vector((x_l - cote * (0.45 if nom_f == "trinquette" else 1.0), y_p, PONT + 0.06))
            for t_ in range(3):
                gl_m.tube([c_g + (0.22 - 0.04 * t_) * Vector((math.cos(a * math.tau / 10), math.sin(a * math.tau / 10), 0)) + Vector((0, 0, 0.035 * t_)) for a in range(11)],
                          0.025, 4, "cordage", fermer=False)
            enfant(gl_m, gl_m.nom, categorie="etat")
        b_drisse = haut_d + Vector((0, 0.05, 0.35))
        mp_f.boite_orientee(b_drisse, Vector((0.05, 0, 0)), Vector((0, 0.07, 0)), Vector((0, 0, 0.12)), "bois")
        mp_f.tube([b_drisse - Vector((0, 0.07, 0)), b_drisse - Vector((0, 0.16, 0))], 0.02, 4, "metal")
        socket("drisse_foc_%s_a" % nom_f, b_drisse + Vector((0, 0, -0.14)), Sm["p_haut"])
        socket("foc_%s_tete" % nom_f, tete, b_f)
        socket("foc_%s_ecoute" % nom_f, ecoute, b_f)
        FOCS[nom_f] = dict(pivot=p_f, bord=b_f, amure=amure, tete=tete, ecoute=ecoute, i_tete=None)
        CORDES_DYN.append(("drisse_foc_" + nom_f, ["drisse_foc_%s_a" % nom_f, "foc_%s_tete" % nom_f]))
        for cote in ("babord", "tribord"):
            CORDES_DYN.append(("ecoute_foc_%s_%s" % (nom_f, cote), ["foc_%s_ecoute" % nom_f, "ecoute_foc_%s_%s" % (nom_f, cote)]))
    enfant(mp_f, "mat_misaine_poulies_focs", Sm["p_haut"], "mat")
    enfant(et_m, "etais_misaine", categorie="hauban")

# ------------------------------------------------------------------ roue → drosses → safran
pr_roue = pivot("roue", r0 + Vector((0, 0.38, 1.35)), Vector((0, 1, 0)))
ro = C.Maillage("roue")
centre = r0 + Vector((0, 0.38, 1.35))
ro.tube([centre - Vector((0, 0.15, 0)), centre + Vector((0, 0.12, 0))], 0.14, 10, "bois")         # moyeu + tambour des drosses
pts = [centre + 0.72 * Vector((math.cos(a * math.tau / 20), 0, math.sin(a * math.tau / 20))) for a in range(21)]
ro.tube(pts, 0.045, 6, "bois", fermer=False)
for k in range(8):
    dk = Vector((math.cos(k * math.tau / 8), 0, math.sin(k * math.tau / 8)))
    ro.tube([centre + dk * 0.14, centre + dk * 0.72], 0.025, 5, "bois")
    ro.tube([centre + dk * 0.74, centre + dk * 0.98], [0.035, 0.03], 6, "usure")
enfant(ro, "roue", pr_roue, "mobile")
haut_axe = Vector((0, K.y_arriere - 0.07, K.livet(0.0) + 0.13))
bas_axe = Vector((0, K.y_coque(0.0, 0.05) - 0.08, K.fond(0.0) + 0.05 * (K.livet(0.0) - K.fond(0.0))))   # le long du tableau incliné
pr_saf = pivot("safran", bas_axe, haut_axe - bas_axe)
sf = C.Maillage("safran")
axe = (haut_axe - bas_axe).normalized()
arr = axe.cross(Vector((1, 0, 0))).normalized()
if arr.y > 0:
    arr = -arr
secs = []
for k in range(9):
    t = k / 8
    p = bas_axe.lerp(haut_axe, t)
    corde = 0.62 if t < 0.5 else 0.62 - 0.45 * ((t - 0.5) / 0.5) ** 0.8
    if t < 0.2:
        corde *= 0.7 + 0.3 * math.sin(math.pi / 2 * t / 0.2)
    e = 0.028 - 0.008 * t
    secs.append([p + Vector((-e, 0, 0)), p + Vector((e, 0, 0)), p + arr * corde + Vector((0.01, 0, 0)), p + arr * corde + Vector((-0.01, 0, 0))])
sf.loft(secs, "bois")
tete = haut_axe + Vector((0, 0, 0.1))
sf.tube([haut_axe - axe * 0.05, tete], 0.07, 8, "bois")                                       # mèche
secteur = [tete + 0.4 * Vector((math.sin(a), -math.cos(a), 0)) for a in [math.radians(x) for x in range(-50, 51, 10)]]
sf.tube(secteur, 0.035, 5, "metal", fermer=False)                                              # secteur de barre (vers l'arrière)
sf.tube([tete, tete + Vector((0, -0.4, 0))], 0.04, 5, "metal")
enfant(sf, "safran", pr_saf, "mobile")
# Drosses : du tambour de la roue, elles descendent sous le pont par des réas, courent sous les barrots jusqu'à
# l'arrière, remontent par une jaumière, traversent le tableau et vont aux bouts du secteur du safran.
y_tamb = centre.y - 0.08
y_tab = lambda z: K.y_coque(0.0, t_de_z(0.0, z))
for sx in (-1, 1):
    pts_d = [centre + Vector((sx * 0.15, -0.08, -0.1)), Vector((sx * 0.15, y_tamb, PONT + 0.07)), Vector((sx * 0.45, y_tamb, PONT - 0.52)),
             Vector((sx * 0.45, CABINE[0] + 0.3, PONT - 0.52)),
             Vector((sx * 0.45, y_tab(PONT - 0.52) + 0.18, PONT - 0.52)), Vector((sx * 0.45, y_tab(PONT - 0.52) - 0.12, PONT - 0.52))]
    for p in pts_d[1:5]:
        fx.boite(p - Vector((0.06, 0.06, 0.06)), p + Vector((0.06, 0.06, 0.06)), "metal")       # réas et poulies
    noms_s = []
    for k, p in enumerate(pts_d):
        socket("drosse_%d_%d" % (sx, k), p, pr_roue if k == 0 else None)
        noms_s.append("drosse_%d_%d" % (sx, k))
    socket("drosse_%d_fin" % sx, tete + 0.4 * Vector((math.sin(math.radians(50 * sx)), -math.cos(math.radians(50 * sx)), 0)), objets["safran"])
    CORDES_DYN.append(("drosse_%d" % sx, noms_s + ["drosse_%d_fin" % sx]))

# ------------------------------------------------------------------ cabestan → chaîne → ancre
pr_cab = pivot("cabestan", c0, Vector((0, 0, 1)))
cb = C.Maillage("cabestan")
cb.tube([c0 + Vector((0, 0, 0.08)), c0 + Vector((0, 0, 0.18)), c0 + Vector((0, 0, 0.75)), c0 + Vector((0, 0, 0.95))], [0.6, 0.38, 0.42, 0.55], 12, "bois")
for k in range(6):   # trous des barres + 2 barres en place (rayon 1,1 m : à 1,5 m, il restait 70 cm devant l'escalier de dunette)
    dk = Vector((math.cos(k * math.tau / 6), math.sin(k * math.tau / 6), 0))
    cb.boite_orientee(c0 + Vector((0, 0, 0.85)) + dk * 0.55, dk * 0.03, dk.cross(Vector((0, 0, 1))) * 0.07, Vector((0, 0, 0.07)), "metal")
for k in (0, 3):
    dk = Vector((math.cos(k * math.tau / 6), math.sin(k * math.tau / 6), 0))
    cb.tube([c0 + Vector((0, 0, 0.85)) + dk * 0.5, c0 + Vector((0, 0, 0.85)) + dk * 1.1], [0.06, 0.05], 6, "usure")
enfant(cb, "cabestan", pr_cab, "mobile")
ancre_rest = bout_bossoir - Vector((0, 0, 0.35))
pr_anc = pivot("ancre", ancre_rest, Vector((0, 0, 1)))
an = C.Maillage("ancre")
an.tube([ancre_rest + Vector((0.12, 0, 0)) + 0.13 * Vector((0, math.cos(a), math.sin(a))) for a in [i * math.tau / 10 for i in range(11)]], 0.025, 4, "metal", fermer=False)   # organeau
an.tube([ancre_rest - Vector((0, 0, 0.1)), ancre_rest - Vector((0, 0, 2.3))], [0.07, 0.09], 8, "metal")      # verge
an.tube([ancre_rest + Vector((0, -0.85, -0.3)), ancre_rest + Vector((0, 0.85, -0.3))], [0.08, 0.08], 6, "bois")  # jas
for sx in (-1, 1):
    bras = [ancre_rest - Vector((0, 0, 2.3)), ancre_rest + Vector((sx * 0.55, 0, -2.15)), ancre_rest + Vector((sx * 0.85, 0, -1.7))]
    an.tube(bras, [0.08, 0.07, 0.05], 6, "metal")
    an.boite_orientee(ancre_rest + Vector((sx * 0.75, 0, -1.85)), Vector((0.12, 0, 0.1)) * sx, Vector((0, 0.18, 0)), Vector((-0.08 * sx, 0, 0.12)), "metal")   # pattes
enfant(an, "ancre", pr_anc, "mobile")
socket("chaine_a", c0 + Vector((0, 0.45, 0.45)))   # la chaîne quitte le tambour toujours du côté de l'avant
for nom_r, pr_ in (("chaine_r1", Vector((-1.75, 1.0, PONT + 0.2))), ("chaine_r2", Vector((-1.75, 7.2, PONT + 0.2)))):
    fx.boite(pr_ - Vector((0.12, 0.12, 0.2)), pr_ + Vector((0.12, 0.12, 0.06)), "metal")   # poulies de retour (la chaîne contourne l'écoutille)
    socket(nom_r, pr_ + Vector((0, 0, 0.06)))
socket("chaine_b", galoche + Vector((0, 0, 0.06)))
p_rail = K.point(K.s_de(y_bos + 0.6), 1.0, -1)
rouleau = Vector((p_rail.x + 0.1, y_bos + 0.6, p_rail.z + 0.2))
fx.tube([rouleau - Vector((0, 0.18, 0)), rouleau + Vector((0, 0.18, 0))], 0.12, 10, "metal")   # rouleau d'étrave sur le plat-bord
socket("chaine_c", rouleau + Vector((0.12, 0, 0.1)))
socket("chaine_c2", rouleau + Vector((-0.12, 0, 0.1)))
socket("chaine_d0", bout_bossoir + Vector((-0.08, 0, 0.3)))
socket("chaine_d", bout_bossoir + Vector((-0.08, 0, -0.13)))
socket("chaine_e", ancre_rest + Vector((0.12, 0, 0.13)), objets["ancre"])
CORDES_DYN.append(("chaine", ["chaine_a", "chaine_r1", "chaine_r2", "chaine_b", "chaine_c", "chaine_c2", "chaine_d0", "chaine_d", "chaine_e"]))

# ------------------------------------------------------------------ canot (descend sur ses bossoirs), porte, mantelets
yc0 = ya - 2.25
zc = DUNETTE - 0.7
pr_can = pivot("canot", Vector((0, yc0, zc + 0.05)), Vector((0, 0, 1)))
cn = C.Maillage("canot")
for cote in (1, -1):
    for k in range(3):
        secs = []
        for i in range(9):
            f = i / 8
            x = -2.2 + 4.4 * f
            w = 0.85 * math.sin(math.pi * f) ** 0.6 + 0.03
            ta, tb = k / 3, (k + 1) / 3 - 0.02
            pa = Vector((x, yc0 + cote * w * (0.35 + 0.65 * ta), zc - 0.45 * (1 - ta) * math.sin(math.pi * f) ** 0.5))
            pb = Vector((x, yc0 + cote * w * (0.35 + 0.65 * tb), zc - 0.45 * (1 - tb) * math.sin(math.pi * f) ** 0.5))
            secs.append([pa, pb, pb - Vector((0, cote * 0.03, 0)), pa - Vector((0, cote * 0.03, 0))])
        if cote < 0:
            secs = [list(reversed(q)) for q in secs]
        cn.loft(secs, "reparation" if (cote == 1 and k == 1) else "bois")
for x in (-1.0, 0.0, 1.0):
    cn.boite((x - 0.12, yc0 - 0.7, zc - 0.2), (x + 0.12, yc0 + 0.7, zc - 0.14), "usure")
for sx in (-1, 1):
    cn.tube([Vector((-1.8, yc0 + sx * 0.4, zc - 0.1)), Vector((1.8, yc0 + sx * 0.4, zc - 0.1))], 0.035, 5, "bois")
    cn.tube([Vector((sx * 1.6, yc0, zc - 0.05)), Vector((sx * 1.6, yc0, zc + 0.1))], 0.04, 5, "metal")   # pitons de levage
enfant(cn, "canot", pr_can, "mobile")
for i_b, sx in enumerate((-1, 1)):
    socket("palan_%d_a" % sx, bossoirs_canot[i_b])
    socket("palan_%d_b" % sx, Vector((sx * 1.6, yc0, zc + 0.1)), objets["canot"])
    CORDES_DYN.append(("palan_%d" % sx, ["palan_%d_a" % sx, "palan_%d_b" % sx]))
# Porte de la cabine (charnière bâbord, s'ouvre vers l'intérieur).
pr_porte = pivot("porte_cabine", Vector((-0.84, yb - 0.12, PONT + 0.01)), Vector((0, 0, 1)))
po = C.Maillage("porte_cabine")
po.boite((-0.82, yb - 0.15, PONT + 0.1), (0.86, yb - 0.09, PONT + 2.57), "bois")
po.tube([Vector((0.7, yb - 0.06, PONT + 1.1)), Vector((0.7, yb - 0.06, PONT + 1.12))], 0.04, 6, "metal")
enfant(po, "porte_cabine", pr_porte, "mobile")
# Mantelets des sabords (charnière en haut, s'ouvrent vers l'extérieur).
for k, (c_, n_, cote, tg) in enumerate(SABORDS):
    nh = Vector((n_.x, n_.y, 0)).normalized()
    nh = (nh - tg * nh.dot(tg)).normalized()          # mantelet vertical, parallèle au bordé en plan, assez au large
    up = Vector((0, 0, 1))                            # pour l'évasement du bordé (encadrements verticaux)
    charniere = c_ + up * 0.47 + nh * 0.32
    pm = pivot("mantelet_%d" % k, charniere, tg)
    mm = C.Maillage("mantelet_%d" % k)
    mm.boite_orientee(c_ + nh * 0.32 + up * 0.02, nh * 0.025, tg * 0.52, up * 0.45, "bois")
    enfant(mm, "mantelet_%d" % k, pm, "mobile")
    PIVOTS["mantelet_%d" % k]["cote"] = cote
# Panneaux de dégâts (3 états) et lanternes (points de lumière).
for k, P in PANNEAUX.items():
    for etat, m in P.items():
        enfant(m, "degat_%d_%s" % (k, etat), categorie="degat")
for nom_l, p in LANTERNES.items():
    e = bpy.data.objects.new("lumiere_" + nom_l, None); sc.collection.objects.link(e)
    e.parent = racine; e.matrix_basis = Matrix.Translation(p)
enfant(fx, "greement_fixe", categorie="fixe")
enfant(cd_fixe, "cordages_fixes", categorie="hauban")
vu()

# =========================================================================================== états, cordages courants, vérification
import json  # noqa: E402

for nom in MATS:
    if SAIL[nom].get("corne"):
        SAIL[nom]["gorge_local"] = objets["vergue_" + nom].matrix_world.inverted() @ SAIL[nom]["gorge_l"]
BASE = {n: e.matrix_basis.copy() for n, e in PIVOTS.items()}
BASE_OBJ = {n: o.matrix_basis.copy() for n, o in objets.items()}
STRUCTURE = {"voilier_navire_coque", "voilier_navire_ponts", "voilier_navire_cabine", "voilier_navire_figure"}
AUTORISES = set()
for nom in MATS:
    AUTORISES |= {frozenset(("voile_" + nom, "vergue_" + nom)), frozenset(("mat_%s_haut" % nom, "mat_%s_bas" % nom)),
                  frozenset(("eclats_" + nom, "mat_%s_bas" % nom)), frozenset(("eclats_" + nom, "mat_%s_haut" % nom)),
                  frozenset(("mat_%s_bas" % nom, "voilier_navire_ponts")), frozenset(("mat_%s_bas" % nom, "voilier_navire_cabine")),
                  frozenset(("mat_%s_bas" % nom, "greement_fixe")), frozenset(("mat_%s_poulies" % nom, "mat_%s_haut" % nom)),
                  frozenset(("mat_%s_poulies_focs" % nom, "mat_%s_haut" % nom)),
                  frozenset(("voile_" + nom, "gui_" + nom))}
for s in STRUCTURE:
    AUTORISES.add(frozenset(("greement_fixe", s)))
for nom in MATS:
    for cote in ("tribord", "babord"):
        AUTORISES.add(frozenset(("haubans_%s_%s_largues" % (nom, cote), "greement_fixe")))   # glène posée sur le porte-hauban
for nf in FOCS:
    for cote in ("babord", "tribord"):
        AUTORISES.add(frozenset(("glene_foc_%s_%s" % (nf, cote), "voilier_navire_ponts")))
        AUTORISES.add(frozenset(("glene_foc_%s_%s" % (nf, cote), "greement_fixe")))
for k in PANNEAUX:
    for e in ("intact", "troue", "repare"):
        for s in STRUCTURE | {"greement_fixe"}:
            AUTORISES.add(frozenset(("degat_%d_%s" % (k, e), s)))


def est_corde(n):
    return n.startswith(("haubans_", "cordages_fixes", "dyn_", "etais_"))


def rot_z(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Z")


def rot_y(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Y")


ETAT_REPOS = {"vergue": {n: 0.0 for n in MATS}, "hisse": {n: 1.0 for n in MATS}, "ris": {n: 0 for n in MATS},
              "bord": {n: "babord" for n in MATS}, "vent": 0.0, "faseye": 0.0, "roue": 0.0, "cabestan": 0.0,
              "casse": {n: 0.0 for n in MATS}, "canot": 0.0, "porte": 0.0, "mantelets": 0.0,
              "degats": {str(k): "intact" for k in PANNEAUX},
              "focs": {n: {"angle": 0.0, "hisse": 1.0} for n in FOCS}}
SIGNE_MANTELET = {}
ETAT_COURANT = {}
MANTELET_SEUL = None
PROFONDEUR_ANCRE = 9.0


def copie(e):
    return json.loads(json.dumps(e))


def appliquer(E):
    for nom in MATS:
        S = SAIL[nom]
        PIVOTS["vergue_" + nom].matrix_basis = BASE["vergue_" + nom] @ rot_z(E["vergue"][nom])
        cote_v = E["bord"][nom]
        if S.get("corne") and E["vergue"][nom] != 0.0:   # corne : la toile se creuse toujours sous le vent (côté du gui)
            cote_v = "babord" if E["vergue"][nom] < 0 else "tribord"
        PIVOTS["bord_" + nom].matrix_basis = Matrix.Diagonal((1.0 if cote_v == "babord" else -1.0, 1.0, 1.0, 1.0))
        if S.get("corne"):
            # Corne : elle descend (amenée, ou ris pris) et se couche à plat en descendant jusqu'au gui.
            amene = 1 - E["hisse"][nom]
            ris_m = {0: 0.0, 1: 0.12, 2: 0.24}[E["ris"][nom]] * S["guindant"] * (1 - amene)
            g_l = S["gorge_local"]
            objets["vergue_" + nom].matrix_basis = (BASE_OBJ["vergue_" + nom] @ Matrix.Translation((0, 0, -amene * S["chute"] - ris_m))
                                                   @ Matrix.Translation(g_l) @ Matrix.Rotation(math.radians(S["ang"] * amene), 4, "X")
                                                   @ Matrix.Translation(-g_l))
        else:
            objets["vergue_" + nom].matrix_basis = BASE_OBJ["vergue_" + nom] @ Matrix.Translation((0, 0, -(1 - E["hisse"][nom]) * S["chute"]))
        cles = objets["voile_" + nom].data.shape_keys.key_blocks
        cles["affalee"].value = 1 - E["hisse"][nom]
        cles["ris_1"].value = 1.0 if E["ris"][nom] == 1 else 0.0
        cles["ris_2"].value = 1.0 if E["ris"][nom] == 2 else 0.0
        cles["vent_fort"].value = E["vent"]
        cles["faseye"].value = E["faseye"]
        casse = E["casse"][nom]
        # Le tronçon cassé s'écarte du chicot (du côté où il tombe), glisse jusqu'au pont, puis bascule sur le pavois.
        chute_z = min(1.0, abs(casse) / 30.0) * (S["f_casse"] - 1.3)
        ecart = -min(1.0, abs(casse) / 10.0) * (0.9 if S.get("corne") else 0.0)
        PIVOTS["mat_%s_haut" % nom].matrix_basis = BASE["mat_%s_haut" % nom] @ Matrix.Translation((ecart, 0, -chute_z)) @ rot_y(casse)
        vb = E["bord"][nom]
        raidi = "tribord" if vb == "babord" else "babord"
        for cote in ("tribord", "babord"):
            if S.get("corne"):   # corne : haubans fixes, raidis des deux bords (en avant du mât)
                objets["haubans_%s_%s_raidis" % (nom, cote)].hide_render = casse != 0.0
                objets["haubans_%s_%s_largues" % (nom, cote)].hide_render = casse == 0.0
            else:
                objets["haubans_%s_%s_raidis" % (nom, cote)].hide_render = (cote != raidi) or casse != 0.0
                objets["haubans_%s_%s_largues" % (nom, cote)].hide_render = (cote == raidi) and casse == 0.0
        objets["eclats_" + nom].hide_render = casse == 0.0
        objets["voile_" + nom].hide_render = casse != 0.0
        objets["vergue_" + nom].hide_render = casse != 0.0
        if ("gui_" + nom) in objets:
            objets["gui_" + nom].hide_render = casse != 0.0
    casse_mis = E["casse"]["misaine"] != 0.0
    for nf, F in FOCS.items():
        ef = E.get("focs", {}).get(nf, {"angle": 0.0, "hisse": 1.0})
        PIVOTS["foc_" + nf].matrix_basis = BASE["foc_" + nf] @ rot_z(ef["angle"])
        PIVOTS["bord_foc_" + nf].matrix_basis = Matrix.Diagonal((1.0 if ef["angle"] <= 0 else -1.0, 1.0, 1.0, 1.0))
        cl = objets["voile_foc_" + nf].data.shape_keys.key_blocks
        cl["affalee"].value = 1 - ef["hisse"]
        cl["vent_fort"].value = E["vent"]
        cl["faseye"].value = E["faseye"]
        objets["voile_foc_" + nf].hide_render = casse_mis
        for cote in ("babord", "tribord"):   # glène de l'écoute au vent (larguée) ; au milieu, les deux sont tendues
            au_vent = (ef["angle"] < 0 and cote == "tribord") or (ef["angle"] > 0 and cote == "babord")
            objets["glene_foc_%s_%s" % (nf, cote)].hide_render = not au_vent
    if "etais_misaine" in objets:
        objets["etais_misaine"].hide_render = casse_mis
    PIVOTS["roue"].matrix_basis = BASE["roue"] @ rot_z(E["roue"])
    PIVOTS["safran"].matrix_basis = BASE["safran"] @ rot_z(max(-35.0, min(35.0, E["roue"] / 540.0 * 35.0)))
    PIVOTS["cabestan"].matrix_basis = BASE["cabestan"] @ rot_z(E["cabestan"])
    PIVOTS["ancre"].matrix_basis = BASE["ancre"] @ Matrix.Translation((0, 0, -PROFONDEUR_ANCRE * max(0.0, min(1.0, E["cabestan"] / 720.0))))
    PIVOTS["canot"].matrix_basis = BASE["canot"] @ Matrix.Translation((0, 0, -(zc - 0.35) * E["canot"]))
    PIVOTS["porte_cabine"].matrix_basis = BASE["porte_cabine"] @ rot_z(-E["porte"])
    for k in range(len(SABORDS)):
        a_m = E["mantelets"] if (MANTELET_SEUL is None or MANTELET_SEUL == k) else 0.0
        PIVOTS["mantelet_%d" % k].matrix_basis = BASE["mantelet_%d" % k] @ rot_z(a_m * SIGNE_MANTELET.get(k, 1.0))
    ETAT_COURANT.clear(); ETAT_COURANT.update(E)
    vu()
    for nf in FOCS:   # foc : la tête et le point d'écoute suivent la toile (hissée, amenée)
        ob = objets["voile_foc_" + nf]
        ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
        me = ev.to_mesh()
        p_tete = ev.matrix_world @ me.vertices[70].co
        p_ec = ev.matrix_world @ me.vertices[6].co
        ev.to_mesh_clear()
        SOCKETS["foc_%s_tete" % nf].matrix_world = Matrix.Translation(p_tete + Vector((0, 0, 0.06)))
        SOCKETS["foc_%s_ecoute" % nf].matrix_world = Matrix.Translation(p_ec + Vector((0, 0, -0.06)))
    for nom in MATS:   # le point d'écoute suit la voile (formes ris / affalée) : la corde reste attachée
        if SAIL[nom].get("corne"):
            continue        # corne : l'écoute est frappée au bout du gui
        ob = objets["voile_" + nom]
        ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
        me = ev.to_mesh()
        p_clew = ev.matrix_world @ me.vertices[len(US) - 1].co
        ev.to_mesh_clear()
        SOCKETS["ecoute_%s_a" % nom].matrix_world = Matrix.Translation(p_clew + Vector((0, 0, -0.05)))
    for k in PANNEAUX:
        for e in ("intact", "troue", "repare"):
            objets["degat_%d_%s" % (k, e)].hide_render = E["degats"][str(k)] != e
    vu()
    cordes_dynamiques()


DYN = []   # (nom d'objet, points)


def chainette(a, b, mou):
    pts = []
    for i in range(7):
        t = i / 6
        p = a.lerp(b, t)
        p.z -= mou * 4 * t * (1 - t)
        pts.append(p)
    return pts


def cordes_dynamiques():
    for o in list(bpy.data.objects):
        if o.name.startswith("dyn_"):
            bpy.data.objects.remove(o, do_unlink=True)
    DYN.clear()
    for nom, socks in CORDES_DYN:
        ps = [SOCKETS[s].matrix_world.translation.copy() for s in socks]
        if nom.startswith("ecoute_foc_"):   # écoute au vent : larguée (lovée sur le pont), pas tendue
            nf_, cote_ = nom[len("ecoute_foc_"):].rsplit("_", 1)
            a_f = ETAT_COURANT.get("focs", {}).get(nf_, {}).get("angle", 0.0)
            if (a_f < 0 and cote_ == "tribord") or (a_f > 0 and cote_ == "babord"):
                continue
        if any(ETAT_COURANT.get("casse", {}).get(m_, 0.0) != 0.0 and (m_ in nom or (m_ == "misaine" and "foc" in nom)) for m_ in MATS):
            continue   # mât cassé : sa drisse et son écoute sont larguées avec la voile
        m = C.Maillage("dyn_" + nom)
        tous = []
        for a, b in zip(ps, ps[1:]):
            mou = (0.004 if nom == "chaine" else 0.012) * (b - a).length + 0.01
            seg = chainette(a, b, mou)
            tous += seg if not tous else seg[1:]
        m.tube(redecouper(tous), 0.035 if nom == "chaine" else 0.02, 4, "metal" if nom == "chaine" else "cordage", fermer=True, lisse=False)
        ob = m.objet(materiaux=mats)
        DYN.append((ob.name, ps))


_cache = {}


def maillage_monde(o):
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    v = [ev.matrix_world @ x.co for x in me.vertices]
    f = [tuple(p.vertices) for p in me.polygons]
    ev.to_mesh_clear()
    return v, f


def bvh_de(o):
    cle = (o.name, tuple(round(x, 5) for row in o.matrix_world for x in row),
           tuple(round(k.value, 3) for k in o.data.shape_keys.key_blocks) if o.data.shape_keys else ())
    if cle not in _cache:
        v, f = maillage_monde(o)
        lo = Vector((min(p.x for p in v), min(p.y for p in v), min(p.z for p in v)))
        hi = Vector((max(p.x for p in v), max(p.y for p in v), max(p.z for p in v)))
        _cache[cle] = (BVHTree.FromPolygons(v, f), v, f, lo, hi)
    return _cache[cle]


def points_attache(nom):
    pts = [p for (n, l) in CORDAGES if n == nom for p in (l[0], l[-1])]
    pts += [p for (n, l) in DYN if n == nom for p in l]
    return pts


def bouts_dyn(nom):
    return [p for (n, l) in DYN if n == nom for p in (l[0], l[-1])]


def verifier(etiquette="", focus=None):
    vis = [o for o in sc.objects if o.type == "MESH" and not o.hide_render and (o.name in objets or o.name.startswith("dyn_"))]
    infos = {o.name: bvh_de(o) for o in vis}
    trav, details = 0, {}
    noms = sorted(infos)
    for i, a in enumerate(noms):
        for b in noms[i + 1:]:
            if a in STRUCTURE and b in STRUCTURE:
                continue
            if focus is not None and a not in focus and b not in focus:
                continue
            if frozenset((a, b)) in AUTORISES or (est_corde(a) and est_corde(b)):
                continue
            ta, va, fa, la, ha = infos[a]
            tb, vb, fb, lb, hb = infos[b]
            if any(la[k] > hb[k] + 0.05 or lb[k] > ha[k] + 0.05 for k in range(3)):
                continue
            paires = ta.overlap(tb)
            if not paires:
                continue
            reste = 0
            # Contre une voile, aucune excuse aux haubans ni aux enfléchures (leurs points d'attache sont partout le
            # long des haubans) : seul le bout d'une écoute amarrée au point d'écoute est toléré, sur 30 cm.
            contre_voile = a.startswith("voile_") or b.startswith("voile_")
            rayon_att = 0.3 if contre_voile else 0.6
            pa_att = (bouts_dyn(a) if contre_voile else points_attache(a)) if est_corde(a) else []
            pb_att = (bouts_dyn(b) if contre_voile else points_attache(b)) if est_corde(b) else []
            for (ia, ib) in paires:
                ca = sum((va[j] for j in fa[ia]), Vector()) / len(fa[ia])
                cb = sum((vb[j] for j in fb[ib]), Vector()) / len(fb[ib])
                if pa_att and min((ca - p).length for p in pa_att) < rayon_att:
                    continue
                if pb_att and min((cb - p).length for p in pb_att) < rayon_att:
                    continue
                reste += 1
                if reste <= 2:
                    exemples = details.setdefault("exemples", [])
                    exemples.append([a, b, [round(c, 2) for c in ca], [round(c, 2) for c in cb]])
            if reste:
                trav += reste
                details["%s x %s" % (a, b)] = reste
    # Bouts libres : chaque extrémité de cordage doit toucher une autre pièce (ou un autre cordage du même objet).
    libres = 0
    cordes = [(n, l) for (n, l) in CORDAGES if not objets[n].hide_render] + list(DYN)
    for (n, l) in cordes:
        for p in (l[0], l[-1]):
            ok = False
            for m_nom, (t, v, f, lo, hi) in infos.items():
                if m_nom == n:
                    continue
                if any(p[k] < lo[k] - 0.2 or p[k] > hi[k] + 0.2 for k in range(3)):
                    continue
                r = t.find_nearest(p)
                if r[0] is not None and r[3] < 0.15:
                    ok = True
                    break
            if not ok:
                for (n2, l2) in cordes:   # noué sur un autre cordage (enfléchure sur hauban)
                    if n2 == n and l2 is l:
                        continue
                    for a_, b_ in zip(l2, l2[1:]):
                        ab = b_ - a_
                        t_ = max(0.0, min(1.0, (p - a_).dot(ab) / max(ab.length_squared, 1e-9)))
                        if (a_ + ab * t_ - p).length < 0.06:
                            ok = True
                            break
                    if ok:
                        break
            if not ok:
                libres += 1
                details.setdefault("bouts_libres", []).append([n, [round(c, 2) for c in p]])
    print("VERIF %-34s traversées %4d   bouts libres %3d %s" % (etiquette, trav, libres, "" if trav + libres == 0 else details))
    return trav, libres, details


# =========================================================================================== balayage de chaque course
RESULTATS = {"etats": [], "limites": {}}


def tester(etiquette, E):
    appliquer(E)
    t, l, d = verifier(etiquette)
    au = audit_cordes.auditer()   # audit strict indépendant : chaque morceau de corde contre les voiles, chaque bout libre
    if au["total_traversees"] or au["total_flottent"]:
        d["audit_strict"] = {"traversees": au["traversees"][:4], "flottent": au["flottent"][:4]}
    t += au["total_traversees"]
    l += au["total_flottent"]
    RESULTATS["etats"].append({"etat": etiquette, "traversees": t, "bouts_libres": l, "details": d})
    return t + l


# Mantelets : sens d'ouverture (vers l'extérieur) trouvé en essayant les deux.
MANTELET_SEUL = None
for k in range(len(SABORDS)):
    for signe in (1.0, -1.0):
        SIGNE_MANTELET[k] = signe
        MANTELET_SEUL = k
        E = copie(ETAT_REPOS); E["mantelets"] = 60.0
        appliquer(E)
        _, _, det = verifier("mantelet %d sens %+d" % (k, signe))
        if not any(("mantelet_%d " % k) in cle + " " for cle in det if cle != "exemples"):
            break
MANTELET_SEUL = None
RESULTATS["etats"].clear()
tester("repos", ETAT_REPOS)
if "--repos-seulement" in args:
    sys.exit(0)


def etats_montres(lim):
    """Les états des rendus d'amplitude (ceux qu'on montre), avec les butées données."""
    L = []
    for nom_f, ang, bord_ in (("1a_voiles_babord_butee", "min", "babord"), ("1b_voiles_centre", 0, "babord"),
                              ("1c_voiles_autre_butee", "max", "babord"), ("1d_voiles_changees_de_bord", "minm", "tribord")):
        E = copie(ETAT_REPOS)
        for nom in MATS:
            l_ = lim["vergue_" + nom]
            E["vergue"][nom] = {"min": l_["min"], "max": l_["max"], "minm": -l_["min"]}.get(ang, 0.0) if isinstance(ang, str) else ang
            E["bord"][nom] = bord_
        L.append((nom_f, E))
    for nom_f, h, ris in (("2a_voiles_hissees", 1.0, 0), ("2b_voiles_a_mi_hauteur", 0.5, 0), ("2c_voiles_affalees", 0.0, 0), ("2d_deux_ris", 1.0, 2)):
        E = copie(ETAT_REPOS)
        for nom in MATS:
            E["hisse"][nom] = h; E["ris"][nom] = ris
        L.append((nom_f, E))
    for nom_f, a in (("3a_roue_babord", -540), ("3c_roue_tribord", 540)):
        E = copie(ETAT_REPOS); E["roue"] = a; L.append((nom_f, E))
    for nom_f, a in (("4b_ancre_mi_course", 360), ("4c_ancre_mouillee", 720)):
        E = copie(ETAT_REPOS); E["cabestan"] = a; L.append((nom_f, E))
    E = copie(ETAT_REPOS); E["canot"] = 1.0; E["porte"] = 95; E["mantelets"] = 60; L.append(("6a_canot_porte_mantelets", E))
    for v in (0.5, 1.0):
        E = copie(ETAT_REPOS); E["vent"] = v; L.append(("vent %.1f" % v, E))
    E = copie(ETAT_REPOS); E["faseye"] = 1.0; L.append(("faseye", E))
    return L


if "--audit" in args:   # audit strict (sans exception) des cordes dans chaque état montré, avec les butées déjà mesurées
    lim0 = json.load(open(os.path.join(os.path.dirname(__file__), "..", "..", "..", "jeux", "carte-dechiree", "blender",
                                       "navire_mesures.json"), encoding="utf-8"))["asset"]["limites"]
    rapport = {}
    for nom_f, E in [("repos", ETAT_REPOS)] + etats_montres(lim0):
        appliquer(E)
        r = audit_cordes.auditer()
        rapport[nom_f] = r
        print("AUDIT %-28s traversent %3d  flottent %3d  croisent %3d" % (nom_f, r["total_traversees"], r["total_flottent"], r["total_croisements"]))
    json.dump(rapport, open(args[args.index("--audit") + 1], "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    sys.exit(0)

if "--videos" in args:   # images des vidéos roue + safran, puis cabestan + ancre (deux caméras par image, assemblées hors Blender)
    dossier_v = args[args.index("--videos") + 1]
    rendu.eau(80.0)
    for (p_, e_) in [((0, -6, 2.2), 250), ((0, 1, 2.2), 250), ((0, 7, 2.2), 200), ((0, -9.5, PONT + 2.6), 250)]:
        ld = bpy.data.lights.new("lanterne", "POINT"); ld.energy = e_; ld.color = (1.0, 0.85, 0.65)
        lo = bpy.data.objects.new("lanterne", ld); lo.location = p_; sc.collection.objects.link(lo)
    sc.render.resolution_x, sc.render.resolution_y = 960, 600
    try:
        sc.eevee.taa_render_samples = 16
    except AttributeError:
        pass
    c_roue = rendu.camera("v_roue", (1.0, -3.0, PONT + 2.7), (-1.4, -5.3, PONT + 1.3), 30)
    c_safran = rendu.camera("v_safran", (-2.0, -15.5, -8.0), (0.0, -13.3, -1.0), 34)
    c_cab = rendu.camera("v_cabestan", (1.6, -0.2, PONT + 2.6), (CABESTAN[0], CABESTAN[1], PONT + 0.6), 30)
    c_ancre = rendu.camera("v_ancre", (-13.0, 17.0, 3.0), (-2.2, 10.0, -1.2), 34)
    N = 144
    for f in range(2 * N):
        E = copie(ETAT_REPOS)
        if f < N:
            E["roue"] = 540.0 * math.sin(2 * math.pi * f / N)
            paires_c = (("a", c_roue, True), ("b", c_safran, False))
        else:
            g = f - N
            E["cabestan"] = 720.0 * (0.5 - 0.5 * math.cos(math.pi * min(1.0, g / (N * 0.8))))
            paires_c = (("a", c_cab, True), ("b", c_ancre, False))
        appliquer(E)
        for (cote_i, cam_, eau_) in paires_c:
            sc.objects["Eau"].hide_render = not eau_
            sc.camera = cam_
            sc.render.filepath = os.path.join(dossier_v, "%s_%04d.png" % (cote_i, f))
            bpy.ops.render.render(write_still=True)
        with open(os.path.join(dossier_v, "etat_%04d.txt" % f), "w", encoding="utf-8") as fe:
            fe.write("roue %+.0f° · safran %+.0f°" % (E["roue"], E["roue"] / 540 * 35) if f < N else
                     "cabestan %.0f° · ancre descendue de %.1f m" % (E["cabestan"], E["cabestan"] / 720 * PROFONDEUR_ANCRE))
        print("IMAGE", f)
    sys.exit(0)
# Butées des vergues : balayage de 3° en 3°, de 0 vers chaque côté, arrêt au premier contact (marge de 3°).
for nom in MATS:
    lim = {}
    for sens in (-1, 1):
        ang, dernier_ok = 0.0, 0.0
        while abs(ang) < 90:
            ang += 3 * sens
            contact = False
            for h_ in (1.0, 0.5, 0.0):   # hissée, à mi-hauteur et amenée : la butée vaut pour les trois
                E = copie(ETAT_REPOS); E["vergue"][nom] = ang; E["hisse"][nom] = h_
                appliquer(E)
                if verifier("sonde %s %+.0f h%.1f" % (nom, ang, h_), focus={"voile_" + nom, "vergue_" + nom, "gui_" + nom})[0] > 0:
                    contact = True
                    break
            if contact:
                break
            dernier_ok = ang
        lim["min" if sens < 0 else "max"] = dernier_ok - 3 * sens if dernier_ok != 0 else 0.0
    RESULTATS["limites"]["vergue_" + nom] = lim
# Butées des focs : les deux focs passent ensemble d'un bord à l'autre (on les borde du même côté), autour de leurs
# drailles, jusqu'au premier contact de l'un ou de l'autre (toile, écoutes de l'autre foc, haubans).
for nf in (["ensemble"] if FOCS else []):
    lim = {}
    for sens in (-1, 1):
        ang, dernier_ok = 0.0, 0.0
        while abs(ang) < 75:
            ang += 3 * sens
            contact = False
            for h_ in (1.0, 0.5, 0.0):
                E = copie(ETAT_REPOS)
                for nf2 in FOCS:
                    E["focs"][nf2] = {"angle": ang, "hisse": h_}
                appliquer(E)
                au_f = audit_cordes.auditer()
                if au_f["total_traversees"]:
                    print("AUDIT sonde focs %+.0f h%.1f" % (ang, h_), au_f["traversees"][:3])
                if verifier("sonde focs %+.0f h%.1f" % (ang, h_), focus={"voile_foc_" + n2 for n2 in FOCS})[0] > 0 or                         au_f["total_traversees"] > 0:
                    contact = True
                    break
            if contact:
                break
            dernier_ok = ang
        lim["min" if sens < 0 else "max"] = dernier_ok - 3 * sens if dernier_ok != 0 else 0.0
    for nf2 in FOCS:
        RESULTATS["limites"]["foc_" + nf2] = dict(lim)
RESULTATS["etats"].clear()
tester("repos", ETAT_REPOS)
for nf in FOCS:
    lim = RESULTATS["limites"]["foc_" + nf]
    for ang in (lim["min"], 0.0, lim["max"]):
        for hisse in (1.0, 0.5, 0.0):
            E = copie(ETAT_REPOS)
            for nf2 in FOCS:   # l'autre foc bordé du même côté, hissé
                E["focs"][nf2]["angle"] = ang
            E["focs"][nf] = {"angle": ang, "hisse": hisse}
            tester("foc %s %+.0f° hissé %.0f %%" % (nf, ang, hisse * 100), E)
for nom in MATS:
    lim = RESULTATS["limites"]["vergue_" + nom]
    for ang in (lim["min"], lim["min"] / 2, 0.0, lim["max"]):
        for hisse in (1.0, 0.5, 0.0):
            E = copie(ETAT_REPOS); E["vergue"][nom] = ang; E["hisse"][nom] = hisse
            tester("%s vergue %+.0f° hissée %.0f %%" % (nom, ang, hisse * 100), E)
    for ris in (1, 2):
        E = copie(ETAT_REPOS); E["ris"][nom] = ris
        tester("%s ris %d" % (nom, ris), E)
    for vent, fas in ((1.0, 0.0), (0.0, 1.0)):
        E = copie(ETAT_REPOS); E["vent"] = vent; E["faseye"] = fas
        tester("%s vent %.0f faseye %.0f" % (nom, vent, fas), E)
    E = copie(ETAT_REPOS); E["bord"][nom] = "tribord"; E["vergue"][nom] = -lim["min"]
    tester("%s changé de bord, vergue %+.0f°" % (nom, -lim["min"]), E)
for ang in (-540, -270, 0, 270, 540):
    E = copie(ETAT_REPOS); E["roue"] = ang
    tester("roue %+d° (safran %+.0f°)" % (ang, max(-35, min(35, ang / 540 * 35))), E)
for ang in (0, 180, 360, 540, 720):
    E = copie(ETAT_REPOS); E["cabestan"] = ang
    tester("cabestan %d° (ancre -%.1f m)" % (ang, PROFONDEUR_ANCRE * ang / 720), E)
for f in (0.0, 0.25, 0.5, 0.75, 1.0):
    E = copie(ETAT_REPOS); E["canot"] = f
    tester("canot descendu %.0f %%" % (f * 100), E)
for a in (30, 60, 90):
    E = copie(ETAT_REPOS); E["porte"] = a
    tester("porte %d°" % a, E)
for a in (30, 60):
    E = copie(ETAT_REPOS); E["mantelets"] = a
    tester("mantelets %d°" % a, E)
for k in PANNEAUX:
    for e in ("troue", "repare"):
        E = copie(ETAT_REPOS); E["degats"][str(k)] = e
        tester("dégât %d %s" % (k, e), E)
# Mâts cassés : la partie haute bascule vers bâbord jusqu'à se poser (angle trouvé par balayage).
for nom in MATS:
    ang, ok = 0.0, 0.0
    while ang > -100:
        ang -= 5
        E = copie(ETAT_REPOS); E["casse"][nom] = ang
        appliquer(E)
        if verifier("sonde chute %s %.0f" % (nom, ang), focus={"mat_%s_haut" % nom, "mat_%s_poulies" % nom})[0] > 0:
            break
        ok = ang
    RESULTATS["limites"]["chute_" + nom] = ok
    RESULTATS["etats"] = [e for e in RESULTATS["etats"] if not e["etat"].startswith("sonde")]
    E = copie(ETAT_REPOS); E["casse"][nom] = ok
    tester("mât %s cassé (chute %.0f°)" % (nom, ok), E)
RESULTATS["total_traversees"] = sum(e["traversees"] for e in RESULTATS["etats"])
RESULTATS["total_bouts_libres"] = sum(e["bouts_libres"] for e in RESULTATS["etats"])
RESULTATS["nombre_etats"] = len(RESULTATS["etats"])
print("BALAYAGE %d états : %d traversées, %d bouts libres ; limites %s" % (RESULTATS["nombre_etats"], RESULTATS["total_traversees"],
      RESULTATS["total_bouts_libres"], RESULTATS["limites"]))

# =========================================================================================== rendus, export
RACINE_J = os.path.join(os.path.dirname(__file__), "..", "..", "..", "jeux", "carte-dechiree")
tri = {n: C.triangles(o) for n, o in objets.items()}
groupes = {
    "coque": tri["voilier_navire_coque"] + sum(v for n, v in tri.items() if n.startswith("degat_") and n.endswith("_intact")),
    "ponts": tri["voilier_navire_ponts"], "cabine_escaliers": tri["voilier_navire_cabine"],
    "greement": sum(v for n, v in tri.items() if n.startswith(("mat_", "vergue_", "gui_", "greement_fixe", "roue", "safran", "cabestan", "ancre", "porte", "mantelet"))),
    "cordages": sum(v for n, v in tri.items() if n.startswith(("haubans_", "cordages_fixes")) and not n.endswith("_largues")),
    "voiles": sum(v for n, v in tri.items() if n.startswith("voile_")), "figure": tri["voilier_navire_figure"], "canot": tri["canot"],
}
groupes["total"] = sum(groupes.values())
BUDGET_A = {"coque": 21000, "ponts": 9000, "cabine_escaliers": 5000, "greement": 9000, "cordages": 13000, "voiles": 6500,
            "figure": 3000, "canot": 1500, "total": 60000}
for k, v in groupes.items():
    print("TRIANGLES %-17s %6d / %d %s" % (k, v, BUDGET_A[k], "OK" if v <= BUDGET_A[k] else "DÉPASSE"))
mp = os.path.join(RACINE_J, "blender", "navire_mesures.json")
mesures = json.load(open(mp, encoding="utf-8"))
avant = os.path.join(RACINE_J, "blender", "traversees_avant.json")
mesures["asset"] = {"triangles": groupes, "budget": BUDGET_A, "limites": RESULTATS["limites"],
                    "nombre_etats": RESULTATS["nombre_etats"], "total_traversees": RESULTATS["total_traversees"],
                    "total_bouts_libres": RESULTATS["total_bouts_libres"],
                    "avant_correction_voiles_x_greement": json.load(open(avant, encoding="utf-8"))["voiles_x_greement"] if os.path.exists(avant) else None,
                    "etats": [{k: e[k] for k in ("etat", "traversees", "bouts_libres")} for e in RESULTATS["etats"]],
                    "pieces": sorted(n for n, c in PIECES.items()), "pivots": sorted(PIVOTS), "sockets": sorted(SOCKETS),
                    "cordes_dynamiques": [[n, s] for n, s in CORDES_DYN]}
json.dump(mesures, open(mp, "w", encoding="utf-8"), ensure_ascii=False, indent=2)

# Limites notées sur les pivots (exportées en « extras » glTF, lues par le jeu).
for nom in MATS:
    lim = RESULTATS["limites"]["vergue_" + nom]
    PIVOTS["vergue_" + nom]["rotation_min_deg"] = lim["min"]
    PIVOTS["vergue_" + nom]["rotation_max_deg"] = lim["max"]
    objets["vergue_" + nom]["hisse_course_m"] = SAIL[nom]["chute"]
    PIVOTS["mat_%s_haut" % nom]["chute_deg"] = RESULTATS["limites"]["chute_" + nom]
PIVOTS["roue"]["rotation_min_deg"], PIVOTS["roue"]["rotation_max_deg"] = -540.0, 540.0
PIVOTS["safran"]["rotation_min_deg"], PIVOTS["safran"]["rotation_max_deg"] = -35.0, 35.0
PIVOTS["cabestan"]["tours_pour_ancre"] = 2.0
PIVOTS["ancre"]["course_m"] = PROFONDEUR_ANCRE
PIVOTS["canot"]["course_m"] = zc - 0.35
PIVOTS["porte_cabine"]["rotation_max_deg"] = 90.0
for k in range(len(SABORDS)):
    PIVOTS["mantelet_%d" % k]["rotation_max_deg"] = 60.0 * SIGNE_MANTELET.get(k, 1.0)
for n, o in objets.items():   # état au repos (voiles à bâbord : haubans tribord raidis, bâbord largués), lu par le jeu
    if n.startswith("glene_foc_"):
        o["etat_initial"] = "cache"
    elif n.startswith("eclats_") or (n.startswith("degat_") and not n.endswith("_intact")):
        o["etat_initial"] = "cache"
    elif n.startswith("degat_"):
        o["etat_initial"] = "visible"
    elif n.endswith("_largues"):
        o["etat_initial"] = "cache" if GREEMENT == "corne" else ("visible" if "_babord_" in n else "cache")
    elif n.endswith("_raidis"):
        o["etat_initial"] = "visible" if (GREEMENT == "corne" or "_tribord_" in n) else "cache"
for n, s in CORDES_DYN:
    racine["corde_dyn_" + n] = ",".join(s)

# Export glTF : la hiérarchie sous « navire » (pièces, pivots, sockets), formes des voiles comprises.
appliquer(ETAT_REPOS)
for o in list(bpy.data.objects):
    if o.name.startswith("dyn_"):
        bpy.data.objects.remove(o, do_unlink=True)
for o in sc.objects:
    o.select_set(False)
pile = [racine]
while pile:
    o = pile.pop()
    o.select_set(True)
    pile += list(o.children)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(glb), export_format="GLB", use_selection=True, export_extras=True,
                          export_morph=True, export_animations=False)
print("EXPORT", glb)

# Rendus d'amplitude de mouvement (sans mannequins), puis rendus de repos avec la mise en scène habituelle.
amp = os.path.join(dossier, "amplitude")
os.makedirs(amp, exist_ok=True)
rendu.eau(80.0)
for (p, e) in [((0, -6, 2.2), 250), ((0, 1, 2.2), 250), ((0, 7, 2.2), 200), ((0, -9.5, PONT + 2.6), 250)]:
    ld = bpy.data.lights.new("lanterne", "POINT"); ld.energy = e; ld.color = (1.0, 0.85, 0.65)
    lo = bpy.data.objects.new("lanterne", ld); lo.location = p; sc.collection.objects.link(lo)
cams = {
    "dessus": rendu.camera("a_dessus", (0, 0.0, 80), (0, 0.0, 0), ortho=44),
    "trois_quarts": rendu.camera("a_34", (34, 42, 17), (0, 1.0, 8.0), 35),
    "poupe": rendu.camera("a_poupe", (-9.0, -26.0, 9.0), (0, -12.5, 3.5), 32),
    "roue": rendu.camera("a_roue", (-4.8, -1.6, 5.6), (-1.4, -5.4, 4.0), 34),
    "babord": rendu.camera("a_babord", (-34, -14, 15), (-4.0, 1.0, 5.0), 35),
    "flanc": rendu.camera("a_flanc", (9.5, 3.2, 1.3), (3.4, 1.5, 0.15), 35),
    "proue": rendu.camera("a_proue", (-12.0, 20.0, 6.0), (-2.5, 9.0, 2.0), 32),
    "pont": rendu.camera("a_pont", (2.5, -3.5, 6.0), (-1.5, 0.5, 3.0), 30),
}
cams["dessus"].rotation_euler = (0.0, 0.0, math.radians(90))
SEQUENCES = []


def vue(nom_fichier, cam, E, eau=True):
    appliquer(E)
    sc.objects["Eau"].hide_render = not eau
    sc.camera = cams[cam]
    sc.render.filepath = os.path.join(amp, nom_fichier + ".png")
    bpy.ops.render.render(write_still=True)
    SEQUENCES.append(nom_fichier)
    print("RENDU", sc.render.filepath)


lg = RESULTATS["limites"]["vergue_grand"]
for nom_f, ang, bord_ in (("1a_voiles_babord_butee", "min", "babord"), ("1b_voiles_centre", 0, "babord"),
                          ("1c_voiles_autre_butee", "max", "babord"), ("1d_voiles_changees_de_bord", "minm", "tribord")):
    E = copie(ETAT_REPOS)
    for nom in MATS:
        lim = RESULTATS["limites"]["vergue_" + nom]
        E["vergue"][nom] = {"min": lim["min"], "max": lim["max"], "minm": -lim["min"]}.get(ang, 0.0) if isinstance(ang, str) else ang
        E["bord"][nom] = bord_
    for nf in FOCS:   # les focs suivent : même bord que la voilure
        lf = RESULTATS["limites"]["foc_" + nf]
        E["focs"][nf]["angle"] = {"min": lf["min"], "max": lf["max"], "minm": -lf["min"]}.get(ang, 0.0) if isinstance(ang, str) else 0.0
    vue(nom_f, "dessus", E)
    vue(nom_f + "_34", "trois_quarts", E)
for nom_f, h, ris in (("2a_voiles_hissees", 1.0, 0), ("2b_voiles_a_mi_hauteur", 0.5, 0), ("2c_voiles_affalees", 0.0, 0), ("2d_deux_ris", 1.0, 2)):
    E = copie(ETAT_REPOS)
    for nom in MATS:
        E["hisse"][nom] = h; E["ris"][nom] = ris
    for nf in FOCS:
        E["focs"][nf]["hisse"] = h
    vue(nom_f, "trois_quarts", E)
for nom_f, a in (("3a_roue_babord", -540), ("3b_roue_droite", 0), ("3c_roue_tribord", 540)):
    E = copie(ETAT_REPOS); E["roue"] = a
    vue(nom_f + "_safran", "poupe", E, eau=False)
    vue(nom_f + "_roue", "roue", E)
for nom_f, a in (("4a_ancre_a_poste", 0), ("4b_ancre_mi_course", 360), ("4c_ancre_mouillee", 720)):
    E = copie(ETAT_REPOS); E["cabestan"] = a
    vue(nom_f, "proue", E, eau=False)
    vue(nom_f + "_cabestan", "pont", E)
E = copie(ETAT_REPOS); E["casse"]["grand"] = RESULTATS["limites"]["chute_grand"]
vue("5a_grand_mat_casse", "babord", E)
vue("5a_grand_mat_casse_34", "trois_quarts", E)
E = copie(ETAT_REPOS); E["degats"]["1"] = "troue"
vue("5b_coque_trouee", "flanc", E, eau=False)
E = copie(ETAT_REPOS); E["degats"]["1"] = "repare"
vue("5c_coque_reparee", "flanc", E, eau=False)
E = copie(ETAT_REPOS); E["canot"] = 1.0; E["porte"] = 90; E["mantelets"] = 60
vue("6a_canot_a_leau_porte_mantelets_ouverts", "poupe", E)
appliquer(ETAT_REPOS)
for o in list(bpy.data.objects):
    if o.name.startswith(("Eau", "lanterne")):
        bpy.data.objects.remove(o, do_unlink=True)
navire_rendu.mise_en_scene(mats)
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(blend), compress=True)
navire_rendu.rendre(dossier, "asset")
print("ASSET NAVIRE fini")
