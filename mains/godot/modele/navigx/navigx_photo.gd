# Ajouté par Navigx : le mode photo, pour faire les images de la page Steam avec le VRAI jeu
# (les joueurs rejettent les images de page Steam faites par IA). Ne pas modifier.
#
# F2 : entre ou sort du mode photo. Le jeu se fige, l'interface disparaît, la caméra devient libre.
#   Souris (clic droit enfoncé) : regarder. W A S D : avancer. Q / E : descendre / monter. Maj : plus vite.
#   Molette : zoom. F12 ou Entrée : prendre la photo (PNG, sans interface).
# Les photos vont dans le dossier captures-steam/ du projet (ou user://captures-steam/ dans un jeu exporté).
extends Node

var actif := false
var _cam: Camera3D
var _ancienne: Camera3D
var _lacet := 0.0
var _tangage := 0.0
var _ancien_mode := Input.MOUSE_MODE_VISIBLE
var _caches: Array[CanvasItem] = []
var _couches: Array[CanvasLayer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in [["navigx_photo", KEY_F2], ["navigx_photo_prendre", KEY_F12]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var k := InputEventKey.new()
			k.physical_keycode = a[1]
			InputMap.action_add_event(a[0], k)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("navigx_photo"):
		get_viewport().set_input_as_handled()
		basculer()
		return
	if not actif:
		return
	if e.is_action_pressed("navigx_photo_prendre") or (e is InputEventKey and e.pressed and (e as InputEventKey).physical_keycode == KEY_ENTER):
		get_viewport().set_input_as_handled()
		prendre()
	elif e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_lacet -= e.relative.x * 0.003
		_tangage = clampf(_tangage - e.relative.y * 0.003, -1.5, 1.5)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam.fov = maxf(15.0, _cam.fov - 3.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam.fov = minf(100.0, _cam.fov + 3.0)


func basculer() -> void:
	if actif:
		_sortir()
	else:
		_entrer()


func _entrer() -> void:
	_ancienne = get_viewport().get_camera_3d()
	if _ancienne == null:
		return
	actif = true
	_ancien_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_cam = Camera3D.new()
	_cam.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(_cam)
	_cam.global_transform = _ancienne.global_transform
	_cam.fov = _ancienne.fov
	_lacet = _cam.global_rotation.y
	_tangage = _cam.global_rotation.x
	_cam.current = true
	# On cache toute l'interface (NavigxUI, réglages, etc.).
	_couches.clear()
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if (c as CanvasLayer).visible:
			_couches.append(c)
			(c as CanvasLayer).visible = false
	_caches.clear()
	for c in get_tree().root.find_children("*", "Control", true, false):
		var ctrl := c as Control
		if ctrl.visible and ctrl.get_parent() is Viewport:
			_caches.append(ctrl)
			ctrl.visible = false


func _sortir() -> void:
	actif = false
	for c in _couches:
		if is_instance_valid(c):
			c.visible = true
	for c in _caches:
		if is_instance_valid(c):
			c.visible = true
	if is_instance_valid(_ancienne):
		_ancienne.current = true
	if is_instance_valid(_cam):
		_cam.queue_free()
	get_tree().paused = false
	Input.mouse_mode = _ancien_mode


func _process(delta: float) -> void:
	if not actif or _cam == null:
		return
	_cam.global_rotation = Vector3(_tangage, _lacet, 0)
	var d := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): d -= _cam.global_basis.z
	if Input.is_physical_key_pressed(KEY_S): d += _cam.global_basis.z
	if Input.is_physical_key_pressed(KEY_A): d -= _cam.global_basis.x
	if Input.is_physical_key_pressed(KEY_D): d += _cam.global_basis.x
	if Input.is_physical_key_pressed(KEY_E): d += Vector3.UP
	if Input.is_physical_key_pressed(KEY_Q): d -= Vector3.UP
	var vitesse := 12.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 4.0
	_cam.global_position += d.normalized() * vitesse * delta


## Prend la photo (sans interface). Renvoie le chemin du fichier.
func prendre() -> String:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dossier := "res://captures-steam" if not OS.has_feature("template") else "user://captures-steam"
	DirAccess.make_dir_recursive_absolute(dossier)
	var nom := "%s/steam-%s.png" % [dossier, Time.get_datetime_string_from_system().replace(":", "-")]
	img.save_png(nom)
	if img.get_width() < 1920:
		print("NAVIGX: photo %dx%d. Pour Steam, mets le jeu en plein écran (1920x1080 ou plus)." % [img.get_width(), img.get_height()])
	print("NAVIGX: photo enregistrée : ", ProjectSettings.globalize_path(nom))
	return nom
