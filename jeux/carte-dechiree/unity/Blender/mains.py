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
    bpy.context.view_layer.objects.active = ob[0]; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); bpy.ops.object.join(); o = bpy.context.object; o.name = nom
    m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = vox; bpy.ops.object.modifier_apply(modifier="r")
    m = o.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = liss; bpy.ops.object.modifier_apply(modifier="s")
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = dec; bpy.ops.object.modifier_apply(modifier="d")
    bpy.ops.object.shade_smooth(); return o
R = .060
def cercle(a, r): q = math.radians(a); return (math.cos(q) * r, math.sin(q) * r)
def boule(p, r): bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=9, radius=r, location=p)
DOS = {}
def main(): # main forte et exageree : gros doigts separes, phalanges marquees, tendons
    for k in range(4):
        x = (k - 1.5) * .0315; l = (1.0, 1.08, 1.04, .90)[k]; r = (.0172, .0182, .0176, .0158)[k]; A = [160, 160 - 56 * l, 160 - 106 * l, 160 - 148 * l]; P = [(x * (1 + .05 * j),) + cercle(a, R + r * .95) for j, a in enumerate(A)]; DOS[k] = (P, r)
        capsule((x * .70, -.112, -.030), P[0], .027, r * 1.16)
        for j in range(3): capsule(P[j], P[j + 1], r * (1.10 - .08 * j), r * (1.03 - .08 * j))
        for j in (0, 1, 2): boule(P[j], r * (1.20, 1.09, 1.0)[j])
        boule((P[0][0], P[0][1] - .002, P[0][2] + .004), r * .95) # jointure
        capsule((x * .55, -.140, -.018), (P[0][0] * .95, P[0][1] - .006, P[0][2] + .001), .0062, .0075) # tendon
    P = [(-.036, -.112, -.046), (-.074, -.080, -.040), (-.080,) + cercle(215, R + .020), (-.062,) + cercle(262, R + .018)]; DOS[4] = (P, .02)
    capsule(P[0], P[1], .028, .0235); capsule(P[1], P[2], .0215, .0195); capsule(P[2], P[3], .0200, .0165); boule(P[1], .0262); boule(P[2], .0225)
    capsule((.036, -.116, -.034), (.042, -.070, .000), .026, .020); capsule((-.022, -.12, -.036), (.022, -.12, -.036), .030, .030); capsule((0, -.125, -.036), (0, -.20, -.062), .037, .034); capsule((0, -.20, -.062), (0, -.36, -.130), .034, .042)
    boule((.019, -.196, -.046), .0150) # os du poignet
def ongles():
    for k in range(4):
        P, r = DOS[k]; a = math.radians(160 - 140 * (1.0, 1.08, 1.04, .90)[k]); bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=1, location=(P[3][0], math.cos(a) * (R + r * 1.50), math.sin(a) * (R + r * 1.50)), rotation=(a - math.pi / 2, 0, 0), scale=(r * .68, r * .85, r * .30))
    P, r = DOS[4]; bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=1, location=(P[3][0] - .004, P[3][1] - .010, P[3][2] - .010), rotation=(math.radians(55), 0, 0), scale=(.0125, .0150, .0055))
# bras : tubes tailles a la main, plis pinces ; chemise bouffante, poignet fronce, parement et manche du manteau
def ax(t): return np.array([.003 * math.sin(t * 6), -.262 - .46 * t, -.092 - .214 * t])
D_ = np.array([0., -.46, -.214]); D_ /= np.linalg.norm(D_); X_ = np.array([1., 0, 0]); Y_ = np.cross(D_, X_)
def tube_(nom, ta, tb, rayon, nt=90, na=72, lo=0):
    V = []; F = []
    for a_ in range(nt):
        t = ta + (tb - ta) * a_ / (nt - 1)
        for b_ in range(na): q = 2 * math.pi * b_ / na; V.append(tuple(ax(t) + (X_ * math.cos(q) + Y_ * math.sin(q)) * rayon(t, q)))
    for a_ in range(nt - 1):
        for b_ in range(na): F.append((a_ * na + b_, a_ * na + (b_ + 1) % na, (a_ + 1) * na + (b_ + 1) % na, (a_ + 1) * na + b_))
    F += [tuple(range(na - 1, -1, -1)), tuple((nt - 1) * na + b_ for b_ in range(na))]
    me = bpy.data.meshes.new(nom); me.from_pydata(V, [], F); o = bpy.data.objects.new(nom, me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active = o
    for p_ in me.polygons: p_.use_smooth = True
    me.update(); return o
def pince(x, k=.5): return abs(math.sin(x)) ** k - .6
def r_chemise(t, q):
    bou = .009 * math.sin(math.pi * min(1, max(0, t / .42))) ** .8; f = math.exp(-((t - .02) / .07) ** 2)
    return .046 + .012 * t + bou + .0055 * pince(t * 46 + 1.5 * math.sin(q + 1) + .9 * math.sin(q * 2 + t * 9)) + .0035 * pince(t * 27 - 1.2 * math.sin(q + 2.2) + 2) + .0042 * f * math.sin(q * 17)
def r_poignet(t, q): u = (t + .030) / .060; return .0475 + .0040 * math.sin(math.pi * u) ** .5 + .0010 * math.sin(q * 9 + 2) + (.0020 if abs(u - .5) > .36 else 0)
def r_parement(t, q): u = (t - .40) / .16; return .071 + .010 * (1 - u) + .0030 * pince(q * 2.5 + t * 20, .7) + .0045 * math.exp(-((u - .04) / .05) ** 2) + .0030 * math.exp(-((u - .97) / .04) ** 2)
def r_manteau(t, q): return .066 + .016 * (t - .5) + .0070 * pince(t * 34 + 1.6 * math.sin(q + .6)) + .0045 * pince(t * 19 - 1.3 * math.sin(q - 1) + 1) - .0030 * math.exp(-((math.cos(q) - .98) / .012) ** 2)
def r_galon(t, q): u = (t - .418) / .014; return .0835 + .0022 * math.sin(math.pi * u)
def bague():
    bpy.ops.mesh.primitive_torus_add(major_radius=.0228, minor_radius=.0046, major_segments=22, minor_segments=8, location=(-.0158,) + cercle(130, R + .0155), rotation=(math.radians(38), 0, 0))
O = [objet("main", main, .0026, 11, .55), objet("ongles", ongles, .0012, 2, .4), tube_("manche", -.005, .46, r_chemise, 120), tube_("revers", -.030, .030, r_poignet, 24), tube_("parement", .40, .56, r_parement, 40), tube_("manteau", .54, 1.15, r_manteau, 120), tube_("galon", .418, .432, r_galon, 8), objet("bague", bague, .0020, 1, .6)]
COL = {"main": (.62, .30, .17), "ongles": (.80, .52, .40), "manche": (.60, .52, .38), "revers": (.64, .57, .43), "parement": (.42, .20, .035), "manteau": (.014, .115, .115), "galon": (.50, .22, .03), "bague": (.55, .24, .03)}; MAT = {"main": "nav_peau", "ongles": "nav_peau", "manche": "nav_manche_chemise", "revers": "nav_manche_chemise", "parement": "nav_manche_parement", "manteau": "nav_manche_manteau", "galon": "nav_or", "bague": "nav_or"}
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
