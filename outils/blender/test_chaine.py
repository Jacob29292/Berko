# Test de la chaîne Blender → glTF → Godot (rien d'artistique) : un cube biseauté, déplié (UV), avec une texture
# « peinte » générée (dégradé + taches + bords plus sombres), exporté en .glb.
#   blender.exe --background --factory-startup --python outils/blender/test_chaine.py -- C:/chemin/cube.glb
import math
import random
import sys

import bpy

sortie = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "cube_test.glb"

# Une scène vide.
bpy.ops.wm.read_factory_settings(use_empty=True)

# Le cube, biseauté (modificateur appliqué), déplié.
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.5))
cube = bpy.context.active_object
# L'origine au BAS de l'objet (posé sur le sol dans Godot) : on met le curseur à (0, 0, 0) et l'origine dessus.
bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
cube.name = "CubeTest"
bev = cube.modifiers.new("Biseau", "BEVEL")
bev.width = 0.08
bev.segments = 3
bpy.ops.object.modifier_apply(modifier=bev.name)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.object.shade_smooth()

# La texture « peinte » : 256 × 256, un bois chaud avec des taches et des bords plus sombres (générée, pas de photo).
taille = 256
img = bpy.data.images.new("TexturePeinte", width=taille, height=taille)
random.seed(7)
taches = [(random.random(), random.random(), random.uniform(0.03, 0.12)) for _ in range(40)]
pixels = []
for y in range(taille):
    for x in range(taille):
        u, v = x / taille, y / taille
        r, g, b = 0.62 + 0.08 * math.sin(v * 40.0 + math.sin(u * 7.0) * 2.0), 0.42, 0.24
        for (tx, ty, tr) in taches:
            d = math.hypot(u - tx, v - ty)
            if d < tr:
                f = (1.0 - d / tr) * 0.25
                r, g, b = r - f * 0.3, g - f * 0.2, b - f * 0.1
        bord = min(u, v, 1 - u, 1 - v)
        sombre = 1.0 - 0.35 * max(0.0, 0.08 - bord) / 0.08
        pixels += [r * sombre, g * sombre, b * sombre, 1.0]
img.pixels = pixels
img.pack()

mat = bpy.data.materials.new("MatierePeinte")
mat.use_nodes = True
bsdf = mat.node_tree.nodes.get("Principled BSDF")
tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = img
mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.8
cube.data.materials.append(mat)

bpy.ops.export_scene.gltf(filepath=sortie, export_format="GLB", use_selection=False, export_image_format="AUTO")
print("CHAINE export :", sortie, "sommets :", len(cube.data.vertices), "UV :", len(cube.data.uv_layers))
