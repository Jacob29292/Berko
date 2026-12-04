# Ajouté par Navigx : permet à Navigx de regarder le jeu (captures, vue du ciel, planche d'un modèle)
# et de simuler des touches pour le tester. Ne fait RIEN quand le jeu est lancé normalement.
# Ne pas modifier : Navigx le remplace au besoin. Chargé tout seul au lancement (autoload « NavigxCapture »).
extends Node

var _sortie := ""
var _apres := 6.0
var _vue := "jeu"
var _modele := ""
var _touches: Array = []
var _debut := 0.0
var _fait := false
var _appuyees := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--navigx-capture="): _sortie = a.substr(17)
		elif a.begins_with("--navigx-apres="): _apres = clampf(float(a.substr(15)), 0.5, 60.0)
		elif a.begins_with("--navigx-vue="): _vue = a.substr(13)
		elif a.begins_with("--navigx-modele="): _modele = a.substr(16)
		elif a.begins_with("--navigx-touches="):
			var t = JSON.parse_string(a.substr(17))
			if typeof(t) == TYPE_ARRAY: _touches = t
	if "--navigx-verifier" in OS.get_cmdline_user_args():
		_verifier_scripts.call_deferred()
		set_process(false)
		return
	if _sortie == "":
		set_process(false)
		return
	_debut = Time.get_ticks_msec() / 1000.0
	print("NAVIGX: capture prévue après %.1f s (vue : %s)" % [_apres, _vue])
	if _modele != "":
		_planche_modele.call_deferred()


func _process(_delta: float) -> void:
	if _fait or _modele != "":
		return
	var t := Time.get_ticks_msec() / 1000.0 - _debut
	_jouer_touches(t)
	if t >= _apres:
		_fait = true
		if _vue == "haut":
			await _vue_du_ciel()
		_enregistrer(get_viewport().get_texture().get_image())
		_quitter()


# ---------------------------------------------------------------- Touches simulées
# Format : [{"t": 1.0, "touche": "W", "duree": 2.0}, {"t": 3.5, "touche": "Space"}, {"t": 4, "clic": true}]

func _jouer_touches(t: float) -> void:
	for i in _touches.size():
		var k = _touches[i]
		if typeof(k) != TYPE_DICTIONARY:
			continue
		var debut := float(k.get("t", 0.0))
		var duree := float(k.get("duree", 0.1))
		# 0 = pas encore, 1 = appuyée, 2 = relâchée. Marche même si une image du jeu dure longtemps.
		var etat: int = _appuyees.get(i, 0)
		var en_cours: bool
		if etat == 0 and t >= debut:
			en_cours = true
			_appuyees[i] = 1
		elif etat == 1 and t >= debut + duree:
			en_cours = false
			_appuyees[i] = 2
		else:
			continue
		if k.get("clic", false):
			var c := InputEventMouseButton.new()
			c.button_index = MOUSE_BUTTON_LEFT
			c.pressed = en_cours
			c.position = get_viewport().get_visible_rect().size / 2.0
			Input.parse_input_event(c)
		else:
			var e := InputEventKey.new()
			e.keycode = OS.find_keycode_from_string(str(k.get("touche", "")))
			e.physical_keycode = e.keycode
			e.pressed = en_cours
			Input.parse_input_event(e)
		print("NAVIGX: %s %s à %.1f s" % ["clic" if k.get("clic", false) else str(k.get("touche", "")), "appuyé" if en_cours else "relâché", t])


# ---------------------------------------------------------------- Vue du ciel

func _cacher_interface() -> void:
	var ui := get_node_or_null("/root/NavigxUI")
	if ui is CanvasLayer:
		(ui as CanvasLayer).visible = false


func _vue_du_ciel() -> void:
	_cacher_interface()
	var racine := NavigxCarte.racine if NavigxCarte.racine != null and is_instance_valid(NavigxCarte.racine) else null
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var taille := 80.0
	var centre := Vector3.ZERO
	if racine != null:
		taille = maxf(NavigxCarte.largeur, NavigxCarte.hauteur) * NavigxCarte.case_m * 1.05
		centre = (NavigxCarte.position(0, 0) + NavigxCarte.position(NavigxCarte.largeur - 1, NavigxCarte.hauteur - 1)) / 2.0
	cam.size = taille
	cam.position = centre + Vector3(0, 150, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.far = 400.0
	cam.current = true
	# Sans brouillard, sinon la vue du ciel est toute blanche.
	var env := get_viewport().world_3d.environment if get_viewport().world_3d != null else null
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		env = (n as WorldEnvironment).environment
	if env != null:
		env.fog_enabled = false
	for i in 3:
		await RenderingServer.frame_post_draw


# ---------------------------------------------------------------- Planche d'un modèle (4 côtés)

func _planche_modele() -> void:
	_cacher_interface()
	var scene := load(_modele)
	if scene == null:
		printerr("NAVIGX: modèle introuvable : ", _modele)
		_quitter()
		return
	var arbre := get_tree()
	if arbre.current_scene != null:
		arbre.current_scene.queue_free()
	await arbre.process_frame
	var monde := Node3D.new()
	arbre.root.add_child(monde)
	var m: Node3D = scene.instantiate() if scene is PackedScene else null
	if m == null:
		printerr("NAVIGX: ce fichier n'est pas un modèle : ", _modele)
		_quitter()
		return
	monde.add_child(m)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-45, 30, 0)
	monde.add_child(soleil)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.82, 0.84, 0.88)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	monde.add_child(env)
	var b := NavigxCarte.bornes(m, monde)
	var centre := b.get_center()
	var rayon := maxf(b.size.length() * 0.75, 0.1)
	var cam := Camera3D.new()
	monde.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rayon * 1.6
	cam.current = true
	var cote := 384
	get_viewport().size = Vector2i(cote, cote)
	var planche := Image.create(cote * 4, cote, false, Image.FORMAT_RGBA8)
	var directions := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]
	for i in 4:
		cam.position = centre + directions[i] * rayon * 3.0 + Vector3(0, rayon * 0.6, 0)
		cam.look_at(centre, Vector3.UP)
		for f in 3:
			await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(cote, cote)
		planche.blit_rect(img, Rect2i(0, 0, cote, cote), Vector2i(i * cote, 0))
	print("NAVIGX: taille du modèle (m) : largeur X %.2f, hauteur Y %.2f, profondeur Z %.2f ; centre %s" % [b.size.x, b.size.y, b.size.z, str(centre)])
	_enregistrer(planche)
	_quitter()


# ---------------------------------------------------------------- Vérifier tous les scripts du jeu

func _verifier_scripts() -> void:
	var n := 0
	for p in _scripts("res://"):
		var s = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE)
		if s == null or not (s as Script).can_instantiate():
			printerr("NAVIGX: script en erreur : ", p)
		n += 1
	print("NAVIGX: %d script(s) chargé(s)" % n)
	_quitter()


func _scripts(dossier: String) -> PackedStringArray:
	var r := PackedStringArray()
	for f in DirAccess.get_files_at(dossier):
		if f.ends_with(".gd"):
			r.append(dossier.path_join(f))
	for d in DirAccess.get_directories_at(dossier):
		if d.begins_with(".") or d == "navigx" or d == "web":
			continue
		r.append_array(_scripts(dossier.path_join(d)))
	return r


func _enregistrer(img: Image) -> void:
	var e := img.save_png(_sortie)
	print("NAVIGX: capture enregistrée (%d) %dx%d" % [e, img.get_width(), img.get_height()])


func _quitter() -> void:
	get_tree().paused = false
	get_tree().quit()
