# Ajouté par Navigx : les effets qui donnent du « punch » (du ressenti) au jeu. Ne pas modifier.
# Un jeu sans ces petits effets a l'air plat, même si tout marche.
#
# Utilisation (autoload NavigxPunch) :
#   NavigxPunch.impact(position, force)   # au moment d'un coup, d'une capture, d'une explosion : secousse + mini-pause + éclats
#   NavigxPunch.secouer(0.4)              # la caméra tremble (0 à 1)
#   NavigxPunch.pause_impact(0.06)        # le jeu fige une fraction de seconde (sensation de coup)
#   NavigxPunch.eclats(position, couleur) # petite gerbe de particules
#   NavigxPunch.flash(Color(1, 1, 1))     # l'écran flashe (dégât, bonus)
#   NavigxPunch.sprint(true/false)        # la vue s'élargit un peu pendant la course
# Les forces restent réglables par le créateur (F1, groupe « Effets »).
extends Node

var _secousse := 0.0
var _fov_base := -1.0
var _sprint := false
var _couche: CanvasLayer
var _voile: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_couche = CanvasLayer.new()
	_couche.layer = 80
	add_child(_couche)
	_voile = ColorRect.new()
	_voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voile.color = Color(1, 1, 1, 0)
	_couche.add_child(_voile)


func _reglage(nom: String, defaut: float, mini: float, maxi: float) -> float:
	var r := get_node_or_null("/root/NavigxReglages")
	return r.valeur("Effets/" + nom, defaut, mini, maxi) if r != null else defaut


func impact(ou: Vector3, force := 0.5, couleur := Color(1, 0.9, 0.6)) -> void:
	secouer(force)
	pause_impact(0.03 + 0.05 * force)
	eclats(ou, couleur, int(8 + 16 * force))


func secouer(force := 0.4) -> void:
	_secousse = clampf(maxf(_secousse, force * _reglage("Secousse", 1.0, 0.0, 2.0)), 0.0, 1.5)


func pause_impact(duree := 0.06) -> void:
	duree *= _reglage("Pause d'impact", 1.0, 0.0, 2.0)
	if duree <= 0.0 or Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.05
	await get_tree().create_timer(duree, true, false, true).timeout
	Engine.time_scale = 1.0


func flash(couleur := Color(1, 1, 1), force := 0.35) -> void:
	var t := create_tween()
	_voile.color = Color(couleur, force)
	t.tween_property(_voile, "color:a", 0.0, 0.25)


func sprint(actif: bool) -> void:
	_sprint = actif


func eclats(ou: Vector3, couleur := Color(1, 0.9, 0.6), nombre := 16) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(4, nombre)
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	# Des éclats courts et étirés dans le sens du vol (pas des pastilles rondes), qui brillent puis s'éteignent.
	var forme := BoxMesh.new()
	forme.size = Vector3(0.025, 0.14, 0.025)
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur.lightened(0.2)
	m.emission_enabled = true
	m.emission = couleur
	m.emission_energy_multiplier = 2.5
	m.vertex_color_use_as_albedo = true
	forme.material = m
	p.particle_flag_align_y = true
	p.lifetime = 0.35
	var fondu := Gradient.new()
	fondu.set_color(0, Color(1, 1, 1, 1)); fondu.set_color(1, Color(1, 0.6, 0.3, 1))
	p.color_ramp = fondu
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	p.mesh = forme
	scene.add_child(p)
	p.global_position = ou
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# Secousse : décalage de l'image (h_offset/v_offset), sans bouger la vraie caméra (pas de mur traversé).
	if _secousse > 0.0:
		var a := _secousse * _secousse * 0.25
		cam.h_offset = randf_range(-a, a)
		cam.v_offset = randf_range(-a, a)
		_secousse = maxf(0.0, _secousse - delta * 2.5)
		if _secousse == 0.0:
			cam.h_offset = 0.0
			cam.v_offset = 0.0
	if _fov_base < 0.0:
		_fov_base = cam.fov
	var voulu := _fov_base + (8.0 * _reglage("Vue au sprint", 1.0, 0.0, 2.0) if _sprint else 0.0)
	cam.fov = lerpf(cam.fov, voulu, 1.0 - exp(-6.0 * delta))
