# Vérifie, sans fenêtre, que le navire exporté de Blender (modeles/navire_asset.glb) s'anime pièce par pièce :
# chaque pivot bouge ses pièces, et seulement elles ; les voiles ont leurs formes (hissée, affalée, ris, faseyement).
#   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://outils/test_navire_asset.gd
extends SceneTree

var racine: Node3D
var erreurs := 0


func _initialize() -> void:
	var chemin := "res://modeles/navire_asset.glb"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--glb="): chemin = a.substr(6)
	print("MODÈLE : %s" % chemin)
	var scene: PackedScene = load(chemin)
	if scene == null:
		print("ECHEC : modeles/navire_asset.glb introuvable (lancer --import d'abord)")
		quit(1)
		return
	racine = scene.instantiate()
	get_root().add_child.call_deferred(racine)
	await process_frame
	var maillages := _maillages(racine)
	print("NAVIRE : %d maillages, %d pivots" % [maillages.size(), _pivots(racine).size()])

	# Pivots en rotation (axe local du pivot = axe de la pièce), puis en translation.
	var essais := [
		["pivot_vergue_misaine", "rot", 60.0], ["pivot_vergue_grand", "rot", -60.0], ["pivot_vergue_tapecul", "rot", 45.0],
		["bord_grand", "miroir", 0.0], ["bord_misaine", "miroir", 0.0],
		["pivot_roue", "rot", 180.0], ["pivot_safran", "rot", 30.0], ["pivot_cabestan", "rot", 90.0],
		["pivot_ancre", "trans", -4.0], ["pivot_canot", "trans", -2.0],
		["pivot_mat_grand_haut", "rot", -80.0], ["pivot_mat_misaine_haut", "rot", -70.0], ["pivot_mat_tapecul_haut", "rot", -85.0],
		["pivot_porte_cabine", "rot", 90.0], ["pivot_mantelet_0", "rot", 60.0], ["pivot_mantelet_5", "rot", 60.0],
	]
	for e in essais:
		_essai(e[0], e[1], e[2], maillages)

	# Formes des voiles (blend shapes glTF).
	for nom in ["voile_misaine", "voile_grand", "voile_tapecul"]:
		var v := racine.find_child(nom, true, false) as MeshInstance3D
		if v == null:
			print("ECHEC formes : %s introuvable" % nom); erreurs += 1; continue
		var formes := []
		for i in v.mesh.get_blend_shape_count():
			formes.append(v.mesh.get_blend_shape_name(i))
		for f in ["affalee", "ris_1", "ris_2", "faseye", "vent_fort"]:
			var i := v.find_blend_shape_by_name(f)
			if i < 0:
				print("ECHEC formes : %s n'a pas la forme %s (a : %s)" % [nom, f, formes]); erreurs += 1; continue
			v.set_blend_shape_value(i, 1.0)
			if absf(v.get_blend_shape_value(i) - 1.0) > 0.001:
				print("ECHEC formes : %s/%s ne se règle pas" % [nom, f]); erreurs += 1
			v.set_blend_shape_value(i, 0.0)
		print("OK formes %s : %s" % [nom, formes])

	# État au repos : panneaux troués et réparés, éclats des mâts, haubans largués et glènes des écoutes de focs cachés (25 pièces).
	var caches: int = preload("res://navire/cordages.gd").etat_initial(racine)
	if caches != 25:
		print("ECHEC état initial : %d pièces cachées au lieu de 25" % caches); erreurs += 1
	else:
		print("OK état initial : 25 pièces cachées au repos (dont 4 glènes des écoutes de focs)")
	# Extras (limites lues par le jeu) : vergue_grand doit porter ses butées.
	var pv := racine.find_child("pivot_vergue_grand", true, false)
	print("EXTRAS pivot_vergue_grand : %s" % [pv.get_meta("extras", {})])
	print("RESULTAT : %s (%d erreurs)" % ["OK" if erreurs == 0 else "ECHEC", erreurs])
	quit(0 if erreurs == 0 else 1)


func _maillages(n: Node) -> Array:
	var r := []
	if n is MeshInstance3D:
		r.append(n)
	for c in n.get_children():
		r += _maillages(c)
	return r


func _pivots(n: Node) -> Array:
	var r := []
	if n.name.begins_with("pivot_"):
		r.append(n)
	for c in n.get_children():
		r += _pivots(c)
	return r


func _essai(nom: String, mode: String, valeur: float, maillages: Array) -> void:
	var p := racine.find_child(nom, true, false) as Node3D
	if p == null:
		print("ECHEC %s : pivot introuvable" % nom); erreurs += 1; return
	var avant := {}
	for m in maillages:
		avant[m] = m.global_transform
	var t0 := p.transform
	if mode == "rot":
		p.rotate_object_local(Vector3.UP, deg_to_rad(valeur))   # axe Z de Blender = Y de Godot
	elif mode == "trans":
		p.translate_object_local(Vector3(0, valeur, 0))
	else:
		p.scale = Vector3(-p.scale.x, p.scale.y, p.scale.z)
	var bouges := []
	for m in maillages:
		if not m.global_transform.is_equal_approx(avant[m]):
			bouges.append(m)
	var attendus := _maillages(p)
	p.transform = t0
	var intrus := bouges.filter(func(m): return not attendus.has(m))
	var oublies := attendus.filter(func(m): return not bouges.has(m))
	if attendus.is_empty() or not intrus.is_empty() or not oublies.is_empty():
		print("ECHEC %s : %d bougés, %d attendus, intrus %s, oubliés %s" % [nom, bouges.size(), attendus.size(),
			intrus.map(func(m): return m.name), oublies.map(func(m): return m.name)])
		erreurs += 1
	else:
		print("OK %s (%s %.0f) : %s" % [nom, mode, valeur, ", ".join(attendus.map(func(m): return String(m.name)))])
