extends SceneTree
# Captures de l'essai du kit : vue large, intérieur, carte papier, aube.   -- --sortie=C:/dossier
var n := 0
var jeu
var cam: Camera3D
var D := "user://captures"
func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="): D = a.substr(9)
	DirAccess.make_dir_recursive_absolute(D)
	jeu = load("res://main.tscn").instantiate(); root.add_child(jeu); current_scene = jeu
func _s(nom): root.get_viewport().get_texture().get_image().save_png(D + "/" + nom + ".png")
func _process(_d):
	n += 1
	if n == 10:
		var ui = root.get_node_or_null("NavigxUI")
		if ui != null: ui.pause_active = false
	if n == 30:
		cam = Camera3D.new(); cam.fov = 55; jeu.add_child(cam); cam.current = true
		cam.global_position = Vector3(26, 11, 34); cam.look_at(Vector3(-1, 1.5, 4))
	if n == 70: _s("1-vue-large")
	if n == 72:
		cam.current = false
		jeu.joueur.camera.camera.current = true
		jeu.joueur.global_position = Vector3(6.0, jeu.hauteur(6.0, 11.5) + 0.3, 11.5)
		jeu.joueur.camera.lacet = PI * 0.95
	if n == 90: _s("2b-rivage-avant")
	if n == 91:
		jeu.joueur.global_position = Vector3(14.0, jeu.hauteur(14.0, 16.0) + 0.3, 16.0)
		jeu.joueur.camera.lacet = -2.4
	if n == 108: _s("2c-rivage")
	if n == 109:
		jeu.joueur.global_position = Vector3(6.0, jeu.hauteur(6.0, 11.5) + 0.3, 11.5)
		jeu.joueur.camera.lacet = PI * 0.95
	if n == 130: _s("2-joueur-caisse")
	if n == 132: jeu.joueur.carte.basculer()
	if n == 170: _s("3-carte")
	if n == 172:
		jeu.joueur.carte.basculer()
		cam.current = true
		root.get_node("NavigxStyle").aube(4.0)
	if n == 300:
		_s("4-aube")
		return true
	return false
