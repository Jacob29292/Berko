# L'île du phare : la nuit, le gardien doit retrouver 3 éclats de lentille cachés dans des coffres
# (gardés par des crabes géants) pour rallumer le phare.
# L'île est bâtie par le code (relief, plage, végétation) ; les modèles viennent de res://modeles.
extends Node3D

const TAILLE := 140.0          # côté du terrain (m)
const RESOLUTION := 140        # cases par côté
const CENTRE := Vector3(0, 0, -10)
const COLLINE := Vector3(12, 0, -28)  # là où est le phare

var rng := RandomNumberGenerator.new()
var joueur: Node3D
var phare: Node3D
var faisceau: Node3D
var eclats := 0
var allume := false
var _modeles: Array[String] = []
var _porte_phare := Vector3.ZERO


# ---------- Relief de l'île ----------

func hauteur(x: float, z: float) -> float:
	var p := Vector2(x - CENTRE.x, z - CENTRE.z)
	var bruit := sin(x * 0.11) * cos(z * 0.09) * 0.8 + sin(x * 0.27 + 1.3) * sin(z * 0.23) * 0.35
	var r := p.length() / (38.0 + bruit * 3.0)
	var ile := 1.0 - smoothstep(0.55, 1.05, r)            # plateau qui descend vers la mer
	var h := ile * (3.3 + bruit * 0.7) - 1.4                # plage douce, fond sous l'eau au large
	var d := Vector2(x - COLLINE.x, z - COLLINE.z).length()
	h += 9.0 * exp(-d * d / 160.0)                           # la colline du phare
	var d2 := Vector2(x + 16, z - 2).length()
	h += 3.0 * exp(-d2 * d2 / 60.0)                          # une petite butte à l'ouest
	return h


func normale(x: float, z: float) -> Vector3:
	var e := 0.5
	return Vector3(hauteur(x - e, z) - hauteur(x + e, z), 2.0 * e, hauteur(x, z - e) - hauteur(x, z + e)).normalized()


func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pas := TAILLE / RESOLUTION
	var debut := -TAILLE / 2.0
	for i in RESOLUTION + 1:
		for j in RESOLUTION + 1:
			var x := debut + i * pas + CENTRE.x
			var z := debut + j * pas + CENTRE.z
			st.set_normal(normale(x, z))
			st.set_uv(Vector2(i, j) / RESOLUTION)
			st.add_vertex(Vector3(x, hauteur(x, z), z))
	for i in RESOLUTION:
		for j in RESOLUTION:
			var a := i * (RESOLUTION + 1) + j
			var b := a + RESOLUTION + 1
			st.add_index(a); st.add_index(b); st.add_index(a + 1)
			st.add_index(a + 1); st.add_index(b); st.add_index(b + 1)
	var mesh := st.commit()
	var sol := MeshInstance3D.new()
	sol.name = "Sol"
	sol.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_terrain.gdshader")
	sol.material_override = m
	add_child(sol)
	var corps := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	forme.shape = mesh.create_trimesh_shape()
	corps.add_child(forme)
	sol.add_child(corps)
	# Des murs invisibles au large : on ne part pas à la nage.
	for k in 24:
		var a := k * TAU / 24.0
		var mur := StaticBody3D.new()
		var f := CollisionShape3D.new()
		var b := BoxShape3D.new(); b.size = Vector3(12, 20, 1)
		f.shape = b; mur.add_child(f)
		mur.position = CENTRE + Vector3(cos(a), 0, sin(a)) * 46.0
		mur.rotation.y = -a + PI / 2
		add_child(mur)


# ---------- Modèles ----------

func _lister(dossier: String) -> void:
	var d := DirAccess.open(dossier)
	if d == null:
		return
	for f in d.get_files():
		if f.get_extension().to_lower() in ["glb", "gltf", "fbx"]:
			_modeles.append(dossier.path_join(f))
	for s in d.get_directories():
		_lister(dossier.path_join(s))


## Le premier modèle dont le chemin contient tous les mots (sans majuscules), ou "".
func trouver(mots: Array) -> String:
	for m in _modeles:
		var l := m.to_lower()
		if mots.all(func(w): return l.contains(str(w).to_lower())):
			return m
	return ""


## Place un modèle (ou une forme simple s'il manque), posé sur le sol, à la hauteur voulue.
func poser(mots: Array, ou: Vector3, hauteur_m: float, rot_y := 0.0, secours: Callable = Callable(), collision := true) -> Node3D:
	var chemin := trouver(mots)
	var n: Node3D
	if chemin != "":
		n = (load(chemin) as PackedScene).instantiate()
	elif secours.is_valid():
		n = secours.call()
	else:
		n = Node3D.new()
	add_child(n)
	mettre_a_la_taille(n, hauteur_m)
	n.global_position = Vector3(ou.x, hauteur(ou.x, ou.z), ou.z)
	n.rotation.y = rot_y
	if collision:
		var aabb := boite(n)
		var corps := StaticBody3D.new()
		var f := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(0.2, minf(aabb.size.x, aabb.size.z) * 0.35)
		cyl.height = aabb.size.y
		f.shape = cyl
		f.position.y = aabb.size.y / 2.0
		corps.add_child(f)
		n.add_child(corps)
		corps.scale = Vector3.ONE / n.scale
	return n


func boite(n: Node3D) -> AABB:
	var total := AABB()
	var premier := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var b := n.global_transform.affine_inverse() * m.global_transform * m.mesh.get_aabb()
		total = b if premier else total.merge(b)
		premier = false
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		total = (n as MeshInstance3D).mesh.get_aabb() if premier else total
	return total


func mettre_a_la_taille(n: Node3D, h: float) -> void:
	var b := boite(n)
	if b.size.y > 0.01:
		n.scale = Vector3.ONE * (h / b.size.y)


# ---------- Formes de secours (si un modèle manque) ----------

func _mat(c: Color, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	return m


func forme_palmier() -> Node3D:
	var n := Node3D.new()
	var t := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.15; c.bottom_radius = 0.28; c.height = 5.0
	t.mesh = c; t.position.y = 2.5; t.rotation.z = 0.15; t.material_override = _mat(Color(0.45, 0.33, 0.22)); n.add_child(t)
	for k in 7:
		var p := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(2.6, 0.06, 0.6)
		var a := k * TAU / 7.0
		p.mesh = b; p.position = Vector3(0.75 + cos(a) * 1.1, 4.9, sin(a) * 1.1); p.rotation = Vector3(0, -a, -0.4)
		p.material_override = _mat(Color(0.25, 0.5, 0.25)); n.add_child(p)
	return n


func forme_phare() -> Node3D:
	var n := Node3D.new()
	var t := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 1.6; c.bottom_radius = 2.4; c.height = 14.0
	t.mesh = c; t.position.y = 7.0; t.material_override = _mat(Color(0.9, 0.87, 0.8)); n.add_child(t)
	for k in 3:
		var r := MeshInstance3D.new(); var rc := CylinderMesh.new(); rc.top_radius = 2.25 - k * 0.27; rc.bottom_radius = 2.32 - k * 0.27; rc.height = 1.4
		r.mesh = rc; r.position.y = 2.5 + k * 4.0; r.material_override = _mat(Color(0.7, 0.2, 0.15)); n.add_child(r)
	var l := MeshInstance3D.new(); var lc := CylinderMesh.new(); lc.top_radius = 1.5; lc.bottom_radius = 1.5; lc.height = 2.0
	l.mesh = lc; l.position.y = 15.0; l.material_override = _mat(Color(0.3, 0.35, 0.4)); n.add_child(l)
	var toit := MeshInstance3D.new(); var tc := CylinderMesh.new(); tc.top_radius = 0.1; tc.bottom_radius = 1.9; tc.height = 1.6
	toit.mesh = tc; toit.position.y = 16.8; toit.material_override = _mat(Color(0.3, 0.55, 0.45)); n.add_child(toit)
	return n


func forme_coffre() -> Node3D:
	var n := Node3D.new()
	var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.0, 0.6, 0.65)
	b.mesh = bm; b.position.y = 0.3; b.material_override = _mat(Color(0.45, 0.28, 0.15)); n.add_child(b)
	var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.33; cm.bottom_radius = 0.33; cm.height = 1.0
	c.mesh = cm; c.position.y = 0.6; c.rotation.z = PI / 2; c.material_override = _mat(Color(0.4, 0.25, 0.13)); n.add_child(c)
	return n


func forme_cabane() -> Node3D:
	var n := Node3D.new()
	var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(4, 2.8, 3.5)
	b.mesh = bm; b.position.y = 1.4; b.material_override = _mat(Color(0.5, 0.38, 0.27)); n.add_child(b)
	var t := MeshInstance3D.new(); var p := PrismMesh.new(); p.size = Vector3(4.6, 1.4, 4.0)
	t.mesh = p; t.position.y = 3.5; t.material_override = _mat(Color(0.55, 0.3, 0.2)); n.add_child(t)
	return n


func forme_rocher() -> Node3D:
	var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.8; s.height = 1.1; s.radial_segments = 7; s.rings = 4
	m.mesh = s; m.material_override = _mat(Color(0.45, 0.44, 0.46))
	return m


# ---------- L'île ----------

func _peupler() -> void:
	# Le phare sur la colline, la cabane à côté.
	phare = poser(["phare"], COLLINE, 15.0, 0.0, forme_phare)
	_porte_phare = COLLINE + Vector3(0, 0, 3.2)
	poser(["cabane"], COLLINE + Vector3(-9, 0, 4), 4.0, 0.6, forme_cabane)
	poser(["bonfire_lit"], COLLINE + Vector3(-5.5, 0, 7.5), 1.0, 0.0, Callable(), false)
	var feu := OmniLight3D.new(); feu.light_color = Color(1, 0.55, 0.25); feu.light_energy = 2.5; feu.omni_range = 9
	feu.position = Vector3(COLLINE.x - 5.5, hauteur(COLLINE.x - 5.5, COLLINE.z + 7.5) + 1.0, COLLINE.z + 7.5); add_child(feu)
	for k in 4:
		poser(["barrel"], COLLINE + Vector3(-11 + k * 0.9, 0, 6.5 + (k % 2) * 0.8), 1.0, rng.randf() * TAU)
	poser(["crate"], COLLINE + Vector3(-6.5, 0, 1.0), 0.9, 0.3)
	# Le chemin de planches de la plage au phare.
	var depart := Vector3(2, 0, 14)
	for k in 16:
		var p := depart.lerp(_porte_phare + Vector3(0, 0, 1.5), k / 15.0)
		poser(["path_straight"], p, 0.15, atan2(_porte_phare.x - depart.x, _porte_phare.z - depart.z), Callable(), false)
	# Palmiers autour de la plage.
	for k in 26:
		var a := rng.randf() * TAU
		var r := rng.randf_range(20, 31)
		var p := CENTRE + Vector3(cos(a), 0, sin(a)) * r
		if p.distance_to(COLLINE) < 12 or p.distance_to(Vector3(0, 0, 18)) < 6:
			continue
		poser(["palmier"], p, rng.randf_range(5.5, 8.0), rng.randf() * TAU, forme_palmier)
	# Rochers au bord de l'eau et sur la colline, plantes à l'intérieur.
	var rochers := ["rock_medium_1", "rock_medium_2", "rock_medium_3"]
	for k in 40:
		var a := rng.randf() * TAU
		var r := rng.randf_range(27, 37) if k < 28 else rng.randf_range(4, 10)
		var base := CENTRE if k < 28 else COLLINE
		var p := base + Vector3(cos(a), 0, sin(a)) * r
		if p.distance_to(_porte_phare) < 4:
			continue
		poser([rochers[k % 3]], p, rng.randf_range(0.8, 2.6), rng.randf() * TAU, forme_rocher)
	var plantes := ["fern_1", "bush_common", "plant_1", "plant_7", "grass_common_tall", "flower_3_group"]
	for k in 90:
		var p := CENTRE + Vector3(rng.randf_range(-26, 26), 0, rng.randf_range(-30, 22))
		if hauteur(p.x, p.z) < 1.4 or p.distance_to(_porte_phare) < 3:
			continue
		poser([plantes[k % plantes.size()]], p, rng.randf_range(0.5, 1.3), rng.randf() * TAU, Callable(), false)


# ---------- Coffres et éclats ----------

const COFFRES := [Vector3(-20, 0, -14), Vector3(22, 0, 4), Vector3(-6, 0, -34)]


func _coffres() -> void:
	for i in COFFRES.size():
		var c := poser(["coffre"], COFFRES[i], 0.9, rng.randf() * TAU, forme_coffre)
		c.set_meta("coffre", true)
		c.add_to_group("coffres")
		var lueur := OmniLight3D.new()
		lueur.light_color = Color(0.4, 0.75, 1.0); lueur.light_energy = 1.2; lueur.omni_range = 3.5
		lueur.position = Vector3(0, 1.0, 0) / c.scale
		c.add_child(lueur)
		# Deux crabes gardent chaque coffre.
		for k in 2:
			var a := rng.randf() * TAU
			_crabe(COFFRES[i] + Vector3(cos(a), 0, sin(a)) * 4.0)
	# Quelques crabes qui errent sur la plage.
	for k in 3:
		var a := rng.randf() * TAU
		_crabe(CENTRE + Vector3(cos(a), 0, sin(a)) * 24.0)


func _crabe(ou: Vector3) -> void:
	var c := preload("res://scripts/crabe.gd").new()
	c.jeu = self
	add_child(c)
	c.global_position = Vector3(ou.x, hauteur(ou.x, ou.z) + 0.5, ou.z)


func ouvrir_coffre(c: Node3D) -> void:
	if not c.has_meta("coffre") or c.get_meta("coffre") == false:
		return
	c.set_meta("coffre", false)
	c.remove_from_group("coffres")
	eclats += 1
	NavigxPunch.impact(c.global_position + Vector3.UP, 0.4, Color(0.5, 0.85, 1.0))
	NavigxPunch.flash(Color(0.6, 0.85, 1.0), 0.25)
	for l in c.find_children("*", "OmniLight3D", true, false):
		var t := create_tween()
		t.tween_property(l, "light_energy", 0.0, 0.8)
	joueur.recevoir_eclat(eclats)
	if eclats < 3:
		NavigxUI.annonce("Éclat de lentille %d / 3" % eclats, "#8fd3ff")
	else:
		NavigxUI.annonce("Les 3 éclats ! Va au phare", "#ffd27a")


# ---------- Le phare ----------

func _faisceau() -> void:
	faisceau = Node3D.new()
	faisceau.position = phare.global_position + Vector3(0, 15.0, 0)
	add_child(faisceau)
	var spot := SpotLight3D.new()
	spot.light_color = Color(1, 0.88, 0.6); spot.light_energy = 0.0; spot.spot_range = 90; spot.spot_angle = 9
	spot.rotation.x = -0.12
	faisceau.add_child(spot)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.6; cm.bottom_radius = 7.0; cm.height = 60
	cone.mesh = cm
	cone.rotation.x = -PI / 2 - 0.12
	cone.position = Vector3(0, -3.5, -30)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 0.9, 0.65, 0.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cone.material_override = m
	cone.name = "Cone"
	faisceau.add_child(cone)
	var coeur := OmniLight3D.new()
	coeur.name = "Coeur"
	coeur.light_color = Color(1, 0.85, 0.5); coeur.light_energy = 0.0; coeur.omni_range = 14
	faisceau.add_child(coeur)


func pres_du_phare(p: Vector3) -> bool:
	return Vector2(p.x - _porte_phare.x, p.z - _porte_phare.z).length() < 3.0


func allumer_phare() -> void:
	if allume or eclats < 3:
		return
	allume = true
	NavigxPunch.secouer(0.5)
	NavigxPunch.flash(Color(1, 0.9, 0.6), 0.5)
	var spot := faisceau.get_child(0) as SpotLight3D
	var cone := faisceau.get_node("Cone") as MeshInstance3D
	var coeur := faisceau.get_node("Coeur") as OmniLight3D
	var t := create_tween().set_parallel()
	t.tween_property(spot, "light_energy", 8.0, 2.0)
	t.tween_property(coeur, "light_energy", 6.0, 2.0)
	t.tween_property(cone.material_override, "albedo_color:a", 0.16, 2.0)
	for c in get_tree().get_nodes_in_group("crabes"):
		c.fuir()
	NavigxUI.annonce("Le phare brille de nouveau !", "#ffd27a")
	await get_tree().create_timer(6.0).timeout
	NavigxUI.ecran_fin("Le phare est rallumé", ["Les bateaux retrouveront leur chemin cette nuit."], func(): get_tree().reload_current_scene())


func _process(delta: float) -> void:
	if allume and faisceau != null:
		faisceau.rotation.y += delta * 0.5


# ---------- Départ ----------

func _ready() -> void:
	rng.seed = 2611
	_lister("res://modeles")
	_lister("res://animations")
	_terrain()
	NavigxOcean.creer(self, 0.0, "nuit")
	_peupler()
	_faisceau()
	joueur = preload("res://scripts/joueur.gd").new()
	joueur.jeu = self
	add_child(joueur)
	var depart := Vector3(1, 0, 13)
	joueur.global_position = Vector3(depart.x, hauteur(depart.x, depart.z) + 1.0, depart.z)
	joueur.rotation.y = 0.0
	_coffres()
	NavigxUI.sur_recommencer(func(): get_tree().reload_current_scene())
	# Aperçus pour les captures de test : -- --ile-vue=1 (plage), 2 (coffre et crabes), 3 (phare rallumé).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ile-vue="):
			_apercu(int(a.substr(10)))
			return
	NavigxUI.ecran_titre("L'île du phare", "Retrouve les 3 éclats de lentille et rallume le phare", func(): pass)


func _apercu(n: int) -> void:
	var ou := Vector3(1, 0, 13)
	var vers := COLLINE
	match n:
		2:
			ou = COFFRES[0] + Vector3(5, 0, 6)
			vers = COFFRES[0]
		3:
			ou = Vector3(-4, 0, 8)
			vers = COLLINE
			eclats = 3
	joueur.global_position = Vector3(ou.x, hauteur(ou.x, ou.z) + 0.2, ou.z)
	var d := vers - ou
	joueur.camera.lacet = atan2(-d.x, -d.z)
	joueur.camera.tangage = deg_to_rad(-6.0)
	joueur.modele.rotation.y = atan2(d.x, d.z)
	if n == 3:
		await get_tree().create_timer(0.5).timeout
		allumer_phare()
