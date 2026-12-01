extends SceneTree
# Captures de la 2e scène test du kit : vue large, clairière, moulin dehors, moulin dedans, roue et rivière.
var n := 0
var jeu
var cam: Camera3D
var D := ""
var vues: Array = []
func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="): D = a.substr(9)
	DirAccess.make_dir_recursive_absolute(D)
	jeu = load("res://main.tscn").instantiate(); root.add_child(jeu); current_scene = jeu
func _process(_d):
	n += 1
	if n == 10:
		var ui = root.get_node_or_null("NavigxUI")
		if ui != null:
			if ui._action_titre.is_valid(): ui._action_titre.call()
			ui.pause_active = false
	if n == 20:
		var j = jeu.joueur
		j.set_physics_process(false)
		var porte: Vector3 = (jeu.moulin.get_meta("portes") as Array)[0]
		j.global_position = porte + Vector3(-1.2, 0, 5.5); j.global_position.y = jeu.hauteur(j.global_position.x, j.global_position.z)
		cam = Camera3D.new(); cam.fov = 62; jeu.add_child(cam); cam.current = true
		var t: Transform3D = jeu.moulin.global_transform
		var r: Vector3 = jeu.roue.global_position
		vues = [["1-large", Vector3(-38, 26, 42), Vector3(4, 3, -4)],
			["2-clairiere", porte + Vector3(-4.0, 1.9, 11.5), porte + Vector3(0, 1.8, 0)],
			["3-moulin-dehors", porte + Vector3(6.0, 2.2, 9.0), porte + Vector3(1.5, 2.5, -2)],
			["4-moulin-dedans", t * Vector3(1.2, 1.8, 7.8), t * Vector3(6.5, 1.5, 2.0)],
			["5-roue-riviere", r + Vector3(-3.0, 1.2, 8.0), r + Vector3(0.5, -0.5, 0)],
			["6-riviere-foret", Vector3(6, 4.5, 26), Vector3(13, 2.5, 8)],
			["7-mur-pres", porte + Vector3(-2.6, 1.7, 2.6), porte + Vector3(-3.2, 1.4, 0)],
			["8-rochers-pres", Vector3(10.0, 5.5, 14.5), Vector3(14.0, -0.5, 5.5)]]
	for k in vues.size():
		var f0 := 30 + k * 30
		if n == f0:
			cam.global_position = vues[k][1]; cam.look_at(vues[k][2])
		if n == f0 + 25:
			root.get_viewport().get_texture().get_image().save_png(D + "/" + str(vues[k][0]) + ".png")
	return n >= 30 + vues.size() * 30 + 2 if vues.size() > 0 else false
