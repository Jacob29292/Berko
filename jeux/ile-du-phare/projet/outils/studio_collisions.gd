extends SceneTree
# Avant / après de la passe collisions : les pires cas de navigx_test_collisions.gd et de la mesure des traversées.
#   godot --path . --fixed-fps 30 -s res://outils/studio_collisions.gd -- --images=C:/d/apres
#   même commande + --sans-reparer --sans-pieds-au-sol --anciennes-collisions → l'avant
var n := 0
var jeu: Node3D
var cam: Camera3D
var images := ""
var k := 0
# [nom, caméra, point regardé]
var vues := [
	["1-crabes-rochers", Vector3(17.5, 3.2, 19.0), Vector3(21.2, 0.8, 15.0)],
	["2-pattes-pente", Vector3(23.0, 10.0, 15.0), Vector3(26.7, 8.0, 11.5)],
	["3-tonneaux-filet", Vector3(-22.5, 2.4, 3.5), Vector3(-25.4, 0.7, 0.6)],
	["4-ancre-porte-phare", Vector3(16.0, 13.2, -19.0), Vector3(18.3, 11.9, -21.4)],
	["5-rames-plancher", Vector3(-5.5, 5.8, 5.8), Vector3(-7.8, 4.5, 3.8)],
	["6-coffre-quai", Vector3(-35.0, 2.0, 7.5), Vector3(-37.7, 0.6, 5.3)],
]


func _initialize() -> void:
	seed(20261201)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
	DirAccess.make_dir_recursive_absolute(images)
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
		ui.pause_active = false
	if n == 40:
		cam = Camera3D.new(); cam.fov = 55.0
		jeu.add_child(cam); cam.current = true
	if n < 45:
		return false
	if k >= vues.size():
		return true
	var t := (n - 45) % 30
	if t == 0:
		cam.global_position = vues[k][1]; cam.look_at(vues[k][2])
	if t == 25:
		root.get_viewport().get_texture().get_image().save_png(images.path_join(str(vues[k][0]) + ".png"))
		k += 1
	return false
