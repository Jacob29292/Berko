# Rendus de contrôle du voilier (EEVEE, en --background) : argile grise + occlusion ambiante, le mannequin Quaternius
# pour l'échelle, un plan d'eau translucide à la flottaison, et 5 vues : profil, 3/4 avant, 3/4 arrière, dessus,
# hauteur de joueur sur le pont. Plus une silhouette noire sur blanc (profil) pour le test de lisibilité.
import math
import os

import bpy
from mathutils import Vector

import coque

MANNEQUIN = os.path.join(os.path.dirname(__file__), "..", "..", "..", "jeux", "carte-dechiree", "projet",
                         "animations", "quaternius", "UAL1_Standard.glb")

TONS = {
    "bois": (0.42, 0.405, 0.38),
    "reparation": (0.56, 0.51, 0.43),   # planche neuve : plus claire, plus chaude
    "usure": (0.52, 0.51, 0.49),        # là où l'on marche, où les cordes frottent : plus clair, plus lisse
    "toile": (0.56, 0.55, 0.52),
    "cordage": (0.26, 0.245, 0.22),
    "metal": (0.2, 0.21, 0.22),
    "boiserie": (0.55, 0.3, 0.22),
    "pierre": (0.56, 0.5, 0.48),       # granit rose (bible : #C99A8A / #8E6C66)
    "ardoise": (0.3, 0.33, 0.37),
    "verre": (0.15, 0.18, 0.2),
    "ciel": (0.55, 0.68, 0.74),        # vitre de jour
    "dallage": (0.3, 0.28, 0.25),      # sols de pierre foncée
    "claire": (0.72, 0.69, 0.62),      # pierre taillée claire : colonnes, autel, tombeau
    "mousse": (0.3, 0.36, 0.2),
    "laiton": (0.6, 0.46, 0.2),
    "corde": (0.36, 0.28, 0.19),
    "chaume": (0.45, 0.38, 0.25),
    "chaume_sec": (0.55, 0.47, 0.3),
    "bardeau": (0.4, 0.34, 0.28),
    "vitre": (0.5, 0.55, 0.62),
    "feuille": (0.2, 0.32, 0.12),
    "feuille_claire": (0.34, 0.46, 0.16),
    "fleur": (0.75, 0.3, 0.32),
    "fleur_jaune": (0.85, 0.68, 0.25),
    "terre": (0.36, 0.27, 0.18),
    "filet_tas": (0.3, 0.28, 0.2),
    "filet": (0.3, 0.28, 0.2),
    "flamme": (0.9, 0.7, 0.35),
    "joint": (0.2, 0.19, 0.18),        # mortier en creux
    "chaux": (0.78, 0.75, 0.68),       # murs hauts chaulés
    "meuble": (0.4, 0.3, 0.2),
    "brique": (0.2, 0.15, 0.12),
    "cendre": (0.45, 0.43, 0.41),
    "suie": (0.08, 0.075, 0.07),
    "sol": (0.3, 0.27, 0.24),          # planchers     # encadrements, corniches, poteaux d'angle : peints (rouge brique en jeu)
    "mannequin": (0.42, 0.52, 0.62),
}


def scene_vide():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    for moteur in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = moteur
            break
        except TypeError:
            pass
    sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
    sc.render.film_transparent = False
    try:
        sc.eevee.taa_render_samples = 48
    except AttributeError:
        pass
    sc.view_settings.view_transform = "Standard"
    monde = bpy.data.worlds.new("Monde")
    monde.use_nodes = True
    fondn = monde.node_tree.nodes.get("Background")
    fondn.inputs["Color"].default_value = (0.78, 0.82, 0.86, 1.0)
    fondn.inputs["Strength"].default_value = 0.45
    sc.world = monde
    soleil = bpy.data.lights.new("Soleil", "SUN")
    soleil.energy = 3.0
    soleil.angle = math.radians(6)
    so = bpy.data.objects.new("Soleil", soleil)
    so.rotation_euler = (math.radians(50), math.radians(-12), math.radians(35))
    sc.collection.objects.link(so)
    return sc


def materiaux_argile():
    mats = {}
    for nom, c in TONS.items():
        m = bpy.data.materials.new("argile_" + nom)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        bsdf.inputs["Roughness"].default_value = 0.85 if nom != "usure" else 0.6
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = 0.4
        rng = nt.nodes.new("ShaderNodeMapRange")
        rng.inputs["To Min"].default_value = 0.2
        nt.links.new(ao.outputs["AO"], rng.inputs["Value"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        mix.inputs[6].default_value = (*c, 1.0)
        nt.links.new(rng.outputs["Result"], mix.inputs[7])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        mats[nom] = m
    return mats


def eau(r=14.0):
    me = bpy.data.meshes.new("Eau")
    me.from_pydata([(-r, -r, 0), (r, -r, 0), (r, r, 0), (-r, r, 0)], [], [(0, 1, 2, 3)])
    ob = bpy.data.objects.new("Eau", me)
    bpy.context.scene.collection.objects.link(ob)
    m = bpy.data.materials.new("eau")
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.18, 0.42, 0.5, 1.0)
    b.inputs["Alpha"].default_value = 0.45
    b.inputs["Roughness"].default_value = 0.2
    try:
        m.surface_render_method = "BLENDED"
    except AttributeError:
        m.blend_method = "BLEND"
    me.materials.append(m)
    return ob


def mannequin(position, rotation_z, mats, nom, action="Idle_Loop", assise=None):
    """Importe le mannequin et pose ses pieds à la position donnée (action : la pose, ex. « Sitting_Idle_Loop »).
    Retourne sa hauteur (m)."""
    avant = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(MANNEQUIN))
    nouveaux = [o for o in bpy.data.objects if o not in avant]
    racines = [o for o in nouveaux if o.parent is None]
    # Une pose de repos (debout, bras le long du corps) si l'animation existe.
    for o in nouveaux:
        if o.type == "ARMATURE" and o.animation_data is not None:
            for nom_action in (action, "Idle_Loop"):
                act = bpy.data.actions.get(nom_action)
                if act is not None:
                    try:
                        o.animation_data.action = act
                        if hasattr(o.animation_data, "action_suggested_slot") and act.slots:
                            o.animation_data.action_slot = act.slots[0]
                    except Exception as e:
                        print("pose :", e)
                    break
    bpy.context.scene.frame_set(1)
    for o in nouveaux:
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(mats["mannequin"])
    bpy.context.view_layer.update()
    # Hauteur mesurée sur le maillage déformé (la boîte englobante d'un maillage à squelette est celle du repos).
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in nouveaux:
        if o.type == "MESH":
            ev = o.evaluated_get(dg)
            me = ev.to_mesh()
            pts += [ev.matrix_world @ v.co for v in me.vertices]
            ev.to_mesh_clear()
    zs = sorted(p.z for p in pts)
    zmin, zmax = zs[int(len(zs) * 0.002)], zs[int(len(zs) * 0.998)]   # quelques sommets égarés sous les pieds
    hauteur = zmax - zmin
    for r in racines:
        if r.rotation_mode == "QUATERNION":   # l'import glTF tourne en quaternion : rotation_euler serait ignorée
            e = r.rotation_quaternion.to_euler()
            r.rotation_mode = "XYZ"
            r.rotation_euler = e
        r.rotation_euler.z += rotation_z
        r.location += Vector(position) - Vector((0, 0, zmin))
        r.name = nom + "_" + r.name
    if assise is not None:
        # Assis : le bassin (os « pelvis » / « hips ») au-dessus du banc, 0,1 m au-dessus de l'assise.
        bpy.context.view_layer.update()
        arm = next((o for o in nouveaux if o.type == "ARMATURE"), None)
        os_bassin = next((b for b in arm.pose.bones if any(k in b.name.lower() for k in ("pelvis", "hips"))), None) if arm else None
        if os_bassin is not None:
            tete = arm.matrix_world @ os_bassin.head
            cible = Vector((assise[0], assise[1], assise[2] + 0.1))
            for r in racines:
                r.location += cible - tete
            print("ASSIS", nom, "os", os_bassin.name)
    print("MANNEQUIN", nom, "hauteur %.2f m" % hauteur)
    return hauteur


def camera(nom, loc, cible, lentille=50.0, ortho=None):
    cd = bpy.data.cameras.new(nom)
    cd.lens = lentille
    cd.clip_end = 200
    if ortho:
        cd.type = "ORTHO"
        cd.ortho_scale = ortho
    co = bpy.data.objects.new(nom, cd)
    bpy.context.scene.collection.objects.link(co)
    co.location = loc
    d = Vector(cible) - Vector(loc)
    co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return co


def rendre_tout(dossier, prefixe):
    """Les vues de contrôle + la silhouette, en PNG : <dossier>/<prefixe>_<vue>.png. Mêmes caméras pour l'ancien et
    le nouveau voilier (cadrées pour le plus grand) ; les vues à la 1re personne sont prises à 1,65 m des yeux."""
    os.makedirs(dossier, exist_ok=True)
    sc = bpy.context.scene
    s_mat = coque.s_de(coque.MAT_Y)
    y0c, y1c, dxc = coque.COCKPIT
    s_pont = coque.s_de(coque.MAT_Y - 1.6)
    x_pont = -(coque.largeur_pont(s_pont) - 0.45)
    yeux_pont = (x_pont, coque.MAT_Y - 1.6, coque.pont_z(s_pont) + 0.035 + YEUX)
    yeux_barre = (dxc - 0.25, BARRE_Y(), coque.SOLE_Z + YEUX_ASSIS)
    vues = [
        ("1_profil", camera("profil", (30, 0.9, 5.4), (0, 0.9, 5.4), ortho=22.5)),
        ("2_trois_quarts_avant", camera("av", (13.5, 17.5, 7.0), (0, 0.6, 4.2), 35)),
        ("3_trois_quarts_arriere", camera("ar", (-12.0, -17.5, 7.5), (0, -0.4, 4.0), 35)),
        ("4_dessus", camera("dessus", (0, 1.0, 40), (0, 1.0, 0), ortho=15.5)),
        ("5_premiere_personne_sur_le_pont", camera("pont", yeux_pont, (0.3, coque.Y_AVANT + 1.5, yeux_pont[2] - 0.55), 20)),
        ("6_premiere_personne_a_la_barre", camera("barre", yeux_barre, (-0.25, coque.MAT_Y, coque.SOLE_Z + 0.75), 20)),
    ]
    vues[3][1].rotation_euler = (0.0, 0.0, math.radians(90))   # vue de dessus : le bateau couché, l'étrave à droite
    barre = [d for o in sc.objects if o.name.startswith("mannequin_barre") for d in [o] + list(o.children_recursive)]
    for nom, cam in vues:
        for o in barre:   # la vue « à la barre » est prise par ses yeux
            o.hide_render = nom.startswith("6_")
        sc.camera = cam
        sc.render.filepath = os.path.join(dossier, "%s_%s.png" % (prefixe, nom))
        bpy.ops.render.render(write_still=True)
        print("RENDU", sc.render.filepath)
    # Silhouette noire sur blanc (profil, sans eau ni mannequin).
    noir = bpy.data.materials.new("silhouette")
    noir.use_nodes = True
    nt = noir.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL":
            nt.nodes.remove(n)
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (0, 0, 0, 1)
    nt.links.new(em.outputs[0], nt.nodes.get("Material Output").inputs["Surface"])
    caches = []
    for o in sc.objects:
        if o.type in ("MESH", "ARMATURE") and not o.name.startswith(("voilier", "blocage")):
            o.hide_render = True
            caches.append(o)
    vl = bpy.context.view_layer
    vl.material_override = noir
    sc.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (1, 1, 1, 1)
    sc.world.node_tree.nodes.get("Background").inputs["Strength"].default_value = 1.0
    sc.camera = vues[0][1]
    sc.render.filepath = os.path.join(dossier, "%s_7_silhouette.png" % prefixe)
    bpy.ops.render.render(write_still=True)
    print("RENDU", sc.render.filepath)
    vl.material_override = None
    for o in caches:
        o.hide_render = False


YEUX = 1.65


def _maillage_monde(o, dg):
    ev = o.evaluated_get(dg)
    me = ev.to_mesh()
    v = [ev.matrix_world @ x.co for x in me.vertices]
    f = [tuple(pl.vertices) for pl in me.polygons]
    ev.to_mesh_clear()
    return v, f


def traversees(prefixe_mannequin):
    """Nombre de paires de triangles qui se croisent entre un mannequin et le bateau (0 = rien ne traverse)."""
    from mathutils.bvhtree import BVHTree
    dg = bpy.context.evaluated_depsgraph_get()
    bateau = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith(("voilier", "blocage"))]
    m = [d for o in bpy.context.scene.objects if o.name.startswith(prefixe_mannequin)
         for d in [o] + list(o.children_recursive)
         if d.type == "MESH" and not d.hide_render and "Icosphere" not in d.name]   # l'icosphère est une forme d'os cachée
    n = 0
    for mo in m:
        tm = BVHTree.FromPolygons(*_maillage_monde(mo, dg))
        for b in bateau:
            n += len(tm.overlap(BVHTree.FromPolygons(*_maillage_monde(b, dg))))
    return n


def poser_sans_traverser(nom, pas=0.01, maxi=0.25):
    """Monte le mannequin cm par cm jusqu'à ce qu'il ne traverse plus rien (assis : les fesses sur le banc)."""
    racines = [o for o in bpy.context.scene.objects if o.name.startswith(nom) and o.parent is None]
    monte = 0.0
    while traversees(nom) > 0 and monte < maxi:
        for r in racines:
            r.location.z += pas
        monte += pas
        bpy.context.view_layer.update()
    n = traversees(nom)
    print("TRAVERSEES", nom, n, "(monté de %.2f m)" % monte)
    return n


def mise_en_scene(mats):
    """Eau + 5 mannequins de 1,77 m : deux côte à côte sur le passavant tribord, au mât (ils doivent pouvoir s'y
    croiser), un à la barre, deux autres assis-debout dans le cockpit (trois personnes y tiennent)."""
    eau()
    s_mat = coque.s_de(coque.MAT_Y - 0.15)
    z_pont = coque.pont_z(s_mat) + 0.035
    w = coque.largeur_pont(s_mat)
    h1 = mannequin((0.16 + 0.35, coque.MAT_Y - 0.15, z_pont), math.radians(180), mats, "mannequin_pont_a")  # (rotation 0 = regard vers l'arrière, -Y)
    mannequin((max(0.16 + 0.35 + 0.1, w - 0.084 - 0.3), coque.MAT_Y + 0.15, z_pont), 0.0, mats, "mannequin_pont_b")
    y0c, y1c, dxc = coque.COCKPIT
    # Trois personnes dans le cockpit, assises sur les bancs (tournées vers l'axe, les pieds sur le plancher) ;
    # celle de la barre, sur le banc tribord à l'arrière, la barre à portée de main.
    banc_x = dxc - 0.25
    siege = coque.SOLE_Z + 0.43
    h2 = mannequin((banc_x, BARRE_Y(), coque.SOLE_Z), math.radians(270), mats, "mannequin_barre", "Sitting_Idle_Loop",
                   assise=(banc_x, BARRE_Y(), siege))
    mannequin((-banc_x, y1c - 0.5, coque.SOLE_Z), math.radians(90), mats, "mannequin_cockpit_0", "Sitting_Idle_Loop",
              assise=(-banc_x, y1c - 0.5, siege))
    mannequin((-banc_x, y0c + 0.95, coque.SOLE_Z), math.radians(90), mats, "mannequin_cockpit_1", "Sitting_Idle_Loop",
              assise=(-banc_x, y0c + 0.95, siege))
    bpy.context.view_layer.update()
    for nom in ("mannequin_pont_a", "mannequin_pont_b"):   # debout : les semelles posées 1 cm au-dessus du pont
        for o in bpy.context.scene.objects:
            if o.name.startswith(nom) and o.parent is None:
                o.location.z += 0.01
    bpy.context.view_layer.update()
    total = sum(poser_sans_traverser(n) for n in ("mannequin_barre", "mannequin_cockpit_0", "mannequin_cockpit_1"))
    for n in ("mannequin_pont_a", "mannequin_pont_b"):   # debout : le pont est bombé, on remonte de quelques cm au plus
        total += poser_sans_traverser(n, maxi=0.08)
    print("TRAVERSEES total", total)
    return h1, h2


def BARRE_Y():
    """Assis à l'arrière du banc tribord, à hauteur de la poignée de la barre."""
    return coque.COCKPIT[0] + 0.85


YEUX_ASSIS = 1.3   # au-dessus du plancher, pour une personne assise sur le banc
