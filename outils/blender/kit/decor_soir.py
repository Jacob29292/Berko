# Maison exportée (glb du jeu, même peinture que le jeu) dans un décor du soir : sol, herbe, chemin, ciel, soleil bas.
#   blender.exe --background --factory-startup --python decor_soir.py -- <racine jeu> <rendus> <prefixe> <glb> <image lumiere>
import math
import random
import sys

import bpy
from mathutils import Matrix, Vector, noise

RAC, REN, PRE, GLB, LUM = sys.argv[sys.argv.index("--") + 1:][:5]
TRAP, ELL, ETA = "trapue" in GLB, "maison_ell" in GLB, "maison_etage" in GLB
BX, BY, PX_ = (7.0, 7.0, 2.7) if TRAP else (8.0, 8.0, 3.7) if "ell" in GLB else (7.0, 7.0, 4.3) if "etage" in GLB else (13.0, 6.0, 5.9)      # emprise, axe de la porte
TUI = RAC + "/blender/textures/tuiles/"
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=GLB)
for o in sc.objects:
    if o.name.endswith("_collision") or o.name.endswith("_lod1"):
        o.hide_render = True
for mt in list(bpy.data.materials):
    if not mt.name.startswith("peint_tuile_"):
        continue
    t = mt.name[12:].split("__")[0]
    mt.use_nodes = True; nt = mt.node_tree; nt.nodes.clear(); N, L = nt.nodes.new, nt.links.new

    def img(uv, f, non):
        u = N("ShaderNodeUVMap"); u.uv_map = uv
        i = N("ShaderNodeTexImage"); i.image = bpy.data.images.load(f, check_existing=True)
        if non:
            i.image.colorspace_settings.name = "Non-Color"
        L(u.outputs[0], i.inputs[0])
        return i
    a, b = img("UVMap", TUI + "tuile_%s.png" % t, False), img("UVMap.001", LUM, True)
    c = N("ShaderNodeVertexColor"); c.layer_name = "Color"
    m1 = N("ShaderNodeVectorMath"); m1.operation = "MULTIPLY"; L(a.outputs[0], m1.inputs[0]); L(c.outputs[0], m1.inputs[1])
    m2 = N("ShaderNodeVectorMath"); m2.operation = "MULTIPLY"; L(m1.outputs[0], m2.inputs[0]); L(b.outputs[0], m2.inputs[1])
    m3 = N("ShaderNodeVectorMath"); m3.operation = "SCALE"; m3.inputs["Scale"].default_value = 2.174; L(m2.outputs[0], m3.inputs[0])
    bs = N("ShaderNodeBsdfPrincipled"); bs.inputs["Roughness"].default_value = .9; bs.inputs["Specular IOR Level"].default_value = .15
    L(m3.outputs[0], bs.inputs["Base Color"])
    if t == "ciel":      # vitres : la pièce est éclairée
        bs.inputs["Emission Color"].default_value = (1, .62, .25, 1); bs.inputs["Emission Strength"].default_value = 1.1
    o = N("ShaderNodeOutputMaterial"); L(bs.outputs[0], o.inputs[0])


def plat(nom, couleur):
    m = bpy.data.materials.new(nom); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*couleur, 1); b.inputs["Roughness"].default_value = 1; b.inputs["Specular IOR Level"].default_value = 0
    return m


def par_sommet(nom, vs, fs, cs, lisse=False):
    m = plat(nom, (1, 1, 1)); n = m.node_tree.nodes.new("ShaderNodeVertexColor"); n.layer_name = "c"
    m.node_tree.links.new(n.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    me = bpy.data.meshes.new(nom); me.from_pydata(vs, [], fs); at = me.color_attributes.new("c", "FLOAT_COLOR", "POINT")
    for k, c in enumerate(cs):
        at.data[k].color = (*c, 1)
    for p in me.polygons:
        p.use_smooth = lisse
    me.materials.append(m); sc.collection.objects.link(bpy.data.objects.new(nom, me))


rnd = random.Random(4)
chem = lambda x, y: abs(x - (PX_ + 0.5 * math.sin(y * 0.35))) if y < -0.5 else 99
haut = lambda x, y: 0.5 * noise.noise(Vector((x * .12, y * .12, 0))) * max(0, min(1, (max(abs(x - 6.5) - 8.5, abs(y - 3) - 5, 0)) / 4)) - (0.06 if chem(x, y) < 1.1 else 0) + max(0, y - 16) * 0.1
n, S = 120, 90
vs, fs, cs = [], [], []
for j in range(n + 1):
    for i in range(n + 1):
        x, y = 6.5 + S * (i / n - .5), 3 + S * (j / n - .5)
        vs.append((x, y, haut(x, y) - 0.03))
        k = noise.noise(Vector((x * .25, y * .25, 3)))
        g = (0.12 + .04 * k, 0.19 + .05 * k, 0.05)
        p = max(0, min(1, (1.5 - chem(x, y) + .4 * noise.noise(Vector((x, y, 1)))) / .5))
        mu = max(0, min(1, 1 - max(-2.2 - x, x - 15.2, -1.5 - y, y - 7.5, -9) / 1.0)) * .6
        p = max(p, mu * (.5 + .5 * k))
        cs.append(tuple(a + (b - a) * p for a, b in zip(g, (0.36, 0.25, 0.14))))
for j in range(n):
    for i in range(n):
        a = j * (n + 1) + i
        fs.append((a, a + 1, a + n + 2, a + n + 1))
par_sommet("sol", vs, fs, cs, True)
vs, fs, cs = [], [], []


def touffe(x, y, h, nb):
    z = haut(x, y) - .03; k = noise.noise(Vector((x * .3, y * .3, 8)))
    for _ in range(nb):
        a = rnd.uniform(0, math.tau); l = h * rnd.uniform(.6, 1.15); w = .02 + .03 * h; d = rnd.uniform(.1, .28) * l
        px, py = x + rnd.gauss(0, .12), y + rnd.gauss(0, .12); s, c = math.sin(a), math.cos(a)
        b = len(vs)
        for (u, q) in ((0, 1), (.5, .75)):
            for sd in (-1, 1):
                vs.append((px + c * d * u * u - s * w * q * sd, py + s * d * u * u + c * w * q * sd, z + l * u))
                cs.append((.07 + .1 * u, .13 + .14 * u + .03 * k, .035 + .03 * u))
        vs.append((px + c * d, py + s * d, z + l)); cs.append((.3 + .08 * k, .36, .09))
        fs.extend([(b, b + 1, b + 3, b + 2), (b + 2, b + 3, b + 4)])


for _ in range(26000):
    x, y = rnd.uniform(-20, 33), rnd.uniform(-17, 26)
    if chem(x, y) < 1.4 or (-1.1 < x < BX + 1.1 and -1.0 < y < BY + 1.0) or (ELL and -5.9 < x < 0 and 2 < y < 9) or (not TRAP and -2 < x < -.5 and 1.6 < y < 4.4):
        continue
    dm = max(-1.1 - x, x - BX - 1.1, -1.0 - y, y - BY - 1.0)
    if noise.noise(Vector((x * .35, y * .35, 2))) < -.12 and dm > .5:
        continue
    touffe(x, y, rnd.uniform(.16, .34) * (1.5 if dm < .5 else 1), 5)
par_sommet("herbe", vs, fs, cs)
mq = plat("mq", (.25, .4, .75))      # repère humain, 1,77 m


def boule(loc, sca):
    bpy.ops.mesh.primitive_uv_sphere_add(location=loc, radius=1)
    o = bpy.context.object; o.scale = sca; o.data.materials.append(mq)
    for p in o.data.polygons:
        p.use_smooth = True


X, Y = (5.4 if TRAP else 6.4 if ELL else 7.0 if ETA else 9.0), -2.4
boule((X, Y, 1.64), (.105, .115, .13)); boule((X, Y, 1.2), (.23, .15, .34))
for s in (-1, 1):
    boule((X + s * .1, Y, .45), (.09, .1, .47)); boule((X + s * .27, Y, 1.08), (.06, .07, .36))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; nt = w.node_tree; nt.nodes.clear(); N, L = nt.nodes.new, nt.links.new
tc, sp, r, bg, ou = N("ShaderNodeTexCoord"), N("ShaderNodeSeparateXYZ"), N("ShaderNodeValToRGB"), N("ShaderNodeBackground"), N("ShaderNodeOutputWorld")
L(tc.outputs["Generated"], sp.inputs[0]); L(sp.outputs[2], r.inputs[0]); L(r.outputs[0], bg.inputs[0]); L(bg.outputs[0], ou.inputs[0])
e = r.color_ramp.elements
e[0].position = 0.0; e[0].color = (1.0, .5, .2, 1); e[1].position = .75; e[1].color = (.07, .16, .42, 1)
for p, c in ((.1, (.98, .62, .36, 1)), (.24, (.55, .45, .55, 1)), (.42, (.22, .3, .58, 1))):
    q = e.new(p); q.color = c
bg.inputs[1].default_value = .95
su = bpy.data.lights.new("soleil", "SUN"); su.color = (1, .78, .52); su.energy = 4.4; su.angle = .02
so = bpy.data.objects.new("soleil", su); so.rotation_euler = Vector((.62, .66, -.36)).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(so)
for p in (((3.2, 3, 2.3),) if TRAP else ((4, 3, 2.3), (9, 3, 2.3))):
    la = bpy.data.lights.new("l", "POINT"); la.energy = 120; la.color = (1, .6, .28)
    lo = bpy.data.objects.new("l", la); lo.location = p; sc.collection.objects.link(lo)
sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 48
sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
sc.view_settings.view_transform = "Standard"
for o in sc.objects:
    if o.name.startswith("battant") and o.type == "MESH" and "collision" not in o.name:
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = Matrix.Rotation(math.radians(-55), 4, "Z").to_quaternion() @ o.rotation_quaternion


def vue(nom, p, c, f):
    cam = bpy.data.cameras.new(nom); cam.lens = f; co = bpy.data.objects.new(nom, cam); sc.collection.objects.link(co)
    co.location = p; co.rotation_euler = (Vector(c) - Vector(p)).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.filepath = "%s/%s_%s.png" % (REN, PRE, nom); bpy.ops.render.render(write_still=True)


if ELL:
    vue("ensemble", (-9.5, -17, 3.4), (2.0, 3, 4.2), 33); vue("est", (19, -14, 2.6), (3.2, 3, 4.2), 33); vue("pres", (8.0, -7.6, 1.75), (4.4, 0, 2.4), 26); vue("nord", (-15, 16, 4.2), (1.0, 4, 3.6), 33)
    sys.exit()
if ETA:
    vue("ensemble", (-7.5, -19, 3.4), (3.4, 3, 5.6), 31); vue("est", (17.5, -15, 2.6), (3.6, 3, 5.6), 31); vue("pres", (8.6, -8.4, 1.75), (4.4, 0, 3.0), 24); vue("nord", (-11, 19, 4.2), (3.2, 4, 5.2), 31)
    sys.exit()
if TRAP:
    vue("ensemble", (-6, -15, 3.2), (2.9, 2.5, 3.9), 33); vue("est", (15.5, -12, 2.4), (3.4, 2.5, 3.9), 33); vue("pres", (6.8, -7.0, 1.75), (3.6, 0, 2.3), 26); vue("nord", (-9, 17, 3.2), (3.0, 3.5, 3.9), 33)
    sys.exit()
vue("ensemble", (-6, -19.5, 3.6), (5.6, 2, 4.3), 33)
vue("est", (23.5, -13, 2.6), (8.0, 2, 4.1), 33)
vue("pres", (10.6, -7.2, 1.75), (7.6, 0, 2.2), 26)
print("DECOR fini")
