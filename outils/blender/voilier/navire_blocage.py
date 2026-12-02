# Blocage gris du nouveau navire à 2 ponts (idée A : lougre breton à 3 mâts, figure de proue goéland), aux proportions
# tirées des références (jeux/carte-dechiree/references-echelle.md), avec des mannequins de 1,77 m. Design original.
# Jouable seul : barre près des écoutes et du cabestan, voiles réglées depuis le pont, ancre à un seul poste, escaliers
# larges entre les ponts. Mesures d'espace prises sur le modèle → blender/navire_mesures.json (testé).
#   blender.exe --background --factory-startup --python outils/blender/voilier/navire_blocage.py -- <dossier_rendus> <navire_blocage.blend> <navire_blocage.glb>
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import coque as C  # noqa: E402
import navire as N  # noqa: E402
import rendu  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
dossier, blend, glb = args[0], args[1], args[2]
RACINE = os.path.join(os.path.dirname(__file__), "..", "..", "..", "jeux", "carte-dechiree")
rendu.scene_vide()
mats = rendu.materiaux_argile()

K = N.Coque(26.0, 7.0, livet_milieu=3.95, livet_avant=4.7, livet_arriere=4.3, fond=-2.4, quille=-3.0)
PONT = 2.9            # pont principal (dessus)
ENTREPONT = -0.4      # plancher du pont inférieur (dessus)
PLAFOND_ENTREPONT = PONT - 0.3 - ENTREPONT     # 3,0 m sous les barrots
CABINE = (-12.6, -6.5)                         # la cabine (rouf arrière), pleine largeur
PLAFOND_CABINE = 3.0
DUNETTE = PONT + PLAFOND_CABINE + 0.3          # le pont sur la cabine
ESC = 2.2                                      # largeur des escaliers
TROU_ESC = (-ESC / 2, ESC / 2, 2.0, 6.7)       # escalier pont → entrepont, entre le grand mât et le mât de misaine
MATS = {"misaine": (8.5, 19.0), "grand": (1.0, 21.0), "tapecul": (-11.6, 12.0)}
objets = {}


def finir(m):
    objets[m.nom] = m.objet(materiaux=mats)


def escalier(m, x0, x1, y_haut, z_haut, y_bas, z_bas, materiau="usure"):
    n = max(2, int(round((z_haut - z_bas) / 0.2)))
    for k in range(n):
        za = z_haut - (k + 1) * (z_haut - z_bas) / n
        ya = y_haut + k * (y_bas - y_haut) / n
        yb = y_haut + (k + 1) * (y_bas - y_haut) / n
        m.boite((x0, min(ya, yb), za - 0.06), (x1, max(ya, yb), za), materiau)
    for x in (x0 - 0.08, x1):   # limons + rampes
        m.boite((x, min(y_haut, y_bas), z_bas), (x + 0.08, max(y_haut, y_bas), z_bas + 0.1), "bois")
        p0, p1 = Vector((x + 0.04, y_bas, z_bas + 1.0)), Vector((x + 0.04, y_haut, z_haut + 1.0))
        m.tube([p0, p1], 0.04, 6, "bois")


# ------------------------------------------------------------------------------------------ coque, ponts, cabine
co = C.Maillage("blocage_navire_coque")
K.peau(co, n_s=44, n_t=16)
K.quille(co)
for y in (-6.5, -2.0, 6.5):   # sabords (fenêtres du pont inférieur), en creux sombres de chaque bord
    for sx in (-1, 1):
        s = K.s_de(y)
        x = sx * (K.largeur_a(s, 1.3) + 0.03)
        co.boite((x - 0.06, y - 0.55, 0.9), (x + 0.06, y + 0.55, 1.7), "metal")
finir(co)

pt = C.Maillage("blocage_navire_ponts")
N.plancher(pt, K, PONT, K.y_arriere + 0.3, K.y_avant - 1.4, trous=[TROU_ESC], pas=0.5)
N.plancher(pt, K, ENTREPONT, -11.0, 9.5, pas=0.5, materiau="bois")
finir(pt)

ca = C.Maillage("blocage_navire_cabine")
ya, yb = CABINE
w_av = K.largeur_a(K.s_de(yb), PONT) - 0.2
w_ar = K.largeur_a(K.s_de(ya), PONT) - 0.2
h = PLAFOND_CABINE
# Façade avant avec porte de 1,8 × 2,6 au milieu et deux fenêtres ; murs latéraux = pavois rehaussé ; toit = dunette.
ca.boite((-w_av, yb - 0.25, PONT), (-0.9, yb, PONT + h), "bois")
ca.boite((0.9, yb - 0.25, PONT), (w_av, yb, PONT + h), "bois")
ca.boite((-0.9, yb - 0.25, PONT + 2.6), (0.9, yb, PONT + h), "bois")
for sx in (-1, 1):
    ca.boite((min(sx * w_av, sx * (w_av + 0.25)), ya, PONT), (max(sx * w_av, sx * (w_av + 0.25)), yb, PONT + h), "bois")
ca.boite((-w_ar, ya - 0.25, PONT), (w_ar, ya, PONT + h), "bois")
N.plancher(ca, K, DUNETTE, ya - 0.2, yb, pas=0.5)
for sx in (-1, 1):   # garde-corps de la dunette (1,0 m)
    ca.boite((sx * w_av - 0.06, ya, DUNETTE), (sx * w_av + 0.06, yb, DUNETTE + 1.0), "bois")
ca.boite((-w_av, yb - 0.06, DUNETTE), (-ESC / 2 - 1.3, yb + 0.06, DUNETTE + 1.0), "bois")
escalier(ca, 0.9, 0.9 + ESC, yb, DUNETTE, yb + 4.6, PONT)            # pont → dunette, tribord
escalier(ca, TROU_ESC[0], TROU_ESC[1], TROU_ESC[2], PONT, TROU_ESC[3] - 0.1, ENTREPONT)   # pont → entrepont
# Mobilier de la cabine (espacé de 2 m) : table à cartes, couchette, coffre.
ca.boite((-1.2, ya + 2.0, PONT), (1.2, ya + 3.2, PONT + 0.9), "bois")
ca.boite((-w_ar + 0.1, ya + 0.4, PONT), (-w_ar + 1.0, ya + 2.4, PONT + 0.6), "bois")
finir(ca)

# ------------------------------------------------------------------------------------------ manœuvre en solitaire
ma = C.Maillage("blocage_navire_manoeuvre")
roue = Vector((-1.4, yb + 0.9, PONT))
ma.boite(roue + Vector((-0.2, -0.2, 0)), roue + Vector((0.2, 0.2, 1.1)), "bois")               # fût de la barre à roue
pts = [roue + Vector((0, 0.25, 1.35)) + 0.75 * Vector((math.cos(a * math.tau / 16), 0, math.sin(a * math.tau / 16))) for a in range(17)]
ma.tube(pts, 0.05, 6, "usure", fermer=False)                                                     # roue Ø 1,5 m
cab = Vector((-1.4, -2.6, PONT))
ma.tube([cab, cab + Vector((0, 0, 1.0))], [0.45, 0.35], 12, "bois")                              # cabestan (ancre + drisses)
for k, y in enumerate([-4.6, -3.2, -1.8]):                                                       # taquets des écoutes, à portée de la barre
    ma.boite((-K.largeur_a(K.s_de(y), PONT) + 0.15, y - 0.25, PONT + 0.6), (-K.largeur_a(K.s_de(y), PONT) + 0.35, y + 0.25, PONT + 0.8), "metal")
ma.boite((-0.5, 10.6, PONT), (0.5, 11.4, PONT + 0.9), "bois")                                   # guindeau : l'ancre, un seul poste
ma.tube([Vector((0, K.y_avant - 2.2, PONT + 0.8)), Vector((0, K.y_avant + 7.5, PONT + 2.4))], [0.32, 0.16], 8, "bois")   # beaupré
# Le canot (pour gagner les plages des petites îles), suspendu à l'arrière sur ses bossoirs.
for sx in (-1, 1):
    ma.tube([Vector((sx * 1.6, ya + 0.3, DUNETTE + 0.5)), Vector((sx * 1.6, ya - 1.6, DUNETTE + 1.6)), Vector((sx * 1.6, ya - 2.3, DUNETTE + 0.9))], 0.08, 6, "metal", fermer=False)
canot = []
for i in range(9):
    f = i / 8
    xw = 0.85 * math.sin(math.pi * f) ** 0.6 + 0.02
    x = -2.2 + 4.4 * f
    zb = DUNETTE - 0.6 - 0.4 * math.sin(math.pi * f) ** 0.5
    y0 = ya - 2.0
    canot.append([Vector((x, y0 - xw, DUNETTE - 0.6)), Vector((x, y0 + xw, DUNETTE - 0.6)), Vector((x, y0 + 0.2 * xw, zb)), Vector((x, y0 - 0.2 * xw, zb))])
ma.loft(canot, "bois")
finir(ma)

# ------------------------------------------------------------------------------------------ gréement (voiles au tiers)
gr = C.Maillage("blocage_navire_greement")
for nom, (y, hm) in MATS.items():
    z0 = DUNETTE if nom == "tapecul" else PONT
    pied = Vector((0, y, z0))
    haut = pied + Vector((0, -math.sin(math.radians(4)) * hm, math.cos(math.radians(4)) * hm))
    gr.tube([pied, haut], [0.34 if nom != "tapecul" else 0.24, 0.2], 10, "bois")
    gr.tube([pied, pied + Vector((0, 0, 0.12))], 0.6, 10, "bois")   # étambrai
    if nom == "misaine":
        N.voile_au_tiers(gr, pied, haut, 16.5, 8.5, 8.0, 3.0)
    elif nom == "grand":
        N.voile_au_tiers(gr, pied, haut, 18.5, 10.0, 9.5, 3.0)
    else:
        N.voile_au_tiers(gr, pied, haut, 10.0, 6.0, 5.0, 2.8)
    for sx in (-1, 1):   # haubans
        s = K.s_de(y - 0.6)
        pl = Vector((sx * (K.largeur_a(s, K.livet(s)) + 0.05), y - 0.6, K.livet(s) + (3.3 if nom == "tapecul" else 0)))
        gr.tube([pl, pied + (haut - pied) * 0.85], 0.03, 4, "cordage", lisse=False)
finir(gr)

# ------------------------------------------------------------------------------------------ figure de proue : le goéland
fp = C.Maillage("blocage_navire_figure")
pr = K.point(0.995, 0.72, 1); pr.x = 0
fp.tube([pr + Vector((0, 0.3, -0.6)), pr + Vector((0, 1.4, 0.0)), pr + Vector((0, 2.0, 0.5))], [0.55, 0.5, 0.35], 10, "reparation")   # corps
fp.tube([pr + Vector((0, 2.0, 0.5)), pr + Vector((0, 2.55, 0.95))], [0.3, 0.26], 10, "reparation")   # cou et tête
fp.tube([pr + Vector((0, 2.55, 0.95)), pr + Vector((0, 3.3, 0.85))], [0.18, 0.01], 6, "metal")       # bec
for sx in (-1, 1):   # ailes à demi ouvertes, couchées le long de l'étrave
    base = pr + Vector((sx * 0.5, 1.2, 0.2))
    fp.poly([base, base + Vector((sx * 0.9, -1.2, 0.9)), base + Vector((sx * 1.2, -3.4, 0.4)), base + Vector((sx * 0.2, -1.4, -0.5))], "reparation")
finir(fp)

# ------------------------------------------------------------------------------------------ mesures d'espace (testées)
s_mat = K.s_de(MATS["grand"][0])
m = {
    "longueur_coque_m": K.L,
    "longueur_hors_tout_m": round(K.y_avant + 7.5 - K.y_arriere, 2),
    "bau_m": round(2 * max(K.demi_largeur(k / 100) for k in range(101)), 2),
    "bastingage_au_dessus_eau_m": round(min(K.livet(k / 100) for k in range(101)), 2),
    "pavois_au_dessus_du_pont_m": round(min(K.livet(k / 100) for k in range(101)) - PONT - 0.06, 2),
    "passage_libre_au_mat_m": round(K.largeur_a(s_mat, PONT) - 0.18 - 0.15 - 0.34, 2),
    "plafond_entrepont_m": round(PLAFOND_ENTREPONT, 2),
    "plafond_cabine_m": PLAFOND_CABINE,
    "cabine_m": [round(yb - ya, 2), round(2 * w_av, 2)],
    "escalier_largeur_m": ESC,
    "voile_bas_au_dessus_du_pont_m": 3.0,
    "grand_mat_au_dessus_du_pont_m": MATS["grand"][1],
    "hauteur_personnage_m": 1.77,
}
m["en_hauteurs_de_personnage"] = {k: round(v / 1.77, 1) for k, v in m.items() if isinstance(v, float) and k.endswith("_m") and "personnage" not in k}
with open(os.path.join(RACINE, "regle-espace.json"), encoding="utf-8") as f:
    regle = json.load(f)["navire"]
fautes = [f"{k} = {m[k]} < {v}" for k, v in regle["min"].items() if m[k] < v]
m["verification"] = "OK" if not fautes else fautes
with open(os.path.join(RACINE, "blender", "navire_mesures.json"), "w", encoding="utf-8") as f:
    json.dump(m, f, ensure_ascii=False, indent=2)
for k, v in m.items():
    print("MESURE", k, v)
print("VERIF_ESPACE", "OK" if not fautes else fautes)
print("TRIANGLES blocage", sum(C.triangles(o) for o in objets.values()))

for o in bpy.context.scene.objects:
    o.select_set(o.name in objets)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(glb), export_format="GLB", use_selection=True)

# ------------------------------------------------------------------------------------------ mise en scène et rendus
rendu.eau(80.0)
mq = []
def mannequin(nom, x, y, z, rot):
    rendu.mannequin((x, y, z + 0.07), math.radians(rot), mats, "mannequin_" + nom)
    mq.append("mannequin_" + nom)
mannequin("pont_a", 0.9, -0.2, PONT, 180)          # deux qui se croisent au grand mât
mannequin("pont_b", -1.3, 0.3, PONT, 0)
mannequin("barre", -1.4, yb + 1.5, PONT, 180)       # à la barre, face à l'avant
mannequin("entrepont_a", 1.4, 0.0, ENTREPONT, 180)
mannequin("entrepont_b", -1.6, -3.0, ENTREPONT, 90)
mannequin("cabine", 1.4, ya + 3.5, PONT, 0)
mannequin("dunette", 1.6, ya + 3.2, DUNETTE, 180)
mannequin("proue", 1.2, 9.5, PONT, 180)
bpy.context.view_layer.update()
trav = sum(rendu.poser_sans_traverser(n, maxi=0.1) for n in mq)
print("TRAVERSEES total", trav)
# Lumière à l'intérieur (lanternes) pour les vues de l'entrepont et de la cabine.
for (p, e) in [((0, -6, 2.2), 250), ((0, 1, 2.2), 250), ((0, 7, 2.2), 200), ((0, -9.5, PONT + 2.6), 250)]:
    ld = bpy.data.lights.new("lanterne", "POINT"); ld.energy = e; ld.color = (1.0, 0.85, 0.65); ld.shadow_soft_size = 0.4
    lo = bpy.data.objects.new("lanterne", ld); lo.location = p; bpy.context.scene.collection.objects.link(lo)

Y = rendu.YEUX
sc = bpy.context.scene
vues = [
    ("1_profil", rendu.camera("profil", (70, 1.5, 10.0), (0, 1.5, 10.0), ortho=48)),
    ("2_trois_quarts_avant", rendu.camera("av", (34, 42, 17), (0, 1.0, 8.0), 35)),
    ("3_trois_quarts_arriere", rendu.camera("ar", (-30, -44, 18), (0, -1.0, 7.0), 35)),
    ("4_dessus", rendu.camera("dessus", (0, 2.5, 80), (0, 2.5, 0), ortho=42)),
    ("5_premiere_personne_pont_principal", rendu.camera("p_pont", (-2.4, yb + 2.2, PONT + Y), (0.6, 14.0, PONT + 1.4), 20)),
    ("6_premiere_personne_entrepont", rendu.camera("p_entrepont", (-0.6, -9.0, ENTREPONT + Y), (0.3, 9.0, ENTREPONT + 1.2), 18)),
    ("7_premiere_personne_dunette", rendu.camera("p_dunette", (-1.3, ya + 2.2, DUNETTE + Y), (0.3, 14.0, DUNETTE - 1.0), 20)),
    ("8_premiere_personne_cabine", rendu.camera("p_cabine", (-1.0, yb - 0.6, PONT + Y), (0.4, ya, PONT + 1.0), 18)),
]
vues[3][1].rotation_euler = (0.0, 0.0, math.radians(90))
caches_par_vue = {"5_": "mannequin_barre"}
os.makedirs(dossier, exist_ok=True)
for nom, cam in vues:
    cacher = caches_par_vue.get(nom[:2])
    for o in sc.objects:
        r = o
        while r.parent:
            r = r.parent
        if r.name.startswith("mannequin_"):
            o.hide_render = bool(cacher) and r.name.startswith(cacher)
    sc.objects["Eau"].hide_render = nom[:2] in ("6_", "8_")   # le plan d'eau traverserait l'entrepont (sous la flottaison)
    sc.camera = cam
    sc.render.filepath = os.path.join(dossier, "blocage_%s.png" % nom)
    bpy.ops.render.render(write_still=True)
    print("RENDU", sc.render.filepath)
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(blend), compress=True)
print("BLOCAGE NAVIRE fini")
