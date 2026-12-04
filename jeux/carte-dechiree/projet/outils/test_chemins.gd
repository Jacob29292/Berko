# Sans fenêtre : le vrai personnage suit tous les chemins d'Enez Hir (aller et retour), du quai au village, au phare, au
# Menez, à la chapelle et à l'anse du Nord, avec les rochers, murets et arrêts posés.
#   godot --headless --fixed-fps 60 --path . --script res://outils/test_chemins.gd
extends SceneTree

var err := 0
var ile: Node3D


func _touche(code: Key, appui: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = appui
	Input.parse_input_event(e)


func _aller(nom: String, pts: Array) -> void:
	var j: NavigxJoueur = ile.joueur
	for k in pts.size():
		var but: Vector2 = pts[k]; var loin := INF; var bloque := 0
		while true:
			var d := but - Vector2(j.global_position.x, j.global_position.z)
			if d.length() < 0.8: break
			bloque = bloque + 1 if d.length() > loin - 0.002 else 0
			loin = minf(loin, d.length())
			if bloque > 120 or j.global_position.y < -3.0:
				err += 1
				var pres := []
				for i in j.get_slide_collision_count():
					var c := j.get_slide_collision(i); pres.append(str((c.get_collider() as Node).get_path()).right(40))
				print("ECHEC %s : arrêté à %s, point %d %s, contre %s" % [nom, j.global_position, k, but, pres])
				j.global_position = Vector3(but.x, ile.sol_vite(but.x, but.y) + 1.0, but.y)
				break
			j.camera.lacet = atan2(-d.x, -d.y)
			_touche(KEY_SHIFT, true); _touche(KEY_W, true)
			await physics_frame
	_touche(KEY_W, false)
	print("FAIT  %s, arrivée %s" % [nom, j.global_position])


func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	ile = (load("res://iles/enez_hir.tscn") as PackedScene).instantiate()
	get_root().add_child(ile)
	for i in 10: await physics_frame
	var noms := ["port → village", "village → fourche", "fourche → phare", "fourche → Menez", "fourche → chapelle", "fourche → anse du Nord"]
	for k in ile.CHEMINS.size():
		var ch: Array = ile.CHEMINS[k]
		var fin := ch.duplicate(); fin.reverse()
		var j: NavigxJoueur = ile.joueur
		j.global_position = Vector3(ch[0].x, maxf(ile.sol_vite(ch[0].x, ch[0].y) + 1.2, 2.8), ch[0].y); j.velocity = Vector3.ZERO
		for i in 60: await physics_frame
		await _aller(noms[k], ch.slice(1))
		await _aller(noms[k] + " (retour)", fin.slice(1))
	ile.joueur.global_position = Vector3(27, ile.sol_vite(27, 98) + 1, 98)
	await _aller("place du village", [Vector2(27, 72)])
	ile.joueur.global_position = Vector3(0, 2.6, 175)
	for i in 60: await physics_frame
	await _aller("quai → plage", [Vector2(0, 160)])
	print("RESULTAT %s (%d erreurs)" % ["OK" if err == 0 else "ECHEC", err])
	quit(0 if err == 0 else 1)
