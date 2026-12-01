extends SceneTree
# Petite vidéo de jeu (outil de développement), avec la caméra du jeu :
# le gardien quitte la plage, suit le sentier en marchant, court, puis frappe un crabe.
#   godot --path . --write-movie C:/dossier/jeu.avi --fixed-fps 30 -s res://outils/video_jeu.gd -- --images=C:/dossier
# --images : enregistre aussi une image sur 3 (pour un GIF).
var n := 0
var jeu: Node3D
var j: CharacterBody3D
var crabe: Node3D
var images := ""
var etape := 0
var chemin: Array[Vector3] = []
var vise := 0
var fin_frappe := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
	if images != "":
		DirAccess.make_dir_recursive_absolute(images)
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _touche(k: Key, bas: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = bas
	Input.parse_input_event(e)


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
	if n == 20:
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c and "corps" in c and c.corps != null:
				j = c
		for p in jeu.plan["sentier"]:
			chemin.append(Vector3(p[0], 0, p[1]))
		# Un crabe attend sur le sentier, un peu après la cabane (pour la scène de combat).
		var cible: Vector3 = chemin[4] + Vector3(1.0, 0, 0)
		var proche: Node3D = null
		for c in jeu.get_tree().get_nodes_in_group("crabes"):
			if proche == null or (c as Node3D).global_position.distance_to(j.global_position) < proche.global_position.distance_to(j.global_position):
				proche = c
		crabe = proche
		if crabe != null:
			crabe.global_position = Vector3(cible.x, jeu.hauteur(cible.x, cible.z) + 0.3, cible.z)
			crabe._origine = crabe.global_position   # il garde ce coin de sentier ; il est bien vivant (il charge, recule, fuit)
		vise = 1
		_touche(KEY_W, true)
	if j == null:
		return false
	# La caméra de jeu regarde vers le prochain point du sentier (comme un joueur qui tient la souris).
	if vise < chemin.size() and etape < 2:
		var p := chemin[vise]
		var d := p - j.global_position
		d.y = 0
		if d.length() < 1.2:
			vise += 1
		var lacet := atan2(-d.x, -d.z)
		j.camera.lacet = lerp_angle(j.camera.lacet, lacet, 0.06)
		j.camera.tangage = lerpf(j.camera.tangage, deg_to_rad(-3.0), 0.05)   # on voit le phare, le repère de l'île
	# Étapes : marche jusqu'au 3e point, course ensuite, puis combat.
	if etape == 0 and vise >= 3:
		etape = 1
		_touche(KEY_SHIFT, true)
	if etape == 1 and crabe != null and j.global_position.distance_to(crabe.global_position) < 6.0:
		etape = 2
		_touche(KEY_SHIFT, false)
	if etape == 2 and is_instance_valid(crabe):
		var d := crabe.global_position - j.global_position
		d.y = 0
		j.camera.lacet = lerp_angle(j.camera.lacet, atan2(-d.x, -d.z), 0.035)   # caméra posée : elle suit le combat sans tourner sec
		j.camera.tangage = lerpf(j.camera.tangage, deg_to_rad(-8.0), 0.05)
		if d.length() < 2.6:
			_touche(KEY_W, false)
		elif d.length() > 3.2 and not crabe._fuite:
			_touche(KEY_W, true)
		# On frappe dès que le sabre est prêt, jusqu'à ce que le crabe s'enfuie vers la mer.
		if d.length() < 2.4 and j.pret_a_frapper():
			j._frapper()
		if crabe._fuite and fin_frappe == 0:
			fin_frappe = n + 90
			_touche(KEY_W, false)
	if not is_instance_valid(crabe) and fin_frappe == 0:
		fin_frappe = n + 30
	if images != "" and n % 3 == 0 and n > 25:
		root.get_viewport().get_texture().get_image().save_png(images.path_join("img-%04d.png" % (n / 3)))
	return (fin_frappe > 0 and n > fin_frappe) or n > 1300
