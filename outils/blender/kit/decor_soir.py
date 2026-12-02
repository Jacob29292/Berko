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
    STY = "--style" in sys.argv
    if not STY:
        bs = N("ShaderNodeBsdfPrincipled"); bs.inputs["Roughness"].default_value = .9; bs.inputs["Specular IOR Level"].default_value = .15
        L(m3.outputs[0], bs.inputs["Base Color"])
        if t == "ciel":      # vitres : la pièce est éclairée
            bs.inputs["Emission Color"].default_value = (1, .62, .25, 1); bs.inputs["Emission Strength"].default_value = 1.1
        o = N("ShaderNodeOutputMaterial"); L(bs.outputs[0], o.inputs[0])
        continue
    import os
    df = N("ShaderNodeBsdfDiffuse")      # blanc : ne sert qu'à lire la lumière (ombres comprises)
    df.inputs[0].default_value = (.8, .8, .8, 1)
    fn = TUI + "tuile_%s_n.png" % t
    if os.path.exists(fn):
        ni = img("UVMap", fn, True); nm = N("ShaderNodeNormalMap"); nm.uv_map = "UVMap"
        L(ni.outputs[0], nm.inputs["Color"]); L(nm.outputs[0], df.inputs["Normal"])
    rgb = N("ShaderNodeShaderToRGB"); L(df.outputs[0], rgb.inputs[0])
    lw = N("ShaderNodeLayerWeight"); lw.inputs[0].default_value = .22
    sep = N("ShaderNodeRGBToBW"); L(rgb.outputs[0], sep.inputs[0])
    ra = N("ShaderNodeValToRGB"); L(sep.outputs[0], ra.inputs[0])      # rampe douce : ombre violette, lumière crème
    e = ra.color_ramp.elements; e[0].position = 0.0; e[0].color = (.16, .13, .27, 1); e[1].position = 1.0; e[1].color = (1.46, 1.38, 1.24, 1)
    for p_, c_ in ((.16, (.36, .30, .46, 1)), (.38, (.74, .64, .62, 1)), (.62, (1.1, 1.0, .88, 1))):
        q_ = e.new(p_); q_.color = c_
    mx = N("ShaderNodeMix"); mx.data_type = "RGBA"; mx.inputs[0].default_value = .62; L(rgb.outputs[0], mx.inputs[6]); L(ra.outputs[0], mx.inputs[7])
    ri = N("ShaderNodeMath"); ri.operation = "MULTIPLY"; L(lw.outputs["Fresnel"], ri.inputs[0]); L(sep.outputs[0], ri.inputs[1])
    ad = N("ShaderNodeVectorMath"); ad.operation = "ADD"; L(mx.outputs[2], ad.inputs[0])
    rc = N("ShaderNodeVectorMath"); rc.operation = "SCALE"; rc.inputs[0].default_value = (.55, .4, .24); L(ri.outputs[0], rc.inputs["Scale"]); L(rc.outputs[0], ad.inputs[1])
    fi = N("ShaderNodeVectorMath"); fi.operation = "MULTIPLY"; L(m3.outputs[0], fi.inputs[0]); L(ad.outputs[0], fi.inputs[1])
    em = N("ShaderNodeEmission"); L(fi.outputs[0], em.inputs[0])
    if t == "ciel":
        em.inputs[0].default_value = (1, .68, .3, 1); nt.links.remove(em.inputs[0].links[0]); em.inputs[1].default_value = 1.5
    if t == "style_vitre":      # reflet : presque pas d'ombre propre
        nt.links.remove(em.inputs[0].links[0]); em.inputs[1].default_value = 1.0
        u_ = N("ShaderNodeUVMap"); u_.uv_map = "UVMap"; sx_ = N("ShaderNodeSeparateXYZ"); L(u_.outputs[0], sx_.inputs[0])
        dx_, dz_ = N("ShaderNodeMath"), N("ShaderNodeMath"); dx_.operation = dz_.operation = "SUBTRACT"
        L(sx_.outputs[0], dx_.inputs[0]); dx_.inputs[1].default_value = 1.05; L(sx_.outputs[1], dz_.inputs[0]); dz_.inputs[1].default_value = 0.75
        di_ = N("ShaderNodeVectorMath"); di_.operation = "LENGTH"; cb_ = N("ShaderNodeCombineXYZ"); L(dx_.outputs[0], cb_.inputs[0]); L(dz_.outputs[0], cb_.inputs[1]); L(cb_.outputs[0], di_.inputs[0])
        rr_ = N("ShaderNodeValToRGB"); L(di_.outputs["Value"], rr_.inputs[0]); e_ = rr_.color_ramp.elements
        e_[0].position = 0.0; e_[0].color = (1.5, .86, .3, 1); e_[1].position = 1.0; e_[1].color = (.2, .04, .035, 1)
        q_ = e_.new(.42); q_.color = (.82, .3, .06, 1)
        fr_ = N("ShaderNodeLayerWeight"); fr_.inputs[0].default_value = .5
        mf_ = N("ShaderNodeMapRange")
        for k_, v_ in zip(("From Min", "From Max", "To Min", "To Max"), (.12, .7, .08, .9)):
            mf_.inputs[k_].default_value = v_
        L(fr_.outputs["Facing"], mf_.inputs["Value"])
        ve_ = N("ShaderNodeMix"); ve_.data_type = "RGBA"; L(mf_.outputs[0], ve_.inputs[0]); L(rr_.outputs[0], ve_.inputs[6]); L(m3.outputs[0], ve_.inputs[7]); L(ve_.outputs[2], em.inputs[0])
    if t == "flamme":
        em.inputs[1].default_value = 2.6
    o = N("ShaderNodeOutputMaterial")
    if t == "filet":
        tr, ms = N("ShaderNodeBsdfTransparent"), N("ShaderNodeMixShader")
        L(a.outputs[1], ms.inputs[0]); L(tr.outputs[0], ms.inputs[1]); L(em.outputs[0], ms.inputs[2]); L(ms.outputs[0], o.inputs[0])
    else:
        L(em.outputs[0], o.inputs[0])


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


STY = "--style" in sys.argv
if STY:      # fumée : bouffées translucides qui montent de la cheminée
    fm = bpy.data.materials.new("fumee"); fm.use_nodes = True; nt = fm.node_tree; nt.nodes.clear()
    o_, em_, tr_, ms_, lw_, pw_ = (nt.nodes.new("ShaderNode" + q) for q in ("OutputMaterial", "Emission", "BsdfTransparent", "MixShader", "LayerWeight", "MapRange"))
    em_.inputs[0].default_value = (.78, .64, .62, 1); lw_.inputs[0].default_value = .5
    for k_, v_ in zip(("From Min", "From Max", "To Min", "To Max"), (0.05, .75, .3, 0)):
        pw_.inputs[k_].default_value = v_
    nt.links.new(lw_.outputs["Facing"], pw_.inputs["Value"]); nt.links.new(pw_.outputs[0], ms_.inputs[0]); nt.links.new(tr_.outputs[0], ms_.inputs[1]); nt.links.new(em_.outputs[0], ms_.inputs[2]); nt.links.new(ms_.outputs[0], o_.inputs[0])
    fm.surface_render_method = "BLENDED"
    for k in range(12):
        u_ = k / 11
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, location=(-1.35 + 3.2 * u_ ** 1.4 + .15 * math.sin(k * 2), 2.8 + 1.0 * u_, 10.0 + 4.6 * u_), radius=.22 + .75 * u_)
        b_ = bpy.context.object; b_.data.materials.append(fm); b_.visible_shadow = False
        for p_ in b_.data.polygons:
            p_.use_smooth = True


def finir(f):
    """Brume de profondeur, halo doux, étalonnage (numpy) : la profondeur vient d'un second rendu."""
    import numpy as np
    md = bpy.data.materials.new("prof"); md.use_nodes = True; nt = md.node_tree; nt.nodes.clear()
    cd, dv, em_, o_ = (nt.nodes.new("ShaderNode" + q) for q in ("CameraData", "Math", "Emission", "OutputMaterial"))
    dv.operation = "DIVIDE"; dv.inputs[1].default_value = 90.0
    nt.links.new(cd.outputs["View Distance"], dv.inputs[0]); nt.links.new(dv.outputs[0], em_.inputs[0]); nt.links.new(em_.outputs[0], o_.inputs[0])
    vl = sc.view_layers[0]; vl.material_override = md
    sc.view_settings.view_transform = "Raw"; s0 = bg.inputs[1].default_value; bg.inputs[1].default_value = 0.0
    cach = [o for o in sc.objects if o.type == "MESH" and o.data.materials and o.data.materials[0] and o.data.materials[0].name == "fumee"]
    for o in cach:
        o.hide_render = True
    sc.render.filepath = f + "_z.png"; bpy.ops.render.render(write_still=True)
    for o in cach:
        o.hide_render = False
    vl.material_override = None; sc.view_settings.view_transform = "Standard"; bg.inputs[1].default_value = s0

    def lire(p):
        i = bpy.data.images.load(p); i.colorspace_settings.name = "Non-Color"
        a = np.array(i.pixels[:], "f4").reshape(i.size[1], i.size[0], 4)[..., :3]; bpy.data.images.remove(i); return a
    c, z = lire(f), lire(f + "_z.png")[..., 0] * 90
    h, w = z.shape
    ciel = z < 0.01
    br = np.where(ciel, 0, np.clip((z - 16) / 75, 0, 1) ** 1.1 * 0.62)[..., None]
    bas = np.linspace(1, 0, h)[:, None, None]
    c = c * (1 - br) + br * (np.array([.96, .72, .52]) * bas + np.array([.66, .56, .68]) * (1 - bas))
    cl = np.clip(c - 0.72, 0, 1) * np.where(ciel, 0.06, 1.0)[..., None]

    def flou(x, r):
        k = np.exp(-np.arange(-2 * r, 2 * r + 1) ** 2 / (2.0 * r * r)); k /= k.sum()
        p_ = np.pad(x, ((2 * r, 2 * r), (2 * r, 2 * r), (0, 0)), "edge")
        p_ = np.apply_along_axis(lambda m: np.convolve(m, k, "valid"), 0, p_)
        return np.apply_along_axis(lambda m: np.convolve(m, k, "valid"), 1, p_)
    pe = cl[:h // 4 * 4, :w // 4 * 4].reshape(h // 4, 4, w // 4, 4, 3).mean((1, 3))
    ha = (flou(pe, 3) * .9 + flou(pe, 11) * 1.1).repeat(4, 0).repeat(4, 1)
    ha = flou(ha, 3) if False else ha
    c[:ha.shape[0], :ha.shape[1]] += ha * np.array([1.0, .82, .6]) * .55
    lum = c.mean(2, keepdims=True)
    c = lum + (c - lum) * 1.1                                         # un peu plus saturé
    c = c * (1 + .06 * (np.clip(lum, 0, 1) - .5) * np.array([1.0, .3, -.8])) + (1 - np.clip(lum * 2.4, 0, 1)) * np.array([.012, .006, .03])
    c = np.clip(c, 0, 1); c = c + .16 * (c * c * (3 - 2 * c) - c)      # contraste doux
    yy, xx = np.mgrid[-1:1:h * 1j, -1:1:w * 1j]
    c *= (1 - .13 * np.clip((xx ** 2 + yy ** 2) - .5, 0, 1.5))[..., None]
    i = bpy.data.images.new("fin", w, h); i.colorspace_settings.name = "Non-Color"
    i.pixels[:] = np.dstack([np.clip(c, 0, 1), np.ones((h, w))]).astype("f4").ravel().tolist(); i.filepath_raw = f; i.file_format = "PNG"; i.save()
    import os
    os.remove(f + "_z.png")


def vue(nom, p, c, f):
    cam = bpy.data.cameras.new(nom); cam.lens = f; co = bpy.data.objects.new(nom, cam); sc.collection.objects.link(co)
    co.location = p; co.rotation_euler = (Vector(c) - Vector(p)).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.filepath = "%s/%s_%s.png" % (REN, PRE, nom); bpy.ops.render.render(write_still=True)
    if STY:
        finir(sc.render.filepath)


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
if "--gros-plans" in sys.argv:
    vue("gp_chaume", (12.5, -7.0, 5.0), (9.6, 0.0, 5.6), 42)
    vue("gp_mur", (16.8, -5.6, 2.0), (13.2, 0.2, 1.5), 34)
    vue("gp_fenetre", (3.7, -4.4, 1.8), (2.0, -0.4, 1.75), 40)
    vue("gp_porte", (5.2, -5.4, 1.7), (5.9, -0.4, 1.5), 34)
    vue("gp_cheminee", (-8.6, -3.4, 6.2), (-1.2, 2.6, 6.6), 38)
print("DECOR fini")
