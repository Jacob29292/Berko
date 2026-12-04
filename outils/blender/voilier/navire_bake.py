# Étape A3 du navire : sculpture haute définition de l'usure, puis cuisson (bake) des normales et de l'occlusion sur la
# basse résolution, comme dans un studio : la haute définition ne va jamais dans le jeu, elle sert seulement à la cuisson.
#   1. copie HD de chaque pièce (biseau d'usure + subdivision), sculptée par une logique d'usure (fil du bois, coups
#      autour de la flottaison, plumes du goéland, bouts de planches fendus) — même logique que navire_sculpture.py ;
#   2. dépliage UV de la basse résolution (Smart UV Project, marges pour le mip-mapping) ;
#   3. cuisson Cycles « sélection vers active » : normales (espace tangent) et occlusion ambiante ;
#   4. rendus : basse résolution nue / basse résolution + cuisson / haute définition, aux mêmes caméras.
#   blender.exe --background <navire_asset.blend> --python outils/blender/voilier/navire_bake.py -- <dossier_textures> <dossier_rendus> [--rapide]
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector, noise  # noqa: E402

import rendu  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
dossier_tex, dossier_rendus = os.path.abspath(args[0]), os.path.abspath(args[1])
RAPIDE = "--rapide" in args
os.makedirs(dossier_tex, exist_ok=True)
os.makedirs(dossier_rendus, exist_ok=True)
sc = bpy.context.scene
for o in list(bpy.data.objects):
    r = o
    while r.parent:
        r = r.parent
    if r.name.startswith("mannequin") or o.name.startswith(("Eau", "dyn_")):
        bpy.data.objects.remove(o, do_unlink=True)

# (biseau m, subdivision, type, fil du bois m, coups m, taille de la texture)
PIECES = {
    "voilier_navire_coque": (0.015, 2, "SIMPLE", 0.007, 0.0, 2048),   # ni fil ni coups sculptés : sur un maillage de 7 cm, le bruit fin se repliait en taches ; peints en A4
    "voilier_navire_ponts": (0.012, 2, "SIMPLE", 0.006, 0.0, 2048),
    "voilier_navire_cabine": (0.012, 2, "SIMPLE", 0.006, 0.012, 1024),
    "voilier_navire_figure": (0.0, 3, "CATMULL_CLARK", 0.0, 0.0, 1024),
    "canot": (0.008, 2, "SIMPLE", 0.003, 0.008, 512),
}
if RAPIDE:
    PIECES = {k: v[:5] + (min(v[5], 512),) for k, v in PIECES.items()}
for a_ in args:   # --pieces=coque,figure : ne cuire que ces pièces
    if a_.startswith("--pieces="):
        garde = a_[9:].split(",")
        PIECES = {k: v for k, v in PIECES.items() if any(k.endswith(g) for g in garde)}


def selection(objs, active):
    for o in sc.objects:
        o.select_set(False)
    for o in objs:
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def monde_seul(o):
    """Détache la pièce de sa hiérarchie (garde sa place dans le monde) : la cuisson se fait en coordonnées monde."""
    mw = o.matrix_world.copy()
    o.parent = None
    o.matrix_world = mw


def copie_hd(nom):
    bas = bpy.data.objects[nom]
    hd = bas.copy(); hd.data = bas.data.copy(); hd.name = nom + "_hd"
    sc.collection.objects.link(hd)
    biseau, subdiv, typ = PIECES[nom][:3]
    if biseau > 0:
        b = hd.modifiers.new("Usure_biseau", "BEVEL")
        b.width = biseau; b.segments = 2; b.limit_method = "ANGLE"; b.angle_limit = math.radians(30)
    s = hd.modifiers.new("Densite", "SUBSURF")
    s.subdivision_type = typ; s.levels = s.render_levels = subdiv
    selection([hd], hd)
    for m in list(hd.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    return hd


CISEAU = []
Y_TETE = 0.0


def sculpter(hd, nom):
    global Y_TETE
    fil, coups = PIECES[nom][3:5]
    if nom.endswith("figure"):
        import random as _r
        _r.seed(5)
        ys = [hd.matrix_world @ v.co for v in hd.data.vertices]
        Y_TETE = max(q.y for q in ys)
        lo = Vector((min(q.x for q in ys), min(q.y for q in ys), min(q.z for q in ys)))
        hi = Vector((max(q.x for q in ys), max(q.y for q in ys), max(q.z for q in ys)))
        CISEAU.clear()
        for _ in range(7):   # entailles de ciseau : courts traits obliques sur les ailes
            cx = _r.choice((lo.x, hi.x))
            a0 = Vector((cx, _r.uniform(lo.y, Y_TETE - 0.7), _r.uniform(lo.z, hi.z)))
            CISEAU.append((a0, a0 + Vector((0, -0.25, 0.12))))
    bm = bmesh.new(); bm.from_mesh(hd.data); bm.verts.ensure_lookup_table(); bm.normal_update()
    M = hd.matrix_world
    mats = {}
    for f in bm.faces:
        mt = hd.data.materials[f.material_index].name if f.material_index < len(hd.data.materials) and hd.data.materials[f.material_index] else ""
        for v in f.verts:
            mats.setdefault(v.index, mt)
    depl = []
    for v in bm.verts:
        p, n, m = M @ v.co, v.normal, mats.get(v.index, "")
        d = 0.0
        if nom.endswith("figure"):
            # Goéland sculpté comme dans le bois : corps lisse ; sur les ailes repliées (faces tournées vers les côtés) et la
            # queue, de grandes plumes en rangées, chacune taillée en biseau avec un bord net (dent de scie, pas de bosses
            # régulières) ; quelques entailles de ciseau. Aucun bruit.
            aile = abs(n.x) > 0.6 and p.y < Y_TETE - 1.15
            queue = p.y < Y_TETE - 1.55
            if aile or queue:
                rang = (Y_TETE - p.y) * 2.4 + 0.35 * p.z
                t = rang % 1.0
                k_ = math.floor(p.z * 2.6 + 0.5 * (math.floor(rang) % 2))
                t2 = (p.z * 2.6 + 0.5 * (math.floor(rang) % 2)) % 1.0
                bord = 1.0 if 0.06 < t2 < 0.94 else 0.35   # rainure entre deux plumes voisines
                d -= 0.022 * t * bord + (0.006 if t2 < 0.06 or t2 > 0.94 else 0.0)
                for (a0, a1) in CISEAU:
                    ab = a1 - a0
                    tt = max(0.0, min(1.0, (p - a0).dot(ab) / ab.length_squared))
                    if (a0 + ab * tt - p).length < 0.012:
                        d -= 0.007
        else:
            d += fil * noise.noise(Vector((p.x * 40, p.y * 2, p.z * 40))) * (0.35 if "reparation" in m else 1.0)
            if "usure" in m:
                # Usure : le bois est creusé régulièrement là où l'on passe. (Un creux modulé par un bruit à 30 cm
                # faisait des taches claires et sombres sur la carte de normales.)
                d -= 0.004
            if coups > 0 and "reparation" not in m:
                # Coups ronds et doux (bruit de Perlin seuillé, lissé) : surtout autour de la flottaison et à l'avant.
                # (Le bruit « cell » donnait des plateaux à bords francs : des taches carrées dans la carte de normales.)
                proba = 1.0 if (-0.6 < p.z < 1.6 or p.y > 9.0) else 0.35
                n_c = noise.noise(p * 2.2 + Vector((7.1, 3.3, 1.9)))
                seuil = 0.62 - 0.12 * proba
                if n_c > seuil:
                    t_c = min(1.0, (n_c - seuil) / 0.25)
                    d -= coups * proba * t_c * t_c * (3 - 2 * t_c)
            if nom.endswith(("coque", "ponts")) and (p.y > 11.5 or p.y < -12.4):
                fente = abs(math.sin(p.z * 90.0 + noise.noise(p * 6.0) * 3.0))
                if fente < 0.05:
                    d -= 0.006 * (1.0 - fente / 0.05)
        depl.append(n * d)
    for v, dv in zip(bm.verts, depl):
        v.co += dv
    bm.to_mesh(hd.data); bm.free(); hd.data.update()


def trianguler(bas):
    """Trianguler la basse résolution AVANT la cuisson (règle de studio) : sinon le cuiseur et le moteur coupent les
    quadrilatères non plans dans des sens différents, et la carte de normales fait des taches claires et sombres."""
    selection([bas], bas)
    t = bas.modifiers.new("Triangulation", "TRIANGULATE")
    t.quad_method = "BEAUTY"
    t.keep_custom_normals = True
    bpy.ops.object.modifier_apply(modifier=t.name)


def deplier(bas):
    selection([bas], bas)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.012, area_weight=0.0, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def cuire(bas, hd, taille, type_):
    nom_img = "%s_%s" % (bas.name, type_.lower())
    img = bpy.data.images.new(nom_img, taille, taille, alpha=False, float_buffer=False)
    if type_ == "NORMAL":
        img.colorspace_settings.name = "Non-Color"
    # Matériau de cuisson temporaire, une seule case : l'image active reçoit la cuisson.
    mat = bpy.data.materials.new("cuisson_" + nom_img); mat.use_nodes = True
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
    nt.nodes.active = tex
    anciens = [s.material for s in bas.material_slots]
    for s in bas.material_slots:
        s.material = mat
    selection([hd, bas], bas)
    sc.render.bake.use_selected_to_active = True
    # Cage plus fine que la pièce : sur le canot (planches de 2 cm), une cage de 2,5 cm partait de l'autre face et
    # cuisait du noir.
    cage = {"canot": 0.006}.get(bas.name, 0.025)
    sc.render.bake.cage_extrusion = cage
    sc.render.bake.max_ray_distance = cage * 2.4
    sc.render.bake.margin = 3   # marge plus petite que l'écart entre îlots : pas de débordement sur le voisin
    if type_ == "NORMAL":
        sc.render.bake.normal_space = "TANGENT"
    bpy.ops.object.bake(type=type_)
    chemin = os.path.join(dossier_tex, "navire_%s_%s.png" % (bas.name.replace("voilier_navire_", ""), type_.lower()))
    img.filepath_raw = chemin
    img.file_format = "PNG"
    img.save()
    for s, a in zip(bas.material_slots, anciens):
        s.material = a
    print("CUISSON", type_, bas.name, "→", chemin)
    return img


# Coque et ponts : pas de carte de normales en jeu pour l'instant (taches basse fréquence non résolues, voir
# journal-apprentissage.md) ; leurs planches sont déjà en géométrie. L'occlusion cuite est gardée.
SANS_NORMALES = {"voilier_navire_coque", "voilier_navire_ponts"}


def appliquer_cuisson(bas, img_n, img_ao):
    """Matériau de prévisualisation : la couleur d'argile, multipliée par l'occlusion cuite, avec la carte de normales."""
    for i, s in enumerate(bas.material_slots):
        if not s.material:
            continue
        m = s.material.copy(); m.name = s.material.name + "_cuit_" + bas.name
        nt = m.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img_n; tn.interpolation = "Smart"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        if bas.name not in SANS_NORMALES:
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = img_ao
        lien = bsdf.inputs["Base Color"].links[0].from_socket if bsdf.inputs["Base Color"].links else None
        mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"; mix.inputs[0].default_value = 0.6
        if lien:
            nt.links.new(lien, mix.inputs[6])
        else:
            mix.inputs[6].default_value = bsdf.inputs["Base Color"].default_value
        nt.links.new(ta.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        s.material = m


# 1-3. Sculpture, dépliage, cuisson
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 8 if RAPIDE else 96
# Occlusion à courte portée (35 cm) : les joints, les coins, le dessous des lisses. Avec la portée par défaut (plusieurs
# mètres), tout le pavois et la coque s'assombrissaient par grandes taches.
if sc.world is None:
    sc.world = bpy.data.worlds.new("monde")
sc.world.light_settings.distance = 0.35
resultats = {}
for nom, reglage in PIECES.items():
    bas = bpy.data.objects[nom]
    monde_seul(bas)
    trianguler(bas)        # AVANT la copie HD : la HD subdivise les mêmes triangles que ceux du jeu
    hd = copie_hd(nom)
    sculpter(hd, nom)
    t_hd = sum(len(p.vertices) - 2 for p in hd.data.polygons)
    t_bas = sum(len(p.vertices) - 2 for p in bas.data.polygons)
    print("SCULPTURE", nom, "basse %d → haute %d triangles" % (t_bas, t_hd))
    deplier(bas)
    img_n = cuire(bas, hd, reglage[5], "NORMAL")
    img_ao = cuire(bas, hd, reglage[5], "AO")
    resultats[nom] = (bas, hd, img_n, img_ao, t_bas, t_hd)

# 4. Rendus de comparaison (EEVEE, argile) : nue / cuite / haute définition
sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE_NEXT"
vues = [
    ("1_bordé_flottaison", (6.0, 2.0, 1.4), (3.3, 0.5, 0.9), 30),
    ("2_proue_goeland", (5.5, 18.0, 4.3), (0.0, 14.0, 3.3), 30),
    ("3_pont_et_cabine", (1.6, -1.0, 5.0), (-1.0, -5.5, 3.6), 30),
    ("4_canot", (-6.0, -18.0, 7.5), (0.0, -14.5, 5.5), 30),
]
cams = [(n, rendu.camera("cuisson_" + n, l, c, f)) for n, l, c, f in vues]
etats = {
    "1_basse_nue": lambda b, h: (False, True),
    "2_basse_cuite": lambda b, h: (False, True),
    "3_haute_definition": lambda b, h: (True, False),
}
for etat in ("1_basse_nue", "2_basse_cuite", "3_haute_definition"):
    for nom, (bas, hd, img_n, img_ao, _, _) in resultats.items():
        if etat == "2_basse_cuite":
            appliquer_cuisson(bas, img_n, img_ao)
        hd.hide_render = etat != "3_haute_definition"
        bas.hide_render = etat == "3_haute_definition"
    for n, cam in cams:
        sc.camera = cam
        sc.render.filepath = os.path.join(dossier_rendus, "cuisson_%s_%s.png" % (n, etat))
        bpy.ops.render.render(write_still=True)
        print("RENDU", sc.render.filepath)
for nom, (bas, hd, _, _, t_bas, t_hd) in resultats.items():
    print("BILAN", nom, "basse", t_bas, "haute", t_hd)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(dossier_tex), "navire_cuisson.blend"), compress=True)
print("CUISSON NAVIRE finie")
