extends SceneTree
# Studio du crabe (outil de développement) : un crabe seul sur le sable, il marche de côté, attaque, est retourné.
# On mesure le glissement des pieds (déplacement d'un pied pendant qu'il est au sol ÷ distance parcourue).
#   godot --path . --fixed-fps 30 -s res://outils/studio_crabe.gd -- --images=C:/d/crabe
var n := 0
var jeu: Node3D
var crabe: CharacterBody3D
var cam: Camera3D
var images := ""
var pieds_prec := {}
var glisse := 0.0
var parcouru := 0.0
var depart := Vector3.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
	if images != "":
		DirAccess.make_dir_recursive_absolute(images)
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _process(delta: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node_or_null("NavigxUI")
		if ui != null:
			if ui._action_titre.is_valid():
				ui._action_titre.call()
			ui.pause_active = false
	if n == 25:
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c:
				c.global_position.y = -300
				c.set_physics_process(false)
		for c in jeu.get_tree().get_nodes_in_group("crabes"):
			c.set_physics_process(false)
			c.global_position = Vector3(0, -300, 0)
		crabe = jeu.get_tree().get_nodes_in_group("crabes")[0]
		depart = Vector3(-16.0, 0, 17.0); depart.y = jeu.hauteur(depart.x, depart.z)
		crabe.global_position = depart
		crabe.rotation.y = 0.0
		cam = Camera3D.new(); cam.fov = 50.0
		jeu.add_child(cam); cam.current = true
	if n < 30:
		return false
	var t := (n - 30) / 30.0
	var corps: Node3D = crabe.corps
	var v := Vector3.ZERO
	var dos := false
	if t < 4.0:
		v = Vector3(1.4, 0, 0)                  # marche de côté
	elif t < 5.0:
		if n % 30 == 0 and corps != null:
			corps.attaquer()
	elif t < 8.0:
		dos = true
	else:
		print("GLISSEMENT crabe : %.1f %% (pied au sol %.3f m pour %.2f m parcourus)" % [100.0 * glisse / maxf(parcouru, 0.001), glisse / 8.0, parcouru])
		return true
	var vm := crabe.global_transform.basis * v
	crabe.global_position += vm * delta
	crabe.global_position.y = jeu.hauteur(crabe.global_position.x, crabe.global_position.z)
	if corps == null:
		crabe.global_position.y += 0.0
	else:
		corps.maj(delta, v / 0.85, dos)
	parcouru += vm.length() * delta
	# Glissement : pour chaque patte au sol (pied à moins de 3 cm du sol local), le déplacement monde du pied.
	if t < 4.0 and t > 0.5 and corps != null:
		for k in corps.pieds.size():
			var pied: Vector3 = corps.pieds[k]
			if pieds_prec.has(k) and corps.appuis[k] and pieds_prec[k][1]:
				glisse += Vector2(pied.x - pieds_prec[k][0].x, pied.z - pieds_prec[k][0].z).length() / 4.0
			pieds_prec[k] = [pied, corps.appuis[k]]
	cam.global_position = crabe.global_position + Vector3(0.8, 1.5, 3.4)
	cam.look_at(crabe.global_position + Vector3(0, 0.5, 0), Vector3.UP)
	if images != "" and n % 2 == 0:
		root.get_viewport().get_texture().get_image().save_png(images.path_join("img-%04d.png" % (n / 2)))
	return false
