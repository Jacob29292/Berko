extends SceneTree
# Gros plans du gardien vivant (outil de développement) : le visage de 3/4 au repos (clignements, regard), puis la
# course et un arrêt brusque (barbe et pans du manteau). Une image par image pendant 10 s (300 images, pour une vidéo).
#   godot --path . --fixed-fps 30 -s res://outils/studio_visage.gd -- --images=C:/d/visage
var n := 0
var j: CharacterBody3D
var cam: Camera3D
var images := ""
const DEBUT := 60


func _initialize() -> void:
	seed(20261201)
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
		cam = Camera3D.new(); cam.fov = 35.0
		root.get_child(root.get_child_count() - 1).add_child(cam); cam.current = true
	if j == null or n < DEBUT:
		return false
	var t := n - DEBUT
	if OS.get_cmdline_user_args().has("--fermer"):
		if t == 5: j.corps._vivant._fermer(1.0)
		if t == 30: j.corps._vivant._fermer(0.5)
		if t == 50: j.corps._vivant._fermer(0.0)
		if t > 70: return true
	# 0-4 s : visage de 3/4 au repos ; 4-7,5 s : course ; 7,5 s : arrêt brusque ; jusqu'à 10 s.
	if t == 120:
		_touche(KEY_W, true); _touche(KEY_SHIFT, true)
	if t == 225:
		_touche(KEY_SHIFT, false); _touche(KEY_W, false)
	var av := Vector3(sin(j.modele.rotation.y), 0, cos(j.modele.rotation.y))
	var cote := av.cross(Vector3.UP)
	var sk: Skeleton3D = j.corps.sk
	var tete := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
	if t < 120:
		cam.global_position = tete + av * 0.95 + cote * 0.55 + Vector3(0, 0.05, 0)
		cam.look_at(tete + Vector3(0, 0.02, 0), Vector3.UP)
	else:
		# De profil, un peu devant, près : la barbe et le pan du manteau se lisent en silhouette.
		cam.global_position = j.global_position + av * 0.7 + cote * 2.1 + Vector3(0, 1.2, 0)
		cam.look_at(j.global_position + Vector3(0, 0.95, 0), Vector3.UP)
	if j.corps._vivant != null and j.corps._vivant._cligne_t >= 0.0:
		print("CLIGNE t=", t)
	var sty = root.get_node_or_null("NavigxStyle")
	if sty != null:
		sty.estomper(j, 0.0)
	root.get_viewport().get_texture().get_image().save_png(images.path_join("v-%04d.png" % t))
	return t >= 299
