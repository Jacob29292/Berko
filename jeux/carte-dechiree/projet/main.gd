extends Node3D
# Scène de départ créée par Navigx : déjà jouable avec le kit. Le constructeur la fait grandir étape par étape.
# Garde hauteur(x, z) (le kit et les tests s'en servent), le joueur NavigxJoueur et les points « navigx_visite ».
# Tests : godot --path . --fixed-fps 30 -s res://navigx/navigx_test_camera.gd ; --headless -s res://navigx/navigx_test_placement.gd ;
# --headless -s res://navigx/navigx_test_rives.gd ; images/seconde : lance le jeu avec  -- --mesure-fps --qualite=bas

var joueur: NavigxJoueur


## Le relief : une prairie qui ondule doucement (au-dessus de l'eau partout : la mer du kit est au niveau 0).
func hauteur(x: float, z: float) -> float:
	return 2.0 + 0.7 * sin(x * 0.08) * cos(z * 0.07) + 0.3 * sin(x * 0.21 + z * 0.13)


func _ready() -> void:
	NavigxIle.terrain(self, hauteur, 80.0, 1.0, [], 3.0, Callable(), -5.0, 0.0)
	# Le lointain du kit : collines et forêt en silhouettes jusqu'à 2 km (on ne voit jamais le bord du terrain).
	NavigxLointain.creer(self, hauteur, 80.0)
	# Quelques rochers du kit, marqués pour le test de placement (rien ne flotte, rien ne se chevauche).
	for k in 3:
		var ou := [Vector3(9, 0, -6), Vector3(-11, 0, 4), Vector3(4, 0, 13)][k] as Vector3
		var ro := KitRoche.rocher("rocher_%d" % (1 + k), 40 + k)
		add_child(ro)
		ro.global_position = Vector3(ou.x, hauteur(ou.x, ou.z) - 0.15, ou.z)
		ro.set_meta("navigx_pose", "rocher_%d" % (1 + k))
		ro.set_meta("navigx_solide", 1.0)
	# Le joueur du kit : personnage animé (repos, marche, course), caméra 3e personne, E = action.
	joueur = NavigxJoueur.new()
	joueur.jeu = self
	add_child(joueur)
	joueur.global_position = Vector3(0, hauteur(0, 0) + 0.4, 0)
	# Points de visite du test caméra : le joueur y marche comme un vrai joueur.
	var visite := [Vector3(0, 0, -8), Vector3(8, 0, -2), Vector3(2, 0, 9), Vector3(-9, 0, 0)]
	for k in visite.size():
		var m := Marker3D.new(); m.name = "Visite%02d" % k
		m.add_to_group("navigx_visite")
		add_child(m)
		var v: Vector3 = visite[k]
		m.global_position = Vector3(v.x, hauteur(v.x, v.z), v.z)
	NavigxCamera.arreter_sur_objets_construits.call_deferred(self, [joueur])
	if OS.get_cmdline_user_args().has("--mesure-fps"):
		var mf := Node.new()
		mf.set_script(load("res://navigx/navigx_test_fps.gd"))
		mf.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(mf)
