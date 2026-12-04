import bpy
from mathutils import Matrix
D="C:/Users/berge/berko/jeux/carte-dechiree/projet/modeles/"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=D+"navire_peint.glb"); bpy.ops.import_scene.gltf(filepath=D+"navire_habillage.glb")
bpy.context.view_layer.update()
M={o:o.matrix_world.copy() for o in bpy.data.objects}
for n in ("grand","misaine","tapecul"): M[bpy.data.objects["serree_"+n]]=M[bpy.data.objects["gui_"+n]]
for o in bpy.data.objects: o.parent=None
for o,m in M.items(): o.matrix_world=m
for o in list(bpy.data.objects):
    if o.type!="MESH": bpy.data.objects.remove(o); continue
    if o.data.shape_keys: o.shape_key_clear()
    if o.data.users>1: o.data=o.data.copy()
    o.data.transform(o.matrix_world); o.matrix_world=Matrix.Identity(4)
    if o.matrix_world.determinant()<0: o.data.flip_normals()
for m in bpy.data.materials:
    if m.node_tree:
        for n in list(m.node_tree.nodes):
            if n.type=="TEX_IMAGE": m.node_tree.nodes.remove(n)
bpy.ops.export_scene.fbx(filepath="C:/Users/berge/navigx-jeux/Carte-dechiree-Unity/Assets/Modeles/navire_complet.fbx",object_types={"MESH"},apply_scale_options="FBX_SCALE_UNITS",axis_forward="-Z",axis_up="Y",bake_space_transform=True,mesh_smooth_type="OFF",use_tspace=True,colors_type="LINEAR",bake_anim=False)
print("NAVIRE ok")
