# Mise en scène et rendus du navire, partagés par le blocage et les formes finales (mêmes mannequins, mêmes caméras) :
# profil, trois-quarts avant et arrière, dessus, proue en gros plan, et 4 vues à la 1re personne (yeux à 1,65 m).
import math
import os

import bpy

import rendu
from navire_plan import CABINE, DUNETTE, ENTREPONT, PONT, ROUE

VUES = ["1_profil", "2_trois_quarts_avant", "3_trois_quarts_arriere", "4_dessus", "5_proue",
        "6_premiere_personne_pont_principal", "7_premiere_personne_entrepont", "8_premiere_personne_dunette",
        "9_premiere_personne_cabine"]


def mise_en_scene(mats):
    rendu.eau(80.0)
    noms = []

    def mq(nom, x, y, z, rot):
        rendu.mannequin((x, y, z + 0.07), math.radians(rot), mats, "mannequin_" + nom)
        noms.append("mannequin_" + nom)

    ya, yb = CABINE
    mq("pont_a", 0.9, -0.2, PONT, 180)           # deux qui se croisent au grand mât
    mq("pont_b", -1.3, 0.3, PONT, 0)
    mq("barre", ROUE[0], ROUE[1] + 0.8, PONT, 180)   # à la barre, face à l'avant
    mq("entrepont_a", 1.4, 0.0, ENTREPONT, 180)
    mq("entrepont_b", -1.6, -3.0, ENTREPONT, 90)
    mq("cabine", 1.4, ya + 3.6, PONT, 0)
    mq("dunette", 1.6, ya + 3.2, DUNETTE, 180)
    mq("proue", 1.2, 9.5, PONT, 180)
    bpy.context.view_layer.update()
    total = sum(rendu.poser_sans_traverser(n, maxi=0.1) for n in noms)
    print("TRAVERSEES total", total)
    for (p, e) in [((0, -6, 2.2), 250), ((0, 1, 2.2), 250), ((0, 7, 2.2), 200), ((0, -9.5, PONT + 2.6), 250)]:
        ld = bpy.data.lights.new("lanterne", "POINT"); ld.energy = e; ld.color = (1.0, 0.85, 0.65); ld.shadow_soft_size = 0.4
        lo = bpy.data.objects.new("lanterne", ld); lo.location = p; bpy.context.scene.collection.objects.link(lo)
    return total


def rendre(dossier, prefixe):
    ya, yb = CABINE
    Y = rendu.YEUX
    cams = {
        "1_profil": rendu.camera("profil", (70, 1.5, 10.0), (0, 1.5, 10.0), ortho=48),
        "2_trois_quarts_avant": rendu.camera("av", (34, 42, 17), (0, 1.0, 8.0), 35),
        "3_trois_quarts_arriere": rendu.camera("ar", (-30, -44, 18), (0, -1.0, 7.0), 35),
        "4_dessus": rendu.camera("dessus", (0, 2.5, 80), (0, 2.5, 0), ortho=42),
        "5_proue": rendu.camera("proue", (7.0, 20.5, 5.5), (0, 13.6, 3.8), 32),
        "6_premiere_personne_pont_principal": rendu.camera("p_pont", (-2.4, yb + 2.2, PONT + Y), (0.6, 14.0, PONT + 1.4), 20),
        "7_premiere_personne_entrepont": rendu.camera("p_entrepont", (-0.6, -9.0, ENTREPONT + Y), (0.3, 9.0, ENTREPONT + 1.2), 18),
        "8_premiere_personne_dunette": rendu.camera("p_dunette", (-1.3, ya + 2.2, DUNETTE + Y), (0.3, 14.0, DUNETTE - 1.0), 20),
        "9_premiere_personne_cabine": rendu.camera("p_cabine", (-1.0, yb - 0.6, PONT + Y), (0.4, ya, PONT + 1.0), 18),
    }
    cams["4_dessus"].rotation_euler = (0.0, 0.0, math.radians(90))
    sc = bpy.context.scene
    os.makedirs(dossier, exist_ok=True)
    for nom in VUES:
        cacher = "mannequin_barre" if nom.startswith("6_") else None
        for o in sc.objects:
            r = o
            while r.parent:
                r = r.parent
            if r.name.startswith("mannequin_"):
                o.hide_render = bool(cacher) and r.name.startswith(cacher)
        sc.objects["Eau"].hide_render = nom[:2] in ("7_", "9_")   # l'eau traverserait l'entrepont (sous la flottaison)
        sc.camera = cams[nom]
        sc.render.filepath = os.path.join(dossier, "%s_%s.png" % (prefixe, nom))
        bpy.ops.render.render(write_still=True)
        print("RENDU", sc.render.filepath)
