# Grossit et arrondit les pieces (pierres, poutres, planches, tuiles) des batiments existants : meme plan, memes pieces.
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix
ENT, SOR = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=ENT, colors_type="LINEAR")
R = random.Random(3)
for o in list(bpy.data.objects):
    if o.type != "MESH" or o.name.endswith(("_collision", "_col", "_lod1", "_dedans")) or "carte" in o.name: continue
    me = o.data; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004); bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
    vu = set(); n = 0; BOMBE = []; porte = "battant" in o.name
    for v0 in bm.verts:
        if v0 in vu: continue
        pile = [v0]; isl = []; vu.add(v0)
        while pile:
            v = pile.pop(); isl.append(v)
            for e in v.link_edges:
                w = e.other_vert(v)
                if w not in vu: vu.add(w); pile.append(w)
        if len(isl) < 6 or len(isl) > 600: continue
        mn = Vector([min(v.co[k] for v in isl) for k in range(3)]); mx = Vector([max(v.co[k] for v in isl) for k in range(3)]); d = mx - mn; c = (mn + mx) / 2; q = sorted(d)
        if q[2] > 9 or q[0] < .012 or q[1] > 1.6: continue
        mats = [f.material_index for f in isl[0].link_faces]; nom = me.materials[mats[0]].name if mats and me.materials[mats[0]] else ""
        pierre = "pierre" in nom; vitre = "vitre" in nom or "verre" in nom or "ciel" in nom or "joint" in nom or "chaux" in nom
        if vitre: continue
        if not pierre and q[0] < .065 and q[2] > 1.2: continue  # planchers et bardeaux minces : gardes tels quels
        g = 1.045 if pierre else 1.0; f = [1., 1., 1.]; poutre = not pierre and not porte and q[0] > .085 and q[2] > .9
        for k in range(3):
            if d[k] < q[2] * .55 or pierre: f[k] = g if pierre else (1.36 if poutre and 'bard' not in nom and 'chaume' not in nom else 1 + min(.22, .030 / max(d[k], .02)) if not porte else 1.04)
        a = R.uniform(-.030, .030) if not porte else 0; M = Matrix.Rotation(a if q[2] < 3 else a * .3, 3, Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-1, 1))).normalized())
        if pierre: # pierre bombee : les faces gonflent, les coins rentrent
            fs = {f_ for v in isl for f_ in v.link_faces if len(f_.verts) == 4 and f_.calc_area() > .012}; BOMBE.extend(fs)
        for v in isl: w = v.co - c; v.co = c + M @ Vector((w.x * f[0], w.y * f[1], w.z * f[2]))
        n += 1
    if BOMBE:
        ok = [f_ for f_ in set(BOMBE) if f_.is_valid]; ed = list({e_ for f_ in ok for e_ in f_.edges}); bmesh.ops.subdivide_edges(bm, edges=ed, cuts=1, use_grid_fill=True)
        bm.normal_update()
        for v in bm.verts:
            if len(v.link_faces) == 4 and all(len(f_.verts) == 4 for f_ in v.link_faces) and all(abs(e_.calc_face_angle(9)) < .05 for e_ in v.link_edges): v.co += v.normal * min(.045, .16 * min(e_.calc_length() for e_ in v.link_edges))
    bm.to_mesh(me); bm.free(); me.update()
    if hasattr(me, "has_custom_normals") and me.has_custom_normals:
        bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.mesh.customdata_custom_splitnormals_clear()
    m = o.modifiers.new("b", "BEVEL"); m.width = .042 if not porte else .014; m.segments = 2; m.limit_method = "ANGLE"; m.angle_limit = math.radians(38); m.use_clamp_overlap = True; m.profile = .6
    bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="b")
    for p in o.data.polygons: p.use_smooth = True
    o.data.set_sharp_from_angle(angle=math.radians(48)); print("GROS", o.name, n, len(o.data.polygons))
bpy.ops.export_scene.fbx(filepath=SOR, object_types={"MESH"}, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y", mesh_smooth_type="OFF", use_tspace=False, colors_type="LINEAR", bake_anim=False)
print("GROS OK")
