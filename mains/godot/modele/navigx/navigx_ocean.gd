# Ajouté par Navigx : l'océan stylisé tout autour du jeu. Ne pas modifier.
#
# Utilisation :
#   var mer := NavigxOcean.creer(self)          # ajoute l'océan au niveau 0 ; il suit la caméra (pas de bord visible)
#   NavigxOcean.creer(self, -0.5, "nuit")       # niveau de l'eau et ambiance : "jour", "soir", "nuit", "tempete"
#   mer.hauteur_a(position)                     # hauteur de l'eau à un endroit (pour faire flotter un tonneau)
# Les couleurs et la force des vagues sont réglables par le créateur (F1, groupe « Océan »).
class_name NavigxOcean
extends MeshInstance3D

const AMBIANCES := {
	"jour": {"profonde": Color(0.02, 0.2, 0.38), "claire": Color(0.1, 0.75, 0.7), "ciel": Color(0.55, 0.75, 0.95), "ecume": Color(0.95, 1, 1), "lueur": 0.4},
	"soir": {"profonde": Color(0.05, 0.12, 0.28), "claire": Color(0.15, 0.55, 0.55), "ciel": Color(0.95, 0.6, 0.4), "ecume": Color(1, 0.92, 0.85), "lueur": 0.5},
	"nuit": {"profonde": Color(0.01, 0.07, 0.12), "claire": Color(0.03, 0.27, 0.32), "ciel": Color(0.14, 0.24, 0.38), "ecume": Color(0.65, 0.88, 0.95), "lueur": 0.65, "fond": Color(0.12, 0.25, 0.28), "rivage": 0.35},
	"tempete": {"profonde": Color(0.02, 0.07, 0.1), "claire": Color(0.15, 0.35, 0.33), "ciel": Color(0.35, 0.4, 0.42), "ecume": Color(0.85, 0.9, 0.9), "lueur": 0.3},
}

var niveau := 0.0
var _mat: ShaderMaterial
var _vagues := 0.6
var _longueur := 18.0


static func creer(parent: Node, niveau_eau := 0.0, ambiance := "jour") -> NavigxOcean:
	var o := NavigxOcean.new()
	o.name = "Ocean"
	o.niveau = niveau_eau
	parent.add_child(o)
	o.appliquer_ambiance(ambiance)
	return o


func _init() -> void:
	# La mer détaillée : un disque en grille polaire (rayon 198 m, plus fine près du centre), puis un anneau large
	# jusqu'à 6 km avec EXACTEMENT les mêmes secteurs : pas de recouvrement ni de couture entre les deux.
	var st0 := SurfaceTool.new()
	st0.begin(Mesh.PRIMITIVE_TRIANGLES)
	var secteurs := 240
	var rs: Array[float] = []
	var r := 0.0
	while r < 198.0:
		rs.append(r)
		r += clampf(0.6 + r * 0.03, 0.6, 3.0)
	rs.append(198.0)
	for k in rs.size() - 1:
		for i in secteurs:
			var a0 := TAU * i / secteurs; var a1 := TAU * (i + 1) / secteurs
			var r0: float = rs[k]; var r1: float = rs[k + 1]
			var p00 := Vector3(cos(a0) * r0, 0, sin(a0) * r0); var p10 := Vector3(cos(a1) * r0, 0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, 0, sin(a0) * r1); var p11 := Vector3(cos(a1) * r1, 0, sin(a1) * r1)
			for v in [p00, p11, p10, p00, p01, p11]:
				st0.set_normal(Vector3.UP); st0.add_vertex(v)
	mesh = st0.commit()
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://navigx/navigx_ocean.gdshader")
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 10.0
	custom_aabb = AABB(Vector3(-200, -3, -200), Vector3(400, 6, 400))
	# Un grand anneau d'eau autour (de 195 m à 6 km), peu détaillé : la mer va jusqu'à l'horizon, même de très haut.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rayons := [198.0, 260.0, 380.0, 600.0, 1000.0, 1800.0, 3200.0, 6000.0]
	for k in rayons.size() - 1:
		for i in secteurs:
			var a0 := TAU * i / secteurs; var a1 := TAU * (i + 1) / secteurs
			var r0: float = rayons[k]; var r1: float = rayons[k + 1]
			var p00 := Vector3(cos(a0) * r0, 0, sin(a0) * r0); var p10 := Vector3(cos(a1) * r0, 0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, 0, sin(a0) * r1); var p11 := Vector3(cos(a1) * r1, 0, sin(a1) * r1)
			for v in [p00, p11, p10, p00, p01, p11]:
				st.set_normal(Vector3.UP); st.add_vertex(v)
	var anneau := MeshInstance3D.new()
	anneau.name = "Large"
	anneau.mesh = st.commit()
	anneau.material_override = _mat
	anneau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(anneau)


func appliquer_ambiance(nom: String) -> void:
	var a: Dictionary = AMBIANCES.get(nom, AMBIANCES["jour"])
	_mat.set_shader_parameter("couleur_profonde", a.profonde)
	_mat.set_shader_parameter("couleur_claire", a.claire)
	_mat.set_shader_parameter("couleur_ciel", a.ciel)
	_mat.set_shader_parameter("couleur_ecume", a.ecume)
	_mat.set_shader_parameter("lueur", a.lueur)
	# Le fond vu à travers l'eau mince : la nuit, il reste dans la palette (pas de bleu clair « piscine »).
	_mat.set_shader_parameter("teinte_fond", a.get("fond", Color(0.75, 0.95, 0.92)))
	_mat.set_shader_parameter("clair_rivage", float(a.get("rivage", 1.0)))
	if nom == "tempete":
		_vagues = 1.6


func _reglage(nom: String, defaut: float, mini: float, maxi: float) -> float:
	var r := get_node_or_null("/root/NavigxReglages")
	return r.valeur("Océan/" + nom, defaut, mini, maxi) if r != null else defaut


func _process(_delta: float) -> void:
	var h := _reglage("Hauteur des vagues", _vagues, 0.0, 3.0)
	_mat.set_shader_parameter("hauteur_vagues", h)
	_mat.set_shader_parameter("vitesse", _reglage("Vitesse", 1.0, 0.0, 3.0))
	_mat.set_shader_parameter("ecume", _reglage("Écume", 1.0, 0.0, 2.0))
	_mat.set_shader_parameter("longueur_vagues", _longueur)
	# L'océan suit la caméra par pas de 2 m (les vagues sont calculées en coordonnées du monde : rien ne saute).
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var c := cam.global_position
		global_position = Vector3(snappedf(c.x, 2.0), niveau, snappedf(c.z, 2.0))
	else:
		global_position.y = niveau


## Hauteur approximative de l'eau à un endroit (vague principale), pour faire flotter des objets.
func hauteur_a(p: Vector3) -> float:
	var h := float(_mat.get_shader_parameter("hauteur_vagues"))
	var k := TAU / _longueur
	var c := sqrt(9.8 / k)
	var t := Time.get_ticks_msec() / 1000.0 * float(_mat.get_shader_parameter("vitesse"))
	var d := Vector2(1.0, 0.3).normalized()
	var r := clampf(h / _longueur * 6.0, 0.0, 0.9) * 0.5
	return niveau + r / k * sin(k * (d.dot(Vector2(p.x, p.z)) - c * t))
