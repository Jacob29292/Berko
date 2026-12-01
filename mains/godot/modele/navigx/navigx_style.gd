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
var _variantes := {}
var _dossiers_textures := {}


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


## Rend un objet (et tout ce qu'il contient) à moitié invisible, en trame fine : 0 = normal, 1 = invisible.
## Pour voir le joueur derrière une maison. Ne jamais utiliser « transparency » pour ça (ça bave et ça floute).
func estomper(noeud: Node, quantite: float) -> void:
	var q := snappedf(clampf(quantite, 0.0, 1.0), 0.1)
	var liste: Array = noeud.find_children("*", "MeshInstance3D", true, false)
	if noeud is MeshInstance3D:
		liste.append(noeud)
	for mi: MeshInstance3D in liste:
		if mi.mesh == null or float(mi.get_meta("navigx_fondu", 0.0)) == q:
			continue
		mi.set_meta("navigx_fondu", q)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if q >= 0.95 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.material_override != null or mi.has_meta("navigx_mat_o"):
			if not mi.has_meta("navigx_mat_o"):
				mi.set_meta("navigx_mat_o", mi.material_override)
			var base_o: Material = mi.get_meta("navigx_mat_o")
			mi.material_override = base_o if q <= 0.0 else _version_estompee(base_o, q)
			continue
		for i in mi.mesh.get_surface_count():
			var cle := "navigx_mat_%d" % i
			if not mi.has_meta(cle):
				mi.set_meta(cle, mi.get_active_material(i))
			var base: Material = mi.get_meta(cle)
			mi.set_surface_override_material(i, base if q <= 0.0 else _version_estompee(base, q))


var _estompes := {}

func _version_estompee(m: Material, q: float) -> Material:
	if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null or not ((m as ShaderMaterial).shader.code.contains("fondu")):
		return m
	var cle := [m, q]
	if _estompes.has(cle):
		return _estompes[cle]
	var n := (m as ShaderMaterial).duplicate() as ShaderMaterial
	n.set_shader_parameter("fondu", q)
	if n.next_pass is ShaderMaterial:
		n.next_pass = (n.next_pass as ShaderMaterial).duplicate()
		(n.next_pass as ShaderMaterial).set_shader_parameter("fondu", q)
	_estompes[cle] = n
	return n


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

## Une 2e passe (liseré de lune, NavigxLumiere.contour) survit à la conversion au shader peint.
func _garder_passe(avant: Material, apres: Material) -> Material:
	if apres != avant and avant != null and avant.next_pass != null and apres != null and apres.next_pass == null:
		apres = apres.duplicate()
		apres.next_pass = avant.next_pass
	return apres


func _appliquer() -> void:
	if style.is_empty() or str(style.get("rendu", "doux")) == "realiste":
		return
	var racine := get_tree().current_scene
	if racine == null:
		return
	for n in racine.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.has_meta("navigx_garder"):
			continue   # navigx_garder : le jeu garde ce matériau tel quel (une lampe qui brille, par exemple)
		# Les petites choses (herbe, fleurs, cailloux) restent sans contour : sinon elles deviennent des taches noires.
		var taille := (mi.get_aabb().size * mi.global_transform.basis.get_scale()).length()
		var petit := taille < 1.2
		# Un material_override passe avant tout le reste : on le convertit lui aussi.
		if mi.material_override != null:
			if not (mi.material_override is ShaderMaterial):
				var mo: Material = mi.material_override
				mi.material_override = _garder_passe(mo, _convertir(mo, petit))
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m == null or m is ShaderMaterial:
				continue
			if m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture == null and not _convertis.has(m):
				_retrouver_texture(m as BaseMaterial3D, _dossier_modele(mi))
			var nouveau := _garder_passe(m, _convertir(m, petit))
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
	# Le feuillage découpé (alpha scissor) et les faces doubles sont stylisés aussi ; on ne touche pas
	# au vrai transparent (eau, vitres, effets), aux particules, au métal ni à ce qui brille.
	var decoupe := b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	if (b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and not decoupe) or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED \
			or b.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or b.metallic_specular > 0.7 \
			or b.cull_mode == BaseMaterial3D.CULL_FRONT or _brille(b):
		_convertis[m] = m
		return m
	var deux_faces := b.cull_mode == BaseMaterial3D.CULL_DISABLED
	var n := ShaderMaterial.new()
	n.shader = _variante(decoupe, deux_faces)
	if decoupe:
		n.set_shader_parameter("coupe", b.alpha_scissor_threshold if b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.5)
	n.set_shader_parameter("albedo", b.albedo_color)
	n.set_shader_parameter("a_couleurs", b.vertex_color_use_as_albedo)
	if b.albedo_texture != null:
		n.set_shader_parameter("texture_albedo", b.albedo_texture)
		n.set_shader_parameter("a_texture", true)
		n.set_shader_parameter("uv_echelle", Vector2(b.uv1_scale.x, b.uv1_scale.y))
		n.set_shader_parameter("uv_decalage", Vector2(b.uv1_offset.x, b.uv1_offset.y))
	_regler(n)
	# Les écorces et le bois rougissent sous un soleil chaud : on leur enlève un peu de couleur.
	var nom := b.resource_name.to_lower()
	if ["bark", "trunk", "tronc", "ecorce", "écorce", "wood", "bois", "log"].any(func(x): return nom.contains(x)):
		n.set_shader_parameter("desature", 0.6 if str(style.get("eclairage", "jour")) in ["soir", "matin"] else 0.2)
	# Les écorces de la bibliothèque sont rouge-brun : on retire du rouge (vert et bleu ≥ rouge) pour un vrai brun.
	if ["bark", "trunk", "tronc", "ecorce", "écorce"].any(func(x): return nom.contains(x)):
		n.set_shader_parameter("albedo", b.albedo_color * Color(0.55, 0.62, 0.58))
	if style.get("contour", false) and not decoupe and not deux_faces:
		var c := ShaderMaterial.new()
		c.shader = CONTOUR
		c.set_shader_parameter("epaisseur", 1.6) # en pixels
		c.set_shader_parameter("couleur", _couleur_contour())
		n.next_pass = c
	_convertis[m] = n
	return n


## Vraie lumière émise ? (L'import FBX allume souvent une émission noire : ça ne compte pas.)
func _brille(b: BaseMaterial3D) -> bool:
	if not b.emission_enabled:
		return false
	return b.emission_texture != null or b.emission.get_luminance() * b.emission_energy_multiplier > 0.02


## Le shader du style, en version feuillage découpé et/ou deux faces au besoin.
func _variante(decoupe: bool, deux_faces: bool) -> Shader:
	if not decoupe and not deux_faces:
		return STYLISE
	var cle := [decoupe, deux_faces]
	if _variantes.has(cle):
		return _variantes[cle]
	var code := STYLISE.code
	if deux_faces:
		code = code.replace("render_mode specular_disabled;", "render_mode specular_disabled, cull_disabled;")
	if decoupe:
		code = code.replace("uniform vec2 uv_decalage = vec2(0.0);", "uniform vec2 uv_decalage = vec2(0.0);\nuniform float coupe = 0.5;")
		code = code.replace("\tROUGHNESS = 1.0;", "\tROUGHNESS = 1.0;\n\tALPHA = t.a * albedo.a;\n\tALPHA_SCISSOR_THRESHOLD = coupe;")
	var sh := Shader.new()
	sh.code = code
	_variantes[cle] = sh
	return sh


# ---------------------------------------------------------------- Les textures oubliées par l'import FBX
# L'import FBX de Godot laisse parfois les matériaux sans texture (arbres tout blancs), même quand les
# images sont juste à côté du fichier. On les retrouve par le nom du matériau.

const _SUFFIXES_COULEUR := ["_c", "_col", "_color", "_colour", "_albedo", "_diffuse", "_basecolor", "_base_color", "_d"]
const _SUFFIXES_AUTRES := ["_normal", "_n", "_nrm", "_rough", "_roughness", "_metal", "_metallic", "_ao", "_height", "_emission", "_emissive", "_mask", "_spec", "_specular", "_orm", "_disp"]


func _dossier_modele(n: Node) -> String:
	var p := n
	while p != null:
		var f := p.scene_file_path
		if f != "" and f.get_extension().to_lower() in ["fbx", "obj", "glb", "gltf", "blend", "dae"]:
			return f.get_base_dir()
		p = p.get_parent()
	return ""


func _cle_nom(nom: String) -> String:
	var r := ""
	for ch in nom.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			r += ch
	return r


## Les images couleur d'un dossier : clé du nom (sans suffixe) → chemin. Le « _C » (couleur) passe avant le masque blanc.
func _textures_du_dossier(dossier: String) -> Dictionary:
	if _dossiers_textures.has(dossier):
		return _dossiers_textures[dossier]
	var r := {}
	var prio := {}
	for f in DirAccess.get_files_at(dossier):
		var fichier := f.trim_suffix(".import").trim_suffix(".remap")
		var ext := fichier.get_extension().to_lower()
		if not ext in ["png", "jpg", "jpeg", "tga", "webp"]:
			continue
		var base := fichier.get_basename().to_lower()
		var rang := 1
		var ignorer := false
		for s in _SUFFIXES_AUTRES:
			if base.ends_with(s):
				ignorer = true
		if ignorer:
			continue
		for s in _SUFFIXES_COULEUR:
			if base.ends_with(s):
				base = base.trim_suffix(s)
				rang = 2
				break
		var cle := _cle_nom(base)
		if cle == "" or prio.get(cle, 0) >= rang:
			continue
		r[cle] = dossier.path_join(fichier)
		prio[cle] = rang
	_dossiers_textures[dossier] = r
	return r


func _retrouver_texture(b: BaseMaterial3D, dossier: String) -> void:
	if dossier == "" or b.resource_name == "":
		return
	var textures := _textures_du_dossier(dossier)
	if textures.is_empty():
		return
	var nom := _cle_nom(b.resource_name)
	for s in ["material", "mat", "mtl"]:
		if nom.ends_with(s) and nom.length() > s.length() + 2:
			nom = nom.trim_suffix(s)
	var choix := ""
	if textures.has(nom):
		choix = textures[nom]
	else:
		# Le nom le plus long qui contient l'autre (« LeavesNormalTree » ↔ « Leaves_NormalTree_C »).
		var meilleur := 0
		for cle in textures:
			if cle.length() >= 4 and (nom.contains(cle) or cle.contains(nom)) and cle.length() > meilleur:
				meilleur = cle.length()
				choix = textures[cle]
	if choix == "" or not ResourceLoader.exists(choix):
		return
	var tex := load(choix) as Texture2D
	if tex == null:
		return
	b.albedo_texture = tex
	if b.albedo_color.v < 0.05:
		b.albedo_color = Color.WHITE
	# Feuilles, herbe, fleurs : découpées, visibles des deux côtés (une image sans transparence n'est pas coupée).
	var n := b.resource_name.to_lower()
	if ["leaf", "leave", "feuill", "foliage", "grass", "herbe", "flower", "fleur", "plant", "bush", "fern"].any(func(m): return n.contains(m)):
		b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		b.alpha_scissor_threshold = 0.4
		b.cull_mode = BaseMaterial3D.CULL_DISABLED
	print("NAVIGX: texture retrouvée pour « %s » : %s" % [b.resource_name, choix])


func _regler(n: ShaderMaterial) -> void:
	var paliers := 0.0
	var douceur := 0.05
	var niveaux := 0.0
	var bord := 0.25
	var pinceau := 0.0
	match str(style.get("rendu", "doux")):
		"toon":
			paliers = 2.0; douceur = 0.02; bord = 0.2
		"plat":
			paliers = 1.0; douceur = 0.45; bord = 0.0
		"retro":
			paliers = 2.0; douceur = 0.01; niveaux = 6.0; bord = 0.0
		"peint":
			paliers = 2.0; douceur = 0.22; bord = 0.35; pinceau = 1.0
	n.set_shader_parameter("paliers", paliers)
	n.set_shader_parameter("pinceau", pinceau)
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
		"soir": return Color(0.42, 0.39, 0.5)
		"nuit": return Color(0.12, 0.14, 0.25)
		"interieur": return Color(0.4, 0.35, 0.35)
	match str(style.get("rendu", "")):
		"plat": return Color(0.75, 0.75, 0.8)
		"peint": return Color(0.42, 0.46, 0.66)  # ombres colorées (bleu-violet), comme peintes
	return Color(0.5, 0.52, 0.62)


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
	var hauteur := 48.0; var direction := 125.0; var energie := 1.15
	var lumiere := Color(1, 0.96, 0.9); var ciel := Color(0.45, 0.68, 0.95); var horizon := Color(0.82, 0.9, 1); var sol := Color(0.42, 0.42, 0.4)
	match str(style.get("eclairage", "jour")):
		"matin":
			hauteur = 22; direction = 60; energie = 1.0; lumiere = Color(1, 0.86, 0.75); ciel = Color(0.6, 0.75, 0.95); horizon = Color(1, 0.82, 0.72); sol = Color(0.4, 0.38, 0.42)
		"soir":
			hauteur = 14; direction = 250; energie = 1.0; lumiere = Color(1, 0.72, 0.5); ciel = Color(0.38, 0.42, 0.7); horizon = Color(1, 0.6, 0.45); sol = Color(0.3, 0.25, 0.3)
		"nuit":
			# Nuit claire et bleue (pas noire) : on doit voir où on va, la lune éclaire tout.
			# La lune garde un peu la couleur des matières (bible artistique) : lumière moins bleue qu'avant.
			hauteur = 28; direction = 200; energie = 0.55; lumiere = Color(0.72, 0.8, 1); ciel = Color(0.03, 0.07, 0.17); horizon = Color(0.14, 0.24, 0.38); sol = Color(0.03, 0.05, 0.08)
		"interieur":
			hauteur = 70; direction = 30; energie = 0.85; lumiere = Color(1, 0.9, 0.78); ciel = Color(0.35, 0.3, 0.28); horizon = Color(0.45, 0.4, 0.35); sol = Color(0.25, 0.22, 0.2)
	# Un soupçon de la palette dans le ciel, pour que tout aille ensemble.
	if not palette.is_empty():
		ciel = ciel.lerp(palette[palette.size() - 1], 0.12)
		horizon = horizon.lerp(palette[0], 0.08)

	# Le soleil : celui de la scène s'il y en a un, sinon un nouveau.
	_soleil = null
	for n in racine.find_children("*", "DirectionalLight3D", true, false):
		if n.has_meta("navigx_pas_soleil"):
			continue   # la lumière de contour des personnages (NavigxLumiere) n'est pas la lune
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
	_appliquer_qualite_ombres()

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
	mat.set_shader_parameter("nuit", 1.0 if str(style.get("eclairage", "jour")) == "nuit" else 0.0)
	mat.set_shader_parameter("nuages", 0.55)
	var sky := Sky.new()
	sky.sky_material = mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	var ecl := str(style.get("eclairage", "jour"))
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Moins de lumière ambiante au matin, au soir et la nuit : sinon tout a l'air d'être en plein midi.
	e.ambient_light_energy = {"jour": 0.6, "matin": 0.7, "soir": 0.6, "nuit": 0.5, "interieur": 0.8}.get(ecl, 0.9)
	e.ambient_light_color = horizon.lerp(Color(0.5, 0.5, 0.55), 0.65) # pas trop rose : sinon tout ce qui est à l'ombre vire au mauve
	e.ambient_light_sky_contribution = 0.75 if ecl == "jour" else (1.0 if ecl == "interieur" else 0.55)
	if ecl == "soir":
		_soleil.light_energy = 1.25
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = horizon
	# La brume de distance monte doucement jusqu'à l'horizon (perspective atmosphérique) : la mer lointaine se fond dans
	# le ciel au lieu de s'arrêter sur une ligne nette ou de devenir un aplat clair à 160 m.
	e.fog_depth_begin = 60.0 if str(style.get("eclairage", "")) == "interieur" else 50.0
	e.fog_depth_end = 220.0 if str(style.get("eclairage", "")) == "interieur" else 1500.0
	e.fog_depth_curve = 0.6
	e.fog_density = 1.0
	e.fog_sky_affect = 0.15   # un voile monte aussi sur le bas du ciel : mer et ciel se fondent à l'horizon
	if ecl == "nuit":
		NavigxLumiere.reglages_nuit(e)   # brume plus dense au loin et dans les creux, ombres bleu-violet (jamais noires)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# En plein jour, la lumière dépasse vite le blanc : on garde de la marge, sinon les couleurs claires deviennent blanches.
	if ecl == "jour":
		e.tonemap_white = 3.0
	# Occlusion ambiante : les creux et les jonctions s'assombrissent, le relief des bâtiments ressort (règle VOLUME).
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 2.2
	e.ssao_power = 1.4
	e.ssao_light_affect = 0.15
	e.glow_enabled = true
	# La nuit, seules les vraies sources (lampes, lune) brillent : un seuil bas teinte toute l'image.
	e.glow_intensity = 0.5 if str(style.get("eclairage", "")) == "nuit" else 0.35
	e.glow_hdr_threshold = 1.2 if str(style.get("eclairage", "")) == "nuit" else 0.95
	e.adjustment_enabled = true
	var rendu := str(style.get("rendu", "doux"))
	e.adjustment_saturation = 1.0 if rendu == "realiste" else (1.05 if rendu == "retro" else 1.12)
	e.adjustment_contrast = 1.12 if rendu == "toon" else 1.06
	# Une teinte d'ensemble selon l'heure (ombres mauves et lumière chaude au coucher de soleil).
	var teinte := {
		"matin": [Color(0.04, 0.02, 0.06), Color(0.53, 0.48, 0.5), Color(1, 0.96, 0.92)],
		"soir": [Color(0.04, 0.01, 0.07), Color(0.54, 0.49, 0.46), Color(1, 0.95, 0.86)],
		"nuit": [Color(0.0, 0.01, 0.05), Color(0.4, 0.45, 0.6), Color(0.85, 0.9, 1)],
	}
	if teinte.has(ecl) and rendu != "realiste":
		var g := Gradient.new()
		g.set_color(0, teinte[ecl][0])
		g.set_color(1, teinte[ecl][2])
		g.add_point(0.5, teinte[ecl][1])
		var gt := GradientTexture1D.new()
		gt.gradient = g
		e.adjustment_color_correction = gt
		_degrade_heure = g
	else:
		e.adjustment_color_correction = null
		_degrade_heure = null
	_correction_sans = e.adjustment_color_correction
	_environnement.environment = e
	_etalonnage(e)
	_appliquer_qualite_ombres()


# ---------------------------------------------------------------- L'étalonnage (embellit tout le jeu)
# Courbe en S douce, saturation +12 % protégée sur les tons chair et les rouges forts, ombres un peu sarcelle,
# hautes lumières un peu chaudes (moins si la couleur est déjà chaude : la cabane ne devient pas plus orange),
# vignette très douce, grain presque invisible, perspective atmosphérique. F3 : avec / sans (pour comparer).
# Réglages : style.json → "etalonnage": {"contraste", "saturation", "teinte_ombres", "teinte_lumieres", "vignette",
# "grain", "brume"} ; "etalonnage": false pour l'enlever. Option de lancement : --sans-etalonnage.
var _degrade_heure: Gradient
var _correction_sans: Texture
var _lut: ImageTexture3D
var _ecran_etalonnage: ColorRect
var etalonnage_actif := true


func _etalonnage(e: Environment) -> void:
	var reglages = style.get("etalonnage", {})
	if reglages is bool and not reglages:
		etalonnage_actif = false
		return
	if not (reglages is Dictionary):
		reglages = {}
	if OS.get_cmdline_user_args().has("--sans-etalonnage"):
		etalonnage_actif = false
	_lut = _table_etalonnage(reglages)
	# Perspective atmosphérique : le brouillard prend la couleur du ciel au loin, les premiers plans ressortent.
	e.fog_aerial_perspective = float(reglages.get("brume", 0.9))   # la brume prend la couleur du ciel derrière : pas de ligne à l'horizon
	if _ecran_etalonnage == null:
		var couche := CanvasLayer.new()
		couche.layer = -5                     # au-dessus du monde 3D, sous l'interface
		couche.name = "Etalonnage"
		add_child(couche)
		_ecran_etalonnage = ColorRect.new()
		_ecran_etalonnage.set_anchors_preset(Control.PRESET_FULL_RECT)
		_ecran_etalonnage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = load("res://navigx/navigx_etalonnage.gdshader")
		_ecran_etalonnage.material = m
		couche.add_child(_ecran_etalonnage)
	var mat := _ecran_etalonnage.material as ShaderMaterial
	mat.set_shader_parameter("vignette", float(reglages.get("vignette", 0.16)))
	mat.set_shader_parameter("grain", float(reglages.get("grain", 0.012)))
	_basculer_etalonnage(etalonnage_actif)


func _basculer_etalonnage(oui: bool) -> void:
	etalonnage_actif = oui
	if _environnement != null and _environnement.environment != null:
		_environnement.environment.adjustment_color_correction = _lut if oui else _correction_sans
		_environnement.environment.adjustment_enabled = true
	if _ecran_etalonnage != null:
		(_ecran_etalonnage.material as ShaderMaterial).set_shader_parameter("actif", oui)


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev as InputEventKey).keycode == KEY_F3 and _lut != null:
		_basculer_etalonnage(not etalonnage_actif)


## La table de couleurs 3D (24³) : entrée = couleur affichée (0-1), sortie = couleur étalonnée.
func _table_etalonnage(r: Dictionary) -> ImageTexture3D:
	var n := 24
	var contraste := float(r.get("contraste", 0.12))
	var saturation := float(r.get("saturation", 0.12))
	var t_ombres: Color = Color(str(r.get("teinte_ombres", "#e6f5f7")))      # sarcelle très pâle
	var t_lum: Color = Color(str(r.get("teinte_lumieres", "#fff4e2")))       # crème chaud très pâle
	var noir: Color = Color(str(r.get("point_noir", "#080813")))           # le noir le plus profond : bleu-violet très foncé
	var images: Array[Image] = []
	for bz in n:
		var img := Image.create(n, n, false, Image.FORMAT_RGB8)
		for gy in n:
			for rx in n:
				var c := Color(float(rx) / (n - 1), float(gy) / (n - 1), float(bz) / (n - 1))
				# D'abord la teinte de l'heure (le dégradé qu'avait déjà l'ambiance), canal par canal.
				if _degrade_heure != null:
					c = Color(_degrade_heure.sample(c.r).r, _degrade_heure.sample(c.g).g, _degrade_heure.sample(c.b).b)
				var l := clampf(c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722, 0.0, 1.0)
				# Courbe en S douce autour du milieu.
				var ls := clampf(l + contraste * (l - 0.5) * (1.0 - absf(2.0 * l - 1.0)) * 2.0, 0.0, 1.0)
				var k := ls / maxf(l, 0.0001)
				c = Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0), clampf(c.b * k, 0.0, 1.0))
				# Saturation, protégée sur les tons chair et les rouges déjà forts.
				var mx := maxf(c.r, maxf(c.g, c.b))
				var rouge := clampf((c.r - maxf(c.g, c.b)) / maxf(mx, 0.0001) * 2.0, 0.0, 1.0)
				var chair := clampf(1.0 - absf(c.h - 0.07) / 0.06, 0.0, 1.0) * clampf(c.s * 3.0, 0.0, 1.0)
				var sat := saturation * (1.0 - maxf(rouge, chair))
				var lc := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
				c = Color(clampf(lc + (c.r - lc) * (1.0 + sat), 0.0, 1.0), clampf(lc + (c.g - lc) * (1.0 + sat), 0.0, 1.0), clampf(lc + (c.b - lc) * (1.0 + sat), 0.0, 1.0))
				# Ombres un peu sarcelle, lumières un peu chaudes (moins si déjà chaudes).
				var w_o := 1.0 - smoothstep(0.0, 0.35, ls)
				var chaud := clampf((c.r - c.b) / maxf(mx, 0.0001) * 1.5, 0.0, 1.0)
				var w_l := smoothstep(0.45, 1.0, ls) * (1.0 - chaud)
				c = Color(c.r * lerpf(1.0, t_ombres.r, w_o) * lerpf(1.0, t_lum.r, w_l),
					c.g * lerpf(1.0, t_ombres.g, w_o) * lerpf(1.0, t_lum.g, w_l),
					c.b * lerpf(1.0, t_ombres.b, w_o) * lerpf(1.0, t_lum.b, w_l))
				# Point noir relevé bleu-violet (la courbe en S écrasait les ombres en noir pur, ex. une rambarde la nuit) :
				# rien ne descend sous ce plancher, les tons moyens et clairs ne bougent presque pas.
				c = Color(c.r + noir.r * (1.0 - c.r), c.g + noir.g * (1.0 - c.g), c.b + noir.b * (1.0 - c.b))
				img.set_pixel(rx, gy, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0)))
		images.append(img)
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, n, n, n, false, images)
	return tex


# ---------------------------------------------------------------- Niveaux de qualité
# style.json → "qualite": "auto" (défaut : Haut sur PC, Bas sur le web), "bas", "moyen", "haut", "ultra".
# Option de lancement : --qualite=ultra (nos captures et vidéos : la version la plus jolie).
const QUALITES := {
	"bas": {"ombre": 2048, "cascades": 2, "portee": 40.0, "ssao": false, "ssao_q": 0, "ssao_demi": true, "flou": 0, "msaa": 0, "echelle": 0.75},
	"moyen": {"ombre": 4096, "cascades": 2, "portee": 55.0, "ssao": true, "ssao_q": 0, "ssao_demi": true, "flou": 1, "msaa": 0, "echelle": 0.9},
	"haut": {"ombre": 4096, "cascades": 4, "portee": 70.0, "ssao": true, "ssao_q": 1, "ssao_demi": true, "flou": 2, "msaa": 2},
	"ultra": {"ombre": 8192, "cascades": 4, "portee": 90.0, "ssao": true, "ssao_q": 3, "ssao_demi": false, "flou": 3, "msaa": 2},
}
var qualite := "haut"


func niveau_qualite() -> String:
	var q := str(style.get("qualite", "auto"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qualite="):
			q = a.substr(10)
	if q == "auto" or not QUALITES.has(q):
		q = "bas" if OS.has_feature("web") else "haut"
	return q


func _appliquer_qualite_ombres() -> void:
	qualite = niveau_qualite()
	var r: Dictionary = QUALITES[qualite]
	RenderingServer.directional_shadow_atlas_set_size(int(r["ombre"]), true)
	if _soleil != null:
		_soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(r["cascades"]) == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		_soleil.directional_shadow_max_distance = float(r["portee"])
		_soleil.directional_shadow_blend_splits = int(r["cascades"]) == 4
		_soleil.shadow_blur = 1.5
	RenderingServer.environment_set_ssao_quality(int(r["ssao_q"]) as RenderingServer.EnvironmentSSAOQuality, bool(r["ssao_demi"]), 0.5, int(r["flou"]), 50.0, 300.0)
	if get_viewport() != null:
		get_viewport().msaa_3d = int(r["msaa"]) as Viewport.MSAA
		# Bas et Moyen : la 3D est calculée en plus petit puis agrandie (FSR) : c'est ce qui soulage le plus une
		# carte graphique moyenne. L'interface reste nette.
		var ech := float(r.get("echelle", 1.0))
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if ech < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().scaling_3d_scale = ech
	if _environnement != null and _environnement.environment != null:
		_environnement.environment.ssao_enabled = bool(r["ssao"])
		# Brume volumétrique très légère (Haut et Ultra) : halos autour des lanternes, faisceau du phare visible,
		# profondeur la nuit. Réglable : style.json → "brume_volumetrique" (0 = sans).
		var e2 := _environnement.environment
		var dens := float(style.get("brume_volumetrique", 0.0075))
		e2.volumetric_fog_enabled = qualite in ["haut", "ultra"] and dens > 0.0 and not OS.has_feature("web")
		e2.volumetric_fog_density = dens
		e2.volumetric_fog_albedo = Color(0.75, 0.82, 0.95)
		e2.volumetric_fog_anisotropy = 0.55
		e2.volumetric_fog_length = 80.0
		e2.volumetric_fog_ambient_inject = 0.05   # peu de brume « ambiante » : les halos restent, l'image ne se délave pas
		e2.volumetric_fog_sky_affect = 1.0   # le ciel reçoit la même brume que la mer lointaine : pas de bande claire à l'horizon


## Kit Navigx — la nuit passe à l'aube en « duree » secondes (par-dessus l'éclairage « nuit » du style) : la lune devient un soleil bas et rose-orangé à l'horizon (ombres
## longues), le ciel s'éclaircit (les étoiles s'effacent), l'horizon rosit, la mer se réchauffe, la brume se teinte.
## Utilisée à la fin de partie, et par la bande-annonce (plan final).
func aube(duree := 7.0) -> void:
	# Réglages : soleil levant à 6° au-dessus de l'horizon, azimut 96° (venus de l'île) ; voir les couleurs ci-dessous.
	var soleil: DirectionalLight3D = null
	for n in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if n.has_meta("navigx_pas_soleil"):
			continue
		soleil = n
		break
	var env: Environment = null
	for we in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		env = (we as WorldEnvironment).environment
		break
	var ciel: ShaderMaterial = env.sky.sky_material as ShaderMaterial if env != null and env.sky != null else null
	var mer: NavigxOcean = null
	for c in get_tree().current_scene.find_children("*", "", true, false) if get_tree().current_scene != null else []:
		if c is NavigxOcean:
			mer = c
	var depart := {}
	if soleil != null:
		depart["rot"] = soleil.rotation
		depart["coul"] = soleil.light_color
		depart["en"] = soleil.light_energy
	if ciel != null:
		for k in ["haut", "horizon", "soleil", "sol"]:
			depart[k] = ciel.get_shader_parameter(k)
		depart["nuit"] = float(ciel.get_shader_parameter("nuit"))
	if env != null:
		depart["amb"] = env.ambient_light_color
		depart["amb_e"] = env.ambient_light_energy
		depart["brume"] = env.fog_light_color
		depart["vol"] = env.volumetric_fog_albedo
		depart["glow"] = env.glow_hdr_threshold
		depart["vol_d"] = env.volumetric_fog_density
		depart["brume_deb"] = env.fog_depth_begin
	var grad: Gradient = null
	if env != null and env.adjustment_color_correction is GradientTexture1D:
		grad = (env.adjustment_color_correction as GradientTexture1D).gradient
		depart["grad"] = [grad.get_color(0), grad.get_color(1), grad.get_color(2)] if grad.get_point_count() >= 3 else []
	var mer_nuit: Dictionary = NavigxOcean.AMBIANCES["nuit"]
	var mer_aube := {"profonde": Color(0.06, 0.13, 0.26), "claire": Color(0.2, 0.5, 0.52), "ciel": Color(1.0, 0.66, 0.5), "ecume": Color(1, 0.93, 0.86), "lueur": 0.55}
	# Le soleil se lève derrière l'île, un peu à droite du plan de fin, très bas : ombres longues vers la caméra.
	var rot_aube := Vector3(deg_to_rad(-6.0), deg_to_rad(96.0), 0.0)
	var etape := func(k: float) -> void:
		# Le ciel et la lumière changent surtout dans la 2e moitié (avant : un passage pâle et délavé au milieu, quand
		# le halo de la lune grandissait sur un ciel encore bleu). Les étoiles s'effacent en même temps que le rose monte.
		var e := smoothstep(0.15, 1.0, k)
		e = e * e * (3.0 - 2.0 * e)
		if soleil != null:
			soleil.rotation = Vector3(lerp_angle(depart["rot"].x, rot_aube.x, e), lerp_angle(depart["rot"].y, rot_aube.y, e), 0.0)
			soleil.light_color = (depart["coul"] as Color).lerp(Color(1.0, 0.7, 0.48), e)
			soleil.light_energy = lerpf(depart["en"], 1.7, e)   # lumière chaude rasante : les faces au soleil s'allument
		if ciel != null:
			ciel.set_shader_parameter("haut", (depart["haut"] as Color).lerp(Color(0.24, 0.32, 0.6), e))
			ciel.set_shader_parameter("horizon", (depart["horizon"] as Color).lerp(Color(1.0, 0.55, 0.3), e))
			ciel.set_shader_parameter("soleil", (depart["soleil"] as Color).lerp(Color(1.0, 0.78, 0.55), e))
			ciel.set_shader_parameter("sol", (depart["sol"] as Color).lerp(Color(0.3, 0.24, 0.28), e))
			ciel.set_shader_parameter("nuit", lerpf(depart["nuit"], 0.0, smoothstep(0.35, 0.85, k)))
		if env != null:
			env.ambient_light_color = (depart["amb"] as Color).lerp(Color(0.62, 0.58, 0.58), e)
			env.ambient_light_energy = lerpf(depart["amb_e"], 0.45, e)   # moins d'ambiante : l'île garde son contraste
			env.fog_light_color = (depart["brume"] as Color).lerp(Color(0.85, 0.6, 0.48), e)
			env.volumetric_fog_albedo = (depart["vol"] as Color).lerp(Color(1.0, 0.8, 0.66), e)
			env.glow_hdr_threshold = lerpf(depart["glow"], 1.0, e)
			# Le voile rose reste au loin (ciel, horizon) : presque pas de brume sur l'île et le premier plan.
			env.fog_depth_begin = lerpf(depart["brume_deb"], 170.0, e)
			env.volumetric_fog_density = lerpf(depart["vol_d"], depart["vol_d"] * 0.3, e)
			if grad != null and not (depart["grad"] as Array).is_empty():
				var g0: Array = depart["grad"]
				var cible := [Color(0.04, 0.02, 0.06), Color(0.53, 0.48, 0.5), Color(1, 0.96, 0.92)]
				for i in 3:
					grad.set_color(i, (g0[i] as Color).lerp(cible[i], e))
		if mer != null:
			var m := mer.material_override as ShaderMaterial
			m.set_shader_parameter("couleur_profonde", (mer_nuit.profonde as Color).lerp(mer_aube.profonde, e))
			m.set_shader_parameter("couleur_claire", (mer_nuit.claire as Color).lerp(mer_aube.claire, e))
			m.set_shader_parameter("couleur_ciel", (mer_nuit.ciel as Color).lerp(mer_aube.ciel, e))
			m.set_shader_parameter("couleur_ecume", (mer_nuit.ecume as Color).lerp(mer_aube.ecume, e))
			m.set_shader_parameter("lueur", lerpf(mer_nuit.lueur, mer_aube.lueur, e))
			m.set_shader_parameter("rugosite_min", lerpf(0.0, 0.2, e))   # une traînée de reflets sous le soleil, pas des paillettes
	create_tween().tween_method(etape, 0.0, 1.0, duree)
