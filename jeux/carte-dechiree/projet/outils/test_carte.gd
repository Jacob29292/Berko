# Sans fenêtre : les deux morceaux ramassés par la touche E (vraie touche simulée), la carte dépliée par M ; puis la chute à
# l'eau (quai, navire) et le navire qui touche la côte.
extends SceneTree

var err := 0


func _verif(nom: String, ok: bool) -> void:
	if not ok: err += 1
	print("%s %s" % ["OK   " if ok else "ECHEC", nom])


func _touche(code: Key) -> void:
	for a in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = a
		Input.parse_input_event(e)
	for i in 8: await physics_frame


func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	change_scene_to_file("res://iles/enez_hir.tscn")
	for i in 30: await physics_frame
	var ile: Node3D = current_scene; var j: NavigxJoueur = ile.joueur; var c: CartePapier = ile.carte
	await _touche(KEY_M)
	_verif("M sans morceau : rien", not c.ouverte)
	var ph: KitBatiment = ile.batiments[4]; var ch: KitBatiment = ile.batiments[5]
	for cas in [[ph, Vector3(0.5 + 0.4, 22.6, -1.35), 1], [ch, Vector3(27.4, -4.3, -6.0), 2]]:
		j.global_position = (cas[0] as KitBatiment).global_transform * (cas[1] as Vector3); j.velocity = Vector3.ZERO
		for i in 40: await physics_frame
		_verif("indication du morceau %d : « %s »" % [cas[2], j._texte], j._texte.contains("morceau"))
		await _touche(KEY_E)
		_verif("morceau %d pris, carte dépliée" % cas[2], c.trouves.has(cas[2]) and c.ouverte)
		for i in 90: await physics_frame
		await _touche(KEY_E)
		_verif("E replie la carte, le personnage est libre", not c.ouverte and j.is_physics_processing())
	await _touche(KEY_M)
	_verif("M déplie : 2 morceaux visibles sur 4", c.ouverte and [1, 2, 3, 4].map(func(k): return c._img[k].visible) == [true, true, false, false])
	await _touche(KEY_M)
	_verif("M replie", not c.ouverte)
	j.global_position = Vector3(60, -1.0, 200); j.velocity = Vector3.ZERO
	for i in 120: await physics_frame
	_verif("chute à l'eau près du quai : remis sur le quai %s" % j.global_position, j.global_position.y > 1.5 and absf(j.global_position.x) < 2.0)
	var n: NavireAmarre = ile.navire
	n.etat = "mer"; n.jeu._cabestan = 0.0; n.jeu.cabestan = 0.0
	n.position = Vector3(120, 0, 330); n.jeu.cap = 0.0; n.rotation = Vector3.ZERO
	await physics_frame
	j.global_position = n.to_global(Vector3(9, -1, 0)); j.velocity = Vector3.ZERO
	for i in 120: await physics_frame
	var l: Vector3 = n.to_local(j.global_position)
	_verif("chute à l'eau au large : remis à bord %s" % l, n.a_bord(j.global_position) and l.y > 2.5)
	for v in n.jeu.hisse: n.jeu.hisse[v] = 1.0; n.jeu._hisse[v] = 1.0
	n.jeu.vent = Vector3(0.3, 0, -0.95)
	var plus_pres := -999.0; var touche := false
	for i in 4200:
		await physics_frame
		for q in [Vector3(0, 0, -13), Vector3(3, 0, -6), Vector3(-3, 0, -6)]:
			var g := n.to_global(q); plus_pres = maxf(plus_pres, ile.distance_cote(g.x, g.z))
		touche = touche or n._recul > 0.0
	_verif("navire lancé sur la côte : touche, recule, n'entre jamais dans l'île (au plus près %.1f m, position %s)" % [plus_pres, n.position], touche and plus_pres < -1.5)
	_verif("toujours à bord après le choc", n.a_bord(j.global_position))
	print("RESULTAT %s (%d erreurs)" % ["OK" if err == 0 else "ECHEC", err]); quit(err)
