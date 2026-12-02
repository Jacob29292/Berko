# Sans fenêtre : écrit la géométrie d'Enez Hir (terrain, boîtes, rochers) en PLY colorés, et la pose des bâtiments, pour la rendre dans Blender.
#   godot --headless --path . --script res://outils/sortir_ile.gd -- --dossier=C:/…
extends SceneTree


func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	var dossier := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dossier="): dossier = a.substr(10)
	var ile: Node3D = (load("res://iles/enez_hir.tscn") as PackedScene).instantiate()
	get_root().add_child(ile)
	for i in 5: await physics_frame
	var v := PackedVector3Array(); var c := PackedColorArray(); var tri := PackedInt32Array()
	var bat := []
	for b: KitBatiment in ile.batiments:
		var t := b.global_transform
		bat.append({"nom": b.nom_modele, "pos": [t.origin.x, t.origin.y, t.origin.z], "rot": b.rotation.y})
	var ignores: Node = ile.joueur
	for mi: MeshInstance3D in ile.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible or ignores.is_ancestor_of(mi): continue
		var p: Node = mi; var dehors := false
		while p != null and p != ile:
			if p is KitBatiment or String(p.name).to_lower().contains("mer") or String(p.name).to_lower().contains("ocean") or String(p.name).to_lower().contains("navire"): dehors = true
			p = p.get_parent()
		if dehors or mi.get_aabb().size.length() > 1500.0: continue
		for s in mi.mesh.get_surface_count():
			var ar := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var base := v.size()
			var cs = ar[Mesh.ARRAY_COLOR]
			var plat := Color(0.5, 0.48, 0.45)
			if mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).get_shader_parameter("c") != null:
				plat = ((mi.material_override as ShaderMaterial).get_shader_parameter("c") as Color).srgb_to_linear()
			for k in vs.size():
				v.append(mi.global_transform * vs[k])
				c.append(cs[k] if cs != null and cs.size() == vs.size() and String(mi.name) == "Sol" else plat)
			var ix = ar[Mesh.ARRAY_INDEX]
			if ix != null and ix.size() > 0:
				for k in ix: tri.append(base + k)
			else:
				for k in vs.size(): tri.append(base + k)
	var f := FileAccess.open(dossier.path_join("ile.ply"), FileAccess.WRITE)
	f.store_string("ply\nformat ascii 1.0\nelement vertex %d\nproperty float x\nproperty float y\nproperty float z\nproperty float red\nproperty float green\nproperty float blue\nelement face %d\nproperty list uchar int vertex_indices\nend_header\n" % [v.size(), tri.size() / 3])
	for k in v.size():
		f.store_line("%.3f %.3f %.3f %.3f %.3f %.3f" % [v[k].x, -v[k].z, v[k].y, c[k].r, c[k].g, c[k].b])
	for k in range(0, tri.size(), 3):
		f.store_line("3 %d %d %d" % [tri[k], tri[k + 2], tri[k + 1]])
	f.close()
	f = FileAccess.open(dossier.path_join("batiments.json"), FileAccess.WRITE); f.store_string(JSON.stringify(bat)); f.close()
	print("ILE %d sommets, %d triangles, %d bâtiments" % [v.size(), tri.size() / 3, bat.size()])
	quit()
