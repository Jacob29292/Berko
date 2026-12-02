# B7 — Enez Hir en blocage de level design, à l'échelle des plans (iles-plans.md § 1 : 600 × 410 m, le Menez à 34 m).
# Deuxième passe (2 déc. 2026) : un littoral dessiné avec une logique (falaises hautes et découpées côté large, à
# l'ouest et au nord ; anse abritée du port au sud ; anse du Nord ; pointe rocheuse à l'est vers le récif), de vraies
# falaises verticales, un plateau en terrasses aux ruptures nettes, le Menez en silhouette. Couleurs plates par fonction
# (herbe, roche, sable, chemin, bâti), sans bruit. Arrêts le long des chemins (rocher, croix, muret, panneau).
#   godot --path . res://iles/enez_hir.tscn                               (jouable : ZQSD, E)
#   godot --path . res://iles/enez_hir.tscn -- --captures=C:/dossier      (vues de contrôle + vue de dessus, puis quitte)
extends Node3D

# Le trait de côte, dans le sens des aiguilles d'une montre depuis l'anse du port (x : est, z : sud ; mètres).
const COTE := [
	Vector2(-40, 190), Vector2(-25, 166), Vector2(0, 158), Vector2(25, 166), Vector2(40, 192),
	Vector2(80, 186), Vector2(130, 162), Vector2(172, 130), Vector2(205, 104), Vector2(214, 82), Vector2(234, 62),
	Vector2(262, 38), Vector2(292, 12), Vector2(318, -4), Vector2(348, -26), Vector2(338, -38), Vector2(316, -46),
	Vector2(300, -62), Vector2(292, -96), Vector2(258, -122), Vector2(232, -150), Vector2(190, -168),
	Vector2(142, -180), Vector2(92, -196), Vector2(62, -176), Vector2(44, -158), Vector2(24, -176), Vector2(-8, -200),
	Vector2(-58, -206), Vector2(-108, -194), Vector2(-150, -184), Vector2(-162, -170), Vector2(-206, -152),
	Vector2(-240, -122), Vector2(-262, -102), Vector2(-286, -84), Vector2(-300, -62), Vector2(-288, -44),
	Vector2(-306, -24), Vector2(-284, -2), Vector2(-292, 14), Vector2(-268, 28), Vector2(-246, 56),
	Vector2(-214, 92), Vector2(-176, 122), Vector2(-140, 150), Vector2(-100, 172), Vector2(-66, 188),
]
const MENEZ := Vector2(-80, -70)
const PORT := Vector3(0, 1.8, 175)
const GRIS := Color(0.62, 0.62, 0.6)
# Couleurs plates du blocage, une par fonction.
const C_HERBE := Color(0.47, 0.6, 0.38)
const C_ROCHE := Color(0.55, 0.53, 0.5)
const C_SABLE := Color(0.86, 0.8, 0.64)
const C_CHEMIN := Color(0.72, 0.56, 0.38)
const C_BATI := Color(0.78, 0.76, 0.72)
const C_FOND := Color(0.36, 0.42, 0.42)

var joueur: NavigxJoueur
var mat_sol: ShaderMaterial
var batiments: Array[KitBatiment] = []
var navire: NavireAmarre
var port: KitBatiment
var carte: CartePapier
var objets: ObjetsPort

# Assises : un sol plat sous chaque bâtiment (centre, demi-taille, raccord), à la hauteur naturelle de son centre.
const CHAPELLE := Vector3(232.5, 0, -47.75)      # origine : angle sud-ouest de la nef ; les bords du trou tombent dans les murs
const PHARE := Vector2(-270, -55)
# Maisons : centre, rotation, modèle, centre du plan (repère Blender), milieu de la porte (x), foyer, lampes.
const CABANES := [
	[Vector2(10, 62), 0.0, "maison_etage", Vector2(3.5, 3.5), 4.3, Vector2(5.9, 6.55), [Vector2(1.8, 2.0), Vector2(5.4, 2.4)]],
	[Vector2(42, 64), 0.0, "maison_ell", Vector2(1.7, 4.0), 3.7, Vector2(4.0, 4.5), [Vector2(6.8, 2.0), Vector2(1.6, 5.0), Vector2(-2.6, 5.5)]],
	[Vector2(6, 110), PI, "maison_longue", Vector2(6.5, 3.0), 5.9, Vector2(0.45, 3.0), [Vector2(3.0, 2.2), Vector2(7.2, 3.2), Vector2(11.2, 2.8)]],
	[Vector2(46, 104), PI, "maison_trapue", Vector2(3.2, 3.2), 2.7, Vector2(3.2, 5.95), [Vector2(1.5, 2.2), Vector2(5.0, 3.6)]],
]
const ASSISES := [
	[Vector2(247, -55.5), Vector2(18.5, 13), 7.0], [Vector2(-270, -55), Vector2(6.5, 6.5), 5.0],
	[Vector2(10, 62), Vector2(5.6, 5.8), 3.5], [Vector2(42, 64), Vector2(8.4, 6.2), 3.5],
	[Vector2(6, 110), Vector2(8.6, 5.4), 3.5], [Vector2(46, 104), Vector2(5.4, 5.4), 3.5],
	[PLACE, Vector2(9, 8), 6.0],
]
const PLACE := Vector2(27, 85)
# Le sol s'ouvre sous la nef (son plancher le remplace) : l'escalier de la crypte y descend.
const TROU := Rect2(232.0, -60.0, 25.0, 12.5)


func _dedans(p: Vector2) -> bool:
	var dedans := false
	var j := COTE.size() - 1
	for i in COTE.size():
		var a: Vector2 = COTE[i]; var b: Vector2 = COTE[j]
		if ((a.y > p.y) != (b.y > p.y)) and (p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x):
			dedans = not dedans
		j = i
	return dedans


## Distance signée au trait de côte (positive à terre).
func distance_cote(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := 1e9
	for i in COTE.size():
		var a: Vector2 = COTE[i]; var b: Vector2 = COTE[(i + 1) % COTE.size()]
		var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		d = minf(d, p.distance_to(a + (b - a) * t))
	return d if _dedans(p) else -d


## Hauteur des falaises selon l'exposition : hautes côté large (ouest, nord), basses vers l'est, nulles dans l'anse du
## port (une plage de sable, puis la cale).
func haut_falaise(x: float, z: float) -> float:
	var ouest := smoothstep(-120.0, -260.0, x)
	var nord := smoothstep(-60.0, -180.0, z)
	var abri := 1.0 - smoothstep(40.0, 110.0, Vector2(x, z - 170.0).length())
	var onde := sin(x * 0.047 + z * 0.031) * 0.8 + sin(z * 0.083 - x * 0.021) * 0.6      # le bord n'est pas une planche
	return lerpf(lerpf(7.0, 13.0, maxf(ouest, nord * 0.7)) + onde, 0.0, abri)


func recul_falaise(x: float, z: float) -> float:
	return 3.5 * smoothstep(1.2, 3.0, haut_falaise(x, z))


func hauteur(x: float, z: float) -> float:
	var h := _relief(x, z)
	for a in ASSISES:
		var d := (Vector2(x, z) - (a[0] as Vector2)).abs() - (a[1] as Vector2)
		var loin := Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length()
		if loin < a[2]:
			h = lerpf(niveau_assise(a[0]), h, smoothstep(0.0, a[2], loin))
	return h


var _niveaux := {}
func niveau_assise(c: Vector2) -> float:
	if not _niveaux.has(c):
		_niveaux[c] = maxf(_relief(c.x, c.y), 1.0)
	return _niveaux[c]


## Collines posées une à une (centre, rayon, hauteur) ; elles s'effacent près des chemins, des bâtiments et du bord.
const COLLINES := [
	[Vector2(-175, 62), 70.0, 15.0], [Vector2(-212, -112), 62.0, 16.0], [Vector2(-118, -112), 55.0, 13.0], [Vector2(-70, 70), 48.0, 9.0],
	[Vector2(112, 66), 62.0, 13.0], [Vector2(175, 58), 50.0, 10.0], [Vector2(125, -95), 68.0, 18.0], [Vector2(205, -110), 52.0, 12.0],
	[Vector2(-20, -128), 52.0, 13.0], [Vector2(290, 8), 46.0, 8.0], [Vector2(70, -10), 34.0, -2.5], [Vector2(-150, 20), 30.0, 4.5],
]


func _collines(x: float, z: float, d: float) -> float:
	var m := smoothstep(8.0, 34.0, d)
	if m <= 0.0: return 0.0
	m *= smoothstep(5.0, 24.0, _dist_chemin(x, z))
	if m <= 0.0: return 0.0
	for a in ASSISES:
		var q := (Vector2(x, z) - (a[0] as Vector2)).abs() - (a[1] as Vector2)
		m *= smoothstep(7.0, 26.0, Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length())
	for a in ARRETS: m *= smoothstep(6.0, 18.0, Vector2(x, z).distance_to(a[1]))
	m *= smoothstep(20.0, 70.0, Vector2(x, z - 170.0).length() - 40.0)      # l'anse et sa plage restent basses
	var h := 0.0
	for c in COLLINES:
		var t := clampf(1.0 - Vector2(x, z).distance_to(c[0]) / c[1], 0.0, 1.0)
		var s := t * t * (3.0 - 2.0 * t)
		var cran := smoothstep(0.42, 0.50, t + 0.05 * sin(x * 0.11 + z * 0.07))      # un ressaut rocheux à mi-pente
		h += c[2] * (s * 0.68 + cran * 0.32)
	h += 0.9 * sin(x * 0.052 + 1.3) * sin(z * 0.061) + 0.5 * sin(x * 0.11 - z * 0.09)      # ondulations
	return h * m * 1.6


func _relief(x: float, z: float) -> float:
	var d := distance_cote(x, z)
	if d < 0.0:
		return lerpf(-1.2, -7.0, smoothstep(0.0, 25.0, -d))   # estran, puis fond de mer
	var hf := haut_falaise(x, z)
	# La falaise visible est un ruban sculpté (ile_falaise.gd) : le sol monte 3,5 m en retrait, caché derrière.
	var a := recul_falaise(x, z)
	var h := hf * smoothstep(a, a + 2.5, d) - 2.0 * smoothstep(0.2, 1.0, a) * (1.0 - smoothstep(a - 1.0, a, d))
	h += (1.0 - hf / 13.0) * minf(d * 0.06, 3.0) * (1.0 if hf < 2.0 else 0.0)   # plage en pente douce dans l'anse
	h += 3.0 * smoothstep(38.0, 49.0, d)                     # 1re terrasse
	h += 3.5 * smoothstep(104.0, 117.0, d)                   # 2e terrasse
	var r := Vector2(x, z).distance_to(MENEZ)
	h += 16.0 * pow(maxf(0.0, 1.0 - r / 115.0), 1.4)         # le Menez : un cône franc...
	h += 4.0 * smoothstep(31.0, 19.0, r)                     # ...et son plateau sommital de 30 m, en ressaut
	h += _collines(x, z, d)
	# Chemins : creusés de 15 cm (on les suit sans y penser).
	h -= 0.15 * (1.0 - smoothstep(2.0, 3.0, _dist_chemin(x, z)))
	return h


# Les chemins (4 m de large) : port → village → fourche ; fourche → phare le long de la falaise ouest, → le Menez,
# → la chapelle par le plateau ; fourche → anse du Nord.
const CHEMINS := [
	[Vector2(0, 160), Vector2(8, 130), Vector2(27, 98)],
	[Vector2(27, 72), Vector2(22, 30), Vector2(-15, 2)],
	[Vector2(-15, 2), Vector2(-100, 6), Vector2(-185, -12), Vector2(-238, -36), Vector2(-262, -52)],
	[Vector2(-15, 2), Vector2(-50, -36), Vector2(-74, -62)],
	[Vector2(22, 30), Vector2(105, 8), Vector2(180, -30), Vector2(231, -55)],
	[Vector2(22, 30), Vector2(48, -60), Vector2(44, -130), Vector2(44, -150)],
]
# Les arrêts entre deux repères : on s'y retourne, on y voit le repère suivant.
const ARRETS := [
	["croix", Vector2(14, 112)], ["panneau", Vector2(20, 40)], ["rocher", Vector2(-140, 0)],
	["muret", Vector2(-200, -24)], ["rocher", Vector2(-55, -40)], ["croix", Vector2(140, -10)],
	["muret", Vector2(196, -40)], ["panneau", Vector2(49.5, -100)],
]


func _dist_chemin(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := 1e9
	for ch in CHEMINS:
		for i in ch.size() - 1:
			var a: Vector2 = ch[i]; var b: Vector2 = ch[i + 1]
			var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			d = minf(d, p.distance_to(a + (b - a) * t))
	return d


func longueur_chemin(k: int) -> float:
	var l := 0.0
	for i in CHEMINS[k].size() - 1:
		l += (CHEMINS[k][i] as Vector2).distance_to(CHEMINS[k][i + 1])
	return l


## Le sol du blocage : grille de 2,5 m, couleurs plates par fonction (sable bas, roche en pente forte, chemin, herbe),
## collision en triangles à la vraie forme.
func _terrain(taille: float, pas: float) -> void:
	var N := int(taille / pas) + 1
	var o := -taille / 2.0
	var h := PackedFloat32Array(); h.resize(N * N)
	for k in N:
		for i in N:
			h[k * N + i] = hauteur(o + i * pas, o + k * pas)
	var px := PackedVector2Array(); px.resize(N * N)
	for k in N:
		for i in N:
			var p := Vector2(o + i * pas, o + k * pas)
			px[k * N + i] = p
			if TROU.grow(4.0).has_point(p): continue
			var d := distance_cote(p.x, p.y)
			var rc := recul_falaise(p.x, p.y)
			d -= rc
			if d > -1.3 and d < 3.8 and distance_cote(p.x, p.y) < 9.0:
				var e := 0.4
				var g := Vector2(distance_cote(p.x + e, p.y) - distance_cote(p.x - e, p.y), distance_cote(p.x, p.y + e) - distance_cote(p.x, p.y - e))
				if g.length() > 0.2:
					var q := p + g.normalized() * ((0.0 if d < 1.25 else 2.5) - d)
					q += Vector2(sin(q.y * 0.23 + q.x * 0.11), cos(q.x * 0.19)) * 0.0
					px[k * N + i] = q
					h[k * N + i] = hauteur(q.x, q.y) if d >= 1.25 else (-1.2 if rc < 0.3 else minf(hauteur(q.x, q.y), -1.0))
	_h = h; _N = N; _pas = pas; _o = o
	# Sommets partagés, couleur par sommet : les zones se fondent sur un pas de grille (pas d'escaliers de cases).
	var v := PackedVector3Array(); var nrm := PackedVector3Array(); var col := PackedColorArray(); var idx := PackedInt32Array()
	v.resize(N * N); nrm.resize(N * N); col.resize(N * N)
	for k in N:
		for i in N:
			var x := px[k * N + i].x; var z := px[k * N + i].y; var y := h[k * N + i]
			var n := Vector3(h[k * N + maxi(i - 1, 0)] - h[k * N + mini(i + 1, N - 1)], 2.0 * pas,
				h[maxi(k - 1, 0) * N + i] - h[mini(k + 1, N - 1) * N + i]).normalized()
			var dp := (Vector2(x, z) - PLACE).abs() - Vector2(12.0, 11.0)
			var c := Color(1.0 - smoothstep(2.0, 4.2, y) if haut_falaise(x, z) < 3.0 else 0.0, 1.0 - smoothstep(-1.0, 1.5, maxf(dp.x, dp.y)), 0.0)
			v[k * N + i] = Vector3(x, y, z); nrm[k * N + i] = n; col[k * N + i] = c
	for k in N - 1:
		for i in N - 1:
			var a := k * N + i
			if TROU.has_point(Vector2(o + (i + 0.5) * pas, o + (k + 0.5) * pas)):
				continue
			idx.append_array([a, a + 1, a + N + 1, a, a + N + 1, a + N])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nrm; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new(); mi.name = "Sol"; mi.mesh = am
	# Peint par zones, au pixel (terrain_peint.gdshader).
	var sm := ShaderMaterial.new(); sm.shader = load("res://iles/terrain_peint.gdshader")
	var seg := PackedVector4Array()
	for c in CHEMINS:
		for q in c.size() - 1: seg.append(Vector4(c[q].x, c[q].y, c[q + 1].x, c[q + 1].y))
	sm.set_shader_parameter("nb_segments", seg.size())
	seg.resize(32)
	sm.set_shader_parameter("segments", seg)
	mat_sol = sm
	mi.set_meta("navigx_garder", true)
	mi.material_override = sm
	# Dessiné par carrés de 95 m (hors champ : pas dessiné, ni dans les ombres) ; la collision reste d'un bloc.
	var C := 38
	for ck in range(0, N - 1, C):
		for ci in range(0, N - 1, C):
			var id2 := PackedInt32Array(); var corr := {}; var v2 := PackedVector3Array(); var n2 := PackedVector3Array(); var c2 := PackedColorArray()
			var haut := -99.0
			for k in range(ck, mini(ck + C, N - 1)):
				for i in range(ci, mini(ci + C, N - 1)):
					if TROU.has_point(Vector2(o + (i + 0.5) * pas, o + (k + 0.5) * pas)): continue
					var a := k * N + i
					for q in [a, a + 1, a + N + 1, a, a + N + 1, a + N]:
						if not corr.has(q):
							corr[q] = v2.size(); v2.append(v[q]); n2.append(nrm[q]); c2.append(col[q]); haut = maxf(haut, v[q].y)
						id2.append(corr[q])
			if id2.is_empty(): continue
			var ar2 := []; ar2.resize(Mesh.ARRAY_MAX)
			ar2[Mesh.ARRAY_VERTEX] = v2; ar2[Mesh.ARRAY_NORMAL] = n2; ar2[Mesh.ARRAY_COLOR] = c2; ar2[Mesh.ARRAY_INDEX] = id2
			var m2 := ArrayMesh.new(); m2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar2)
			var mc := MeshInstance3D.new(); mc.name = "Sol_%d_%d" % [ci, ck]; mc.mesh = m2; mc.material_override = sm
			mc.set_meta("navigx_garder", true)
			# le sol reçoit les ombres sans en porter : son ombre sur lui-même dessinait de grands bords droits
			mc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mc)
	IleFalaise.poser(self)
	var sb := StaticBody3D.new(); sb.name = "SolCollision"
	var cs := CollisionShape3D.new(); cs.shape = am.create_trimesh_shape()
	sb.add_child(cs); add_child(sb)


func chemin(x: float, z: float) -> float:
	return 1.0 - smoothstep(1.6, 2.6, _dist_chemin(x, z))


func _arrets() -> void:
	for a in ARRETS:
		var p: Vector2 = a[1]
		var y := hauteur(p.x, p.y)
		match a[0]:
			"croix":
				_boite("Croix", Vector3(p.x, y + 1.6, p.y), Vector3(0.35, 3.2, 0.35), C_BATI)
				_boite("CroixBras", Vector3(p.x, y + 2.4, p.y), Vector3(1.6, 0.3, 0.3), C_BATI)
				_boite("CroixSocle", Vector3(p.x, y + 0.3, p.y), Vector3(1.4, 0.6, 1.4), C_BATI)
			"panneau":
				_boite("PanneauPoteau", Vector3(p.x, y + 1.1, p.y), Vector3(0.2, 2.2, 0.2), C_BATI)
				_boite("Panneau", Vector3(p.x, y + 2.0, p.y + 0.15), Vector3(1.4, 0.5, 0.08), Color(0.6, 0.45, 0.3))
			"muret":
				_boite("Muret", Vector3(p.x, y + 0.55, p.y), Vector3(8.0, 1.1, 0.7), C_ROCHE)
			"rocher":
				var ro := KitRoche.rocher("arret", 900 + int(p.x))
				add_child(ro); ro.global_position = Vector3(p.x + 4.0, y - 0.3, p.y); ro.scale = Vector3.ONE * 2.2


var _plats := {}


func _mat_plat(couleur: Color) -> ShaderMaterial:
	if not _plats.has(couleur):
		var sm := ShaderMaterial.new(); var sh := Shader.new()
		sh.code = "shader_type spatial;
uniform vec3 c : source_color;
void fragment() { ALBEDO = c; ROUGHNESS = 1.0; SPECULAR = 0.2; }
"
		sm.shader = sh; sm.set_shader_parameter("c", Color(couleur.r, couleur.g, couleur.b))
		_plats[couleur] = sm
	return _plats[couleur]


func _boite(nom: String, centre: Vector3, taille: Vector3, couleur := GRIS) -> StaticBody3D:
	var sb := StaticBody3D.new(); sb.name = nom
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = taille; mi.mesh = bm
	mi.material_override = _mat_plat(couleur)
	sb.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = taille; cs.shape = sh
	sb.add_child(cs)
	add_child(sb)
	sb.position = centre
	sb.set_meta("navigx_solide", 1.0)
	return sb


func _cylindre(nom: String, centre: Vector3, rayon: float, haut: float, couleur := GRIS) -> StaticBody3D:
	var sb := StaticBody3D.new(); sb.name = nom
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = rayon; cm.bottom_radius = rayon * 1.08
	cm.height = haut; cm.radial_segments = 24; mi.mesh = cm
	mi.material_override = _mat_plat(couleur)
	sb.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = rayon; sh.height = haut; cs.shape = sh
	sb.add_child(cs)
	add_child(sb)
	sb.position = centre
	return sb


var _h := PackedFloat32Array()
var _N := 0
var _pas := 1.0
var _o := 0.0


## Hauteur du sol lue dans la grille (rapide, pour semer).
func sol_vite(x: float, z: float) -> float:
	var fx := clampf((x - _o) / _pas, 0, _N - 2); var fz := clampf((z - _o) / _pas, 0, _N - 2)
	var i := int(fx); var k := int(fz)
	return lerpf(lerpf(_h[k * _N + i], _h[k * _N + i + 1], fx - i), lerpf(_h[(k + 1) * _N + i], _h[(k + 1) * _N + i + 1], fx - i), fz - k)


func pente_vite(x: float, z: float) -> float:
	return Vector2(sol_vite(x + 1.5, z) - sol_vite(x - 1.5, z), sol_vite(x, z + 1.5) - sol_vite(x, z - 1.5)).length() / 3.0


func _sol(x: float, z: float) -> float:
	return maxf(hauteur(x, z), 0.0)


func _batiments() -> void:
	# Le port : quai de 70 × 4,5 m, ponton flottant de 4 × 6 m pour le canot.
	# Le port, bâti dans Blender : quai de 70 m, chaussée en pente, escalier d'embarquement et passerelle.
	port = KitBatiment.poser(self, "port_complet", Vector3(0, 0, 175))

	# Le village des goémoniers : 4 cabanes du kit (8 × 10 m dedans), portes vers la place de 25 m.
	for c in CABANES:
		var p: Vector2 = c[0]
		var o := Vector3(-c[3].x, 0, c[3].y).rotated(Vector3.UP, c[1])
		var b := KitBatiment.poser(self, c[2], Vector3(p.x, niveau_assise(p) - 0.03, p.y) + o, c[1])
		b.set_meta("porte_x", c[4]); b.set_meta("foyer", c[5]); b.set_meta("lampes", c[6])
		batiments.append(b)
	# Le phare éteint et la chapelle en ruine, du kit (le sol dépasse de 3 cm le bas des murs : aucun jour).
	batiments.append(KitBatiment.poser(self, "phare_complet", Vector3(PHARE.x, niveau_assise(PHARE) - 0.03, PHARE.y)))
	var ch := Vector3(CHAPELLE.x, niveau_assise(ASSISES[0][0]) - 0.03, CHAPELLE.z)
	batiments.append(KitBatiment.poser(self, "chapelle_complete", ch))
	for l in [Vector3(24.0, -2.0, -3.0), Vector3(24.0, -2.0, -9.0), Vector3(29.2, -2.0, -6.0)]:      # la crypte est éclairée
		var lu := OmniLight3D.new(); lu.light_color = Color(1.0, 0.72, 0.42); lu.omni_range = 7.0; lu.light_energy = 1.2
		add_child(lu); lu.position = ch + l
	# L'anse du Nord : cale de 8 m de large.
	_boite("CaleNord", Vector3(44, -0.2, -168), Vector3(8, 1.2, 18), Color(0.55, 0.55, 0.53))
	# Le récif de l'Est : rochers à fleur d'eau.
	for k in 14:
		var p := Vector3(355 + randf() * 55, 0, -55 + randf() * 55)
		var ro := KitRoche.rocher("recif_%d" % k, 100 + k)
		add_child(ro)
		ro.global_position = Vector3(p.x, -0.6, p.z)
		ro.scale = Vector3.ONE * randf_range(1.5, 3.0)


func _ready() -> void:
	seed(7)
	_terrain(760.0, 2.5)
	var mer := NavigxOcean.creer(self, 0.0, "jour")
	var mo := mer.material_override as ShaderMaterial
	mo.shader = load("res://eau_large.gdshader")   # la mer du projet (tient de jour, de haut et de loin)
	mo.set_shader_parameter("rides_loin", 0.0)
	_batiments()
	_arrets()
	_lumieres_cabanes()
	objets = ObjetsPort.poser(self)
	IleNature.poser(self)
	var noms := ["port → village", "village → fourche", "fourche → phare", "fourche → Menez", "fourche → chapelle", "fourche → anse du Nord"]
	for k in CHEMINS.size():
		print("CHEMIN %-24s %4.0f m  ≈ %3.0f s à pied" % [noms[k], longueur_chemin(k), longueur_chemin(k) / 2.2])
	# Le navire amarré le long du quai.
	if ResourceLoader.exists("res://modeles/navire_peint.glb"):
		navire = NavireAmarre.poser(self, Vector3(0, 0, 175 + 2.25 + 3.8), deg_to_rad(90), 1.8)
		navire.recevoir_marches(port)
	var jour := not "--lumiere=soir" in OS.get_cmdline_user_args()      # Jacob préfère les couleurs de jour (2 déc. 2026)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captures="): jour = true
	if jour:
		get_tree().create_timer(0.7).timeout.connect(_lumiere_jour)
	get_tree().create_timer(0.8).timeout.connect(_adoucir_brume)
	joueur = NavigxJoueur.new()
	joueur.jeu = self
	add_child(joueur)
	joueur.global_position = Vector3(0, 2.0, 170)
	joueur.action = _agir
	carte = CartePapier.new(); carte.name = "Carte"; carte.joueur = joueur; add_child(carte)
	for b in batiments:
		for m in b.morceaux:
			var k := int(String(m.name).replace("carte_morceau_", "").left(1))
			m.set_meta("numero", k); CartePapier.habiller(m as MeshInstance3D, k)
	if navire != null:
		joueur.platform_floor_layers = 0      # c'est le navire qui emmène ceux qui sont à bord : pas deux fois
		joueur.platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
		navire.joueur = joueur; navire.mer = mer; navire.terre = distance_cote
	var cap := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captures="): cap = a.substr(11)
	if cap != "":
		_captures.call_deferred(cap)


## Indications au-dessus des portes et des postes ; à l'eau, on remonte à bord ou sur le quai.
func _physics_process(_delta: float) -> void:
	if joueur == null or not is_instance_valid(joueur): return
	var ind := navire.indication() if navire != null else []
	var mo := _morceau_proche()
	if mo != null: ind = ["E  prendre le morceau de carte", mo.global_position + Vector3(0, 0.45, 0)]
	if ind.is_empty():
		for b in batiments:
			var k := b.mobile_proche(joueur.global_position + Vector3(0, 0.9, 0), 2.4)
			if k >= 0:
				var n: Node3D = b.mobiles[k]["noeud"]
				ind = ["E  " + ("pousser la dalle" if b.mobiles[k]["type"] == "dalle" else ("fermer" if b.mobiles[k]["ouvert"] else "ouvrir")), joueur.global_position + Vector3(0, 2.1, 0)]
				break
	joueur.indiquer(ind[0] if not ind.is_empty() else "", ind[1] if not ind.is_empty() else Vector3.ZERO)
	if joueur.global_position.y < -1.9 and (navire == null or not navire.a_bord(joueur.global_position)) and not TROU.has_point(Vector2(joueur.global_position.x, joueur.global_position.z)):
		if hauteur(joueur.global_position.x, joueur.global_position.z) < -0.5:
			joueur.velocity = Vector3.ZERO
			var pres_navire: bool = navire != null and navire.etat != "quai" and joueur.global_position.distance_to(navire.global_position) < 60.0
			joueur.global_position = navire.to_global(Vector3(1.6, 3.3, 0.6)) if pres_navire else Vector3(0, 2.2, 174)


func _morceau_proche() -> Node3D:
	for b in batiments:
		for m in b.morceaux:
			if not m.get_meta("pris", false) and m.global_position.distance_to(joueur.global_position + Vector3(0, 0.9, 0)) < 1.7:
				return m
	return null


## Touche E : ouvre ou ferme la porte ou la dalle la plus proche (3 m).
func _agir() -> void:
	if carte.ouverte:
		carte.ouvrir(false)
		return
	var mo := _morceau_proche()
	if mo != null:
		carte.prendre(int(mo.get_meta("numero")))
		mo.visible = false; mo.set_meta("pris", true)
		return
	if navire != null and navire.agir():
		return
	for b in batiments:
		var k := b.mobile_proche(joueur.global_position + Vector3(0, 0.9, 0), 3.0)
		if k >= 0:
			b.actionner(k)
			return


## Le jour entre par les fenêtres, le feu brûle dans l'âtre (repère Blender de la cabane : x est, y vers le fond).
func _lumieres_cabanes() -> void:
	for b in batiments:
		if not b.has_meta("foyer"): continue
		var f: Vector2 = b.get_meta("foyer")
		var liste := []
		for l: Vector2 in b.get_meta("lampes"): liste.append([Vector3(l.x, l.y, 2.3), Color(0.9, 0.93, 1.0), 1.2, 6.0])
		var av := Vector2(1.0, 0.0) if b.nom_modele == "maison_longue" else Vector2(0.0, -1.0)
		liste.append([Vector3(f.x + av.x * 0.9, f.y + av.y * 0.9, 0.95), Color(1.0, 0.58, 0.26), 1.5, 6.0])
		for l in liste:
			var o := OmniLight3D.new(); var p: Vector3 = l[0]
			o.light_color = l[1]; o.light_energy = l[2]; o.omni_range = l[3]; o.omni_attenuation = 1.2
			o.distance_fade_enabled = true; o.distance_fade_begin = 30.0; o.distance_fade_length = 10.0
			o.shadow_enabled = true      # sans ombre, la lumière traversait les murs et éclairait l'herbe dehors
			b.add_child(o); o.position = Vector3(p.x, p.z, -p.y)
		var ch: Vector3 = CHEMINEES.get(b.nom_modele, Vector3.ZERO)
		if ch != Vector3.ZERO: b.add_child(_fumee(Vector3(ch.x, ch.z, -ch.y)))
		if b.nom_modele == "maison_longue":      # la lanterne de la porte
			var la := OmniLight3D.new(); la.light_color = Color(1.0, 0.7, 0.36); la.light_energy = 1.0; la.omni_range = 5.0
			la.distance_fade_enabled = true; la.distance_fade_begin = 45.0; la.distance_fade_length = 10.0
			b.add_child(la); la.position = Vector3(7.45, 2.05, 1.3)
		b.add_child(_flammes(Vector3(f.x + av.x * 0.02, 0.28, -(f.y + av.y * 0.02))))


## Sommet des cheminées (repère Blender de la maison).
const CHEMINEES := {"maison_longue": Vector3(-1.25, 2.95, 10.3), "maison_ell": Vector3(4.15, 4.5, 10.2), "maison_etage": Vector3(6.1, 8.15, 11.2), "maison_trapue": Vector3(3.35, 7.5, 8.0)}


## Fumée : bouffées douces, emportées vers l'est, peu nombreuses.
func _fumee(p: Vector3) -> CPUParticles3D:
	var f := CPUParticles3D.new(); f.name = "Fumee"
	var q := QuadMesh.new(); q.size = Vector2(1.2, 1.2)
	var m := ShaderMaterial.new(); var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() { float d = length(UV - 0.5) * 2.0; ALBEDO = vec3(0.80, 0.70, 0.68); ALPHA = smoothstep(1.0, 0.15, d) * 0.34 * COLOR.a; }"
	m.shader = sh; q.material = m; f.mesh = q
	f.amount = 22; f.lifetime = 7.0; f.preprocess = 7.0; f.local_coords = false
	f.direction = Vector3(0.35, 1, 0.1); f.spread = 9.0; f.initial_velocity_min = 0.55; f.initial_velocity_max = 0.85; f.gravity = Vector3(0.09, 0.02, 0.03)
	var c := Curve.new(); c.max_value = 2.2; c.add_point(Vector2(0, 0.35)); c.add_point(Vector2(1, 2.2)); f.scale_amount_curve = c
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.0)); g.set_color(1, Color(1, 1, 1, 0.0)); g.add_point(0.12, Color(1, 1, 1, 1)); f.color_ramp = g
	f.visibility_range_end = 220.0; f.set_meta("navigx_garder", true)
	f.position = p
	return f


## Feu peint : trois nappes croisées, langues qui montent (bruit qui défile), trois teintes franches, braises au pied.
func _flammes(p: Vector3) -> Node3D:
	var n := Node3D.new(); n.name = "Feu"
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled;
uniform float g;
float h(vec2 q) { return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5); }
float b(vec2 q) { vec2 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
 vec2 u = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
 float t = TIME * 1.7 + g * 5.0;
 float n = b(vec2(u.x * 3.0 + g * 9.0, u.y * 2.6 - t * 1.6)) * 0.65 + b(vec2(u.x * 7.0, u.y * 6.0 - t * 3.1)) * 0.35;
 float forme = (1.0 - u.x * u.x) * 1.15 - u.y * (0.85 + 0.35 * abs(u.x)) - (1.0 - n) * 0.75 + 0.22;
 if (forme < 0.0) discard;
 vec3 c = forme > 0.42 ? vec3(1.0, 0.86, 0.45) : (forme > 0.17 ? vec3(1.0, 0.55, 0.12) : vec3(0.85, 0.2, 0.04));
 ALBEDO = c; }"
	for k in 3:
		var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("g", float(k) * 0.37)
		var q := QuadMesh.new(); q.size = Vector2(0.95 - 0.12 * k, 0.72 - 0.1 * k)
		var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = m
		mi.position = Vector3(0.1 * (k - 1), q.size.y / 2.0, 0.07 * (k - 1)); mi.rotation.y = 0.5 * (k - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.set_meta("navigx_garder", true)
		n.add_child(mi)
	n.position = p
	return n


## La brume du style noyait le phare et le village à 100 m : ici on la garde pour le grand large.
func _adoucir_brume() -> void:
	for n in find_children("*", "WorldEnvironment", true, false):
		var e := (n as WorldEnvironment).environment
		e.fog_depth_begin = 120.0; e.fog_depth_curve = 1.1; e.fog_density = 0.75
		e.volumetric_fog_density *= 0.35


## Lumière de jour neutre (le style du projet impose le soir) : pour juger le blocage.
func _lumiere_jour() -> void:
	RenderingServer.global_shader_parameter_set("ombre_jour", 1.0)
	RenderingServer.global_shader_parameter_set("lueur_fenetres", 0.12)      # le jour, la lampe se devine à peine
	for n in find_children("*", "DirectionalLight3D", true, false):
		var l := n as DirectionalLight3D
		if l.has_meta("navigx_pas_soleil"): continue
		l.light_color = Color(1.0, 0.93, 0.78); l.light_energy = 1.5; l.rotation_degrees = Vector3(-40, 118, 0)      # du côté des façades du village : soleil chaud, ombre bleue
	for n in find_children("*", "WorldEnvironment", true, false):
		var e := (n as WorldEnvironment).environment
		var ciel := Sky.new(); var m := ShaderMaterial.new(); m.shader = load("res://iles/ciel_jour.gdshader")
		ciel.sky_material = m
		e.background_mode = Environment.BG_SKY; e.sky = ciel
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 1.0      # façades à l'ombre lisibles, comme sur les captures de jour que Jacob préfère
		e.fog_enabled = false; e.volumetric_fog_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR; e.adjustment_enabled = true; e.adjustment_color_correction = null; e.adjustment_saturation = 1.12; e.adjustment_contrast = 1.06; e.adjustment_brightness = 1.0


func _captures(dossier: String) -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	var cam := Camera3D.new(); add_child(cam); cam.make_current(); cam.far = 3000.0
	var vues := {
		"1_port": [Vector3(30, 14, 230), Vector3(0, 2, 160)],
		"2_village": [Vector3(70, 22, 140), Vector3(27, 3, 85)],
		"3_phare": [Vector3(-215, 25, -10), Vector3(-270, 15, -55)],
		"4_chapelle": [Vector3(205, 20, -10), Vector3(245, 6, -55)],
		"5_menez": [Vector3(-80, 40, -40), Vector3(150, 10, -60)],
		"6_ensemble": [Vector3(420, 180, 420), Vector3(0, 0, 0)],
		"8_quai_lignes_de_vue": [Vector3(0, 3.6, 172), Vector3(0, 12, 0)],
		"9_falaises_ouest": [Vector3(-380, 30, 40), Vector3(-280, 5, -50)],
	}
	await get_tree().create_timer(2.0).timeout
	for nom in vues:
		cam.global_position = vues[nom][0]; cam.look_at(vues[nom][1])
		cam.fov = 78.0 if nom.begins_with("8_") else 60.0
		for i in 6: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(dossier.path_join("enez_hir_%s.png" % nom))
		print("CAPTURE ", nom)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 720.0
	cam.global_position = Vector3(0, 400, 0); cam.rotation_degrees = Vector3(-90, 0, 0)
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(dossier.path_join("enez_hir_7_dessus.png"))
	print("CAPTURE dessus")
	get_tree().quit()
