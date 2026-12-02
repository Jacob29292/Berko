# Peinture du kit, même méthode que le navire v2 (navire_textures_v2.py) : UV « carreaux » en mètres (tuiles peintes à
# 512 px/m), teinte par morceau (couleur de sommets), lumière peinte cuite sur une 2e UV (creux foncés, arêtes éclaircies,
# bas des pièces assombri). Une cuisson vide est signalée, jamais remplacée en silence.
import math
import os
import random

import bmesh
import bpy

TUILES = {"chaux": "chaux", "meuble": "meuble", "brique": "brique", "cendre": "cendre", "suie": "suie", "joint": "joint", "sol": "bois_sol", "bois": "bois_mur", "usure": "bois_use", "boiserie": "boiserie_usee", "pierre": "pierre", "ardoise": "ardoise", "verre": "verre", "corde": "corde_torsadee", "mousse": "mousse", "laiton": "laiton", "ciel": "ciel", "dallage": "dallage", "claire": "pierre_claire",
          "metal": "metal", "cordage": "cordage", "toile": "toile", "reparation": "bois_neuf"}
IM = {}


def image(chemin, brut=False):
    if chemin not in IM:
        IM[chemin] = bpy.data.images.load(chemin)
        if brut:
            IM[chemin].colorspace_settings.name = "Non-Color"
    return IM[chemin]


def _long_x(me, p):
    xs = [me.vertices[i].co.x for i in p.vertices]; ys = [me.vertices[i].co.y for i in p.vertices]
    return max(xs) - min(xs) > max(ys) - min(ys)


def preparer(ob, rnd):
    me = ob.data
    car = me.uv_layers.new(name="carreaux")
    for p in me.polygons:
        n = p.normal
        ax = max(range(3), key=lambda k: abs(n[k]))
        nom = me.materials[p.material_index].name if me.materials else ""
        vert = "argile_bois" in nom or "boiserie" in nom       # planches : fil vertical sur les murs
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            if ax == 2:
                uv = (v.x, v.y) if ob.name == "port_marches_bord" and "argile_bois" in nom and p.area > 0 and _long_x(me, p) else (v.y, v.x)
            else:
                t = v.x if ax == 1 else v.y
                uv = (v.z, t) if vert and ob.name.startswith(("cabane_mur", "cabane_couvre")) or ob.name == "cabane_porte" else (t, v.z)
            car.data[li].uv = uv
    if ob.name in CORDES:                     # cordes : UV déroulées le long (retrouvées par la position des coins)
        cle = lambda q: (round(q[0], 3), round(q[1], 3), round(q[2], 3))
        table = {}
        for quad in CORDES[ob.name]:
            c_ = tuple(sum(q[0][k] for q in quad) / 4 for k in range(3))
            table[cle(c_)] = quad
        perdues = 0
        for p in me.polygons:
            if "corde" not in me.materials[p.material_index].name or "cordage" in me.materials[p.material_index].name:
                continue
            vs = [me.vertices[me.loops[li].vertex_index].co for li in p.loop_indices]
            c_ = [sum(v[k] for v in vs) / len(vs) for k in range(3)]
            quad = table.get(cle(c_))
            if quad is None:
                for dx in (-0.001, 0, 0.001):
                    for dy in (-0.001, 0, 0.001):
                        for dz in (-0.001, 0, 0.001):
                            quad = quad or table.get((round(c_[0] + dx, 3), round(c_[1] + dy, 3), round(c_[2] + dz, 3)))
            if quad is None:
                perdues += 1
                continue
            for li, v in zip(p.loop_indices, vs):
                car.data[li].uv = min(quad, key=lambda q: (q[0] - v).length)[1]
        print("CORDES", ob.name, len(table), "quadrilatères, sans UV propre :", perdues)
    att = me.color_attributes.new("teinte", "BYTE_COLOR", "CORNER")
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    vu = {}
    for f in bm.faces:
        if f.index in vu:
            continue
        mt = me.materials[f.material_index].name if me.materials else ""
        port = ob.name.startswith("port_")
        c_ = f.calc_center_median()
        if port and ("pierre" in mt or "claire" in mt):      # port : teinte à ±8 %, passage usé plus clair au milieu
            t_ = abs(c_.y) / 1.74 if ob.name == "port_quai" else abs(c_.x) / 2.45 if ob.name == "port_chaussee" else 1.0
            v, ch = rnd.uniform(0.8, 0.92) + 0.08 * max(0.0, 1.0 - t_ * t_), rnd.uniform(-0.012, 0.03)
        elif port and "reparation" in mt:      # nez de marche et tasseaux : usés, pas neufs
            v, ch = rnd.uniform(0.66, 0.76), rnd.uniform(0.0, 0.02)
        elif port and "bois" in mt:
            v, ch = rnd.uniform(0.84, 0.97), rnd.uniform(0.0, 0.03)
        elif "pierre" in mt:      # chaque pierre a sa valeur et sa température
            v, ch = rnd.uniform(0.7, 1.0), rnd.uniform(-0.03, 0.06)
        else:
            v, ch = rnd.uniform(0.74, 0.98), rnd.uniform(-0.02, 0.04)
        pile = [f]; vu[f.index] = None
        while pile:
            g = pile.pop(); vu[g.index] = (v + ch, v, v - ch)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in vu:
                        vu[h.index] = None; pile.append(h)
    bm.free()
    for p in me.polygons:
        for li in p.loop_indices:
            att.data[li].color = (*[max(0, min(1, c)) for c in vu[p.index]], 1.0)
    if ob.name.startswith("cabane_couvre"):       # petites pièces : la cuisson d'arêtes les éclaircit trop
        for p in me.polygons:
            for li in p.loop_indices:
                att.data[li].color = [0.84 * c for c in att.data[li].color[:3]] + [1.0]
    if ob.name == "cabane_cheminee":              # suie en dégradé : fond de l'âtre vers le haut, et traînée sur la hotte
        for p in me.polygons:
            for li in p.loop_indices:
                v = me.vertices[me.loops[li].vertex_index].co
                f = 1.0
                if "brique" in me.materials[p.material_index].name:
                    f = 1.0 - 0.72 * max(0.0, min(1.0, (v.z - 0.15) / 0.95)) * math.exp(-(v.x / 0.6) ** 2)
                elif v.y < -0.3 and 1.4 < v.z < 2.95:
                    f = 1.0 - 0.75 * math.exp(-(v.x / 0.3) ** 2) * max(0.0, 1.0 - (v.z - 1.42) / 1.2)
                att.data[li].color = [f * c for c in att.data[li].color[:3]] + [1.0]
    me.color_attributes.active_color = att
    me.color_attributes.render_color_index = me.color_attributes.find("teinte")
    for o in bpy.context.scene.objects:
        o.select_set(False)
    ob.hide_viewport = False; ob.hide_set(False); ob.hide_render = False
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    lum = me.uv_layers.new(name="lumiere")
    me.uv_layers.active = lum
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.008 if len(me.polygons) < 400 else 0.0008)
    bpy.ops.object.mode_set(mode="OBJECT")


def cuire(ob, taille, dossier):
    sc = bpy.context.scene
    img = bpy.data.images.new("lum_" + ob.name, taille, taille); img.colorspace_settings.name = "Non-Color"
    m = bpy.data.materials.new("cuisson_" + ob.name); m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    out, em, ao, geo, sep, bev, dp = N("ShaderNodeOutputMaterial"), N("ShaderNodeEmission"), N("ShaderNodeAmbientOcclusion"), N("ShaderNodeNewGeometry"), N("ShaderNodeSeparateXYZ"), N("ShaderNodeBevel"), N("ShaderNodeVectorMath")
    ao.inputs["Distance"].default_value = 0.4; ao.samples = 16
    bev.inputs["Radius"].default_value = 0.03; bev.samples = 6
    dp.operation = "DOT_PRODUCT"

    def plage(src, a, b, c, d):
        r = N("ShaderNodeMapRange")
        for k, v in zip(("From Min", "From Max", "To Min", "To Max"), (a, b, c, d)):
            r.inputs[k].default_value = v
        nt.links.new(src, r.inputs["Value"])
        return r.outputs["Result"]

    def op(o, a, b):
        x = N("ShaderNodeMath"); x.operation = o
        for k, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                x.inputs[k].default_value = v
            else:
                nt.links.new(v, x.inputs[k])
        return x.outputs[0]

    nt.links.new(geo.outputs["Normal"], sep.inputs[0])
    nt.links.new(bev.outputs["Normal"], dp.inputs[0]); nt.links.new(geo.outputs["Normal"], dp.inputs[1])
    occ = plage(ao.outputs["AO"], 0, 1, 0.5, 1.0)
    haut = plage(sep.outputs["Z"], -1, 1, 0.9, 1.08)
    arete = plage(dp.outputs["Value"], 0.998, 0.9, 0.0, 0.65)
    res = op("MULTIPLY", op("ADD", op("MULTIPLY", occ, haut), arete), 0.5)
    nt.links.new(res, em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs["Surface"])
    tex = N("ShaderNodeTexImage"); tex.image = img
    uv = N("ShaderNodeUVMap"); uv.uv_map = "lumiere"
    nt.links.new(uv.outputs[0], tex.inputs["Vector"]); nt.nodes.active = tex
    anciens = list(ob.data.materials)
    for k in range(len(anciens)):
        ob.data.materials[k] = m
    sc.render.bake.use_selected_to_active = False; sc.render.bake.margin = 3
    bpy.ops.object.bake(type="EMIT")
    px = img.pixels[:]
    moy = sum(px[0::4]) / (len(px) / 4)
    ch = os.path.join(dossier, "kit_%s_lumiere.png" % ob.name)
    img.filepath_raw = ch; img.file_format = "PNG"; img.save()
    for k, a in enumerate(anciens):
        ob.data.materials[k] = a
    # Faces noires : la valeur cuite au centre de chaque face (0,5 = neutre ; sous 0,08, la face est noire à l'écran)
    uvl = ob.data.uv_layers["lumiere"].data
    noires = 0
    modele, ecart = None, 9.0
    liste = []
    for p in ob.data.polygons:
        u = sum(uvl[li].uv[0] for li in p.loop_indices) / len(p.loop_indices)
        v = sum(uvl[li].uv[1] for li in p.loop_indices) / len(p.loop_indices)
        x, y = min(taille - 1, max(0, int(u * taille))), min(taille - 1, max(0, int(v * taille)))
        val = px[(y * taille + x) * 4]
        if abs(val - 0.44) < ecart and p.area > 0.01:
            ecart, modele = abs(val - 0.44), (u, v)
        if val < 0.08 and p.area > 0.002:
            liste.append(p)
    if modele is not None:                    # îlot trop petit pour la cuisson : la face prend une valeur neutre (creux doux)
        for p in liste:
            for li in p.loop_indices:
                uvl[li].uv = modele
        REPRISES[ob.name] = len(liste)
    else:
        noires = len(liste)
    if noires:
        print("FACES NOIRES", ob.name, noires, "sur", len(ob.data.polygons))
    NOIRES[ob.name] = [noires, len(ob.data.polygons)]
    return ch, moy


MATS = {}
NOIRES = {}
CORDES = {}
REPRISES = {}      # faces noires remises à une valeur neutre


def materiau(tuile, piece, lum, tuiles):
    cle = (tuile, piece)
    if cle in MATS:
        return MATS[cle]
    m = bpy.data.materials.new("peint_tuile_%s__%s" % (tuile, piece)); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes.get("Principled BSDF"); b.inputs["Roughness"].default_value = 0.88
    N, L = nt.nodes.new, nt.links.new
    u0, u1, t, l, c = N("ShaderNodeUVMap"), N("ShaderNodeUVMap"), N("ShaderNodeTexImage"), N("ShaderNodeTexImage"), N("ShaderNodeVertexColor")
    u0.uv_map, u1.uv_map, c.layer_name = "carreaux", "lumiere", "teinte"
    t.image = image(os.path.join(tuiles, "tuile_%s.png" % tuile)); l.image = image(lum, True)
    L(u0.outputs[0], t.inputs["Vector"]); L(u1.outputs[0], l.inputs["Vector"])

    def mul(a, bb):
        x = N("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs[0].default_value = 1.0
        L(a, x.inputs[6])
        if hasattr(bb, "node"):
            L(bb, x.inputs[7])
        else:
            x.inputs[7].default_value = bb
        return x.outputs[2]

    k = N("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = 2.0
    L(l.outputs["Color"], k.inputs[0])
    L(mul(mul(mul(t.outputs["Color"], c.outputs["Color"]), (1.12, 1.12, 1.12, 1)), k.outputs[0]), b.inputs["Base Color"])
    MATS[cle] = m
    return m


def peindre(pieces, racine_tex):
    tuiles, dossier = os.path.join(racine_tex, "tuiles"), os.path.join(racine_tex, "kit")
    os.makedirs(dossier, exist_ok=True)
    sc = bpy.context.scene
    moteur = sc.render.engine
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 8
    rnd, vides = random.Random(9), []
    visibles = {o.name: o.hide_render for o in sc.objects}
    for o in sc.objects:
        o.hide_render = True
    for nom, ob in pieces.items():
        preparer(ob, rnd)
        ch, moy = cuire(ob, 2048 if len(ob.data.polygons) > 1500 else 1024 if ob.dimensions.length > 6 else 512, dossier)
        if moy < 0.02:
            vides.append(nom)
        for k in range(len(ob.data.materials)):
            base = ob.data.materials[k].name.replace("argile_", "").split(".")[0]
            ob.data.materials[k] = materiau(TUILES.get(base, "bois"), nom, ch, tuiles)
        ob.hide_render = True
    for n, v in visibles.items():
        if n in sc.objects:
            sc.objects[n].hide_render = v
    sc.render.engine = moteur
    print("PEINTURE %d pièces, cuissons vides : %s" % (len(pieces), vides))
    return vides
