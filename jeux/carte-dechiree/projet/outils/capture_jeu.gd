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
	var cj: NavigxCamera = ile.joueur.camera      # l'ajout différé de la caméra trouvait son joueur déjà libéré
	cj.cible = null; cj._attendre_clic = true
	ile.joueur.free()
	await process_frame
	cj.free()
	var cam := Camera3D.new(); ile.add_child(cam); cam.make_current(); cam.far = 8000.0; cam.near = 0.1; cam.fov = 62.0
	var ch: Vector3 = ile.batiments[5].position; var cab: Vector3 = ile.batiments[0].position; var ph: Vector3 = ile.batiments[4].position
	var seules := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vues="): seules = a.substr(7)
	var vues := {
		"1_quai": [Vector3(4, 3.6, 174), Vector3(0, 12, 60)], "2_ensemble": [Vector3(120, 90, 330), Vector3(-10, 5, 10)],
		"3_cabane": [cab + Vector3(9, 3.2, 12), cab + Vector3(4, 2.6, -4)], "4_village": [Vector3(70, 22, 140), Vector3(27, 9, 85)],
		"5_phare": [Vector3(-222, 22, -18), ph + Vector3(0, 12, 0)], "6_chapelle": [ch + Vector3(-18, 8, 16), ch + Vector3(10, 4, -6)],
		"7_nef": [ch + Vector3(1.2, 1.7, -6), ch + Vector3(20, 1.4, -6)], "8_crypte": [ch + Vector3(23.4, -2.7, -6), ch + Vector3(29, -3.2, -6)],
		"9_cabane_dedans": [cab + Vector3(0.6, 2.0, -0.6), cab + Vector3(6.5, 2.0, -9)],
		"10_phare_dedans": [ph + Vector3(1.8, 1.8, 0.4), ph + Vector3(-0.5, 2.6, 2.4)],
		"13_chemin": [Vector3(20, ile.sol_vite(20, 36) + 1.8, 36), Vector3(-30, 14, -10)], "14_falaise": [Vector3(-330, 9, 60), Vector3(-275, 6, 0)], "16_levre": [Vector3(-262, ile.sol_vite(-262, 10) + 1.9, 10), Vector3(-300, 10, -40)], "17_rochers": [Vector3(-72, ile.sol_vite(-72, -30) + 1.7, -30), Vector3(-84, 30, -66)], "15_lande": [Vector3(-110, ile.sol_vite(-110, 10) + 2.2, 10), Vector3(-200, 18, -30)],
		"11_lod_40m": [ch + Vector3(-25, 6, 40), ch + Vector3(12, 4, -6)], "12_lod_90m": [ch + Vector3(-55, 8, 62), ch + Vector3(12, 4, -6)],
	}
	var au := func(x: float, z: float, h: float) -> Vector3: return Vector3(x, ile.sol_vite(x, z) + h, z)
	vues.merge({"v1_village": [au.call(70, 132, 9.0), au.call(27, 85, 3.0)], "v2_longue": [au.call(18.5, 87.5, 3.6), au.call(6.9, 109, 4.0)], "v3_longueest": [au.call(-11, 94, 2.8), au.call(4.5, 109, 4.0)],
		"v4_porte": [au.call(7.3, 101.6, 1.7), au.call(6.6, 106.6, 1.5)], "v5_trapue": [au.call(55, 86, 3.0), au.call(46, 104, 4.0)], "v6_ell": [au.call(30.8, 85, 3.0), au.call(42, 65, 4.0)], "v7_etage": [au.call(-1, 84.5, 3.0), au.call(10, 62, 5.5)],
		"v8_place": [au.call(27, 96, 1.7), au.call(27, 60, 3.0)], "v9_port": [Vector3(36, 9, 206), Vector3(0, 4, 174)], "v10_quai": [Vector3(16, 3.6, 173.6), Vector3(-15, 4.0, 177)], "v11_navire": [Vector3(-34, 6, 204), Vector3(0, 7, 180)], "v12_plage": [au.call(34, 150, 2.0), Vector3(10, 4, 172)],
		"v21_pont": [Vector3(6.5, 5.0, 181), Vector3(-6, 4.2, 181)], "v22_arriere": [Vector3(-3, 5.0, 181.6), Vector3(9, 5.2, 180.5)], "v23_quaipres": [Vector3(3, 3.4, 174.5), Vector3(-9, 4.6, 179)], "v24_poupepres": [Vector3(21, 4.2, 187), Vector3(13, 5.2, 181)], "v20_proue": [Vector3(-20, 4.5, 187), Vector3(-12, 4.2, 181)], "v18_poupe": [Vector3(26, 6, 192), Vector3(6, 4.5, 181)], "v19_flanc": [Vector3(6, 5, 199), Vector3(2, 4.5, 181)], "v17_loin": [Vector3(20, 9, 190), au.call(6, 110, 6.0)], "v15_toit": [au.call(0.5, 98, 5.2), au.call(6, 107, 6.0)], "v16_egout": [au.call(4.5, 101.5, 2.4), au.call(8, 106, 4.2)], "v13_dedans": [au.call(6.2, 107.5, 2.2), au.call(11, 108, 1.2)], "v14_dunette": [Vector3(0, 9.0, 178.5), Vector3(20, 60 * 0.2, 90)]})
	if "--sans-mer" in OS.get_cmdline_user_args():
		for n in ile.find_children("*", "MeshInstance3D", true, false):
			if n is NavigxOcean: n.visible = false
	await create_timer(3.0).timeout
	for n in get_root().find_children("*", "WorldEnvironment", true, false): print("ENV ", n.get_path(), " fond ", n.environment.background_mode, " énergie ", n.environment.ambient_light_energy)
	for n in get_root().find_children("*", "DirectionalLight3D", true, false): print("SOLEIL ", n.get_path(), " ", n.light_energy, " visible ", n.visible, " meta ", n.get_meta_list())
	if lumiere == "jour":
		ile._lumiere_jour()
		for i in 5: await process_frame
	for nom: String in vues:
		if seules != "" and nom.split("_")[0] not in seules.split(","): continue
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
	if "--ligne" in OS.get_cmdline_user_args():      # d'où vient la ligne d'horizon vue à travers les murs ?
		cam.global_position = vues["7_nef"][0]; cam.look_at(vues["7_nef"][1])
		var env: Environment = (get_root().find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
		var essais := {"a_sans_etalonnage": func() -> void:
			for n in get_root().find_children("Etalonnage", "", true, false): n.visible = false,
			"b_sans_ssao": func() -> void: env.ssao_enabled = false,
			"c_sans_ssr_ssil_glow": func() -> void:
				env.ssr_enabled = false; env.ssil_enabled = false; env.glow_enabled = false; env.sdfgi_enabled = false,
			"d_sans_aa": func() -> void:
				get_root().msaa_3d = Viewport.MSAA_DISABLED; get_root().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED; get_root().use_taa = false,
			"e_fond_uni": func() -> void: env.background_mode = Environment.BG_COLOR}
		for k: String in essais:
			essais[k].call()
			for i in 10: await process_frame
			var im := get_root().get_texture().get_image(); im.save_png(dossier.path_join("ligne_%s.png" % k))
			var mx := 0.0; var ou := 0      # la ligne : l'écart le plus fort entre deux rangées, sur la colonne de gauche (mur)
			for y in range(200, 420):
				var e := 0.0
				for x in range(300, 420, 4): e += absf(im.get_pixel(x, y).get_luminance() - im.get_pixel(x, y + 1).get_luminance())
				if e > mx: mx = e; ou = y
			print("CAPTURE ligne ", k, " écart ", mx, " rangée ", ou)
	print("FIN")
	quit()
