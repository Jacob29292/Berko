extends SceneTree
# Kit Navigx — le test caméra (règle IMMERSION), pour n'importe quel jeu :
#   godot --path . --fixed-fps 30 -s res://navigx/navigx_test_camera.gd [-- --images=C:/dossier]
# Le joueur (le CharacterBody3D qui a « camera », une NavigxCamera) marche comme un vrai joueur (touches W et Maj)
# d'un point de visite à l'autre : les nœuds du groupe « navigx_visite », dans l'ordre de leur nom. Une méta
# « attente » (en images) le fait s'arrêter et regarder autour. À chaque image on vérifie :
#   - la caméra n'est jamais dans un objet solide et voit la tête du joueur (rien entre les deux) ;
#   - le joueur occupe au moins 10 % de la hauteur de l'image et sa tête est dans l'écran ;
#   - aucun texte peint (groupe « navigx_indication », voir NavigxMonde) ne dépasse 8 % de la hauteur de l'écran ;
#   - aucun obstacle à moins de 1,2 m de la caméra ne bouche plus de 25 % de l'image (sauf s'il est effacé en trame),
#     et le joueur n'est jamais effacé (seul son chapeau peut l'être, tout près) ;
#   - aucun texte « plat » dans le monde : un Label3D visible qui n'est pas une indication du kit (NavigxMonde) ni
#     écrit sur la carte papier (le look par défaut d'un jeu Navigx : textes peints, jamais d'étiquette blanche).
var n := 0
var jeu: Node
var j: CharacterBody3D
var points: Array = []
var i_point := 0
var attente := 0
var bloque := 0
var avant := Vector3.ZERO
var images := ""
var testees := 0
var fautes_camera := 0
var fautes_joueur := 0
var fautes_texte := 0
var fautes_obstacle := 0
var fautes_efface := 0
var textes_plats := {}
var details := []
var _branche := false


func _initialize() -> void:
	# Hasard fixé : les crabes, le vent, les errances tirent au hasard (randf) ; sans graine, deux passages ne voient pas
	# la même chose (île test : 4 fautes « joueur trop petit » puis 0 au passage suivant).
	seed(20261201)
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


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node_or_null("NavigxUI")
		if ui != null:
			if ui._action_titre.is_valid():
				ui._action_titre.call()
		if ui != null:
			ui.pause_active = false   # pas de pause si la fenêtre perd le focus pendant le test
	if n == 20:
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c and c.camera is NavigxCamera:
				j = c
		if j == null:
			print("TEST_CAMERA pas de joueur (CharacterBody3D avec une NavigxCamera « camera »)")
			return true
		j.camera.sensibilite = 0.0
		j.camera.vitesse_touches = 0.0
		var marques := jeu.get_tree().get_nodes_in_group("navigx_visite")
		marques.sort_custom(func(a, b): return str(a.name) < str(b.name))
		for m in marques:
			points.append([(m as Node3D).global_position, int(m.get_meta("attente", 0)), bool(m.get_meta("course", false))])
		print("TEST_CAMERA points de visite : ", points.size())
	if j == null or n < 30:
		return false
	if i_point >= points.size() or n > 6000:
		_touche(KEY_W, false)
		print("TEST_CAMERA images testées : %d, caméra dans un objet ou vue cachée : %d, joueur trop petit ou tête hors de l'écran : %d, texte trop grand : %d, textes plats : %d, obstacle > 25 %% (1 image sur 3) : %d, joueur effacé : %d" % [testees, fautes_camera, fautes_joueur, fautes_texte, textes_plats.size(), fautes_obstacle, fautes_efface])
		for t in textes_plats: print("  TEXTE PLAT ", t)
		for d in details: print("  ", d)
		return true
	var p: Array = points[i_point]
	var cible: Vector3 = p[0]
	var dv := cible - j.global_position
	var plat := Vector3(dv.x, 0, dv.z)
	if attente > 0:
		attente -= 1
		_touche(KEY_W, false)
		j.camera.lacet += 0.025
		if attente == 0:
			i_point += 1
	elif plat.length() < 0.6 and absf(dv.y) < 1.2:
		attente = int(p[1])
		if attente == 0:
			i_point += 1
	else:
		_touche(KEY_W, true)
		_touche(KEY_SHIFT, p[2])
		j.camera.lacet = lerp_angle(j.camera.lacet, atan2(-plat.x, -plat.z), 0.15)
		if j.global_position.distance_to(avant) < 0.005:
			bloque += 1
			if bloque > 45:
				print("TEST_CAMERA bloqué au point ", i_point, " ", j.global_position)
				i_point += 1
				bloque = 0
		else:
			bloque = 0
		avant = j.global_position
	# Vérifié juste avant le dessin de l'image (la caméra a fini de bouger) : ce que le joueur voit vraiment.
	if n > 45 and not _branche:
		_branche = true
		RenderingServer.frame_pre_draw.connect(func(): if j != null and i_point < points.size(): _verifier())
	if images != "" and n % 6 == 0:
		root.get_viewport().get_texture().get_image().save_png(images.path_join("c-%05d.png" % n))
	return false


func _verifier() -> void:
	var cam: Camera3D = j.camera.camera
	var espace := j.get_world_3d().direct_space_state
	var pc := cam.global_position
	var sp := PhysicsShapeQueryParameters3D.new()
	var boule := SphereShape3D.new(); boule.radius = 0.06
	sp.shape = boule
	sp.transform = Transform3D(Basis(), pc)
	sp.exclude = [j.get_rid()]
	var dedans := espace.intersect_shape(sp, 1)
	var q := PhysicsRayQueryParameters3D.create(pc, j.global_position + Vector3.UP * 1.5)
	q.exclude = [j.get_rid()]
	var cache := espace.intersect_ray(q)
	testees += 1
	if not dedans.is_empty() or not cache.is_empty():
		fautes_camera += 1
		if details.size() < 10:
			details.append("image %d : %s" % [n, "caméra DANS " + str(dedans[0].collider.get_parent().name) if not dedans.is_empty() else "vue cachée par " + str((cache.collider as Node).get_parent().name)])
	var vp := cam.get_viewport().get_visible_rect().size
	var tete := j.global_position + Vector3.UP * 1.75
	if attente == 0:
		if cam.is_position_behind(tete):
			fautes_joueur += 1
			if details.size() < 10: details.append("image %d : tete derriere la camera" % n)
		else:
			var st := cam.unproject_position(tete); var sp2 := cam.unproject_position(j.global_position)
			var part := absf(sp2.y - st.y) / vp.y
			if part < 0.10 or st.y < vp.y * 0.03 or st.y > vp.y * 0.97 or st.x < 0.0 or st.x > vp.x:
				fautes_joueur += 1
				if details.size() < 10: details.append("image %d : joueur %.0f %% de la hauteur, tete en (%.0f, %.0f), camera a %.1f m, point %d, joueur %s" % [n, part * 100.0, st.x, st.y, cam.global_position.distance_to(tete), i_point, str(j.global_position.snapped(Vector3.ONE * 0.1))])
	if n % 3 == 0:
		if NavigxCamera.part_obstacle(cam, j) > 0.25:
			fautes_obstacle += 1
			if details.size() < 10: details.append("image %d : obstacle > 25 %% de l'image" % n)
		if NavigxCamera.joueur_efface(j, j.camera.fondus_pres):
			fautes_efface += 1
	if n % 30 == 0:
		for l in jeu.find_children("*", "Label3D", true, false):
			var lab3 := l as Label3D
			if lab3.is_visible_in_tree() and not lab3.is_in_group("navigx_indication") and not (lab3.get_parent() != null and lab3.get_parent().name == "CartePapier"):
				textes_plats[str(lab3.get_path())] = true
	for l in jeu.get_tree().get_nodes_in_group("navigx_indication"):
		var lab := l as Label3D
		if lab.visible and lab.modulate.a > 0.5:
			var dl := cam.global_position.distance_to(lab.global_position)
			if float(lab.font_size) * lab.pixel_size / (2.0 * dl * tan(deg_to_rad(cam.fov) / 2.0)) > 0.08:
				fautes_texte += 1
