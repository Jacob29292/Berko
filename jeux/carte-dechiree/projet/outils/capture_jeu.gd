# Vraies captures d'Enez Hir, sur un bureau Windows invisible (captures_jeu.ps1), sans joueur ni caméra qui capture la souris.
#   … --script res://outils/capture_jeu.gd -- --dossier=C:/… --lumiere=jour|soir [--mesure]
extends SceneTree


func _sure() -> bool:
	if "--bureau-cache" not in OS.get_cmdline_user_args():
		print("ARRET à lancer par captures_jeu.ps1 (bureau invisible)"); return false
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		print("ARRET souris capturée"); return false
	return true


func _initialize() -> void:
	if not _sure():
		quit(2); return
	_lancer.call_deferred()


func _lancer() -> void:
	var dossier := ""; var lumiere := "jour"; var mesure := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dossier="): dossier = a.substr(10)
		if a.begins_with("--lumiere="): lumiere = a.substr(10)
		if a == "--mesure": mesure = true
	DirAccess.make_dir_recursive_absolute(dossier)
	print("FENETRE position ", DisplayServer.window_get_position(0), " taille ", DisplayServer.window_get_size(0), " écrans ", DisplayServer.get_screen_count(), " ", DisplayServer.screen_get_size(0))
	var ile: Node3D = (load("res://iles/enez_hir.tscn") as PackedScene).instantiate()
	get_root().add_child(ile)
	current_scene = ile      # le style du jeu (soleil, ciel, matériaux) s'applique à la scène courante
	for c in get_root().find_children("*", "NavigxCamera", true, false): c.free()
	ile.joueur.free()
	var cam := Camera3D.new(); ile.add_child(cam); cam.make_current(); cam.far = 3000.0; cam.near = 0.1; cam.fov = 62.0
	var ch: Vector3 = ile.batiments[5].position; var cab: Vector3 = ile.batiments[0].position; var ph: Vector3 = ile.batiments[4].position
	var vues := {
		"1_quai": [Vector3(4, 4.2, 178), Vector3(0, 12, 60)], "2_ensemble": [Vector3(120, 90, 330), Vector3(-10, 5, 10)],
		"3_cabane": [cab + Vector3(9, 3.2, 12), cab + Vector3(4, 2.6, -4)], "4_village": [Vector3(70, 22, 140), Vector3(27, 9, 85)],
		"5_phare": [Vector3(-222, 22, -18), ph + Vector3(0, 12, 0)], "6_chapelle": [ch + Vector3(-18, 8, 16), ch + Vector3(10, 4, -6)],
		"7_nef": [ch + Vector3(1.2, 1.7, -6), ch + Vector3(20, 1.4, -6)], "8_crypte": [ch + Vector3(23.4, -2.7, -6), ch + Vector3(29, -3.2, -6)],
		"9_cabane_dedans": [cab + Vector3(0.6, 2.0, -0.6), cab + Vector3(6.5, 2.0, -9)],
		"10_phare_dedans": [ph + Vector3(1.8, 1.8, 0.4), ph + Vector3(-0.5, 2.6, 2.4)],
		"11_lod_40m": [ch + Vector3(-25, 6, 40), ch + Vector3(12, 4, -6)], "12_lod_90m": [ch + Vector3(-55, 8, 62), ch + Vector3(12, 4, -6)],
	}
	await create_timer(3.0).timeout
	for n in get_root().find_children("*", "WorldEnvironment", true, false): print("ENV ", n.get_path(), " fond ", n.environment.background_mode, " énergie ", n.environment.ambient_light_energy)
	for n in get_root().find_children("*", "DirectionalLight3D", true, false): print("SOLEIL ", n.get_path(), " ", n.light_energy, " visible ", n.visible, " meta ", n.get_meta_list())
	if lumiere == "jour":
		ile._lumiere_jour()
		for i in 5: await process_frame
	for nom: String in vues:
		if not _sure(): quit(2); return
		cam.global_position = vues[nom][0]; cam.look_at(vues[nom][1]); cam.make_current()
		for i in 10: await process_frame
		get_root().get_texture().get_image().save_png(dossier.path_join("%s_%s.png" % [lumiere, nom]))
		var fps := ""
		if mesure:
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			for i in 20: await process_frame
			var t0 := Time.get_ticks_usec()
			for i in 120: await process_frame
			fps = "%.1f images/s, %d appels, %d triangles" % [120e6 / (Time.get_ticks_usec() - t0), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]
		print("CAPTURE ", nom, " ", fps)
	print("FIN")
	quit()
