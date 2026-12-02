# Ajouté par Navigx : pose une carte écrite en grille (res://navigx/cartes/<nom>.json).
# Ne pas modifier : Navigx le remplace au besoin.
# Axes : x vers l'Est (+X), y de la grille vers le Sud (+Z). Le Nord est -Z.
class_name NavigxCarte
extends RefCounted

static var actuelle: Dictionary = {}
static var racine: Node3D
static var largeur := 0
static var hauteur := 0
static var case_m := 4.0
static var collines := 0.6
static var ondulation := 0.25
static var bordure := 6
static var _occupe := PackedByteArray()
static var _plat := PackedFloat32Array()   # 1 = à plat (rue, objet, clôture), -1 = eau, 0 = libre
static var _types := {}
static var _sol_bordure := {}
static var _hasard := RandomNumberGenerator.new()
static var _bruit := FastNoiseLite.new()
static var _materiaux := {}
static var plantes: Array[Node3D] = []


## Pose la carte res://navigx/cartes/<nom>.json sous `parent` et renvoie le nœud qui contient tout.
static func construire(parent: Node, nom: String = "carte") -> Node3D:
	var chemin := "res://navigx/cartes/%s.json" % nom
	if not FileAccess.file_exists(chemin):
		push_error("Navigx : carte introuvable : " + chemin)
		return null
	var c = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if typeof(c) != TYPE_DICTIONARY:
		push_error("Navigx : carte illisible : " + chemin)
		return null
	actuelle = c
	largeur = int(c.get("largeur", 8))
	hauteur = int(c.get("hauteur", 8))
	case_m = float(c.get("case_m", 4.0))
	_occupe = PackedByteArray()
	_occupe.resize(largeur * hauteur)
	if racine != null and is_instance_valid(racine):
		racine.queue_free()
	racine = Node3D.new()
	racine.name = "Carte_" + nom
	parent.add_child(racine)
	_hasard.seed = hash(nom)
	_bruit.seed = 7
	_bruit.noise_type = FastNoiseLite.TYPE_PERLIN
	_bruit.frequency = 1.0
	_bruit.fractal_type = FastNoiseLite.FRACTAL_NONE
	plantes.clear()

	var modeles := {}
	for m in c.get("modeles", []):
		modeles[m.get("id", "")] = m
	_preparer_relief(c)
	_construire_terrain(c)
	for o in c.get("objets", []):
		if modeles.has(o.get("modele", "")):
			_placer_objet(modeles[o.modele], o)
		else:
			push_error("Navigx : modèle inconnu dans la carte : " + str(o.get("modele")))
	for l in c.get("lignes", []):
		if modeles.has(l.get("modele", "")):
			_placer_ligne(modeles[l.modele], l)
		else:
			push_error("Navigx : modèle inconnu dans la carte : " + str(l.get("modele")))
	_habiller(c, modeles)
	_animer(c)
	return racine


## Le centre d'une case (x vers l'Est, y vers le Sud), posé sur le sol (relief compris).
static func position(x: float, y: float) -> Vector3:
	var p := Vector3((x + 0.5 - largeur / 2.0) * case_m, 0.0, (y + 0.5 - hauteur / 2.0) * case_m)
	p.y = hauteur_sol(p.x, p.z)
	return p


## La hauteur du sol à une position du monde (0 sur les rues et sous les objets).
static func hauteur_sol(monde_x: float, monde_z: float) -> float:
	if _plat.is_empty():
		return 0.0
	return _hauteur_case(monde_x / case_m + largeur / 2.0, monde_z / case_m + hauteur / 2.0)


## La case qui contient une position du monde.
static func case_de(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / case_m + largeur / 2.0), floori(p.z / case_m + hauteur / 2.0))


static func case_libre(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= largeur or y >= hauteur:
		return false
	return _occupe[y * largeur + x] == 0


## Une position libre au hasard (pas dans un objet, une clôture ou un sol bloqué), loin d'un point si demandé.
static func position_libre_aleatoire(loin_de: Vector3 = Vector3.ZERO, distance_min: float = 0.0) -> Vector3:
	for essai in 300:
		var x := randi_range(0, largeur - 1)
		var y := randi_range(0, hauteur - 1)
		if not case_libre(x, y) or _est_rue(_sol_de(x, y)):
			continue
		var p := position(x, y)
		if distance_min > 0.0 and p.distance_to(loin_de) < distance_min:
			continue
		return p
	return position(largeur / 2.0 - 0.5, hauteur / 2.0 - 0.5)


# ---------------------------------------------------------------- Le relief et le sol

static func _alea(a: float = 0.0, b: float = 1.0) -> float:
	return _hasard.randf_range(a, b)


static func _b(x: float, y: float) -> float:
	return (_bruit.get_noise_2d(x * 1.7 + 37.1, y * 1.7 + 91.7) + 1.0) * 0.5


static func _est_rue(t: Dictionary) -> bool:
	if t.is_empty():
		return false
	var n := str(t.get("nom", "")).to_lower()
	for mot in ["rue", "route", "chemin", "sentier", "trottoir", "place", "pav"]:
		if n.contains(mot):
			return true
	return false


static func _est_eau(t: Dictionary) -> bool:
	if t.is_empty() or not t.get("bloque", false):
		return false
	var n := str(t.get("nom", "")).to_lower()
	return n.contains("eau") or n.contains("lac") or n.contains("riv")


static func _sol_de(x: int, y: int) -> Dictionary:
	var lignes: Array = actuelle.get("sol", [])
	if x < 0 or y < 0 or x >= largeur or y >= hauteur or y >= lignes.size() or x >= str(lignes[y]).length():
		return _sol_bordure
	return _types.get(str(lignes[y])[x], _sol_bordure)


static func _preparer_relief(c: Dictionary) -> void:
	_types = {}
	for t in c.get("types_sol", []):
		var s := str(t.get("symbole", ""))
		if s.length() > 0:
			_types[s[0]] = t
	var r: Dictionary = c.get("relief", {})
	collines = float(r.get("collines", 0.6))
	ondulation = float(r.get("ondulation", 0.25))
	bordure = int(r.get("bordure_cases", 6))
	# Le sol de la bordure : le sol le plus courant qui n'est ni une rue ni bloqué (souvent l'herbe).
	var compte := {}
	_sol_bordure = {}
	var meilleur := 0
	for ligne in c.get("sol", []):
		for ch in str(ligne):
			var t: Dictionary = _types.get(ch, {})
			if t.is_empty() or t.get("bloque", false) or _est_rue(t):
				continue
			compte[ch] = compte.get(ch, 0) + 1
			if compte[ch] > meilleur:
				meilleur = compte[ch]
				_sol_bordure = t
	if _sol_bordure.is_empty():
		_sol_bordure = {"symbole": ".", "nom": "herbe", "couleur": "#6DA34D"}

	_plat = PackedFloat32Array()
	_plat.resize(largeur * hauteur)
	for y in hauteur:
		for x in largeur:
			var t := _sol_de(x, y)
			if _est_eau(t):
				_plat[y * largeur + x] = -1.0
				_occupe[y * largeur + x] = 1
			elif t.get("bloque", false):
				_plat[y * largeur + x] = 1.0
				_occupe[y * largeur + x] = 1
			elif _est_rue(t):
				_plat[y * largeur + x] = 1.0
	for o in c.get("objets", []):
		for y in range(int(o.y) - 1, int(o.y) + int(o.get("h", 1)) + 1):
			for x in range(int(o.x) - 1, int(o.x) + int(o.get("l", 1)) + 1):
				_aplanir(x, y)
	for l in c.get("lignes", []):
		for cse in _cases_ligne(l):
			_aplanir(cse.x, cse.y)


static func _aplanir(x: int, y: int) -> void:
	if x >= 0 and y >= 0 and x < largeur and y < hauteur and _plat[y * largeur + x] >= 0.0:
		_plat[y * largeur + x] = 1.0


static func _cases_ligne(l: Dictionary) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	var x1 := int(l.x1); var y1 := int(l.y1); var x2 := int(l.x2); var y2 := int(l.y2)
	var dx := signi(x2 - x1); var dy := signi(y2 - y1)
	var n := absi(x2 - x1) + absi(y2 - y1) + 1
	for i in n:
		res.append(Vector2i(x1 + dx * i, y1 + dy * i))
	return res


## Hauteur en coordonnées de cases (u vers l'Est, v vers le Sud ; peut sortir de la grille).
static func _hauteur_case(u: float, v: float) -> float:
	var dx := maxf(0.0, maxf(-u, u - largeur))
	var dy := maxf(0.0, maxf(-v, v - hauteur))
	var dehors := sqrt(dx * dx + dy * dy)
	if dehors > 0.0:
		# Les collines montent doucement autour du terrain de jeu.
		var monte := smoothstep(0.0, 1.0, clampf((dehors - 0.3) / maxf(1.0, bordure * 0.7), 0.0, 1.0))
		var forme := 0.55 + 0.45 * _b(u * 0.17, v * 0.17) + 0.15 * _b(u * 0.6, v * 0.6)
		return collines * 2.4 * case_m * monte * forme
	# Dedans : petites bosses douces, à plat près des rues et des objets, creux pour l'eau.
	var x0 := clampi(floori(u - 0.5), 0, largeur - 1)
	var x1 := clampi(x0 + 1, 0, largeur - 1)
	var y0 := clampi(floori(v - 0.5), 0, hauteur - 1)
	var y1 := clampi(y0 + 1, 0, hauteur - 1)
	var fx := clampf(u - 0.5 - x0, 0.0, 1.0)
	var fy := clampf(v - 0.5 - y0, 0.0, 1.0)
	var poids := [(1 - fx) * (1 - fy), fx * (1 - fy), (1 - fx) * fy, fx * fy]
	var cases := [_plat[y0 * largeur + x0], _plat[y0 * largeur + x1], _plat[y1 * largeur + x0], _plat[y1 * largeur + x1]]
	var libre := 0.0
	var eau := 0.0
	for i in 4:
		if cases[i] < 0.0:
			eau += poids[i]
		elif cases[i] < 0.5:
			libre += poids[i]
	var bosse := (_b(u * 0.33, v * 0.33) - 0.35) * ondulation * 0.25 * case_m
	return maxf(0.0, bosse) * libre - eau * 0.18 * case_m


static var _teintes := {}

static func _teinte(t: Dictionary) -> Color:
	var h := str(t.get("couleur", ""))
	if _teintes.has(h):
		return _teintes[h]
	var c := Color.html(h) if h.is_valid_html_color() else Color(0.42, 0.6, 0.3)
	_teintes[h] = c
	return c


static func _construire_terrain(c: Dictionary) -> void:
	var sol := Node3D.new()
	sol.name = "Sol"
	racine.add_child(sol)
	var B := bordure
	var tw := largeur + 2 * B
	var th := hauteur + 2 * B

	# La texture : les sols avec des bords irréguliers et des nuances, pas des cases.
	var P := 16
	var lt := mini(2048, tw * P)
	var ht := mini(2048, th * P)
	var image := Image.create(lt, ht, false, Image.FORMAT_RGB8)
	# Hauteurs sur une grille grossière (4 par case), puis interpolées : bien plus rapide.
	var Q := 4
	var hw := tw * Q + 1
	var hh := th * Q + 1
	var hauteurs := PackedFloat32Array()
	hauteurs.resize(hw * hh)
	for jj in hh:
		for ii in hw:
			hauteurs[jj * hw + ii] = _hauteur_case(float(ii) / Q - B, float(jj) / Q - B)
	for j in ht:
		for i in lt:
			var u := (i + 0.5) / lt * tw - B
			var v := (j + 0.5) / ht * th - B
			var wu := u + (_b(u * 0.8, v * 0.8) - 0.5) * 0.7
			var wv := v + (_b(u * 0.8 + 50.0, v * 0.8) - 0.5) * 0.7
			var t := _sol_de(floori(wu), floori(wv))
			var col := _teinte(t)
			var nuance := 0.88 + 0.16 * _b(u * 1.4, v * 1.4) + 0.06 * (_b(u * 6.0, v * 6.0) - 0.5)
			if _est_rue(t):
				nuance = 0.95 + 0.08 * (_b(u * 3.0, v * 3.0) - 0.5)
				var nom_sol := str(t.get("nom", "")).to_lower()
				if nom_sol.contains("place") or nom_sol.contains("pav"):
					# Des dalles : joints plus foncés, rangées décalées, nuance par dalle.
					var pu := u * 4.0
					var pv := v * 4.0
					if posmod(floori(pv), 2) == 1:
						pu += 0.5
					var fu := pu - floorf(pu)
					var fv := pv - floorf(pv)
					var joint := minf(minf(fu, 1.0 - fu), minf(fv, 1.0 - fv))
					nuance *= 0.84 + 0.3 * _b(floorf(pu) * 7.3, floorf(pv) * 3.1)
					if joint < 0.09:
						nuance *= 0.62
					elif joint < 0.16:
						nuance *= 0.9
			col = col * nuance
			var hu := clampf((u + B) * Q, 0.0, hw - 1.001)
			var hv := clampf((v + B) * Q, 0.0, hh - 1.001)
			var hi := int(hu)
			var hj := int(hv)
			var h := lerpf(lerpf(hauteurs[hj * hw + hi], hauteurs[hj * hw + hi + 1], hu - hi), lerpf(hauteurs[(hj + 1) * hw + hi], hauteurs[(hj + 1) * hw + hi + 1], hu - hi), hv - hj)
			if h > 0.5:
				col = col.lerp(col * 0.82, clampf(h / (6.0 * case_m), 0.0, 1.0))
			image.set_pixel(i, j, Color(col.r, col.g, col.b))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)

	# Le maillage : une grille fine qui suit le relief.
	var R := 2
	var nx := tw * R
	var nz := th * R
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz + 1:
		for i in nx + 1:
			var u := float(i) / R - B
			var v := float(j) / R - B
			st.set_uv(Vector2(float(i) / nx, float(j) / nz))
			st.add_vertex(Vector3((u - largeur / 2.0) * case_m, _hauteur_case(u, v), (v - hauteur / 2.0) * case_m))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + nx + 1)
			st.add_index(a + 1); st.add_index(a + nx + 2); st.add_index(a + nx + 1)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.roughness = 0.95
	mi.material_override = mat
	sol.add_child(mi)
	var corps := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	forme.shape = mesh.create_trimesh_shape()
	corps.add_child(forme)
	sol.add_child(corps)

	# L'eau : une surface plate dans les creux.
	for y in hauteur:
		for x in largeur:
			if _plat[y * largeur + x] >= 0.0:
				continue
			var eau := MeshInstance3D.new()
			var plan := PlaneMesh.new()
			plan.size = Vector2(case_m * 1.02, case_m * 1.02)
			eau.mesh = plan
			eau.position = Vector3((x + 0.5 - largeur / 2.0) * case_m, -0.06 * case_m, (y + 0.5 - hauteur / 2.0) * case_m)
			var m := StandardMaterial3D.new()
			m.albedo_color = _teinte(_sol_de(x, y))
			m.roughness = 0.15
			m.metallic_specular = 0.8
			eau.material_override = m
			eau.name = "Eau"
			sol.add_child(eau)


# ---------------------------------------------------------------- Les modèles

static func _angle(d: Vector3) -> float:
	return rad_to_deg(atan2(d.x, d.z))


static func _axe_devant(devant: String) -> Vector3:
	match devant:
		"-Z": return Vector3(0, 0, -1)
		"+X": return Vector3(1, 0, 0)
		"-X": return Vector3(-1, 0, 0)
		_: return Vector3(0, 0, 1)


static func _direction(face: String) -> Vector3:
	match face:
		"N": return Vector3(0, 0, -1)
		"E": return Vector3(1, 0, 0)
		"O": return Vector3(-1, 0, 0)
		_: return Vector3(0, 0, 1)


## La boîte qui entoure tout ce qui s'affiche sous `n`, dans l'espace de `repere`.
static func bornes(n: Node3D, repere: Node3D) -> AABB:
	var inverse := repere.global_transform.affine_inverse()
	var res := AABB()
	var premier := true
	var pile: Array[Node] = [n]
	while not pile.is_empty():
		var e: Node = pile.pop_back()
		if e is VisualInstance3D and not (e is Light3D) and not (e is GPUParticles3D) and not (e is CPUParticles3D):
			var a: AABB = inverse * (e as VisualInstance3D).global_transform * (e as VisualInstance3D).get_aabb()
			res = a if premier else res.merge(a)
			premier = false
		pile.append_array(e.get_children())
	if premier:
		res = AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	return res


static func _visuel(m: Dictionary, parent: Node3D) -> Node3D:
	var chemin := str(m.get("ressource", ""))
	if not chemin.begins_with("res://"):
		chemin = "res://" + chemin
	var scene = load(chemin) if ResourceLoader.exists(chemin) else null
	var v: Node3D
	if scene is PackedScene:
		v = (scene as PackedScene).instantiate() as Node3D
	if v == null:
		push_error("Navigx : modèle introuvable : " + chemin)
		var cube := MeshInstance3D.new()
		cube.mesh = BoxMesh.new()
		v = cube
	v.name = "Visuel"
	parent.add_child(v)
	return v


static func _placer_objet(m: Dictionary, o: Dictionary) -> void:
	var l := maxi(1, int(o.get("l", 1)))
	var h := maxi(1, int(o.get("h", 1)))
	var r := Node3D.new()
	r.name = "%s_%d_%d" % [o.modele, int(o.x), int(o.y)]
	racine.add_child(r)
	var v := _visuel(m, r)
	# Tourner pour que le devant du modèle regarde du bon côté (en gardant sa rotation d'origine).
	var lacet := deg_to_rad(_angle(_direction(str(o.get("face", "S")))) - _angle(_axe_devant(str(m.get("devant", "+Z")))))
	v.transform.basis = Basis(Vector3.UP, lacet) * v.transform.basis
	# Mettre à l'échelle pour remplir la place prévue (ou à la hauteur demandée).
	var b := bornes(v, r)
	var remplissage := float(o.get("remplissage", 0.9))
	var echelle := minf(l * case_m * remplissage / maxf(0.01, b.size.x), h * case_m * remplissage / maxf(0.01, b.size.z))
	if float(m.get("hauteur_m", 0)) > 0.0:
		echelle = minf(echelle, float(m.hauteur_m) / maxf(0.01, b.size.y))
	v.transform.basis = v.transform.basis.scaled(Vector3.ONE * echelle)
	v.position *= echelle
	# Centrer sur la place et poser sur le sol.
	b = bornes(v, r)
	v.position -= Vector3(b.get_center().x, b.position.y, b.get_center().z)
	r.position = position(int(o.x) + (l - 1) / 2.0, int(o.y) + (h - 1) / 2.0)
	if m.get("collider", true):
		_boite(r, Vector3(b.size.x, b.size.y, b.size.z), Vector3(0, b.size.y / 2.0, 0))
	for y in range(int(o.y), int(o.y) + h):
		for x in range(int(o.x), int(o.x) + l):
			if x >= 0 and y >= 0 and x < largeur and y < hauteur:
				_occupe[y * largeur + x] = 1


static func _boite(parent: Node3D, taille: Vector3, centre: Vector3) -> void:
	var corps := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = taille
	forme.shape = boite
	forme.position = centre
	corps.add_child(forme)
	parent.add_child(corps)


static func _placer_ligne(m: Dictionary, ligne: Dictionary) -> void:
	var cases := _cases_ligne(ligne)
	var debut := position(int(ligne.x1), int(ligne.y1))
	var fin := position(int(ligne.x2), int(ligne.y2))
	var dir := fin - debut
	dir.y = 0
	if dir.length_squared() < 0.0001:
		dir = Vector3.RIGHT
	dir = dir.normalized()
	var longueur_totale := cases.size() * case_m
	var depart := debut - dir * (case_m / 2.0)
	var r := Node3D.new()
	r.name = "Ligne_" + str(ligne.modele)
	racine.add_child(r)
	# Mesurer un morceau : son côté le plus long suit la ligne.
	var essai := _visuel(m, r)
	var b := bornes(essai, r)
	var axe_long_x := b.size.x >= b.size.z
	var longueur_morceau := maxf(0.1, b.size.x if axe_long_x else b.size.z)
	var epaisseur := maxf(0.3, b.size.z if axe_long_x else b.size.x)
	var haut := b.size.y
	essai.free()
	var nombre := maxi(1, roundi(longueur_totale / longueur_morceau))
	var etirement := longueur_totale / (nombre * longueur_morceau)
	var lacet := deg_to_rad(_angle(dir) - (90.0 if axe_long_x else 0.0))
	for i in nombre:
		var morceau := Node3D.new()
		morceau.name = "Morceau_%d" % i
		r.add_child(morceau)
		var v := _visuel(m, morceau)
		var bm := bornes(v, morceau)
		v.position -= Vector3(bm.get_center().x, bm.position.y, bm.get_center().z)
		# On étire le parent dans l'axe du morceau, puis on le tourne.
		var etire := Vector3(etirement, 1, 1) if axe_long_x else Vector3(1, 1, etirement)
		morceau.transform = Transform3D(Basis(Vector3.UP, lacet) * Basis.from_scale(etire), depart + dir * (longueur_morceau * etirement * (i + 0.5)))
	if m.get("collider", true):
		var mur := Node3D.new()
		r.add_child(mur)
		mur.position = depart + dir * (longueur_totale / 2.0)
		mur.basis = Basis(Vector3.UP, deg_to_rad(_angle(dir)))
		_boite(mur, Vector3(epaisseur, haut, longueur_totale), Vector3(0, haut / 2.0, 0))
	for cse in cases:
		if cse.x >= 0 and cse.y >= 0 and cse.x < largeur and cse.y < hauteur:
			_occupe[cse.y * largeur + cse.x] = 1


# ---------------------------------------------------------------- Le décor semé tout seul

static func _dans_zone(c: Dictionary, zone: String, x: int, y: int) -> bool:
	if zone == "":
		return true
	for z in c.get("zones", []):
		if z.get("nom", "") == zone:
			return x >= int(z.x) and y >= int(z.y) and x < int(z.x) + int(z.get("l", 1)) and y < int(z.y) + int(z.get("h", 1))
	return false


static func _semer(m: Dictionary, p: Vector3, echelle: float, lacet_deg: float, collider: bool, vent: bool, parent: Node3D) -> Node3D:
	var r := Node3D.new()
	r.name = str(m.get("id", "decor"))
	parent.add_child(r)
	var v := _visuel(m, r)
	var b := bornes(v, r)
	var taille := echelle
	if float(m.get("hauteur_m", 0)) > 0.0:
		taille *= float(m.hauteur_m) / maxf(0.01, b.size.y)
	v.transform.basis = v.transform.basis.scaled(Vector3.ONE * taille)
	v.position *= taille
	b = bornes(v, r)
	v.position -= Vector3(b.get_center().x, b.position.y + 0.03 * b.size.y, b.get_center().z)
	r.position = p
	r.rotation = Vector3(deg_to_rad(_alea(-3, 3)), deg_to_rad(lacet_deg), deg_to_rad(_alea(-3, 3)))
	if collider:
		# Pour un arbre : seulement le tronc (le bas, étroit) bloque.
		var petit := minf(b.size.x, b.size.z)
		var etroit := petit * (0.3 if b.size.y > 2.5 * petit else 0.8)
		_boite(r, Vector3(etroit, b.size.y, etroit), Vector3(0, b.size.y / 2.0, 0))
	if vent:
		plantes.append(v)
	return r


static func _habiller(c: Dictionary, modeles: Dictionary) -> void:
	var parent := Node3D.new()
	parent.name = "Decor"
	racine.add_child(parent)
	var total := 0
	var MAX := 2500

	# Le long d'un sol : lampadaires, bancs… tournés vers lui, sur les cases libres qui le touchent.
	for d in c.get("le_long", []):
		if not modeles.has(d.get("modele", "")):
			continue
		var m: Dictionary = modeles[d.modele]
		var sym := str(d.get("sol", ""))
		var n := 0
		for y in hauteur:
			for x in largeur:
				if not case_libre(x, y) or _sol_de(x, y).get("symbole", "") == sym:
					continue
				var face := ""
				if y > 0 and _sol_de(x, y - 1).get("symbole", "") == sym: face = "N"
				elif y < hauteur - 1 and _sol_de(x, y + 1).get("symbole", "") == sym: face = "S"
				elif x > 0 and _sol_de(x - 1, y).get("symbole", "") == sym: face = "O"
				elif x < largeur - 1 and _sol_de(x + 1, y).get("symbole", "") == sym: face = "E"
				if face == "":
					continue
				n += 1
				if (n - 1) % maxi(1, int(d.get("tous_les", 3))) != 0:
					continue
				var dir := _direction(face)
				var p := position(x, y) + dir * (case_m * 0.38)
				var lacet := _angle(dir) - _angle(_axe_devant(str(m.get("devant", "+Z"))))
				var g := _semer(m, p, 1.0, lacet, true, false, parent)
				g.rotation = Vector3(0, deg_to_rad(lacet), 0)
				_occupe[y * largeur + x] = 1
				total += 1
				if total > MAX: return

	# Autour des objets : barils, caisses, pots de fleurs près des maisons.
	for d in c.get("autour", []):
		if not modeles.has(d.get("modele", "")):
			continue
		var m: Dictionary = modeles[d.modele]
		for o in c.get("objets", []):
			if o.get("modele", "") != d.get("pres_de", ""):
				continue
			var l := maxi(1, int(o.get("l", 1)))
			var h := maxi(1, int(o.get("h", 1)))
			var poses := 0
			for essai in 30:
				if poses >= int(d.get("nombre", 2)):
					break
				var x := int(o.x) - 1 + _hasard.randi_range(0, l + 1)
				var y := int(o.y) - 1 + _hasard.randi_range(0, h + 1)
				if not case_libre(x, y) or _est_rue(_sol_de(x, y)):
					continue
				var centre := position(int(o.x) + (l - 1) / 2.0, int(o.y) + (h - 1) / 2.0)
				var p := position(x, y)
				var vers := centre - p
				vers.y = 0
				p += vers.normalized() * case_m * 0.3 + Vector3(_alea(-0.2, 0.2), 0, _alea(-0.2, 0.2)) * case_m
				p.y = hauteur_sol(p.x, p.z)
				_semer(m, p, _alea(0.85, 1.15), _alea(0, 360), true, false, parent)
				_occupe[y * largeur + x] = 1
				poses += 1
				total += 1
				if total > MAX: return

	# Le décor semé : sur un type de sol, dans une zone, ou dans la bordure autour du terrain.
	for d in c.get("decor", []):
		if not modeles.has(d.get("modele", "")):
			continue
		var m: Dictionary = modeles[d.modele]
		var ech: Array = d.get("echelle", [0.8, 1.25])
		var emin := float(ech[0]) if ech.size() == 2 else 0.8
		var emax := float(ech[1]) if ech.size() == 2 else 1.25
		var sur := str(d.get("sur", "partout"))
		var seulement_bordure := sur == "bordure"
		var densite := float(d.get("densite", 0.3))
		var avec_collider: bool = d.get("collider", false)
		for y in range(-bordure if seulement_bordure else 0, hauteur + bordure if seulement_bordure else hauteur):
			for x in range(-bordure if seulement_bordure else 0, largeur + bordure if seulement_bordure else largeur):
				var dedans := x >= 0 and y >= 0 and x < largeur and y < hauteur
				if seulement_bordure == dedans:
					continue
				if dedans:
					if _occupe[y * largeur + x] != 0 or _est_rue(_sol_de(x, y)):
						continue
					if sur != "partout" and _sol_de(x, y).get("symbole", "") != sur:
						continue
					if not _dans_zone(c, str(d.get("zone", "")), x, y):
						continue
				# densite = nombre moyen par case (0,3 = une case sur trois).
				var nombre := floori(densite) + (1 if _alea() < densite - floorf(densite) else 0)
				for i in nombre:
					var p := position(x + _alea(-0.42, 0.42), y + _alea(-0.42, 0.42))
					p.y = hauteur_sol(p.x, p.z)
					_semer(m, p, _alea(emin, emax), _alea(0, 360), avec_collider and dedans, d.get("vent", false), parent)
					total += 1
					if total > MAX: return
				if avec_collider and dedans and nombre > 0:
					_occupe[y * largeur + x] = 1


# ---------------------------------------------------------------- Les éléments vivants

static var _texture_particule: Texture2D
static var _texture_papillon: Texture2D
static var _texture_feuille: Texture2D

## Une petite feuille en amande, aux bords nets.
static func _materiau_feuille() -> StandardMaterial3D:
	if _texture_feuille == null:
		var n := 32
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var u := (x - n / 2.0 + 0.5) / (n / 2.0)
				var v := (y - n / 2.0 + 0.5) / (n / 2.0)
				var d := Vector2(u / 0.45, v / 0.9).length()
				var a := clampf((1.0 - d) * 6.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a) if absf(u) > 0.05 else Color(0.8, 0.8, 0.8, a))
		_texture_feuille = ImageTexture.create_from_image(img)
	var m := _materiau_papillon()
	m.albedo_texture = _texture_feuille
	return m

## Un petit papillon vu de face : deux paires d'ailes rondes aux bords nets (pas une tache floue).
static func _materiau_papillon() -> StandardMaterial3D:
	if _texture_papillon == null:
		var n := 32
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var u := absf(x - n / 2.0 + 0.5) / (n / 2.0)
				var v := (y - n / 2.0 + 0.5) / (n / 2.0)
				var haut := Vector2((u - 0.48) / 0.42, (v + 0.3) / 0.5).length()
				var bas := Vector2((u - 0.38) / 0.3, (v - 0.4) / 0.38).length()
				var d := minf(haut, bas)
				var a := clampf((1.0 - d) * 6.0, 0.0, 1.0)
				if u < 0.07 and absf(v) < 0.6:
					a = 1.0
				var c := Color(1, 1, 1) if u > 0.07 else Color(0.25, 0.2, 0.2)
				img.set_pixel(x, y, Color(c, a))
		_texture_papillon = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _texture_papillon
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _materiau_particule() -> StandardMaterial3D:
	if _texture_particule == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x - n / 2.0 + 0.5, y - n / 2.0 + 0.5).length() / (n / 2.0)
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_texture_particule = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _texture_particule
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	return m


static func _particules(nom: String, parent: Node3D, p: Vector3) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.name = nom
	var quad := QuadMesh.new()
	quad.material = _materiau_particule()
	ps.mesh = quad
	ps.local_coords = false
	parent.add_child(ps)
	ps.preprocess = 8.0
	ps.position = p
	return ps


static func _animer(c: Dictionary) -> void:
	var v: Dictionary = c.get("vivant", {})
	var parent := Node3D.new()
	parent.name = "Vivant"
	racine.add_child(parent)
	var etendue := Vector3(largeur * case_m, 1, hauteur * case_m)

	# Fumée des cheminées : au-dessus de chaque objet de ces modèles.
	var fumee: Array = v.get("fumee", [])
	if not fumee.is_empty():
		for enfant in racine.get_children():
			var avec := false
			for id in fumee:
				if str(enfant.name).begins_with(str(id) + "_"):
					avec = true
			if not avec:
				continue
			var b := bornes(enfant, racine)
			var ps := _particules("Fumee", parent, Vector3(b.get_center().x + b.size.x * 0.18, b.end.y, b.get_center().z))
			# Une fumée légère et grise, pas de gros nuages blancs qui cachent le jeu.
			ps.amount = 12
			ps.lifetime = 4.0
			ps.direction = Vector3(0.4, 1, 0.1)
			ps.spread = 10.0
			ps.initial_velocity_min = 0.5
			ps.initial_velocity_max = 0.8
			ps.gravity = Vector3.ZERO
			ps.scale_amount_min = 0.5
			ps.scale_amount_max = 0.9
			var courbe := Curve.new()
			courbe.add_point(Vector2(0, 0.4))
			courbe.add_point(Vector2(1, 1.5))
			ps.scale_amount_curve = courbe
			var gris := Color(0.72, 0.7, 0.72)
			var g := Gradient.new()
			g.set_color(0, Color(gris, 0.0))
			g.set_color(1, Color(gris, 0.0))
			g.add_point(0.2, Color(gris, 0.3))
			ps.color_ramp = g

	# Feuilles qui tombent doucement sur tout le terrain.
	if v.get("feuilles", false):
		var ps := _particules("Feuilles", parent, Vector3(0, 9, 0))
		ps.lifetime = 9.0
		ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		ps.emission_box_extents = etendue / 2.0
		ps.gravity = Vector3(0, -0.9, 0)
		ps.initial_velocity_min = 0.0
		ps.initial_velocity_max = 0.3
		(ps.mesh as QuadMesh).material = _materiau_feuille()
		ps.amount = clampi(largeur * hauteur / 3, 20, 80)
		ps.scale_amount_min = 0.12
		ps.scale_amount_max = 0.2
		ps.angular_velocity_min = -90
		ps.angular_velocity_max = 90
		ps.color_initial_ramp = _degrade(Color(0.85, 0.55, 0.2), Color(0.6, 0.75, 0.25))
		ps.direction = Vector3(0.3, -1, 0.1)
		ps.spread = 35.0
		ps.tangential_accel_min = -0.4
		ps.tangential_accel_max = 0.4

	# Lucioles (la nuit) ou papillons (le jour) : petits points qui flottent près du sol.
	if v.get("lucioles", false) or v.get("papillons", false):
		var luc: bool = v.get("lucioles", false)
		var ps := _particules("Lucioles" if luc else "Papillons", parent, Vector3(0, 1.2 if luc else 0.5, 0))
		# Peu nombreux (environ 1 pour 10 cases), petits : un détail de vie, pas un écran de neige.
		ps.amount = clampi(largeur * hauteur / 20, 6, 16) if not luc else clampi(largeur * hauteur / 4, 20, 60)
		ps.lifetime = 6.0
		ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		ps.emission_box_extents = Vector3(etendue.x / 2.0, 0.8 if luc else 0.3, etendue.z / 2.0)
		ps.gravity = Vector3.ZERO
		ps.initial_velocity_min = 0.1
		ps.initial_velocity_max = 0.3
		ps.scale_amount_min = 0.12 if luc else 0.06
		ps.scale_amount_max = 0.22 if luc else 0.09
		ps.direction = Vector3(0, 0.2, 0)
		ps.spread = 180.0
		ps.tangential_accel_min = -1.0
		ps.tangential_accel_max = 1.0
		ps.radial_accel_min = -0.3
		ps.radial_accel_max = 0.3
		if luc:
			ps.color_initial_ramp = _degrade(Color(1, 0.95, 0.5), Color(0.8, 1, 0.4))
		else:
			(ps.mesh as QuadMesh).material = _materiau_papillon()
			# Les couleurs vives de la palette du style (pas de blanc).
			var vives: Array[Color] = []
			var st = racine.get_tree().root.get_node_or_null("NavigxStyle") if racine.is_inside_tree() else null
			var pal: Array = st.palette if st != null else []
			for coul: Color in pal:
				if coul.s > 0.3 and coul.v > 0.45:
					vives.append(coul)
			if vives.size() < 2:
				vives = [Color(0.95, 0.6, 0.25), Color(0.95, 0.85, 0.3)]
			ps.color_initial_ramp = _degrade(vives[0], vives[vives.size() - 1])

	# Le vent : les plantes et les arbres se balancent un peu.
	if not plantes.is_empty():
		var vent := NavigxVent.new()
		vent.name = "Vent"
		racine.add_child(vent)
		vent.suivre(plantes)


static func _degrade(a: Color, b: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	return g
