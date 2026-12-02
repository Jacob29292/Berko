# Peinture du kit dans le jeu : remplace les matériaux « peint_tuile_<tuile>__<pièce> » par le shader du navire
# (navire/peint.gdshader : tuile sur UV, teinte en couleurs de sommets, lumière cuite sur UV2).
#   KitPeinture.appliquer(modele)
class_name KitPeinture
extends RefCounted

const REMPLACE := {"bois": "style_bois", "bois_mur": "style_bois", "bois_use": "style_meuble", "meuble": "style_meuble", "bois_sol": "style_sol", "ardoise": "style_ardoise", "chaux": "style_chaux", "brique": "style_brique"}
const DOSSIER := "res://modeles/kit/textures/"


static func appliquer(n: Node, cache := {}) -> Dictionary:
	var r := {"surfaces": 0, "materiaux": 0, "manquants": []}
	_parcourir(n, cache, r)
	r["materiaux"] = cache.size()
	return r


static func _parcourir(n: Node, cache: Dictionary, r: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and not String(n.name).ends_with("_collision"):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			var nom := String(m.resource_name) if m else ""
			if not nom.begins_with("peint_tuile_"):
				continue
			if not cache.has(nom):
				cache[nom] = _materiau(nom.substr(12), r)
			mi.set_surface_override_material(s, cache[nom])
			r["surfaces"] += 1
	for e in n.get_children():
		_parcourir(e, cache, r)


static func _materiau(nom: String, r: Dictionary) -> ShaderMaterial:
	var mo := nom.split("__")
	if REMPLACE.has(mo[0]): mo[0] = REMPLACE[mo[0]]      # phare, chapelle, port : mêmes matières peintes que le village
	var m := ShaderMaterial.new(); m.shader = load("res://navire/peint_ajoure.gdshader" if mo[0] == "filet" else "res://navire/peint.gdshader")
	var t := DOSSIER + "tuile_%s.png" % mo[0]
	var l := DOSSIER + "kit_%s_lumiere.png" % mo[1].split(".")[0]
	for f in [t, l]:
		if not ResourceLoader.exists(f):
			r["manquants"].append(f)
	if ResourceLoader.exists(t): m.set_shader_parameter("tuile", load(t))
	var rel := DOSSIER + "tuile_%s_n.png" % mo[0]
	if ResourceLoader.exists(rel):
		m.set_shader_parameter("relief", load(rel)); m.set_shader_parameter("avec_relief", true); m.set_shader_parameter("stylise", true)
	if mo[0] == "pierre" or mo[0] == "pierre_claire":      # gros appareil peint (phare, chapelle, port)
		m.set_shader_parameter("appareil", true); m.set_shader_parameter("stylise", true)
		m.set_shader_parameter("cylindre", mo[1].begins_with("phare"))
	if mo[0] == "style_vitre":
		m.set_shader_parameter("vitre", true); m.set_shader_parameter("rugosite", 0.12); m.set_shader_parameter("stylise", true)
	if ResourceLoader.exists(l):
		m.set_shader_parameter("lumiere", load(l)); m.set_shader_parameter("avec_lumiere", true)
	return m
