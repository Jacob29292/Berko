# Étape 2 — formes finales en basse résolution du Penn-Ar-Bed (pas encore de texture : argile + occlusion).
# Coque en vrai bordé à clin (lattes qui suivent la courbe), membrures et plat-bord, pont en lattes, cockpit, mât un
# peu de travers avec haubans et caps de mouton, voile à corne avec du creux, des coutures, des ourlets et un
# rapiéçage ; une planche de bordé remplacée près de la flottaison, l'usure là où l'on marche et où les cordes frottent.
#   blender.exe --background --factory-startup --python outils/blender/voilier/voilier_formes.py -- <dossier_rendus> [<fichier.blend>] [<fichier.glb>]
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import coque as C  # noqa: E402
import mesures  # noqa: E402
import rendu  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
dossier = args[0] if args else "rendus"
blend = args[1] if len(args) > 1 else None
glb = args[2] if len(args) > 2 else None

rendu.scene_vide()
mats = rendu.materiaux_argile()
objets = {}


def finir(m):
    objets[m.nom] = m.objet(materiaux=mats)
    return objets[m.nom]


def stations(n, s0=0.0, s1=0.99, serre=1.35):
    """Couples plus serrés vers l'étrave (là où la coque se courbe le plus)."""
    return [s0 + (s1 - s0) * (1.0 - (1.0 - k / n) ** serre) for k in range(n + 1)]


def decaler(s, t, d, cote):
    """Point de la coque décalé de d le long de la normale extérieure du couple."""
    nx, nz = C.normale_section(s, t)
    p = C.point(s, t, cote)
    return p + Vector((cote * nx * d, 0.0, nz * d))


# ---------------------------------------------------------------------------------------------- coque : bordé à clin
N_VIRURES = 13   # recalculé pour la coque agrandie : des planches de largeur réelle (~0,2 m), pas des planches étirées
T0 = 0.03
RECOUV = 0.025     # le bord bas de chaque virure déborde de la précédente (le « clin »)
EP = 0.024         # épaisseur des planches
coque = C.Maillage("voilier_coque")
ts = [T0 + (1.0 - T0) * k / N_VIRURES for k in range(N_VIRURES + 1)]
S_REPAR = (C.s_de(0.6), C.s_de(2.4))   # la planche remplacée : virure 5, tribord, de y = 0,6 à 2,4 (près de la flottaison)
REPAR_VIRURE = 5


def virure(i, cote, liste_s, materiau="bois", saillie=0.0):
    ta, tb = ts[i], ts[i + 1]
    tl = max(0.0, ta - 0.22 * (tb - ta)) if i > 0 else ta
    secs = []
    for s in liste_s:
        lap = RECOUV if i > 0 else 0.0
        secs.append([decaler(s, tl, lap + saillie, cote), decaler(s, tb, saillie, cote),
                     decaler(s, tb, saillie - EP, cote), decaler(s, tl, lap + saillie - EP, cote)])
    if cote < 0:
        secs = [list(reversed(q)) for q in secs]
    coque.loft(secs, materiau)


S_LONG = stations(34)
for cote in (1, -1):
    for i in range(N_VIRURES):
        if cote == 1 and i == REPAR_VIRURE:
            a, b = S_REPAR
            avant = [s for s in S_LONG if s < a] + [a]
            milieu = [a] + [s for s in S_LONG if a < s < b] + [b]
            apres = [b] + [s for s in S_LONG if s > b]
            virure(i, cote, avant)
            virure(i, cote, milieu, "reparation", saillie=0.005)
            virure(i, cote, apres)
        else:
            virure(i, cote, S_LONG)
# Les clous de la réparation : une rangée à chaque about (bout de planche).
for s in S_REPAR:
    for k in range(4):
        t = ts[REPAR_VIRURE] + (ts[REPAR_VIRURE + 1] - ts[REPAR_VIRURE]) * (0.15 + 0.7 * k / 3)
        p = decaler(s, t, 0.008, 1)
        coque.boite(p - Vector((0.004, 0.012, 0.012)), p + Vector((0.012, 0.012, 0.012)), "metal")

# Étrave (pièce de bois qui ferme l'avant) et quille.
etrave = []
for k in range(9):
    t = k / 8
    p = C.point(0.992, t, 1)
    p.x = 0.0
    etrave.append([p + Vector((-0.055, -0.08, 0)), p + Vector((0.055, -0.08, 0)), p + Vector((0.04, 0.05, 0)), p + Vector((-0.04, 0.05, 0))])
coque.loft(etrave, "bois")
quille = []
for k in range(15):
    s = 0.1 + 0.76 * k / 14
    zb = C.quille_bas(s) or C.fond(s)
    y = C.y_coque(s, 0.0)
    zh = C.fond(s) + 0.07
    quille.append([Vector((-0.1, y, zh)), Vector((0.1, y, zh)), Vector((0.065, y, zb)), Vector((-0.065, y, zb))])
coque.loft(quille, "bois")

# Tableau arrière : 4 planches horizontales qui suivent la forme du couple, un peu inclinées avec la coque.
for k in range(4):
    t_a, t_b = 0.08 + 0.92 * k / 4, 0.08 + 0.92 * (k + 1) / 4 - 0.006
    bord = [C.point(0.0, t_a + (t_b - t_a) * j / 3, 1) for j in range(4)]
    contour = bord + [Vector((-p.x, p.y, p.z)) for p in reversed(bord)]
    dos = [p + Vector((0, 0.05, 0)) for p in contour]
    secs = [[p for p in contour], [p for p in dos]]
    # Prisme : face arrière, face avant, côtés.
    coque.poly(list(reversed(contour)), "bois")
    coque.poly(dos, "bois")
    n = len(contour)
    for j in range(n):
        q = [contour[j], contour[(j + 1) % n], dos[(j + 1) % n], dos[j]]
        coque.poly(q, "bois")

# Plat-bord (le bord supérieur, où l'on pose la main) : usé près des cadènes et aux hanches (les écoutes frottent).
def plat_bord(cote, s_liste, materiau):
    secs = []
    for s in s_liste:
        p = C.point(s, 1.0, cote)
        nx, nz = C.normale_section(s, 1.0)
        dedans = Vector((-cote * nx, 0, -nz)).normalized()
        dedans.z = 0.0
        dedans = dedans.normalized() if dedans.length > 1e-6 else Vector((-cote, 0, 0))
        c = p + dedans * 0.025
        w = dedans * 0.055
        secs.append([c - w + Vector((0, 0, 0.0)), c + w + Vector((0, 0, 0.0)), c + w + Vector((0, 0, 0.05)), c - w + Vector((0, 0, 0.055))])
    if cote < 0:
        secs = [list(reversed(q)) for q in secs]
    coque.loft(secs, materiau)


S_PB = stations(38, 0.0, 0.975)
zones = [(0.0, C.s_de(-3.7), "usure"), (C.s_de(-3.7), C.s_de(C.MAT_Y - 0.9), "bois"),
         (C.s_de(C.MAT_Y - 0.7), C.s_de(C.MAT_Y + 0.1), "usure"), (C.s_de(C.MAT_Y + 0.1), 0.975, "bois")]
for cote in (1, -1):
    for (a, b, m) in zones:
        plat_bord(cote, [a] + [s for s in S_PB if a < s < b] + [b], m)

# Membrures (jambettes) visibles à l'intérieur du pavois, du pont au plat-bord, tous les ~0,5 m.
for s in [0.05 + k * 0.55 / C.LONGUEUR for k in range(int(0.88 * C.LONGUEUR / 0.55))]:   # une membrure tous les 0,55 m (réel)
    td = C.t_a_hauteur(s, C.pont_z(s))
    for cote in (1, -1):
        p0, p1 = decaler(s, td, -EP - 0.03, cote), decaler(s, 1.0, -EP - 0.03, cote)
        c = (p0 + p1) / 2
        ax = Vector((cote * 0.03, 0, 0))
        coque.boite_orientee(c, ax, Vector((0, 0.035, 0)), (p1 - p0) / 2, "bois")
finir(coque)

# ---------------------------------------------------------------------------------------------- pont en lattes
pont = C.Maillage("voilier_pont")
y0c, y1c, dxc = C.COCKPIT
s_ck0, s_ck1 = C.s_de(y0c), C.s_de(y1c)
S_PONT = stations(34, 0.015, 0.97)


def deck_pt(s, x_abs, dz=0.0):
    w = C.largeur_pont(s)
    f = 0.0 if w < 1e-4 else x_abs / w
    td = C.t_a_hauteur(s, C.pont_z(s))
    return Vector((x_abs, C.y_coque(s, td), C.pont_z(s) + 0.035 * (1 - f * f) + dz))


def latte(s_liste, xa_f, xb_f, materiau, mode_cote=None):
    """Une latte de pont entre deux fractions de la largeur (ou, le long du cockpit, entre l'hiloire et le bord)."""
    secs = []
    for s in s_liste:
        w = C.largeur_pont(s)
        if mode_cote is None:
            xa, xb = xa_f * w + 0.004, xb_f * w - 0.004
        else:
            lo, hi = dxc + 0.04, w
            xa, xb = lo + (hi - lo) * xa_f + 0.004, lo + (hi - lo) * xb_f - 0.004
            if mode_cote < 0:
                xa, xb = -xb, -xa
        secs.append([deck_pt(s, xa, -0.04), deck_pt(s, xb, -0.04), deck_pt(s, xb), deck_pt(s, xa)])
    pont.loft(secs, materiau)


N_LATTES = 13   # lattes de ~0,22 m (largeur réelle)
avant_ck = [s for s in S_PONT if s >= s_ck1]
avant_ck = [s_ck1] + [s for s in avant_ck if s > s_ck1]
arriere_ck = [s for s in S_PONT if s <= s_ck0] + [s_ck0]
long_ck = [s_ck0] + [s for s in S_PONT if s_ck0 < s < s_ck1] + [s_ck1]
s_mat_av = C.s_de(C.MAT_Y + 0.6)
s_rep_a, s_rep_b = C.s_de(1.8), C.s_de(2.9)
for k in range(N_LATTES):
    fa, fb = -1 + 2 * k / N_LATTES, -1 + 2 * (k + 1) / N_LATTES
    centre = abs((fa + fb) / 2) < 0.4
    # Devant le cockpit : on marche au milieu jusqu'au mât (lattes centrales usées) ; une latte remplacée à l'avant.
    morceaux = [(s_ck1, s_mat_av, "usure" if centre else "bois"), (s_mat_av, 0.97, "bois")]
    if k == 9:
        morceaux = [(s_ck1, s_mat_av, "bois"), (s_mat_av, s_rep_a, "bois"), (s_rep_a, s_rep_b, "reparation"), (s_rep_b, 0.97, "bois")]
    for (a, b, m) in morceaux:
        latte([a] + [s for s in avant_ck if a < s < b] + [b], fa, fb, m)
    latte(arriere_ck, fa, fb, "bois")
for cote in (1, -1):
    for k in range(3):
        # Les passavants le long du cockpit : la latte intérieure (où l'on pose le pied) est usée.
        latte(long_ck, k / 3, (k + 1) / 3, "usure" if k == 0 else "bois", mode_cote=cote)
finir(pont)

# ---------------------------------------------------------------------------------------------- cockpit
ck = C.Maillage("voilier_cockpit")
zp = C.pont_z(C.s_de(y1c)) + 0.02
zp_ar = C.pont_z(C.s_de(y0c)) + 0.02
for k in range(8):   # caillebotis du plancher (usé)
    xa = -dxc + 0.02 + k * (2 * dxc - 0.04) / 8
    ck.boite((xa + 0.012, y0c + 0.02, C.SOLE_Z - 0.035), (xa + (2 * dxc - 0.04) / 8 - 0.012, y1c - 0.02, C.SOLE_Z), "usure")
for cote in (1, -1):   # parois, bancs, hiloire
    x_mur = cote * dxc
    ck.boite((min(x_mur, x_mur + cote * 0.035), y0c, C.SOLE_Z - 0.04), (max(x_mur, x_mur + cote * 0.035), y1c, zp), "bois")
    for j in range(4):   # lattes du banc (0,46 m de profondeur)
        xa, xb = cote * (dxc - 0.02 - j * 0.115), cote * (dxc - 0.02 - j * 0.115 - 0.1)
        ck.boite((min(xa, xb), y0c + 0.08, C.SOLE_Z + 0.39), (max(xa, xb), y1c - 0.25, C.SOLE_Z + 0.43), "usure" if j > 0 else "bois")
    xf = cote * (dxc - 0.47)
    ck.boite((min(xf, xf + cote * 0.03), y0c + 0.08, C.SOLE_Z), (max(xf, xf + cote * 0.03), y1c - 0.25, C.SOLE_Z + 0.39), "bois")
    for yb in (y0c + 0.15, y1c - 0.35):   # pieds du banc
        ck.boite((min(cote * dxc, xf), yb - 0.03, C.SOLE_Z), (max(cote * dxc, xf), yb + 0.03, C.SOLE_Z + 0.39), "bois")
    xh = cote * (dxc + 0.02)
    ck.boite((min(xh, xh + cote * 0.04), y0c - 0.04, zp - 0.02), (max(xh, xh + cote * 0.04), y1c + 0.04, zp + 0.2), "bois")
for (yy, zz) in ((y1c, zp), (y0c, zp_ar)):
    ck.boite((-dxc - 0.06, yy - 0.02, C.SOLE_Z - 0.04), (dxc + 0.06, yy + 0.02, zz), "bois")
    ck.boite((-dxc - 0.06, yy - 0.02, zz - 0.02), (dxc + 0.06, yy + 0.02, zz + 0.2), "bois")
finir(ck)

# ---------------------------------------------------------------------------------------------- gréement
gr = C.Maillage("voilier_greement")
s_mat = C.s_de(C.MAT_Y)
pied = Vector((0.0, C.MAT_Y, C.pont_z(s_mat) + 0.035))
d_mat = Vector((-math.sin(math.radians(1.2)), -math.sin(math.radians(3.0)), 1.0)).normalized()   # un peu de travers


def sur_mat(h):
    return pied + d_mat * h


# Mât effilé, collier d'étambrai au pont, pomme en tête, girouette.
H = C.MAT_HAUT
hs = [H * f for f in (0.0, 0.13, 0.33, 0.53, 0.73, 0.88, 1.0)]
gr.tube([sur_mat(h) for h in hs], [0.11 - 0.04 * h / H for h in hs], 12, "bois")
gr.tube([sur_mat(-0.02), sur_mat(0.1)], 0.16, 12, "bois")
gr.tube([sur_mat(H), sur_mat(H + 0.1)], 0.09, 10, "bois")
gr.boite_orientee(sur_mat(H + 0.32), Vector((0.006, 0, 0)), Vector((0, 0.2, 0)), Vector((0, 0, 0.07)), "toile")
gr.tube([sur_mat(H + 0.1), sur_mat(H + 0.4)], 0.008, 4, "metal")
# Bôme (écartée de 12° vers tribord : le vent vient de bâbord) et corne (vrillée à 18°).
d_bome = Vector((math.sin(math.radians(12)), -math.cos(math.radians(12)), 0.035)).normalized()
col = sur_mat(C.BOME_Z) + d_bome * 0.1
bout_bome = col + d_bome * C.BOME_L
gr.tube([col, col.lerp(bout_bome, 0.6), bout_bome], [0.062, 0.068, 0.055], 8, "bois")
a_c = math.radians(C.CORNE_ANGLE)
d_corne = Vector((math.cos(a_c) * math.sin(math.radians(18)), -math.cos(a_c) * math.cos(math.radians(18)), math.sin(a_c))).normalized()
machoires = sur_mat(C.BOME_Z + C.GUINDANT) + d_corne * 0.1
pic = machoires + d_corne * C.CORNE_L
gr.tube([machoires, pic], [0.055, 0.042], 8, "bois")
for sx in (-1, 1):   # mâchoires de la corne, de part et d'autre du mât
    c = sur_mat(C.BOME_Z + C.GUINDANT) + Vector((sx * 0.1, 0.02, 0))
    gr.boite_orientee(c, Vector((0.015, 0, 0)), d_corne.cross(Vector((1, 0, 0))).normalized() * 0.04, d_corne * 0.13, "bois")
# Bout-dehors et bittes.
s_ap = C.s_de(2.7)
talon = Vector((0, 2.7, C.pont_z(s_ap) + 0.1))
tete = Vector((0, C.Y_AVANT + 2.5, C.livet(1.0) + 0.15))
gr.tube([talon, Vector((0, C.Y_AVANT, C.livet(1.0) + 0.04)), tete], [0.08, 0.075, 0.05], 8, "bois")
for sx in (-1, 1):
    gr.boite((sx * 0.12 - 0.05, 3.1, C.pont_z(C.s_de(3.1)) - 0.02), (sx * 0.12 + 0.05, 3.2, C.pont_z(C.s_de(3.1)) + 0.45), "bois")
# Haubans (2 par bord) avec caps de mouton, sur cadènes ; étai ; drisses ; écoute ; cercles de mât.
for cote in (1, -1):
    for yc in (C.MAT_Y + 0.05, C.MAT_Y - 0.6):
        s = C.s_de(yc)
        pl = C.point(s, 1.0, cote) + Vector((cote * 0.035, 0, 0))
        cadene_bas = pl + Vector((0, 0, -0.22))
        gr.boite(cadene_bas - Vector((0.008, 0.025, 0)), pl + Vector((0.008, 0.025, 0.08)), "metal")
        haut = sur_mat(0.79 * H) + Vector((cote * 0.07, 0, 0))
        cap_bas = pl + Vector((0, 0, 0.12))
        d = (haut - cap_bas).normalized()
        cap_haut = cap_bas + d * 0.32
        gr.tube([cap_bas, cap_bas + d * 0.04], 0.055, 8, "bois")
        gr.tube([cap_haut, cap_haut + d * 0.04], 0.055, 8, "bois")
        gr.tube([cap_bas + d * 0.04, cap_haut], 0.012, 4, "cordage", lisse=False)   # ridoir en cordage
        gr.tube([cap_haut + d * 0.04, haut], 0.009, 4, "cordage", lisse=False)
gr.tube([sur_mat(0.86 * H) + Vector((0, 0.08, 0)), tete], 0.011, 4, "cordage", lisse=False)
gr.tube([sur_mat(H - 0.25), machoires + Vector((0, 0, 0.05))], 0.008, 4, "cordage", lisse=False)
gr.tube([sur_mat(H - 0.1), machoires.lerp(pic, 0.6)], 0.008, 4, "cordage", lisse=False)
gr.tube([sur_mat(H - 0.1), machoires.lerp(pic, 0.95)], 0.008, 4, "cordage", lisse=False)
barre_ecoute = Vector((0, C.Y_ARRIERE + 0.12, C.livet(0.0) + 0.06))
gr.tube([bout_bome - d_bome * 0.15, barre_ecoute], 0.012, 4, "cordage", lisse=False)
gr.tube([barre_ecoute + Vector((-0.65, 0, -0.04)), barre_ecoute + Vector((-0.6, 0, 0.03)),
         barre_ecoute + Vector((0.6, 0, 0.03)), barre_ecoute + Vector((0.65, 0, -0.04))], 0.016, 6, "metal")
for k in range(5):
    h = C.BOME_Z + 0.45 + k * (C.GUINDANT - 0.75) / 4
    c = sur_mat(h)
    u = Vector((1, 0, 0))
    w = d_mat.cross(u).normalized()
    pts = [c + 0.145 * (math.cos(math.tau * a / 10) * u + math.sin(math.tau * a / 10) * w) for a in range(11)]
    gr.tube(pts, 0.012, 4, "bois", fermer=False)
finir(gr)

# ---------------------------------------------------------------------------------------------- voile à corne
amure = col + d_bome * 0.12 + Vector((0, 0, 0.06))
ecoute = bout_bome - d_bome * 0.12 + Vector((0, 0, 0.06))
gorge = machoires + d_corne * 0.1 - Vector((0, 0, 0.06))
point_pic = pic - d_corne * 0.12 - Vector((0, 0, 0.05))
normale = (ecoute - amure).cross(gorge - amure).normalized()
if normale.x < 0:
    normale = -normale   # le creux se fait sous le vent (tribord)

coutures = [k / 6 for k in range(1, 6)]
us = sorted(set([0.0, 0.03, 0.97, 1.0, 0.55, 0.66] + [round(c + d, 4) for c in coutures for d in (-0.012, 0.0, 0.012)] +
                [round((k + 0.5) / 6, 4) for k in range(6)]))
vs = sorted(set([0.0, 0.05, 0.95, 1.0, 0.36, 0.46] + [round(k / 6, 4) for k in range(1, 6)]))


def voile_pt(u, v, face):
    bas = amure.lerp(ecoute, u)
    haut = gorge.lerp(point_pic, u)
    p = bas.lerp(haut, v)
    corde = (ecoute - amure).length * (1 - v) + (point_pic - gorge).length * v
    g = (u ** 0.6) * (1 - u) / 0.3274   # creux le plus profond vers 37 % de la corde
    creux = 0.085 * corde * g * (0.75 + 0.25 * math.sin(math.pi * v))
    # Chaque laize (bande de toile entre deux coutures) se gonfle un peu pour elle-même : la voile se lit en bandes.
    lz = (u * 6.0) % 1.0
    creux += 0.018 * math.sin(math.pi * lz) * (1.0 - abs(2 * v - 1) ** 3) * (0.3 + 0.7 * g)
    ep = 0.005
    if u < 0.03 or u > 0.97 or v < 0.05 or v > 0.95:
        ep += 0.007   # ourlets
    if any(abs(u - c) < 1e-6 for c in coutures):
        ep += 0.011   # coutures entre les laizes
    if 0.55 <= u <= 0.66 and 0.36 <= v <= 0.46:
        ep += 0.005   # rapiéçage
    return p + normale * (creux + face * ep)


vo = C.Maillage("voilier_voile")
avant_v = [[voile_pt(u, v, 1) for u in us] for v in vs]
dos_v = [[voile_pt(u, v, -1) for u in us] for v in vs]
iu0, iu1, iv0, iv1 = us.index(0.55), us.index(0.66), vs.index(0.36), vs.index(0.46)
for (P, inverse) in ((avant_v, False), (dos_v, True)):
    for i in range(len(vs) - 1):
        for j in range(len(us) - 1):
            q = [P[i][j], P[i][j + 1], P[i + 1][j + 1], P[i + 1][j]]
            m = "reparation" if (iv0 <= i < iv1 and iu0 <= j < iu1) else "toile"
            vo.poly(list(reversed(q)) if inverse else q, m)
# Les bords (épaisseur de l'ourlet).
bord = [(i, 0) for i in range(len(vs))] + [(len(vs) - 1, j) for j in range(1, len(us))] + \
       [(i, len(us) - 1) for i in range(len(vs) - 2, -1, -1)] + [(0, j) for j in range(len(us) - 2, 0, -1)]
for k in range(len(bord)):
    a, b = bord[k], bord[(k + 1) % len(bord)]
    vo.poly([avant_v[a[0]][a[1]], dos_v[a[0]][a[1]], dos_v[b[0]][b[1]], avant_v[b[0]][b[1]]], "toile")
finir(vo)

# ---------------------------------------------------------------------------------------------- gouvernail et barre
gv = C.Maillage("voilier_gouvernail")
haut_axe = Vector((0, C.Y_ARRIERE - 0.07, C.livet(0.0) + 0.13))
bas_axe = Vector((0, C.y_coque(0.0, 0.0) - 0.07, -0.9))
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
        corde *= 0.7 + 0.3 * math.sin(math.pi / 2 * t / 0.2)   # le bas du safran arrondi
    e = 0.028 - 0.008 * t
    secs.append([p + Vector((-e, 0, 0)), p + Vector((e, 0, 0)), p + arr * corde + Vector((0.01, 0, 0)), p + arr * corde + Vector((-0.01, 0, 0))])
gv.loft(secs, "bois")
for t in (0.25, 0.5, 0.72):   # ferrures (aiguillots)
    p = bas_axe.lerp(haut_axe, t)
    if p.z > -0.5:
        gv.boite(p - Vector((0.04, 0.09, 0.02)), p + Vector((0.04, 0.02, 0.02)), "metal")
# La barre descend de la tête du safran vers le cockpit : poignée à ~0,86 m au-dessus du plancher (tenue assis ou debout).
barre_pts = [haut_axe + Vector((0, 0.02, -0.05)), Vector((0, C.Y_ARRIERE + 0.35, haut_axe.z - 0.04)),
             Vector((0, C.Y_ARRIERE + 1.15, C.SOLE_Z + 1.12)), Vector((0, C.Y_ARRIERE + 1.8, C.SOLE_Z + 0.86))]
gv.tube(barre_pts, [0.034, 0.032, 0.026, 0.024], 8, "usure")   # la barre polie par les mains
gv.tube([barre_pts[-1], barre_pts[-1] + Vector((0, 0.05, -0.008))], 0.03, 8, "usure")
finir(gv)

# ---------------------------------------------------------------------------------------------- bilan, rendus, export
BUDGET = {"coque_pont": 15000, "greement": 3000, "voile": 1500, "gouvernail": 800, "total": 24000}
tri = {n: C.triangles(o) for n, o in objets.items()}
coque_pont = tri["voilier_coque"] + tri["voilier_pont"] + tri["voilier_cockpit"]
for n, v in tri.items():
    print("TRIANGLES", n, v)
print("TRIANGLES coque+pont+cockpit", coque_pont, "/", BUDGET["coque_pont"])
print("TRIANGLES gréement", tri["voilier_greement"], "/", BUDGET["greement"], "; voile", tri["voilier_voile"], "/",
      BUDGET["voile"], "; gouvernail", tri["voilier_gouvernail"], "/", BUDGET["gouvernail"])
print("TRIANGLES total", sum(tri.values()), "/", BUDGET["total"], "(sans ancre ni accessoires)")
mesures.ecrire(objets, tri, BUDGET, barre_pts[-1], bout_bome, col, sur_mat)

if glb:   # le modèle seul (sans eau ni mannequins), pour l'essai dans Godot plus tard
    for o in bpy.context.scene.objects:
        o.select_set(o.name in objets)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(glb), export_format="GLB", use_selection=True)
h1, h2 = rendu.mise_en_scene(mats)
if blend:
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(blend), compress=True)
rendu.rendre_tout(dossier, "formes")
print("FORMES fini")
