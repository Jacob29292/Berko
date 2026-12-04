# L'île du phare : la nuit, le gardien doit retrouver 3 éclats de lentille cachés dans des coffres
# (gardés par des crabes géants) pour rallumer le phare.
# L'île est bâtie par le code (relief, plage, végétation) ; les modèles viennent de res://modeles.
extends Node3D

# Lus dans le plan de level design (res://plan/plan-ile.json) au démarrage.
var CENTRE := Vector3(0, 0, -10)
var COLLINE := Vector3(14, 0, -26)   # là où est le phare
var DEPART := Vector3(1, 0, 15)      # là où le gardien se réveille
var COFFRES: Array = []

var rng := RandomNumberGenerator.new()
var joueur: Node3D
var phare: Node3D
var faisceau: Node3D
var eclats := 0
var allume := false
var _modeles: Array[String] = []
var _porte_phare := Vector3.ZERO
var _shader_roche: Shader = preload("res://scripts/ile_roche.gdshader")


# ---------- Relief de l'île ----------
# Le relief n'est plus du bruit mathématique : il vient du plan de level design (res://plan/plan-ile.json),
# cuit en grille par outils/cuire_ile.gd dans res://plan/ile.bin (hauteurs + masques sable, sentier, humide, falaise).

var plan: Dictionary = {}
var _niveau_quai := -100.0
var dispo: Dictionary = {}     # res://plan/disposition.json : où va chaque objet (édité à la main)
var _n := 0
var _pas := 0.5
var _origine := Vector2.ZERO
var _h := PackedFloat32Array()
var _m := PackedByteArray()


func _charger_plan() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string("res://plan/plan-ile.json"))
	var f := FileAccess.open("res://plan/ile.bin", FileAccess.READ)
	_n = f.get_32()
	_pas = f.get_float()
	_origine = Vector2(f.get_float(), f.get_float())
	_h = f.get_buffer(_n * _n * 4).to_float32_array()
	_m = f.get_buffer(_n * _n * 4)
	f.close()
	dispo = JSON.parse_string(FileAccess.get_file_as_string("res://plan/disposition.json"))
	CENTRE = _v3(plan["centre"])
	COLLINE = _v3(plan["phare"])
	DEPART = _v3(plan["depart"])
	COFFRES = []
	for c in plan["coffres"]:
		COFFRES.append(_v3(c["ou"]))


func _v3(p: Array) -> Vector3:
	return Vector3(p[0], 0, p[1])


## Valeur bilinéaire de la grille (canal -1 = hauteur, 0..3 = masques).
func _grille(x: float, z: float, canal := -1) -> float:
	var gx := clampf((x - _origine.x) / _pas, 0.0, _n - 1.001)
	var gz := clampf((z - _origine.y) / _pas, 0.0, _n - 1.001)
	var i := int(gx); var j := int(gz)
	var fx := gx - i; var fz := gz - j
	var a: float; var b: float; var c: float; var d: float
	if canal < 0:
		a = _h[j * _n + i]; b = _h[j * _n + i + 1]; c = _h[(j + 1) * _n + i]; d = _h[(j + 1) * _n + i + 1]
	else:
		a = _m[(j * _n + i) * 4 + canal]; b = _m[(j * _n + i + 1) * 4 + canal]
		c = _m[((j + 1) * _n + i) * 4 + canal]; d = _m[((j + 1) * _n + i + 1) * 4 + canal]
		a /= 255.0; b /= 255.0; c /= 255.0; d /= 255.0
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)


func hauteur(x: float, z: float) -> float:
	return _grille(x, z)


## 1 sur le sable, 0 dans l'herbe.
func plage(x: float, z: float) -> float:
	return _grille(x, z, 0)


## 1 sur le sentier de terre battue.
func sentier(x: float, z: float) -> float:
	return _grille(x, z, 1)


## 1 au pied des falaises et dessus.
func falaise(x: float, z: float) -> float:
	return _grille(x, z, 3)


func normale(x: float, z: float) -> Vector3:
	var e := _pas * 2.0   # sur 1 m : des normales douces (pas de facettes visibles sur le sable)
	return Vector3(hauteur(x - e, z) - hauteur(x + e, z), 2.0 * e, hauteur(x, z - e) - hauteur(x, z + e)).normalized()


## Distance (m) au rivage le plus proche, approchée : 0 au bord de l'eau.
func au_dessus_de_l_eau(x: float, z: float) -> bool:
	return hauteur(x, z) > 0.05


func _terrain() -> void:
	# Un seul maillage, à la résolution de la grille du plan (0,5 m), limité à l'île et à ses hauts-fonds.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bornes := Rect2i(0, 0, _n, _n)
	var cols := _n
	for j in _n:
		for i in _n:
			var x := _origine.x + i * _pas
			var z := _origine.y + j * _pas
			var k := (j * _n + i) * 4
			st.set_normal(normale(x, z))
			st.set_color(Color(_m[k] / 255.0, _m[k + 1] / 255.0, _m[k + 2] / 255.0, _m[k + 3] / 255.0))
			st.set_uv(Vector2(x, z))
			# Creux (> 0) ou bosse (< 0) sur 1,5 m : l'herbe est plus foncée dans les creux, plus jaune sur les bosses.
			var c3 := 3
			var courbure := 0.0
			if i >= c3 and j >= c3 and i < _n - c3 and j < _n - c3:
				courbure = (_h[j * _n + i - c3] + _h[j * _n + i + c3] + _h[(j - c3) * _n + i] + _h[(j + c3) * _n + i]) / 4.0 - _h[j * _n + i]
			st.set_uv2(Vector2(courbure, 0.0))
			st.add_vertex(Vector3(x, _h[j * _n + i], z))
	for j in _n - 1:
		for i in _n - 1:
			var a := j * cols + i
			var b := a + cols
			# On n'emploie pas les cases du grand large (toutes sous 3 m d'eau) : moins de triangles.
			if maxf(maxf(_h[a], _h[a + 1]), maxf(_h[b], _h[b + 1])) < -6.5:
				continue
			st.add_index(a); st.add_index(a + 1); st.add_index(b)
			st.add_index(a + 1); st.add_index(b + 1); st.add_index(b)
	var mesh := st.commit()
	var sol := MeshInstance3D.new()
	sol.name = "Sol"
	sol.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/ile_sol.gdshader")
	sol.material_override = m
	sol.set_meta("navigx_garder", true)   # le style du jeu ne remplace pas ce matériau
	add_child(sol)
	var corps := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	forme.shape = mesh.create_trimesh_shape()   # (une carte de hauteurs a été essayée au profilage : plus lente ici)
	corps.add_child(forme)
	sol.add_child(corps)
	# Des murs invisibles au large : on ne part pas à la nage.
	for k in 28:
		var a := k * TAU / 28.0
		var mur := StaticBody3D.new()
		var f := CollisionShape3D.new()
		var b := BoxShape3D.new(); b.size = Vector3(12, 20, 1)
		f.shape = b; mur.add_child(f)
		mur.position = CENTRE + Vector3(cos(a), 0, sin(a)) * 50.0
		mur.rotation.y = -a + PI / 2
		add_child(mur)


# ---------- Modèles ----------

func _lister(dossier: String) -> void:
	var d := DirAccess.open(dossier)
	if d == null:
		return
	for f in d.get_files():
		# Dans un jeu exporté, le dossier ne contient plus les .glb mais leurs « .glb.import » (ou .remap) :
		# on retire ce suffixe, load() retrouve la ressource importée par le même chemin.
		var nom := f.trim_suffix(".import").trim_suffix(".remap")
		if nom.get_extension().to_lower() in ["glb", "gltf", "fbx"] and not _modeles.has(dossier.path_join(nom)):
			_modeles.append(dossier.path_join(nom))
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
## Place un modèle (ou une forme simple s'il manque) à la hauteur voulue, le bas sur le sol.
## enfonce : part de la hauteur sous le sol (un rocher s'enfonce de 30 à 45 %, une caisse de 5 %).
## pente : 0 = bien droit, 1 = suit la pente du sol (rochers, dalles).
func poser(mots: Array, ou: Vector3, hauteur_m: float, rot_y := 0.0, secours: Callable = Callable(), collision := true, enfonce := 0.0, pente := 0.0) -> Node3D:
	# Rien ne pousse ni ne se pose dans un bâtiment (ni à moins d'1 m de ses murs) : on rend un nœud vide.
	if not (str(mots[0]) in ["phare", "cabane", "coffre"]) and sous_batiment(ou, 1.5):
		var vide := Node3D.new()
		add_child(vide)
		return vide
	var chemin := trouver(mots)
	var n: Node3D
	# Les rochers et les pans de falaise sont faits en code (kit_roche.gd) : strates, fissures, mousse, pierre chaude.
	var mot0 := str(mots[0])
	var sorte_roche := ""
	if mot0.begins_with("falaise-"):
		sorte_roche = "falaise"
	elif mot0.begins_with("rock_medium_"):
		sorte_roche = "rocher_" + mot0.substr(12, 1)
	# Comparaison faite (1er déc.) : les formes taillées des modèles achetés + la roche chaude du jeu (ile_roche) sont
	# meilleures que le kit (trop bosselé). Le kit reste disponible avec --rochers-kit.
	if sorte_roche != "" and OS.get_cmdline_user_args().has("--rochers-kit"):
		n = KitRoche.rocher(sorte_roche, rng.randi())
	elif mot0 == "palmier" and not OS.get_cmdline_user_args().has("--anciens-palmiers") and not OS.get_cmdline_user_args().has("--palmiers-corriges"):
		n = KitVege.palmier(rng.randi())       # tronc gris-brun peu tordu, palmes qui bougent au vent
	elif chemin != "":
		n = (load(chemin) as PackedScene).instantiate()
	elif secours.is_valid():
		n = secours.call()
	else:
		n = Node3D.new()
	add_child(n)
	n.set_meta("pose", str(mots[0]))
	# Option de comparaison : l'ancien palmier, couleurs corrigées (tronc moins rouge, palmes plus vertes).
	if mot0 == "palmier" and OS.get_cmdline_user_args().has("--palmiers-corriges"):
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			for i in m3.mesh.get_surface_count():
				var mat := m3.get_active_material(i)
				if mat is BaseMaterial3D:
					var md := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
					md.albedo_color = Color(0.85, 1.2, 0.85)
					m3.set_surface_override_material(i, md)
	mettre_a_la_taille(n, hauteur_m)
	# Les rochers prennent la roche de l'île (la même que le sol des falaises) : ils se raccordent.
	if str(mots[0]).begins_with("rock_medium") and not n.has_meta("kit_roche"):
		var mr := ShaderMaterial.new(); mr.shader = _shader_roche
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = mr
			mi.set_meta("navigx_garder", true)
	# Le bas du modèle touche le sol (beaucoup de modèles ont leur point d'origine au milieu : sinon ils sont à moitié enterrés).
	var bas := boite(n).position.y * n.scale.y
	# Sur une pente, on prend le point le plus bas sous l'objet : il ne flotte pas d'un côté.
	var r := maxf(0.3, minf(boite(n).size.x, boite(n).size.z) * n.scale.x * 0.35)
	var sol_bas := minf(hauteur(ou.x, ou.z), minf(minf(hauteur(ou.x + r, ou.z), hauteur(ou.x - r, ou.z)), minf(hauteur(ou.x, ou.z + r), hauteur(ou.x, ou.z - r))))
	var sol_y := lerpf(hauteur(ou.x, ou.z), sol_bas, 0.7)
	n.global_position = Vector3(ou.x, sol_y - bas - hauteur_m * enfonce, ou.z)
	var haut := Vector3.UP.lerp(normale(ou.x, ou.z), clampf(pente, 0.0, 1.0)).normalized()
	n.basis = Basis(Quaternion(Vector3.UP, haut)) * Basis(Vector3.UP, rot_y) * Basis().scaled(n.scale)
	if collision and str(mots[0]) in ["cabane", "grotte", "falaise-a", "falaise-b", "arche-rocheuse"]:
		# Les blocs (cabane, pans de roche, arche, grotte) : collision à la VRAIE forme (les triangles du maillage).
		# Avant (passe collisions, déc. 2026) : une boîte de 72 % : on entrait dans la roche sur les bords et le trou de
		# l'arche était bouché.
		if OS.get_cmdline_user_args().has("--anciennes-collisions"):
			var ab := boite(n)
			var cb := StaticBody3D.new(); var fb := CollisionShape3D.new(); var bx := BoxShape3D.new()
			bx.size = Vector3(ab.size.x * 0.72, ab.size.y * 0.9, ab.size.z * 0.72)
			fb.shape = bx; fb.position = ab.get_center(); cb.add_child(fb); n.add_child(cb)
		else:
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var m3 := mi as MeshInstance3D
				if m3.mesh == null:
					continue
				var cb := StaticBody3D.new()
				var fc := CollisionShape3D.new()
				fc.shape = m3.mesh.create_trimesh_shape()
				cb.add_child(fc)
				m3.add_child(cb)
	elif collision and str(mots[0]).begins_with("rock_medium"):
		# Les rochers : collision à leur vraie forme (enveloppe convexe du maillage). Avant, un petit cylindre (35 % de
		# la largeur) : la caméra entrait dans la roche (coffre de la grotte) et le gardien s'accrochait aux bords.
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if m3.mesh == null:
				continue
			var cb := StaticBody3D.new()
			var fc := CollisionShape3D.new()
			fc.shape = m3.mesh.create_convex_shape(true, true)
			cb.add_child(fc)
			m3.add_child(cb)
	elif collision and not n.has_meta("kit_vege") and not OS.get_cmdline_user_args().has("--anciennes-collisions"):
		# Les autres objets posés (tonneaux, caisses, coffres, ancres...) : leur enveloppe convexe (avant : un cylindre de
		# 35 % de la largeur, on entrait dans les tonneaux et les caisses).
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if m3.mesh == null:
				continue
			var cb := StaticBody3D.new()
			var fc := CollisionShape3D.new()
			fc.shape = m3.mesh.create_convex_shape(true, true)
			cb.add_child(fc)
			m3.add_child(cb)
	elif collision:
		var aabb := boite(n)
		var corps := StaticBody3D.new()
		var f := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		# corps annule l'échelle du modèle : ici on compte en vrais mètres.
		cyl.radius = maxf(0.2, minf(aabb.size.x, aabb.size.z) * n.scale.x * 0.35)
		if n.has_meta("kit_vege"):
			cyl.radius = 0.4                    # le tronc seulement (pas la couronne de palmes)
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
	# Tout vient du plan de level design (res://plan/plan-ile.json) : rien n'est posé au hasard sans règle.
	# Le phare sur la colline, la cabane à mi-chemin du sentier.
	if plan.get("phare_creux", false):
		# Le phare est bâti en pierre, creux : on entre et on monte jusqu'à la lampe (navigx/navigx_kit_pierre.gd).
		phare = KitPierre.phare(16.0, 5.6)
		add_child(phare)
		# Posé au niveau du plateau (pris hors de l'aplat creusé sous lui), pas au fond du creux.
		var plateau := hauteur(COLLINE.x, COLLINE.z + 6.0)
		phare.global_position = Vector3(COLLINE.x, plateau - 0.15, COLLINE.z)
		phare.set_meta("pose", "phare")
		_objets_du_phare()
	else:
		phare = poser(["phare"], COLLINE, 15.0, 0.0, forme_phare)
	_porte_phare = _v3(plan["porte_phare"])
	# Le phare est bâti sur un affleurement rocheux : des rochers enfoncés autour du pied (sauf devant la porte).
	for k in 9:
		var a := k * TAU / 9.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		if d.dot((_porte_phare - COLLINE).normalized()) > 0.6:
			continue
		poser(["rock_medium_" + str(1 + k % 3)], COLLINE + d * rng.randf_range(8.0, 9.5), rng.randf_range(2.0, 3.4), rng.randf() * TAU, forme_rocher, true, 0.45, 0.5)
	var cab: Dictionary = plan["cabane"]
	var cabane := _v3(cab["ou"])
	if cab.has("plan") and FileAccess.file_exists(cab["plan"]):
		# La cabane est assemblée en kit (on peut y entrer) : scripts/batisseur.gd + plan/batiments/cabane.json.
		var pb: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(cab["plan"]))
		var bat := NavigxBatisseur.construire(self, pb, cabane, float(cab["tourne"]))
		bat.set_meta("pose", "cabane")
		bat.set_meta("dispo_type", "batiment")
	else:
		poser(["cabane"], cabane, 4.0, cab["tourne"], forme_cabane)
	# Le feu de camp devant la porte (la porte est du côté +Z de la cabane).
	var devant := Basis(Vector3.UP, float(cab["tourne"])) * Vector3(0, 0, 1)
	var feu_ou := cabane + devant * 4.6 + Vector3(devant.z, 0, -devant.x) * 1.8
	poser(["bonfire_lit"], feu_ou, 1.0, 0.0, Callable(), false, 0.1)
	var feu := OmniLight3D.new(); feu.light_color = Color(1, 0.6, 0.32); feu.light_energy = 2.0; feu.omni_range = 8; feu.omni_attenuation = 1.5
	feu.position = Vector3(feu_ou.x, hauteur(feu_ou.x, feu_ou.z) + 1.0, feu_ou.z); add_child(feu)
	for k in 2:
		poser_type("tonneau", ["barrel"], cabane + devant * 3.2 - Vector3(devant.z, 0, -devant.x) * (2.6 + k * 0.85), 1.0, rng.randf() * TAU)
	_falaises()
	_rives_rocheuses()
	_grotte()
	_arche()
	_ruines()
	_quai()
	_groupes_rochers()
	_bosquets_palmiers()
	_touffes()
	_herbes_du_bord()
	_massifs()


## Les falaises : des pans de roche stratifiée (atelier) serrés le long de la ligne du plan, face à la mer,
## enfoncés d'un quart dans le relief : ils PORTENT la forme de la côte. Des rochers au pied cassent la ligne.
func _falaises() -> void:
	var rochers := ["rock_medium_1", "rock_medium_2", "rock_medium_3"]
	var pans := ["falaise-a", "falaise-b"]
	var avec_pans := trouver(["falaise-a"]) != ""
	for fa in plan["falaises"]:
		var pts: Array = fa["points"]
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1]); var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			var long := a.distance_to(b)
			# Côté mer : celui des deux côtés de la ligne où le sol est le plus bas.
			var perp := Vector2(b.y - a.y, -(b.x - a.x)).normalized()
			var m := a.lerp(b, 0.5)
			var vers_mer := perp if hauteur(m.x + perp.x * 6.0, m.y + perp.y * 6.0) < hauteur(m.x - perp.x * 6.0, m.y - perp.y * 6.0) else -perp
			var face := atan2(vers_mer.x, vers_mer.y)          # le devant du modèle (+Z) regarde la mer
			var ecart := 4.2 if avec_pans else 3.2
			var n_roc := maxi(1, int(long / ecart))
			for k in n_roc:
				var t := (k + rng.randf_range(0.3, 0.7)) / n_roc
				var p := a.lerp(b, t) + vers_mer * rng.randf_range(1.0, 2.2)
				if avec_pans:
					var sorte: String = pans[rng.randi() % 2]
					var n := poser([sorte], Vector3(p.x, 0, p.y), rng.randf_range(7.5, 10.5), face + rng.randf_range(-0.35, 0.35), forme_rocher, true, 0.4, 0.0)
					_ancrer(n)
					_roche_commune(n)
				else:
					poser([rochers[rng.randi() % 3]], Vector3(p.x, 0, p.y), rng.randf_range(5.5, 9.0), rng.randf() * TAU, forme_rocher, true, 0.35, 0.4)
				# Des éboulis au pied, côté mer.
				if rng.randf() < 0.6:
					var q := p + vers_mer * rng.randf_range(2.5, 4.0) + Vector2(-vers_mer.y, vers_mer.x) * rng.randf_range(-1.5, 1.5)
					poser([rochers[rng.randi() % 3]], Vector3(q.x, 0, q.y), rng.randf_range(1.2, 2.6), rng.randf() * TAU, forme_rocher, true, 0.4, 0.6)


## Un gros bloc posé sur une pente : on le descend jusqu'à ce que son dessous touche le sol le plus bas sous lui
## (sinon on voit du vide sous un côté).
func _ancrer(n: Node3D) -> void:
	var b := AABB(); var premier := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var a: AABB = m.global_transform * m.mesh.get_aabb()
		b = a if premier else b.merge(a); premier = false
	if premier:
		return
	var plus_bas := INF
	for i in 5:
		for k in 5:
			plus_bas = minf(plus_bas, hauteur(lerpf(b.position.x + b.size.x * 0.25, b.end.x - b.size.x * 0.25, i / 4.0), lerpf(b.position.z + b.size.z * 0.25, b.end.z - b.size.z * 0.25, k / 4.0)))
	if b.position.y > plus_bas - 0.1:
		n.global_position.y -= b.position.y - plus_bas + 0.15


## Un modèle de roche de l'atelier prend la roche commune de l'île (strates, mousse, algues) : même style partout.
func _roche_commune(n: Node3D) -> void:
	if n.has_meta("kit_roche"):
		return
	var mr := ShaderMaterial.new(); mr.shader = _shader_roche
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mr
		mi.set_meta("navigx_garder", true)


## Le rivage ordinaire (ni plage ni falaise) : des rochers à moitié dans l'eau.
func _rives_rocheuses() -> void:
	var rochers := ["rock_medium_1", "rock_medium_2", "rock_medium_3"]
	var cote: Array = plan["cote"]
	for i in cote.size():
		var a := Vector2(cote[i][0], cote[i][1]); var b := Vector2(cote[(i + 1) % cote.size()][0], cote[(i + 1) % cote.size()][1])
		var n_roc := int(a.distance_to(b) / 4.0)
		for k in n_roc:
			var p := a.lerp(b, (k + rng.randf()) / maxf(n_roc, 1))
			if plage(p.x, p.y) > 0.5 or falaise(p.x, p.y) > 0.3 or Vector3(p.x, 0, p.y).distance_to(_v3(plan["quai"]["depart"])) < 4.0:
				continue
			poser([rochers[rng.randi() % 3]], Vector3(p.x, 0, p.y), rng.randf_range(1.2, 3.2), rng.randf() * TAU, forme_rocher, true, 0.45, 0.7)


## La grotte : une entrée de grotte (atelier) adossée au pied des falaises, l'ouverture tournée vers la plage ;
## deux pans de falaise de chaque côté la raccordent à la paroi. Le coffre est juste à l'entrée, dans l'ombre.
func _grotte() -> void:
	var g: Dictionary = plan["grotte"]
	var vers := Vector3(g["vers"][0], 0, g["vers"][1]).normalized()     # l'entrée regarde par là
	var o := _pied_de_falaise(_v3(g["ou"]), vers)
	var cote := Vector3(-vers.z, 0, vers.x)
	var face := atan2(vers.x, vers.z)
	var tourne_modele := float(g.get("tourne_modele", 0.0))   # le devant du modèle de l'atelier (mesuré en le regardant)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--grotte-tourne="):
			tourne_modele = float(arg.substr(16)) * PI / 2.0
	if trouver(["grotte"]) != "":
		# La grotte garde SA texture : son ouverture sombre est peinte dans la texture (le modèle n'a pas de vrai trou).
		# Pas de collision pour la grotte elle-même : sa boîte bouchait l'entrée (le coffre était inatteignable, vu par
		# outils/partie_complete.gd). Les pans de falaise autour et au fond font les murs.
		var gr := poser(["grotte"], o - vers * 1.0, 5.5, face + tourne_modele, forme_rocher, false, 0.24, 0.0)
		_ancrer(gr)
		# Sa texture est bleue : on la réchauffe pour qu'elle aille avec la roche de l'île (gris chaud ocre).
		for mi in gr.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			for i in m3.mesh.get_surface_count():
				var mat := m3.get_active_material(i)
				if mat is BaseMaterial3D:
					var mg := ShaderMaterial.new()
					mg.shader = load("res://scripts/grotte_teinte.gdshader")
					mg.set_shader_parameter("texture_albedo", (mat as BaseMaterial3D).albedo_texture)
					m3.set_surface_override_material(i, mg)
					m3.set_meta("navigx_garder", true)
		for s in [-1.0, 1.0]:
			var pan := poser(["falaise-b" if s < 0 else "falaise-a"], o - vers * 2.0 + cote * s * 5.2, 7.5, face + s * 0.4, forme_rocher, true, 0.55, 0.0)
			_ancrer(pan)
			_roche_commune(pan)
		# Les piliers du modèle de grotte faisaient une « pile de pneus » brun foncé (critique du tour, 2e passe) :
		# on les habille de gros rochers de la roche de l'île, comme les falaises (l'ouverture reste libre).
		if not OS.get_cmdline_user_args().has("--anciens-piliers"):
			var ppos := o + vers * float(g.get("pilier_avance", 1.2)) + cote * float(g.get("pilier_cote", 3.6))
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--pilier="):
					var v := arg.substr(9).split(",")
					ppos = o + vers * float(v[0]) + cote * float(v[1])
			var taille_pil := float(g.get("pilier_taille", 5.0))
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--pilier-taille="):
					taille_pil = float(arg.substr(16))
			var pil := poser(["rock_medium_1"], ppos, taille_pil, face + 2.0, forme_rocher, true, 0.25, 0.0)
			_ancrer(pil)
			var pil2 := poser(["rock_medium_2"], ppos + vers * 1.3 - cote * 0.6, 2.4, face - 0.8, forme_rocher, true, 0.35, 0.3)
			_ancrer(pil2)
			# Un 2e rocher posé de travers sur le haut, des fougères et de l'herbe au pied : de près, ce n'est plus un
			# gros bloc nu et lisse (critique du testeur).
			var pil3 := poser(["rock_medium_3"], ppos + Vector3(0, taille_pil * 0.55, 0) + vers * 0.5 + cote * 0.4, 2.6, face + 0.9, forme_rocher, false, 0.0, 0.0)
			pil3.global_position.y = pil.global_position.y + taille_pil * 0.62
			pil3.rotation.z += 0.35
			pil3.set_meta("dans_grotte", true)     # posé sur le gros rocher exprès (verif_placement ne le compte pas)
			var rl := RandomNumberGenerator.new(); rl.seed = 77   # pas le hasard commun : sinon tout le reste de l'île bouge
			for k in 4:
				var pf := ppos + vers * (1.6 + 0.3 * k) + cote * (-1.2 + 0.8 * k)
				poser([["fern_1", "grass_common_tall", "fern_1", "bush_common"][k]], pf, rl.randf_range(0.7, 1.1), rl.randf() * TAU, Callable(), false)
		var fond := poser(["falaise-a"], o - vers * 5.5, 9.0, face, forme_rocher, true, 0.25, 0.0)
		_ancrer(fond)
		_roche_commune(fond)
		KitDecor.entree_grotte(self, o + vers * 0.2, vers, rng)
	else:
		poser(["rock_medium_2"], o + cote * 2.6, 5.0, 0.4, forme_rocher, true, 0.25, 0.1)
		poser(["rock_medium_3"], o - cote * 2.6, 5.5, 2.1, forme_rocher, true, 0.25, 0.1)


## Depuis un point du plan, avance dans la direction donnée jusqu'au pied de la paroi (sol bas, plage) :
## c'est là que s'ouvre la grotte, adossée à la falaise et visible depuis le sable.
func _pied_de_falaise(depart: Vector3, vers: Vector3) -> Vector3:
	var p := depart
	for k in 40:
		if hauteur(p.x, p.z) < 1.6:
			return p - vers * 0.8
		p += vers * 0.5
	return depart


## Le rocher-arche à l'entrée de la crique, les pieds dans l'eau.
func _arche() -> void:
	if trouver(["arche-rocheuse"]) == "" or not plan.has("arche"):
		return
	var a: Dictionary = plan["arche"]
	if OS.get_cmdline_user_args().has("--ancienne-arche"):
		var n0 := poser(["arche-rocheuse"], _v3(a["ou"]), a["hauteur"], a["tourne"], forme_rocher, true, 0.2, 0.0)
		_roche_commune(n0)
		return
	# L'ancienne arche faisait une « pile de crêpes » (strates régulières). À la place : un éperon rocheux irrégulier
	# — deux pans de falaise penchés l'un contre l'autre, à des hauteurs différentes, et des blocs éboulés dans l'eau.
	var o := _v3(a["ou"])
	var t: float = a["tourne"]
	var r := RandomNumberGenerator.new(); r.seed = 55
	# Des rochers ronds et penchés de tailles très différentes (les pans de falaise ont un dessus plat : vus de haut,
	# ils faisaient une boîte).
	var pans := [["rock_medium_1", Vector3(0, 0, 0), 6.5, 0.0, Vector3(0.25, 0, -0.15)], ["rock_medium_3", Vector3(2.8, 0, 1.2), 4.6, 1.1, Vector3(-0.3, 0, 0.35)], ["rock_medium_2", Vector3(-2.4, 0, 1.6), 3.2, 2.3, Vector3(0.4, 0, 0.2)], ["rock_medium_3", Vector3(0.9, 0, -2.4), 5.2, 3.6, Vector3(-0.2, 0, -0.4)], ["rock_medium_1", Vector3(-1.2, 0, -1.0), 7.8, 4.4, Vector3(0.1, 0, 0.28)]]
	for pdef in pans:
		var ou: Vector3 = o + Basis(Vector3.UP, t) * (pdef[1] as Vector3)
		var n := poser([pdef[0]], ou, float(pdef[2]), t + float(pdef[3]), forme_rocher, true, 0.3, 0.0)
		n.rotation.x += (pdef[4] as Vector3).x; n.rotation.z += (pdef[4] as Vector3).z
		_roche_commune(n)
	for k in 6:
		var ang := r.randf() * TAU
		var ou2 := o + Vector3(cos(ang), 0, sin(ang)) * r.randf_range(3.0, 5.5)
		var nb := poser(["rock_medium_" + str(1 + k % 3)], ou2, r.randf_range(1.0, 2.2), r.randf() * TAU, forme_rocher, true, 0.45, 0.6)
		nb.rotation.x += r.randf_range(-0.3, 0.3)


## Les ruines sur la butte ouest : un sol de dalles, des bouts de murets, des pierres tombées.
func _ruines() -> void:
	var o := _v3(plan["ruines"]["ou"])
	if not OS.get_cmdline_user_args().has("--anciennes-ruines"):
		KitDecor.ruines(self, o, rng)
		if plan.has("epave"):
			KitDecor.epave(self, _v3(plan["epave"]["ou"]), float(plan["epave"]["tourne"]), rng)
		return
	var dalles := ["rockpath_square_wide", "rockpath_square_thin", "rockpath_square_small_1", "rockpath_square_small_2"]
	for k in 9:
		var a := k * TAU / 9.0 + rng.randf() * 0.3
		var p := o + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.8, 3.2)
		poser([dalles[k % dalles.size()]], p, 0.25, rng.randf() * TAU, Callable(), false, 0.4, 1.0)
	for k in 4:
		var a := k * TAU / 4.0 + 0.4
		var p := o + Vector3(cos(a), 0, sin(a)) * 4.2
		var m := poser(["fence"], p, rng.randf_range(0.9, 1.5), a + PI / 2, Callable(), true, 0.28, 0.6)
		m.rotation.z += rng.randf_range(-0.25, 0.25)    # murets de travers : c'est une ruine
	for k in 5:
		var p := o + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))
		poser(["rock_medium_" + str(1 + k % 3)], p, rng.randf_range(0.6, 1.3), rng.randf() * TAU, forme_rocher, true, 0.3, 0.8)


## Le vieux quai de la crique, en planches sur pilotis ; le bout est cassé et penche dans l'eau.
func _quai() -> void:
	# Le quai du kit (volume, shader peint) ; l'ancien (planches simples) reste en secours plus bas.
	if not OS.get_cmdline_user_args().has("--ancien-quai"):
		var qn := KitDecor.quai(self, plan["quai"], rng)
		_niveau_quai = float(qn.get_meta("niveau"))
		return
	var q: Dictionary = plan["quai"]
	var a := _v3(q["depart"]); var b := _v3(q["fin"])
	var dir := (b - a).normalized()
	var cote := Vector3(-dir.z, 0, dir.x)
	var long := a.distance_to(b)
	var largeur: float = q["largeur"]
	var casse: float = q["casse_a"]
	var bois := StandardMaterial3D.new(); bois.albedo_color = Color(0.42, 0.3, 0.2)
	var bois_fonce := StandardMaterial3D.new(); bois_fonce.albedo_color = Color(0.26, 0.19, 0.13)
	var quai := Node3D.new(); quai.name = "Quai"; add_child(quai)
	var niveau := maxf(hauteur(a.x, a.z), 0.0) + 0.55
	_niveau_quai = niveau
	var n_pl := int(long / 0.32)
	for k in n_pl:
		var t := (k + 0.5) / n_pl
		if t > casse and rng.randf() < 0.45:
			continue                                   # planches manquantes au bout
		if t < casse and rng.randf() < 0.06:
			continue
		var pl := MeshInstance3D.new(); var bm := BoxMesh.new()
		bm.size = Vector3(largeur * rng.randf_range(0.92, 1.0), 0.06, 0.27)
		pl.mesh = bm; pl.material_override = bois
		var p := a.lerp(b, t) + cote * rng.randf_range(-0.05, 0.05)
		var y := niveau
		if t > casse:
			y -= (t - casse) / (1.0 - casse) * 1.1    # le bout s'affaisse
		pl.position = Vector3(p.x, y, p.z)
		pl.rotation.y = atan2(dir.x, dir.z) + rng.randf_range(-0.04, 0.04)
		pl.rotation.z = rng.randf_range(-0.03, 0.03) + (0.18 if t > casse else 0.0)
		quai.add_child(pl)
	# Les pilotis, deux par deux tous les 2 m ; quelques-uns cassés au bout.
	var n_pi := int(long / 2.0) + 1
	for k in n_pi:
		var t := float(k) / (n_pi - 1)
		for s in [-1, 1]:
			var p: Vector3 = a.lerp(b, t) + cote * float(s) * (largeur * 0.5 - 0.1)
			var bas := minf(hauteur(p.x, p.z), 0.0) - 0.4
			var haut := niveau - 0.05 if t <= casse else niveau - 0.6 - rng.randf() * 0.4
			var pi := MeshInstance3D.new(); var cm := CylinderMesh.new()
			cm.top_radius = 0.12; cm.bottom_radius = 0.14; cm.height = haut - bas
			pi.mesh = cm; pi.material_override = bois_fonce
			pi.position = Vector3(p.x, (haut + bas) / 2.0, p.z)
			pi.rotation.z = rng.randf_range(-0.05, 0.05)
			quai.add_child(pi)
	# On peut marcher sur le quai (jusqu'à la cassure).
	var corps := StaticBody3D.new(); var f := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(largeur, 0.2, long * casse)
	f.shape = bx; corps.add_child(f)
	corps.position = a.lerp(b, casse / 2.0) + Vector3(0, niveau - 0.1, 0)
	corps.rotation.y = atan2(dir.x, dir.z)
	quai.add_child(corps)


## Des centaines de touffes d'herbe 3D (une seule MultiMesh, peu coûteuse) le long du bord de l'herbe :
## elles débordent sur le sable et cassent la ligne entre les deux matières.
func _herbes_du_bord() -> void:
	var chemin := trouver(["grass_common_short"])
	if chemin == "":
		chemin = trouver(["grass_common_tall"])
	if chemin == "":
		return
	var modele := (load(chemin) as PackedScene).instantiate()
	var mis := modele.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		modele.free()
		return
	var mi := mis[0] as MeshInstance3D
	var mesh := mi.mesh
	var base := _relatif(modele, mi) if modele is Node3D else Transform3D()
	var aabb := base * mesh.get_aabb()
	modele.free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var places: Array[Transform3D] = []
	var essais := 0
	while places.size() < 900 and essais < 20000:
		essais += 1
		var p := Vector2(rng.randf_range(-36, 38), rng.randf_range(-46, 24))
		var sa := plage(p.x, p.y)
		var h := hauteur(p.x, p.y)
		# Surtout sur la bande de transition, un peu dans l'herbe, rarement sur le sable.
		var garde := (1.0 - absf(sa - 0.5) * 2.0) * 0.9 + (0.15 if sa < 0.3 else 0.0)
		if h < 0.4 or sentier(p.x, p.y) > 0.1 or falaise(p.x, p.y) > 0.4 or rng.randf() > garde or sous_batiment(Vector3(p.x, 0, p.y), 1.0):
			continue
		var taille := rng.randf_range(0.25, 0.55) * (0.6 if sa > 0.5 else 1.0)
		var e := taille / maxf(aabb.size.y, 0.001)
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * e), Vector3(p.x, h - aabb.position.y * e - 0.03, p.y)) * base
		places.append(t)
	mm.instance_count = places.size()
	for k in places.size():
		mm.set_instance_transform(k, places[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "HerbesDuBord"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Des massifs d'herbe qui suivent le relief (semaine 2) : ils se groupent (un bruit les rassemble en taches),
## s'épaississent au pied des rochers et dans les creux, s'inclinent avec la pente, s'enfoncent un peu (rien en
## équilibre). Des buissons au pied des rochers et sur les flancs, et quelques fleurs, rares.
func _massifs() -> void:
	var taches := FastNoiseLite.new(); taches.seed = 4321; taches.frequency = 0.07
	var rochers: Array[Vector3] = []
	for c in get_children():
		var pose := str(c.get_meta("pose", ""))
		if pose.begins_with("rock") or pose.begins_with("falaise"):
			rochers.append((c as Node3D).global_position)
	var pres_rocher := func(x: float, z: float) -> float:
		var d := INF
		for q in rochers:
			d = minf(d, Vector2(q.x - x, q.z - z).length())
		return 1.0 - smoothstep(1.5, 5.0, d)
	var ok_herbe := func(x: float, z: float) -> bool:
		return hauteur(x, z) > 0.6 and plage(x, z) < 0.3 and falaise(x, z) < 0.35 and sentier(x, z) < 0.05 and not sous_batiment(Vector3(x, 0, z), 1.2)
	for mots in [["grass_common_tall"], ["grass_wispy_short"]]:
		var chemin := trouver(mots)
		if chemin == "":
			continue
		var modele := (load(chemin) as PackedScene).instantiate()
		var mis := modele.find_children("*", "MeshInstance3D", true, false)
		if mis.is_empty():
			modele.free()
			continue
		var mi := mis[0] as MeshInstance3D
		var mesh := mi.mesh
		var base := _relatif(modele, mi) if modele is Node3D else Transform3D()
		var aabb := base * mesh.get_aabb()
		modele.free()
		var places: Array[Transform3D] = []
		var essais := 0
		while places.size() < 1100 and essais < 30000:
			essais += 1
			var p := Vector2(rng.randf_range(-40, 40), rng.randf_range(-50, 26))
			if not ok_herbe.call(p.x, p.y):
				continue
			var garde := smoothstep(0.05, 0.45, taches.get_noise_2d(p.x, p.y)) * 0.85 + float(pres_rocher.call(p.x, p.y)) * 0.6
			if rng.randf() > garde:
				continue
			var h := hauteur(p.x, p.y)
			var taille := rng.randf_range(0.35, 0.75) * (1.25 if mots[0] == "grass_common_tall" else 0.9)
			var e := taille / maxf(aabb.size.y, 0.001)
			var haut := Vector3.UP.lerp(normale(p.x, p.y), 0.6).normalized()
			var bs := Basis(Quaternion(Vector3.UP, haut)) * Basis(Vector3.UP, rng.randf() * TAU)
			places.append(Transform3D(bs.scaled(Vector3.ONE * e), Vector3(p.x, h - aabb.position.y * e - 0.06, p.y)) * base)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = places.size()
		for k in places.size():
			mm.set_instance_transform(k, places[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Massifs_" + str(mots[0])
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	# Buissons au pied des rochers et sur les flancs, et quelques fleurs, rares.
	var buissons := 0; var fleurs := 0; var essais2 := 0
	while (buissons < 22 or fleurs < 8) and essais2 < 4000:
		essais2 += 1
		var p := Vector2(rng.randf_range(-40, 40), rng.randf_range(-50, 26))
		if not ok_herbe.call(p.x, p.y):
			continue
		var pr: float = pres_rocher.call(p.x, p.y)
		if buissons < 22 and rng.randf() < 0.15 + pr * 0.6:
			poser_type("buisson", ["bush_common"], Vector3(p.x, 0, p.y), rng.randf_range(0.8, 1.4), rng.randf() * TAU, Callable(), false)
			buissons += 1
		elif fleurs < 8 and rng.randf() < 0.05 and taches.get_noise_2d(p.x, p.y) > 0.3:
			poser_type("buisson", ["flower_3_group"], Vector3(p.x, 0, p.y), rng.randf_range(0.28, 0.42), rng.randf() * TAU, Callable(), false)
			fleurs += 1


## Vrai si le point (x, z) est dans l'emprise d'un bâtiment (cabane, phare + son balcon), agrandie de « marge » m.
func sous_batiment(p: Vector3, marge := 1.0) -> bool:
	if phare != null and phare.has_meta("escalier"):
		if Vector2(p.x - phare.global_position.x, p.z - phare.global_position.z).length() < 5.6 + 2.0 + marge:
			return true
	for b in get_children():
		if b.has_meta("dispo_type") and b.get_meta("dispo_type") == "batiment":
			var local: Vector3 = (b as Node3D).global_transform.affine_inverse() * Vector3(p.x, (b as Node3D).global_position.y, p.z)
			var t: Vector2 = b.get_meta("taille", Vector2(12, 9))
			if local.x > -marge and local.z > -marge - 2.0 and local.x < t.x + marge and local.z < t.y + marge + 2.0:
				return true
		# Les ruines et l'épave du kit : rien ne pousse ni ne se pose dedans.
		elif b.has_meta("dispo_type") and b.get_meta("dispo_type") in ["ruines", "epave"]:
			var rayon := 6.8 if b.get_meta("dispo_type") == "ruines" else 5.5
			if Vector2(p.x - b.global_position.x, p.z - b.global_position.z).length() < rayon + marge:
				return true
	return false


## Pose un objet selon la règle de son type (disposition.json → regles) : enfoncement et pente.
func poser_type(type: String, mots: Array, ou: Vector3, hauteur_m: float, rot_y := 0.0, secours: Callable = Callable(), collision := true) -> Node3D:
	var r: Dictionary = dispo["regles"].get(type, {})
	var n := poser(mots, ou, hauteur_m, rot_y, secours, collision, float(r.get("enfonce", 0.0)), float(r.get("pente", 0.0)))
	n.set_meta("dispo_type", type)
	return n


## Les groupes de rochers : un gros, 2 à 4 petits au pied (du côté qui descend), des buissons autour.
func _groupes_rochers() -> void:
	var rochers := ["rock_medium_1", "rock_medium_2", "rock_medium_3"]
	for g in dispo["groupes_rochers"]:
		var o := _v3(g["ou"])
		var t: float = g["taille"]
		poser_type("rocher", [rochers[rng.randi() % 3]], o, t, rng.randf() * TAU, forme_rocher)
		var bas := Vector3(-normale(o.x, o.z).x, 0, -normale(o.x, o.z).z)
		bas = bas.normalized() if bas.length() > 0.01 else Vector3(1, 0, 0)
		for k in rng.randi_range(2, 4):
			var a := rng.randf_range(-1.4, 1.4)
			var d := bas.rotated(Vector3.UP, a) * t * rng.randf_range(0.55, 0.85)
			poser_type("petit_rocher", [rochers[rng.randi() % 3]], o - d, t * rng.randf_range(0.25, 0.45), rng.randf() * TAU, forme_rocher)
		for k in rng.randi_range(2, 3):
			var a := rng.randf() * TAU
			var q := o + Vector3(cos(a), 0, sin(a)) * t * rng.randf_range(0.6, 0.9)
			if sentier(q.x, q.z) > 0.05 or plage(q.x, q.z) > 0.6:
				continue
			poser_type("buisson", [["fern_1", "grass_common_tall", "fern_1"][k % 3]], q, rng.randf_range(0.6, 1.0), rng.randf() * TAU, Callable(), false)


## Les bosquets de palmiers : 2 à 4 troncs serrés ; chaque tronc courbé est tourné pour pencher vers la mer.
func _bosquets_palmiers() -> void:
	for b in dispo["bosquets_palmiers"]:
		var o := _v3(b["ou"])
		var poses: Array[Vector3] = []
		for k in int(b["nombre"]) * 4:
			if poses.size() >= int(b["nombre"]):
				break
			var q := o + Vector3(rng.randf_range(-2.8, 2.8), 0, rng.randf_range(-2.8, 2.8))
			# Deux troncs jamais à moins de 1,8 m, jamais sur le sentier ni dans l'eau.
			# Couronnes au-dessus de la caméra : jamais à moins de 3,5 m d'un sentier (règle immersion).
			var pres_sentier := false
			for dx in [-3.5, 0.0, 3.5]:
				for dz in [-3.5, 0.0, 3.5]:
					if sentier(q.x + dx, q.z + dz) > 0.05:
						pres_sentier = true
			if pres_sentier or hauteur(q.x, q.z) < 0.4 or poses.any(func(x): return x.distance_to(q) < 1.8):
				continue
			poses.append(q)
			var n := poser_type("palmier", ["palmier"], q, rng.randf_range(8.5, 10.5), 0.0, forme_palmier)
			if n.has_meta("kit_vege"):
				# Le palmier du kit penche vers +X : on tourne +X vers la mer.
				var mer := Vector2(-normale(q.x, q.z).x, -normale(q.x, q.z).z)
				if mer.length() < 0.02:
					mer = Vector2(q.x - CENTRE.x, q.z - CENTRE.z)
				n.rotation.y = atan2(mer.x, mer.y) - PI / 2.0 + rng.randf_range(-0.6, 0.6)
			else:
				_pencher_vers_la_mer(n, q)


## Le palmier Meshy a un tronc très courbé : vu de travers, il faisait un anneau. On le redresse un peu
## (plus haut, moins large) et on tourne sa courbe vers la mer (la pente qui descend), comme un vrai palmier de plage.
func _pencher_vers_la_mer(n: Node3D, ou: Vector3) -> void:
	var pts := []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var t := _relatif(n, m)
		for v in m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			pts.append(t * v)
	if pts.is_empty():
		return
	var bas_y := INF; var haut_y := -INF
	for v in pts:
		bas_y = minf(bas_y, v.y); haut_y = maxf(haut_y, v.y)
	var pied := Vector2.ZERO; var tete := Vector2.ZERO; var np := 0; var nt := 0
	for v in pts:
		if v.y < bas_y + (haut_y - bas_y) * 0.15: pied += Vector2(v.x, v.z); np += 1
		elif v.y > bas_y + (haut_y - bas_y) * 0.7: tete += Vector2(v.x, v.z); nt += 1
	if np == 0 or nt == 0:
		return
	var penche := tete / nt - pied / np               # la direction de la courbe, dans le repère du modèle
	var mer := Vector2(-normale(ou.x, ou.z).x, -normale(ou.x, ou.z).z)
	if mer.length() < 0.02:
		mer = Vector2(ou.x - CENTRE.x, ou.z - CENTRE.z)
	var lacet := atan2(mer.x, mer.y) - atan2(penche.x, penche.y) + rng.randf_range(-0.5, 0.5)
	var e := n.scale.x
	n.basis = Basis(Vector3.UP, lacet) * Basis().scaled(Vector3(e * 0.62, e * 1.45, e * 0.62))   # courbe du tronc divisée par 2,3
	# On repose le pied sur le sol après l'étirement.
	n.global_position.y = hauteur(ou.x, ou.z) - boite(n).position.y * n.basis.get_scale().y - 0.3


## Les touffes de plantes : une sorte par touffe, 3 à 6 pieds serrés.
func _touffes() -> void:
	var tailles := {"fern_1": [0.6, 1.0], "bush_common": [0.8, 1.3], "plant_1": [0.5, 0.8], "plant_7": [0.5, 0.8], "flower_3_group": [0.25, 0.4]}
	for t in dispo["touffes_plantes"]:
		var o := _v3(t["ou"])
		var sorte: String = t["sorte"]
		var tl: Array = tailles.get(sorte, [0.5, 0.9])
		for k in rng.randi_range(3, 6):
			var q := o + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
			if sentier(q.x, q.z) > 0.05 or plage(q.x, q.z) > 0.4:
				continue
			poser_type("buisson", [sorte], q, rng.randf_range(tl[0], tl[1]), rng.randf() * TAU, Callable(), false)


# ---------- Coffres et éclats ----------



func _coffres() -> void:
	# Le coffre de la grotte est à l'entrée de la grotte, là où elle s'ouvre vraiment.
	var g: Dictionary = plan["grotte"]
	var vg := Vector3(g["vers"][0], 0, g["vers"][1]).normalized()
	# Juste devant la bouche, sur le sable en pente douce (plus haut, le sol de la paroi est trop raide pour y monter).
	COFFRES[0] = _pied_de_falaise(_v3(g["ou"]), vg) + vg * 1.4
	# Décalé vers le milieu de l'ouverture du modèle : le pilier gauche est maintenant habillé d'un rocher (2e passe).
	if not OS.get_cmdline_user_args().has("--anciens-piliers"):
		COFFRES[0] -= Vector3(-vg.z, 0, vg.x) * 1.1
	for i in COFFRES.size():
		var c := poser_type("caisse", ["coffre"], COFFRES[i], 0.9, rng.randf() * TAU, forme_coffre)
		c.set_meta("dispo_type", "coffre")
		# Le coffre du bout du quai est posé SUR les planches (pas au fond de l'eau).
		if hauteur(COFFRES[i].x, COFFRES[i].z) < 0.3 and _niveau_quai > -50.0:
			c.global_position.y = _niveau_quai + 0.03
			c.set_meta("sur_quai", true)
		elif i == 0:
			c.global_position.y = hauteur(COFFRES[0].x, COFFRES[0].z) - 0.12   # à l'entrée de la grotte, posé sur son sol
			c.set_meta("dans_grotte", true)
		c.set_meta("coffre", true)
		c.add_to_group("coffres")
		c.add_to_group("coffres_tous")   # restent dans ce groupe une fois ouverts (la carte papier les barre)
		_couvercle(c)
		var lueur := OmniLight3D.new()
		lueur.light_color = Color(0.4, 0.75, 1.0); lueur.light_energy = 1.2; lueur.omni_range = 3.5
		lueur.position = Vector3(0, 1.0, 0) / c.scale
		c.add_child(lueur)
		# Deux crabes gardent chaque coffre, sur la terre ferme la plus proche (jamais dans l'eau).
		var gardes := 0
		for essai in 48:
			if gardes >= 2:
				break
			var a := rng.randf() * TAU
			var q: Vector3 = COFFRES[i] + Vector3(cos(a), 0, sin(a)) * rng.randf_range(3.0, 4.0 + essai * 0.25)
			# Jamais à moins de 3 m d'un autre crabe (revue DA 3 : des paquets de 4 à 6).
			if hauteur(q.x, q.z) > 0.25 and sentier(q.x, q.z) < 0.1 and _places_crabes.all(func(o): return o.distance_to(q) >= 3.0):
				_crabe(q)
				gardes += 1
	# Les crabes des plages, de la crique et du pied des falaises (disposition.json).
	for c in dispo["crabes"]:
		var q2 := Vector3(c[0], 0, c[1])
		for o in _places_crabes:
			if o.distance_to(q2) < 2.5:
				q2 += (q2 - o).normalized() * (2.6 - o.distance_to(q2))   # étalés
		_crabe(q2)


var _places_crabes: Array[Vector3] = []

func _crabe(ou: Vector3) -> void:
	_places_crabes.append(Vector3(ou.x, 0, ou.z))
	var c := NavigxCrabe.new()
	c.cible = joueur
	c.centre_fuite = CENTRE
	c.zone_interdite = func(p: Vector3) -> bool: return sous_batiment(p, 0.2)
	c.hauteur = func(x: float, z: float) -> float: return hauteur(x, z)
	c.peau = "res://modeles/crabe-geant/modele.glb"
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
	# Le couvercle pivote sur ses charnières, la lueur jaillit puis s'éteint doucement.
	if c.has_meta("couvercle"):
		var piv: Node3D = c.get_meta("couvercle")
		var tc := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tc.tween_property(piv, "rotation:x", float(c.get_meta("ouvre_x")), 0.7)
	for l in c.find_children("*", "OmniLight3D", true, false):
		var t := create_tween()
		t.tween_property(l, "light_energy", (l as OmniLight3D).light_energy * 3.0, 0.25)
		t.tween_property(l, "light_energy", 0.0, 1.6)
	set_meta("dernier_coffre", c.global_position + Vector3(0, 0.9, 0))   # l'éclat s'envole de là vers la ceinture
	joueur.recevoir_eclat(eclats)
	# Interface dans le monde : pas de « 1 / 3 » à l'écran, l'éclat va briller sur la ceinture du gardien.
	c.set_meta("ouvert", true)
	if eclats >= 3:
		# Pas d'annonce plein écran (revue DA 3) : la lampe du phare palpite deux fois dans la nuit, là-haut, et une
		# courte indication peinte au-dessus du gardien.
		joueur.message_monde("Au phare !", 4.0)
		_appel_du_phare()


## La lampe du phare (éteinte) palpite deux fois : le phare « appelle » le gardien, sans texte à l'écran.
func _appel_du_phare() -> void:
	if phare == null or faisceau == null:
		return
	# Vérifié à l'image : une lumière seule, dans la lanterne vitrée, ne se voyait pas du dehors. Ce sont la lampe et le
	# verre de la lanterne qui palpitent (comme au rallumage, en plus court), plus une lueur autour.
	var lampe := faisceau.get_node("Lampe") as MeshInstance3D
	var verre := phare.find_child("VerreLanterne", true, false) as MeshInstance3D
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.45)
	l.omni_range = 9.0
	l.light_energy = 0.0
	l.shadow_enabled = false
	faisceau.add_child(l)
	var t := create_tween()
	for k in 2:
		t.tween_interval(0.6 if k == 0 else 0.25)
		t.tween_property(l, "light_energy", 4.0, 0.35)
		t.parallel().tween_property(lampe.material_override, "emission_energy_multiplier", 6.0, 0.35)
		if verre != null:
			t.parallel().tween_property(verre.material_override, "emission_energy_multiplier", 1.6, 0.35)
		t.tween_property(l, "light_energy", 0.0, 0.9)
		t.parallel().tween_property(lampe.material_override, "emission_energy_multiplier", (lampe.material_override as StandardMaterial3D).emission_energy_multiplier, 0.9)
		if verre != null:
			t.parallel().tween_property(verre.material_override, "emission_energy_multiplier", (verre.material_override as StandardMaterial3D).emission_energy_multiplier, 0.9)
	t.tween_callback(l.queue_free)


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
	if phare.has_meta("lampe"):
		faisceau.position = phare.global_transform * (phare.get_meta("lampe") as Vector3)
	elif b.size.y > 0.01:
		faisceau.position = phare.global_transform * _centre_tranche(phare, b, 0.66, 0.76)
	else:
		faisceau.position = phare.global_position + Vector3(0, HAUT_LAMPE, 0)
	add_child(faisceau)
	var spot := SpotLight3D.new()
	spot.name = "Spot"
	spot.light_color = Color(1, 0.88, 0.6); spot.light_energy = 0.0; spot.spot_range = 90; spot.spot_angle = 9
	spot.light_volumetric_fog_energy = 4.0     # le faisceau se dessine dans la brume (qualité Haut/Ultra)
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
	m.render_priority = 10          # dessiné après la mer (transparente) : le faisceau n'est jamais caché par l'eau
	set_meta("faisceau_mat", m)


## Les objets du phare (plan-ile.json → phare_objets) : en bas, la réserve ; en haut, la salle du gardien.
## Position en coordonnées polaires (angle, rayon, hauteur) dans le phare ; « palier » = sur le palier du haut :
## posé sur la partie pleine, qui commence juste après la sortie de l'escalier.
func _objets_du_phare() -> void:
	for o in plan.get("phare_objets", []):
		var t := str(o["type"])
		if t.begins_with("_"):
			continue
		var a := float(o["angle"])
		var rr := float(o["rayon"])
		var n: Node3D
		match t:
			"table": n = KitBois.table(3)
			"lit": n = KitBois.lit(4)
			"etagere": n = KitBois.etagere(6)
			_: n = KitBois.objet(t, 5)
		phare.add_child(n)
		n.position = Vector3(sin(a) * rr, float(o["y"]), cos(a) * rr)
		if o.get("face_centre", false):
			n.rotation.y = a + PI
		else:
			n.rotation.y = float(o.get("tourne", 0.0)) + a


func pres_du_phare(p: Vector3) -> bool:
	# Près de la porte, au niveau du sol (pas dans l'escalier ni sur le balcon), ou en haut près de la lampe.
	var au_sol := absf(p.y - hauteur(_porte_phare.x, _porte_phare.z)) < 1.5
	return Vector2(p.x - _porte_phare.x, p.z - _porte_phare.z).length() < 3.0 and au_sol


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
	t.tween_method(func(v: float): mat.set_shader_parameter("force", v), 0.0, 0.85, 2.0)
	t.tween_property(lampe.material_override, "emission_energy_multiplier", 8.0, 1.5)
	for c in get_tree().get_nodes_in_group("crabes"):
		c.fuir()
	# (plus d'annonce à l'écran : la lampe qui s'allume et l'aube suffisent)
	var verre := phare.find_child("VerreLanterne", true, false) as MeshInstance3D
	if verre != null:
		# L'intérieur de la lanterne devient doré et lumineux (vu du balcon, il restait gris sombre).
		var vm := verre.material_override as StandardMaterial3D
		t.tween_property(vm, "emission_energy_multiplier", 2.2, 1.5)
		t.tween_property(vm, "albedo_color:a", 0.5, 1.5)
	await get_tree().create_timer(3.0).timeout
	if not fin_auto:
		return      # la bande-annonce filme elle-même l'aube (outils/tournage.gd)
	# La fin : un grand plan large de l'île (le même axe que l'ouverture), et la nuit passe à l'aube en quelques
	# secondes. Le titre de fin apparaît sur cette vue, derrière un voile léger.
	_plan_de_fin()
	aube(7.0)
	await get_tree().create_timer(5.5).timeout
	NavigxUI.ecran_fin("Le phare est rallumé", ["L'aube se lève sur l'île.", "Les bateaux ont retrouvé leur chemin."], func(): get_tree().reload_current_scene(), 0.22)


func _process(delta: float) -> void:
	if allume and faisceau != null:
		faisceau.rotation.y += delta * 0.5
		NavigxLumiere.faisceau(self, faisceau.global_position, -faisceau.global_basis.z, 1.0)
	if _cam_fin != null and _cam_fin.current:
		_t_fin += delta
		var u := clampf(_t_fin / 14.0, 0.0, 1.0)
		u = u * u * (3.0 - 2.0 * u)
		_cam_fin.global_position = Vector3(-52, 18, 44).lerp(Vector3(-42, 11, 33), u)
		_cam_fin.look_at(COLLINE + Vector3(0, 13.0 - 2.0 * u, 0), Vector3.UP)


# ---------- L'aube (fin de partie) ----------

var _cam_fin: Camera3D
var fin_auto := true     # false : pas de plan de fin ni d'écran de fin automatiques (tournage)
var _t_fin := 0.0


func _plan_de_fin() -> void:
	_cam_fin = Camera3D.new()
	_cam_fin.name = "CameraFin"
	_cam_fin.fov = 55.0
	_cam_fin.far = 4000.0
	add_child(_cam_fin)
	_t_fin = 0.0
	_cam_fin.global_position = Vector3(-52, 18, 44)
	_cam_fin.look_at(COLLINE + Vector3(0, 13, 0), Vector3.UP)
	_cam_fin.current = true


## L'aube (fin de partie, bande-annonce) : voir NavigxStyle.aube (kit Navigx).
func aube(duree := 7.0) -> void:
	NavigxStyle.aube(duree)


# ---------- Départ ----------

## Profilage (outil) : -- --sans=vie,ecume,crabes,herbe enlève ces systèmes pour mesurer ce qu'ils coûtent.
func _sans(quoi: String) -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sans=") and quoi in a.substr(7).split(","):
			return true
	return false


func _ready() -> void:
	rng.seed = 2611
	_charger_plan()
	_lister("res://modeles")
	_lister("res://animations")
	_terrain()
	var ocean := NavigxOcean.creer(self, 0.0, "nuit")
	# Eau claire au bord : on voit le sable mouillé sous les premiers mètres d'eau.
	(ocean.material_override as ShaderMaterial).set_shader_parameter("transparence_rivage", 0.6)   # (0,85 : la poche peu profonde brillait comme une piscine)
	# La nuit, le fond vu à travers l'eau mince était trop lumineux (cyan fluo autour du quai, critique du testeur).
	(ocean.material_override as ShaderMaterial).set_shader_parameter("eclat_fond", 0.72)
	if OS.get_cmdline_user_args().has("--test-eau-opaque"):
		(ocean.material_override as ShaderMaterial).set_shader_parameter("transparence_rivage", 0.0)
	(ocean.material_override as ShaderMaterial).set_shader_parameter("largeur_rivage", 2.2)   # (3,2 : large bande claire « piscine »)
	(ocean.material_override as ShaderMaterial).set_shader_parameter("eclat_fond", 0.45)   # le sable sous l'eau ne doit pas briller
	_peupler()
	_faisceau()
	joueur = preload("res://scripts/joueur.gd").new()
	joueur.jeu = self
	add_child(joueur)
	joueur.global_position = Vector3(DEPART.x, hauteur(DEPART.x, DEPART.z) + 1.0, DEPART.z)
	joueur.rotation.y = 0.0
	_coffres()
	_details()
	_detritus_plage()
	# L'écume animée : gerbes sur les rochers du rivage (pieds dans l'eau), sillage du gardien.
	var ec := NavigxEcume.new()
	ec.name = "Ecume"
	ec.suivre = joueur
	ec.hauteur = func(x: float, z: float) -> float: return hauteur(x, z)
	for c in get_children():
		var pose := str(c.get_meta("pose", ""))
		if pose.begins_with("rock") or pose.begins_with("falaise"):
			var q := (c as Node3D).global_position
			var h := hauteur(q.x, q.z)
			if h < 0.6 and h > -2.5 and ec.rochers.size() < 16:
				ec.rochers.append(NavigxEcume.point_de_brisure(c, ec.hauteur))
	add_child(ec)
	if not _sans("ecume"):
		pass
	else:
		ec.queue_free()
	if not _sans("vie"):
		_vie()
	_pierres_du_sentier()
	if _sans("crabes"):
		for c in get_tree().get_nodes_in_group("crabes"):
			c.queue_free()
	if _sans("herbe"):
		for m in find_children("*", "MultiMeshInstance3D", true, false):
			m.queue_free()
	_obstacles_camera.call_deferred()
	_reparer_collisions.call_deferred()
	NavigxUI.sur_recommencer(func(): get_tree().reload_current_scene())
	# Test de bout en bout dans le jeu exporté (l'option -s n'y lance pas les outils) : -- --partie-auto
	if OS.get_cmdline_user_args().has("--mesure-fps"):
		var mf := Node.new()
		mf.set_script(load("res://navigx/navigx_test_fps.gd"))
		mf.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(mf)
	if OS.get_cmdline_user_args().has("--partie-auto"):
		var t := Node.new()
		t.set_script(load("res://outils/partie_auto.gd"))
		t.process_mode = Node.PROCESS_MODE_ALWAYS   # l'écran-titre met le jeu en pause
		get_tree().root.add_child.call_deferred(t)
	_ciel_de_l_ile.call_deferred()
	_lumiere_de_nuit.call_deferred()
	# Aperçus pour les captures de test : -- --ile-vue=1 (plage), 2 (coffre et crabes), 3 (phare rallumé).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ile-vue="):
			_apercu(int(a.substr(10)))
			return
	NavigxUI.ecran_titre("L'île du phare", "Retrouve les 3 éclats de lentille et rallume le phare", func(): pass)


## L'éclairage de nuit (kit NavigxLumiere) : flaques chaudes sous les lanternes ; la brume et les ombres de nuit sont
## réglées par NavigxStyle (NavigxLumiere.reglages_nuit).
func _lumiere_de_nuit() -> void:
	NavigxLumiere.flaques_aux_lanternes(self, [joueur])
	# Lumière de contour des personnages : essayée (contraste bord/fond +4 à +37 %), mais elle teintait le foulard rouge
	# en lilas sans dessiner de vrai liseré : désactivée (option -- --avec=contour pour la revoir).
	if not _sans("lisere"):
		NavigxLumiere.lisere_personnages(self, [joueur], ["crabes"])
	if OS.get_cmdline_user_args().has("--avec=contour"):
		NavigxLumiere.contour_personnages(self, joueur.camera, [joueur], ["crabes", "navigx_oiseaux"])


## La petite vie de la nuit (kit NavigxVie) : lucioles et papillons aux lanternes, oiseaux de mer endormis sur le
## quai (ils s'envolent quand on approche du coffre), petits crabes des plages, fanion à l'entrée du quai, fumée de
## la cheminée de la cabane.
func _vie() -> void:
	var vie := NavigxVie.new()
	vie.name = "Vie"
	vie.cible = joueur
	vie.hauteur = func(x: float, z: float) -> float: return hauteur(x, z)
	add_child(vie)
	vie.lucioles_aux_lanternes(self, [joueur])
	var q: Dictionary = plan["quai"]
	var qa := _v3(q["depart"]); var qb := _v3(q["fin"])
	var qd := (qb - qa).normalized(); var qc := Vector3(-qd.z, 0, qd.x)
	if _niveau_quai > -50.0:
		var niv := _niveau_quai
		vie.oiseaux([qa.lerp(qb, 0.38) - qc * 0.5 + Vector3(0, niv, 0), qa.lerp(qb, 0.46) + qc * 0.35 + Vector3(0, niv, 0), qa.lerp(qb, 0.55) + qc * 0.5 + Vector3(0, niv, 0)])
	vie.petits_crabes(Vector3(0, 0, 20), 14.0, 7)
	vie.petits_crabes(Vector3(-27, 0, 1), 5.0, 3)
	var pd := qa - qd * 1.2 - qc * 1.9
	var dr := vie.drapeau(Vector3(pd.x, hauteur(pd.x, pd.z) - 0.1, pd.z), 3.8)   # fanion de marin du kit (ocre délavé, étoile bleue)
	dr.set_meta("pose", "drapeau")
	for c in get_children():
		if c.has_meta("cheminee"):
			vie.fumee((c as Node3D).global_transform * (c.get_meta("cheminee") as Vector3))


## Le haut du ciel de nuit du style est presque noir : vu de haut, ça faisait un trou. Un bleu nuit un peu plus clair.
## Tout ce qui est construit en code et plus grand qu'1,2 m (poteaux, potences, mâts, membrures de l'épave, rambardes,
## quai…) arrête la CAMÉRA (couche 2 : le gardien n'y est pas bloqué, ses collisions restent celles d'avant).
## Critique du testeur : la caméra passait dans les objets fins et l'image devenait noire.
## Les collisions réparées une fois tout posé (passe collisions, déc. 2026 : « des objets qui passent à travers
## d'autres choses partout ») : chaque objet à portée a une forme ; les petits objets coincés dans un autre sont décalés.
func _reparer_collisions() -> void:
	if OS.get_cmdline_user_args().has("--sans-reparer"):
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	var nf := NavigxReparer.collisions_manquantes(self)
	await get_tree().physics_frame
	# (Pas les rames : posées contre le mur de la cabane, elles y sont voulues ; décalées, elles passaient devant la fenêtre.)
	var nd := NavigxReparer.decoincer(self, ["tonneau", "caisse", "ancre", "seau", "bouee", "lanterne", "coffre", "cordage", "panier", "pot", "livre", "marmite", "chaise", "tabouret", "rame", "rock_medium", "palmier", "boisflotte"])
	# Une 2e passe : un objet déplacé a pu en toucher un autre.
	await get_tree().physics_frame
	nd += NavigxReparer.decoincer(self, ["tonneau", "caisse", "ancre", "seau", "bouee", "lanterne", "coffre", "cordage", "rame", "rock_medium", "palmier", "boisflotte"])
	# Les coffres posés SUR ce qu'il y a dessous (un coffre du quai était à moitié dans les planches).
	var esp := get_world_3d().direct_space_state
	for c in get_tree().get_nodes_in_group("coffres"):
		if not (c is Node3D):
			continue
		var cn := c as Node3D
		var ex: Array[RID] = []
		for o: CollisionObject3D in cn.find_children("*", "CollisionObject3D", true, false):
			ex.append(o.get_rid())
		var q := PhysicsRayQueryParameters3D.create(cn.global_position + Vector3.UP * 1.5, cn.global_position + Vector3.DOWN * 0.5, 1)
		q.exclude = ex
		var h := esp.intersect_ray(q)
		if not h.is_empty() and (h["position"] as Vector3).y > cn.global_position.y + 0.03:
			cn.global_position.y = (h["position"] as Vector3).y
	print("COLLISIONS réparées : %d formes ajoutées, %d objets décoincés" % [nf, nd])


func _obstacles_camera() -> void:
	var nb := NavigxCamera.arreter_sur_objets_construits(self, [joueur], ["crabes"])
	if OS.get_cmdline_user_args().has("--debug-obstacles"):
		print("OBSTACLES caméra : ", nb)


func _ciel_de_l_ile() -> void:
	await get_tree().process_frame
	for we in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = (we as WorldEnvironment).environment
		if e != null and e.sky != null and e.sky.sky_material is ShaderMaterial:
			(e.sky.sky_material as ShaderMaterial).set_shader_parameter("haut", Color(0.07, 0.13, 0.3))


func _apercu(n: int) -> void:
	var ou := DEPART
	var vers := COLLINE
	var decale := 0.0   # la caméra regarde un peu à côté pour que le gardien ne cache pas le sujet
	match n:
		2:
			var g: Dictionary = plan["grotte"]
			var entree := Vector3(g["vers"][0], 0, g["vers"][1]).normalized()
			var bouche := _pied_de_falaise(_v3(g["ou"]), entree)
			ou = bouche + entree * 9.0 + Vector3(entree.z, 0, -entree.x) * 2.5
			vers = bouche
			decale = 0.35
		4:
			# La crique et le vieux quai, avec le phare au loin.
			var q: Dictionary = plan["quai"]
			ou = _v3(q["depart"]) + Vector3(4.5, 0, -3.0)
			vers = _v3(q["fin"])
			decale = -0.25
		7, 8:
			# Dans le phare : en bas, face à l'escalier (7) ; en haut, sur le palier, près de la lampe (8).
			ou = COLLINE + (Vector3(-0.3, 0, 1.6) if n == 7 else Vector3(1.6, 0, -0.9))
			vers = COLLINE + (Vector3(1.6, 0, -0.6) if n == 7 else Vector3(-2.0, 0, 1.5))
		5, 6:
			# Devant la cabane (5) ou dedans (6).
			var cab: Dictionary = plan["cabane"]
			var devant := Basis(Vector3.UP, float(cab["tourne"])) * Vector3(0, 0, 1)
			var c := _v3(cab["ou"])
			ou = c + devant * (5.5 if n == 5 else -0.6) + Vector3(devant.z, 0, -devant.x) * (1.2 if n == 5 else 0.0)
			vers = c - devant * (0.0 if n == 5 else 3.0)
		3:
			ou = Vector3(-4, 0, 8)
			vers = COLLINE
			eclats = 3
	joueur.global_position = Vector3(ou.x, hauteur(ou.x, ou.z) + (1.2 if n == 6 else 0.2), ou.z)
	if n == 7:
		joueur.global_position.y = phare.global_position.y + 0.4
	if n == 8:
		joueur.global_position.y = phare.global_position.y + 11.5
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
			var vers_j: Vector3 = (ou - COFFRES[0]).normalized()
			var cote := Vector3(-vers_j.z, 0, vers_j.x) * (2.3 if gardes == 0 else -2.3)
			var p: Vector3 = COFFRES[0] + cote - vers_j * 0.6
			cr.global_position = Vector3(p.x, hauteur(p.x, p.z), p.z)
			var vj: Vector3 = ou - p
			cr.rotation.y = atan2(vj.x, vj.z)
			gardes += 1
		elif cr.global_position.distance_to(ou) < 8.0:
			cr.global_position += (cr.global_position - ou).normalized() * 8.0
	if n == 3:
		await get_tree().create_timer(0.5).timeout
		allumer_phare()


## Pose un objet du kit au sol (hauteur du terrain), tourné, un peu enfoncé ou penché.
func _poser_objet(o: Node3D, p: Vector3, rot_y := 0.0, enfonce := 0.0, incl := Vector3.ZERO, y_fixe := -INF) -> Node3D:
	add_child(o)
	var y := y_fixe if y_fixe > -INF else hauteur(p.x, p.z) - enfonce
	o.global_position = Vector3(p.x, y, p.z)
	o.rotation = Vector3(incl.x, rot_y, incl.z)
	o.set_meta("detail", true)
	return o


## Des pierres au bord du sentier (à moitié enfoncées, de tailles variées) : on voit qu'il a été tracé et entretenu.
func _pierres_du_sentier() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 2468
	var st_galets := KitBois._lot()
	var pts: Array = plan["sentier"]
	var demi: float = float(plan["largeur_sentier"]) * 0.5 + 0.35
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1]); var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		var d := (b - a).normalized(); var lat := Vector2(-d.y, d.x)
		var long := a.distance_to(b)
		var t := r.randf_range(0.3, 1.2)
		while t < long:
			var s := -1.0 if r.randf() < 0.5 else 1.0
			var q := a + d * t + lat * s * (demi + r.randf_range(-0.1, 0.35))
			t += r.randf_range(0.9, 2.6)
			if sous_batiment(Vector3(q.x, 0, q.y), 0.8) or plage(q.x, q.y) > 0.5 or hauteur(q.x, q.y) < 0.4:
				continue
			# Revue DA 3 : des boîtes grises aux arêtes nettes faisaient « cubes de test ». Maintenant un petit groupe de
			# 2 à 4 galets aplatis, à moitié enfoncés, de la couleur de la roche de l'île (un peu de mousse dessus).
			for g in r.randi_range(2, 4):
				var o := Vector2(r.randf_range(-0.35, 0.35), r.randf_range(-0.35, 0.35)) * (0.0 if g == 0 else 1.0)
				var qq := q + o
				var ray := Vector3(r.randf_range(0.2, 0.38), 0.0, r.randf_range(0.16, 0.3)) * (1.0 if g == 0 else 0.65)
				ray.y = ray.x * r.randf_range(0.45, 0.65)
				var ton := Color(0.5, 0.46, 0.4).lerp(Color(0.62, 0.55, 0.45), r.randf()).darkened(r.randf_range(0.0, 0.2))
				var dessus := ton.lerp(Color(0.34, 0.42, 0.24), r.randf_range(0.0, 0.45))
				var xf := Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.2, 0.2), r.randf() * TAU, r.randf_range(-0.2, 0.2))), Vector3(qq.x, hauteur(qq.x, qq.y) - ray.y * 0.15, qq.y))
				xf.basis = xf.basis * Basis.from_scale(Vector3(-1, 1, 1))   # miroir : retourne l'ordre des faces (culling du lot peint)
				KitObjets.ellipsoide(st_galets, xf, ray, dessus, ton.darkened(0.3), 4, 7)

	var galets := Node3D.new(); galets.name = "GaletsDuSentier"
	add_child(galets)
	KitBois._fermer(galets, st_galets, "Galets").set_meta("navigx_garder", true)


## Les petits détails de la plage : bois flotté et algues le long de la laisse de mer (sable mouillé), coquillages
## sur le sable sec ; jamais sur le sentier ni près des coffres.
func _detritus_plage() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 999
	var poses := {"bois": 0, "algues": 0, "coquillages": 0}
	var buts := {"bois": 7, "algues": 14, "coquillages": 24}
	var essais := 0
	while essais < 6000 and (poses["bois"] < buts["bois"] or poses["algues"] < buts["algues"] or poses["coquillages"] < buts["coquillages"]):
		essais += 1
		var p := Vector3(r.randf_range(-48, 48), 0, r.randf_range(-55, 32))
		var h := hauteur(p.x, p.z)
		if plage(p.x, p.z) < 0.6 or sentier(p.x, p.z) > 0.05 or sous_batiment(p, 1.0) or h < 0.12:
			continue
		var pres_coffre := false
		for c in get_tree().get_nodes_in_group("coffres"):
			if (c as Node3D).global_position.distance_to(Vector3(p.x, h, p.z)) < 3.0:
				pres_coffre = true
		if pres_coffre:
			continue
		var laisse := h < 0.75          # près de l'eau : la laisse de mer
		var sorte := "coquillages"
		if laisse:
			sorte = "bois" if r.randf() < 0.4 else "algues"
		if poses[sorte] >= buts[sorte]:
			continue
		var o: Node3D
		match sorte:
			"bois": o = KitObjets.bois_flotte(r)
			"algues": o = KitObjets.algues(r)
			_: o = KitObjets.coquillages(r)
		var n := normale(p.x, p.z)
		_poser_objet(o, p, r.randf() * TAU, 0.18 if sorte == "bois" else 0.0, Vector3(n.z * 0.6, 0, -n.x * 0.6))
		poses[sorte] += 1


## Les détails qui racontent (bible §8) : des GROUPES posés avec une intention.
##   cabane : la réserve près de la porte (caisses, seau, lanterne), le tonneau d'eau de pluie sous le toit, les rames
##   contre le mur ; quai : le filet qui sèche sur la plage, les tonneaux à l'entrée, la bouée à la bitte, le cordage,
##   le casier, une lanterne allumée au bout ; phare : l'ancre contre le socle, les caisses de pétrole ;
##   épave : l'ancre et un tonneau ensablés, un cordage ; ruines : une lanterne laissée là (elle éclaire les pierres) ;
##   grotte : un casier et un cordage au pied du pieu.
func _details() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 777
	# --- La cabane.
	var cab: Node3D = null
	for e in get_children():
		if e.get_meta("dispo_type", "") == "batiment":
			cab = e
	if cab != null:
		var t := cab.global_transform
		var d: float = cab.get_meta("taille").y
		var rot: float = cab.global_rotation.y
		var c1 := _poser_objet(KitObjets.caisse(r, 0.85), t * Vector3(7.4, 0, d + 1.1), rot + 0.1)
		var c2 := KitObjets.caisse(r, 0.7)
		c1.add_child(c2); c2.position = Vector3(0.05, 0.85, -0.02); c2.rotation.y = 0.5
		var lan := KitObjets.lanterne(true, 1.4, 6.0)
		c1.add_child(lan); lan.position = Vector3(-0.15, 0.85 + 0.7, 0.1)
		_poser_objet(KitObjets.seau(r), t * Vector3(6.6, 0, d + 1.6), rot)
		_poser_objet(KitObjets.tonneau(r), t * Vector3(11.5, 0, d + 0.8), rot, 0.05)
		for k in 2:
			_poser_objet(KitObjets.rame(r), t * Vector3(1.0 + k * 0.45, 0, d + 0.45), rot + 0.1 * k, 0.0, Vector3(-0.22, 0, 0.05 * k))
		_poser_objet(KitObjets.cordage(r, 0.3), t * Vector3(8.6, 0, d + 1.0), rot)
	# --- Le quai.
	var q: Dictionary = plan["quai"]
	var qa := _v3(q["depart"]); var qb := _v3(q["fin"])
	var qd := (qb - qa).normalized(); var qc := Vector3(-qd.z, 0, qd.x)
	var lq := maxf(float(q["largeur"]), 3.0)
	var fil := _poser_objet(KitObjets.filet(r, 3.2), qa - qd * 3.5 + qc * 3.0, atan2(qd.x, qd.z) + PI / 2.0 + 0.3, 0.15)
	KitBois._collision(fil, Vector3(0.2, 2.2, 0.2), Vector3(1.6, 1.1, 0)); KitBois._collision(fil, Vector3(0.2, 2.2, 0.2), Vector3(-1.6, 1.1, 0))
	_poser_objet(KitObjets.tonneau(r), qa - qd * 1.8 + qc * 2.1, 0.3, 0.08)
	_poser_objet(KitObjets.tonneau(r), qa - qd * 2.6 + qc * 2.7, 1.2, 0.08)
	_poser_objet(KitObjets.caisse(r, 0.8), qa - qd * 2.2 + qc * 3.6, 0.7, 0.05)
	var niv := _niveau_quai
	var bitte := qa.lerp(qb, 0.2) + qc * (lq * 0.5 - 0.15)
	_poser_objet(KitObjets.bouee(r), bitte + qc * 0.25 + Vector3(0, 0, 0), atan2(qc.x, qc.z), 0.0, Vector3(0.2, 0, 0), niv + 0.42)
	_poser_objet(KitObjets.cordage(r, 0.36), qa.lerp(qb, 0.33) + qc * 0.7, 0.0, 0.0, Vector3.ZERO, niv)
	_poser_objet(KitObjets.casier(r), qa.lerp(qb, 0.44) - qc * 0.6, atan2(qd.x, qd.z) + 0.3, 0.0, Vector3.ZERO, niv)
	var casse: float = q["casse_a"]
	var lq_bout := _poser_objet(KitObjets.lanterne(true, 2.0, 8.0), qa.lerp(qb, casse - 0.05) + qc * (lq * 0.5 - 0.15), 0.0, 0.0, Vector3.ZERO, niv + 0.66)
	# --- Le phare.
	if phare != null:
		var pc := phare.global_position
		var a_anc := 0.75
		var p_anc := pc + Vector3(sin(a_anc), 0, cos(a_anc)) * 6.9
		_poser_objet(KitObjets.ancre(r), p_anc, a_anc + PI / 2.0, 0.1, Vector3(0, 0, -0.32))
		for k in 2:
			var a2 := -0.55 - k * 0.12
			_poser_objet(KitBois.objet("caisse_petrole", 50 + k), pc + Vector3(sin(a2), 0, cos(a2)) * (6.75 + k * 0.1), a2 + 0.2 * k, 0.0, Vector3.ZERO, hauteur(pc.x + sin(a2) * 6.8, pc.z + cos(a2) * 6.8) + k * 0.36)
	# --- L'épave.
	if plan.has("epave"):
		var ep := _v3(plan["epave"]["ou"]); var tr: float = plan["epave"]["tourne"]
		var av := Vector3(sin(tr), 0, cos(tr)); var lat := Vector3(av.z, 0, -av.x)
		_poser_objet(KitObjets.ancre(r), ep + lat * 7.0 + av * 2.5, tr + 0.4, 0.55, Vector3(0.5, 0, 0.9))
		_poser_objet(KitObjets.tonneau(r), ep - lat * 6.5 - av * 3.0, tr, 0.45, Vector3(1.2, 0, 0.2))
		_poser_objet(KitObjets.cordage(r, 0.4), ep + lat * 5.8 - av * 1.5, 0.0, 0.02)
		_poser_objet(KitObjets.caisse(r, 0.8, true), ep + lat * 6.2 + av * 5.5, 0.8, 0.25, Vector3(0.15, 0, 0.2))
	# --- Les ruines : une lanterne laissée sur une base de colonne, et un vieux tonneau couché.
	var ru: Node3D = find_child("Ruines", false, false)
	if ru != null:
		var pl := ru.global_transform * Vector3(-1.8, 0, 1.6)
		_poser_objet(KitObjets.lanterne(true, 2.2, 10.0), pl + Vector3(0.35, 0, 0.3), 0.3, -0.45)
		_poser_objet(KitObjets.tonneau(r), ru.global_transform * Vector3(3.0, 0, 2.6), 0.4, 0.2, Vector3(PI / 2.0, 0, 0))
	# --- La grotte : un casier et un cordage au pied du pieu.
	var gr: Node3D = find_child("EntreeGrotte", false, false)
	if gr != null:
		_poser_objet(KitObjets.casier(r), gr.global_transform * Vector3(2.6, 0, 3.8), gr.global_rotation.y + 0.4, 0.02)
		_poser_objet(KitObjets.cordage(r, 0.3), gr.global_transform * Vector3(1.4, 0, 3.4), 0.0, 0.0)


## Découpe le couvercle du coffre (le modèle est d'un seul morceau) : les triangles au-dessus de la jointure
## (53 % de la hauteur) deviennent un couvercle séparé, posé sur un pivot à l'arrière (les charnières).
func _couvercle(c: Node3D) -> void:
	var mis := c.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		return
	var mi := mis[0] as MeshInstance3D
	if mi.mesh == null or mi.mesh.get_surface_count() != 1:
		return
	var arr := mi.mesh.surface_get_arrays(0)
	var mat := mi.get_active_material(0)
	var ab := mi.mesh.get_aabb()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	if idx.is_empty():
		return
	var coupe := ab.position.y + ab.size.y * 0.53
	var charniere := Vector3(0, coupe, ab.position.z + ab.size.z * 0.08)
	var corps := SurfaceTool.new(); corps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cv := SurfaceTool.new(); cv.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, idx.size(), 3):
		var cy := (vs[idx[t]].y + vs[idx[t + 1]].y + vs[idx[t + 2]].y) / 3.0
		var haut := cy > coupe
		for k in 3:
			var i := idx[t + k]
			var st := cv if haut else corps
			st.set_normal(ns[i]); st.set_uv(uvs[i])
			st.add_vertex(vs[i] - charniere if haut else vs[i])
	mi.mesh = corps.commit()
	if mat != null:
		mi.set_surface_override_material(0, mat)
	var piv := Node3D.new(); piv.name = "Couvercle"
	mi.add_child(piv)
	piv.position = charniere
	var lm := MeshInstance3D.new(); lm.mesh = cv.commit()
	if mat != null:
		lm.set_surface_override_material(0, mat)
	piv.add_child(lm)
	c.set_meta("couvercle", piv)
	c.set_meta("ouvre_x", -1.75)


## La carte papier (kit NavigxCartePapier) réglée avec le plan de l'île : relief, sentier, lieux, coffres.
func regler_carte_papier(carte: NavigxCartePapier) -> void:
	carte.hauteur = func(x: float, z: float) -> float: return hauteur(x, z)
	var mn := Vector2(INF, INF); var mx := Vector2(-INF, -INF)
	for c in plan["cote"]:
		mn = mn.min(Vector2(c[0], c[1])); mx = mx.max(Vector2(c[0], c[1]))
	var centre := (mn + mx) / 2.0
	var taille := maxf(mx.x - mn.x, mx.y - mn.y) + 36.0
	carte.cadre = Rect2(centre - Vector2(taille, taille) / 2.0, Vector2(taille, taille))
	carte.titre = "L'île du phare"
	var sp := PackedVector3Array()
	for p in plan["sentier"]:
		sp.append(Vector3(p[0], 0, p[1]))
	carte.chemins = [sp]
	var qa: Dictionary = plan["quai"]
	carte.lieux = [{"nom": "Le phare", "ou": _v3(plan["phare"]), "dessin": "phare", "decalage": Vector2(0, -0.045)},
		{"nom": "Cabane", "ou": _v3(plan["cabane"]["ou"]), "dessin": "maison"},
		{"nom": "Grotte", "ou": _v3(plan["grotte"]["ou"]), "dessin": "grotte"},
		{"nom": "Ruines", "ou": _v3(plan["ruines"]["ou"]), "dessin": "ruines"},
		{"nom": "Quai", "ou": _v3(qa["depart"]), "dessin": "ligne", "fin": _v3(qa["fin"]), "decalage": Vector2(0, 0.035) + (Vector2(qa["fin"][0], qa["fin"][1]) - Vector2(qa["depart"][0], qa["depart"][1])) / taille}]
	if plan.has("epave"):
		carte.lieux.append({"nom": "Épave", "ou": _v3(plan["epave"]["ou"])})
	carte.groupe_marques = "coffres_tous"
