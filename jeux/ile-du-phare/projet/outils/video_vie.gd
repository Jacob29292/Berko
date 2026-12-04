extends SceneTree
# « L'île vivante » (vidéo de 38 s, sans musique) : la petite vie de la nuit (kit NavigxVie), en jeu.
#   godot --path . --write-movie C:/d/vie.avi --fixed-fps 30 -s res://outils/video_vie.gd
# 1. lucioles et papillons autour de la lanterne de la cabane ; 2. le gardien avance sur le quai, les oiseaux endormis
# s'envolent (caméra du jeu) ; 3. il approche des petits crabes de la plage, ils fuient vers l'eau ; 4. le fanion
# au vent puis la fumée de la cheminée ; 5. la vue large de l'île.
var n := 0
var jeu: Node3D
var j: CharacterBody3D
var vie: Node3D
var cam: Camera3D
const F0 := 60
var marche_vers := Vector3.INF
var crabe: Node3D
var vise_lisse := Vector3.ZERO
var lan := Vector3.ZERO


func _initialize() -> void:
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _touche(k: Key, bas: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.keycode = k; e.pressed = bas
	Input.parse_input_event(e)


func _poser_joueur(p: Vector3, regard: Vector3) -> void:
	var y: float = maxf(jeu.hauteur(p.x, p.z), jeu._niveau_quai if p.distance_to(Vector3(-35, 0, 5)) < 9.0 else -INF)
	j.global_position = Vector3(p.x, y + 0.2, p.z)
	j.velocity = Vector3.ZERO
	var d := regard - p
	j.camera.lacet = atan2(-d.x, -d.z)


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node_or_null("NavigxUI")
		if ui != null:
			if ui._action_titre.is_valid():
				ui._action_titre.call()
			ui.pause_active = false
	if n == 20:
		j = jeu.joueur
		vie = jeu.get_node("Vie")
		j.camera.sensibilite = 0.0
		for cr in jeu.get_tree().get_nodes_in_group("crabes"):
			cr.set_physics_process(false); cr.global_position += Vector3(0, -300, 0)
		cam = Camera3D.new(); cam.fov = 55; jeu.add_child(cam); cam.current = true
		# La lanterne posée sur les caisses devant la cabane : l'essaim le plus proche de la cabane.
		var cab := Vector3(-12.5, 0, -1.0)
		for c in jeu.get_children():
			if c.has_meta("cheminee"):
				cab = (c as Node3D).global_position
		var mieux := INF
		for l in vie.find_children("Lucioles*", "Node3D", false, false):
			var dl := (l as Node3D).global_position.distance_to(cab)
			if dl < mieux:
				mieux = dl; lan = (l as Node3D).global_position
		_poser_joueur(Vector3(-20, 0, -8), Vector3(-20, 0, -12))
	if n < F0:
		return false
	var f := n - F0
	var q: Dictionary = jeu.plan["quai"]
	var qa: Vector3 = jeu._v3(q["depart"]); var qb: Vector3 = jeu._v3(q["fin"])
	var qd := (qb - qa).normalized()
	# --- 1. Lucioles (0-7 s) : orbite lente autour de la lanterne.
	if f < 210:
		var u := f / 210.0
		var a := 0.9 + 0.8 * u
		cam.global_position = lan + Vector3(sin(a) * 3.4, 1.5, cos(a) * 3.4)
		cam.look_at(lan + Vector3(0, 0.9, 0))
		if f == 120:
			_poser_joueur(qa.lerp(qb, 0.0) + qd * 0.3, qb)
	# --- 2. Les oiseaux du quai (7-17 s) : la caméra du jeu, le gardien marche vers le bout du quai.
	elif f < 510:
		if f == 210:
			cam.current = false
			j.camera.camera.current = true
			j.camera.reglage_dehors = {"epaule": 0.5, "hauteur": 1.5, "recul": 3.3}   # plus près : on voit les oiseaux
		if f == 270:
			marche_vers = qa.lerp(qb, 0.5)   # 2 s pour voir les oiseaux endormis, puis il avance
		if f > 420:
			marche_vers = Vector3.INF   # il s'arrête et regarde les oiseaux partir vers le large
			j.camera.tangage = lerpf(j.camera.tangage, 0.12, 0.03)
		if f == 480:
			# Mise en place des petits crabes : trois d'entre eux sur le sable sec du milieu de la plage du sud.
			# Depuis la mer vers la terre : le premier sable sec (40 cm au-dessus de l'eau), au milieu de la plage.
			var z := 34.0
			while z > 5.0 and float(jeu.hauteur(-12.0, z)) < 0.4:
				z -= 0.25
			var spot := Vector3(-12.0, 0, z - 1.0)   # loin de l'épave (x = 2)
			print("VIDEO crabes en ", spot, " h=", jeu.hauteur(spot.x, spot.z))
			var dec := [Vector3.ZERO, Vector3(0.7, 0, 0.35), Vector3(-0.6, 0, 0.45)]
			for k in 3:
				var d: Dictionary = vie._crabes[k]
				var c: Node3D = d["n"]
				var p2: Vector3 = spot + dec[k]
				c.global_position = Vector3(p2.x, jeu.hauteur(p2.x, p2.z), p2.z)
				c.visible = true
				d["etat"] = 0; d["t"] = 0.0
			crabe = vie._crabes[0]["n"]
	# --- 3. Les petits crabes (17-25 s) : caméra basse près d'un crabe, le gardien arrive, ils filent vers l'eau.
	elif f < 750:
		if f == 510:
			marche_vers = Vector3.INF
			_touche(KEY_W, false)
			var cp := crabe.global_position
			var vers_terre := Vector3(0, 0, -1)   # le gardien descend de la dune vers la mer
			_poser_joueur(cp + vers_terre * 7.5, cp)
			vise_lisse = cp
			cam.current = true
			vise_lisse = cp
		if f == 560:
			marche_vers = crabe.global_position + (j.global_position - crabe.global_position).normalized() * 2.5   # il s'arrête avant
		if f == 510:
			lan = crabe.global_position + Vector3(2.6, 0.75, 0.9)   # caméra fixe, basse, de côté : la mer derrière
		var cp2 := crabe.global_position
		vise_lisse = vise_lisse.lerp(cp2 if crabe.visible else vise_lisse, 0.06)
		cam.global_position = lan
		cam.look_at(vise_lisse.lerp(lan + (vise_lisse - lan).normalized() * 3.0, 0.0) + Vector3(0, 0.1, 0))
	# --- 4. Le fanion (25-28 s), puis la fumée de la cheminée (28-31 s).
	elif f < 840:
		marche_vers = Vector3.INF
		_touche(KEY_W, false)
		var dr: Node3D = vie.get_node("Drapeau")
		var u2 := (f - 750) / 90.0
		var haut := dr.global_position + Vector3(0.6, 3.3, 0)
		cam.global_position = haut + Vector3(-0.8, -0.5, 3.4) + Vector3(0.6, 0.2, 0) * u2
		cam.look_at(haut)
	elif f < 930:
		var fu: Node3D = vie.get_node("Fumee")
		var u4 := (f - 840) / 90.0
		var vise := fu.global_position + Vector3(0.5, 1.8, 0)
		cam.global_position = vise + Vector3(9.0, -1.5, 9.0) + Vector3(-1.0, 0.3, 0.8) * u4
		cam.look_at(vise + Vector3(0, 0.4 * u4, 0))
	# --- 5. La vue large (31-38 s).
	elif f < 1140:
		var u3 := (f - 930) / 210.0
		var e3 := u3 * u3 * (3.0 - 2.0 * u3)
		var a3 := -2.3 + 0.45 * e3
		var centre := Vector3(0, 0, -10)
		cam.global_position = centre + Vector3(sin(a3) * (55.0 + 15.0 * e3), 22.0 + 10.0 * e3, cos(a3) * (55.0 + 15.0 * e3))
		cam.look_at(centre + Vector3(0, 2, 0))
	else:
		return true
	# La marche du gardien : touche W, la caméra du jeu tournée vers le but.
	if marche_vers != Vector3.INF:
		var dv := marche_vers - j.global_position
		var plat := Vector3(dv.x, 0, dv.z)
		if plat.length() > 0.6:
			_touche(KEY_W, true)
			j.camera.lacet = lerp_angle(j.camera.lacet, atan2(-plat.x, -plat.z), 0.1)
		else:
			_touche(KEY_W, false)
	else:
		_touche(KEY_W, false)
	return false
