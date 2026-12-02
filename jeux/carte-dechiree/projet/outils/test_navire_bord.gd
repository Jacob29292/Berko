# Sans fenêtre : le vrai personnage monte du quai au navire, marche sur le pont, descend dans l'entrepont, remonte, entre dans
# la cabine (porte à la touche d'action), monte sur la dunette et redescend sur le quai.
extends SceneTree

var err := 0
var ile: Node3D


func _touche(appui: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = KEY_W; e.keycode = KEY_W; e.pressed = appui
	Input.parse_input_event(e)


func _aller(nom: String, pts: Array, y: float, tol := 0.3) -> void:
	var j: NavigxJoueur = ile.joueur; var n: Node3D = ile.navire
	for k in pts.size():
		var but: Vector3 = n.to_global(Vector3(pts[k][0], 0, pts[k][1])); var loin := INF; var bloque := 0
		while true:
			but = n.to_global(Vector3(pts[k][0], 0, pts[k][1]))
			var d := Vector2(but.x - j.global_position.x, but.z - j.global_position.z)
			if d.length() < tol: break
			bloque = bloque + 1 if d.length() > loin - 0.002 else 0
			loin = minf(loin, d.length())
			if bloque > 150:
				_touche(false); err += 1
				var pres := []
				for i in j.get_slide_collision_count(): pres.append(str((j.get_slide_collision(i).get_collider() as Node).get_parent().name))
				print("ECHEC %s : point %d %s, arrêté à %s, contre %s" % [nom, k, pts[k], n.to_local(j.global_position), pres]); return
			j.camera.lacet = atan2(-d.x, -d.y)
			_touche(true); await physics_frame
	_touche(false)
	for i in 20: await physics_frame
	var p: Vector3 = n.to_local(j.global_position); var ok := absf(p.y - y) < 0.35
	if not ok: err += 1
	print("%s %s : y = %.2f (attendu %.2f), %s" % ["OK   " if ok else "ECHEC", nom, p.y, y, p])


func _verif(nom: String, ok: bool) -> void:
	if not ok: err += 1
	print("%s %s" % ["OK   " if ok else "ECHEC", nom])


func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	ile = (load("res://iles/enez_hir.tscn") as PackedScene).instantiate(); get_root().add_child(ile)
	for i in 10: await physics_frame
	ile.joueur.global_position = ile.navire.to_global(Vector3(5.2, 2.3, -12.0))
	for i in 40: await physics_frame
	await _aller("du quai au palier", [[5.2, -10.2], [5.2, -4.6]], 4.25)
	await _aller("sur le pont", [[2.45, -4.6], [2.45, -1.6]], 2.95)
	await _aller("entrepont", [[1.5, -1.3], [0.75, -2.0], [0.5, -4.5], [0.5, -7.2]], -0.4)
	await _aller("remontée sur le pont", [[0.5, -6.6], [0.5, -3.0], [0.75, -1.9], [1.5, -1.3], [1.5, 0.8]], 2.95)
	await _aller("devant la cabine", [[0.3, 1.2], [0.25, 2.2], [0.25, 5.4]], 2.95)
	ile.joueur.action.call()
	for i in 90: await physics_frame
	print("porte de la cabine : ", "ouverte" if ile.navire.ouverte else "fermée")
	await _aller("dans la cabine", [[0.0, 6.0], [0.0, 9.0]], 2.95)
	await _aller("sortie de la cabine", [[0.0, 5.6], [0.2, 1.4]], 2.95)
	await _aller("dunette", [[2.0, 1.0], [2.0, 3.0], [2.0, 8.0]], 6.2)
	await _aller("retour au pont", [[2.0, 6.0], [2.0, 1.0]], 2.95)
	await _aller("retour au quai", [[2.45, -1.6], [2.45, -4.6], [5.2, -4.6], [5.2, -11.0]], 1.8 - 0.0)
	# à la barre
	await _aller("retour à bord", [[5.2, -10.2], [5.2, -4.6], [2.45, -4.6], [2.45, -1.6], [1.5, 0.6], [0.3, 1.2]], 2.95)
	var n: NavireAmarre = ile.navire; var j: NavigxJoueur = ile.joueur
	await _aller("au cabestan", [[-0.2, 1.8]], 2.95)
	j.action.call()
	_verif("poste du cabestan pris", n.poste == "cabestan")
	_touche(true)
	for i in 620: await physics_frame
	_touche(false)
	_verif("ancre levée", n.jeu._cabestan < 1.0)
	j.action.call()
	_verif("cabestan lâché", n.poste == "")
	await _aller("à la barre", [[0.25, 2.4], [0.1, 4.3], [-0.6, 4.5]], 2.95)
	j.action.call()
	_verif("barre prise", n.poste == "barre")
	n.larguer_ou_accoster()
	for i in 1000: await physics_frame
	_verif("au large, en mer", n.etat == "mer" and n.position.z > 250.0)
	_touche(true)
	for i in 900: await physics_frame
	_touche(false)
	print("vitesse %.2f m/s, position %s, voiles %.2f" % [n.jeu.vitesse, n.position, n.jeu._hisse["grand"]])
	_verif("voiles hissées, le navire avance", n.jeu.vitesse > 1.0)
	var cap0: float = n.jeu.cap
	var e := InputEventKey.new(); e.physical_keycode = KEY_D; e.keycode = KEY_D; e.pressed = true; Input.parse_input_event(e)
	for i in 400: await physics_frame
	e = InputEventKey.new(); e.physical_keycode = KEY_D; e.keycode = KEY_D; e.pressed = false; Input.parse_input_event(e)
	_verif("la barre fait tourner (%.1f°)" % rad_to_deg(n.jeu.cap - cap0), absf(n.jeu.cap - cap0) > 0.05)
	j.action.call()
	for i in 120: await physics_frame
	var l: Vector3 = n.to_local(j.global_position)
	_verif("barre lâchée, debout sur le pont en route %s" % l, n.poste == "" and absf(l.y - 2.95) < 0.3 and n.jeu.vitesse > 0.8)
	await _aller("marcher sur le pont en route", [[0.1, 4.2], [0.25, 2.4], [1.5, 0.8], [1.5, -1.3]], 2.95)
	await _aller("descendre dans l'entrepont en route", [[0.75, -2.0], [0.5, -4.5], [0.5, -7.2]], -0.4)
	for i in 300: await physics_frame
	l = n.to_local(j.global_position)
	_verif("toujours dans l'entrepont après 5 s de route %s" % l, l.distance_to(Vector3(0.5, -0.35, -7.2)) < 0.6)
	await _aller("remonter en route", [[0.5, -6.6], [0.5, -3.0], [0.75, -1.9], [1.5, -1.3], [1.5, 0.8], [0.3, 1.4], [0.25, 2.4], [0.1, 4.3], [-0.6, 4.5]], 2.95)
	j.action.call(); n.position = Vector3(0, 0, 280); n.jeu.vitesse = 0.0
	for v in n.jeu.hisse: n.jeu.hisse[v] = 0.0; n.jeu._hisse[v] = 0.0
	await physics_frame
	n.larguer_ou_accoster()
	for i in 1000: await physics_frame
	_verif("accosté", n.etat == "quai")
	j.action.call()
	await _aller("débarquer", [[0.1, 4.2], [0.25, 2.4], [0.3, 1.2], [1.5, 0.6], [2.45, -1.6], [2.45, -4.6], [5.2, -4.6], [5.2, -11.0]], 1.8)
	print("RESULTAT %s (%d erreurs)" % ["OK" if err == 0 else "ECHEC", err]); quit(err)
