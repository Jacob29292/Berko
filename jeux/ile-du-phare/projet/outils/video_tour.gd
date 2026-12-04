extends SceneTree
# Le tour de l'île en vidéo (outil de développement) : une caméra libre fait le tour de chaque lieu (orbite lente),
# puis montre les intérieurs (panoramiques). Pour la vidéo de fin de semaine.
#   godot --path . --write-movie C:/d/tour.avi --fixed-fps 30 -s res://outils/video_tour.gd -- --images=C:/d/img
var n := 0
var jeu: Node3D
var cam: Camera3D
var plans: Array = []          # [genre, a, b, c, d, duree] ; genre "orbite" ou "pano"
var i_plan := 0
var t_plan := 0
var images := ""
const DUREE := 150             # images par plan (5 s)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
	if images != "":
		DirAccess.make_dir_recursive_absolute(images)
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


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
	if n < 40:
		return false
	if i_plan >= plans.size():
		return true
	var p: Array = plans[i_plan]
	var u := float(t_plan) / DUREE
	var e := u * u * (3.0 - 2.0 * u)
	match p[0]:
		"orbite":
			# [centre, rayon, hauteur, angle de départ, balayage]
			var centre: Vector3 = p[1]
			var a: float = float(p[4]) + float(p[5]) * e
			var pos := centre + Vector3(sin(a) * float(p[2]), float(p[3]), cos(a) * float(p[2]))
			cam.global_position = pos
			cam.look_at(centre, Vector3.UP)
		"pano":
			# [position, cible de départ, cible d'arrivée]
			var pos2: Vector3 = p[1]
			cam.global_position = pos2
			cam.look_at((p[2] as Vector3).lerp(p[3], e), Vector3.UP)
		"travelling":
			# [départ, arrivée, cible de départ, cible d'arrivée]
			cam.global_position = (p[1] as Vector3).lerp(p[2], e)
			cam.look_at((p[3] as Vector3).lerp(p[4], e), Vector3.UP)
	if images != "" and t_plan % 3 == 0 and t_plan > 2:
		root.get_viewport().get_texture().get_image().save_png(images.path_join("img-%04d.png" % (n / 3)))
	t_plan += 1
	if t_plan > DUREE:
		t_plan = 0
		i_plan += 1
	return false


func _preparer() -> void:
	for c in root.find_children("*", "CharacterBody3D", true, false):
		if "camera" in c:
			c.global_position = Vector3(0, -200, 0)
			c.set_physics_process(false)
			c.set_process(false)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.05
	jeu.add_child(cam)
	cam.current = true
	var sol := func(p: Vector3) -> Vector3:
		return Vector3(p.x, float(jeu.hauteur(p.x, p.z)), p.z)
	# 1. L'île de haut, en travelling vers la cabane.
	plans.append(["travelling", Vector3(-55, 32, 45), Vector3(-30, 16, 22), Vector3(0, 0, -5), Vector3(-12, 2, -1)])
	# 2. La cabane.
	var cab: Node3D = null
	for e in jeu.get_children():
		if e.get_meta("dispo_type", "") == "batiment":
			cab = e
	if cab != null:
		var t := cab.global_transform
		var w: float = cab.get_meta("taille").x; var d: float = cab.get_meta("taille").y
		plans.append(["orbite", t * Vector3(w / 2.0, 1.5, d / 2.0), 15.0, 3.5, cab.global_rotation.y + 0.3, 1.4])
	# 3. Le quai et la barque.
	var q: Dictionary = jeu.plan["quai"]
	var qa := Vector3(q["depart"][0], 0, q["depart"][1]); var qb := Vector3(q["fin"][0], 0, q["fin"][1])
	plans.append(["orbite", qa.lerp(qb, 0.45) + Vector3(0, 0.8, 0), 11.0, 3.0, 2.2, 1.2])
	# 4. L'épave.
	if jeu.plan.has("epave"):
		var ep: Vector3 = sol.call(Vector3(jeu.plan["epave"]["ou"][0], 0, jeu.plan["epave"]["ou"][1]))
		plans.append(["orbite", ep + Vector3(0, 1.0, 0), 12.0, 3.2, 0.2, 1.3])
	# 5. La grotte.
	var gr: Node3D = jeu.find_child("EntreeGrotte", false, false)
	if gr != null:
		var g := gr.global_position + Vector3(0, 1.6, 0)
		plans.append(["orbite", g, 9.0, 1.8, gr.global_rotation.y - 0.6, 1.1])
	# 6. Les ruines.
	var ru: Node3D = jeu.find_child("Ruines", false, false)
	if ru != null:
		plans.append(["orbite", ru.global_position + Vector3(0, 1.2, 0), 13.0, 4.0, 1.0, 1.4])
	# 7. Le phare : de loin puis le pied.
	var c: Vector3 = jeu.phare.global_position
	var hs: float = jeu.phare.get_meta("hauteur_salle")
	plans.append(["orbite", c + Vector3(0, hs * 0.55, 0), 30.0, 2.0, 0.4, 1.0])
	plans.append(["travelling", c + Vector3(4.0, 1.6, 12.0), c + Vector3(1.0, 1.7, 7.4), c + Vector3(0, 2.0, 5.6), c + Vector3(0, 1.8, 3.0)])
	# 8. Les intérieurs : la cabane (les deux pièces), le bas du phare, l'escalier, la salle du gardien, le balcon.
	if cab != null:
		var t := cab.global_transform
		plans.append(["pano", t * Vector3(10.5, 1.9, 7.6), t * Vector3(9.0, 1.4, 1.0), t * Vector3(2.5, 1.4, 6.0)])
	plans.append(["pano", c + Vector3(2.0, 1.8, 2.5), c + Vector3(-3.0, 1.5, -3.0), c + Vector3(-2.0, 9.0, 2.0)])
	plans.append(["pano", c + Vector3(0.3, 1.6, 0.2), c + Vector3(-3.5, hs * 0.25, -2.0), c + Vector3(0.05, hs + 3.0, 0.4)])
	plans.append(["pano", c + Vector3(-2.0, hs + 1.9, -1.5), c + Vector3(2.0, hs + 1.2, 2.5), c + Vector3(3.5, hs + 1.2, -1.0)])
	# Le balcon : on regarde l'île et la mer depuis le haut.
	var dp: Vector3 = jeu._porte_phare - c; dp.y = 0; dp = dp.normalized()
	var cab_pos := cab.global_position if cab != null else c + Vector3(-20, 0, 20)
	plans.append(["pano", c + dp * 6.8 + Vector3(0, hs + 1.8, 0), cab_pos, qa.lerp(qb, 0.5)])
	# --plans=4,8 : ne tourner que ces plans (numéros à partir de 0), pour revoir un lieu vite.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--plans="):
			var garde := []
			for s in a.substr(8).split(","):
				if int(s) < plans.size():
					garde.append(plans[int(s)])
			plans = garde
