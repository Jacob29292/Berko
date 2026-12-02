# Étape 3 — sculpture de l'usure, sur une copie haute définition de chaque pièce du voilier (voilier-fiche.md § 6).
# La copie basse résolution (formes finales) reste intacte : c'est elle qui ira dans le jeu ; la haute définition sert
# à la cuisson (étape 4 : normales, occlusion, courbure) qui guidera la peinture.
#
# Sculpture procédurale, pilotée en Python (pas de pinceau à la main), avec une logique d'usure :
#   - arêtes arrondies partout (biseau fin), davantage là où l'on marche et où les mains passent (matière « usure ») ;
#   - fil du bois en relief léger le long des planches ; bouts de planches fendus (fentes près des abouts) ;
#   - coups et enfoncements dans le bordé, surtout dans le bas de la coque et près de la flottaison (chocs, échouages) ;
#   - planche de réparation plus nette (moins de fil, pas de coups) ; voile : toile froissée légère, coutures en relief.
#   blender.exe --background --factory-startup --python outils/blender/voilier/voilier_sculpture.py -- <voilier_formes.blend> <voilier_sculpte.blend> <dossier_rendus>
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector, noise  # noqa: E402

import rendu  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
source, sortie, dossier = args[0], args[1], args[2]
bpy.ops.wm.open_mainfile(filepath=os.path.abspath(source))
sc = bpy.context.scene

# On ne garde que le voilier (plus de mannequins ni d'eau pour juger la sculpture de près).
for o in list(bpy.data.objects):
    if o.type in ("MESH", "ARMATURE", "EMPTY") and not o.name.startswith("voilier"):
        bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.outliner.orphans_purge(do_recursive=True)

PIECES = ["voilier_coque", "voilier_pont", "voilier_cockpit", "voilier_greement", "voilier_voile", "voilier_gouvernail"]
REGLAGES = {   # biseau (m), subdivisions, fil du bois (m), coups (m)
    "voilier_coque": (0.006, 2, 0.0025, 0.012),
    "voilier_pont": (0.008, 2, 0.002, 0.004),
    "voilier_cockpit": (0.008, 2, 0.002, 0.004),
    "voilier_greement": (0.004, 1, 0.0012, 0.0),
    "voilier_voile": (0.0, 2, 0.0, 0.0),
    "voilier_gouvernail": (0.006, 2, 0.002, 0.006),
}


def copie_hd(nom):
    bas = bpy.data.objects[nom]
    hd = bas.copy()
    hd.data = bas.data.copy()
    hd.name = nom + "_hd"
    sc.collection.objects.link(hd)
    biseau, subdiv, _, _ = REGLAGES[nom]
    if biseau > 0:
        b = hd.modifiers.new("Usure_biseau", "BEVEL")
        b.width = biseau
        b.segments = 2
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(30)
        b.harden_normals = False
    s = hd.modifiers.new("Densite", "SUBSURF")
    s.subdivision_type = "SIMPLE"
    s.levels = s.render_levels = subdiv
    bpy.context.view_layer.objects.active = hd
    for o in sc.objects:
        o.select_set(o == hd)
    for m in list(hd.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    return hd


def materiau_face(ob, f):
    m = ob.data.materials[f.material_index] if f.material_index < len(ob.data.materials) else None
    return m.name if m else ""


def sculpter(hd, nom):
    """Déplace les sommets le long de leur normale : fil du bois, coups, fentes aux abouts, toile froissée."""
    _, _, fil, coups = REGLAGES[nom]
    bm = bmesh.new()
    bm.from_mesh(hd.data)
    bm.verts.ensure_lookup_table()
    bm.normal_update()
    # La matière de chaque sommet (une de ses faces suffit).
    mats = {}
    for f in bm.faces:
        nm = materiau_face(hd, f)
        for v in f.verts:
            mats.setdefault(v.index, nm)
    depl = []
    for v in bm.verts:
        p = v.co
        n = v.normal
        m = mats.get(v.index, "")
        d = 0.0
        if nom == "voilier_voile":
            # Toile : froissé doux en grandes ondes + petites rides le long des laizes.
            d += 0.006 * noise.noise(p * 1.3) + 0.0025 * noise.noise(Vector((p.x * 9, p.y * 2, p.z * 9)))
        else:
            # Fil du bois : stries allongées dans le sens de la planche (Y le long du bateau ; Z pour le mât).
            etire = Vector((p.x * 60, p.y * 3, p.z * 60)) if nom != "voilier_greement" else Vector((p.x * 60, p.y * 60, p.z * 3))
            grain = noise.noise(etire)
            d += fil * grain * (0.35 if "reparation" in m else 1.0)
            # Usure : là où l'on marche et où les mains passent, le bois est creusé et poli (léger creux arrondi).
            if "usure" in m:
                d -= 0.0015 * (0.5 + 0.5 * noise.noise(p * 4.0))
            # Coups dans le bordé : plus nombreux en bas de coque et autour de la flottaison (échouages, chocs).
            if coups > 0 and "reparation" not in m:
                cell = noise.cell(p * 2.2)
                proba = 1.0 if p.z < 0.25 else 0.45
                if cell > 1.0 - 0.08 * proba:
                    d -= coups * (cell - (1.0 - 0.08 * proba)) / (0.08 * proba)
            # Fentes aux bouts des planches : vers l'étrave et le tableau arrière, quelques rainures fines.
            if nom in ("voilier_coque", "voilier_pont") and (p.y > 4.0 or p.y < -4.4):
                fente = abs(math.sin(p.z * 140.0 + noise.noise(p * 8.0) * 3.0))
                if fente < 0.06:
                    d -= 0.004 * (1.0 - fente / 0.06)
        depl.append(n * d)
    for v, dv in zip(bm.verts, depl):
        v.co += dv
    bm.to_mesh(hd.data)
    bm.free()
    hd.data.update()


total_hd = 0
for nom in PIECES:
    hd = copie_hd(nom)
    sculpter(hd, nom)
    t = sum(len(p.vertices) - 2 for p in hd.data.polygons)
    total_hd += t
    print("SCULPTURE", nom, "→", hd.name, t, "triangles")
print("SCULPTURE total haute définition", total_hd, "triangles")

# Rendus avant (formes finales, basse résolution) / après (copie sculptée), mêmes caméras, gros plans sur l'usure.
vues = [
    ("1_hanche_tribord", (2.9, -5.6, 1.1), (1.2, -3.2, 0.6), 35),
    ("2_reparation_flottaison", (3.6, 1.2, 0.4), (1.7, 1.5, 0.2), 30),
    ("3_pont_au_mat", (-0.9, -0.6, 2.0), (0.2, 1.4, 0.4), 28),
    ("4_cockpit_barre", (0.0, -1.2, 2.2), (0.0, -3.4, 0.6), 30),
    ("5_voile_rapiecage", (5.0, -0.5, 5.5), (1.4, -1.7, 6.0), 40),
    ("6_ensemble", (13.5, 17.5, 7.0), (0, 0.6, 4.2), 35),
]
cams = [(n, rendu.camera("gp_" + n, loc, cible, lentille)) for (n, loc, cible, lentille) in vues]
bas = [bpy.data.objects[n] for n in PIECES]
hds = [bpy.data.objects[n + "_hd"] for n in PIECES]
os.makedirs(dossier, exist_ok=True)
for (etat, montrer, cacher) in (("avant", bas, hds), ("apres", hds, bas)):
    for o in montrer:
        o.hide_render = False
    for o in cacher:
        o.hide_render = True
    for nom, cam in cams:
        sc.camera = cam
        sc.render.filepath = os.path.join(dossier, "sculpture_%s_%s.png" % (etat, nom))
        bpy.ops.render.render(write_still=True)
        print("RENDU", sc.render.filepath)
for o in bas + hds:
    o.hide_render = False
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(sortie), compress=True)
print("SCULPTURE fini")
