# Sans fenêtre : la cabane croche se charge, sa peinture s'applique (rien ne manque), ses collisions arrêtent un corps de
# 1,80 m (capsule de 0,35 m) au mur et le laissent passer par la porte, et le battant tourne autour de sa charnière penchée.
extends SceneTree

func _initialize() -> void:
	var err := 0
	var cab := (load("res://modeles/kit/cabane_croche_a.glb") as PackedScene).instantiate() as Node3D
	get_root().add_child.call_deferred(cab)
	await process_frame
	var r: Dictionary = load("res://kit/kit_peinture.gd").appliquer(cab)
	print("PEINTURE ", r)
	if r["surfaces"] == 0 or not r["manquants"].is_empty(): err += 1
	var g := cab.find_child("cabane_croche_a", true, false) as MeshInstance3D
	var mn := 9.0; var mx := -9.0; var uv2 := true
	for k in g.mesh.get_surface_count():
		var ar := g.mesh.surface_get_arrays(k)
		uv2 = uv2 and ar[Mesh.ARRAY_TEX_UV2] != null
		if ar[Mesh.ARRAY_COLOR] == null: err += 1; print("SANS COULEUR ", k); continue
		for c in ar[Mesh.ARRAY_COLOR]: mn = minf(mn, c.r); mx = maxf(mx, c.r)
	print("COULEUR de sommets : de %.2f à %.2f ; UV2 partout : %s" % [mn, mx, uv2])
	if mx - mn < 0.1 or not uv2: err += 1
	var l1 := cab.find_child("cabane_croche_a_lod1", true, false) as MeshInstance3D
	print("MATERIAUX lod0 : %d surfaces ; lod1 : %s" % [g.mesh.get_surface_count(), (str(l1.mesh.get_surface_count()) + " surfaces") if l1 else "ABSENT"])
	if l1 == null or g.mesh.get_surface_count() > 16: err += 1
	var corps := {}
	for mi in cab.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).ends_with("_collision"):
			var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = mi.mesh.create_trimesh_shape()
			(cs.shape as ConcavePolygonShape3D).backface_collision = true
			sb.add_child(cs); mi.add_child(sb); mi.visible = false; corps[String(mi.name)] = sb
	print("COLLISIONS ", corps.keys())
	var bat := cab.find_child("battant_a", true, false) as Node3D
	var ex: Dictionary = bat.get_meta("extras", {}) if bat else {}
	print("BATTANT ", bat.name if bat else "absent", " ", ex)
	await physics_frame; await physics_frame
	var es := cab.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap
	# Blender (x, y, z) -> Godot (x, z, -y). Capsule posée 45 cm au-dessus du sol (hauteur de marche).
	var touche := func(x: float, y: float) -> int:
		q.transform = Transform3D(Basis(), Vector3(x, 0.45 + 0.9, -y)); return es.intersect_shape(q, 4).size()
	var ferme: int = touche.call(2.02, -0.75)
	if ex.has("charniere_axe"):
		var a: Array = ex["charniere_axe"]
		var axe := Vector3(a[0], a[1], a[2]).normalized()
		bat.global_transform = Transform3D(Basis(axe, deg_to_rad(-90.0)) * bat.global_transform.basis, bat.global_position)
	else:
		err += 1
	await physics_frame; await physics_frame
	var bloque := 0
	for k in 56:
		if touche.call(2.02, -3.5 + k * 0.1) > 0: bloque += 1
	var mur: int = touche.call(6.5, -0.3)
	print("PORTE fermée : %d contact (attendu > 0) ; ouverte : %d positions bloquées sur 56 (attendu 0) ; mur : %d (attendu > 0)" % [ferme, bloque, mur])
	if ferme == 0 or bloque > 0 or mur == 0: err += 1
	print("RESULTAT %s" % ("OK" if err == 0 else "ECHEC"))
	quit(0 if err == 0 else 1)
