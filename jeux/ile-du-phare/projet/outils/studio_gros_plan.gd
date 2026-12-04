extends SceneTree
# Gros plans du gardien sur un sol plat de test (outil de développement) : l'attaque (de 3/4 face) puis la marche
# (de face, 3/4), une image sur 2, pour juger une animation à l'œil.
#   godot --path . --fixed-fps 30 -s res://outils/studio_gros_plan.gd -- --images=C:/d/gp [--gardien-anim=...]
var n := 0
var j: CharacterBody3D
var cam: Camera3D
var images := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
	DirAccess.make_dir_recursive_absolute(images)
	root.add_child(load("res://main.tscn").instantiate())


func _touche(k: Key, bas: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.keycode = k; e.pressed = bas
	Input.parse_input_event(e)


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
		ui.pause_active = false
	if n == 30:
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c and "corps" in c and c.corps != null:
				j = c
		for cr in j.get_tree().get_nodes_in_group("crabes"):
			cr.set_physics_process(false)
			cr.global_position += Vector3(0, -300, 0)
		var plat := StaticBody3D.new(); var f := CollisionShape3D.new(); var bx := BoxShape3D.new()
		bx.size = Vector3(400, 1, 400); f.shape = bx; plat.add_child(f)
		root.get_child(root.get_child_count() - 1).add_child(plat)
		plat.global_position = Vector3(0, 59.5, 0)
		j.global_position = Vector3(0, 60.2, 150.0)
		j.corps.sol_fixe = 60.0
		j.camera.sensibilite = 0.0
		j.camera.lacet = 0.0
		j.camera.estomper_obstacles = false
		cam = Camera3D.new(); cam.fov = 40.0
		root.get_child(root.get_child_count() - 1).add_child(cam); cam.current = true
	if j == null or n < 60:
		return false
	var repos := OS.get_cmdline_user_args().has("--repos")
	if n == 70 and not repos:
		j._recharge = 0.0
		j._frapper()
	if n == 130 and not repos:
		_touche(KEY_W, true)
	if n == 230:
		return true
	if repos:
		var av2 := Vector3(sin(j.modele.rotation.y), 0, cos(j.modele.rotation.y))
		cam.global_position = j.global_position + av2 * 1.9 + av2.cross(Vector3.UP) * 0.6 + Vector3(0, 1.6, 0)
		cam.look_at(j.global_position + Vector3(0, 1.45, 0), Vector3.UP)
	elif n < 130:
		# Attaque, de 3/4 face.
		cam.global_position = j.global_position + Vector3(2.2, 1.3, -2.6)
	else:
		var av := Vector3(sin(j.modele.rotation.y), 0, cos(j.modele.rotation.y))
		cam.global_position = j.global_position + av * 3.2 + av.cross(Vector3.UP) * 1.4 + Vector3(0, 1.2, 0)
	if not repos:
		cam.look_at(j.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	var sty = root.get_node_or_null("NavigxStyle")
	if sty != null:
		sty.estomper(j, 0.0)
	if n % 20 == 0 and n >= 130:
		var sk: Skeleton3D = j.corps.sk
		var h := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
		print("HANCHES décalage ", (h - j.global_position) * Vector3(1, 0, 1), " rot ", j.modele.rotation.y)
	if n % 2 == 0:
		root.get_viewport().get_texture().get_image().save_png(images.path_join("g-%04d.png" % n))
	return false
