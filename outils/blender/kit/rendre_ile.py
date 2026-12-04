# Rend Enez Hir dans Blender à partir de projet/outils/sortir_ile.gd (ile.ply, batiments.json) et des glb peints du kit.
#   blender.exe --background --factory-startup --python outils/blender/kit/rendre_ile.py -- <dossier_donnees> <dossier_rendus>
import json
import math
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "..", "voilier"))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import rendu  # noqa: E402

D, SORTIE = sys.argv[sys.argv.index("--") + 1:][:2]
os.makedirs(SORTIE, exist_ok=True)
JEU = os.path.join(ICI, "..", "..", "..", "jeux", "carte-dechiree")
TEX = os.path.join(JEU, "projet", "modeles", "kit", "textures")
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
for moteur in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        sc.render.engine = moteur
        break
    except TypeError:
        pass
sc.render.resolution_x, sc.render.resolution_y = 1600, 900
sc.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("ciel"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.62, 0.82, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.75
so = bpy.data.lights.new("soleil", "SUN"); so.energy = 2.6; so.color = (1, 0.94, 0.84); so.angle = 0.02
oo = bpy.data.objects.new("soleil", so); sc.collection.objects.link(oo); oo.rotation_euler = (math.radians(48), 0, math.radians(35))


def mat(nom):
    m = bpy.data.materials.new(nom); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.95
    b.inputs["Specular IOR Level"].default_value = 0.1
    return m, m.node_tree, b


bpy.ops.wm.ply_import(filepath=os.path.join(D, "ile.ply"))
ile = bpy.context.selected_objects[0]
m, nt, b = mat("ile")
a = nt.nodes.new("ShaderNodeAttribute"); a.attribute_name = ile.data.color_attributes[0].name
nt.links.new(a.outputs["Color"], b.inputs["Base Color"])
ile.data.materials.clear(); ile.data.materials.append(m)
m, nt, b = mat("mer"); b.inputs["Base Color"].default_value = (0.03, 0.2, 0.26, 1); b.inputs["Roughness"].default_value = 0.35
bpy.ops.mesh.primitive_plane_add(size=6000, location=(0, 0, 0)); bpy.context.object.data.materials.append(m)
CACHE = {}


def peint(nom):
    if nom in CACHE:
        return CACHE[nom]
    tu, pi = nom[12:].split("__")
    m, nt, b = mat("p_" + nom)
    N, L = nt.nodes.new, nt.links.new
    t = N("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(TEX, "tuile_%s.png" % tu), check_existing=True)
    l = N("ShaderNodeTexImage"); l.image = bpy.data.images.load(os.path.join(TEX, "kit_%s_lumiere.png" % pi.split(".")[0]), check_existing=True)
    l.image.colorspace_settings.name = "Non-Color"
    u0, u1 = N("ShaderNodeUVMap"), N("ShaderNodeUVMap"); u0.uv_map, u1.uv_map = "UVMap", "UVMap.001"
    L(u0.outputs[0], t.inputs[0]); L(u1.outputs[0], l.inputs[0])
    c = N("ShaderNodeAttribute"); c.attribute_name = "Color"
    x = N("ShaderNodeVectorMath"); x.operation = "MULTIPLY"; L(t.outputs[0], x.inputs[0]); L(c.outputs["Color"], x.inputs[1])
    y = N("ShaderNodeVectorMath"); y.operation = "MULTIPLY"; L(x.outputs[0], y.inputs[0]); L(l.outputs[0], y.inputs[1])
    z = N("ShaderNodeVectorMath"); z.operation = "SCALE"; z.inputs["Scale"].default_value = 2.0; L(y.outputs[0], z.inputs[0])
    L(z.outputs[0], b.inputs["Base Color"])
    CACHE[nom] = m
    return m


BAT = json.load(open(os.path.join(D, "batiments.json"), encoding="utf-8"))
for bt in BAT:
    bpy.ops.import_scene.gltf(filepath=os.path.join(JEU, "projet", "modeles", "kit", bt["nom"] + ".glb"))
    M = Matrix.Translation((bt["pos"][0], -bt["pos"][2], bt["pos"][1])) @ Matrix.Rotation(bt["rot"], 4, "Z")
    for o in list(bpy.context.selected_objects):
        if o.type != "MESH":
            continue
        if "_collision" in o.name or "_lod1" in o.name:
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        if o.parent is None:
            o.matrix_world = M @ o.matrix_world
        print("UV", o.name, [u.name for u in o.data.uv_layers], [k.name for k in o.data.color_attributes]) if bt is BAT[0] else None
        for k, mt in enumerate(o.data.materials):
            if mt and mt.name.startswith("peint_tuile_"):
                o.data.materials[k] = peint(mt.name.rsplit(".0", 1)[0])
            o.data.update()
g = lambda x, y, z: (x, -z, y)      # repère Godot → Blender
VUES = (("1_ile_du_large", g(60, 70, 420), g(-10, 12, 0), 30), ("2_village", g(30, 17, 138), g(26, 10, 80), 26), ("3_phare", g(-215, 25, -10), g(-270, 26, -55), 24),
        ("4_chapelle", g(205, 24, -8), g(246, 12, -55), 26), ("5_ile_dessus", g(0, 560, 330), g(0, 0, -10), 40), ("6_depuis_le_quai", g(4, 4.2, 178), g(-10, 14, 60), 22))
for (n, p, c, f) in VUES:
    sc.camera = rendu.camera("c_" + n, p, c, f); sc.camera.data.clip_end = 3000
    sc.render.filepath = os.path.join(SORTIE, n + ".png"); bpy.ops.render.render(write_still=True)
print("ILE rendue")
