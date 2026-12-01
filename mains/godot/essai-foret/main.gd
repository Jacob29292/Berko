extends Node3D
# 2e scène test du kit Navigx (aucun fichier de « L'île du phare ») : une clairière de forêt au crépuscule, un moulin
# à eau en ruine qu'on peut visiter, une rivière qui coule. Le but : trouver les trous du kit (mains/godot/trous-du-kit.md).
# Tests : navigx/navigx_test_camera.gd, navigx_test_placement.gd, -- --mesure-fps.

var joueur: NavigxJoueur
var moulin: Node3D
var roue: Node3D
# Le lit de la rivière : une petite chute (0,5 m) juste en aval de la roue du moulin ; il sort du terrain des deux côtés
# (le lointain du kit le prolonge jusqu’à l’horizon).
var lit := PackedVector3Array([Vector3(1, 3.07, -74), Vector3(4, 3.0, -55), Vector3(12, 2.85, -25), Vector3(14.5, 2.72, -4), Vector3(14.6, 2.68, 1.0), Vector3(14.4, 2.18, 2.8), Vector3(13, 2.1, 14), Vector3(4, 1.95, 34), Vector3(-6, 1.8, 58), Vector3(-11, 1.73, 75)])
var sentier := PackedVector3Array([Vector3(-6, 0, 40), Vector3(-3, 0, 22), Vector3(-1, 0, 8), Vector3(4, 0, 1)])
var _hauteur: Callable


func _base(x: float, z: float) -> float:
	# Une cuvette douce : la clairière au milieu (~3,2 m), des collines boisées autour.
	var r := Vector2(x, z).length()
	var collines := smoothstep(14.0, 50.0, r) * 4.5
	return 3.2 + collines + 0.45 * sin(x * 0.11) * cos(z * 0.09) + 0.25 * sin(x * 0.31 + z * 0.17)


func hauteur(x: float, z: float) -> float:
	return float(_hauteur.call(x, z))


func _ready() -> void:
	_hauteur = NavigxRiviere.creuser(_base, lit, 5.0, 1.0, 3.5)
	var chemin := func(x: float, z: float) -> float:
		return 1.0 - smoothstep(0.7, 1.5, NavigxRiviere.distance(sentier, Vector3(x, 0, z)))
	NavigxIle.terrain(self, _hauteur, 120.0, 1.0, [], 3.0, chemin, 2.3, 0.5)
	NavigxLointain.creer(self, _hauteur, 120.0, 7, 0.9, [[lit, 5.0, 0.9]])   # collines et forêt lointaines : pas de bord du monde
	# Quelques rochers dans le courant (l'écume les entoure).
	var rochers_eau := []
	for k in 3:
		var pr: Vector3 = [Vector3(13.6, 0, 8.0), Vector3(15.2, 0, 4.2), Vector3(9.5, 0, 22.0)][k]
		var ro := KitCampagne.galet(20 + k, 0.9 + 0.25 * k)
		add_child(ro)
		# Posé sur le lit et assez haut pour sortir de l'eau (le bas mouillé dedans) : pas un rocher qui flotte.
		var fond := hauteur(pr.x, pr.z)
		ro.global_position = Vector3(pr.x, fond - 0.1, pr.z)
		ro.scale.y = maxf(1.0, (NavigxRiviere.niveau(lit, pr) - fond + 0.35) / (0.55 * (0.9 + 0.25 * k)))
		ro.set_meta("navigx_pose", "rocher_riviere"); ro.set_meta("navigx_solide", 0.7)
		rochers_eau.append([pr, 0.7 + 0.2 * k])
	NavigxRiviere.creer(self, lit, 5.0, 0.9, rochers_eau)
	# Le moulin (kit NavigxBatisseur) : en pierre, un étage avec escalier, toit à pignons hauts (43°), 3 × 3 cases de 3 m,
	# plafonds de 3,8 m, porte au sud.
	var plan := {"nom": "Moulin", "cases": [3, 3], "rehausse": 0.35, "hauteur_toit": 4.2, "materiau": "pierre", "etages": 2,
		"murs": {"sud": ["plein", "porte", "fenetre"], "nord": ["fenetre", "plein", "plein"], "ouest": ["plein", "fenetre", "plein"], "est": ["plein", "fenetre", "plein"]},
		"meubles": [{"type": "tonneau", "ou": [1.0, 1.2]}, {"type": "caisse_petrole", "ou": [7.6, 1.2]}, {"type": "cordage", "ou": [2.0, 7.6]}, {"type": "etagere", "ou": [0.4, 4.5], "tourne": 1.57}],
		"lumieres": [{"ou": [4.5, 3.0, 4.5], "couleur": "ffb070", "energie": 1.2, "portee": 8}]}
	moulin = NavigxBatisseur.construire(self, plan, Vector3(4.5, 0, -4.0), 0.0)
	moulin.set_meta("navigx_pose", "moulin"); moulin.set_meta("navigx_solide", 6.5); moulin.set_meta("navigx_suspendu", true)
	# La roue à aubes contre le mur est, les pieds dans la rivière.
	var t := moulin.global_transform
	var taille: Vector2 = moulin.get_meta("taille")
	var p_roue: Vector3 = t * Vector3(taille.x + 0.25 + 0.75, 0, taille.y * 0.5)   # fixée au mur est, côté rivière
	roue = KitCampagne.roue_a_aubes(2.4, 1.1, 0.7)
	add_child(roue)
	roue.global_position = Vector3(p_roue.x, NavigxRiviere.niveau(lit, p_roue) + 1.7, p_roue.z)
	roue.rotation.y = 0.0
	roue.set_meta("navigx_pose", "roue"); roue.set_meta("navigx_suspendu", true)
	# La forêt autour de la clairière (pas sur la rivière, le sentier ni le moulin).
	var interdit := func(p: Vector3) -> bool:
		return NavigxRiviere.distance(lit, p) < 5.5 or NavigxRiviere.distance(sentier, p) < 2.5 or Vector2(p.x - 4.5, p.z + 4.0).length() < 10.0
	NavigxForet.peupler(self, _hauteur, Vector3.ZERO, 16.0, 58.0, 170, interdit, 11, 25.0)
	NavigxForet.sol_forestier(self, _hauteur, Vector3.ZERO, 40.0, 1400, func(p: Vector3) -> bool: return NavigxRiviere.distance(lit, p) < 4.0 or NavigxRiviere.distance(sentier, p) < 1.2 or Vector2(p.x - 4.5, p.z + 4.0).length() < 7.5, 4, 4.0)
	# Quelques rochers, souches et une lanterne à la porte du moulin.
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for k in 6:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(9.0, 15.0)
		if interdit.call(p):
			continue
		var s := KitCampagne.souche(k) if k % 2 == 0 else KitRoche.rocher("rocher_%d" % (1 + k % 3), k)
		add_child(s)
		if k % 2 == 1:
			s.scale = Vector3.ONE * rng.randf_range(0.8, 1.3)
			s.set_meta("navigx_solide", 0.8)
		s.global_position = Vector3(p.x, hauteur(p.x, p.z) - 0.1, p.z)
		s.set_meta("navigx_pose", s.name)
	var porte: Vector3 = (moulin.get_meta("portes") as Array)[0]
	var lan := KitObjets.lanterne(true, 1.6, 6.0)
	add_child(lan)
	lan.global_position = porte + Vector3(1.6, 0.0, 1.0)
	lan.global_position.y = hauteur(lan.global_position.x, lan.global_position.z)
	lan.set_meta("navigx_pose", "lanterne")
	var vie := NavigxVie.new()
	add_child(vie)
	vie.hauteur = _hauteur
	vie.lucioles_aux_lanternes(self)
	# Le joueur (kit NavigxJoueur).
	joueur = NavigxJoueur.new()
	joueur.jeu = self
	add_child(joueur)
	joueur.global_position = Vector3(-5, hauteur(-5, 38) + 0.4, 38)
	vie.cible = joueur
	NavigxLumiere.flaques_aux_lanternes(self, [joueur])
	# Points de visite du test caméra : le sentier, la clairière, la porte, dedans, ressortir, la berge, la roue.
	var visite := [Vector3(-3, 0, 22), Vector3(0, 0, 6), porte + Vector3(0, 0, 3.5), porte + Vector3(0, 0, -2.5), porte + Vector3(-2.5, 0, -6.0), porte + Vector3(0, 0, 3.5), Vector3(9.0, 0, 8.0), Vector3(9.5, 0, -1.0)]
	for k in visite.size():
		var m := Marker3D.new(); m.name = "Visite%02d" % k
		m.add_to_group("navigx_visite")
		if k == 3:
			m.set_meta("attente", 40)
		add_child(m)
		var v: Vector3 = visite[k]
		m.global_position = Vector3(v.x, hauteur(v.x, v.z), v.z)
	NavigxCamera.arreter_sur_objets_construits.call_deferred(self, [joueur])
	if OS.get_cmdline_user_args().has("--mesure-fps"):
		var mf := Node.new()
		mf.set_script(load("res://navigx/navigx_test_fps.gd"))
		mf.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(mf)


func dans_un_batiment(p: Vector3) -> bool:
	var local: Vector3 = moulin.global_transform.affine_inverse() * p
	var tl: Vector2 = moulin.get_meta("taille")
	return local.x > 0.0 and local.z > 0.0 and local.x < tl.x and local.z < tl.y
