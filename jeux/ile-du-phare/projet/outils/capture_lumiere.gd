extends SceneTree
# 12 vues de référence pour la passe lumière (+ le tapis sous la lune seule).
var n := 0
var jeu
var j
var cam: Camera3D
var D := ""
var vues: Array = []   # [nom, position gardien (ou null), caméra, visée]
func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="): D = a.substr(9)
	DirAccess.make_dir_recursive_absolute(D)
	jeu = load("res://main.tscn").instantiate(); root.add_child(jeu); current_scene = jeu
func _sol(x: float, z: float) -> float:
	return jeu.hauteur(x, z)
func _derriere(g: Vector3, vers: Vector3, d := 4.6, h := 2.0) -> Array:
	var dir := (vers - g); dir.y = 0; dir = dir.normalized()
	return [g - dir * d + Vector3(0, h, 0), g + dir * 6.0 + Vector3(0, 1.0, 0)]
func _process(_d):
	n += 1
	if n == 10:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid(): ui._action_titre.call()
		ui.pause_active = false
	if n == 20:
		j = jeu.joueur
		j.set_physics_process(false)
		for cr in jeu.get_tree().get_nodes_in_group("crabes"):
			cr.set_physics_process(false)
		cam = Camera3D.new(); cam.fov = 65; jeu.add_child(cam); cam.current = true
		var q: Dictionary = jeu.plan["quai"]
		var qa: Vector3 = jeu._v3(q["depart"]); var qb: Vector3 = jeu._v3(q["fin"])
		var cab: Node3D = null
		for c in jeu.get_children():
			if c.has_meta("cheminee"): cab = c
		var t: Transform3D = cab.global_transform
		var pc: Vector3 = jeu.phare.global_position
		var pp: Vector3 = jeu._porte_phare
		var dp := (pp - pc); dp.y = 0; dp = dp.normalized()
		var g := Vector3.ZERO
		g = Vector3(-4, 0, 17); g.y = _sol(g.x, g.z); vues.append(["01-plage", g] + _derriere(g, Vector3(-4, 0, 30)))
		g = qa.lerp(qb, 0.35); g.y = jeu._niveau_quai; vues.append(["02-quai", g] + _derriere(g, qb))
		g = Vector3(6, 0, -12); g.y = _sol(g.x, g.z); vues.append(["03-sentier", g] + _derriere(g, pc))
		g = Vector3(-16, 0, -18); g.y = _sol(g.x, g.z); vues.append(["04-ruines", g] + _derriere(g, Vector3(-19, 0, -21)))
		g = Vector3(-5.5, 0, -4.5); g.y = _sol(g.x, g.z); vues.append(["05-cabane-dehors", g] + _derriere(g, Vector3(-7, 0, -1.5), 4.0, 1.8))
		g = t * Vector3(8.5, 0.4, 5.3); vues.append(["06-cabane-dedans", g, t * Vector3(10.6, 1.9, 7.6), t * Vector3(5.0, 0.7, 2.5)])
		g = pp + dp * 1.8; g.y = _sol(g.x, g.z)
		var cp := pp + dp * 5.0; cp.y = _sol(cp.x, cp.z) + 2.0
		vues.append(["07-bas-du-phare", g, cp, Vector3(pp.x, _sol(pp.x, pp.z) + 1.4, pp.z)])
		vues.append(["08-balcon", null, pc + dp * 6.6 + Vector3(0, 17.9, 0) - dp.cross(Vector3.UP) * 1.5, pc + dp * 30.0 + Vector3(0, 4.0, 0)])
		vues.append(["09-large-ouest", null, Vector3(-55, 32, 45), Vector3(0, 0, -5)])
		vues.append(["10-large-sud", null, Vector3(5, 14, 68), Vector3(0, 2, 0)])
		vues.append(["11-large-nord-est", null, Vector3(62, 26, -52), Vector3(0, 0, -10)])
		vues.append(["12-tapis-lune-seule", null, t * Vector3(10.6, 1.9, 7.6), t * Vector3(7.2, 0.0, 4.5)])
	for k in vues.size():
		var f0 := 30 + k * 30
		if n == f0:
			var v: Array = vues[k]
			if v[1] != null:
				j.global_position = v[1]
				var dv: Vector3 = v[3] - v[2]
				j.rotation.y = 0.0
				if "modele" in j and j.modele != null: j.modele.rotation.y = atan2(dv.x, dv.z)
			else:
				j.global_position = Vector3(0, -300, 0)
			if str(v[0]).begins_with("12"):
				var cab2: Node3D = null
				for c in jeu.get_children():
					if c.has_meta("cheminee"): cab2 = c
				for l in cab2.find_children("*", "Light3D", true, false): (l as Light3D).visible = false
			cam.global_position = v[2]; cam.look_at(v[3])
		if n == f0 + 25:
			root.get_viewport().get_texture().get_image().save_png(D + "/" + str(vues[k][0]) + ".png")
		if n == f0 + 26 and k in [0, 1, 3]:
			j.visible = false
		if n == f0 + 28 and k in [0, 1, 3]:
			root.get_viewport().get_texture().get_image().save_png(D + "/masque-" + str(vues[k][0]) + ".png")
			j.visible = true
	return n >= 30 + 12 * 30 + 2
