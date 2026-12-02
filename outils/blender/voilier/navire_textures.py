# Étape A4 du navire : textures « peintes à la main » (bible § 5), cuites sur les UV de la basse résolution.
#   1. matériau de peinture procédural par pièce : tuiles peintes (outils/blender/peindre_tuiles.py) projetées en boîte
#      à l'échelle du monde (1 tuile = 1 m), zones de couleur (fond rouge sous la flottaison, coque verte, préceinte
#      blanche, bois neuf des réparations, bois usé là où l'on marche), lumière peinte (dessus plus clair) et arêtes
#      éclaircies (usure), le tout multiplié par l'occlusion cuite ;
#   2. cuisson Cycles de la couleur seule (DIFFUSE / COLOR) dans une texture par pièce, sur les UV de cuisson ;
#   3. matériau final de jeu : couleur cuite + carte de normales cuite ; rendus avant/après (argile / peint).
#   blender.exe --background <navire_cuisson.blend> --python outils/blender/voilier/navire_textures.py -- <dossier_textures> <dossier_rendus> [--rapide]
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402

from navire_plan import PONT  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
dossier_tex, dossier_rendus = os.path.abspath(args[0]), os.path.abspath(args[1])
RAPIDE = "--rapide" in args
tuiles = os.path.join(dossier_tex, "tuiles")
os.makedirs(dossier_rendus, exist_ok=True)
sc = bpy.context.scene
PIECES = {"voilier_navire_coque": 2048, "voilier_navire_ponts": 2048, "voilier_navire_cabine": 1024,
          "voilier_navire_figure": 1024, "canot": 512}
if RAPIDE:
    PIECES = {k: 512 for k in PIECES}
IMAGES = {}


def tuile(nom):
    if nom not in IMAGES:
        IMAGES[nom] = bpy.data.images.load(os.path.join(tuiles, "tuile_%s.png" % nom))
    return IMAGES[nom]


def noeud_tuile(nt, nom, coords):
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = tuile(nom)
    t.projection = "BOX"
    t.projection_blend = 0.25
    nt.links.new(coords, t.inputs["Vector"])
    return t.outputs["Color"]


def melange(nt, fac, a, b):
    m = nt.nodes.new("ShaderNodeMix"); m.data_type = "RGBA"; m.blend_type = "MIX"
    nt.links.new(fac, m.inputs[0]) if not isinstance(fac, float) else None
    if isinstance(fac, float):
        m.inputs[0].default_value = fac
    nt.links.new(a, m.inputs[6]); nt.links.new(b, m.inputs[7])
    return m.outputs[2]


def seuil(nt, valeur, bas, haut):
    """0 sous « bas », 1 au-dessus de « haut », fondu entre les deux (bord de zone peint, pas tranché)."""
    r = nt.nodes.new("ShaderNodeMapRange")
    r.inputs["From Min"].default_value = bas
    r.inputs["From Max"].default_value = haut
    r.interpolation_type = "SMOOTHSTEP"
    nt.links.new(valeur, r.inputs["Value"])
    return r.outputs["Result"]


def peinture(nt, piece, nom_mat):
    """Couleur peinte d'une case de matériau, selon la pièce et la matière (nom du matériau d'argile d'origine)."""
    co = nt.nodes.new("ShaderNodeNewGeometry")   # position monde : les pièces enfants de pivots se peignent juste
    obj = co.outputs["Position"]
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(obj, sep.inputs[0])
    z = sep.outputs["Z"]
    if piece.endswith("figure"):
        return noeud_tuile(nt, "goeland", obj)
    if "metal" in nom_mat:
        return noeud_tuile(nt, "metal", obj)
    if "reparation" in nom_mat:
        return noeud_tuile(nt, "bois_neuf", obj)
    if "toile" in nom_mat:
        return noeud_tuile(nt, "toile", obj)
    if piece.endswith("figure"):
        return noeud_tuile(nt, "goeland", obj)
    if piece == "canot":
        # Canot : bordé ocre (couleur d'accent de la bible), intérieur et bancs en bois.
        return melange(nt, 0.75, noeud_tuile(nt, "bois", obj), noeud_tuile(nt, "ocre", obj))
    if "usure" in nom_mat:
        return noeud_tuile(nt, "bois_use", obj)
    if piece.endswith("coque"):
        # Coque : fond rouge sous la flottaison, vert au-dessus, bande blanche à la préceinte ; le pavois reste vert.
        rouge, vert, blanc = noeud_tuile(nt, "fond_rouge", obj), noeud_tuile(nt, "coque_verte", obj), noeud_tuile(nt, "coque_blanche", obj)
        c = melange(nt, seuil(nt, z, 0.02, 0.12), rouge, vert)
        bande = nt.nodes.new("ShaderNodeMath"); bande.operation = "MULTIPLY"
        nt.links.new(seuil(nt, z, PONT - 0.55, PONT - 0.48), bande.inputs[0])
        inv = nt.nodes.new("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 1.0
        nt.links.new(seuil(nt, z, PONT - 0.18, PONT - 0.11), inv.inputs[1])
        nt.links.new(inv.outputs[0], bande.inputs[1])
        return melange(nt, bande.outputs[0], c, blanc)
    return noeud_tuile(nt, "bois", obj)


def lumiere_peinte(nt, couleur):
    """Dessus des formes un peu plus clair, dessous plus sombre (bible § 5.4), arêtes vives éclaircies (usure)."""
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], sep.inputs[0])
    haut = nt.nodes.new("ShaderNodeMapRange")
    haut.inputs["From Min"].default_value = -1.0; haut.inputs["From Max"].default_value = 1.0
    haut.inputs["To Min"].default_value = 0.85; haut.inputs["To Max"].default_value = 1.12
    nt.links.new(sep.outputs["Z"], haut.inputs["Value"])
    m = nt.nodes.new("ShaderNodeMix"); m.data_type = "RGBA"; m.blend_type = "MULTIPLY"; m.inputs[0].default_value = 1.0
    nt.links.new(couleur, m.inputs[6])
    comb = nt.nodes.new("ShaderNodeCombineXYZ")
    for k in ("X", "Y", "Z"):
        nt.links.new(haut.outputs["Result"], comb.inputs[k])
    nt.links.new(comb.outputs[0], m.inputs[7])
    # Arêtes : pointiness (Cycles) → éclaircir les bords saillants.
    arete = nt.nodes.new("ShaderNodeMapRange")
    arete.inputs["From Min"].default_value = 0.52; arete.inputs["From Max"].default_value = 0.62
    arete.inputs["To Max"].default_value = 0.35
    nt.links.new(geo.outputs["Pointiness"], arete.inputs["Value"])
    s = nt.nodes.new("ShaderNodeMix"); s.data_type = "RGBA"; s.blend_type = "SCREEN"
    nt.links.new(arete.outputs["Result"], s.inputs[0])
    nt.links.new(m.outputs[2], s.inputs[6])
    s.inputs[7].default_value = (1.0, 0.95, 0.85, 1.0)
    return s.outputs[2]


def preparer(piece):
    ob = bpy.data.objects[piece]
    for slot in ob.material_slots:
        m = slot.material
        if not m or "_cuit_" not in m.name:
            continue
        nt = m.node_tree
        mix_ao = next(n for n in nt.nodes if n.type == "MIX" and n.blend_type == "MULTIPLY"
                      and any(l.from_node.type == "TEX_IMAGE" for l in n.inputs[7].links))
        for l in list(mix_ao.inputs[6].links):
            nt.links.remove(l)
        couleur = lumiere_peinte(nt, peinture(nt, piece, m.name.split("_cuit_")[0]))
        nt.links.new(couleur, mix_ao.inputs[6])
        mix_ao.inputs[0].default_value = 0.85   # l'occlusion peinte (§ 5.4) : franche dans les creux
    return ob


def cuire_couleur(ob, taille):
    img = bpy.data.images.new("%s_couleur" % ob.name, taille, taille, alpha=False)
    noeuds = []
    for slot in ob.material_slots:
        m = slot.material
        if not m:
            continue
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = img
        uv = m.node_tree.nodes.new("ShaderNodeUVMap"); uv.uv_map = ob.data.uv_layers.active.name
        m.node_tree.links.new(uv.outputs[0], t.inputs["Vector"])
        m.node_tree.nodes.active = t
        noeuds.append((m, t, uv))
    for o in sc.objects:
        o.select_set(False)
    ob.hide_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    sc.render.bake.use_selected_to_active = False
    sc.render.bake.margin = 8
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"})
    chemin = os.path.join(dossier_tex, "navire_%s_couleur.png" % ob.name.replace("voilier_navire_", ""))
    img.filepath_raw = chemin; img.file_format = "PNG"; img.save()
    for m, t, uv in noeuds:
        m.node_tree.nodes.remove(t); m.node_tree.nodes.remove(uv)
    print("COULEUR", ob.name, "→", chemin)
    return img


def materiau_jeu(ob, img_c):
    """Matériau final (celui qu'exporte le glb) : couleur cuite + normales cuites, rien d'autre."""
    nom_p = ob.name.replace("voilier_navire_", "")
    img_n = bpy.data.images.load(os.path.join(dossier_tex, "navire_%s_normal.png" % nom_p))
    img_n.colorspace_settings.name = "Non-Color"
    m = bpy.data.materials.new("peint_" + nom_p); m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.8
    tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = img_c
    nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img_n
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    if ob.name not in ("voilier_navire_coque", "voilier_navire_ponts"):   # voir navire_bake.SANS_NORMALES
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    ob.data.materials.clear()
    ob.data.materials.append(m)


sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 4
cams = [o for o in bpy.data.objects if o.type == "CAMERA" and o.name.startswith("cuisson_")]
for piece in PIECES:
    bpy.data.objects[piece + "_hd"].hide_render = True
    bpy.data.objects[piece].hide_render = False
couleurs = {}
for piece, taille in PIECES.items():
    ob = preparer(piece)
    couleurs[piece] = cuire_couleur(ob, taille)
for piece in PIECES:
    materiau_jeu(bpy.data.objects[piece], couleurs[piece])
# Pièces de coque à part (panneaux de dégâts, mantelets, porte) : dépliées ici, peintes avec la même logique que la
# coque, cuites dans une petite texture chacune (sans occlusion cuite : elles bougent ou s'échangent).
def peindre_piece(ob, piece_ref, taille):
    for o in sc.objects:
        o.select_set(False)
    ob.hide_set(False); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    for slot in ob.material_slots:
        if not slot.material:
            continue
        m = slot.material.copy(); m.name = slot.material.name + "_peint_" + ob.name
        nt = m.node_tree; bsdf = nt.nodes.get("Principled BSDF")
        for l in list(bsdf.inputs["Base Color"].links):
            nt.links.remove(l)
        nt.links.new(lumiere_peinte(nt, peinture(nt, piece_ref, slot.material.name)), bsdf.inputs["Base Color"])
        slot.material = m
    cache_rendu = ob.hide_render
    ob.hide_render = False          # un panneau « troué » caché au repos doit être visible pour la cuisson
    img = cuire_couleur(ob, taille)
    ob.hide_render = cache_rendu
    m = bpy.data.materials.new("peint_" + ob.name); m.use_nodes = True
    b_ = m.node_tree.nodes.get("Principled BSDF"); b_.inputs["Roughness"].default_value = 0.8
    t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = img
    m.node_tree.links.new(t.outputs["Color"], b_.inputs["Base Color"])
    ob.data.materials.clear(); ob.data.materials.append(m)


sc.render.engine = "CYCLES"
for o in list(sc.objects):
    if o.type == "MESH" and (o.name.startswith(("degat_", "mantelet_")) or o.name == "porte_cabine"):
        peindre_piece(o, "voilier_navire_coque" if not o.name.startswith("porte") else "porte", 256)

# Les autres pièces (mâts, vergues, cordages, voiles, roue…) : aplats de la palette (bible § 5.1), sans
# texture pour l'instant ; elles seront dépliées et peintes à leur tour.
APLATS = {"bois": "#8A6A4A", "usure": "#A49E94", "reparation": "#C89B68", "metal": "#3A3D40", "cordage": "#6B5A44",
          "toile": "#EDE4CF", "mannequin": "#6A88A0"}


def lin(h):
    c = [int(h.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c) + (1.0,)


aplats = {}
for k, h in APLATS.items():
    m = bpy.data.materials.new("aplat_" + k); m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = lin(h); b.inputs["Roughness"].default_value = 0.8
    aplats[k] = m
for o in sc.objects:
    if o.type != "MESH" or o.name in PIECES or o.name.endswith("_hd") or o.name.startswith("Eau"):
        continue
    for slot in o.material_slots:
        if slot.material and slot.material.name.startswith("argile_"):
            k = slot.material.name[len("argile_"):].split(".")[0]
            if k in aplats:
                slot.material = aplats[k]
sc.view_settings.view_transform = "Standard"   # couleurs de la palette telles quelles (AgX les délave)
sc.render.engine = "BLENDER_EEVEE"
for cam in cams:
    sc.camera = cam
    sc.render.filepath = os.path.join(dossier_rendus, "%s_4_peint.png" % cam.name)
    bpy.ops.render.render(write_still=True)
    print("RENDU", sc.render.filepath)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(dossier_tex), "navire_peint.blend"), compress=True)

# Export du navire peint (glb) : les pièces cuites sont remises dans leur hiérarchie (la cuisson les avait détachées
# en coordonnées monde), puis tout ce qui est sous « navire » est exporté avec les textures.
PARENTS = {"canot": "pivot_canot"}
for piece in PIECES:
    ob = bpy.data.objects[piece]
    par = bpy.data.objects.get(PARENTS.get(piece, "navire"))
    mw = ob.matrix_world.copy()
    ob.parent = par
    ob.matrix_world = mw
for o in sc.objects:
    o.select_set(False)
pile = [bpy.data.objects["navire"]]
while pile:
    o = pile.pop()
    if not o.name.endswith("_hd"):
        o.hide_set(False)
        o.select_set(True)
    pile += list(o.children)
glb = os.path.join(os.path.dirname(dossier_tex), "navire_peint.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_extras=True, export_morph=True,
                          export_animations=False, export_image_format="AUTO")
print("EXPORT", glb)
print("TEXTURES NAVIRE finies")
