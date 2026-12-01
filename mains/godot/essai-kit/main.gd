extends Node3D
# Essai du kit Navigx (preuve qu'il est réutilisable) : une petite île neuve bâtie SEULEMENT avec le kit et ses API,
# sans rien de « L'île du phare » : relief, mer, un quai avec son échelle, une cabane, une caisse à ouvrir, un crabe,
# des rochers où la vague se brise, la carte papier (M), l'aube (K), l'interface dans le monde.
# Les tests du kit : navigx/navigx_test_camera.gd, navigx_test_placement.gd, navigx_test_rives.gd, -- --mesure-fps.

const RAYON := 26.0
var joueur: CharacterBody3D
var cabane: Node3D
var caisse: Node3D
var cristal_ceinture: MeshInstance3D
var indic: Label3D
var rng := RandomNumberGenerator.new()


func hauteur(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var bosse := 0.6 * sin(x * 0.17) * cos(z * 0.13)
	return lerpf(2.4 + bosse, -2.6, smoothstep(RAYON - 12.0, RAYON + 8.0, r))


func _ready() -> void:
	rng.seed = 7
	_terrain()
	NavigxOcean.creer(self, 0.0, "nuit")
	# Le quai (kit) : du rivage vers le large, avec son échelle praticable.
	var bord := Vector2(0, RAYON - 3.0)
	var q := KitDecor.quai(self, {"depart": [bord.x, bord.y], "fin": [bord.x, bord.y + 13.0], "largeur": 3.0, "casse_a": 0.85}, rng)
	q.set_meta("navigx_pose", "quai"); q.set_meta("navigx_suspendu", true)
	# La cabane (kit NavigxBatisseur) : 3 × 3 cases de 3 m, une porte au sud.
	var plan := {"nom": "Cabane", "cases": [3, 3], "rehausse": 0.35, "hauteur_toit": 2.4,
		"murs": {"sud": ["plein", "porte", "fenetre"], "nord": ["plein", "fenetre", "plein"], "ouest": ["plein", "fenetre", "plein"], "est": ["plein", "fenetre", "plein"]},
		"meubles": [{"type": "table", "ou": [4.5, 3.5]}, {"type": "lit", "ou": [7.0, 2.0], "tourne": 0.0}, {"type": "etagere", "ou": [1.0, 1.0]}],
		"lumieres": [{"ou": [4.5, 3.0, 4.5], "couleur": "ffbb77", "energie": 1.6, "portee": 8}]}
	cabane = NavigxBatisseur.construire(self, plan, Vector3(-4, 0, -2), 0.0)
	cabane.set_meta("navigx_pose", "cabane"); cabane.set_meta("navigx_solide", 6.0); cabane.set_meta("navigx_suspendu", true)
	# Rochers du rivage et palmiers.
	var rochers: Array[Vector3] = []
	for k in 5:
		var a := 0.9 + k * 0.55
		var p := Vector3(cos(a), 0, sin(a)) * (RAYON + 1.0)
		var r := KitRoche.rocher("rocher_%d" % (1 + k % 3), k)
		add_child(r)
		r.scale = Vector3.ONE * rng.randf_range(1.6, 2.4)
		r.global_position = Vector3(p.x, hauteur(p.x, p.z) - 0.4, p.z)
		r.set_meta("navigx_pose", "rocher"); r.set_meta("navigx_solide", 1.0)
		rochers.append(NavigxEcume.point_de_brisure(r, hauteur))
	for k in 4:
		var a := 3.6 + k * 0.5
		var p := Vector3(cos(a), 0, sin(a)) * (RAYON - 9.0)
		var pm := KitVege.palmier(k)
		add_child(pm)
		pm.scale = Vector3.ONE * 7.0
		pm.global_position = Vector3(p.x, hauteur(p.x, p.z) - 0.1, p.z)
		pm.set_meta("navigx_pose", "palmier"); pm.set_meta("navigx_solide", 0.5)
	# La caisse à ouvrir (touche E) devant la cabane, avec un cristal dedans.
	caisse = KitObjets.caisse(rng, 0.9)
	add_child(caisse)
	var pc := Vector3(6.0, 0, 9.0)
	caisse.global_position = Vector3(pc.x, hauteur(pc.x, pc.z), pc.z)
	caisse.add_to_group("navigx_marques")
	caisse.set_meta("navigx_pose", "caisse"); caisse.set_meta("navigx_solide", 0.6)
	_joueur()
	# Un crabe garde la caisse.
	var c := NavigxCrabe.new()
	c.cible = joueur
	c.zone_interdite = func(p: Vector3) -> bool: return _dans_cabane(p, 0.5)
	add_child(c)
	c.global_position = Vector3(9.0, hauteur(9.0, 11.0) + 0.5, 11.0)
	# L'écume : vagues sur les rochers, sillage du joueur, pilotis du quai.
	var e := NavigxEcume.new()
	e.suivre = joueur
	e.hauteur = hauteur
	e.rochers = rochers
	add_child(e)
	# Les points de visite du test caméra : dehors, la porte, la pièce, ressortir, le quai.
	var porte: Vector3 = (cabane.get_meta("portes") as Array)[0]
	var visite := [porte + Vector3(0, 0, 4.0), porte + Vector3(0, 0, 1.0), porte + Vector3(0, 0, -3.0), porte + Vector3(2.5, 0, -5.5), porte + Vector3(0, 0, -2.0), porte + Vector3(0, 0, 3.0), Vector3(bord.x, 0, bord.y + 2.0), Vector3(bord.x, 0, bord.y + 9.0)]
	for k in visite.size():
		var m := Marker3D.new(); m.name = "Visite%02d" % k
		m.add_to_group("navigx_visite")
		if k == 2:
			m.set_meta("attente", 40)
		add_child(m)
		var v: Vector3 = visite[k]
		m.global_position = Vector3(v.x, maxf(hauteur(v.x, v.z), float(q.get_meta("niveau")) if k >= 6 else -INF), v.z)
	NavigxCamera.arreter_sur_objets_construits.call_deferred(self, [joueur], ["crabes"])
	if OS.get_cmdline_user_args().has("--mesure-fps"):
		var mf := Node.new()
		mf.set_script(load("res://navigx/navigx_test_fps.gd"))
		mf.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(mf)
	if OS.get_cmdline_user_args().has("--aube"):
		get_tree().create_timer(2.0).timeout.connect(func(): NavigxStyle.aube(6.0))


func _dans_cabane(p: Vector3, marge := 0.0) -> bool:
	var local: Vector3 = cabane.global_transform.affine_inverse() * p
	var t: Vector2 = cabane.get_meta("taille")
	return local.x > -marge and local.z > -marge and local.x < t.x + marge and local.z < t.y + marge


func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := 90; var L := 90.0
	var pt := func(i: int, k: int) -> Vector3:
		var x := -L / 2.0 + L * i / N; var z := -L / 2.0 + L * k / N
		return Vector3(x, hauteur(x, z), z)
	for i in N:
		for k in N:
			var a: Vector3 = pt.call(i, k); var b: Vector3 = pt.call(i + 1, k); var c: Vector3 = pt.call(i + 1, k + 1); var d: Vector3 = pt.call(i, k + 1)
			for v in [a, b, c, a, c, d]:
				var h: float = (v as Vector3).y
				st.set_color(Color(0.86, 0.77, 0.58) if h < 1.0 else Color(0.36, 0.52, 0.27))
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.95
	mi.material_override = m
	add_child(mi)
	var corps := StaticBody3D.new()
	var f := CollisionShape3D.new(); f.shape = mi.mesh.create_trimesh_shape()
	corps.add_child(f); add_child(corps)


func _joueur() -> void:
	joueur = preload("res://joueur_essai.gd").new()
	joueur.jeu = self
	add_child(joueur)
	joueur.global_position = Vector3(2, hauteur(2, 14) + 0.5, 14)
