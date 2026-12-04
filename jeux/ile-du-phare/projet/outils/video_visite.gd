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
var verifier := false
var fautes := 0
var fautes_gardien := 0
var fautes_texte := 0
var fautes_chapeau := 0
var chapeau_testees := 0
var images_testees := 0
var details := []
var _branche := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
		if a == "--verifier":
			verifier = true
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
	# La cabane : devant la porte, la pièce à vivre, la porte de la cloison, la chambre, puis ressortir.
	var bat: Node3D = null
	for b in jeu.get_children():
		if b.has_meta("dispo_type") and b.get_meta("dispo_type") == "batiment":
			bat = b
	var g := bat.global_transform
	var porte_dehors := g * Vector3(4.5, 0, 11.2)
	var porte := g * Vector3(4.5, 0, 8.2)
	points = [[porte_dehors, "marche", 0], [porte, "marche", 0], [g * Vector3(3.2, 0, 5.0), "marche", 20],
		[g * Vector3(5.2, 0, 4.5), "marche", 0], [g * Vector3(7.6, 0, 4.5), "marche", 0], [g * Vector3(9.2, 0, 4.0), "marche", 25],
		[g * Vector3(7.0, 0, 4.5), "marche", 0], [g * Vector3(4.6, 0, 5.5), "marche", 0], [porte, "marche", 0], [porte_dehors, "marche", 0]]
	# Le phare : le sentier, la porte, le tour du vide central jusqu'au pied de l'escalier, l'hélice, la salle, le balcon.
	var c: Vector3 = jeu.phare.global_position
	var e: Dictionary = jeu.phare.get_meta("escalier")
	var hs: float = jeu.phare.get_meta("hauteur_salle")
	var sentier: Array = jeu.plan["sentier"]
	for k in range(4, sentier.size()):
		var ps := Vector3(sentier[k][0], 0, sentier[k][1])
		if Vector2(ps.x - c.x, ps.z - c.z).length() < 7.5:
			continue   # le bout du sentier frôle le jambage : on va droit devant la porte
		points.append([ps, "course", 0])
	points.append([c + Vector3(0, 0, 7.0), "marche", 0])
	points.append([c + Vector3(0, 0.1, 3.9), "marche", 15])
	points.append([c + Vector3(3.7, 0.1, 1.2), "marche", 0])
	points.append([c + Vector3(3.6, 0.1, -1.6), "marche", 0])
	var nb := 40
	var a0: float = e["a0"]; var af: float = e["a_fin"]; var rm: float = e["r_mi"]
	for k in nb + 1:
		var a := lerpf(a0, af, float(k) / nb)
		points.append([c + Vector3(sin(a) * rm, hs * k / nb + 0.1, cos(a) * rm), "marche", 0])
	# Sortie de la trémie vers la salle, puis la porte du balcon (+Z) et le balcon.
	# En haut, on sort de l'escalier tout droit (la rambarde longe la marche jusqu'au bout), puis on va au centre.
	points.append([c + Vector3(sin(af + 0.4) * rm, hs + 0.1, cos(af + 0.4) * rm), "marche", 0])
	points.append([c + Vector3(sin(af + 1.0) * 1.8, hs + 0.1, cos(af + 1.0) * 1.8), "marche", 15])
	points.append([c + Vector3(0, hs + 0.2, 2.5), "marche", 0])
	points.append([c + Vector3(0, hs + 0.2, 6.3), "marche", 0])
	points.append([c + Vector3(sin(0.7) * 6.3, hs + 0.2, cos(0.7) * 6.3), "marche", 40])
	j.global_position = porte_dehors + (porte_dehors - porte).normalized() * 3.0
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
			if "camera" in c and "corps" in c and c.corps != null:
				j = c
		# La souris de la personne qui passe devant l'écran ne doit pas bouger la caméra pendant l'enregistrement.
		j.camera.sensibilite = 0.0
		j.camera.vitesse_touches = 0.0
		for c in jeu.get_tree().get_nodes_in_group("crabes"):
			c.set_physics_process(false)
		_preparer()
	if j == null or n < 30:
		return false
	if i_point >= points.size():
		_touche(KEY_W, false)
		if verifier:
			print("VERIF_CAMERA images testées : %d, images fautives : %d" % [images_testees, fautes])
			print("VERIF_GARDIEN images où le gardien est trop petit ou sa tête hors de l'écran : %d" % fautes_gardien)
			print("VERIF_CHAPEAU images d'intérieur où le chapeau prend plus d'un tiers de la largeur : %d / %d" % [fautes_chapeau, chapeau_testees])
			print("VERIF_TEXTE images avec une indication peinte trop grande : %d" % fautes_texte)
			for dtl in details: print("  ", dtl)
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
				print("BLOQUE au point ", i_point, " ", j.global_position, " vitesse ", j.velocity, " sur_sol ", j.is_on_floor(), " mur ", j.is_on_wall())
				for ci in j.get_slide_collision_count():
					var col := j.get_slide_collision(ci)
					var cc := col.get_collider() as Node3D
					print("   contact ", cc.global_position - jeu.phare.global_position if cc != null else Vector3.ZERO, " normale ", col.get_normal())
				i_point += 1
				bloque = 0
		else:
			bloque = 0
		avant = j.global_position
	# La vérification se fait juste avant le dessin de l'image (après que la caméra a fini de bouger) : c'est ce que
	# le joueur voit vraiment (avant : on mesurait la caméra de l'image d'avant, d'où de faux « sauts »).
	if verifier and n > 45 and not _branche:
		_branche = true
		RenderingServer.frame_pre_draw.connect(func(): if j != null and i_point < points.size(): _verifier())
	if images != "" and n % 3 == 0:
		root.get_viewport().get_texture().get_image().save_png(images.path_join("img-%04d.png" % (n / 3)))
	return n > 3000


## À chaque image : la caméra n'est dans aucun objet solide, et elle voit la tête du gardien (rien entre les deux).
func _verifier() -> void:
	var cam: Camera3D = j.camera.camera
	var espace := j.get_world_3d().direct_space_state
	var p := cam.global_position
	var sp := PhysicsShapeQueryParameters3D.new()
	var boule := SphereShape3D.new(); boule.radius = 0.06
	sp.shape = boule
	sp.transform = Transform3D(Basis(), p)
	sp.exclude = [j.get_rid()]
	var dedans := espace.intersect_shape(sp, 1)
	if not dedans.is_empty() and OS.get_cmdline_user_args().has("--debug-cam"):
		var co = dedans[0].collider
		print("DEBUG cam ", p, " collider ", co, " couche ", co.collision_layer if "collision_layer" in co else -1, " forme ", dedans[0].shape, " parent ", co.get_parent().name)
	var q := PhysicsRayQueryParameters3D.create(p, j.global_position + Vector3.UP * 1.5)
	q.exclude = [j.get_rid()]
	var cache := espace.intersect_ray(q)
	images_testees += 1
	# Le gardien occupe au moins 10 % de la hauteur de l'image et sa tête est dans l'écran (pas coupée, pas derrière).
	var vp := cam.get_viewport().get_visible_rect().size
	var tete := j.global_position + Vector3.UP * 1.75
	var pied := j.global_position
	if attente > 0:
		pass     # le pilote fait tourner la caméra pour regarder la pièce (comme un joueur qui regarde autour) : hors test
	elif cam.is_position_behind(tete):
		fautes_gardien += 1
	else:
		var st := cam.unproject_position(tete); var sp2 := cam.unproject_position(pied)
		var part := absf(sp2.y - st.y) / vp.y
		if part < 0.10 or st.y < vp.y * 0.03 or st.y > vp.y * 0.97 or st.x < 0.0 or st.x > vp.x:
			fautes_gardien += 1
			if details.size() < 12:
				details.append("image %d (%s) : gardien %.0f %% de l'image, tête en (%.0f, %.0f), caméra à %.2f m" % [n, j._dedans, part * 100.0, st.x, st.y, cam.global_position.distance_to(tete)])
	# Dedans, le chapeau reste dans le tiers bas (son sommet sous le premier tiers... de haut en bas : y > 0,5).
	if j._dedans != "" and attente == 0 and not cam.is_position_behind(j.global_position + Vector3.UP * 2.05):
		chapeau_testees += 1
		# Le chapeau (Ø ~0,75 m autour de 1,9 m) ne doit pas occuper plus d'un tiers de la largeur de l'image.
		var hc := j.global_position + Vector3.UP * 1.9
		var dcam := cam.global_position.distance_to(hc)
		var part_ch := 0.75 / maxf(0.01, 2.0 * dcam * tan(deg_to_rad(cam.fov) / 2.0) * vp.x / vp.y)
		if part_ch > 0.33 and dcam > 1.5:     # (plus près, le chapeau s'efface en trame : il ne cache plus rien)
			fautes_chapeau += 1
	# Aucune indication peinte plus haute que 8 % de l'écran.
	if j._indic != null and j._indic.visible and j._indic.modulate.a > 0.5:
		var dl := cam.global_position.distance_to(j._indic.global_position)
		var part_t: float = float(j._indic.font_size) * j._indic.pixel_size / (2.0 * dl * tan(deg_to_rad(cam.fov) / 2.0))
		if part_t > 0.08:
			fautes_texte += 1
	if not dedans.is_empty() or not cache.is_empty():
		fautes += 1
		if details.size() < 12:
			details.append("image %d (%s) : %s (caméra à %.2f m du gardien)" % [n, j._dedans if j._dedans != "" else "dehors", "caméra DANS " + str(dedans[0].collider.get_parent().name) if not dedans.is_empty() else "vue cachée par " + str((cache.collider as Node).get_parent().name), p.distance_to(j.global_position + Vector3.UP * 1.5)])
