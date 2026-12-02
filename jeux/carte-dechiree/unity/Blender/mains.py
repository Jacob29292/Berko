# Main droite refermee sur un cylindre (axe X, rayon 0,06), avant-bras vers -Y. Volumes fondus par remaillage.
import bpy, math, sys
import numpy as np
from mathutils import Vector, Matrix
bpy.ops.wm.read_factory_settings(use_empty=True)
SORTIE = sys.argv[sys.argv.index("--") + 1]
def capsule(a, b, ra, rb):
    """Suite de boules serrees entre a et b."""
    a, b = Vector(a), Vector(b); n = max(2, int((b - a).length / (min(ra, rb) * .30)) + 1)
    for i in range(n):
        t = i / (n - 1); bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=9, radius=ra + (rb - ra) * t, location=a + (b - a) * t)
def objet(nom, faire, vox, liss, dec):
    bpy.ops.object.select_all(action="DESELECT"); av = set(bpy.data.objects); faire(); ob = [o for o in bpy.data.objects if o not in av]
    for o in ob: o.select_set(True)
    bpy.context.view_layer.objects.active = ob[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = nom
    m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = vox; bpy.ops.object.modifier_apply(modifier="r")
    m = o.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = liss; bpy.ops.object.modifier_apply(modifier="s")
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = dec; bpy.ops.object.modifier_apply(modifier="d")
    bpy.ops.object.shade_smooth(); return o
R = .060
def cercle(a, r): q = math.radians(a); return (math.cos(q) * r, math.sin(q) * r)
def main():
    for k in range(4):
        x = (k - 1.5) * .0265; l = (1.0, 1.10, 1.06, .88)[k]; r = (.0150, .0158, .0152, .0135)[k]; A = [158, 158 - 58 * l, 158 - 108 * l, 158 - 150 * l]; P = [(x * (1 + .05 * j),) + cercle(a, R + r * .95) for j, a in enumerate(A)]
        capsule((x * .75, -.105, -.030), P[0], .024, r * 1.22)
        for j in range(3): capsule(P[j], P[j + 1], r * (1.14 - .09 * j), r * (1.05 - .10 * j))
        for j in (0, 1): bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=r * (1.28 - .12 * j), location=P[j])
    P = [(-.030, -.100, -.048), (-.058, -.072, -.052), (-.052,) + cercle(262, R + .016), (-.036,) + cercle(318, R + .015)]
    capsule(P[0], P[1], .026, .022); capsule(P[1], P[2], .0205, .0180); capsule(P[2], P[3], .0178, .0150)
    capsule((.030, -.108, -.034), (.036, -.070, .006), .026, .020); capsule((-.02, -.11, -.036), (.02, -.11, -.036), .030, .030); capsule((0, -.115, -.036), (0, -.20, -.066), .031, .029); capsule((0, -.20, -.066), (0, -.32, -.115), .029, .040)
def manche():
    n = 40
    for i in range(n):
        t = i / (n - 1); r = .047 + .020 * t + .0026 * math.sin(t * 23 + .5) + .0018 * math.sin(t * 47 + 1); bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=11, radius=r, location=(.003 * math.sin(t * 14), -.265 - .44 * t, -.092 - .205 * t))
def revers():
    d = Vector((0, -.44, -.205)).normalized()
    for k, r in ((0, .051), (.010, .055), (.034, .056), (.046, .052)): bpy.ops.mesh.primitive_cylinder_add(vertices=26, radius=r, depth=.014, location=Vector((0, -.252, -.086)) + d * k, rotation=d.to_track_quat("Z", "Y").to_euler())
def bague():
    bpy.ops.mesh.primitive_torus_add(major_radius=.0175, minor_radius=.0046, major_segments=22, minor_segments=8, location=(-.0135,) + cercle(128, R + .0155), rotation=(math.radians(38), 0, 0))
O = [objet("main", main, .0034, 5, .55), objet("manche", manche, .0070, 2, .7), objet("revers", revers, .0040, 2, .5), objet("bague", bague, .0020, 1, .6)]
COL = {"main": (.62, .30, .17), "manche": (.56, .46, .32), "revers": (.016, .115, .13), "bague": (.55, .24, .03)}; MAT = {"main": "nav_peau", "manche": "nav_manche", "revers": "nav_manche", "bague": "nav_or"}
for o in O:
    me = o.data; me.materials.clear(); me.materials.append(bpy.data.materials.get(MAT[o.name]) or bpy.data.materials.new(MAT[o.name]))
    while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); u0 = me.uv_layers.new(name="uv0"); u1 = me.uv_layers.new(name="uv1"); co = [v.co.copy() for v in me.vertices]; no = [v.normal.copy() for v in me.vertices]
    from mathutils.bvhtree import BVHTree
    arb = BVHTree.FromPolygons(co, [tuple(p.vertices) for p in me.polygons]); ao = []; dirs = []
    for k in range(24): z = (k + .5) / 24; a = k * 2.39996; rr = math.sqrt(1 - z * z); dirs.append((rr * math.cos(a), rr * math.sin(a), z))
    for p, N in zip(co, no):
        X = N.orthogonal().normalized(); Y = N.cross(X); s = 0
        for d in dirs:
            h = arb.ray_cast(p + N * .001, X * d[0] + Y * d[1] + N * d[2], .05)[3]
            if h is not None: s += 1 - h / .05
        ao.append(1 - s / 24)
    for lp in me.loops:
        i = lp.vertex_index; c = np.array(COL[o.name]); q = co[i]
        if o.name == "main":
            jo = max(math.exp(-((Vector((0,) + cercle(a, R + .016)) - Vector((0, q.y, q.z))).length / .013) ** 2) for a in (158, 98, 48)) if q.y > -.09 else 0; c = c * (1 - .10 * jo) + np.array((.60, .16, .09)) * .28 * jo; c = c * (.90 + .12 * math.sin(q.x * 90) * math.sin(q.y * 60))
        ca.data[lp.index].color = (*c, 0); u0.data[lp.index].uv = (q.y * 4, q.x * 4 + q.z * 4); u1.data[lp.index].uv = (max(.05, ao[i]), .4)
bpy.ops.object.select_all(action="DESELECT")
for o in O: o.select_set(True)
bpy.context.view_layer.objects.active = O[0]; bpy.ops.object.join(); d = bpy.context.object; d.name = "main_d"; d.data.name = "main_d"
g = d.copy(); g.data = d.data.copy(); g.name = "main_g"; g.data.transform(Matrix.Scale(-1, 4, (1, 0, 0))); g.data.flip_normals(); bpy.context.collection.objects.link(g)
print("MAINS", len(d.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=SORTIE.replace(".fbx", ".blend"))
bpy.ops.export_scene.fbx(filepath=SORTIE, object_types={"MESH"}, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y", bake_space_transform=True, mesh_smooth_type="OFF", use_tspace=False, colors_type="LINEAR", bake_anim=False)
