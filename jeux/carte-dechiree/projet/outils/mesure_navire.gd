extends SceneTree
func _initialize() -> void: _l.call_deferred()
func _l() -> void:
	var n := (load("res://modeles/navire_peint.glb") as PackedScene).instantiate() as Node3D
	get_root().add_child(n)
	var tot := 0
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var t := 0
		for s in mi.mesh.get_surface_count():
			var a = mi.mesh.surface_get_arrays(s); t += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
		tot += t
		var b := mi.global_transform * mi.mesh.get_aabb()
		print("M %-34s %6d  y %.2f..%.2f x %.1f..%.1f z %.1f..%.1f" % [mi.name, t, b.position.y, b.end.y, b.position.x, b.end.x, b.position.z, b.end.z])
	print("TOTAL ", tot)
	quit()
