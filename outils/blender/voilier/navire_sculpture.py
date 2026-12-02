# Étape suivante du navire : sculpture de l'usure sur une copie haute définition de chaque pièce (la basse résolution
# reste intacte et ira dans le jeu ; la haute définition servira à la cuisson : normales, occlusion, courbure).
# Sculpture procédurale pilotée en Python, avec une logique d'usure :
#   - arêtes arrondies (biseau fin) partout ; davantage creusé là où l'on marche et où les mains passent (« usure ») ;
#   - fil du bois en relief le long des planches ; bouts de planches fendus vers l'étrave et le tableau ;
#   - coups et enfoncements dans le bordé autour de la flottaison et à l'avant (chocs, accostages, glaces de mer) ;
#   - planches neuves plus nettes ; toile froissée et coutures en relief ; goéland arrondi (subdivision douce) avec
#     des plumes en creux.
#   blender.exe --background --factory-startup --python outils/blender/voilier/navire_sculpture.py -- <navire_formes.blend> <navire_sculpte.blend> <dossier_rendus>
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector, noise  # noqa: E402

import rendu  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
source, sortie, dossier = args[0], args[1], args[2]
bpy.ops.wm.open_mainfile(filepath=os.path.abspath(source))
sc = bpy.context.scene
for o in list(bpy.data.objects):
    r = o
    while r.parent:
        r = r.parent
    if r.name.startswith("mannequin_") or o.name == "Eau":
        bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.outliner.orphans_purge(do_recursive=True)

# (biseau m, subdivision, type, fil du bois m, coups m)
PIECES = {
    "voilier_navire_coque": (0.012, 2, "SIMPLE", 0.004, 0.025),
    "voilier_navire_ponts": (0.01, 2, "SIMPLE", 0.003, 0.006),
    "voilier_navire_cabine": (0.01, 2, "SIMPLE", 0.003, 0.006),
    "voilier_navire_greement": (0.006, 1, "SIMPLE", 0.002, 0.0),
    "voilier_navire_voiles": (0.0, 2, "SIMPLE", 0.0, 0.0),
    "voilier_navire_figure": (0.0, 2, "CATMULL_CLARK", 0.0, 0.0),
    "voilier_navire_canot": (0.008, 2, "SIMPLE", 0.003, 0.008),
}


def copie_hd(nom):
    bas = bpy.data.objects[nom]
    hd = bas.copy(); hd.data = bas.data.copy(); hd.name = nom + "_hd"
    sc.collection.objects.link(hd)
    biseau, subdiv, typ, _, _ = PIECES[nom]
    if biseau > 0:
        b = hd.modifiers.new("Usure_biseau", "BEVEL")
        b.width = biseau; b.segments = 2; b.limit_method = "ANGLE"; b.angle_limit = math.radians(30)
    s = hd.modifiers.new("Densite", "SUBSURF")
    s.subdivision_type = typ; s.levels = s.render_levels = subdiv
    bpy.context.view_layer.objects.active = hd
    for o in sc.objects:
        o.select_set(o == hd)
    for m in list(hd.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    return hd


def sculpter(hd, nom):
    _, _, _, fil, coups = PIECES[nom]
    bm = bmesh.new(); bm.from_mesh(hd.data); bm.verts.ensure_lookup_table(); bm.normal_update()
    mats = {}
    for f in bm.faces:
        mt = hd.data.materials[f.material_index].name if f.material_index < len(hd.data.materials) and hd.data.materials[f.material_index] else ""
        for v in f.verts:
            mats.setdefault(v.index, mt)
    depl = []
    for v in bm.verts:
        p, n, m = v.co, v.normal, mats.get(v.index, "")
        d = 0.0
        if nom.endswith("voiles"):
            d += 0.03 * noise.noise(p * 0.5) + 0.008 * noise.noise(Vector((p.x * 6, p.y * 1.5, p.z * 6)))
        elif nom.endswith("figure"):
            # Plumes en creux : des écailles allongées vers l'arrière, plus marquées sur les ailes.
            plume = abs(math.sin(p.y * 9.0 + noise.noise(p * 3.0) * 1.5)) * abs(math.sin(p.z * 6.0 + p.x * 4.0))
            d -= 0.012 * plume
        else:
            etire = Vector((p.x * 40, p.y * 2, p.z * 40)) if not nom.endswith("greement") else Vector((p.x * 40, p.y * 40, p.z * 2))
            d += fil * noise.noise(etire) * (0.35 if "reparation" in m else 1.0)
            if "usure" in m:
                d -= 0.003 * (0.5 + 0.5 * noise.noise(p * 3.0))
            if coups > 0 and "reparation" not in m:
                cell = noise.cell(p * 1.6)
                proba = 1.0 if (-0.6 < p.z < 1.6 or p.y > 9.0) else 0.4
                seuil = 1.0 - 0.07 * proba
                if cell > seuil:
                    d -= coups * (cell - seuil) / (0.07 * proba)
            if nom.endswith(("coque", "ponts")) and (p.y > 11.5 or p.y < -12.4):
                fente = abs(math.sin(p.z * 90.0 + noise.noise(p * 6.0) * 3.0))
                if fente < 0.05:
                    d -= 0.006 * (1.0 - fente / 0.05)
        depl.append(n * d)
    for v, dv in zip(bm.verts, depl):
        v.co += dv
    bm.to_mesh(hd.data); bm.free(); hd.data.update()


total = 0
for nom in PIECES:
    hd = copie_hd(nom)
    sculpter(hd, nom)
    t = sum(len(p.vertices) - 2 for p in hd.data.polygons)
    total += t
    print("SCULPTURE", nom, "→", t, "triangles")
print("SCULPTURE total haute définition", total)

vues = [
    ("1_bordé_reparation_flottaison", (5.6, -1.2, 1.4), (3.2, -1.7, 1.0), 30),
    ("2_proue_goeland", (5.5, 18.0, 4.3), (0.0, 14.0, 3.3), 30),
    ("3_pont_roue_cabestan", (1.6, -1.0, 5.0), (-1.4, -4.8, 3.0), 30),
    ("4_escalier_dunette", (3.6, -0.4, 4.6), (1.9, -5.0, 4.2), 30),
    ("5_voile_rapiecage", (9.0, -2.0, 11.0), (0.6, -2.5, 12.5), 35),
    ("6_ensemble", (34, 42, 17), (0, 1.0, 8.0), 35),
]
cams = [(n, rendu.camera("gp_" + n, l, c, f)) for n, l, c, f in vues]
bas = [bpy.data.objects[n] for n in PIECES]
hds = [bpy.data.objects[n + "_hd"] for n in PIECES]
os.makedirs(dossier, exist_ok=True)
for etat, montrer, cacher in (("avant", bas, hds), ("apres", hds, bas)):
    for o in montrer:
        o.hide_render = False
    for o in cacher:
        o.hide_render = True
    for nom, cam in cams:
        sc.camera = cam
        sc.render.filepath = os.path.join(dossier, "sculpture_%s_%s.png" % (etat, nom))
        bpy.ops.render.render(write_still=True)
        print("RENDU", sc.render.filepath)
for o in bas + hds:
    o.hide_render = False
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(sortie), compress=True)
print("SCULPTURE NAVIRE fini")
