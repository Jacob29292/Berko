# Remplace les matériaux « peint_tuile_<tuile>[__<pièce>] » du navire exporté par le shader peint (navire/peint.gdshader),
# avec les textures de modeles/navire_textures/ : tuile répétée (UV), lumière peinte (UV2), normales (UV2).
#   Peinture.appliquer(modele)
class_name Peinture
extends RefCounted

const DOSSIER := "res://modeles/navire_textures/"
const KIT := "res://modeles/kit/textures/"
const STYLE := {"bois": "style_bois", "bois_use": "style_meuble", "bois_neuf": "style_meuble", "bois_mat": "style_bardeau"}
const SHADER := preload("res://navire/peint.gdshader")
const AVEC_NORMALES := ["voilier_navire_cabine", "voilier_navire_figure", "canot"]


static func appliquer(n: Node) -> int:
	var cache := {}
	var compte := _parcourir(n, cache)
	print("PEINTURE : %d surfaces peintes, %d matériaux" % [compte, cache.size()])
	return compte


static func _parcourir(n: Node, cache: Dictionary) -> int:
	var c := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m == null or not String(m.resource_name).begins_with("peint_tuile_"):
				continue
			var nom := String(m.resource_name).substr(12)
			if not cache.has(nom):
				cache[nom] = _materiau(nom)
			mi.set_surface_override_material(s, cache[nom])
			c += 1
	for e in n.get_children():
		c += _parcourir(e, cache)
	return c


static func _materiau(nom: String) -> ShaderMaterial:
	var morceaux := nom.split("__")
	var tuile := morceaux[0].split(".")[0]
	var piece := morceaux[1].split(".")[0] if morceaux.size() > 1 else ""
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("stylise", true)
	m.set_shader_parameter("coque", tuile.begins_with("coque_"))
	var chemin := DOSSIER + "tuile_%s.png" % ("coque_blanche" if tuile == "vitre" else tuile)
	if STYLE.has(tuile):      # mêmes bois peints que le village, avec leur relief
		chemin = KIT + "tuile_%s.png" % STYLE[tuile]
		m.set_shader_parameter("relief", load(KIT + "tuile_%s_n.png" % STYLE[tuile])); m.set_shader_parameter("avec_relief", true)
	m.set_shader_parameter("tuile", load(chemin))
	if tuile == "vitre": m.set_shader_parameter("vitre", true); m.set_shader_parameter("rugosite", 0.12)
	if piece != "":
		var court := piece.replace("voilier_navire_", "")
		m.set_shader_parameter("lumiere", load(DOSSIER + "navire_%s_lumiere.png" % court))
		m.set_shader_parameter("avec_lumiere", true)
		if piece in AVEC_NORMALES:
			m.set_shader_parameter("normale", load(DOSSIER + "navire_%s_normal.png" % court))
			m.set_shader_parameter("avec_normale", true)
	if tuile == "toile":
		m.set_shader_parameter("translucide", 0.35)
	if tuile == "metal":
		m.set_shader_parameter("rugosite", 0.55)
	return m
