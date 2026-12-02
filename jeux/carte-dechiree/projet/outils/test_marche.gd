# Sans fenêtre : le VRAI personnage (NavigxJoueur, touche W simulée, caméra tournée vers le but, gravité) marche dans Enez Hir.
# Cabane, phare jusqu'à la galerie, chapelle jusqu'au tombeau, en ouvrant les portes et la dalle par sa touche d'action.
#   godot --headless --fixed-fps 60 --path . --script res://outils/test_marche.gd
extends SceneTree

var err := 0
var ile: Node3D


func _touche(appui: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = KEY_W; e.keycode = KEY_W; e.pressed = appui
	Input.parse_input_event(e)


func _aller(nom: String, pts: Array, tol := 0.3) -> bool:
	var j: NavigxJoueur = ile.joueur
	for k in pts.size():
		var but: Vector3 = pts[k]
		var n := 0; var loin := INF; var bloque := 0
		while true:
			var d := Vector2(but.x - j.global_position.x, but.z - j.global_position.z)
			if d.length() < tol:
				break
			if d.length() > loin - 0.002: bloque += 1
			else: bloque = 0
			loin = minf(loin, d.length())
			n += 1
			if bloque > 150 or n > 3000:
				_touche(false)
				print("ECHEC %s : arrêté vers le point %d %s, position %s" % [nom, k, but, j.global_position])
				return false
			j.camera.lacet = atan2(-d.x, -d.y)
			_touche(true)
			await physics_frame
	_touche(false)
	for i in 20: await physics_frame
	return true


func _verdict(nom: String, ok: bool, y_attendu: float) -> void:
	var y: float = ile.joueur.global_position.y
	var bon := ok and absf(y - y_attendu) < 0.35
	if not bon: err += 1
	print("%s %s : y = %.2f (attendu %.2f), position %s" % ["OK   " if bon else "ECHEC", nom, y, y_attendu, ile.joueur.global_position])


func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	ile = (load("res://iles/enez_hir.tscn") as PackedScene).instantiate()
	get_root().add_child(ile)
	for i in 10: await physics_frame
	var j: NavigxJoueur = ile.joueur
	for b: KitBatiment in ile.batiments:
		var g := b.find_child(b.nom_modele, true, false) as MeshInstance3D
		var l := b.find_child(b.nom_modele + "_lod1", true, false) as MeshInstance3D
		var ok := g != null and l != null and is_equal_approx(g.visibility_range_end, l.visibility_range_begin) and g.visibility_range_end > 45.0
		if not ok: err += 1
		print("%s LOD %s : bascule à %.1f m du centre, %d mobiles, %d morceaux" % ["OK   " if ok else "ECHEC", b.nom_modele, g.visibility_range_end if g else 0.0, b.mobiles.size(), b.morceaux.size()])
		# terrain : rien ne dépasse du plancher, rien ne manque sous les murs
	var portes := 0
	for b: KitBatiment in ile.batiments:
		var T := b.global_transform
		var pt := func(x: float, y: float, z := 0.0) -> Vector3: return T * Vector3(x, z, -y)      # repère Blender
		if b.has_meta("porte_x"):
			var c: float = b.get_meta("porte_x")
			j.global_position = pt.call(c, -4.0, 0.3); j.velocity = Vector3.ZERO
			for i in 30: await physics_frame
			var ferme: bool = await _aller_muet([pt.call(c, 1.6)])
			if ferme: err += 1; print("ECHEC porte fermée traversée ", b.nom_modele)
			j.global_position = pt.call(c - 0.2, -2.3, 0.3)
			for i in 10: await physics_frame
			j.action.call()
			for i in 90: await physics_frame
			if b.mobiles[0]["ouvert"]: portes += 1
			j.global_position = pt.call(c + 0.2, -4.0, 0.3)
			var ok: bool = await _aller(b.nom_modele, [pt.call(c + 0.25, -0.4), pt.call(c + 0.2, 1.6)])
			_verdict(b.nom_modele + ", entrée", ok, T.origin.y + 0.06)
			if b.nom_modele == "maison_etage":
				ok = await _aller("escalier", [pt.call(5.2, 4.5), pt.call(4.6, 5.2), pt.call(1.8, 5.95), pt.call(0.65, 6.2), pt.call(0.65, 0.9), pt.call(0.65, 0.25), pt.call(2.2, 0.25), pt.call(3.6, 2.6)])
				_verdict("maison à étage, en haut", ok, T.origin.y + 3.66)
				ok = await _aller("descente", [pt.call(2.2, 0.25), pt.call(0.65, 0.25), pt.call(0.65, 6.2), pt.call(1.8, 5.95)])
				_verdict("maison à étage, redescendu", ok, T.origin.y + 0.06)
			elif b.nom_modele == "maison_ell":
				ok = await _aller("annexe", [pt.call(2.6, 2.5), pt.call(1.0, 4.4), pt.call(1.0, 5.5), pt.call(-2.4, 5.5)])
				_verdict("maison en L, annexe", ok, T.origin.y + 0.06)
		elif b.nom_modele == "phare_complet":
			var H := 4.5; var ap := -TAU * 2.0 / 32.0
			var ph := func(d: float, a: float, z: float) -> Vector3:
				return pt.call(d * cos(a) + 0.5 * pow(maxf(0.0, z - H) / (4.0 * H), 2.0), d * sin(a), z)
			j.global_position = ph.call(5.6, ap, 0.4); j.velocity = Vector3.ZERO
			j.action.call()
			for i in 90: await physics_frame
			if b.mobiles[0]["ouvert"]: portes += 1
			var ch := [ph.call(5.0, ap, 0.0), ph.call(1.9, ap, 0.0), ph.call(1.9, 0.0, 0.0)]
			for k in range(1, 130): ch.append(ph.call(1.8, TAU * (k + 0.5) / 26.0, (k + 1) * H / 26.0))
			ch.append_array([ph.call(1.8, TAU + 0.2, 5 * H), ph.call(1.8, PI / 4, 5 * H)])
			var ok: bool = await _aller("phare, montée", ch, 0.2)
			_verdict("phare, sous la lampe", ok, T.origin.y + 5 * H)
			ok = await _aller("phare, galerie", [ph.call(2.3, PI / 4, 5 * H), ph.call(3.5, PI / 4, 5 * H)])
			_verdict("phare, galerie", ok, T.origin.y + 5 * H + 0.25)
			ok = ok and not (await _aller_muet([ph.call(6.0, PI / 4, 5 * H)]))
			if not ok: err += 1; print("ECHEC garde-corps (traversé ou jamais atteint)")
			else: print("OK    garde-corps : retient le personnage")
		elif b.nom_modele == "chapelle_complete":
			j.global_position = pt.call(-5.0, 6.0, 0.4); j.velocity = Vector3.ZERO
			for i in 30: await physics_frame
			var ok: bool = await _aller("chapelle, nef", [pt.call(-0.5, 6.0), pt.call(3.0, 6.0), pt.call(12.8, 6.0)])
			_verdict("chapelle, devant la dalle", ok, T.origin.y)
			j.action.call()
			for i in 200: await physics_frame
			if b.mobiles[0]["ouvert"]: portes += 1
			ok = await _aller("crypte", [pt.call(16.0, 6.0), pt.call(20.0, 6.0), pt.call(23.6, 6.0), pt.call(27.5, 6.0)])
			_verdict("crypte, devant le tombeau", ok, T.origin.y - 4.4)
			ok = await _aller("remontée", [pt.call(23.6, 6.0), pt.call(20.0, 6.0), pt.call(12.8, 6.0)])
			_verdict("remontée dans la nef", ok, T.origin.y)
			ok = await _aller("clocher", [pt.call(4.0, 6.0), pt.call(2.4, 8.5), pt.call(2.4, 12.5), pt.call(2.5, 15.6)])
			_verdict("clocher", ok, T.origin.y + 0.04)
	print("PORTES ET DALLE ouvertes par la touche d'action : %d sur %d" % [portes, ile.batiments.size()])
	if portes != ile.batiments.size(): err += 1
	print("RESULTAT %s (%d erreurs)" % ["OK" if err == 0 else "ECHEC", err])
	quit(0 if err == 0 else 1)


func _aller_muet(pts: Array) -> bool:
	var j: NavigxJoueur = ile.joueur
	for but: Vector3 in pts:
		for n in 240:
			var d := Vector2(but.x - j.global_position.x, but.z - j.global_position.z)
			if d.length() < 0.3: break
			j.camera.lacet = atan2(-d.x, -d.y)
			_touche(true)
			await physics_frame
		_touche(false)
		var r := Vector2(but.x - j.global_position.x, but.z - j.global_position.z).length()
		if r >= 0.3: return false
	return true
