extends SceneTree
# Le film d'une vraie partie (outil de développement) : le gardien est piloté comme par un joueur, avec la caméra du
# jeu, les crabes actifs ; chaque image est enregistrée (30 i/s) dans un dossier par séquence, pour le montage :
#   arrivee · cabane · carte · combat (+ coffre qui s'ouvre) · ceinture · escalier · phare (rallumage, aube, titre)
#   godot --path . --resolution 1920x1080 --fixed-fps 30 -s res://outils/film_partie.gd -- --images=C:/d/film --qualite=ultra
var n := 0
var jeu: Node3D
var j: CharacterBody3D
var images := ""
var points: Array = []     # [cible, sorte, attente] ; sorte : marche, course, coffre, carte, phare, tp, tp_pres, seq, ceinture, eclats
var i_point := 0
var attente := 0
var bloque := 0
var avant := Vector3.ZERO
var combat := 0
var seq := ""
var k_img := 0
var cam_ceinture: Camera3D
var cam_plan: Camera3D
var _pause := 0
var _fin_t := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
	DirAccess.make_dir_recursive_absolute(images)
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _touche(k: Key, bas: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.keycode = k; e.pressed = bas
	Input.parse_input_event(e)


func _v(a) -> Vector3:
	return Vector3(a[0], 0, a[1])


func _preparer() -> void:
	var p: Dictionary = jeu.plan
	var bat: Node3D = null
	for b in jeu.get_children():
		if b.has_meta("dispo_type") and b.get_meta("dispo_type") == "batiment":
			bat = b
	var g := bat.global_transform
	var porte_dehors := g * Vector3(4.5, 0, 11.2)
	var porte := g * Vector3(4.5, 0, 8.2)
	# 1. L'arrivée de nuit : du réveil sur la plage jusqu'à la porte de la cabane.
	points.append([Vector3.ZERO, "seq:arrivee", 0])
	points.append([porte_dehors + (porte_dehors - porte).normalized() * 9.0 + Vector3(2, 0, 0), "marche", 0])
	points.append([porte_dehors, "marche", 0])
	# 2. La cabane : la pièce à vivre, la chambre, ressortir.
	points.append([Vector3.ZERO, "seq:cabane", 0])
	points += [[porte, "marche", 0], [g * Vector3(3.2, 0, 5.0), "marche", 50], [g * Vector3(5.2, 0, 4.5), "marche", 0],
		[g * Vector3(7.6, 0, 4.5), "marche", 0], [g * Vector3(9.2, 0, 4.0), "marche", 40], [g * Vector3(4.6, 0, 5.5), "marche", 0],
		[porte, "marche", 0], [porte_dehors, "marche", 0]]
	# 3. La carte, sur le pas de la porte.
	points.append([Vector3.ZERO, "seq:carte", 0])
	points.append([porte_dehors + (porte_dehors - porte).normalized() * 1.5, "carte", 120])
	# 4. Le combat et le coffre (le coffre gardé par le plus de crabes).
	var c_choisi: Vector3 = jeu.COFFRES[0]
	var plus := -1.0
	for ic in range(1, jeu.COFFRES.size()):     # pas celui de la grotte : trop serré pour filmer un combat
		var c: Vector3 = jeu.COFFRES[ic]
		if jeu.hauteur(c.x, c.z) < 0.4:
			continue     # celui du quai : on s'y retrouve dans l'eau, coincé sous le quai
		# Le coffre de la plage (le plus bas après le quai) : terrain dégagé pour filmer combat et ouverture.
		var hh: float = jeu.hauteur(c.x, c.z)
		if plus < 0 or hh < plus:
			plus = hh; c_choisi = c
	points.append([c_choisi, "tp_pres", 0])
	points.append([c_choisi, "crabes", 0])     # mise en scène : deux crabes gardent ce coffre (2e combat, de près)
	points.append([Vector3.ZERO, "seq:combat", 0])
	points.append([c_choisi, "coffre", 95])
	# 5. L'éclat sur la ceinture (plan rapproché).
	points.append([Vector3.ZERO, "seq:ceinture", 0])
	points.append([Vector3.ZERO, "ceinture", 100])
	points.append([Vector3.ZERO, "eclats", 0])     # (hors champ) les deux autres coffres
	points.append([Vector3.ZERO, "pause", 70])     # le temps que leurs éclats arrivent à la ceinture (hors champ)
	# 6. Le phare : le sentier, la porte, l'escalier, la salle.
	var cp: Vector3 = jeu.phare.global_position
	var e: Dictionary = jeu.phare.get_meta("escalier")
	var hs: float = jeu.phare.get_meta("hauteur_salle")
	points.append([cp + Vector3(0, 0, 14.0), "tp", 0])
	points.append([Vector3.ZERO, "seq:escalier", 0])
	points.append([cp + Vector3(0, 0, 7.0), "marche", 0])
	points.append([cp + Vector3(0, 0.1, 3.9), "marche", 0])
	points.append([cp + Vector3(3.7, 0.1, 1.2), "marche", 0])
	points.append([cp + Vector3(3.6, 0.1, -1.6), "marche", 0])
	var nb2 := 40
	var a0: float = e["a0"]; var af: float = e["a_fin"]; var rm: float = e["r_mi"]
	for k in nb2 + 1:
		var a := lerpf(a0, af, float(k) / nb2)
		points.append([cp + Vector3(sin(a) * rm, hs * k / nb2 + 0.1, cos(a) * rm), "course" if k < nb2 - 4 else "marche", 0])
	points.append([cp + Vector3(sin(af + 0.4) * rm, hs + 0.1, cos(af + 0.4) * rm), "marche", 0])
	points.append([cp + Vector3(sin(af + 1.0) * 1.8, hs + 0.1, cos(af + 1.0) * 1.8), "marche", 0])
	# 7. Rallumer : la lampe, puis la fin du jeu (aube et titre).
	points.append([cp + Vector3(0, hs + 0.2, 2.5), "marche", 0])
	points.append([Vector3.ZERO, "seq:phare", 0])
	points.append([cp + Vector3(0, hs + 0.2, 6.3), "marche", 0])
	points.append([cp + Vector3(sin(0.5) * 6.3, hs + 0.2, cos(0.5) * 6.3), "phare", 0])
	var dp: Dictionary = p
	j.global_position = Vector3(_v(dp["depart"]).x, jeu.hauteur(dp["depart"][0], dp["depart"][1]) + 0.5, _v(dp["depart"]).z)


func _crabe_proche() -> Node3D:
	var meilleur: Node3D = null
	for cr in jeu.get_tree().get_nodes_in_group("crabes"):
		var d := (cr as Node3D).global_position.distance_to(j.global_position)
		if d < 3.0 and (meilleur == null or d < meilleur.global_position.distance_to(j.global_position)):
			meilleur = cr
	return meilleur


func _image() -> void:
	if seq == "":
		return
	var dossier := images.path_join(seq)
	DirAccess.make_dir_recursive_absolute(dossier)
	root.get_viewport().get_texture().get_image().save_jpg(dossier.path_join("f-%05d.jpg" % k_img), 0.93)
	k_img += 1


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
		ui.pause_active = false
	if n == 20:
		for cc in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in cc and "corps" in cc and cc.corps != null:
				j = cc
		j.camera.sensibilite = 0.0
		j.camera.vitesse_touches = 0.0
		_preparer()
	if j == null or n < 40:
		return false
	_image()
	if jeu.allume and _fin_t == 0:
		_fin_t = n
	if _fin_t > 0:
		return n > _fin_t + 450
	if i_point >= points.size() or n > 12000:
		print("FILM fini sans rallumage : point ", i_point)
		return true
	var p: Array = points[i_point]
	var cible: Vector3 = p[0]
	var sorte: String = p[1]
	j._invincible = 1.0
	if sorte.begins_with("seq:"):
		seq = sorte.substr(4)
		k_img = 0
		print("FILM séquence ", seq, " à l'image ", n)
		i_point += 1
		return false
	if sorte == "tp" or sorte == "tp_pres":
		var q := cible
		if sorte == "tp_pres":
			var dir := Vector3(1, 0, 0)
			var meilleur := INF
			for k in 8:
				var dd := Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0))
				var h: float = absf(float(jeu.hauteur(cible.x + dd.x * 6.0, cible.z + dd.z * 6.0)) - float(jeu.hauteur(cible.x, cible.z)))
				if jeu.hauteur(cible.x + dd.x * 6.0, cible.z + dd.z * 6.0) > -0.2 and h < meilleur:
					meilleur = h; dir = dd
			q = cible + dir * 6.0
		j.global_position = Vector3(q.x, float(jeu.hauteur(q.x, q.z)) + 0.6, q.z)
		j.velocity = Vector3.ZERO
		var vers_c := cible - q
		j.camera.lacet = atan2(-vers_c.x, -vers_c.z)
		seq = ""     # pas d'image pendant le saut
		i_point += 1
		return false
	if sorte == "crabes":
		var libres := []
		for crb in jeu.get_tree().get_nodes_in_group("crabes"):
			if (crb as Node3D).global_position.distance_to(j.global_position) > 15.0:
				libres.append(crb)
		for k2 in mini(2, libres.size()):
			var crb: Node3D = libres[k2]
			var pc2: Vector3 = j.global_position.lerp(cible, 0.45) + Vector3(cos(k2 * 2.5) * 2.0, 0, sin(k2 * 2.5) * 2.0)
			crb.global_position = Vector3(pc2.x, float(jeu.hauteur(pc2.x, pc2.z)) + 0.3, pc2.z)
			crb._origine = crb.global_position
		combat = 0
		i_point += 1
		return false
	if sorte == "pause":
		seq = ""
		_pause += 1
		if _pause >= int(p[2]):
			_pause = 0
			i_point += 1
		return false
	if sorte == "eclats":
		for c in jeu.get_tree().get_nodes_in_group("coffres"):
			jeu.ouvrir_coffre(c)
		i_point += 1
		return false
	if sorte == "ceinture":
		if cam_ceinture == null:
			cam_ceinture = Camera3D.new(); cam_ceinture.fov = 40.0
			jeu.add_child(cam_ceinture); cam_ceinture.current = true
			attente = int(p[2])
		var av := Vector3(sin(j.modele.rotation.y), 0, cos(j.modele.rotation.y))
		var cote := av.cross(Vector3.UP)
		var u := 1.0 - float(attente) / float(p[2])
		cam_ceinture.global_position = j.global_position - av * lerpf(1.6, 1.15, u) + cote * lerpf(-0.9, -0.5, u) + Vector3(0, 1.25, 0)
		cam_ceinture.look_at(j.global_position + Vector3(0, 0.95, 0) - av * 0.1)
		attente -= 1
		if attente <= 0:
			cam_ceinture.current = false
			j.camera.camera.current = true
			i_point += 1
		return false
	var d := cible - j.global_position
	var plat := Vector3(d.x, 0, d.z)
	var cr := _crabe_proche()
	if cr != null and combat < 360 and seq in ["arrivee", "combat", "carte"]:
		combat += 1
		_touche(KEY_W, false)
		var dc := cr.global_position - j.global_position
		j.camera.lacet = lerp_angle(j.camera.lacet, atan2(-dc.x, -dc.z) + 0.35, 0.08)
		j.modele.rotation.y = atan2(dc.x, dc.z)
		if n % 14 == 0:
			j._frapper()
		return false
	if attente > 0:
		attente -= 1
		_touche(KEY_W, false)
		if sorte == "carte" and attente == int(p[2]) - 10:
			j.carte.basculer()
		if sorte == "carte" and attente == 12:
			j.carte.basculer()
		if sorte == "marche":
			j.camera.lacet += 0.012
		if attente == 0:
			if cam_plan != null and sorte == "coffre":
				cam_plan.current = false
				j.camera.camera.current = true
			i_point += 1
		return false
	var rayon := 1.5 if sorte in ["coffre", "phare"] else 0.6
	if plat.length() < rayon and (absf(d.y) < 1.2 or cible.y == 0.0):
		if sorte == "coffre":
			# Gros plan : caméra basse, de côté, qui voit le couvercle, la lueur et l'éclat qui vole vers la ceinture.
			# Le vrai coffre (le plan ne donne pas sa hauteur : la caméra se retrouvait sous la colline).
			for cf in jeu.get_tree().get_nodes_in_group("coffres_tous"):
				if Vector2(cf.global_position.x - cible.x, cf.global_position.z - cible.z).length() < 1.0:
					cible = cf.global_position
			var vers_g: Vector3 = j.global_position - cible; vers_g.y = 0; vers_g = vers_g.normalized()
			var lat := vers_g.cross(Vector3.UP)
			cam_plan = Camera3D.new(); cam_plan.fov = 50.0
			jeu.add_child(cam_plan)
			var pc: Vector3 = cible + lat * 2.4 + vers_g * 0.8
			pc.y = maxf(cible.y, float(jeu.hauteur(pc.x, pc.z))) + 1.2
			cam_plan.global_position = pc
			cam_plan.look_at(cible + vers_g * 0.5 + Vector3(0, 0.7, 0))
			cam_plan.current = true
			j._agir()
		elif sorte == "phare":
			# Depuis le balcon : on regarde la lanterne au-dessus, la lampe s'allume et le faisceau part.
			var lampe: Vector3 = jeu.faisceau.global_position
			var dh: Vector3 = j.global_position - jeu.phare.global_position; dh.y = 0; dh = dh.normalized()
			cam_plan = Camera3D.new(); cam_plan.fov = 60.0
			jeu.add_child(cam_plan)
			cam_plan.global_position = j.global_position + dh * 5.0 + dh.cross(Vector3.UP) * 2.5 + Vector3(0, 1.2, 0)   # hors de la rambarde : on voit toute la lanterne
			cam_plan.look_at(lampe + Vector3(0, -0.5, 0))
			cam_plan.current = true
			jeu.allumer_phare()     # en haut, sur le balcon (dans le jeu : touche E à la porte)
		attente = int(p[2])
		if attente == 0:
			i_point += 1
		return false
	_touche(KEY_W, true)
	_touche(KEY_SHIFT, sorte == "course")
	j.camera.lacet = lerp_angle(j.camera.lacet, atan2(-plat.x, -plat.z), 0.08)
	_touche(KEY_SPACE, bloque > 15 and bloque < 22)
	if j.global_position.distance_to(avant) < 0.005:
		bloque += 1
		if bloque > 60:
			print("FILM bloqué au point ", i_point, " ", j.global_position)
			i_point += 1
			bloque = 0
	else:
		bloque = 0
	avant = j.global_position
	return false
