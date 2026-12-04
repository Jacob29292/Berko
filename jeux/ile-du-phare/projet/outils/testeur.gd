extends SceneTree
# Le « testeur » (outil de développement) : environ 5 minutes de vraie partie, à hauteur de joueur, avec la caméra du
# jeu (troisième personne), les crabes actifs : la plage, le quai, l'épave, chaque coffre (combat au sabre si des
# crabes approchent, touche E pour ouvrir), un coup d'œil à la carte, la cabane, le sentier, le phare, l'escalier,
# le balcon, le rallumage et l'aube. Il enregistre 2 images par seconde pour la revue.
#   godot --path . --fixed-fps 30 -s res://outils/testeur.gd -- --images=C:/d/testeur [--qualite=haut]
var n := 0
var jeu: Node3D
var j: CharacterBody3D
var images := ""
var points: Array = []     # [cible, "marche"/"course"/"coffre"/"carte"/"phare", attente (images)]
var i_point := 0
var attente := 0
var bloque := 0
var avant := Vector3.ZERO
var combat := 0
var _fin_t := 0
var mesures := 0
var obstacles := 0
var effaces := 0
var en_combat := 0
var colle_tete := 0


func _initialize() -> void:
	seed(20261201)   # même partie à chaque lancer (les crabes tirent au hasard) : comparer avant / après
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
	# La plage, le quai (aller-retour), l'épave.
	var qa := _v(p["quai"]["depart"]); var qf := _v(p["quai"]["fin"])
	points.append([_v(p["depart"]) + Vector3(-6, 0, -2), "marche", 30])
	points.append([qa + (qa - qf).normalized() * 6.0 + Vector3(0, 0, 3), "tp", 0])
	points.append([qa + (qa - qf).normalized() * 2.0, "course", 0])
	points.append([qa.lerp(qf, 0.6), "marche", 40])
	points.append([qa + (qa - qf).normalized() * 2.5, "marche", 0])
	points.append([_v(p["epave"]["ou"]) + Vector3(-6, 0, -8), "tp", 0])
	points.append([_v(p["epave"]["ou"]) + Vector3(0, 0, -4), "course", 30])
	# Les coffres, dans l'ordre du plan.
	for c in jeu.COFFRES:
		points.append([c, "tp_pres", 0])
		points.append([c, "coffre", 0])
	points.append([_v(p["depart"]), "carte", 100])
	# La cabane : dedans, la chambre, ressortir.
	var bat: Node3D = null
	for b in jeu.get_children():
		if b.has_meta("dispo_type") and b.get_meta("dispo_type") == "batiment":
			bat = b
	var g := bat.global_transform
	var porte_dehors := g * Vector3(4.5, 0, 11.2)
	var porte := g * Vector3(4.5, 0, 8.2)
	points.append([porte_dehors + (porte_dehors - porte).normalized() * 5.0, "tp", 0])
	points += [[porte_dehors, "marche", 0], [porte, "marche", 0], [g * Vector3(3.2, 0, 5.0), "marche", 45],
		[g * Vector3(5.2, 0, 4.5), "marche", 0], [g * Vector3(7.6, 0, 4.5), "marche", 0], [g * Vector3(9.2, 0, 4.0), "marche", 45],
		[g * Vector3(7.0, 0, 4.5), "marche", 0], [g * Vector3(4.6, 0, 5.5), "marche", 0], [porte, "marche", 0], [porte_dehors, "marche", 0]]
	# Le sentier jusqu'au phare, la porte, l'escalier, la salle, le balcon.
	var c: Vector3 = jeu.phare.global_position
	var e: Dictionary = jeu.phare.get_meta("escalier")
	var hs: float = jeu.phare.get_meta("hauteur_salle")
	for k in range(2, p["sentier"].size()):
		var ps := _v(p["sentier"][k])
		if Vector2(ps.x - c.x, ps.z - c.z).length() < 7.5:
			continue
		points.append([ps, "course", 0])
	points.append([c + Vector3(0, 0, 12.0), "tp", 0])
	points.append([c + Vector3(0, 0, 7.0), "marche", 0])
	points.append([c + Vector3(0, 0.1, 3.9), "phare", 40])
	points.append([c + Vector3(3.7, 0.1, 1.2), "marche", 0])
	points.append([c + Vector3(3.6, 0.1, -1.6), "marche", 0])
	var nb := 40
	var a0: float = e["a0"]; var af: float = e["a_fin"]; var rm: float = e["r_mi"]
	for k in nb + 1:
		var a := lerpf(a0, af, float(k) / nb)
		points.append([c + Vector3(sin(a) * rm, hs * k / nb + 0.1, cos(a) * rm), "marche", 0])
	points.append([c + Vector3(sin(af + 0.4) * rm, hs + 0.1, cos(af + 0.4) * rm), "marche", 0])
	points.append([c + Vector3(sin(af + 1.0) * 1.8, hs + 0.1, cos(af + 1.0) * 1.8), "marche", 40])
	points.append([c + Vector3(0, hs + 0.2, 2.5), "marche", 0])
	points.append([c + Vector3(0, hs + 0.2, 6.3), "marche", 0])
	points.append([c + Vector3(sin(0.7) * 6.3, hs + 0.2, cos(0.7) * 6.3), "marche", 60])
	points.append([c + Vector3(0, hs + 0.2, 2.0), "phare", 420])     # rallumer (la lampe est en haut) puis l'aube
	j.global_position = Vector3(_v(p["depart"]).x, jeu.hauteur(p["depart"][0], p["depart"][1]) + 0.5, _v(p["depart"]).z)


func _crabe_proche() -> Node3D:
	var meilleur: Node3D = null
	for cr in jeu.get_tree().get_nodes_in_group("crabes"):
		var d := (cr as Node3D).global_position.distance_to(j.global_position)
		if d < 3.2 and (meilleur == null or d < meilleur.global_position.distance_to(j.global_position)):
			if not ("fuit" in cr and cr.fuit):
				meilleur = cr
	return meilleur


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
		ui.pause_active = false
	if n == 20:
		if OS.get_cmdline_user_args().has("--traversees"):
			var tr := NavigxTestTraversees.new(); tr.name = "Traversees"
			tr.jeu = root.get_child(root.get_child_count() - 1) if not ("jeu" in self) else self.get("jeu")
			root.add_child(tr)
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c and "corps" in c and c.corps != null:
				j = c
		j.camera.sensibilite = 0.0
		j.camera.vitesse_touches = 0.0
		_preparer()
	if j == null or n < 30:
		return false
	if n % 15 == 0 and images != "":
		root.get_viewport().get_texture().get_image().save_png(images.path_join("t-%05d.png" % n))
	# Mesures caméra (règle IMMERSION, kit NavigxCamera), une image sur 3 : obstacle collé > 25 % de l'image, gardien effacé.
	if n % 3 == 0 and not jeu.allume:
		mesures += 1
		if NavigxCamera.part_obstacle(j.camera.camera, j) > 0.25:
			obstacles += 1
			if obstacles <= 6:
				var cam3: Camera3D = j.camera.camera
				var q3 := PhysicsRayQueryParameters3D.create(cam3.global_position, cam3.global_position - cam3.global_basis.z * 1.2, 3)
				q3.exclude = [j.get_rid()]
				var h3: Dictionary = cam3.get_world_3d().direct_space_state.intersect_ray(q3)
				print("TESTEUR obstacle image %d : caméra %s, gardien %s, devant : %s" % [n, cam3.global_position, j.global_position, (str(h3.collider.get_path()) if not h3.is_empty() else "-")])
		if NavigxCamera.joueur_efface(j, j.camera.fondus_pres):
			effaces += 1
		if j.camera.combat != null:
			en_combat += 1
		if not j.camera.dedans and j.camera.camera.global_position.distance_to(j.global_position + Vector3.UP * 1.6) < 1.5:
			colle_tete += 1
	if jeu.allume and _fin_t == 0:
		_fin_t = n
	if i_point >= points.size() or n > 10500 or (_fin_t > 0 and n > _fin_t + 420):
		print("TESTEUR fini : ", n / 30, " s, point ", i_point, "/", points.size(), ", éclats ", jeu.eclats, ", phare ", jeu.allume)
		print("TESTEUR caméra : %d images mesurées (dont %d en combat), obstacle > 25 %% : %d, gardien effacé : %d, caméra collée à la tête (dehors, < 1,5 m) : %d" % [mesures, en_combat, obstacles, effaces, colle_tete])
		return true
	var p: Array = points[i_point]
	var cible: Vector3 = p[0]
	j._invincible = 1.0     # le testeur regarde, il ne doit pas s'évanouir en boucle (les crabes attaquent quand même)
	if p[1] == "tp" or p[1] == "tp_pres":
		var q := cible
		if p[1] == "tp_pres":
			# À 6 m du coffre, du côté le plus bas (on arrive à pied, comme un joueur).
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
		i_point += 1
		return false
	var d := cible - j.global_position
	var plat := Vector3(d.x, 0, d.z)
	# Un crabe s'approche : on se tourne vers lui et on frappe (comme un joueur).
	var cr := _crabe_proche()
	if cr != null and combat < 300:
		combat += 1
		_touche(KEY_W, false)
		var dc := cr.global_position - j.global_position
		j.camera.lacet = lerp_angle(j.camera.lacet, atan2(-dc.x, -dc.z), 0.2)
		j.modele.rotation.y = atan2(dc.x, dc.z)
		if n % 12 == 0:
			j._frapper()
		return false
	if cr == null:
		combat = 0
	if attente > 0:
		attente -= 1
		_touche(KEY_W, false)
		if p[1] == "carte" and attente == 95:
			j.carte.basculer()
		if p[1] == "carte" and attente == 5:
			j.carte.basculer()
		if p[1] != "carte" and p[1] != "phare":
			j.camera.lacet += 0.02
		if attente == 0:
			i_point += 1
		return false
	var rayon := 1.6 if p[1] in ["coffre", "phare"] else 0.6
	if plat.length() < rayon and (absf(d.y) < 1.2 or cible.y == 0.0):
		if p[1] == "coffre" or p[1] == "phare":
			j._agir()
		attente = int(p[2])
		if attente == 0:
			i_point += 1
		return false
	if OS.get_cmdline_user_args().has("--trace") and n % 15 == 0 and i_point >= 36:
		print("TRACE n=%d point %d/%d %s cible %s bloque %d au_sol %s" % [n, i_point, points.size(), str(j.global_position.snapped(Vector3.ONE * 0.01)), str(cible.snapped(Vector3.ONE * 0.01)), bloque, str(j.is_on_floor())])
	_touche(KEY_W, true)
	_touche(KEY_SHIFT, p[1] == "course")
	j.camera.lacet = lerp_angle(j.camera.lacet, atan2(-plat.x, -plat.z), 0.12)
	# Coincé un instant : il saute, comme le ferait un joueur (barre d'espace).
	_touche(KEY_SPACE, bloque > 15 and bloque < 22)
	if j.global_position.distance_to(avant) < 0.005:
		bloque += 1
		if bloque > 60:
			print("TESTEUR bloqué au point ", i_point, " ", j.global_position)
			i_point += 1
			bloque = 0
	else:
		bloque = 0
	avant = j.global_position
	return false
