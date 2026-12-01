# Kit Navigx — le « lointain » : l'horizon d'un terrain, en couches comme dans les studios, pour qu'on ne voie jamais le
# bord du monde (comme l'anneau de mer de l'île) :
#   1. proche (bord du terrain → 300 m) : une forêt aux 5 formes de NavigxForet (versions simplifiées), lisière
#      irrégulière, bosquets et trouées, sur le même sol peint que le terrain ;
#   2. milieu (300 m → 1,2 km) : des collines qui montent et descendent, couvertes de forêt EN MASSE (une surface de
#      cimes bosselée, pas des arbres un par un), avec des clairières et de la roche sur les pentes ;
#   3. lointain (1,2 → 3 km) : des crêtes en silhouettes, de plus en plus pâles et bleutées (perspective atmosphérique).
# Chaque couche est plus claire et plus froide que la précédente ; la ligne d'horizon monte et descend. Une rivière qui
# sort du terrain continue dans le lointain (un ruban d'eau dans sa vallée). Peu coûteux : pas de collisions ni d'ombres.
#   NavigxLointain.creer(self, hauteur, 80.0)                         # hauteur : la fonction du terrain ; 80 : sa taille
#   NavigxLointain.creer(self, hauteur, 120.0, 7, 0.9, [[lit, 5.0, 0.9]])   # graine, forêt (0-1), rivières [lit, largeur, vitesse]
class_name NavigxLointain
extends RefCounted

const BLEU := Color(0.5, 0.56, 0.68)        # la couleur des crêtes au loin (froide)
const HERBE := Color(0.17, 0.39, 0.16)      # mesuré à l’image : l’herbe du sol peint, au même éclairage
const SOL_HORS := 20.0                      # le sol peint (shader du terrain, cher au pixel) : 20 m après le bord ; ensuite la
                                            # masse (couleurs des sommets, éclairée par sommet : 4 fois moins chère) prend le relais
const R_FIN := 3000.0


## parent : la scène ; hauteur : func(x, z) -> float du terrain ; taille : côté du terrain carré centré en (0, 0).
## rivieres : [[lit, largeur, vitesse], ...] des rivières du jeu (NavigxRiviere) : un bout au bord du terrain continue.
static func creer(parent: Node3D, hauteur: Callable, taille := 80.0, graine := 5, foret := 0.8, rivieres: Array = []) -> Node3D:
	var n := Node3D.new(); n.name = "Lointain"
	parent.add_child(n)
	var L := taille * 0.5
	var b1 := FastNoiseLite.new(); b1.seed = graine; b1.frequency = 0.0035; b1.fractal_octaves = 4
	var b2 := FastNoiseLite.new(); b2.seed = graine + 1; b2.frequency = 0.02; b2.fractal_octaves = 2
	var crete := FastNoiseLite.new(); crete.seed = graine + 2; crete.frequency = 0.0011; crete.fractal_octaves = 4
	crete.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var masque := FastNoiseLite.new(); masque.seed = graine + 3; masque.frequency = 0.006; masque.fractal_octaves = 3
	var cimes := FastNoiseLite.new(); cimes.seed = graine + 4; cimes.frequency = 0.09; cimes.fractal_octaves = 2
	# Les rivières prolongées : en coordonnées polaires (une vallée qui s'éloigne en serpentant).
	var ext: Array = []
	var lits: Array = []   # [lit, demi-largeur] : la partie du lit du jeu qui dépasse du terrain est creusée ici aussi
	for rv in rivieres:
		lits.append([rv[0], float(rv[1]) * 0.5])
		var lit: PackedVector3Array = rv[0]
		var longueur := 0.0
		for i in lit.size() - 1:
			longueur += lit[i].distance_to(lit[i + 1])
		for bout in [0, lit.size() - 1]:
			var p: Vector3 = lit[bout]
			var q := Vector2(clampf(p.x, -L, L), clampf(p.z, -L, L))
			if Vector2(p.x, p.z).distance_to(q) > 0.0 or minf(L - absf(p.x), L - absf(p.z)) < 12.0:
				ext.append({"r0": Vector2(p.x, p.z).length(), "a0": atan2(p.z, p.x), "niveau": p.y, "largeur": float(rv[1]),
					"vitesse": float(rv[2]), "aval": bout != 0, "uv0": longueur if bout != 0 else 0.0, "phase": float(graine + bout)})
	var riv_info := func(x: float, z: float) -> Vector3:   # (distance au milieu de la vallée, niveau, demi-largeur) ; x = INF si aucune
		var r := Vector2(x, z).length(); var a := atan2(z, x)
		var meilleur := Vector3(INF, 0, 0)
		for lv in lits:
			var lit: PackedVector3Array = lv[0]
			var nb := lit.size()
			var avant := Vector2(x - lit[0].x, z - lit[0].z).dot(Vector2(lit[1].x - lit[0].x, lit[1].z - lit[0].z)) < 0.0
			var apres := Vector2(x - lit[nb - 1].x, z - lit[nb - 1].z).dot(Vector2(lit[nb - 1].x - lit[nb - 2].x, lit[nb - 1].z - lit[nb - 2].z)) > 0.0
			if not avant and not apres:
				var pr := NavigxRiviere.proche(lit, Vector3(x, 0, z))
				if pr.x < meilleur.x:
					meilleur = Vector3(pr.x, pr.y, float(lv[1]))
		for e in ext:
			if r < float(e["r0"]) - 2.0:
				continue
			var s := r - float(e["r0"])
			var ac: float = float(e["a0"]) + 60.0 * sin(s / 170.0 + float(e["phase"])) * smoothstep(0.0, 120.0, s) / maxf(r, 1.0)
			var d := absf(wrapf(a - ac, -PI, PI)) * r
			if d < meilleur.x:
				var niv: float = float(e["niveau"]) + (-s if bool(e["aval"]) else s) * 0.004
				meilleur = Vector3(d, niv, float(e["largeur"]) * 0.5 * (1.0 + s / 900.0))
		return meilleur
	# Le relief : au bord, la hauteur du bord ; puis des collines, puis des crêtes ; la vallée des rivières creusée dedans.
	var relief := func(x: float, z: float) -> float:
		var q := Vector2(clampf(x, -L, L), clampf(z, -L, L))
		var d := Vector2(x, z).distance_to(q)
		if d <= 0.0:
			return float(hauteur.call(x, z)) - 0.15   # sous le terrain du jeu
		var bord := float(hauteur.call(q.x, q.y))
		var h := bord - 0.04 + 12.0 * smoothstep(0.0, 320.0, d) + b2.get_noise_2d(x, z) * 4.0 * smoothstep(0.0, 60.0, d)
		h += (b1.get_noise_2d(x, z) * 0.5 + 0.5) * 55.0 * smoothstep(60.0, 500.0, d)
		h += (crete.get_noise_2d(x, z) * 0.5 + 0.5) * 340.0 * smoothstep(900.0, 1900.0, d)
		if not ext.is_empty():
			var rv: Vector3 = riv_info.call(x, z)
			if rv.x < 600.0:
				var fond := rv.y - 1.0 * (1.0 - smoothstep(rv.z * 0.3, rv.z, rv.x))
				var berge := rv.y + maxf(rv.x - rv.z, 0.0) * 0.35 * (1.0 + rv.x / 150.0)
				h = minf(h, fond if rv.x < rv.z else berge)
		return h
	# La forêt (0 = trouée, clairière) : bosquets, jamais sur la rivière.
	var bois := func(x: float, z: float) -> float:
		var m := smoothstep(-0.25 + (1.0 - foret) * 0.5, 0.05 + (1.0 - foret) * 0.5, masque.get_noise_2d(x, z))
		if not ext.is_empty():
			var rv: Vector3 = riv_info.call(x, z)
			m *= smoothstep(rv.z + 6.0, rv.z + 25.0, rv.x)
		return m
	n.set_meta("taille", taille)
	n.set_meta("relief", relief)   # la hauteur du lointain en (x, z) : pour y poser quelque chose (ou une caméra)
	# L'air du lointain = l'horizon du style (relu de temps en temps : l'aube, la nuit le changent).
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar t := 0.0\nfunc _process(d: float) -> void:\n\tt -= d\n\tif t > 0.0:\n\t\treturn\n\tt = 0.5\n\tvar w := get_world_3d()\n\tif w != null and w.environment != null:\n\t\tNavigxLointain._mat_loin().set_shader_parameter(\"air\", w.environment.fog_light_color)\n"
	s.reload()
	n.set_script(s)
	n.set_process(true)
	var r_sol := L * 1.42 + SOL_HORS   # au-delà des coins du terrain
	_sol(n, relief, L, r_sol)
	_masse(n, relief, bois, cimes, L, r_sol)
	if foret > 0.0:
		_arbres(n, relief, bois, L, graine)
	for e in ext:
		_eau(n, e)
	return n


## 1. Le sol peint (même shader que le terrain) du bord jusqu'à R_SOL : grille polaire fine près du bord.
static func _sol(n: Node3D, relief: Callable, L: float, R_SOL: float) -> void:
	var rayons: Array[float] = []
	var r := maxf(L - 3.0, 1.0)
	while r < R_SOL:
		rayons.append(r)
		r += 1.5 if r < L * 1.5 else maxf(1.5, r * 0.05)
	rayons.append(R_SOL)
	var mi := _anneau(rayons, 360, relief, Callable())
	mi.name = "Sol"
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_sol.gdshader")
	m.set_shader_parameter("niveau_eau", -1000.0)
	mi.material_override = m
	n.add_child(mi)


## 2 et 3. La masse : de R_MASSE à 3 km, le relief + la forêt en masse (cimes bosselées), couleurs de plus en plus pâles et
## bleutées avec la distance ; sous le sol peint avant R_SOL là où il n'y a pas de forêt.
static func _masse(n: Node3D, relief: Callable, bois: Callable, cimes: FastNoiseLite, L: float, R_SOL: float) -> void:
	var R_MASSE := R_SOL - 12.0
	var rayons: Array[float] = []
	var r := R_MASSE
	while r < R_FIN:
		rayons.append(r)
		r += maxf(2.5, r * 0.03)
	rayons.append(R_FIN)
	var couleur := func(x: float, z: float, h: float, pente: float) -> Array:
		var d := Vector2(x, z).length()
		# La forêt en masse : après la couche des arbres un par un (300 m), jusqu'aux crêtes du fond (sans arbres).
		var f: float = float(bois.call(x, z)) * smoothstep(L + 100.0, L + 150.0, d) * (1.0 - smoothstep(1100.0, 1700.0, d))
		var bosses := cimes.get_noise_2d(x, z)
		var dessus := f * (13.0 + d * 0.02 + 5.0 * bosses)
		var sous := -0.3 * (1.0 - smoothstep(R_SOL - 20.0, R_SOL, d)) * (1.0 - f)
		var c := HERBE.lerp(Color(0.5, 0.47, 0.4), smoothstep(0.35, 0.7, pente))   # herbe (celle du sol peint), roche
		c = c.lerp(Color(0.14, 0.24, 0.15).lerp(Color(0.2, 0.3, 0.16), bosses * 0.5 + 0.5), smoothstep(0.0, 0.4, f))
		# Plus froid et plus clair avec la distance (l'air, lui, est ajouté par le shader).
		var loin := pow(smoothstep(200.0, R_FIN, d), 0.7)
		c = c.lerp(BLEU, loin * 0.6).lightened(loin * 0.1)
		return [h + dessus + sous, c]
	var mi := _anneau(rayons, 480, relief, couleur)
	mi.name = "Collines"
	mi.material_override = _mat_loin()
	n.add_child(mi)


## Le matériau du lointain : la couleur des sommets, éclairée par sommet (peu coûteux : ces surfaces couvrent la moitié
## de l'écran ; le shader peint y coûtait 16 % d'i/s), sans reflets. Le style du jeu ne le remplace pas (navigx_garder).
## Sa brume est la sienne (navigx_lointain.gdshader : plus d'air avec la distance, mais une crête reste lisible sur le
## ciel) ; la brume du style, réglée pour le terrain du jeu, effaçait collines et crêtes.
static var _mat: ShaderMaterial
static func _mat_loin() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://navigx/navigx_lointain.gdshader")
	return _mat


## Une grille polaire (rayons × seg) ; couleur(x, z, h, pente) -> [hauteur, Color] (sinon : hauteur = relief, sans couleur).
static func _anneau(rayons: Array[float], seg: int, relief: Callable, couleur: Callable) -> MeshInstance3D:
	var nr := rayons.size()
	var hs := PackedFloat32Array(); hs.resize(nr * seg)
	for i in nr:
		for j in seg:
			var a := TAU * j / seg
			hs[i * seg + j] = float(relief.call(cos(a) * rayons[i], sin(a) * rayons[i]))
	var hf := hs.duplicate()
	var cols: Array[Color] = []
	if couleur.is_valid():
		cols.resize(nr * seg)
	var normales: Array[Vector3] = []; normales.resize(nr * seg)
	for i in nr:
		for j in seg:
			var a := TAU * j / seg
			var i0 := maxi(i - 1, 0); var i1 := mini(i + 1, nr - 1)
			var gr := (hs[i1 * seg + j] - hs[i0 * seg + j]) / maxf(rayons[i1] - rayons[i0], 0.1)
			var ga := (hs[i * seg + (j + 1) % seg] - hs[i * seg + (j - 1 + seg) % seg]) / (TAU * rayons[i] / seg * 2.0)
			var radial := Vector3(cos(a), 0, sin(a)); var tang := Vector3(-sin(a), 0, cos(a))
			normales[i * seg + j] = (Vector3.UP - radial * gr - tang * ga).normalized()
			if couleur.is_valid():
				var res: Array = couleur.call(cos(a) * rayons[i], sin(a) * rayons[i], hs[i * seg + j], 1.0 - normales[i * seg + j].y * normales[i * seg + j].y)
				hf[i * seg + j] = res[0]; cols[i * seg + j] = res[1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nr:
		for j in seg:
			var a := TAU * j / seg
			var k := i * seg + j
			st.set_normal(normales[k])
			st.set_color(Color(cols[k].r, cols[k].g, cols[k].b, 0.0) if couleur.is_valid() else Color(0, 0, 0, 0))
			st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO)
			st.add_vertex(Vector3(cos(a) * rayons[i], hf[k], sin(a) * rayons[i]))
	for i in nr - 1:
		for j in seg:
			var a := i * seg + j; var b := i * seg + (j + 1) % seg
			var c := (i + 1) * seg + j; var d := (i + 1) * seg + (j + 1) % seg
			for v in [a, d, b, a, c, d]:   # sens horaire vu du dessus (Godot)
				st.add_index(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("navigx_garder", true)
	mi.set_meta("navigx_vie", true)   # décor sans collision : les tests de placement l'ignorent
	return mi


## 1. Les arbres de la couche proche : les 5 formes de NavigxForet simplifiées, en MultiMesh. Règle de forme (critique
## DA : « des champignons, des parasols ») : couronne haute (hauteur >= 0,7 x largeur), tronc visible <= 1/3 de l'arbre,
## jamais de couronne plate. Serrés (les couronnes se chevauchent : une masse, pas de ciel entre les arbres) ; plus
## grands et plus espacés en s'éloignant ; lisière irrégulière (18 à 45 m du bord) ; trouées et clairières (bois).
static func _arbres(n: Node3D, relief: Callable, bois: Callable, L: float, graine: int) -> void:
	var r := RandomNumberGenerator.new(); r.seed = graine * 31 + 7
	var lisiere := FastNoiseLite.new(); lisiere.seed = graine + 9; lisiere.frequency = 0.03
	var formes := []
	for f in NavigxForet.FORMES:
		formes.append(_forme(f))
	var places: Array = [[], [], [], [], []]
	var rr := L
	while rr < L * 1.42 + 160.0:
		var ecart := 4.2 + maxf(rr - L, 0.0) * 0.045
		var nb := int(TAU * rr / ecart)
		for i in nb:
			var a := (float(i) + r.randf_range(-0.35, 0.35)) * TAU / nb
			var d := rr + r.randf_range(-0.35, 0.35) * ecart
			var x := cos(a) * d; var z := sin(a) * d
			var q := Vector2(clampf(x, -L, L), clampf(z, -L, L))
			var hors := Vector2(x, z).distance_to(q)
			if hors < 18.0 + 27.0 * (lisiere.get_noise_2d(x, z) * 0.5 + 0.5) or hors > 150.0:
				continue
			if r.randf() > float(bois.call(x, z)) * 1.3:
				continue
			var k := r.randi() % 5
			var haut := r.randf_range(10.0, 14.0) * (1.0 + hors / 120.0)
			places[k].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(haut * r.randf_range(0.9, 1.15), haut, haut * r.randf_range(0.9, 1.15))), Vector3(x, float(relief.call(x, z)) - 0.3, z)))
		rr += ecart
	for k in 5:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = formes[k]
		mm.instance_count = places[k].size()
		for i in places[k].size():
			mm.set_instance_transform(i, places[k][i])
		var mmi := MultiMeshInstance3D.new(); mmi.name = "Arbres_%s" % NavigxForet.FORMES[k]
		mmi.multimesh = mm
		mmi.material_override = _mat_loin()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.set_meta("navigx_garder", true)
		mmi.set_meta("navigx_vie", true)
		n.add_child(mmi)


## Une forme d'arbre simplifiée, haute de 1 (mise à l'échelle par instance), aux couleurs de NavigxForet. Tronc visible
## sous 0,3 ; couronne de 0,25 à 1,0 ; largeur 0,55 à 0,65 (hauteur de couronne / largeur >= 1,1).
static func _forme(forme: String) -> Mesh:
	var st := KitBois._lot()
	var ec := Color(0.2, 0.17, 0.15)   # troncs sombres : ils lisent comme l’ombre sous les couronnes
	var fe: Color = NavigxForet.FEUILLES[0]
	var ai: Color = NavigxForet.AIGUILLES[1]
	var m := Basis.from_scale(Vector3(-1, 1, 1))   # (les ellipsoïdes du kit : sens des faces)
	match forme:
		"sapin":   # cônes étagés jusqu'en bas (tronc à peine visible)
			KitObjets.cylindre(st, Transform3D(), 0.035, 0.025, 0.2, ec, 5, 0.0)
			for e in 4:
				KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, 0.12 + e * 0.2, 0)), 0.3 - e * 0.065, 0.0, 0.42 - e * 0.05, ai.darkened(e * 0.03), 7, 0.3)
		"pin":     # couronne haute et ovale, en haut d'un tronc d'un tiers
			KitObjets.cylindre(st, Transform3D(), 0.04, 0.03, 0.4, ec, 5, 0.0)
			KitObjets.ellipsoide(st, Transform3D(m, Vector3(0, 0.63, 0)), Vector3(0.26, 0.37, 0.26), ai, ai.darkened(0.4), 4, 7)
			KitObjets.ellipsoide(st, Transform3D(m, Vector3(0.1, 0.48, 0.05)), Vector3(0.18, 0.2, 0.18), ai.lightened(0.04), ai.darkened(0.4), 3, 6)
		"haut":    # peuplier : étroit et très haut
			KitObjets.cylindre(st, Transform3D(), 0.03, 0.02, 0.25, ec, 5, 0.0)
			KitObjets.ellipsoide(st, Transform3D(m, Vector3(0, 0.6, 0)), Vector3(0.17, 0.42, 0.17), fe.lightened(0.05), fe.darkened(0.4), 4, 7)
		"penche":
			KitObjets.cylindre(st, Transform3D(Basis(Vector3.FORWARD, 0.2), Vector3.ZERO), 0.04, 0.03, 0.4, ec, 5, 0.0)
			KitObjets.ellipsoide(st, Transform3D(m, Vector3(-0.1, 0.62, 0)), Vector3(0.3, 0.36, 0.28), NavigxForet.FEUILLES[2], fe.darkened(0.4), 4, 7)
			KitObjets.ellipsoide(st, Transform3D(m, Vector3(0.08, 0.45, 0.06)), Vector3(0.2, 0.2, 0.2), NavigxForet.FEUILLES[2].darkened(0.08), fe.darkened(0.4), 3, 6)
		_:         # rond (chêne) : couronne en dôme haut, plusieurs masses
			KitObjets.cylindre(st, Transform3D(), 0.045, 0.035, 0.32, ec, 5, 0.0)
			KitObjets.ellipsoide(st, Transform3D(m, Vector3(0, 0.62, 0)), Vector3(0.3, 0.36, 0.3), NavigxForet.FEUILLES[1], fe.darkened(0.4), 4, 7)
			KitObjets.ellipsoide(st, Transform3D(m, Vector3(0.14, 0.46, 0.1)), Vector3(0.2, 0.2, 0.2), fe, fe.darkened(0.4), 3, 6)
			KitObjets.ellipsoide(st, Transform3D(m, Vector3(-0.13, 0.48, -0.08)), Vector3(0.19, 0.2, 0.19), NavigxForet.FEUILLES[3], fe.darkened(0.4), 3, 6)
	return st.commit()


## La rivière qui continue : un ruban d'eau (le shader de NavigxRiviere) qui suit le fond de sa vallée en serpentant.
static func _eau(n: Node3D, e: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r0: float = e["r0"]
	var pts: Array = []
	var s := 0.0
	while s < 2400.0:
		var r := r0 - 1.0 + s
		var ac: float = float(e["a0"]) + 60.0 * sin(s / 170.0 + float(e["phase"])) * smoothstep(0.0, 120.0, s) / maxf(r, 1.0)
		var niv: float = float(e["niveau"]) + (-s if bool(e["aval"]) else s) * 0.004
		pts.append([Vector3(cos(ac) * r, niv, sin(ac) * r), float(e["largeur"]) * 0.5 * (1.0 + s / 900.0) + 0.6])
		s += 2.0 if s < 60.0 else s * 0.04
	var long := 0.0
	var sens := 1.0 if bool(e["aval"]) else -1.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i][0]; var b: Vector3 = pts[i + 1][0]
		var dir := ((b - a) * Vector3(1, 0, 1)).normalized()
		var la := Vector3(-dir.z, 0, dir.x) * float(pts[i][1]); var lb := Vector3(-dir.z, 0, dir.x) * float(pts[i + 1][1])
		var l2 := long + a.distance_to(b)
		var u0: float = float(e["uv0"]) + sens * long; var u1: float = float(e["uv0"]) + sens * l2
		var q := [[a - la, Vector2(u0, 0)], [a + la, Vector2(u0, 1)], [b + lb, Vector2(u1, 1)], [b - lb, Vector2(u1, 0)]]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[idx][1]); st.set_uv2(Vector2.ZERO); st.set_normal(Vector3.UP); st.add_vertex(q[idx][0])
		long = l2
	var mi := MeshInstance3D.new(); mi.name = "RiviereLointaine"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_riviere.gdshader")
	m.set_shader_parameter("vitesse", float(e["vitesse"]))
	m.set_shader_parameter("demi_largeur", float(e["largeur"]) * 0.5 + 0.6)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("navigx_garder", true)
	n.add_child(mi)
