extends SceneTree
# Banc d'essai du gardien (outil de développement, pas utilisé en jeu).
# Lance le jeu, fait faire une action au gardien et enregistre des images sous un angle choisi.
#   godot --path . -s res://outils/studio_gardien.gd -- --plan=cote --action=marche --images=8 --sortie=C:/dossier
# plan : face, cote, dos, trois_quarts, main (gros plan sur la main droite), pieds (de face, au ras du sol), haut (toute l'île)
# action : repos, marche, course, attaque, coup

var n := 0
var j: CharacterBody3D
var cam: Camera3D
var plan := "cote"
var action := "repos"
var images := 6
var sortie := "user://studio"
var pas := 6          # images de jeu entre deux captures
var prises := 0
var depart := 150     # attendre que tout soit posé et que l'action soit lancée
var sans_ik := false  # --sans_ik : compare avec / sans les pieds posés par IK


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--plan="): plan = a.substr(7)
		elif a.begins_with("--action="): action = a.substr(9)
		elif a.begins_with("--images="): images = int(a.substr(9))
		elif a.begins_with("--sortie="): sortie = a.substr(9)
		elif a.begins_with("--pas="): pas = int(a.substr(6))
		elif a == "--sans_ik": sans_ik = true
	DirAccess.make_dir_recursive_absolute(sortie)
	var jeu: Node = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu   # sinon le style du jeu (ciel, lumière) ne s'applique pas : fond gris


func _touche(k: Key, bas: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = bas
	Input.parse_input_event(e)


func _placer_camera() -> void:
	var m: Node3D = j.modele
	var avant := m.global_transform.basis.z.normalized()
	var droite := -m.global_transform.basis.x.normalized()   # sa droite (le modèle regarde vers +Z, sa gauche est +X)
	var p := j.global_position
	var vise := p + Vector3(0, 0.9, 0)
	var ou: Vector3
	match plan:
		"face": ou = p + avant * 3.2 + Vector3(0, 1.1, 0)
		"dos": ou = p - avant * 3.2 + Vector3(0, 1.3, 0)
		"trois_quarts": ou = p + (avant + droite).normalized() * 3.4 + Vector3(0, 1.2, 0)
		"main":
			var sk: Skeleton3D = j.corps.sk
			var mainp := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand")).origin
			vise = mainp
			ou = mainp + (droite * 0.9 + avant * 0.6) + Vector3(0, 0.25, 0)
		"haut":
			var c: Vector3 = j.get_parent().CENTRE
			vise = c + Vector3(2, 0, -2)
			ou = c + Vector3(-18, 62, 52)
		"pieds":
			vise = p + Vector3(0, 0.15, 0)
			ou = p + avant * 2.0 + Vector3(0, 0.35, 0)
		_: ou = p + droite * 3.4 + Vector3(0, 1.0, 0)   # cote
	cam.global_position = ou
	cam.look_at(vise)


func _process(_d: float) -> bool:
	n += 1
	if n == 15:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()   # comme un clic sur « Jouer »
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c and "corps" in c and c.corps != null:
				j = c
		if sans_ik and j != null:
			j.corps._ik.active = false
			j.corps._pieds.active = false
		# On prend la caméra du jeu elle-même (son ciel, sa lumière) et on l'empêche de suivre le joueur.
		cam = root.get_viewport().get_camera_3d()
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.fov = 40
	if j == null:
		return false
	_placer_camera()
	if n == 40:
		match action:
			"marche": _touche(KEY_W, true)
			"course":
				_touche(KEY_W, true)
				_touche(KEY_SHIFT, true)
	if action == "attaque" and n == depart - 10:
		j._frapper()
	if action == "coup" and n == depart - 10:
		j.corps.coup_recu()
	if n >= depart and (n - depart) % pas == 0:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(sortie.path_join("%s-%s%s-%02d.png" % [action, plan, "-sansik" if sans_ik else "", prises]))
		prises += 1
		if prises >= images:
			return true
	return false
