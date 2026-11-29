# Ajouté par Navigx : applique le style du jeu (res://navigx/style.json) à tout ce qui s'affiche :
# matériaux des modèles, soleil, ciel, brouillard, effets de caméra. Même aux objets créés plus tard.
# Ne pas modifier : Navigx le remplace au besoin. Pour changer le style, change style.json.
# Chargé tout seul au lancement (autoload « NavigxStyle »).
extends Node

const STYLISE := preload("res://navigx/navigx_stylise.gdshader")
const CONTOUR := preload("res://navigx/navigx_contour.gdshader")
const CIEL := preload("res://navigx/navigx_ciel.gdshader")

var style := {}
var palette: Array[Color] = []
var _convertis := {}
var _prochain := 0.0
var _environnement: WorldEnvironment
var _soleil: DirectionalLight3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var chemin := "res://navigx/style.json"
	if not FileAccess.file_exists(chemin):
		set_process(false)
		return
	var s = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if typeof(s) != TYPE_DICTIONARY:
		set_process(false)
		return
	style = s
	for h in style.get("palette", []):
		if str(h).is_valid_html_color():
			palette.append(Color.html(str(h)))
	# Laisser la scène se construire, puis tout régler.
	await get_tree().process_frame
	_ambiance()
	_appliquer()


## Une couleur de la palette du jeu (pour les objets et l'interface créés par code).
func couleur(i: int) -> Color:
	if palette.is_empty():
		return Color.GRAY
	return palette[absi(i) % palette.size()]


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if t < _prochain:
		return
	_prochain = t + 0.5
	_appliquer()
	if _environnement == null or not is_instance_valid(_environnement):
		_ambiance()


# ---------------------------------------------------------------- Les matériaux

func _appliquer() -> void:
	if style.is_empty() or str(style.get("rendu", "doux")) == "realiste":
		return
	var racine := get_tree().current_scene
	if racine == null:
		return
	for n in racine.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		# Les petites choses (herbe, fleurs, cailloux) restent sans contour : sinon elles deviennent des taches noires.
		var taille := (mi.get_aabb().size * mi.global_transform.basis.get_scale()).length()
		var petit := taille < 1.2
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m == null or m is ShaderMaterial:
				continue
			var nouveau := _convertir(m, petit)
			if nouveau != m:
				mi.set_surface_override_material(i, nouveau)


func _convertir(m: Material, petit := false) -> Material:
	var cle := [m, petit]
	if _convertis.has(cle):
		return _convertis[cle]
	var n := _convertir_base(m)
	if petit and n is ShaderMaterial and n.next_pass != null:
		n = n.duplicate()
		n.next_pass = null
	_convertis[cle] = n
	return n


func _convertir_base(m: Material) -> Material:
	if _convertis.has(m):
		return _convertis[m]
	if not (m is BaseMaterial3D):
		_convertis[m] = m
		return m
	var b := m as BaseMaterial3D
	# On ne touche qu'aux matériaux ordinaires (pas le transparent, l'eau, les effets, les particules).
	if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED \
			or b.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or b.metallic_specular > 0.7 \
			or b.cull_mode != BaseMaterial3D.CULL_BACK or b.emission_enabled:
		_convertis[m] = m
		return m
	var n := ShaderMaterial.new()
	n.shader = STYLISE
	n.set_shader_parameter("albedo", b.albedo_color)
	if b.albedo_texture != null:
		n.set_shader_parameter("texture_albedo", b.albedo_texture)
		n.set_shader_parameter("a_texture", true)
		n.set_shader_parameter("uv_echelle", Vector2(b.uv1_scale.x, b.uv1_scale.y))
		n.set_shader_parameter("uv_decalage", Vector2(b.uv1_offset.x, b.uv1_offset.y))
	_regler(n)
	if style.get("contour", false):
		var c := ShaderMaterial.new()
		c.shader = CONTOUR
		c.set_shader_parameter("epaisseur", 1.6) # en pixels
		c.set_shader_parameter("couleur", _couleur_contour())
		n.next_pass = c
	_convertis[m] = n
	return n


func _regler(n: ShaderMaterial) -> void:
	var paliers := 0.0
	var douceur := 0.05
	var niveaux := 0.0
	var bord := 0.25
	match str(style.get("rendu", "doux")):
		"toon":
			paliers = 2.0; douceur = 0.02; bord = 0.2
		"plat":
			paliers = 1.0; douceur = 0.45; bord = 0.0
		"retro":
			paliers = 2.0; douceur = 0.01; niveaux = 6.0; bord = 0.0
	n.set_shader_parameter("paliers", paliers)
	n.set_shader_parameter("douceur", douceur)
	n.set_shader_parameter("niveaux", niveaux)
	n.set_shader_parameter("bord", bord)
	n.set_shader_parameter("unifier", clampf(float(style.get("unifier", 0.3)), 0.0, 1.0))
	n.set_shader_parameter("ombre", _couleur_ombre())
	var p := PackedVector3Array()
	for i in 8:
		var c := palette[i] if i < palette.size() else Color.BLACK
		p.append(Vector3(c.r, c.g, c.b))
	n.set_shader_parameter("palette", p)
	n.set_shader_parameter("palette_n", mini(8, palette.size()))


func _couleur_ombre() -> Color:
	match str(style.get("eclairage", "jour")):
		"matin": return Color(0.55, 0.5, 0.65)
		"soir": return Color(0.45, 0.35, 0.55)
		"nuit": return Color(0.12, 0.14, 0.25)
		"interieur": return Color(0.4, 0.35, 0.35)
	return Color(0.75, 0.75, 0.8) if str(style.get("rendu", "")) == "plat" else Color(0.5, 0.52, 0.62)


func _couleur_contour() -> Color:
	var foncee := palette[0] if not palette.is_empty() else Color.BLACK
	for c in palette:
		if c.get_luminance() < foncee.get_luminance():
			foncee = c
	return foncee.lerp(Color.BLACK, 0.6)


# ---------------------------------------------------------------- Le soleil, le ciel, le brouillard

func _ambiance() -> void:
	var racine := get_tree().current_scene
	if racine == null:
		return
	var hauteur := 50.0; var direction := 35.0; var energie := 1.1
	var lumiere := Color(1, 0.96, 0.9); var ciel := Color(0.45, 0.68, 0.95); var horizon := Color(0.82, 0.9, 1); var sol := Color(0.42, 0.42, 0.4)
	match str(style.get("eclairage", "jour")):
		"matin":
			hauteur = 22; direction = 60; energie = 1.0; lumiere = Color(1, 0.86, 0.75); ciel = Color(0.6, 0.75, 0.95); horizon = Color(1, 0.82, 0.72); sol = Color(0.4, 0.38, 0.42)
		"soir":
			hauteur = 14; direction = 250; energie = 1.0; lumiere = Color(1, 0.72, 0.5); ciel = Color(0.38, 0.42, 0.7); horizon = Color(1, 0.6, 0.45); sol = Color(0.3, 0.25, 0.3)
		"nuit":
			hauteur = 40; direction = 200; energie = 0.35; lumiere = Color(0.6, 0.7, 1); ciel = Color(0.04, 0.06, 0.14); horizon = Color(0.1, 0.12, 0.25); sol = Color(0.03, 0.03, 0.06)
		"interieur":
			hauteur = 70; direction = 30; energie = 0.85; lumiere = Color(1, 0.9, 0.78); ciel = Color(0.35, 0.3, 0.28); horizon = Color(0.45, 0.4, 0.35); sol = Color(0.25, 0.22, 0.2)
	# Un soupçon de la palette dans le ciel, pour que tout aille ensemble.
	if not palette.is_empty():
		ciel = ciel.lerp(palette[palette.size() - 1], 0.12)
		horizon = horizon.lerp(palette[0], 0.08)

	# Le soleil : celui de la scène s'il y en a un, sinon un nouveau.
	_soleil = null
	for n in racine.find_children("*", "DirectionalLight3D", true, false):
		_soleil = n
		break
	if _soleil == null:
		_soleil = DirectionalLight3D.new()
		_soleil.name = "Soleil"
		racine.add_child(_soleil)
	_soleil.rotation_degrees = Vector3(-hauteur, direction, 0)
	_soleil.light_color = lumiere
	_soleil.light_energy = energie
	_soleil.shadow_enabled = true

	# Le ciel et l'ambiance.
	_environnement = null
	for n in racine.find_children("*", "WorldEnvironment", true, false):
		_environnement = n
		break
	if _environnement == null:
		_environnement = WorldEnvironment.new()
		_environnement.name = "Ambiance"
		racine.add_child(_environnement)
	var e := _environnement.environment if _environnement.environment != null else Environment.new()
	# Le ciel Navigx : un dégradé aux couleurs de l'éclairage, avec un halo autour du soleil.
	var mat := ShaderMaterial.new()
	mat.shader = CIEL
	mat.set_shader_parameter("haut", ciel)
	mat.set_shader_parameter("horizon", horizon)
	mat.set_shader_parameter("sol", sol)
	mat.set_shader_parameter("soleil", lumiere)
	var sky := Sky.new()
	sky.sky_material = mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9 if str(style.get("eclairage", "")) != "nuit" else 0.5
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = horizon
	e.fog_depth_begin = 60.0 if str(style.get("eclairage", "")) == "interieur" else 35.0
	e.fog_depth_end = 220.0 if str(style.get("eclairage", "")) == "interieur" else 160.0
	e.fog_density = 1.0
	e.fog_sky_affect = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.8 if str(style.get("eclairage", "")) == "nuit" else 0.35
	e.glow_hdr_threshold = 0.95
	e.adjustment_enabled = true
	var rendu := str(style.get("rendu", "doux"))
	e.adjustment_saturation = 1.0 if rendu == "realiste" else (1.05 if rendu == "retro" else 1.12)
	e.adjustment_contrast = 1.12 if rendu == "toon" else 1.06
	_environnement.environment = e
