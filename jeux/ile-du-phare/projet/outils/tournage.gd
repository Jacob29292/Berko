extends SceneTree
# Tournage de la bande-annonce (outil de développement) : une liste de plans joués dans le vrai jeu, caméra cinéma,
# images enregistrées une par une (30 i/s). Le montage (textes, fondus) est fait ensuite par ffmpeg.
#   godot --path . --fixed-fps 30 -s res://outils/tournage.gd -- --qualite=ultra --images=C:/d/plans --version=30
var n := 0
var jeu: Node3D
var j: CharacterBody3D
var cam: Camera3D
var images := ""
var plans: Array = []           # [nom, durée (s), préparation: Callable, caméra: Callable(t 0..1) ]
var i_plan := -1
var t_plan := 0
var duree_images := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
	DirAccess.make_dir_recursive_absolute(images)
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _lisse(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)


func _sol(p: Vector3) -> Vector3:
	return Vector3(p.x, float(jeu.hauteur(p.x, p.z)), p.z)


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node_or_null("NavigxUI")
		if ui != null:
			if ui._action_titre.is_valid():
				ui._action_titre.call()
			ui.pause_active = false
	if n == 30:
		_preparer()
	if n < 100:      # le temps que l'écran titre finisse de s'effacer
		return false
	if i_plan < 0 or t_plan >= duree_images:
		i_plan += 1
		if i_plan >= plans.size():
			return true
		t_plan = 0
		duree_images = int(float(plans[i_plan][1]) * 30.0)
		(plans[i_plan][2] as Callable).call()
		var sty0 = root.get_node_or_null("NavigxStyle")
		if sty0 != null:
			sty0.estomper(jeu, 0.0)     # rien d'estompé au début d'un plan
	var u := float(t_plan) / maxf(duree_images - 1, 1)
	(plans[i_plan][3] as Callable).call(u)
	# L'interface du jeu est cachée (les textes viennent du montage).
	var sty = root.get_node_or_null("NavigxStyle")
	if sty != null and j != null:
		sty.estomper(j, 0.0)
	var ui2 = root.get_node_or_null("NavigxUI")
	if ui2 != null and ui2 is CanvasLayer:
		ui2.visible = false
	root.get_viewport().get_texture().get_image().save_png(images.path_join("p%02d-%04d.png" % [i_plan + 1, t_plan]))
	t_plan += 1
	return false


func _preparer() -> void:
	for c in root.find_children("*", "CharacterBody3D", true, false):
		if "camera" in c and "corps" in c and c.corps != null:
			j = c
	j.camera.sensibilite = 0.0
	j.indications = false    # pas de « E  ouvrir » peint dans les plans
	jeu.fin_auto = false     # l'aube est filmée par le plan 8, sans l'écran de fin du jeu
	# Les crabes ne bougent pas pendant le tournage : sinon ils pincent le gardien hors champ (voile rouge du coup
	# reçu, lanterne qui baisse) et l'image vire au violet par à-coups.
	for cr in jeu.get_tree().get_nodes_in_group("crabes"):
		cr.set_physics_process(false)
	# La caméra du jeu ne doit plus estomper le gardien ni les obstacles (elle n'est pas celle qui filme).
	j.camera.estomper_obstacles = false
	j.camera.set_process(false)
	j.camera.set_physics_process(false)
	cam = Camera3D.new(); cam.fov = 55.0; cam.near = 0.05
	jeu.add_child(cam); cam.current = true
	var ph: Vector3 = jeu.phare.global_position
	var hs: float = jeu.phare.get_meta("hauteur_salle")
	var porte: Vector3 = jeu._porte_phare
	var cab: Node3D = null
	for e in jeu.get_children():
		if e.get_meta("dispo_type", "") == "batiment":
			cab = e
	var tc := cab.global_transform
	var d_cab: float = cab.get_meta("taille").y

	# 1. Ouverture : l'île la nuit, phare éteint, lent travelling avant.
	plans.append(["ouverture", 3.2, func() -> void: pass, func(u: float) -> void:
		var e := _lisse(u)
		cam.global_position = Vector3(-70, 40, 60).lerp(Vector3(-52, 29, 42), e)
		cam.look_at(Vector3(4, 4, -10), Vector3.UP)])
	# 2. Le gardien sort de la cabane et part sur le sentier (caméra derrière, plus basse).
	var depart: Vector3 = tc * Vector3(4.5, 0, d_cab + 3.5)
	var but: Vector3 = depart + (tc.basis * Vector3(0, 0, 1)).normalized() * 6.0
	plans.append(["sortie", 2.0, func() -> void:
		j.global_position = _sol(depart) + Vector3(0, 0.2, 0)
		var dir := (but - depart).normalized()
		j.camera.lacet = atan2(-dir.x, -dir.z)
		j.modele.rotation.y = atan2(dir.x, dir.z)
		_touche(KEY_W, true), func(u: float) -> void:
		# Angle bas, de face, légèrement de côté : il marche vers nous, la lanterne à la main.
		var dir := (but - depart).normalized()
		var cote := dir.cross(Vector3.UP)
		cam.global_position = j.global_position + dir * 2.8 + cote * 0.7 + Vector3(0, 0.55, 0)
		cam.look_at(j.global_position + Vector3(0, 1.45, 0), Vector3.UP)])
	# 3. Montage rapide des lieux : grotte, ruines, quai et barque, épave (0,9 s chacun, en orbite).
	var lieux := []
	for nom in ["EntreeGrotte", "Ruines", "Quai", "Epave"]:
		var nd: Node3D = jeu.find_child(nom, false, false)
		if nd != null:
			var c := nd.global_position
			if nom == "Quai":
				var q: Dictionary = jeu.plan["quai"]
				c = Vector3(q["depart"][0], 0, q["depart"][1]).lerp(Vector3(q["fin"][0], 0, q["fin"][1]), 0.55)
				c.y = 0.6
			lieux.append(c)
	for k in lieux.size():
		var c: Vector3 = lieux[k]
		var a0 := 0.6 + k * 1.3
		plans.append(["lieu%d" % k, 1.0, func() -> void: _touche(KEY_W, false), func(u: float) -> void:
			var a := a0 + u * 0.35
			var rr := 10.0 if k != 2 else 9.0
			if k == 2:
				a = 4.4 + u * 0.3      # le quai : du côté de la mer (le rocher ne bouche plus la vue)
			cam.global_position = c + Vector3(sin(a) * rr, 3.2, cos(a) * rr)
			cam.look_at(c + Vector3(0, 1.0, 0), Vector3.UP)])
	# 4. Combat : un crabe gardien, coup de sabre, il est retourné sur le dos.
	var coffre: Node3D = jeu.get_tree().get_nodes_in_group("coffres")[2]
	var lieu_combat := _sol(Vector3(-6.0, 0, 15.5))      # sur la plage sud, à découvert
	var tient := {"crabe": null}     # (les fonctions anonymes copient les variables : on passe par un dictionnaire)
	plans.append(["combat", 4.0, func() -> void:
		_touche(KEY_W, false)
		j.global_position = lieu_combat + Vector3(0, 0.2, 0)
		j.velocity = Vector3.ZERO
		for cr in jeu.get_tree().get_nodes_in_group("crabes"):
			if tient["crabe"] == null:
				tient["crabe"] = cr
			else:
				cr.global_position += Vector3(0, -300, 0)
		var crabe: Node3D = tient["crabe"]
		# Les palmiers trop près de la caméra masquaient l'action : on les cache le temps du plan.
		for e3 in jeu.get_children():
			if e3.has_meta("kit_vege") and (e3 as Node3D).global_position.distance_to(lieu_combat) < 9.0:
				tient[e3] = true
				(e3 as Node3D).visible = false
		crabe.set_physics_process(false)
		crabe.global_position = lieu_combat + Vector3(-1.9, 0, 0.2)
		crabe.global_position.y = jeu.hauteur(crabe.global_position.x, crabe.global_position.z)
		var vers := crabe.global_position - j.global_position
		j.modele.rotation.y = atan2(vers.x, vers.z)
		crabe.rotation.y = atan2(-vers.x, -vers.z), func(u: float) -> void:
		var crabe: Node3D = tient["crabe"]
		var t := u * 4.0
		if crabe != null and crabe.corps != null:
			crabe.corps.maj(1.0 / 30.0, Vector3.ZERO, t > 2.4)
			if is_equal_approx(snappedf(t, 1.0 / 30.0), 0.5):
				crabe.corps.attaquer()
		if is_equal_approx(snappedf(t, 1.0 / 30.0), 1.4):
			j._recharge = 0.0; j._frapper()
		if is_equal_approx(snappedf(t, 1.0 / 30.0), 1.85):
			root.get_node("NavigxPunch").eclats(crabe.global_position + Vector3.UP * 0.6, Color(1.0, 0.75, 0.4), 18)
		# Tout le corps accompagne le coup (rotation des épaules et des hanches) : élan en arrière, puis frappe.
		var vers := crabe.global_position - j.global_position
		var base_y := atan2(vers.x, vers.z)
		var elan := 0.0
		if t > 1.25 and t < 2.3:
			var w := (t - 1.25) / 1.05
			elan = -0.55 * sin(clampf(w * 2.2, 0.0, 1.0) * PI * 0.5) + 0.95 * smoothstep(0.35, 0.6, w) * (1.0 - smoothstep(0.75, 1.0, w))
		j.modele.rotation.y = base_y + elan
		# Caméra par-dessus l'épaule du gardien, petite secousse au moment de l'impact.
		var dirc := vers.normalized()
		var cote2 := dirc.cross(Vector3.UP)
		var sec := Vector3.ZERO
		if t > 1.85 and t < 2.15:
			var f := 1.0 - (t - 1.85) / 0.3
			sec = Vector3(sin(t * 90.0), cos(t * 77.0), 0) * 0.06 * f
		var mil2 := j.global_position.lerp(crabe.global_position, 0.6)
		cam.global_position = j.global_position - dirc * 1.6 + cote2 * 1.9 + Vector3(0, 1.75, 0) + sec
		cam.look_at(mil2 + Vector3(0, 0.6, 0) + sec * 0.5, Vector3.UP)])
	# 5. Le coffre s'ouvre : lueur bleue, l'éclat.
	plans.append(["coffre", 2.5, func() -> void:
		for e3 in tient:
			if e3 is Node3D:
				(e3 as Node3D).visible = true
		var crabe: Node3D = tient["crabe"]
		if crabe != null:
			crabe.global_position += Vector3(0, -300, 0)
		j.global_position = _sol(coffre.global_position + Vector3(1.4, 0, 1.0)) + Vector3(0, 0.1, 0)
		var v := coffre.global_position - j.global_position
		j.modele.rotation.y = atan2(v.x, v.z), func(u: float) -> void:
		if is_equal_approx(snappedf(u * 2.5, 1.0 / 30.0), 0.5):
			jeu.ouvrir_coffre(coffre)
		var c := coffre.global_position
		var vers_j := (j.global_position - c); vers_j.y = 0; vers_j = vers_j.normalized()
		var cote := vers_j.cross(Vector3.UP)
		var mil := (c + j.global_position) * 0.5
		cam.global_position = mil + cote * lerpf(3.4, 2.6, _lisse(u)) + Vector3(0, 1.3, 0)
		cam.look_at(mil + Vector3(0, 0.6, 0), Vector3.UP)])
	# 6. L'escalier du phare, vu d'en bas, qui monte en spirale.
	plans.append(["escalier", 2.1, func() -> void:
		j.global_position = Vector3(0, -300, 0), func(u: float) -> void:
		cam.global_position = ph + Vector3(0.2, 1.6, 0.3)
		var a := u * 1.4
		cam.look_at(ph + Vector3(sin(a) * 2.0, hs * 0.85, cos(a) * 2.0), Vector3.UP)])
	# 7. Le phare se rallume : la lampe s'allume, le faisceau balaie la mer (très large, même axe que l'ouverture).
	# 7. Le phare se rallume : en contre-plongée, près du pied du phare ; le faisceau passe au-dessus de la caméra.
	var lampe: Vector3 = jeu.faisceau.global_position
	var dehors := (porte - ph); dehors.y = 0; dehors = dehors.normalized()
	var lat := dehors.cross(Vector3.UP)
	plans.append(["rallume", 6.2, func() -> void:
		jeu.eclats = 3
		jeu.allumer_phare(), func(u: float) -> void:
		var e := _lisse(u)
		var mat: ShaderMaterial = jeu.get_meta("faisceau_mat")
		if u > 0.3:
			mat.set_shader_parameter("force", lerpf(0.85, 1.5, clampf((u - 0.3) * 3.0, 0.0, 1.0)))
		jeu.faisceau.rotation.y += 0.035     # le faisceau tourne un peu plus vite pour la bande-annonce (balayage visible)
		var pied := _sol(ph + dehors * 15.0 + lat * 4.0)
		cam.global_position = pied + Vector3(0, 1.6, 0) + lat * (-3.0 * e) + dehors * (2.0 * e)
		cam.look_at(lampe + Vector3(0, -1.0, 0), Vector3.UP)])

	# 8. L'aube (version 4) : le grand plan large de la fin du jeu ; la nuit passe à l'aube, le titre vient au montage.
	plans.append(["aube", 8.5, func() -> void:
		jeu.aube(6.0), func(u: float) -> void:
		var e := _lisse(u)
		cam.global_position = Vector3(-52, 18, 44).lerp(Vector3(-43, 12, 34), e)
		cam.look_at(jeu.COLLINE + Vector3(0, 13.0 - 1.5 * e, 0), Vector3.UP)])


func _touche(k: Key, bas: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.keycode = k; e.pressed = bas
	Input.parse_input_event(e)
