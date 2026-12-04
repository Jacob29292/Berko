# Sans fenêtre : le phare et la chapelle se chargent, leur peinture s'applique, une capsule de 1,80 m monte le phare jusqu'à
# la galerie, traverse la nef et descend dans la crypte ; la porte et la dalle fermées bloquent ; les deux morceaux existent.
extends SceneTree

var err := 0


func _charger(nom: String) -> Node3D:
	var n := (load("res://modeles/kit/%s.glb" % nom) as PackedScene).instantiate() as Node3D
	get_root().add_child.call_deferred(n)
	return n


func _corps(n: Node3D) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).ends_with("_collision"):
			var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var f: ConcavePolygonShape3D = mi.mesh.create_trimesh_shape()
			f.backface_collision = true; cs.shape = f; sb.add_child(cs); mi.add_child(sb); mi.visible = false


func _bloques(n: Node3D, pts: Array) -> Array:
	var es := n.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.4   # corps de 1,80 m : de 0,45 m (les marches sont dessous) à 1,85 m
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap
	var r := []; var nb := 0
	for i in pts.size() - 1:
		var pas := maxi(1, int((pts[i] as Vector3).distance_to(pts[i + 1]) / 0.12))
		for k in pas:
			var p: Vector3 = (pts[i] as Vector3).lerp(pts[i + 1], float(k) / pas); nb += 1
			q.transform = Transform3D(Basis(), Vector3(p.x, p.z + 0.45 + 0.7, -p.y))   # points en repère Blender
			if not es.intersect_shape(q, 1).is_empty(): r.append(p)
	return [r.size(), nb, r.slice(0, 2)]


func _attendu(texte: String, b: Array, libre: bool) -> void:
	var ok: bool = (b[0] == 0) == libre
	if not ok: err += 1
	print("%s %s : %d bloqués sur %d %s" % ["OK   " if ok else "ECHEC", texte, b[0], b[1], b[2] if not ok else ""])


func _initialize() -> void:
	var H := 4.5
	for nom in ["phare_complet", "chapelle_complete"]:
		var n := _charger(nom)
		await process_frame
		var r: Dictionary = load("res://kit/kit_peinture.gd").appliquer(n)
		print("PEINTURE ", nom, " ", r)
		if r["surfaces"] == 0 or not r["manquants"].is_empty(): err += 1
		var g := n.find_child(nom, true, false) as MeshInstance3D
		if g == null: g = n.find_child(nom + "*", true, false) as MeshInstance3D
		var mn := 9.0; var mx := -9.0
		for k in g.mesh.get_surface_count():
			var ar := g.mesh.surface_get_arrays(k)
			for c in ar[Mesh.ARRAY_COLOR]: mn = minf(mn, c.r); mx = maxf(mx, c.r)
		print("COULEUR ", nom, " %.2f a %.2f ; lod1 : %s" % [mn, mx, n.find_child(nom + "_lod1", true, false) != null])
		if mx - mn < 0.1: err += 1
		_corps(n)
		await physics_frame; await physics_frame
		if nom == "phare_complet":
			var ap := -TAU * 2.0 / 32.0
			var pt := func(d: float, a: float, z: float) -> Vector3: return Vector3(d * cos(a) + 0.5 * pow(maxf(0.0, z - H) / (4.0 * H), 2.0), d * sin(a), z)   # le fût se courbe de 50 cm
			var entree := [pt.call(5.0, ap, 0.0), pt.call(1.7, ap, 0.0)]
			_attendu("phare, porte fermée", _bloques(n, entree), false)
			var bat := n.find_child("phare_battant", true, false) as Node3D
			bat.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)) * bat.global_transform.basis, bat.global_position)
			await physics_frame; await physics_frame
			var h := entree.duplicate()
			for k in 130: h.append(pt.call(1.7, TAU * (k + 0.5) / 26.0, (k + 1) * H / 26.0))
			h.append_array([pt.call(1.7, TAU, 5 * H), pt.call(1.7, PI / 4, 5 * H), pt.call(2.3, PI / 4, 5 * H), pt.call(2.66, PI / 4, 5 * H + 0.25), pt.call(3.5, PI / 4, 5 * H + 0.25)])
			_attendu("phare, du sol à la galerie", _bloques(n, h), true)
			_attendu("phare, mur (témoin)", _bloques(n, [pt.call(2.4, 1.0, 1.2), pt.call(3.4, 1.0, 1.2)]), false)
			if n.find_child("carte_morceau_1", true, false) == null: err += 1; print("ECHEC morceau 1 absent")
		else:
			var desc := []
			for k in 25: desc.append(Vector3(14.0 + (k + 0.5) * 0.35, 6, -(k + 1) * 4.4 / 25.0))
			_attendu("chapelle, dalle fermée", _bloques(n, desc.slice(0, 10)), false)
			var d := n.find_child("chapelle_dalle", true, false) as Node3D
			d.global_position += Vector3(0, 0, -2.6)      # +y Blender = -z Godot
			await physics_frame; await physics_frame
			var xc := 14.0 + 25 * 0.35 + 0.1
			var p := [Vector3(-4, 6, 0), Vector3(2.2, 6, 0), Vector3(13, 6, 0)] + desc + [Vector3(xc + 0.6, 6, -4.4), Vector3(xc + 4.8, 6, -4.4)]
			_attendu("chapelle, du seuil au tombeau", _bloques(n, p), true)
			_attendu("chapelle, clocher", _bloques(n, [Vector3(2.4, 8, 0), Vector3(2.4, 15.6, 0.04)]), true)
			_attendu("chapelle, mur (témoin)", _bloques(n, [Vector3(2, 6, 0), Vector3(2, -0.5, 0)]), false)
			if n.find_child("carte_morceau_2", true, false) == null: err += 1; print("ECHEC morceau 2 absent")
		n.queue_free()
		await process_frame; await process_frame
	print("RESULTAT %s (%d erreurs)" % ["OK" if err == 0 else "ECHEC", err])
	quit(0 if err == 0 else 1)
