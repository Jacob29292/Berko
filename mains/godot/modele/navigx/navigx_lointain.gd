# Kit Navigx — le « lointain » : des collines et une forêt en silhouettes autour du terrain du jeu, de son bord jusqu'à
# ~2 km, pour qu'on ne voie jamais le bord du monde (comme l'anneau de mer de l'île). Même sol peint que le terrain
# (navigx_sol.gdshader, qui met la roche sur les pentes), couronnes d'arbres en un seul MultiMesh, tout fondu dans la
# brume de NavigxStyle. Peu coûteux : pas de collisions, pas d'ombres portées, peu de triangles au loin.
#   NavigxLointain.creer(self, hauteur, 80.0)           # hauteur : la fonction du terrain ; 80 : sa taille (carré, en m)
#   NavigxLointain.creer(self, hauteur, 120.0, 7, 0.8)  # graine, forêt (0 = collines nues, 1 = forêt dense)
# Le terrain du jeu reste où il est : le lointain part de son bord, à la même hauteur, puis monte en collines.
class_name NavigxLointain
extends RefCounted


## parent : la scène ; hauteur : func(x, z) -> float du terrain ; taille : côté du terrain carré centré en (0, 0).
## rayon : jusqu'où vont les collines ; hauteur_max : les plus hautes crêtes (m au-dessus du bord).
static func creer(parent: Node3D, hauteur: Callable, taille := 80.0, graine := 5, foret := 0.7, rayon := 2000.0, hauteur_max := 70.0) -> Node3D:
	var n := Node3D.new(); n.name = "Lointain"
	parent.add_child(n)
	var L := taille * 0.5
	var bruit := FastNoiseLite.new()
	bruit.seed = graine
	bruit.noise_type = FastNoiseLite.TYPE_PERLIN
	bruit.fractal_octaves = 4
	bruit.frequency = 0.004
	# Hauteur du lointain : au bord du terrain, la hauteur du bord ; puis des collines qui montent avec la distance.
	var h_loin := func(x: float, z: float) -> float:
		var q := Vector2(clampf(x, -L, L), clampf(z, -L, L))
		var d := Vector2(x, z).distance_to(q)
		var bord := float(hauteur.call(q.x, q.y))
		if d <= 0.0:
			return float(hauteur.call(x, z)) - 0.15   # sous le terrain du jeu (on ne le voit pas)
		var monte := smoothstep(0.0, 260.0, d)
		var collines := (bruit.get_noise_2d(x, z) * 0.5 + 0.5) * hauteur_max * monte
		var crete := pow(smoothstep(500.0, 1800.0, d), 1.5) * hauteur_max * 0.8 * (0.6 + 0.4 * bruit.get_noise_2d(x * 0.3 + 91.0, z * 0.3))
		return bord - 0.04 + d * 0.06 * (1.0 - monte) + collines + crete
	# Le maillage : une grille polaire, fine près du bord (1,5 m), de plus en plus large au loin.
	var rayons: Array[float] = []
	var r := maxf(L - 3.0, 1.0)
	while r < rayon:
		rayons.append(r)
		r += 1.5 if r < L * 1.5 else maxf(1.5, r * 0.08)
	rayons.append(rayon)
	var seg := 360
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hs := PackedFloat32Array(); hs.resize(rayons.size() * seg)
	for i in rayons.size():
		for j in seg:
			var a := TAU * j / seg
			hs[i * seg + j] = float(h_loin.call(cos(a) * rayons[i], sin(a) * rayons[i]))
	for i in rayons.size():
		for j in seg:
			var a := TAU * j / seg
			var p := Vector3(cos(a) * rayons[i], hs[i * seg + j], sin(a) * rayons[i])
			var i0 := maxi(i - 1, 0); var i1 := mini(i + 1, rayons.size() - 1)
			var dr := maxf(rayons[i1] - rayons[i0], 0.1)
			var dt := TAU * rayons[i] / seg * 2.0
			var gr := (hs[i1 * seg + j] - hs[i0 * seg + j]) / dr
			var ga := (hs[i * seg + (j + 1) % seg] - hs[i * seg + (j - 1 + seg) % seg]) / dt
			var radial := Vector3(cos(a), 0, sin(a)); var tang := Vector3(-sin(a), 0, cos(a))
			st.set_normal((Vector3.UP - radial * gr - tang * ga).normalized())
			st.set_color(Color(0, 0, 0, 0))
			st.set_uv2(Vector2(0.0, 0.0))
			st.add_vertex(p)
	for i in rayons.size() - 1:
		for j in seg:
			var a := i * seg + j; var b := i * seg + (j + 1) % seg
			var c := (i + 1) * seg + j; var d := (i + 1) * seg + (j + 1) % seg
			for v in [a, d, b, a, c, d]:   # sens horaire vu du dessus (Godot)
				st.add_index(v)
	var mi := MeshInstance3D.new(); mi.name = "Collines"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_sol.gdshader")
	m.set_shader_parameter("niveau_eau", -1000.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("navigx_garder", true)
	mi.set_meta("navigx_vie", true)   # décor sans collision : les tests de placement l'ignorent
	n.add_child(mi)
	if foret > 0.0:
		_foret(n, h_loin, L, rayon, graine, foret)
	return n


## Les couronnes d'arbres en silhouettes (sapins et feuillus), plus grosses et plus espacées au loin, par bosquets.
static func _foret(n: Node3D, h_loin: Callable, L: float, rayon: float, graine: int, densite: float) -> void:
	var r := RandomNumberGenerator.new(); r.seed = graine * 31 + 7
	var bosquets := FastNoiseLite.new(); bosquets.seed = graine + 3; bosquets.frequency = 0.012
	var formes: Array[Mesh] = []
	for k in 2:
		var st := KitBois._lot()
		var vert := Color(0.2, 0.3, 0.18) if k == 0 else Color(0.26, 0.34, 0.2)
		if k == 0:   # sapin : trois étages pointus
			for e in 3:
				KitObjets.ellipsoide(st, Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3(0, 0.42 + e * 0.2, 0)), Vector3(0.3 - e * 0.08, 0.26, 0.3 - e * 0.08), vert.darkened(e * 0.05), vert.darkened(0.4), 4, 7)
		else:        # feuillu : une couronne ronde
			KitObjets.ellipsoide(st, Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3(0, 0.64, 0)), Vector3(0.4, 0.34, 0.4), vert, vert.darkened(0.4), 4, 8)
		KitObjets.ellipsoide(st, Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3(0, 0.2, 0)), Vector3(0.045, 0.24, 0.045), Color(0.25, 0.18, 0.12), Color(0.15, 0.1, 0.08), 3, 5)
		formes.append(st.commit())
	var places: Array = [[], []]
	var essais := int(9000 * densite)
	for e in essais:
		# Plus d'arbres près (là où on les distingue), moins au loin (ils y sont plus gros).
		var d := L + 4.0 + pow(r.randf(), 2.2) * (rayon * 0.6)
		var a := r.randf() * TAU
		var x := cos(a) * d; var z := sin(a) * d
		var q := Vector2(clampf(x, -L, L), clampf(z, -L, L))
		var hors := Vector2(x, z).distance_to(q)
		if hors < 22.0:   # le lointain commence derrière : de près, c'est au jeu de planter (NavigxForet)
			continue
		if bosquets.get_noise_2d(x, z) < 0.35 - densite * 0.5:
			continue
		var echelle := (11.0 + hors * 0.03) * r.randf_range(0.75, 1.3)
		var k := 0 if r.randf() < 0.55 else 1
		places[k].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(echelle * 0.7, echelle * r.randf_range(0.9, 1.25), echelle * 0.7)), Vector3(x, float(h_loin.call(x, z)) - 0.5, z)))
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = formes[k]
		mm.instance_count = places[k].size()
		for i in places[k].size():
			mm.set_instance_transform(i, places[k][i])
		var mmi := MultiMeshInstance3D.new(); mmi.name = "Couronnes%d" % k
		mmi.multimesh = mm
		mmi.material_override = KitBois.mat_peint(Color.WHITE, 0.0, 0.0)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.set_meta("navigx_garder", true)
		mmi.set_meta("navigx_vie", true)
		n.add_child(mmi)
