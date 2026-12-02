# Sans fenêtre : le lancement normal (scène, style, joueur, caméra du joueur) ; Échap met en pause et rend la souris.
extends SceneTree


func _initialize() -> void:
	_lancer.call_deferred()


func _touche(code: Key) -> void:
	for appui in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = appui
		Input.parse_input_event(e)


func _lancer() -> void:
	change_scene_to_file("res://iles/enez_hir.tscn")
	for i in 120: await process_frame
	var ile: Node3D = current_scene; var err := 0
	var j: NavigxJoueur = ile.joueur
	var verif := func(nom: String, ok: bool) -> void:
		print("%s %s" % ["OK   " if ok else "ECHEC", nom])
	var c := {"joueur dans la scène": j != null and j.is_inside_tree(), "caméra du joueur dans la scène et active": j.camera.is_inside_tree() and j.camera.camera.current,
		"le joueur est sur le quai": j.global_position.y > 1.5, "navire au quai": ile.find_children("*", "Node3D", false, false).any(func(n: Node) -> bool: return absf((n as Node3D).position.z - 181.05) < 0.1 and n.get_child_count() > 0)}
	_touche(KEY_ESCAPE)
	for i in 10: await process_frame
	c["Échap : jeu en pause"] = paused
	c["Échap : souris rendue"] = Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	_touche(KEY_ESCAPE)
	for i in 60: await process_frame
	c["Échap encore : le jeu reprend"] = not paused
	for k: String in c:
		verif.call(k, c[k])
		if not c[k]: err += 1
	print("RESULTAT %s (%d erreurs)" % ["OK" if err == 0 else "ECHEC", err])
	quit(err)
