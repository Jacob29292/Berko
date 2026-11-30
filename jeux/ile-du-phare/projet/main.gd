# L'île du phare : la nuit, le gardien doit retrouver 3 éclats de lentille cachés dans des coffres
# (gardés par des crabes géants) pour rallumer le phare.
# L'île est bâtie par le code (relief, plage, végétation) ; les modèles viennent de res://modeles.
extends Node3D

const TAILLE := 140.0          # côté du terrain (m)
const RESOLUTION := 140        # cases par côté
const CENTRE := Vector3(0, 0, -10)
const COLLINE := Vector3(12, 0, -28)  # là où est le phare
const DEPART := Vector3(1, 0, 13)     # là où le gardien se réveille

var rng := RandomNumberGenerator.new()
var joueur: Node3D
var phare: Node3D
var faisceau: Node3D
var eclats := 0
var allume := false
var _modeles: Array[String] = []
var _porte_phare := Vector3.ZERO


# ---------- Relief de l'île ----------

func _bruit(x: float, z: float) -> float:
	return sin(x * 0.11) * cos(z * 0.09) * 0.8 + sin(x * 0.27 + 1.3) * sin(z * 0.23) * 0.35


## Distance au centre de l'île : 0 au milieu, 1 au bord de l'eau environ.
func _rayon(x: float, z: float) -> float:
	return Vector2(x - CENTRE.x, z - CENTRE.z).length() / (38.0 + _bruit(x, z) * 3.0)


## 1 sur la plage de sable, 0 dans l'herbe.
func plage(x: float, z: float) -> float:
	var d := Vector2(x - COLLINE.x, z - COLLINE.z).length()
	return smoothstep(0.5, 0.64, _rayon(x, z)) * smoothstep(10.0, 16.0, d)


## 1 sur le sentier de terre battue (de la plage à la porte du phare), 0 ailleurs.
func sentier(x: float, z: float) -> float:
	var a := Vector2(DEPART.x, DEPART.z)
	var b := Vector2(COLLINE.x, COLLINE.z + 4.7)
	var p := Vector2(x, z)
	var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
	var courbe := sin(t * PI) * 3.0   # le sentier fait une courbe douce
	var milieu := a.lerp(b, t) + Vector2(-(b - a).y, (b - a).x).normalized() * courbe
	return 1.0 - smoothstep(0.7, 1.6, p.distance_to(milieu))


func hauteur(x: float, z: float) -> float:
	var bruit := _bruit(x, z)
	var r := _rayon(x, z)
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
			st.set_color(Color(plage(x, z), sentier(x, z), 0.0))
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
	m.set_shader_parameter("utiliser_couleur", true)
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
	# Le bas du modèle touche le sol (beaucoup de modèles ont leur point d'origine au milieu : sinon ils sont à moitié enterrés).
	var bas := boite(n).position.y * n.scale.y
	n.global_position = Vector3(ou.x, hauteur(ou.x, ou.z) - bas, ou.z)
	n.rotation.y = rot_y
	if collision:
		var aabb := boite(n)
		var corps := StaticBody3D.new()
		var f := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		# corps annule l'échelle du modèle : ici on compte en vrais mètres.
		cyl.radius = maxf(0.2, minf(aabb.size.x, aabb.size.z) * n.scale.x * 0.35)
		cyl.height = aabb.size.y * n.scale.y
		f.shape = cyl
		f.position.y = (aabb.position.y + aabb.size.y / 2.0) * n.scale.y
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
		var b := _relatif(n, m) * m.mesh.get_aabb()
		total = b if premier else total.merge(b)
		premier = false
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		total = (n as MeshInstance3D).mesh.get_aabb() if premier else total
	return total


## La position de m par rapport à n (marche aussi avant que n soit dans la scène).
func _relatif(n: Node3D, m: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var x: Node = m
	while x != null and x != n:
		if x is Node3D:
			t = (x as Node3D).transform * t
		x = x.get_parent()
	return t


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
	# Le sentier de la plage au phare est peint dans le sol (voir sentier()).
	# Palmiers autour de la plage.
	for k in 26:
		var a := rng.randf() * TAU
		var r := rng.randf_range(20, 31)
		var p := CENTRE + Vector3(cos(a), 0, sin(a)) * r
		if p.distance_to(COLLINE) < 12 or p.distance_to(DEPART) < 10 or sentier(p.x, p.z) > 0.0:
			continue
		poser(["palmier"], p, rng.randf_range(5.5, 8.0), rng.randf() * TAU, forme_palmier)
	# Rochers au bord de l'eau et sur la colline, plantes à l'intérieur.
	var rochers := ["rock_medium_1", "rock_medium_2", "rock_medium_3"]
	for k in 40:
		var a := rng.randf() * TAU
		var r := rng.randf_range(27, 37) if k < 28 else rng.randf_range(4, 10)
		var base := CENTRE if k < 28 else COLLINE
		var p := base + Vector3(cos(a), 0, sin(a)) * r
		if p.distance_to(_porte_phare) < 4 or p.distance_to(DEPART) < 6 or sentier(p.x, p.z) > 0.0:
			continue
		poser([rochers[k % 3]], p, rng.randf_range(0.8, 2.6), rng.randf() * TAU, forme_rocher)
	# Chaque plante a sa taille (en m) : les fleurs restent petites.
	var plantes := [["fern_1", 0.6, 1.0], ["bush_common", 0.8, 1.3], ["plant_1", 0.5, 0.8], ["plant_7", 0.5, 0.8],
		["grass_common_tall", 0.4, 0.7], ["flower_3_group", 0.25, 0.4]]
	for k in 110:
		var p := CENTRE + Vector3(rng.randf_range(-26, 26), 0, rng.randf_range(-30, 22))
		if plage(p.x, p.z) > 0.3 or sentier(p.x, p.z) > 0.0 or p.distance_to(_porte_phare) < 3 or p.distance_to(DEPART) < 3:
			continue
		var pl: Array = plantes[k % plantes.size()]
		poser([pl[0]], p, rng.randf_range(pl[1], pl[2]), rng.randf() * TAU, Callable(), false)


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

const HAUT_LAMPE := 12.3   # hauteur de la lampe dans le phare (m)

const SHADER_FAISCEAU := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 couleur : source_color = vec4(1.0, 0.9, 0.65, 1.0);
uniform float force = 0.0;
uniform float longueur = 60.0;
varying float loin;
void vertex() {
	loin = VERTEX.y / longueur + 0.5;   // 0 à la lampe, 1 au bout du faisceau
}
void fragment() {
	float bord = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.5);   // doux sur les côtés
	// clamp : au bout du faisceau, loin dépasse 1 d'un poil ; pow(négatif) = NaN, et le flou lumineux (glow)
	// étalait ces NaN en grosses taches blanches avec un bord en pointillés (la « lune cassée »).
	float fondu = pow(clamp(1.0 - loin, 0.0, 1.0), 1.6) * smoothstep(0.0, 0.04, loin);
	ALBEDO = couleur.rgb * force * bord * fondu;
}
"""


## Le milieu des sommets de `n` dont la hauteur est entre `de` et `a` (fractions de sa boîte), dans le repère de `n`.
func _centre_tranche(n: Node3D, b: AABB, de: float, a: float) -> Vector3:
	var y0 := b.position.y + b.size.y * de
	var y1 := b.position.y + b.size.y * a
	var somme := Vector3.ZERO
	var nb := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var t := _relatif(n, m)
		for k in m.mesh.get_surface_count():
			for v in m.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = t * v
				if p.y >= y0 and p.y <= y1:
					somme += p
					nb += 1
	if nb == 0:
		return Vector3(b.get_center().x, (y0 + y1) / 2.0, b.get_center().z)
	var c := somme / nb
	return Vector3(c.x, (y0 + y1) / 2.0, c.z)


func _faisceau() -> void:
	faisceau = Node3D.new()
	# La lampe est dans la cage vitrée du phare : entre 66 % et 76 % de sa hauteur sur le modèle Meshy
	# (mesuré : la cage est la partie étroite entre le parapet de pierre et le toit vert ; à 82 % on est dans le toit).
	# On prend le milieu des sommets de cette tranche : le phare est un peu tordu, son haut n'est pas au-dessus du pied.
	var b := boite(phare)
	if b.size.y > 0.01:
		faisceau.position = phare.global_transform * _centre_tranche(phare, b, 0.66, 0.76)
	else:
		faisceau.position = phare.global_position + Vector3(0, HAUT_LAMPE, 0)
	add_child(faisceau)
	var spot := SpotLight3D.new()
	spot.name = "Spot"
	spot.light_color = Color(1, 0.88, 0.6); spot.light_energy = 0.0; spot.spot_range = 90; spot.spot_angle = 9
	spot.rotation.x = -0.12
	faisceau.add_child(spot)
	# Deux faisceaux dos à dos, larges au loin, transparents et doux sur les bords.
	var sh := Shader.new()
	sh.code = SHADER_FAISCEAU
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("longueur", 60.0)
	for k in 2:
		var bras := Node3D.new()
		bras.rotation.y = k * PI
		faisceau.add_child(bras)
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 6.0; cm.bottom_radius = 0.45; cm.height = 60; cm.cap_top = false; cm.cap_bottom = false
		cone.mesh = cm
		cone.rotation.x = -PI / 2 - 0.12
		cone.position = Vector3(0, -sin(0.12) * 30.0, -cos(0.12) * 30.0)
		cone.material_override = m
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bras.add_child(cone)
	# La lampe elle-même : une boule qui brille dans la lanterne du phare.
	var lampe := MeshInstance3D.new()
	lampe.name = "Lampe"
	var sm := SphereMesh.new(); sm.radius = 0.7; sm.height = 1.4
	lampe.mesh = sm
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.25, 0.22, 0.18)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.85, 0.55)
	lm.emission_energy_multiplier = 0.0
	lampe.material_override = lm
	lampe.set_meta("navigx_garder", true)
	faisceau.add_child(lampe)
	var coeur := OmniLight3D.new()
	coeur.name = "Coeur"
	coeur.light_color = Color(1, 0.85, 0.5); coeur.light_energy = 0.0; coeur.omni_range = 14
	faisceau.add_child(coeur)
	set_meta("faisceau_mat", m)


func pres_du_phare(p: Vector3) -> bool:
	return Vector2(p.x - _porte_phare.x, p.z - _porte_phare.z).length() < 3.0


func allumer_phare() -> void:
	if allume or eclats < 3:
		return
	allume = true
	NavigxPunch.secouer(0.5)
	NavigxPunch.flash(Color(1, 0.9, 0.6), 0.5)
	var spot := faisceau.get_node("Spot") as SpotLight3D
	var coeur := faisceau.get_node("Coeur") as OmniLight3D
	var lampe := faisceau.get_node("Lampe") as MeshInstance3D
	var t := create_tween().set_parallel()
	t.tween_property(spot, "light_energy", 8.0, 2.0)
	t.tween_property(coeur, "light_energy", 6.0, 2.0)
	var mat: ShaderMaterial = get_meta("faisceau_mat")
	t.tween_method(func(v: float): mat.set_shader_parameter("force", v), 0.0, 0.5, 2.0)
	t.tween_property(lampe.material_override, "emission_energy_multiplier", 8.0, 1.5)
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
	joueur.global_position = Vector3(DEPART.x, hauteur(DEPART.x, DEPART.z) + 1.0, DEPART.z)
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
	var ou := DEPART
	var vers := COLLINE
	var decale := 0.0   # la caméra regarde un peu à côté pour que le gardien ne cache pas le sujet
	match n:
		2:
			ou = COFFRES[0] + Vector3(3, 0, 3.5)
			vers = COFFRES[0]
			decale = 0.4
		3:
			ou = Vector3(-4, 0, 8)
			vers = COLLINE
			eclats = 3
	joueur.global_position = Vector3(ou.x, hauteur(ou.x, ou.z) + 0.2, ou.z)
	var d := vers - ou
	joueur.camera.lacet = atan2(-d.x, -d.z) + decale
	joueur.camera.tangage = deg_to_rad(-6.0)
	joueur.modele.rotation.y = atan2(d.x, d.z)
	# Les crabes ne bougent pas pendant la photo : ceux du coffre posent à côté, les autres restent loin.
	var gardes := 0
	for c in get_tree().get_nodes_in_group("crabes"):
		var cr := c as Node3D
		cr.set_physics_process(false)
		if n == 2 and cr.global_position.distance_to(COFFRES[0]) < 7.0:
			# De chaque côté du coffre, un peu derrière (vu du gardien).
			var vers_j := (ou - COFFRES[0]).normalized()
			var cote := Vector3(-vers_j.z, 0, vers_j.x) * (2.3 if gardes == 0 else -2.3)
			var p := COFFRES[0] + cote - vers_j * 0.6
			cr.global_position = Vector3(p.x, hauteur(p.x, p.z), p.z)
			var vj := ou - p
			cr.rotation.y = atan2(vj.x, vj.z)
			gardes += 1
		elif cr.global_position.distance_to(ou) < 8.0:
			cr.global_position += (cr.global_position - ou).normalized() * 8.0
	if n == 3:
		await get_tree().create_timer(0.5).timeout
		allumer_phare()
