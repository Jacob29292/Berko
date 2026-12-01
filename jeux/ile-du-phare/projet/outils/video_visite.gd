extends SceneTree
# Vidéo de visite (outil de développement) : le gardien entre dans la cabane, en ressort,
# puis entre dans le phare, monte l'escalier en colimaçon et sort sur le balcon.
#   godot --path . --write-movie C:/d/visite.avi --fixed-fps 30 -s res://outils/video_visite.gd -- --images=C:/d/img
# Il est piloté comme un joueur (touches W / Maj / Espace et caméra), le long d'une liste de points.
var n := 0
var jeu: Node3D
var j: CharacterBody3D
var images := ""
var points: Array = []     # [Vector3 cible, vitesse "marche"/"course", attente en images]
var i_point := 0
var attente := 0
var bloque := 0
var avant := Vector3.ZERO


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
	e.physical_keycode = k; e.keycode = k; e.pressed = bas
	Input.parse_input_event(e)


func _preparer() -> void:
	# La cabane : devant la porte, dedans, regarder la pièce, ressortir.
	var cab: Dictionary = jeu.plan["cabane"]
	var t := float(cab["tourne"])
	var bat: Node3D = null
	for b in jeu.get_children():
		if b.has_meta("dispo_type") and b.get_meta("dispo_type") == "batiment":
			bat = b
	var g := bat.global_transform
	var porte_dehors := g * Vector3(3.0, 0, 5.6)
	var porte := g * Vector3(3.0, 0, 3.6)
	var milieu := g * Vector3(3.0, 0, 2.0)
	var lit := g * Vector3(4.6, 0, 1.6)
	points = [[porte_dehors, "marche", 0], [porte, "marche", 0], [milieu, "marche", 25], [lit, "marche", 30], [porte, "marche", 0], [porte_dehors, "marche", 0]]
	# Le phare : la porte, puis l'hélice de l'escalier (rayon 1,25 m), puis le balcon.
	var c: Vector3 = jeu.phare.global_position
	var h := 11.0
	var tours := h / 4.8
	# Par le sentier (il contourne les rochers), jusqu'à la porte.
	var sentier: Array = jeu.plan["sentier"]
	for k in range(4, sentier.size()):
		points.append([Vector3(sentier[k][0], 0, sentier[k][1]), "course", 0])
	points.append([c + Vector3(0, 0, 4.5), "marche", 0])
	points.append([c + Vector3(0, 0, 1.4), "marche", 10])
	# On contourne le pilier par la droite jusqu'au pied de l'escalier.
	points.append([c + Vector3(1.3, 0, 0.4), "marche", 0])
	points.append([c + Vector3(1.0, 0, -0.9), "marche", 0])
	var nb := 34
	for k in nb + 1:
		var a := PI + float(k) / nb * tours * TAU
		points.append([c + Vector3(sin(a) * 1.25, h * k / nb, cos(a) * 1.25), "marche", 0])
	var a_fin := PI + tours * TAU
	points.append([c + Vector3(sin(a_fin + 0.5) * 2.7, h + 0.3, cos(a_fin + 0.5) * 2.7), "saut", 0])
	points.append([c + Vector3(sin(a_fin + 1.6) * 2.7, h + 0.3, cos(a_fin + 1.6) * 2.7), "marche", 50])
	# On commence devant la cabane.
	j.global_position = porte_dehors + Vector3(0, 1.0, 0) + (porte_dehors - porte).normalized() * 3.0
	j.global_position.y = jeu.hauteur(j.global_position.x, j.global_position.z) + 0.5


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
		ui.pause_active = false   # pas de menu pause si la fenêtre perd le focus pendant l'enregistrement
	if n == 20:
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "corps" in c and c.corps != null:
				j = c
		for c in jeu.get_tree().get_nodes_in_group("crabes"):
			c.set_physics_process(false)
		_preparer()
	if j == null or n < 30:
		return false
	if i_point >= points.size():
		_touche(KEY_W, false)
		return true
	var p: Array = points[i_point]
	var cible: Vector3 = p[0]
	var d := cible - j.global_position
	var plat := Vector3(d.x, 0, d.z)
	if attente > 0:
		attente -= 1
		_touche(KEY_W, false)
		# Pendant l'attente, la caméra fait le tour de la pièce.
		j.camera.lacet += 0.025
		if attente == 0:
			i_point += 1
	elif plat.length() < (0.6 if p[1] != "saut" else 0.9) and (absf(d.y) < 1.0 or p[1] == "saut" or cible.y == 0.0):
		attente = int(p[2])
		if attente == 0:
			i_point += 1
	else:
		_touche(KEY_W, true)
		_touche(KEY_SHIFT, p[1] == "course")
		if p[1] == "saut" and j.is_on_floor():
			_touche(KEY_SPACE, true)
		else:
			_touche(KEY_SPACE, false)
		j.camera.lacet = lerp_angle(j.camera.lacet, atan2(-plat.x, -plat.z), 0.15)
		# Bloqué (on n'avance plus) : on passe au point suivant.
		if j.global_position.distance_to(avant) < 0.005:
			bloque += 1
			if bloque > 45:
				print("BLOQUE au point ", i_point, " ", j.global_position)
				i_point += 1
				bloque = 0
		else:
			bloque = 0
		avant = j.global_position
	if images != "" and n % 3 == 0:
		root.get_viewport().get_texture().get_image().save_png(images.path_join("img-%04d.png" % (n / 3)))
	return n > 2400
