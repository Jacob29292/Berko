import bpy,sys,os
out=sys.argv[sys.argv.index("--")+1]
for g in sys.argv[sys.argv.index("--")+2:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=g)
    for im in list(bpy.data.images): bpy.data.images.remove(im)
    for m in bpy.data.materials:
        if m.node_tree:
            for n in list(m.node_tree.nodes):
                if n.type=="TEX_IMAGE": m.node_tree.nodes.remove(n)
    f=os.path.join(out,os.path.splitext(os.path.basename(g))[0]+".fbx")
    bpy.ops.export_scene.fbx(filepath=f,object_types={"MESH","EMPTY"},apply_scale_options="FBX_SCALE_UNITS",axis_forward="-Z",axis_up="Y",bake_space_transform=True,mesh_smooth_type="OFF",use_tspace=True,colors_type="LINEAR",add_leaf_bones=False,bake_anim=False,use_custom_props=True)
    print("FBX",f,len(bpy.data.objects))
