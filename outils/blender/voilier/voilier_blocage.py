# Étape 1 — blocage gris du Penn-Ar-Bed : volumes simples aux vraies dimensions (voilier-fiche.md § 2), puis les
# rendus de contrôle. Lancer (seul, sans rien enchaîné) :
#   blender.exe --background --factory-startup --python outils/blender/voilier/voilier_blocage.py -- <dossier_rendus> [<fichier.blend>]
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import coque as C  # noqa: E402
import rendu  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
dossier = args[0] if args else "rendus"
blend = args[1] if len(args) > 1 else None

rendu.scene_vide()
mats = rendu.materiaux_argile()
objets = []

# Coque : une seule peau lissée (12 couples × 8 niveaux), fermée en haut par le pont.
n_s, n_t = 14, 9
peau = C.Maillage("blocage_coque")
P = []
for i in range(n_s + 1):
    s = 0.0 + 0.995 * i / n_s
    ligne = []
    for j in range(-n_t, n_t + 1):
        t = abs(j) / n_t
        ligne.append(C.point(s, t, 1 if j > 0 else -1))
    P.append(ligne)
peau.grille(P, "bois")
peau.poly(list(reversed(P[0])), "bois")   # le tableau arrière
peau.poly(P[-1], "bois")
objets.append(peau.objet(materiaux=mats))

# Quille : une lame épaisse sous la coque, 0,9 m de tirant d'eau.
qu = C.Maillage("blocage_quille")
sec = []
for i in range(13):
    s = 0.1 + 0.76 * i / 12
    zb = C.quille_bas(s) or C.fond(s)
    y = C.y_coque(s, 0.0)
    zh = C.fond(s) + 0.06
    sec.append([Vector((-0.08, y, zh)), Vector((0.08, y, zh)), Vector((0.05, y, zb)), Vector((-0.05, y, zb))])
qu.loft(sec, "bois")
objets.append(qu.objet(materiaux=mats))

# Pont : un plateau au niveau du pont, avec le trou du cockpit (en cases de 0,3 m).
pont = C.Maillage("blocage_pont")
ys = [C.Y_ARRIERE + 0.05 + k * 0.3 for k in range(22)]
for y0, y1 in zip(ys, ys[1:]):
    for (xa, xb) in [(-1.0, -0.7), (-0.7, 0.7), (0.7, 1.0)]:
        yc = (y0 + y1) / 2
        if xa == -0.7 and C.COCKPIT[0] < yc < C.COCKPIT[1]:
            continue
        s0, s1 = C.s_de(y0), C.s_de(y1)
        w0, w1 = C.largeur_pont(s0), C.largeur_pont(s1)
        if w0 < 0.05 or w1 < 0.05:
            continue
        q = [Vector((xa * w0, y0, C.pont_z(s0))), Vector((xb * w0, y0, C.pont_z(s0))),
             Vector((xb * w1, y1, C.pont_z(s1))), Vector((xa * w1, y1, C.pont_z(s1)))]
        pont.poly(q, "usure")
objets.append(pont.objet(materiaux=mats))

# Cockpit : un bac (sole + parois), le banc tribord et bâbord, l'hiloire.
ck = C.Maillage("blocage_cockpit")
y0, y1, dx = C.COCKPIT
zp = C.pont_z(C.s_de(y1))
ck.boite((-dx, y0, C.SOLE_Z - 0.05), (dx, y1, C.SOLE_Z), "bois")
for sx in (-1, 1):
    ck.boite((sx * dx - 0.04 if sx > 0 else -dx, y0, C.SOLE_Z), (dx if sx > 0 else -dx + 0.04, y1, zp), "bois")
    ck.boite((sx * (dx - 0.42) if sx > 0 else -dx, y0 + 0.1, C.SOLE_Z), (dx if sx > 0 else -(dx - 0.42), y1 - 0.15, C.SOLE_Z + 0.45), "bois")
    ck.boite((sx * dx - 0.03 if sx > 0 else -dx - 0.0, y0, zp), (dx + 0.03 if sx > 0 else -dx + 0.03, y1, zp + 0.22), "bois")
ck.boite((-dx, y1 - 0.04, C.SOLE_Z), (dx, y1, zp + 0.22), "bois")
objets.append(ck.objet(materiaux=mats))

# Mât (7,5 m au-dessus du pont), bôme (3,2 m à 1,9 m du pont), corne, bout-dehors.
gr = C.Maillage("blocage_greement")
z_pont_mat = C.pont_z(C.s_de(C.MAT_Y))
gr.tube([(0, C.MAT_Y, z_pont_mat - 0.3), (0, C.MAT_Y, z_pont_mat + C.MAT_HAUT)], [0.09, 0.06], 8)
zb = z_pont_mat + C.BOME_Z
gr.tube([(0, C.MAT_Y - 0.1, zb), (0, C.MAT_Y - 0.1 - C.BOME_L, zb + 0.15)], 0.055, 6)
zc = zb + C.GUINDANT
a_c = math.radians(C.CORNE_ANGLE)
peak = Vector((0, C.MAT_Y - 0.1 - C.CORNE_L * math.cos(a_c), zc + C.CORNE_L * math.sin(a_c)))
gr.tube([(0, C.MAT_Y - 0.1, zc), tuple(peak)], 0.045, 6)
gr.tube([(0, C.Y_AVANT - 1.4, C.livet(1.0) - 0.15), (0, C.Y_AVANT + 1.8, C.livet(1.0) + 0.05)], [0.07, 0.05], 6)
objets.append(gr.objet(materiaux=mats))

# Voile : un quadrilatère plat (point d'amure, de drisse, de pic, d'écoute).
vo = C.Maillage("blocage_voile")
amure = Vector((0, C.MAT_Y - 0.12, zb + 0.05))
gorge = Vector((0, C.MAT_Y - 0.12, zc - 0.05))
pic = peak + Vector((0, 0.08, -0.05))
ecoute = Vector((0, C.MAT_Y - 0.1 - C.BOME_L + 0.15, zb + 0.16))
e = Vector((0.01, 0, 0))
vo.poly([amure + e, ecoute + e, pic + e, gorge + e], "toile")
vo.poly([amure - e, gorge - e, pic - e, ecoute - e], "toile")
objets.append(vo.objet(materiaux=mats))

# Gouvernail (safran 1,4 m) et barre franche (1,3 m), à l'arrière.
gv = C.Maillage("blocage_gouvernail")
ya = C.Y_ARRIERE - 0.06
# Le safran suit l'inclinaison du tableau arrière (le bas avance de 0,32 m).
haut, bas = Vector((0, ya, 0.95)), Vector((0, C.y_coque(0.0, 0.0) - 0.06, -0.62))
axe = (haut - bas).normalized()
arriere = axe.cross(Vector((1, 0, 0))).normalized()
if arriere.y > 0:
    arriere = -arriere
for (t0, t1, corde) in [(0.0, 0.55, 0.5), (0.55, 1.0, 0.16)]:
    p0, p1 = bas.lerp(haut, t0), bas.lerp(haut, t1)
    c = (p0 + p1) / 2 + arriere * corde / 2
    gv.boite_orientee(c, Vector((0.04, 0, 0)), arriere * corde / 2, (p1 - p0) / 2, "bois")
gv.boite((-0.035, ya - 0.05, 0.86), (0.035, ya + 1.3, 0.93), "bois")
objets.append(gv.objet(materiaux=mats))

h1, h2 = rendu.mise_en_scene(mats)
total = 0
for o in objets:
    print("TRIANGLES", o.name, C.triangles(o))
    total += C.triangles(o)
print("TRIANGLES total blocage", total)
if blend:
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(blend), compress=True)
rendu.rendre_tout(dossier, "blocage")
print("BLOCAGE fini ; mannequins %.2f / %.2f m" % (h1, h2))
