# Les objets posés dans les maisons, vus comme dans le jeu : objets_pose.json, glb exportés, même recette de peinture.
# Contrôle : triangles de l'objet qui traversent la maison ou un autre objet, objets qui flottent ; rendus à hauteur d'œil.
#   blender.exe --background --factory-startup --python verif_pose.py -- <racine jeu> <dossier rendus>
import json
import math
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

RAC, REN = sys.argv[sys.argv.index("--") + 1:][:2]
POSE = json.load(open(RAC + "/projet/iles/objets_pose.json"))
TEX = RAC + "/projet/modeles/kit/textures/"
PENCHE = {"maison_longue": (0.6, 0.9), "maison_ell": (1.6, 0.4), "maison_etage": (-2.2, 0.5), "maison_trapue": (2.0, -0.8)}
VUES = {"maison_longue": [((6.2, .5, 1.65), (2.2, 4.6, 1.0)), ((6.2, 2.4, 1.65), (12, 4.6, .9)), ((6.4, .6, 1.65), (6.2, 6, 1.1))],
        "maison_ell": [((3.6, .5, 1.65), (1.0, 3.0, .9)), ((4.6, 1.2, 1.65), (6.4, 7.2, 1.0)), ((-.2, 5.3, 1.65), (-4.5, 5.6, 1.0))],
        "maison_etage": [((4.4, .4, 1.65), (3.0, 5.5, .9)), ((2.6, .5, 5.3), (4.2, 6.5, 4.3)), ((3.2, 6.0, 1.65), (6.2, .4, .6))],
        "maison_trapue": [((3.0, .4, 1.65), (5.3, 4.5, .9)), ((4.4, 1.5, 1.65), (.6, 5.6, .8)), ((2.4, 4.6, 1.65), (5, 1.2, 1.1))]}


def materiaux():
    for mt in bpy.data.materials:
        if not mt.name.startswith("peint_tuile_"):
            continue
        t, p = mt.name[12:].split("__")
        p = p.split(".")[0]
        mt.use_nodes = True
        nt = mt.node_tree; nt.nodes.clear()
        N, L = nt.nodes.new, nt.links.new

        def img(uv, f, non):
            u = N("ShaderNodeUVMap"); u.uv_map = uv
            i = N("ShaderNodeTexImage"); i.image = bpy.data.images.load(TEX + f, check_existing=True)
            if non:
                i.image.colorspace_settings.name = "Non-Color"
            L(u.outputs[0], i.inputs[0])
            return i
        a, b = img("UVMap", "tuile_%s.png" % t, False), img("UVMap.001", "kit_%s_lumiere.png" % p, True)
        c = N("ShaderNodeVertexColor"); c.layer_name = "Color"
        m1 = N("ShaderNodeVectorMath"); m1.operation = "MULTIPLY"; L(a.outputs[0], m1.inputs[0]); L(c.outputs[0], m1.inputs[1])
        m2 = N("ShaderNodeVectorMath"); m2.operation = "SCALE"; L(m1.outputs[0], m2.inputs[0])
        s = N("ShaderNodeMath"); s.operation = "MULTIPLY"; s.inputs[1].default_value = 2.174
        L(b.outputs[0], s.inputs[0]); L(s.outputs[0], m2.inputs["Scale"])
        bs = N("ShaderNodeBsdfPrincipled"); bs.inputs["Roughness"].default_value = .85; L(m2.outputs[0], bs.inputs["Base Color"])
        o = N("ShaderNodeOutputMaterial"); L(bs.outputs[0], o.inputs[0])
        if t == "filet":
            L(a.outputs[1], bs.inputs["Alpha"]); mt.surface_render_method = "DITHERED"
        if t == "flamme":
            L(a.outputs[0], bs.inputs["Emission Color"]); bs.inputs["Emission Strength"].default_value = 2


tot = 0
for mais in PENCHE:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=RAC + "/projet/modeles/kit/%s.glb" % mais)
    ms = [o for o in sc.objects if o.type == "MESH"]
    main = next(o for o in ms if o.name == mais)
    for o in ms:
        if o.name.endswith("_collision") or o.name.endswith("_lod1"):
            o.hide_render = True
    bpy.ops.import_scene.gltf(filepath=RAC + "/projet/modeles/kit/objets_port.glb")
    src = {o.name: o for o in sc.objects if o.type == "MESH" and o.name.startswith("obj_")}
    for o in sc.objects:
        if o not in ms:
            o.hide_render = True
    materiaux()
    print("UV", [u.name for u in main.data.uv_layers], [c.name for c in main.data.color_attributes])
    ded = next((o for o in ms if o.name == mais + "_dedans"), None)
    ms = [o for o in ms if not o.name.endswith("_decor")] + [o for o in ms if o.name.endswith("_decor")]
    if ded:      # le dehors et le dedans ne font qu'un pour le contrôle
        bpy.ops.object.select_all(action="DESELECT"); ded.select_set(True); main.select_set(True); bpy.context.view_layer.objects.active = main
        bpy.ops.object.join()
    bv = BVHTree.FromPolygons([main.matrix_world @ v.co for v in main.data.vertices], [tuple(p.vertices) for p in main.data.polygons])
    faits = []
    for l in POSE[mais]:
        s = src[l[0]]
        o = bpy.data.objects.new("p_" + l[0], s.data); sc.collection.objects.link(o)
        M = Matrix.Rotation(math.radians(l[4]), 4, "Z")
        if l[5]:
            px, py = (math.tan(math.radians(q)) for q in PENCHE[mais])
            M = Matrix(((1, 0, px, 0), (0, 1, py, 0), (0, 0, 1, 0), (0, 0, 0, 1))) @ M
        o.matrix_world = Matrix.Translation((l[1], l[2], l[3])) @ M
        P = [o.matrix_world @ v.co for v in s.data.vertices]
        b2 = BVHTree.FromPolygons(P, [tuple(p.vertices) for p in s.data.polygons])
        ov = bv.overlap(b2)
        if ov:
            fs = {a for a, _ in ov}
            c = sum((main.matrix_world @ main.data.polygons[f].center for f in fs), Vector()) / len(fs)
            print("POSE TRAVERSE %s %s : %d paires, %s, vers %s" % (mais, l[0], len(ov), {main.data.materials[main.data.polygons[f].material_index].name[12:30] for f in fs}, [round(q, 2) for q in c]))
            tot += 1
        bas = min(P, key=lambda p: p.z)
        h = bv.ray_cast(bas + Vector((0, 0, .05)), Vector((0, 0, -1)), 1.0)
        if l[5] == 0 and l[0] not in ("obj_etagere", "obj_couverture", "obj_manteau") and (h[3] is None or h[3] - .05 > .04):
            print("POSE FLOTTE", mais, l, None if h[3] is None else round(h[3] - .05, 3)); tot += 1
        for (n2, b3) in faits:
            if b3.overlap(b2):
                print("POSE OBJETS MELES", mais, l[0], n2); tot += 1
        faits.append((l[0], b2))
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    if not w.node_tree.nodes.get("Background"):
        bg = w.node_tree.nodes.new("ShaderNodeBackground"); bg.name = "Background"
        w.node_tree.links.new(bg.outputs[0], w.node_tree.nodes.new("ShaderNodeOutputWorld").inputs[0])
    w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .6, .7, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .5
    for l in POSE[mais]:
        if l[0] == "obj_lampe":
            la = bpy.data.lights.new("l", "POINT"); la.color = (1, .7, .36); la.energy = 25
            lo = bpy.data.objects.new("l", la); lo.location = (l[1], l[2], l[3] + .5); sc.collection.objects.link(lo)
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 960, 600
    sc.view_settings.view_transform = "Standard"
    for k, (p, c) in enumerate(VUES[mais]):
        cam = bpy.data.cameras.new("c"); cam.lens = 18; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co)
        co.location = p; co.rotation_euler = (Vector(c) - Vector(p)).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
        la = bpy.data.lights.new("v", "POINT"); la.energy = 100; la.shadow_soft_size = .6
        lo = bpy.data.objects.new("v", la); lo.location = Vector(p) + Vector((0, 0, .7)); sc.collection.objects.link(lo)
        sc.render.filepath = "%s/dedans_%s_%d.png" % (REN, mais, k); bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(lo)
print("POSE FIN, défauts :", tot)
