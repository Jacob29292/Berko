extends SceneTree
# Trouve les yeux du gardien (outil, 2 passes) :
#   1) godot --path . --fixed-fps 30 -s res://outils/yeux_gardien.gd -- --images=C:/d/yeux
#      → yeux-face.png : la tête de face (caméra connue, au repos).
#   2) même commande + -- --pupilles=x1,y1,x2,y2 (pixels des deux pupilles lus sur l'image)
#      → un rayon par pupille contre le maillage du gardien dans sa pose du moment : le point touché, dans le repère
#        de l'os Head, est écrit dans res://modeles/gardien-v2/yeux.json (lu par NavigxVivant.paupieres).
var n := 0
var j: CharacterBody3D
var cam: Camera3D
var images := ""
var pupilles := PackedFloat32Array()


func _initialize() -> void:
	seed(20261201)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
		if a.begins_with("--pupilles="):
			for s in a.substr(11).split(","): pupilles.append(float(s))
	DirAccess.make_dir_recursive_absolute(images)
	root.add_child(load("res://main.tscn").instantiate())


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
		ui.pause_active = false
	if n == 30:
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c and "corps" in c and c.corps != null:
				j = c
		for cr in j.get_tree().get_nodes_in_group("crabes"):
			cr.set_physics_process(false)
			cr.global_position += Vector3(0, -300, 0)
		var plat := StaticBody3D.new(); var f := CollisionShape3D.new(); var bx := BoxShape3D.new()
		bx.size = Vector3(400, 1, 400); f.shape = bx; plat.add_child(f)
		root.get_child(root.get_child_count() - 1).add_child(plat)
		plat.global_position = Vector3(0, 59.5, 0)
		j.global_position = Vector3(0, 60.2, 150.0)
		j.corps.sol_fixe = 60.0
		cam = Camera3D.new(); cam.fov = 20.0
		root.get_child(root.get_child_count() - 1).add_child(cam); cam.current = true
	if j == null or n < 90:
		return false
	var sk: Skeleton3D = j.corps.sk
	var b := sk.find_bone("Head")
	var tete_g := sk.global_transform * sk.get_bone_global_pose(b)
	var av := Vector3(sin(j.modele.rotation.y), 0, cos(j.modele.rotation.y))
	cam.global_position = tete_g.origin + av * 1.6 + Vector3(0, 0.12, 0)
	cam.look_at(tete_g.origin + Vector3(0, 0.12, 0), Vector3.UP)
	if n == 95 and OS.get_cmdline_user_args().has("--reperes"):
		var y: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modeles/gardien-v2/yeux.json"))
		var ba := BoneAttachment3D.new(); ba.bone_name = "Head"; sk.add_child(ba)
		for k in ["oeil0", "oeil1"]:
			var h: Array = y[k]["head"]
			var s := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.006; sm.height = 0.012; s.mesh = sm
			var mm := StandardMaterial3D.new(); mm.albedo_color = Color(0, 1, 0); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mm.no_depth_test = true; s.material_override = mm
			ba.add_child(s)
			s.transform = Transform3D(Basis(), Vector3(h[0], h[1], h[2])).scaled_local(Vector3.ONE)
			s.global_position = tete_g * Vector3(h[0], h[1], h[2])
	if n == 100:
		root.get_viewport().get_texture().get_image().save_png(images.path_join("yeux-face.png"))
		if OS.get_cmdline_user_args().has("--reperes"):
			return true
		if pupilles.size() < 4:
			print("YEUX image écrite ; relance avec --pupilles=x1,y1,x2,y2")
			return true
		# Le maillage dans sa pose actuelle → une forme de collision pour lancer les rayons.
		var corps := StaticBody3D.new(); corps.collision_layer = 1 << 30; corps.collision_mask = 0
		root.get_child(root.get_child_count() - 1).add_child(corps)
		for mi: MeshInstance3D in j.modele.find_children("*", "MeshInstance3D", true, false):
			var cuit: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
			print("YEUX maillage ", mi.name, " skin ", mi.skin != null, " cuit ", cuit != null and cuit.get_surface_count() > 0)
			if cuit == null or cuit.get_surface_count() == 0:
				continue
			print("YEUX aabb cuit ", cuit.get_aabb(), " mi global ", mi.global_transform.origin, " échelle ", mi.global_transform.basis.get_scale(), " tête ", tete_g.origin)
			var f := CollisionShape3D.new(); f.shape = cuit.create_trimesh_shape()
			corps.add_child(f); f.global_transform = mi.global_transform
		var res := {}
		for i in 2:
			res["oeil%d" % i] = {}
		await_physics(res, tete_g)
		return false
	return n > 110


func await_physics(res: Dictionary, tete_g: Transform3D) -> void:
	await physics_frame
	await physics_frame
	var espace := cam.get_world_3d().direct_space_state
	var qt := PhysicsRayQueryParameters3D.create(cam.global_position, tete_g.origin)
	print("YEUX test vers la tête : ", espace.intersect_ray(qt))
	for i in 2:
		var px := Vector2(pupilles[i * 2], pupilles[i * 2 + 1])
		var o := cam.project_ray_origin(px); var d := cam.project_ray_normal(px)
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 5.0, 1 << 30)
		var hit := espace.intersect_ray(q)
		if hit.is_empty():
			print("YEUX œil %d : le rayon ne touche pas" % i); continue
		var local: Vector3 = tete_g.affine_inverse() * (hit.position as Vector3)
		var nl: Vector3 = (tete_g.basis.inverse() * (hit.normal as Vector3)).normalized()
		print("YEUX œil %d : monde %s, repère Head %s, normale %s" % [i, str(hit.position), str(local), str(nl)])
		res["oeil%d" % i] = {"head": [local.x, local.y, local.z], "normale": [nl.x, nl.y, nl.z]}
	var f := FileAccess.open("res://modeles/gardien-v2/yeux.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "  "))
	f.close()
	print("YEUX écrit")
	quit()
