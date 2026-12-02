# Formes finales en basse résolution du navire à 2 ponts (lougre breton à 3 mâts, figure de proue goéland), validé par
# Jacob le 2 déc. 2026. Argile + occlusion, pas encore de texture. Même pipeline que le petit voilier.
#   blender.exe --background --factory-startup --python outils/blender/voilier/navire_formes.py -- <dossier_rendus> <navire_formes.blend> <navire_formes.glb>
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
import navire_rendu  # noqa: E402
import rendu  # noqa: E402
from navire_plan import (BEAUPRE, CABESTAN, CABINE, DUNETTE, ENTREPONT, ESC, ESC_DUNETTE, MATS, PLAFOND_CABINE,  # noqa: E402
                         PONT, ROUE, TROU_ESC, K, largeur_cabine)

args = sys.argv[sys.argv.index("--") + 1:]
dossier, blend, glb = args[0], args[1], args[2]
rendu.scene_vide()
mats = rendu.materiaux_argile()
objets = {}
BUDGET = {"coque": 21000, "ponts": 9000, "cabine_escaliers": 5000, "greement": 9000, "voiles": 6000,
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
S_LONG = stations(40)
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


for cote in (1, -1):
    for i in range(N_VIR):
        if cote == 1 and i == REPAR[2]:
            a, b = REPAR[0], REPAR[1]
            virure(i, cote, [s for s in S_LONG if s < a] + [a])
            virure(i, cote, [a] + [s for s in S_LONG if a < s < b] + [b], "reparation", 0.006)
            virure(i, cote, [b] + [s for s in S_LONG if s > b])
        else:
            virure(i, cote, S_LONG)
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
# Sabords encadrés (jour et poste de gaffe de l'entrepont), avec leur mantelet entrouvert.
for y in (-9.0, -5.6, -2.2, 3.6, 7.0):
    s = K.s_de(y)
    for cote in (1, -1):
        c = decale(s, t_de_z(s, 1.3), 0.04, cote)
        n = normale(s, t_de_z(s, 1.3), cote)
        haut = Vector((0, 0, 1)).cross(Vector((0, 1, 0)))  # x
        for (dy, dz, ly, lz) in ((0, 0.42, 0.55, 0.06), (0, -0.42, 0.55, 0.06), (0.52, 0, 0.06, 0.42), (-0.52, 0, 0.06, 0.42)):
            co.boite_orientee(c + Vector((0, dy, dz)), n * 0.05, Vector((0, ly, 0)), Vector((0, 0, lz)), "bois")
        co.boite_orientee(c - n * 0.02, n * 0.015, Vector((0, 0.48, 0)), Vector((0, 0, 0.37)), "metal")   # l'ouverture, sombre
        haut_m = (n * 0.7 + Vector((0, 0, 0.7))).normalized()            # mantelet relevé à 45°, charnière en haut du sabord
        ep_m = (n * 0.7 - Vector((0, 0, 0.7))).normalized()
        co.boite_orientee(c + Vector((0, 0, 0.46)) + haut_m * 0.4, ep_m * 0.03, Vector((0, 0.5, 0)), haut_m * 0.4, "bois")
finir(co)

# =========================================================================================== ponts
pt = C.Maillage("voilier_navire_ponts")


def lattes(m, z, s0, s1, n_st, largeur, trous=(), usees=None, neuves=None, ep=0.08, marge=0.2):
    """Pont en lattes qui suivent la coque (fractions de la largeur) ; trous : rectangles (xa, xb, ya, yb) ;
    usees(x, y) / neuves(k, y) : matière de chaque morceau."""
    sts = [s0 + (s1 - s0) * k / n_st for k in range(n_st + 1)]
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
        ca.boite((xa_, yb - 0.02, z0 + za), (xb_, yb + 0.06, z0 + zb), "usure")   # encadrement + meneau
    ca.boite((a, yb - E / 2 - 0.01, z0 + 1.1), (b, yb - E / 2 + 0.01, z0 + 2.0), "metal")   # vitre sombre
for (xa_, xb_, za, zb) in ((-1.0, 1.0, 2.6, 2.75), (-1.0, -0.85, 0, 2.75), (0.85, 1.0, 0, 2.75)):
    ca.boite((xa_, yb - 0.02, z0 + za), (xb_, yb + 0.08, z0 + zb), "bois")   # encadrement de la porte
# Côtés et fond : murs épais (doublant le pavois), deux fenêtres de poupe au fond.
for sx in (-1, 1):
    ca.boite((min(sx * w_av, sx * (w_av - E)), ya, z0), (max(sx * w_av, sx * (w_av - E)), yb, z0 + H), "bois")
for (a, b) in ((-2.0, -0.6), (0.6, 2.0)):
    ca.boite((a, ya, z0 + 1.0), (b, ya + 0.06, z0 + 2.0), "metal")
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

# =========================================================================================== manœuvre, gréement
gr = C.Maillage("voilier_navire_greement")
# Barre à roue : fût, tambour, roue à 8 rayons et poignées polies.
r0 = Vector((ROUE[0], ROUE[1], PONT))
gr.boite(r0 + Vector((-0.25, -0.3, 0)), r0 + Vector((0.25, 0.3, 1.05)), "bois")
centre = r0 + Vector((0, 0.38, 1.35))
gr.tube([centre - Vector((0, 0.12, 0)), centre + Vector((0, 0.12, 0))], 0.14, 10, "bois")
pts = [centre + 0.72 * Vector((math.cos(a * math.tau / 20), 0, math.sin(a * math.tau / 20))) for a in range(21)]
gr.tube(pts, 0.045, 6, "bois", fermer=False)
for k in range(8):
    d = Vector((math.cos(k * math.tau / 8), 0, math.sin(k * math.tau / 8)))
    gr.tube([centre + d * 0.14, centre + d * 0.72], 0.025, 5, "bois")
    gr.tube([centre + d * 0.74, centre + d * 0.98], [0.035, 0.03], 6, "usure")
# Cabestan : tambour à flasques, 6 barres (2 en place).
c0 = Vector((CABESTAN[0], CABESTAN[1], PONT))
gr.tube([c0, c0 + Vector((0, 0, 0.15)), c0 + Vector((0, 0, 0.75)), c0 + Vector((0, 0, 0.95))], [0.6, 0.38, 0.42, 0.55], 12, "bois")
for k in range(2):
    d = Vector((math.cos(k * math.pi), math.sin(k * math.pi), 0))
    gr.tube([c0 + Vector((0, 0, 0.85)) + d * 0.5, c0 + Vector((0, 0, 0.85)) + d * 1.9], [0.06, 0.05], 6, "usure")
# Guindeau (l'ancre, un seul poste) et bittes ; beaupré.
gr.tube([Vector((-1.0, 10.9, PONT + 0.55)), Vector((1.0, 10.9, PONT + 0.55))], 0.3, 10, "bois")
for sx in (-1.15, 1.15):
    gr.boite((sx - 0.12, 10.6, PONT), (sx + 0.12, 11.2, PONT + 0.9), "bois")
tete_beaupre = Vector((0, K.y_avant + BEAUPRE, PONT + 2.4))
gr.tube([Vector((0, K.y_avant - 2.2, PONT + 0.8)), Vector((0, K.y_avant, PONT + 1.3)), tete_beaupre], [0.34, 0.3, 0.16], 10, "bois")
gr.tube([tete_beaupre + Vector((0, -0.3, 0)), K.point(0.993, 0.35, 1) * Vector((0, 1, 1))], 0.03, 4, "cordage", lisse=False)   # sous-barbe


def poulie(m, p, axe=Vector((1, 0, 0))):
    m.boite_orientee(p, axe.normalized() * 0.07, Vector((0, 0.1, 0)), Vector((0, 0, 0.16)), "bois")


voiles_coins = {}
for nom, (y, hm) in MATS.items():
    z0 = DUNETTE if nom == "tapecul" else PONT
    pied = Vector((0, y, z0))
    d = Vector((0, -math.sin(math.radians(4)), math.cos(math.radians(4))))
    haut = pied + d * hm
    r_bas = 0.36 if nom != "tapecul" else 0.26
    if nom != "tapecul":   # le pied du mât descend dans l'entrepont, jusqu'à son emplanture
        gr.tube([Vector((0, y, ENTREPONT)), pied], r_bas + 0.02, 12, "bois")
    gr.tube([pied + d * h for h in (0, hm * 0.3, hm * 0.6, hm * 0.85, hm)], [r_bas, r_bas * 0.93, r_bas * 0.8, r_bas * 0.65, r_bas * 0.55], 12, "bois")
    gr.tube([pied, pied + Vector((0, 0, 0.18))], r_bas + 0.25, 12, "bois")       # étambrai
    gr.tube([haut, haut + Vector((0, 0, 0.25))], r_bas * 0.7, 10, "bois")        # pomme
    for f in (0.55, 0.78):                                                       # cercles de fer
        gr.tube([pied + d * hm * f, pied + d * (hm * f + 0.12)], r_bas * 0.78, 12, "metal")
    poulie(gr, haut - d * 0.6 + Vector((0, 0.35, 0)))
    # Haubans (3 par bord, 2 au tapecul) sur caps de mouton et cadènes, enfléchures pour grimper.
    n_h = 2 if nom == "tapecul" else 3
    for cote in (1, -1):
        bas_list, haut_list = [], []
        for k in range(n_h):
            yc = y - 0.3 - k * 1.05   # haubans écartés en bas, réunis en haut : le filet des enfléchures est triangulaire
            s = K.s_de(yc)
            pl = K.point(s, 1.0, cote) + Vector((cote * 0.12, 0, 0))
            if nom == "tapecul":
                pl = Vector((cote * (w_av + 0.1), yc, DUNETTE + 0.3))
            capb = pl + Vector((0, 0, 0.25))
            h_top = pied + d * hm * 0.82 + Vector((cote * r_bas, 0, 0))
            dd = (h_top - capb).normalized()
            caph = capb + dd * 0.45
            gr.tube([pl - Vector((0, 0, 0.6)), pl], 0.035, 4, "metal", lisse=False)     # cadène
            gr.tube([capb, capb + dd * 0.07], 0.11, 8, "bois")
            gr.tube([caph, caph + dd * 0.07], 0.11, 8, "bois")
            gr.tube([capb + dd * 0.07, caph], 0.025, 4, "cordage", lisse=False)          # ridoir
            gr.tube([caph + dd * 0.07, h_top], 0.03, 4, "cordage", lisse=False)
            bas_list.append(caph + dd * 0.07)
            haut_list.append(h_top)
        z_debut = bas_list[0].z + 0.4
        z_fin = haut_list[0].z - 2.0
        zz = z_debut
        while zz < z_fin:   # enfléchures tous les 0,38 m
            for k in range(n_h - 1):
                pa = bas_list[k].lerp(haut_list[k], (zz - bas_list[k].z) / (haut_list[k].z - bas_list[k].z))
                pb = bas_list[k + 1].lerp(haut_list[k + 1], (zz - bas_list[k + 1].z) / (haut_list[k + 1].z - bas_list[k + 1].z))
                # Enfléchure : une corde nouée sur chaque hauban, qui fléchit un peu entre les deux (filet qui suit
                # les haubans, de plus en plus étroit vers le haut).
                l_ = (pa - pb).length
                q1 = pa.lerp(pb, 0.33) - Vector((0, 0, 0.05 + 0.06 * l_))
                q2 = pa.lerp(pb, 0.67) - Vector((0, 0, 0.05 + 0.06 * l_))
                gr.tube([pa, q1, q2, pb], 0.013, 3, "cordage", fermer=False, lisse=False)
            zz += 0.38
    # Vergue de la voile au tiers et ses points.
    params = {"misaine": (16.5, 8.5, 8.0, 3.0), "grand": (18.5, 10.0, 9.5, 3.0), "tapecul": (10.0, 6.0, 5.0, 2.8)}[nom]
    vh, vl, bo, hb = params
    point_drisse = pied + d * vh
    v_av = point_drisse + Vector((0.25, 0.3 * vl, -0.4))
    v_ar = point_drisse + Vector((0.25, -0.7 * vl, 1.8))
    gr.tube([v_av + Vector((0, 0.3, -0.1)), (v_av + v_ar) / 2, v_ar + Vector((0, -0.3, 0.1))], [0.08, 0.13, 0.07], 8, "bois")
    poulie(gr, point_drisse + Vector((0.25, 0, 0.3)))
    gr.tube([haut - d * 0.6 + Vector((0, 0.35, 0)), point_drisse + Vector((0.25, 0, 0.3))], 0.025, 4, "cordage", lisse=False)   # drisse
    base = pied + d * hb
    amure = base + Vector((0.25, 0.25 * bo, 0))
    ecoute = base + Vector((0.25, -0.75 * bo, 0))
    voiles_coins[nom] = (amure, ecoute, v_av, v_ar)
    # Écoute ramenée vers un taquet du pavois bâbord, à portée de la barre (pour le grand et la misaine).
    if nom != "tapecul":
        taquet = Vector((-K.largeur_a(K.s_de(ROUE[1] + 3.0 + (1.5 if nom == "grand" else 3.0)), PONT) + 0.3, ROUE[1] + 3.0 + (1.5 if nom == "grand" else 3.0), PONT + 0.7))
        gr.boite(taquet - Vector((0.08, 0.25, 0.05)), taquet + Vector((0.08, 0.25, 0.05)), "metal")
        poulie(gr, ecoute + Vector((0, 0, -0.2)))
        gr.tube([ecoute + Vector((0, 0, -0.2)), Vector((ecoute.x, ecoute.y, PONT + 0.4)), taquet], 0.022, 4, "cordage", lisse=False)
finir(gr)

# =========================================================================================== voiles au tiers
vo = C.Maillage("voilier_navire_voiles")
for nom, (amure, ecoute, v_av, v_ar) in voiles_coins.items():
    normale_v = (ecoute - amure).cross(v_av - amure).normalized()
    if normale_v.x < 0:
        normale_v = -normale_v
    coutures = [k / 8 for k in range(1, 8)]
    us = sorted(set([0.0, 0.03, 0.97, 1.0, 0.42, 0.55] + [round(c + e, 4) for c in coutures for e in (-0.01, 0.0, 0.01)]))
    vs = sorted(set([0.0, 0.04, 0.12, 0.24, 0.96, 1.0, 0.5, 0.62] + [round(k / 6, 4) for k in range(1, 6)]))
    patch = (nom == "grand")

    def vp(u, v, face):
        bas = amure.lerp(ecoute, u)
        haut = v_av.lerp(v_ar, u)
        p = bas.lerp(haut, v)
        corde = (ecoute - amure).length * (1 - v) + (v_ar - v_av).length * v
        g = (u ** 0.6) * (1 - u) / 0.3274
        creux = 0.075 * corde * g * (0.7 + 0.3 * math.sin(math.pi * v))
        creux += 0.03 * math.sin(math.pi * ((u * 8) % 1.0)) * (1 - abs(2 * v - 1) ** 3) * (0.3 + 0.7 * g)
        ep = 0.012
        if u < 0.03 or u > 0.97 or v < 0.04 or v > 0.96:
            ep += 0.015
        if any(abs(u - c) < 1e-6 for c in coutures):
            ep += 0.02
        if abs(v - 0.12) < 1e-6 or abs(v - 0.24) < 1e-6:
            ep += 0.025   # bandes de ris
        if patch and 0.42 <= u <= 0.55 and 0.5 <= v <= 0.62:
            ep += 0.012
        return p + normale_v * (creux + face * ep)

    A = [[vp(u, v, 1) for u in us] for v in vs]
    B = [[vp(u, v, -1) for u in us] for v in vs]
    iu = (us.index(0.42), us.index(0.55)); iv = (vs.index(0.5), vs.index(0.62))
    for (P, inv) in ((A, False), (B, True)):
        for i in range(len(vs) - 1):
            for j in range(len(us) - 1):
                q = [P[i][j], P[i][j + 1], P[i + 1][j + 1], P[i + 1][j]]
                m = "reparation" if patch and iv[0] <= i < iv[1] and iu[0] <= j < iu[1] else "toile"
                vo.poly(list(reversed(q)) if inv else q, m)
    bord = [(i, 0) for i in range(len(vs))] + [(len(vs) - 1, j) for j in range(1, len(us))] + \
           [(i, len(us) - 1) for i in range(len(vs) - 2, -1, -1)] + [(0, j) for j in range(len(us) - 2, 0, -1)]
    for k in range(len(bord)):
        a, b = bord[k], bord[(k + 1) % len(bord)]
        vo.poly([A[a[0]][a[1]], B[a[0]][a[1]], B[b[0]][b[1]], A[b[0]][b[1]]], "toile")
    for vr in (0.12, 0.24):   # garcettes de ris, de part et d'autre
        for k in range(1, 12):
            u = k / 12
            p = vp(u, vr, 0)
            for face in (1, -1):
                vo.tube([p + normale_v * face * 0.03, p + normale_v * face * 0.06 + Vector((0, 0, -0.35))], 0.012, 3, "cordage", fermer=False, lisse=False)
finir(vo)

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

# =========================================================================================== canot sur ses bossoirs
cn = C.Maillage("voilier_navire_canot")
yc0 = ya - 2.0
zc = DUNETTE - 0.7
for cote in (1, -1):
    for k in range(3):   # 3 virures par bord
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
for x in (-1.0, 0.0, 1.0):   # bancs de nage
    cn.boite((x - 0.12, yc0 - 0.7, zc - 0.2), (x + 0.12, yc0 + 0.7, zc - 0.14), "usure")
for sx in (-1, 1):   # avirons rangés, bossoirs et palans
    cn.tube([Vector((-1.8, yc0 + sx * 0.4, zc - 0.1)), Vector((1.8, yc0 + sx * 0.4, zc - 0.1))], 0.035, 5, "bois")
    cn.tube([Vector((sx * 1.6, ya + 0.3, DUNETTE + 0.4)), Vector((sx * 1.6, ya - 1.2, DUNETTE + 1.7)), Vector((sx * 1.6, ya - 2.0, DUNETTE + 1.3))], 0.08, 6, "metal", fermer=False)
    cn.tube([Vector((sx * 1.6, ya - 2.0, DUNETTE + 1.3)), Vector((sx * 1.6, yc0, zc + 0.05))], 0.02, 4, "cordage", lisse=False)
finir(cn)

# =========================================================================================== bilan, export, rendus
tri = {n: C.triangles(o) for n, o in objets.items()}
groupes = {"coque": tri["voilier_navire_coque"], "ponts": tri["voilier_navire_ponts"], "cabine_escaliers": tri["voilier_navire_cabine"],
           "greement": tri["voilier_navire_greement"], "voiles": tri["voilier_navire_voiles"], "figure": tri["voilier_navire_figure"],
           "canot": tri["voilier_navire_canot"]}
groupes["total"] = sum(tri.values())
for k, v in groupes.items():
    print("TRIANGLES %-17s %6d / %d %s" % (k, v, BUDGET[k], "OK" if v <= BUDGET[k] else "DÉPASSE"))
import json  # noqa: E402
RACINE = os.path.join(os.path.dirname(__file__), "..", "..", "..", "jeux", "carte-dechiree")
mp = os.path.join(RACINE, "blender", "navire_mesures.json")
mesures = json.load(open(mp, encoding="utf-8"))
mesures["formes_triangles"] = groupes
mesures["formes_budget"] = BUDGET
json.dump(mesures, open(mp, "w", encoding="utf-8"), ensure_ascii=False, indent=2)

for o in bpy.context.scene.objects:
    o.select_set(o.name in objets)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(glb), export_format="GLB", use_selection=True)
navire_rendu.mise_en_scene(mats)
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(blend), compress=True)
navire_rendu.rendre(dossier, "formes")
print("FORMES NAVIRE fini")
