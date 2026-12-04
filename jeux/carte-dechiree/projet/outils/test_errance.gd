# Sans fenêtre : le vrai personnage court au hasard sur toute l'île (graine fixe) ; on relève les endroits où il reste coincé,
# traverse le sol, ou tombe sous la falaise sans en sortir.
extends SceneTree

var ile: Node3D


func _touche(code: Key, a: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = a
	Input.parse_input_event(e)


func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	ile = (load("res://iles/enez_hir.tscn") as PackedScene).instantiate(); get_root().add_child(ile)
	for i in 10: await physics_frame
	var j: NavigxJoueur = ile.joueur; var r := RandomNumberGenerator.new(); r.seed = 77
	var coince := 0; var sous := 0; var faits := 0
	_touche(KEY_SHIFT, true)
	for essai in 60:
		var p := Vector2(r.randf_range(-300, 340), r.randf_range(-200, 190))
		if ile.distance_cote(p.x, p.y) < 9.0: continue
		j.global_position = Vector3(p.x, ile.sol_vite(p.x, p.y) + 2.5, p.y); j.velocity = Vector3.ZERO
		for i in 50: await physics_frame
		var but := Vector2(r.randf_range(-300, 340), r.randf_range(-200, 190))
		var depart := j.global_position; var immobile := 0; var avant := j.global_position; var pire := 0
		for i in 700:
			var d := but - Vector2(j.global_position.x, j.global_position.z)
			if d.length() < 2.0: break
			j.camera.lacet = atan2(-d.x, -d.y) + 0.7 * sin(i * 0.02)
			_touche(KEY_W, true)
			await physics_frame
			immobile = immobile + 1 if j.global_position.distance_to(avant) < 0.005 else 0
			pire = maxi(pire, immobile); avant = j.global_position
			var s: float = ile.hauteur(j.global_position.x, j.global_position.z)
			if j.global_position.y < s - 0.6 and s > 0.5 and ile.distance_cote(j.global_position.x, j.global_position.z) > 10.0 and not ile.TROU.has_point(Vector2(j.global_position.x, j.global_position.z)):
				sous += 1; print("SOUS LE SOL %s (sol %.2f)" % [j.global_position, s]); break
		faits += 1
		if pire > 150:
			# coincé : peut-on en sortir en marchant à l'opposé ?
			var ici := j.global_position; var sorti := false
			for a in 8:
				for i in 60:
					j.camera.lacet = TAU * a / 8.0; await physics_frame
				if j.global_position.distance_to(ici) > 1.5: sorti = true; break
			var c := []
			for k in j.get_slide_collision_count(): c.append(str((j.get_slide_collision(k).get_collider() as Node).get_path()).right(34))
			print("%s à %s contre %s" % ["COINCÉ" if not sorti else "arrêté (sortie possible)", ici, c.slice(0, 2)])
			if not sorti: coince += 1
	_touche(KEY_W, false)
	print("RESULTAT %s : %d courses, %d coincé, %d sous le sol" % ["OK" if coince + sous == 0 else "ECHEC", faits, coince, sous])
	quit()
