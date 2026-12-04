# A4, deuxième passe : la peinture du navire comme dans un studio.
#   - Grandes surfaces (bordé, ponts, cabine, mâts, vergues, cordages…) : tuiles peintes qui se répètent à 512 px/m, sur
#     une 1re couche d'UV « carreaux » calée sur les planches (projection par face, en mètres : le fil suit la longueur
#     du navire sur le bordé et les ponts, la longueur des mâts sur les mâts).
#   - Chaque planche a sa teinte (couleur de sommets « teinte », une valeur par planche).
#   - Lumière peinte sur une 2e couche d'UV « lumiere » (celle de la cuisson) : occlusion cuite (creux plus foncés),
#     arêtes éclaircies (usure peinte, nœud Bevel), dessus un peu plus clair. 0,5 = neutre ; le jeu multiplie par 2.
#   - Zones de couleur par face (fond rouge, coque verte, bande blanche, cabine blanc cassé, canot ocre, bec ocre).
#   - Rendus d'évaluation : même lumière que la v1, plus une lumière de jour neutre et un soir.
#   blender.exe --background <navire_cuisson.blend> --python outils/blender/voilier/navire_textures_v2.py -- <dossier_textures> <dossier_rendus>
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import rendu  # noqa: E402
from navire_plan import PONT  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
dossier_tex, dossier_rendus = os.path.abspath(args[0]), os.path.abspath(args[1])
tuiles = os.path.join(dossier_tex, "tuiles")
os.makedirs(dossier_rendus, exist_ok=True)
sc = bpy.context.scene
CUITES = {"voilier_navire_coque": 2048, "voilier_navire_ponts": 2048, "voilier_navire_cabine": 1024,
          "voilier_navire_figure": 1024, "canot": 512}
random.seed(17)


def lin(h):
    c = [int(h.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


# ------------------------------------------------------------------ 1. UV « carreaux » (en mètres, calées sur les planches)
def uv_carreaux(ob):
    me = ob.data
    ancien = me.uv_layers.active.name if me.uv_layers.active else None
    # On veut carreaux en 1re couche (TEXCOORD_0) et lumiere en 2e (TEXCOORD_1).
    car = me.uv_layers.new(name="carreaux")
    lum = me.uv_layers.new(name="lumiere")
    if ancien:
        src = me.uv_layers[ancien]
        for i, l in enumerate(src.data):
            lum.data[i].uv = l.uv
        me.uv_layers.remove(me.uv_layers[ancien])
    mw = ob.matrix_world
    nmat = mw.to_3x3().inverted().transposed()
    for poly in me.polygons:
        n = (nmat @ poly.normal).normalized()
        ax = max(range(3), key=lambda k: abs(n[k]))
        for li in poly.loop_indices:
            p = mw @ me.vertices[me.loops[li].vertex_index].co
            if ax == 0:      # bordé, côtés : fil le long du navire (y), travers = z
                uv = (p.y, p.z)
            elif ax == 2:    # ponts, dessus : fil le long du navire, travers = x
                uv = (p.y, p.x)
            else:            # faces avant/arrière (cloisons, tableau) : fil horizontal (x)
                uv = (p.x, p.z)
            car.data[li].uv = uv
    me.uv_layers.active = car
    return car


def uv_long(ob):
    """Pièces longues (mâts, vergues, gui, cordages) : u le long de la pièce, v autour (fil en long)."""
    me = ob.data
    if not me.uv_layers:
        me.uv_layers.new(name="carreaux")
    car = me.uv_layers[0]
    car.name = "carreaux"
    mw = ob.matrix_world
    pts = [mw @ v.co for v in me.vertices]
    if not pts:
        return car
    lo = Vector((min(q.x for q in pts), min(q.y for q in pts), min(q.z for q in pts)))
    hi = Vector((max(q.x for q in pts), max(q.y for q in pts), max(q.z for q in pts)))
    ax = max(range(3), key=lambda k: hi[k] - lo[k])
    autres = [k for k in range(3) if k != ax]
    c = (lo + hi) / 2
    for poly in me.polygons:
        for li in poly.loop_indices:
            p = mw @ me.vertices[me.loops[li].vertex_index].co
            ang = math.atan2(p[autres[1]] - c[autres[1]], p[autres[0]] - c[autres[0]])
            car.data[li].uv = (p[ax], ang * 0.12)
    return car


# ------------------------------------------------------------------ 2. Teinte par planche (couleur de sommets)
def teinte_par_planche(ob, ecart=0.07):
    me = ob.data
    if "teinte" in me.color_attributes:
        me.color_attributes.remove(me.color_attributes["teinte"])
    att = me.color_attributes.new("teinte", "BYTE_COLOR", "CORNER")
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
    vu, ilot = set(), {}
    for f in bm.faces:
        if f.index in vu:
            continue
        pile, membres = [f], []
        vu.add(f.index)
        while pile:
            g = pile.pop(); membres.append(g.index)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in vu:
                        vu.add(h.index); pile.append(h)
        v = 1.0 + random.uniform(-ecart, ecart)
        chaud = random.uniform(-0.025, 0.025)
        col = (min(1, v + chaud), min(1, v), min(1, v - chaud))
        for i in membres:
            ilot[i] = col
    bm.free()
    for poly in me.polygons:
        c = ilot.get(poly.index, (1, 1, 1))
        for li in poly.loop_indices:
            att.data[li].color = (c[0] * 0.92, c[1] * 0.92, c[2] * 0.92, 1.0)   # 0,92 : marge pour éclaircir
    me.color_attributes.active_color = att
    return att


# ------------------------------------------------------------------ 3. Matériaux peints (tuile × teinte × lumière)
IMAGES = {}


def image(chemin, non_couleur=False):
    if chemin not in IMAGES:
        im = bpy.data.images.load(chemin)
        if non_couleur:
            im.colorspace_settings.name = "Non-Color"
        IMAGES[chemin] = im
    return IMAGES[chemin]


MATS = {}


def mat_peint(tuile, ob_lumiere=None, normal=None):
    cle = (tuile, ob_lumiere, normal)
    if cle in MATS:
        return MATS[cle]
    m = bpy.data.materials.new("peint_tuile_%s%s" % (tuile, ("__" + ob_lumiere) if ob_lumiere else ""))
    m.use_nodes = True
    nt = m.node_tree; b = nt.nodes.get("Principled BSDF")
    b.inputs["Roughness"].default_value = 0.85
    uv0 = nt.nodes.new("ShaderNodeUVMap"); uv0.uv_map = "carreaux"
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = image(os.path.join(tuiles, "tuile_%s.png" % tuile))
    nt.links.new(uv0.outputs[0], t.inputs["Vector"])
    ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "teinte"
    m1 = nt.nodes.new("ShaderNodeMix"); m1.data_type = "RGBA"; m1.blend_type = "MULTIPLY"; m1.inputs[0].default_value = 1.0
    nt.links.new(t.outputs["Color"], m1.inputs[6]); nt.links.new(ca.outputs["Color"], m1.inputs[7])
    sortie = m1.outputs[2]
    # la teinte est stockée à ×0,92 : on la ramène à 1 en moyenne
    k = nt.nodes.new("ShaderNodeMix"); k.data_type = "RGBA"; k.blend_type = "MULTIPLY"; k.inputs[0].default_value = 1.0
    nt.links.new(sortie, k.inputs[6]); k.inputs[7].default_value = (1.087, 1.087, 1.087, 1.0)
    sortie = k.outputs[2]
    if ob_lumiere:
        uv1 = nt.nodes.new("ShaderNodeUVMap"); uv1.uv_map = "lumiere"
        tl = nt.nodes.new("ShaderNodeTexImage")
        tl.image = image(os.path.join(dossier_tex, "navire_%s_lumiere.png" % ob_lumiere.replace("voilier_navire_", "")), True)
        nt.links.new(uv1.outputs[0], tl.inputs["Vector"])
        x2 = nt.nodes.new("ShaderNodeMath"); x2.operation = "MULTIPLY"; x2.inputs[1].default_value = 2.0
        nt.links.new(tl.outputs["Color"], x2.inputs[0])
        m2 = nt.nodes.new("ShaderNodeMix"); m2.data_type = "RGBA"; m2.blend_type = "MULTIPLY"; m2.inputs[0].default_value = 1.0
        nt.links.new(sortie, m2.inputs[6]); nt.links.new(x2.outputs[0], m2.inputs[7])
        sortie = m2.outputs[2]
    nt.links.new(sortie, b.inputs["Base Color"])
    if normal:
        uv1 = nt.nodes.new("ShaderNodeUVMap"); uv1.uv_map = "lumiere"
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = image(normal, True)
        nt.links.new(uv1.outputs[0], tn.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap"); nm.uv_map = "lumiere"
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    MATS[cle] = m
    return m


def matiere(slot_mat):
    n = slot_mat.name if slot_mat else ""
    for k in ("boiserie", "metal", "reparation", "usure", "toile", "cordage", "mannequin"):
        if k in n:
            return k
    return "bois"


# ------------------------------------------------------------------ 4. Lumière peinte cuite (UV « lumiere »)
def cuire_lumiere(ob, taille):
    nom_p = ob.name.replace("voilier_navire_", "")
    ao = image(os.path.join(dossier_tex, "navire_%s_ao.png" % nom_p), True)
    img = bpy.data.images.new("%s_lumiere" % ob.name, taille, taille, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    m = bpy.data.materials.new("cuisson_lumiere_" + nom_p); m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    uv1 = nt.nodes.new("ShaderNodeUVMap"); uv1.uv_map = "lumiere"
    ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = ao
    nt.links.new(uv1.outputs[0], ta.inputs["Vector"])
    # creux : 0,55 (occlusion totale) → 1 (à découvert)
    occ = nt.nodes.new("ShaderNodeMapRange"); occ.inputs["To Min"].default_value = 0.55
    nt.links.new(ta.outputs["Color"], occ.inputs["Value"])
    # dessus plus clair
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(geo.outputs["Normal"], sep.inputs[0])
    haut = nt.nodes.new("ShaderNodeMapRange")
    haut.inputs["From Min"].default_value = -1; haut.inputs["To Min"].default_value = 0.9; haut.inputs["To Max"].default_value = 1.08
    nt.links.new(sep.outputs["Z"], haut.inputs["Value"])
    # arêtes : écart entre la normale arrondie (Bevel) et la vraie normale → éclaircir (usure peinte)
    bev = nt.nodes.new("ShaderNodeBevel"); bev.inputs["Radius"].default_value = 0.05; bev.samples = 8
    dp = nt.nodes.new("ShaderNodeVectorMath"); dp.operation = "DOT_PRODUCT"
    nt.links.new(bev.outputs["Normal"], dp.inputs[0]); nt.links.new(geo.outputs["Normal"], dp.inputs[1])
    ar = nt.nodes.new("ShaderNodeMapRange")
    ar.inputs["From Min"].default_value = 0.998; ar.inputs["From Max"].default_value = 0.9
    ar.inputs["To Min"].default_value = 0.0; ar.inputs["To Max"].default_value = 0.6   # usure des arêtes franche
    nt.links.new(dp.outputs["Value"], ar.inputs["Value"])
    m1 = nt.nodes.new("ShaderNodeMath"); m1.operation = "MULTIPLY"
    nt.links.new(occ.outputs["Result"], m1.inputs[0]); nt.links.new(haut.outputs["Result"], m1.inputs[1])
    a1 = nt.nodes.new("ShaderNodeMath"); a1.operation = "ADD"
    nt.links.new(m1.outputs[0], a1.inputs[0]); nt.links.new(ar.outputs["Result"], a1.inputs[1])
    half = nt.nodes.new("ShaderNodeMath"); half.operation = "MULTIPLY"; half.inputs[1].default_value = 0.5
    nt.links.new(a1.outputs[0], half.inputs[0])
    nt.links.new(half.outputs[0], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
    uvt = nt.nodes.new("ShaderNodeUVMap"); uvt.uv_map = "lumiere"
    nt.links.new(uvt.outputs[0], tex.inputs["Vector"])
    nt.nodes.active = tex
    anciens = [s.material for s in ob.material_slots]
    for s in ob.material_slots:
        s.material = m
    for o in sc.objects:
        o.select_set(False)
    ob.hide_viewport = False; ob.hide_set(False); ob.hide_render = False; ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    print("CUISSON LUMIÈRE", ob.name, "visible", ob.visible_get(), "cases", len(ob.material_slots))
    sc.render.bake.use_selected_to_active = False
    sc.render.bake.margin = 4
    bpy.ops.object.bake(type="EMIT")
    px = img.pixels[:]
    if max(px[0::4 * 37]) < 0.01:
        # Repli (vu sur le goéland et le canot : la cuisson EMIT n'écrit rien, cause non trouvée) : la lumière peinte
        # est calculée depuis l'occlusion seule, sans les arêtes.
        print("CUISSON LUMIÈRE vide pour", ob.name, ": repli sur l'occlusion")
        a_px = ao.pixels[:]
        if ao.size[0] != taille:
            ao.scale(taille, taille); a_px = ao.pixels[:]
        out_px = []
        for i in range(0, len(a_px), 4):
            v = 0.5 * (0.55 + 0.45 * a_px[i])
            out_px += (v, v, v, 1.0)
        img.pixels[:] = out_px
    chemin = os.path.join(dossier_tex, "navire_%s_lumiere.png" % nom_p)
    img.filepath_raw = chemin; img.file_format = "PNG"; img.save()
    for s, a in zip(ob.material_slots, anciens):
        s.material = a
    print("LUMIÈRE", ob.name, "→", chemin)


# ------------------------------------------------------------------ 5. Zones de couleur et assignation
def zone_coque(z):
    if z < 0.08:
        return "fond_rouge"
    if PONT - 0.56 < z < PONT - 0.1:
        return "coque_blanche"
    return "coque_verte"


def peindre_objet(ob, ob_lumiere=None, normal=None, regle=None):
    """Remplace les cases de matériau de l'objet par des matériaux peints ; « regle(poly, matiere, centre, normale) »
    choisit la tuile de chaque face."""
    me = ob.data
    anciens = [s.material for s in ob.material_slots]
    mw = ob.matrix_world
    nmat = mw.to_3x3().inverted().transposed()
    choix = []
    for poly in me.polygons:
        mt = matiere(anciens[poly.material_index] if poly.material_index < len(anciens) else None)
        c = mw @ poly.center
        n = (nmat @ poly.normal).normalized()
        choix.append(regle(poly, mt, c, n) if regle else {"metal": "metal", "reparation": "bois_neuf", "usure": "bois_use",
                                                           "toile": "toile", "cordage": "cordage"}.get(mt, "bois"))
    noms = sorted(set(choix))
    me.materials.clear()
    for nm in noms:
        me.materials.append(mat_peint(nm, ob_lumiere, normal))
    for poly, nm in zip(me.polygons, choix):
        poly.material_index = noms.index(nm)


TUILE_MAT = {"boiserie": "boiserie", "metal": "metal", "reparation": "bois_neuf", "usure": "bois_use", "toile": "toile", "cordage": "cordage"}


ILOT_Z = {}
ILOT_AIRE = {}   # (objet, n° de face) → hauteur moyenne de la planche : les zones suivent les planches, sans bord déchiqueté


def centres_planches(ob):
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table()
    mw = ob.matrix_world
    vu = set()
    for f in bm.faces:
        if f.index in vu:
            continue
        pile, membres = [f], []
        vu.add(f.index)
        while pile:
            g = pile.pop(); membres.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in vu:
                        vu.add(h.index); pile.append(h)
        aire = sum(g.calc_area() for g in membres) or 1.0
        zc = sum((mw @ g.calc_center_median()).z * g.calc_area() for g in membres) / aire
        for g in membres:
            ILOT_Z[(ob.name, g.index)] = zc
            ILOT_AIRE[(ob.name, g.index)] = aire
    bm.free()


def regle_coque(poly, mt, c, n):
    return TUILE_MAT.get(mt) or zone_coque(ILOT_Z.get(("voilier_navire_coque", poly.index), c.z))


def regle_cabine(poly, mt, c, n):
    if mt in TUILE_MAT:
        return TUILE_MAT[mt]
    # Murs de la cabine (grands panneaux verticaux) en blanc cassé ; marches, limons, rampes et toit en bois.
    grand = ILOT_AIRE.get(("voilier_navire_cabine", poly.index), 0.0) > 4.0
    return "coque_blanche" if grand and abs(n.z) < 0.4 and c.z > PONT + 0.15 else "bois"


def regle_ponts(poly, mt, c, n):
    if mt == "usure":
        return "bois_neuf"   # le pont, frotté par les pieds : bois clair et chaud
    return TUILE_MAT.get(mt) or "bois"


def regle_figure(poly, mt, c, n):
    return "ocre" if mt == "metal" else "goeland"


CANOT_C = None


def regle_canot(poly, mt, c, n):
    if mt in TUILE_MAT:
        return TUILE_MAT[mt]
    return "ocre" if (c - CANOT_C).normalized().dot(n) > 0.2 else "bois"


def regle_mobile_coque(poly, mt, c, n):
    return TUILE_MAT.get(mt) or zone_coque(c.z)


# ------------------------------------------------------------------ déroulé
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 16
for piece in CUITES:
    bpy.data.objects[piece + "_hd"].hide_render = True
    bpy.data.objects[piece].hide_render = False
for piece, taille in CUITES.items():
    ob = bpy.data.objects[piece]
    uv_carreaux(ob)
    teinte_par_planche(ob, 0.05 if piece.endswith("figure") else 0.08)
    cuire_lumiere(ob, taille)
normales = {p: os.path.join(dossier_tex, "navire_%s_normal.png" % p.replace("voilier_navire_", "")) for p in CUITES}
CANOT_C = sum((bpy.data.objects["canot"].matrix_world @ v.co for v in bpy.data.objects["canot"].data.vertices), Vector()) / len(bpy.data.objects["canot"].data.vertices)
centres_planches(bpy.data.objects["voilier_navire_coque"])
peindre_objet(bpy.data.objects["voilier_navire_coque"], "voilier_navire_coque", None, regle_coque)
peindre_objet(bpy.data.objects["voilier_navire_ponts"], "voilier_navire_ponts", None, regle_ponts)
centres_planches(bpy.data.objects["voilier_navire_cabine"])
peindre_objet(bpy.data.objects["voilier_navire_cabine"], "voilier_navire_cabine", normales["voilier_navire_cabine"], regle_cabine)
peindre_objet(bpy.data.objects["voilier_navire_figure"], "voilier_navire_figure", normales["voilier_navire_figure"], regle_figure)
peindre_objet(bpy.data.objects["canot"], "canot", normales["canot"], regle_canot)
# Toutes les autres pièces : tuiles sur UV en mètres, teinte par morceau, sans cuisson.
for o in list(sc.objects):
    if o.type != "MESH" or o.name in CUITES or o.name.endswith("_hd") or o.name.startswith(("Eau", "mannequin")):
        continue
    if o.parent and o.parent.name.startswith("mannequin"):
        continue
    longue = o.name.startswith(("mat_", "vergue_", "gui_", "haubans_", "cordages_", "etais_", "dyn_"))
    if longue:
        uv_long(o)
    else:
        uv_carreaux(o)
    if o.name.startswith("voile_"):   # voiles : tuile étirée sur 3,5 m, pour que la répétition ne se voie pas
        for l in o.data.uv_layers["carreaux"].data:
            l.uv = (l.uv[0] * 0.28, l.uv[1] * 0.28)
    teinte_par_planche(o, 0.06)
    if o.name.startswith(("degat_", "mantelet_")):
        peindre_objet(o, None, None, regle_mobile_coque)
    elif o.name.startswith(("mat_", "vergue_", "gui_")):
        peindre_objet(o, None, None, lambda poly, mt, c, n: TUILE_MAT.get(mt) or "bois_mat")
    else:
        peindre_objet(o, None, None)
    # les voiles gardent leur toile translucide : on remet la translucidité sur la tuile
print("PEINTURE v2 : %d matériaux peints" % len(MATS))

# ------------------------------------------------------------------ rendus d'évaluation
sc.view_settings.view_transform = "Standard"
sc.render.engine = "BLENDER_EEVEE"
soleil = next((o for o in sc.objects if o.type == "LIGHT" and o.data.type == "SUN"), None)
monde = sc.world
fond = monde.node_tree.nodes.get("Background") if monde and monde.use_nodes else None
reglage_v1 = (soleil.data.energy, tuple(soleil.data.color), soleil.rotation_euler.copy()) if soleil else None
fond_v1 = (tuple(fond.inputs[0].default_value), fond.inputs[1].default_value) if fond else None
cams = {o.name: o for o in bpy.data.objects if o.type == "CAMERA" and o.name.startswith("cuisson_")}
cams["cuisson_5_ensemble_jour"] = rendu.camera("cuisson_5_ensemble_jour", (30, 36, 14), (0, 1.0, 7.0), 35)
LUMIERES = {"meme_lumiere_que_v1": None,
            "jour": ((1.0, 1.0, 1.0), 4.0, (math.radians(50), 0, math.radians(35)), (0.62, 0.72, 0.82), 1.0),
            "soir": ((1.0, 0.72, 0.45), 3.5, (math.radians(78), 0, math.radians(-60)), (0.55, 0.42, 0.45), 0.7)}
for nom_l, r in LUMIERES.items():
    if r and soleil:
        soleil.data.color, soleil.data.energy, soleil.rotation_euler = r[0], r[1], r[2]
        if fond:
            fond.inputs[0].default_value = (*r[3], 1.0); fond.inputs[1].default_value = r[4]
    elif reglage_v1 and soleil:
        soleil.data.energy, soleil.data.color, soleil.rotation_euler = reglage_v1
        if fond and fond_v1:
            fond.inputs[0].default_value = fond_v1[0]; fond.inputs[1].default_value = fond_v1[1]
    for nc, cam in cams.items():
        if nom_l == "meme_lumiere_que_v1" and nc.endswith("ensemble_jour"):
            continue
        sc.camera = cam
        sc.render.filepath = os.path.join(dossier_rendus, "v2_%s_%s.png" % (nc.replace("cuisson_", ""), nom_l))
        bpy.ops.render.render(write_still=True)
        print("RENDU", sc.render.filepath)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(dossier_tex), "navire_peint_v2.blend"), compress=True)
print("PEINTURE v2 finie")
