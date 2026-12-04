# Trois croquis d'idées (silhouette + figure de proue) pour le nouveau navire à 2 ponts, en rendus gris simples, avec un
# mannequin de 1,77 m pour l'échelle. Design original (bible : archipel breton des Sept Écueils, Maëlle Kervran).
#   blender.exe --background --factory-startup --python outils/blender/voilier/navire_croquis.py -- <dossier_rendus>
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import coque as C  # noqa: E402
import navire as N  # noqa: E402
import rendu  # noqa: E402

dossier = sys.argv[sys.argv.index("--") + 1]
os.makedirs(dossier, exist_ok=True)
rendu.scene_vide()
mats = rendu.materiaux_argile()
PONT = 2.9


def mat_tube(m, x, y, z0, h, r0=0.32, r1=0.2, inclinaison=0.0):
    pied = Vector((x, y, z0))
    haut = pied + Vector((0, -math.sin(inclinaison) * h, math.cos(inclinaison) * h))
    m.tube([pied, haut], [r0, r1], 10, "bois")
    return pied, haut


def tete_de_goeland(m, k):
    """Idée A : un goéland, ailes repliées le long de l'étrave, tête tendue sous le beaupré."""
    pr = k.point(0.995, 0.75, 1); pr.x = 0
    m.boite_orientee(pr + Vector((0, 0.9, -0.2)), Vector((0.45, 0, 0)), Vector((0, 1.1, 0.3)), Vector((0, -0.25, 0.55)), "reparation")
    m.tube([pr + Vector((0, 1.7, 0.2)), pr + Vector((0, 2.4, 0.45))], [0.32, 0.22], 8, "reparation")      # cou
    m.tube([pr + Vector((0, 2.4, 0.45)), pr + Vector((0, 3.1, 0.35))], [0.25, 0.02], 6, "metal")          # bec
    for sx in (-1, 1):   # ailes repliées vers l'arrière, le long du bordé
        a = pr + Vector((sx * 0.45, 0.6, 0.3))
        m.boite_orientee(a + Vector((sx * 0.25, -1.8, -0.2)), Vector((0.12, 0, 0)), Vector((0, 2.2, -0.35)), Vector((0, 0.15, 0.9)), "reparation")


def fee_des_vagues(m, k):
    """Idée B : une fée des vagues, buste penché en avant, manteau en crête de vague qui s'enroule sous le beaupré."""
    pr = k.point(0.995, 0.8, 1); pr.x = 0
    m.tube([pr + Vector((0, 0.5, -1.4)), pr + Vector((0, 1.3, 0.2))], [0.45, 0.32], 8, "reparation")   # corps
    m.tube([pr + Vector((0, 1.35, 0.35)), pr + Vector((0, 1.6, 0.85))], [0.3, 0.28], 8, "reparation")   # tête
    m.tube([pr + Vector((0, 1.3, 0.3)), pr + Vector((0, 2.5, 0.9))], [0.08, 0.05], 6, "reparation")     # bras tendu
    pts = [pr + Vector((0, 0.4 - 0.5 * math.cos(a), -1.6 + 0.9 * math.sin(a))) for a in [i * 0.5 for i in range(9)]]
    m.tube(pts, 0.35, 8, "toile")                                                                      # vague


def sirene_a_coiffe(m, k):
    """Idée C : une sirène bretonne à haute coiffe de dentelle, queue enroulée le long de l'étrave."""
    pr = k.point(0.995, 0.8, 1); pr.x = 0
    m.tube([pr + Vector((0, 0.6, -0.3)), pr + Vector((0, 1.2, 0.6))], [0.42, 0.3], 8, "reparation")    # buste
    m.tube([pr + Vector((0, 1.25, 0.75)), pr + Vector((0, 1.35, 1.1))], 0.28, 8, "reparation")         # tête
    m.tube([pr + Vector((0, 1.3, 1.1)), pr + Vector((0, 1.25, 1.95))], [0.2, 0.16], 8, "toile")        # coiffe haute
    pts = [pr + Vector((0, 0.5 - 0.35 * i, -0.4 - 0.45 * i + 0.15 * math.sin(i * 1.4))) for i in range(7)]
    m.tube(pts, [0.38 - 0.04 * i for i in range(7)], 8, "reparation")                                   # queue


def idee(nom, k, gréement, figure, rouf):
    m = C.Maillage("blocage_" + nom)
    k.peau(m, n_s=30, n_t=10)
    k.quille(m)
    N.plancher(m, k, PONT, k.y_arriere + 0.5, k.y_avant - 1.0, pas=1.0)
    ra, rb, rh = rouf
    m.boite((-k.largeur_a(k.s_de(ra), PONT) + 1.4, ra, PONT), (k.largeur_a(k.s_de(ra), PONT) - 1.4, rb, PONT + rh), "bois")
    gréement(m, k)
    figure(m, k)
    return m.objet(materiaux=mats)


def lougre(m, k):   # A : trois mâts, voiles au tiers (silhouette de chasse-marée breton)
    for (y, h, vh, vl, bo, hb) in [(8.5, 19, 16.5, 8.5, 8.0, 3.0), (1.0, 21, 18.5, 10.0, 9.5, 3.0), (-11.6, 12, 10.0, 6.0, 5.0, 2.8)]:
        z0 = PONT + (3.3 if y < -8 else 0)
        p, hm = mat_tube(m, 0, y, z0, h, inclinaison=math.radians(4))
        N.voile_au_tiers(m, p, hm, vh, vl, bo, hb)
    m.tube([Vector((0, k.y_avant - 2, PONT + 0.8)), Vector((0, k.y_avant + 7.5, PONT + 2.2))], [0.3, 0.15], 8, "bois")


def ketch(m, k):    # B : deux mâts, grandes voiles à corne, haute dunette
    for (y, h, lu, bo) in [(2.0, 22, 14, 10), (-9.0, 15, 9, 6)]:
        p, hm = mat_tube(m, 0, y, PONT, h)
        m.poly([p + Vector((0.05, -0.3, 3.0)), p + Vector((0.05, -bo, 3.2)), p + Vector((0.05, -bo * 0.95, 3.0 + lu * 0.95)), p + Vector((0.05, -0.3, 3.0 + lu * 0.75))], "toile")
    m.tube([Vector((0, k.y_avant - 2, PONT + 0.8)), Vector((0, k.y_avant + 6.5, PONT + 1.8))], [0.3, 0.15], 8, "bois")
    m.poly([Vector((0.05, 2.0, PONT + 18)), Vector((0.05, k.y_avant + 6.0, PONT + 2.0)), Vector((0.05, 2.6, PONT + 3.0))], "toile")


def cotre(m, k):    # C : un seul grand mât, grand-voile à corne + deux voiles d'avant
    p, hm = mat_tube(m, 0, 2.0, PONT, 26, 0.42, 0.25)
    m.poly([p + Vector((0.05, -0.3, 3.0)), p + Vector((0.05, -13, 3.4)), p + Vector((0.05, -12, 19)), p + Vector((0.05, -0.3, 16))], "toile")
    m.tube([Vector((0, k.y_avant - 2, PONT + 0.8)), Vector((0, k.y_avant + 9, PONT + 2.0))], [0.32, 0.15], 8, "bois")
    m.poly([Vector((0.05, 2.4, PONT + 23)), Vector((0.05, k.y_avant + 8.5, PONT + 2.2)), Vector((0.05, 3.0, PONT + 3.0))], "toile")
    m.poly([Vector((0.05, 2.4, PONT + 15)), Vector((0.05, k.y_avant + 1, PONT + 1.5)), Vector((0.05, 3.0, PONT + 2.5))], "toile")


IDEES = [
    ("A_lougre_goeland", N.Coque(26, 7.0), lougre, tete_de_goeland, (-13.0, -6.5, 3.3)),
    ("B_ketch_fee_des_vagues", N.Coque(26, 7.4, livet_arriere=5.2), ketch, fee_des_vagues, (-13.0, -5.0, 3.3)),
    ("C_cotre_sirene_a_coiffe", N.Coque(24, 7.6, livet_avant=4.4), cotre, sirene_a_coiffe, (-12.0, -7.0, 3.0)),
]
rendu.eau(60.0)
mats_mannequin = mats
rendu.mannequin((1.2, 0.0, PONT + 0.06), math.radians(180), mats, "mannequin_echelle")
c_profil = rendu.camera("profil", (60, 1.5, 9.0), (0, 1.5, 9.0), ortho=48)
c_34 = rendu.camera("av", (34, 40, 16), (0, 1.0, 8.0), 35)
c_proue = rendu.camera("proue", (7.5, 21.5, 5.5), (0, 14.0, 3.6), 35)
sc = bpy.context.scene
for nom, k, gr, fig, rouf in IDEES:
    ob = idee(nom, k, gr, fig, rouf)
    for cam, vue in ((c_profil, "profil"), (c_34, "trois_quarts"), (c_proue, "figure_de_proue")):
        sc.camera = cam
        sc.render.filepath = os.path.join(dossier, "croquis_%s_%s.png" % (nom, vue))
        bpy.ops.render.render(write_still=True)
        print("RENDU", sc.render.filepath)
    bpy.data.objects.remove(ob, do_unlink=True)
print("CROQUIS fini")
