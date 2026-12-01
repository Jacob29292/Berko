# Kit Navigx — la pierre construite en code : blocs aux arêtes cassées (mousse au pied possible), murs, planchers ronds,
# et une tour de phare complète (creuse, escalier à vis, salle, balcon, lanterne).
# Le kit de pierre : un phare CREUX bâti bloc par bloc (on y entre et on monte jusqu'à la lampe).
# Rangées de pierres taillées un peu irrégulières, bandes rouges et blanches, une porte, des meurtrières,
# un escalier en colimaçon autour d'un pilier, un palier sous la lanterne vitrée, un toit conique vert.
#   var p := KitPierre.phare(13.0)   → Node3D, origine = centre du pied, au sol ; meta « lampe » = position de la lampe
class_name KitPierre
extends RefCounted

const ROUGE := Color(0.62, 0.17, 0.14)
const BLANC := Color(0.86, 0.83, 0.76)
const PIERRE := Color(0.5, 0.49, 0.46)
const CUIVRE := Color(0.25, 0.48, 0.4)
const BOIS := Color(0.36, 0.25, 0.16)

static var _mats := {}


static func _mat(c: Color) -> StandardMaterial3D:
	var cle := c.to_html()
	if not _mats.has(cle):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.95
		_mats[cle] = m
	return _mats[cle]


static var _biseau: ArrayMesh


## Une boîte de 1 x 1 x 1 aux arêtes biseautées (chanfrein de 12 %) : une pierre taillée, pas un cube net.
## Mise à l'échelle par pierre (le chanfrein s'étire un peu, ça ne se voit pas).
static func _boite_biseautee() -> ArrayMesh:
	if _biseau != null:
		return _biseau
	var h := 0.5; var c := 0.12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(sx: float, sy: float, sz: float, plein: int) -> Vector3:
		# plein = l'axe qui va jusqu'au bord ; les deux autres sont rentrés du chanfrein.
		return Vector3(sx * (h if plein == 0 else h - c), sy * (h if plein == 1 else h - c), sz * (h if plein == 2 else h - c))
	var tri := func(a: Vector3, b: Vector3, d: Vector3) -> void:
		var nrm := (b - a).cross(d - a).normalized()
		if nrm.dot((a + b + d) / 3.0) < 0.0:
			var t := b; b = d; d = t
			nrm = -nrm
		# Godot : les faces avant tournent dans le sens des aiguilles d'une montre (vues de dehors) : on émet a, d, b.
		st.set_normal(nrm); st.add_vertex(a); st.set_normal(nrm); st.add_vertex(d); st.set_normal(nrm); st.add_vertex(b)
	var quad := func(a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
		tri.call(a, b, d); tri.call(a, d, e)
	# 6 faces.
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var q := []
			for u in [-1.0, 1.0]:
				for v in [-1.0, 1.0]:
					var s3 := [0.0, 0.0, 0.0]; s3[ax] = sg
					var o1 := (ax + 1) % 3; var o2 := (ax + 2) % 3
					s3[o1] = u; s3[o2] = v
					q.append(pt.call(s3[0], s3[1], s3[2], ax))
			quad.call(q[0], q[1], q[3], q[2])
	# 12 arêtes.
	for ax in 3:
		var o1 := (ax + 1) % 3; var o2 := (ax + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var q := []
				for sl in [-1.0, 1.0]:
					var a3 := [0.0, 0.0, 0.0]; a3[ax] = sl; a3[o1] = s1; a3[o2] = s2
					q.append(pt.call(a3[0], a3[1], a3[2], o1))
					q.append(pt.call(a3[0], a3[1], a3[2], o2))
				quad.call(q[0], q[1], q[3], q[2])
	# 8 coins.
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				tri.call(pt.call(sx, sy, sz, 0), pt.call(sx, sy, sz, 1), pt.call(sx, sy, sz, 2))
	_biseau = st.commit()
	return _biseau


static var _mats_bloc := {}


## Le matériau d'un bloc : grain peint, dessous dans l'ombre, mousse sur les pierres (pas sur le bois ni le métal).
static func _mat_bloc(c: Color, force_pierre := false, pied := false) -> Material:
	# Pierre (peu saturée) : mousse, pas de veinage ; bois (brun saturé) : veinage ; métal sombre : ni l'un ni l'autre.
	# force_pierre : une pierre chaude (ocre saturé) reste de la pierre (le socle du phare passait pour du bois).
	var pierre := force_pierre or (c.s < 0.4 and c.v > 0.25)
	var bois := not force_pierre and c.s >= 0.4 and c.h < 0.15
	var m := KitBois.mat_peint(c, 1.0 if bois else 0.0, 1.0 if pierre else 0.0)
	if pied:
		# Mousse au pied (bas de la pierre, côté sol) : un matériau à part (les autres ne la portent pas).
		m = m.duplicate()
		m.set_shader_parameter("mousse_pied", 1.0)
	return m


static var _blocs := {}


## Le maillage d'un bloc à sa vraie taille : le biseau est en centimètres (arête un peu cassée), pas étiré.
static func _maillage_bloc(taille: Vector3, casse := 1.0) -> ArrayMesh:
	var cle := "%d_%d_%d_%d" % [roundi(taille.x * 50.0), roundi(taille.y * 50.0), roundi(taille.z * 50.0), roundi(casse * 10.0)]
	if not _blocs.has(cle):
		var t := Vector3(roundi(taille.x * 50.0), roundi(taille.y * 50.0), roundi(taille.z * 50.0)) / 50.0
		t = t.max(Vector3(0.02, 0.02, 0.02))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ch := clampf(minf(t.x, minf(t.y, t.z)) * 0.14 * casse, 0.012, 0.07 * casse)
		KitBois.boite(st, Transform3D.IDENTITY, t, Color.WHITE, ch, 0.22)
		_blocs[cle] = st.commit()
	return _blocs[cle]


static func _bloc(parent: Node3D, taille: Vector3, ou: Vector3, angle: float, c: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _maillage_bloc(taille)
	mi.material_override = _mat_bloc(c)
	mi.position = ou
	mi.rotation.y = angle
	parent.add_child(mi)


## Un bloc posé par une transformation complète (penché le long d'une pente, par exemple).
static func _bloc_xf(parent: Node3D, taille: Vector3, xf: Transform3D, c: Color, casse := 1.35) -> void:
	# casse : arêtes un peu cassées par défaut (2e passe : les dalles et blocs posés faisaient des boîtes nettes).
	var mi := MeshInstance3D.new()
	mi.mesh = _maillage_bloc(taille, casse)
	mi.transform = xf
	mi.material_override = _mat_bloc(c)
	parent.add_child(mi)


static func _collision_box(parent: Node3D, taille: Vector3, ou: Vector3, angle: float) -> void:
	var c := StaticBody3D.new()
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = taille
	f.shape = b
	c.add_child(f)
	c.position = ou
	c.rotation.y = angle
	parent.add_child(c)




## Le panneau courbe d'un mur cylindrique (faces dehors et dedans), de l'angle a0 à a1, de y0 à y1, avec des trous.
## trous : Array de [angle_centre, demi_angle, y_bas, y_haut]. UV = (longueur le long du mur, hauteur).
static func _panneau(st: SurfaceTool, rayon: float, ep: float, a0: float, a1: float, y0: float, y1: float, trous: Array) -> void:
	var cols := maxi(4, int((a1 - a0) * rayon / 0.6))
	var lignes := maxi(1, int(ceil((y1 - y0) / 0.5)))
	for ci in cols:
		var aa := lerpf(a0, a1, float(ci) / cols); var ab := lerpf(a0, a1, float(ci + 1) / cols)
		for li in lignes:
			var ya := lerpf(y0, y1, float(li) / lignes); var yb := lerpf(y0, y1, float(li + 1) / lignes)
			var am := (aa + ab) / 2.0; var ym := (ya + yb) / 2.0
			var dans_trou := false
			for t in trous:
				if absf(wrapf(am - float(t[0]), -PI, PI)) < float(t[1]) and ym > float(t[2]) and ym < float(t[3]):
					dans_trou = true
			if dans_trou:
				continue
			for face in [[rayon, 1.0], [rayon - ep, 0.0]]:
				var rf: float = face[0]
				var col := Color(face[1], 0, 0)
				var p00 := Vector3(sin(aa) * rf, ya, cos(aa) * rf); var p10 := Vector3(sin(ab) * rf, ya, cos(ab) * rf)
				var p01 := Vector3(sin(aa) * rf, yb, cos(aa) * rf); var p11 := Vector3(sin(ab) * rf, yb, cos(ab) * rf)
				var u0 := aa * rayon; var u1 := ab * rayon
				var sg := 1.0 if face[1] > 0.5 else -1.0
				var na := Vector3(sin(aa), 0, cos(aa)) * sg; var nb := Vector3(sin(ab), 0, cos(ab)) * sg
				var tri := [[p00, na, Vector2(u0, ya)], [p10, nb, Vector2(u1, ya)], [p11, nb, Vector2(u1, yb)], [p00, na, Vector2(u0, ya)], [p11, nb, Vector2(u1, yb)], [p01, na, Vector2(u0, yb)]]
				if face[1] > 0.5:
					tri = [tri[0], tri[2], tri[1], tri[3], tri[5], tri[4]]
				for v in tri:
					st.set_color(col); st.set_normal(v[1]); st.set_uv(v[2]); st.add_vertex(v[0])


## Un plancher (ou plafond) rond de rayon r_out à la hauteur y (dessus), épaisseur e, en 36 parts, visuel + collision.
## trou = (angle début, angle fin, rayon intérieur de la trémie, -) : la bande [rayon, r_out] y reste ouverte.
static func _plancher_rond(parent: Node3D, r_out: float, y: float, e: float, c: Color, trou := Vector4(0, 0, 0, 0), visuel := true) -> void:
	var secteurs := 36
	for i in secteurs:
		var a := (i + 0.5) / secteurs * TAU
		var dans := trou.y > trou.x and absf(wrapf(a - (trou.x + trou.y) / 2.0, -PI, PI)) < (trou.y - trou.x) / 2.0
		var bandes := []
		if trou.z > 0.0:
			bandes.append([0.0, trou.z])
			if not dans:
				bandes.append([trou.z, r_out])
		else:
			bandes.append([0.0, r_out])
		for bd in bandes:
			var r0: float = bd[0]; var r1: float = bd[1]
			var rm := (r0 + r1) / 2.0
			var larg := TAU * r1 / secteurs + 0.06
			var ou := Vector3(sin(a) * rm, y - e / 2.0, cos(a) * rm)
			if visuel:
				_bloc(parent, Vector3(larg, e, r1 - r0 + 0.04), ou, a, c.darkened(0.04 * float(i % 3)))
			_collision_box(parent, Vector3(larg, e, r1 - r0 + 0.04), ou, a)


## Le phare, à l'échelle « 3e personne » (environ 1,5 fois le vrai) : on y entre et on y vit.
## hauteur : sol de la salle du gardien (m) ; rayon : rayon extérieur. La porte regarde vers +Z.
## Dedans : un grand vide central, un escalier de 1,8 m de large collé au mur avec une rambarde, la salle du gardien
## en haut (plafond 4 m, vrai plafond à poutres), une porte de 2 m sur le balcon (2 m de large), la lanterne au-dessus.
static func phare(hauteur := 16.0, rayon := 5.2, graine := 7) -> Node3D:
	var n := Node3D.new()
	n.name = "Phare"
	var r := RandomNumberGenerator.new(); r.seed = graine
	var ep := 1.0          # un mur de phare d'un mètre : on voit son épaisseur dans la porte et les meurtrières
	var interieur := rayon - ep
	var largeur_esc := 1.8
	var r_esc := interieur - largeur_esc
	var h_salle := 4.0
	var porte_l := 2.0; var porte_h := 3.0
	var mat_mur := ShaderMaterial.new()
	mat_mur.shader = load("res://navigx/navigx_phare_mur.gdshader")
	mat_mur.set_shader_parameter("hauteur_bande", 3.2)
	var marche_h := 0.2
	var marches := int(hauteur / marche_h)
	var giron := 0.38
	var r_mi := (r_esc + interieur) / 2.0
	var da := giron / r_mi
	var a0 := PI
	var a_fin := a0 + marches * da
	# Le mur, du sol au plafond de la salle. Trous : porte d'entrée, porte du balcon, meurtrières le long de l'escalier.
	var haut_mur := hauteur + h_salle
	var trous := [[0.0, porte_l / 2.0 / interieur, -1.0, porte_h], [0.0, porte_l / 2.0 / interieur, hauteur, hauteur + porte_h]]
	for k in 5:
		var y := 2.5 + k * (hauteur - 3.0) / 5.0
		var a := a0 + (y / hauteur) * marches * da + 0.4
		trous.append([a, 0.42 / rayon, y, y + 1.3])
	for k in range(2, trous.size()):
		var t: Array = trous[k]
		var ac: float = t[0]; var ha: float = t[1]; var y0: float = t[2]; var y1: float = t[3]
		var rm := rayon - ep / 2.0
		for sg in [-1.0, 1.0]:
			var aa: float = ac + sg * (ha + 0.06 / rayon)
			_bloc(n, Vector3(0.14, y1 - y0 + 0.06, ep - 0.04), Vector3(sin(aa) * (rm + 0.02), (y0 + y1) / 2.0, cos(aa) * (rm + 0.02)), aa, Color(0.55, 0.5, 0.43).darkened(r.randf_range(0.0, 0.15)))
		var larg := 2.0 * ha * rayon
		_bloc(n, Vector3(larg + 0.45, 0.2, ep + 0.25), Vector3(sin(ac) * (rm + 0.15), y0 - 0.06, cos(ac) * (rm + 0.15)), ac, Color(0.6, 0.55, 0.47))
		_bloc(n, Vector3(larg + 0.55, 0.3, ep - 0.04), Vector3(sin(ac) * (rm + 0.04), y1 + 0.12, cos(ac) * (rm + 0.04)), ac, Color(0.52, 0.47, 0.41))
	# Les ouvertures pour le shader (éclats de l'enduit autour, coulures dessous).
	var ouv := []
	for t in trous:
		if ouv.size() < 8:
			ouv.append(Vector4(wrapf(float(t[0]), 0.0, TAU) * rayon, float(t[1]) * rayon, maxf(float(t[2]), 0.0), float(t[3])))
	mat_mur.set_shader_parameter("ouvertures", PackedVector4Array(ouv))
	mat_mur.set_shader_parameter("nb_ouvertures", ouv.size())
	mat_mur.set_shader_parameter("tour", TAU * rayon)
	mat_mur.set_shader_parameter("rouge", Color(0.78, 0.22, 0.14))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_panneau(st, rayon, ep, 0.0, TAU, 0.0, haut_mur, trous)
	var mur := MeshInstance3D.new()
	mur.mesh = st.commit()
	mur.material_override = mat_mur
	mur.set_meta("navigx_garder", true)
	n.add_child(mur)
	for i in 40:
		var a := (i + 0.5) / 40.0 * TAU
		var x := sin(a) * (rayon - ep / 2.0); var z := cos(a) * (rayon - ep / 2.0)
		var larg := TAU * rayon / 40.0 + 0.1
		if absf(x) < porte_l / 2.0 + 0.25 and z > 0.0:
			_collision_box(n, Vector3(larg, hauteur - porte_h, ep), Vector3(x, porte_h + (hauteur - porte_h) / 2.0, z), a)
			_collision_box(n, Vector3(larg, h_salle - porte_h, ep), Vector3(x, hauteur + porte_h + (h_salle - porte_h) / 2.0, z), a)
		else:
			_collision_box(n, Vector3(larg, haut_mur, ep), Vector3(x, haut_mur / 2.0, z), a)
	# Encadrement des portes (2e passe, critique du testeur : « boîtes grises plates ») : des pierres de taille
	# chaudes empilées, une sur deux plus large (harpage), arêtes cassées ; un linteau en trois pierres avec une clé.
	var pierre_porte := Color(0.66, 0.58, 0.47)
	for y0 in [0.0, hauteur]:
		for s in [-1.0, 1.0]:
			var y_b: float = y0
			var k := 0
			while y_b < y0 + porte_h + 0.05:
				# Pierres de taille (revue DA 3 : arrondies, elles faisaient des « pilules ») : 2-3 tailles fixes, faces planes et
				# alignées, arêtes vives (un bloc sur quatre a un coin éclaté), joints fins où l'on voit le mortier derrière.
				var hb := minf([0.32, 0.4, 0.48][r.randi() % 3], y0 + porte_h + 0.1 - y_b)
				var lb: float = ([0.46, 0.38][r.randi() % 2] if k % 2 == 0 else [0.28, 0.22][r.randi() % 2])   # harpage : long / court
				var tb := Vector3(lb, hb - 0.025, ep + 0.1)
				var mi_b := MeshInstance3D.new()
				mi_b.mesh = _maillage_bloc(tb, 1.5 if r.randf() < 0.25 else 0.5)
				mi_b.position = Vector3(s * (porte_l / 2.0 + lb / 2.0 - 0.03), y_b + hb / 2.0, rayon - ep / 2.0 + r.randf_range(-0.01, 0.01))
				mi_b.rotation = Vector3(0.0, 0.0, r.randf_range(-0.015, 0.015))
				var ton_p := pierre_porte.darkened(r.randf_range(-0.04, 0.16))
				ton_p = ton_p.lerp(Color(0.52, 0.53, 0.52), r.randf_range(0.0, 0.3)) if r.randf() < 0.35 else ton_p
				mi_b.material_override = _mat_bloc(ton_p, true, y0 == 0.0 and k == 0)
				n.add_child(mi_b)
				y_b += hb
				k += 1
			_collision_box(n, Vector3(0.3, porte_h + 0.1, ep + 0.14), Vector3(s * (porte_l / 2.0 + 0.12), y0 + (porte_h + 0.1) / 2.0, rayon - ep / 2.0), 0.0)
			# Le mortier entre les pierres (gris clair, en retrait de 2 cm) : on le voit dans les joints.
			var mo := MeshInstance3D.new()
			mo.mesh = _maillage_bloc(Vector3(0.2, porte_h + 0.05, ep + 0.06), 0.3)   # seulement derrière la largeur commune des pierres
			mo.position = Vector3(s * (porte_l / 2.0 + 0.08), y0 + (porte_h + 0.05) / 2.0, rayon - ep / 2.0)
			mo.material_override = _mat_bloc(Color(0.6, 0.57, 0.52), true)
			n.add_child(mo)
		for k in 5:
			var lx: float = [-1.05, -0.55, 0.0, 0.55, 1.05][k]
			var lt := Vector3(0.48 if k != 2 else 0.42, 0.38 if k != 2 else 0.48, ep + 0.14)
			var mi_l := MeshInstance3D.new()
			mi_l.mesh = _maillage_bloc(lt + Vector3(-0.02, -0.02, 0.0), 1.5 if k == 4 else 0.5)   # pierres de taille, un coin éclaté
			mi_l.position = Vector3(lx, y0 + porte_h + 0.17 + (0.05 if k == 2 else 0.0), rayon - ep / 2.0)
			mi_l.rotation.z = r.randf_range(-0.012, 0.012)
			mi_l.material_override = _mat_bloc(pierre_porte.darkened(r.randf_range(0.0, 0.12)), true)
			n.add_child(mi_l)
	# Le battant de la porte d'entrée, en planches avec deux pentures de fer, ouvert contre le mur intérieur.
	var sbat := KitBois._lot()
	for k in 4:
		KitBois.boite(sbat, Transform3D(Basis(), Vector3(0.25 + k * 0.5, porte_h / 2.0, 0)), Vector3(0.48, porte_h - 0.08, 0.08), BOIS.lightened(0.12).darkened(0.06 * (k % 2)), 0.015, 0.25)
	for yk in [0.5, porte_h - 0.55]:
		KitBois.boite(sbat, Transform3D(Basis(), Vector3(0.85, yk, 0.06)), Vector3(1.6, 0.09, 0.025), Color(0.16, 0.15, 0.14), 0.008, 0.0)
	var battant := Node3D.new(); battant.name = "BattantPorte"
	KitBois._fermer(battant, sbat, "Battant")
	# Charnière à gauche (vu du dehors), le battant s'ouvre vers l'intérieur et se plaque contre le mur.
	battant.position = Vector3(-porte_l / 2.0 + 0.02, 0.04, rayon - ep - 0.05)
	battant.rotation.y = deg_to_rad(165.0)   # plaqué contre le mur intérieur (à 96°, il barrait la vue en entrant)
	n.add_child(battant)
	for assise in 2:
		var nb_s := 30 if assise == 0 else 34
		var dec := 0.0 if assise == 0 else 0.5
		for i in nb_s:
			var a := (i + 0.5 + dec) / nb_s * TAU
			if absf(sin(a) * rayon) < porte_l / 2.0 + 0.35 and cos(a) > 0.0:
				continue
			var av := 0.6 if assise == 0 else 0.32
			var hs: float = ([1.12, 1.24] if assise == 0 else [0.5, 0.58])[r.randi() % 2]   # 2 hauteurs par assise
			var y := (-0.3 + hs / 2.0) if assise == 0 else (0.88 + hs / 2.0)
			var ton := Color(0.64, 0.55, 0.43).darkened(r.randf_range(0.0, 0.2))
			var tirage := r.randf()
			if tirage < 0.3:
				ton = ton.lerp(Color(0.7, 0.54, 0.36), r.randf_range(0.3, 0.6))      # plus chaude
			elif tirage < 0.55:
				ton = ton.lerp(Color(0.52, 0.53, 0.53), r.randf_range(0.3, 0.6))     # plus froide
			# Chaque emplacement est fait d'une ou deux pierres de tailles différentes (joints en creux entre elles).
			var larg_s := TAU * (rayon + av) / nb_s
			var coupe := r.randf_range(0.35, 0.65) if r.randf() < 0.55 else 1.0
			var lat := Vector3(cos(a), 0, -sin(a))
			var c0 := Vector3(sin(a) * (rayon + av / 2.0 - 0.1), y, cos(a) * (rayon + av / 2.0 - 0.1))
			var morceaux := [[-0.5, coupe]] if coupe >= 1.0 else [[-0.5, coupe], [-0.5 + coupe, 1.0 - coupe]]
			for mc in morceaux:
				var lm: float = mc[1] * larg_s
				var cm: float = (float(mc[0]) + float(mc[1]) / 2.0) * larg_s
				var hm := hs - 0.03
				# Pierres de taille (revue DA 3 : arêtes très cassées et penchées, elles faisaient des « pilules ») : faces
				# planes et alignées, arêtes vives, un coin éclaté sur quatre, joints fins devant le mortier en retrait.
				var t_p := Vector3(lm - 0.035, hm, av + 0.3 - [0.0, 0.05][r.randi() % 2])
				var bas_p := Basis(Vector3.UP, a) * Basis.from_euler(Vector3(r.randf_range(-0.008, 0.008), 0, r.randf_range(-0.008, 0.008)))
				var mi_p := MeshInstance3D.new()
				mi_p.mesh = _maillage_bloc(t_p, 1.5 if r.randf() < 0.25 else 0.5)
				mi_p.transform = Transform3D(bas_p, c0 + lat * cm + Vector3(0, (hm - hs) / 2.0, 0))
				mi_p.material_override = _mat_bloc(ton.darkened(r.randf_range(-0.05, 0.1)), true, assise == 0)
				n.add_child(mi_p)
			# Le mortier derrière les joints (gris clair, 5 cm en retrait).
			var mo := MeshInstance3D.new()
			mo.mesh = _maillage_bloc(Vector3(larg_s + 0.01, hs - 0.02, av + 0.2), 0.3)
			mo.transform = Transform3D(Basis(Vector3.UP, a), c0 + Vector3(0, -0.01, 0) - Vector3(sin(a), 0, cos(a)) * 0.05)
			mo.material_override = _mat_bloc(Color(0.6, 0.57, 0.52), true)
			n.add_child(mo)
			if assise == 0:
				_collision_box(n, Vector3(TAU * (rayon + av) / nb_s, hs, av + 0.3), Vector3(sin(a) * (rayon + av / 2.0 - 0.1), y, cos(a) * (rayon + av / 2.0 - 0.1)), a)
	# Bandeaux de pierre en relief : un à mi-hauteur, un gros sous le balcon (au-dessus des consoles).
	for bd in [[hauteur * 0.5, 0.3, 0.26], [hauteur - 1.25, 0.32, 0.3]]:
		var yb: float = bd[0]; var hb: float = bd[1]; var sb: float = bd[2]
		for i in 48:
			var a := (i + 0.5) / 48.0 * TAU
			var dans_trou := false
			for t in trous:
				if absf(wrapf(a - float(t[0]), -PI, PI)) < float(t[1]) + 0.12 and yb + hb > float(t[2]) - 0.3 and yb - hb < float(t[3]) + 0.4:
					dans_trou = true
			if dans_trou:
				continue
			_bloc(n, Vector3(TAU * (rayon + sb) / 48.0 + 0.03, hb, sb + 0.2), Vector3(sin(a) * (rayon + sb / 2.0 - 0.08), yb, cos(a) * (rayon + sb / 2.0 - 0.08)), a, PIERRE.lightened(0.08).darkened(r.randf_range(0.0, 0.12)))
	# Le sol du bas : un seul disque de grandes dalles (shader), les secteurs ne servent qu'à la collision.
	_plancher_rond(n, interieur + 0.05, 0.12, 0.12, Color(0.5, 0.45, 0.38), Vector4(0, 0, 0, 0), false)
	var disque := MeshInstance3D.new()
	var cy := CylinderMesh.new(); cy.top_radius = interieur + 0.1; cy.bottom_radius = interieur + 0.1; cy.height = 0.3
	cy.radial_segments = 64
	disque.mesh = cy
	var mat_sol := ShaderMaterial.new(); mat_sol.shader = load("res://navigx/navigx_phare_sol.gdshader")
	disque.material_override = mat_sol
	disque.position = Vector3(0, 0.12 - 0.15, 0)
	disque.set_meta("navigx_garder", true)
	n.add_child(disque)
	# Le seuil de la porte : une grande dalle dans l'épaisseur du mur, au niveau du sol de la tour (sans elle, le
	# terrain creusé sous la tour laissait une marche de 20 cm dans la porte, infranchissable).
	_bloc(n, Vector3(porte_l + 0.2, 0.5, ep + 0.6), Vector3(0, 0.12 - 0.25, rayon - ep / 2.0), 0.0, Color(0.5, 0.46, 0.4))
	_collision_box(n, Vector3(porte_l + 0.2, 0.5, ep + 0.6), Vector3(0, 0.12 - 0.25, rayon - ep / 2.0), 0.0)
	# Une lanterne accrochée au-dessus de la porte, dehors : elle éclaire le seuil et le socle (on voit la pierre chaude).
	var lant_porte := OmniLight3D.new()
	lant_porte.light_color = Color(1.0, 0.66, 0.36); lant_porte.light_energy = 2.2; lant_porte.omni_range = 7.5
	lant_porte.omni_attenuation = 1.2
	lant_porte.position = Vector3(1.6, porte_h + 0.2, rayon + 0.6)
	n.add_child(lant_porte)
	_bloc(n, Vector3(0.08, 0.08, 0.6), Vector3(1.6, porte_h + 0.65, rayon + 0.3), 0.0, Color(0.15, 0.14, 0.14))
	_bloc(n, Vector3(0.3, 0.42, 0.3), Vector3(1.6, porte_h + 0.3, rayon + 0.6), 0.0, Color(1.0, 0.72, 0.38))
	# Une lanterne posée au sol, près des caisses : lumière chaude en bas de la tour.
	var lant_sol := OmniLight3D.new()
	lant_sol.light_color = Color(1.0, 0.62, 0.32); lant_sol.light_energy = 2.4; lant_sol.omni_range = 8.0
	lant_sol.omni_attenuation = 1.1
	lant_sol.position = Vector3(-2.6, 0.7, -1.6)
	n.add_child(lant_sol)
	_bloc(n, Vector3(0.26, 0.4, 0.26), Vector3(-2.6, 0.32, -1.6), 0.0, Color(1.0, 0.72, 0.36))
	# Un fond de lumière chaude dans toute la tour (on y voit sans perdre le contraste des lampes).
	for k2 in 3:
		var fond := OmniLight3D.new()
		fond.light_color = Color(1.0, 0.75, 0.5); fond.light_energy = 1.2; fond.omni_range = 7.5
		fond.omni_attenuation = 0.6; fond.shadow_enabled = false
		fond.position = Vector3(0, 2.0 + k2 * hauteur / 3.0, 0)
		n.add_child(fond)
	# L'escalier : 1,8 m de large, collé au mur ; une rampe invisible dessous ; une rambarde côté vide.
	for k in marches:
		var a := a0 + (k + 0.5) * da
		var y := (k + 1) * marche_h
		var ou := Vector3(sin(a) * r_mi, y, cos(a) * r_mi)
		var arc := da * r_mi
		# Vraie marche épaisse (12 cm), un peu de travers, qui entre dans le mur.
		_bloc(n, Vector3(giron * 1.18, 0.12, largeur_esc + 0.25), ou + Vector3(sin(a), 0, cos(a)) * 0.12 + Vector3(0, -0.02, 0), a + r.randf_range(-0.02, 0.02), Color(0.62, 0.45, 0.29).lightened(r.randf_range(0.0, 0.1)))
		# Le limon : une poutre de 30 cm qui suit la pente côté vide et porte les marches.
		var pente_esc := atan2(marche_h, arc)
		var xf_l := Transform3D(Basis(Vector3.UP, a) * Basis(Vector3(0, 0, 1), pente_esc), Vector3(sin(a) * (r_esc + 0.1), y - 0.2, cos(a) * (r_esc + 0.1)))
		_bloc_xf(n, Vector3(sqrt(arc * arc + marche_h * marche_h) + 0.04, 0.34, 0.16), xf_l, BOIS.darkened(0.35))
		# Côté mur : une console de pierre toutes les 4 marches sous le limon mural.
		if k % 4 == 0:
			_bloc(n, Vector3(0.34, 0.5, 0.5), Vector3(sin(a) * (interieur - 0.2), y - 0.5, cos(a) * (interieur - 0.2)), a, Color(0.55, 0.5, 0.43).darkened(r.randf_range(0.0, 0.15)))
		var xf_m := Transform3D(Basis(Vector3.UP, a) * Basis(Vector3(0, 0, 1), pente_esc), Vector3(sin(a) * (interieur - 0.06), y - 0.16, cos(a) * (interieur - 0.06)))
		_bloc_xf(n, Vector3(sqrt(arc * arc + marche_h * marche_h) + 0.04, 0.24, 0.12), xf_m, BOIS.darkened(0.3))
		var cb := StaticBody3D.new(); var cf := CollisionShape3D.new(); var bb := BoxShape3D.new()
		bb.size = Vector3(sqrt(arc * arc + marche_h * marche_h) + 0.14, 0.12, largeur_esc)
		cf.shape = bb; cb.add_child(cf)
		cb.transform = Transform3D(Basis(Vector3.UP, a) * Basis(Vector3(0, 0, 1), atan2(marche_h, arc)), ou - Vector3(0, 0.1, 0))
		n.add_child(cb)
		var pr := Vector3(sin(a) * (r_esc + 0.08), y, cos(a) * (r_esc + 0.08))
		# Rampe continue : poteaux de 10 cm toutes les 3 marches, main courante qui suit la pente.
		if k % 3 == 0:
			_bloc(n, Vector3(0.1, 1.05, 0.1), pr + Vector3(0, 0.5, 0), a, BOIS.darkened(0.3))
		var xf_r := Transform3D(Basis(Vector3.UP, a) * Basis(Vector3(0, 0, 1), atan2(marche_h, arc)), pr + Vector3(0, 1.02, 0))
		_bloc_xf(n, Vector3(sqrt(arc * arc + marche_h * marche_h) + 0.03, 0.09, 0.11), xf_r, BOIS.darkened(0.2))
		var xf_r2 := Transform3D(Basis(Vector3.UP, a) * Basis(Vector3(0, 0, 1), atan2(marche_h, arc)), pr + Vector3(0, 0.55, 0))
		_bloc_xf(n, Vector3(sqrt(arc * arc + marche_h * marche_h) + 0.03, 0.06, 0.07), xf_r2, BOIS.darkened(0.25))
		_collision_box(n, Vector3(arc + 0.1, 1.1, 0.12), pr + Vector3(0, 0.55, 0), a)
	# La salle du gardien : plancher sur tout le diamètre, sauf la trémie au-dessus des dernières marches.
	var trou_a0 := a_fin - (2.4 / marche_h) * da - 0.15
	# Le dessus du plancher est au niveau de la dernière marche : on y entre de plain-pied.
	var sol_salle := hauteur + 0.04
	# Plancher de la salle : bois plus clair et chaud (il était presque noir, critique du testeur).
	_plancher_rond(n, interieur + 0.05, sol_salle, 0.3, Color(0.52, 0.38, 0.25), Vector4(trou_a0, a_fin + 0.35, r_esc - 0.05, 0.0))
	# Le palier d'arrivée : il prolonge la dernière marche à plat (les dalles rectangulaires du plancher débordaient
	# au-dessus des dernières marches et faisaient buter le gardien).
	for k in 4:
		var a := a_fin + 0.02 + (k + 0.5) * 0.1
		var ou := Vector3(sin(a) * r_mi, sol_salle - 0.15, cos(a) * r_mi)
		_bloc(n, Vector3(0.1 * r_mi + 0.08, 0.3, largeur_esc), ou, a, BOIS.darkened(0.1))
		_collision_box(n, Vector3(0.1 * r_mi + 0.08, 0.3, largeur_esc), ou, a)
	var nb_garde := int((a_fin - 0.6 - trou_a0) / 0.12)
	for i in nb_garde:
		var a := trou_a0 + (i + 0.5) * 0.12
		var pr := Vector3(sin(a) * (r_esc - 0.12), sol_salle, cos(a) * (r_esc - 0.12))
		_bloc(n, Vector3(0.14, 0.07, 0.08), pr + Vector3(0, 1.0, 0), a, BOIS.darkened(0.15))
		if i % 3 == 0:
			_bloc(n, Vector3(0.07, 1.0, 0.07), pr + Vector3(0, 0.5, 0), a, BOIS.darkened(0.25))
		_collision_box(n, Vector3(0.2, 1.1, 0.1), pr + Vector3(0, 0.55, 0), a)
	# Le plafond de la salle (= le plancher de la lanterne), avec des poutres.
	_plancher_rond(n, rayon + 0.3, hauteur + h_salle + 0.25, 0.5, PIERRE.darkened(0.15))
	for i in 3:
		var a := i / 3.0 * PI
		_bloc(n, Vector3(0.3, 0.35, interieur * 2.0), Vector3(0, hauteur + h_salle - 0.17, 0), a, BOIS.darkened(0.3))
	# Le balcon : 2 m de large autour, au niveau de la salle, avec une balustrade et des consoles de pierre.
	var r_bal := rayon + 2.0
	for i in 32:
		var a := (i + 0.5) / 32.0 * TAU
		var rm := (rayon + r_bal) / 2.0
		var ou := Vector3(sin(a) * rm, sol_salle - 0.15, cos(a) * rm)
		_bloc(n, Vector3(TAU * r_bal / 32.0 + 0.08, 0.3, r_bal - rayon + 0.3), ou, a, PIERRE)
		_collision_box(n, Vector3(TAU * r_bal / 32.0 + 0.08, 0.3, r_bal - rayon + 0.3), ou, a)
		var pb := Vector3(sin(a) * (r_bal - 0.1), sol_salle, cos(a) * (r_bal - 0.1))
		_bloc(n, Vector3(0.12, 1.15, 0.12), pb + Vector3(0, 0.6, 0), a, Color(0.14, 0.14, 0.15))
		_bloc(n, Vector3(TAU * r_bal / 32.0 + 0.06, 0.26, 0.34), Vector3(sin(a) * (r_bal - 0.12), sol_salle + 0.13, cos(a) * (r_bal - 0.12)), a, PIERRE.darkened(r.randf_range(0.0, 0.15)))
		_bloc(n, Vector3(TAU * r_bal / 32.0 + 0.04, 0.08, 0.08), pb + Vector3(0, 0.62, 0), a, Color(0.16, 0.16, 0.17))
		_collision_box(n, Vector3(TAU * r_bal / 32.0 + 0.1, 1.2, 0.12), pb + Vector3(0, 0.6, 0), a)
		# Consoles à deux étages sous le balcon (gros corbeaux de pierre).
		_bloc(n, Vector3(0.42, 0.8, 1.9), Vector3(sin(a) * (rayon + 0.85), hauteur - 0.55, cos(a) * (rayon + 0.85)), a, PIERRE.darkened(0.08))
		_bloc(n, Vector3(0.34, 0.6, 1.1), Vector3(sin(a) * (rayon + 0.45), hauteur - 1.2, cos(a) * (rayon + 0.45)), a, PIERRE.darkened(0.14))
	var rampe := MeshInstance3D.new(); var tm := TorusMesh.new()
	tm.inner_radius = r_bal - 0.17; tm.outer_radius = r_bal - 0.03; tm.rings = 64
	rampe.mesh = tm; rampe.material_override = _mat(Color(0.15, 0.15, 0.15)); rampe.position.y = hauteur + 1.25
	n.add_child(rampe)
	# La lanterne vitrée sur le toit de la salle.
	var y_lan := hauteur + h_salle + 0.5
	var h_lan := 3.4
	var r_lan := rayon * 0.62
	for i in 10:
		var a := i / 10.0 * TAU
		_bloc(n, Vector3(0.14, h_lan, 0.14), Vector3(sin(a) * r_lan, y_lan + h_lan / 2.0, cos(a) * r_lan), a, CUIVRE)
	var verre := StandardMaterial3D.new()
	verre.albedo_color = Color(0.95, 0.85, 0.65, 0.22)   # verre de lanterne un peu doré (il virait au vert sous le faisceau)
	verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	verre.roughness = 0.05
	var vitre := MeshInstance3D.new(); var vc := CylinderMesh.new()
	vc.top_radius = r_lan - 0.04; vc.bottom_radius = r_lan - 0.04; vc.height = h_lan; vc.radial_segments = 10
	vc.cap_top = false; vc.cap_bottom = false
	vitre.mesh = vc; vitre.material_override = verre; vitre.position.y = y_lan + h_lan / 2.0
	vitre.set_meta("navigx_garder", true)
	vitre.name = "VerreLanterne"
	verre.emission_enabled = true
	verre.emission = Color(1.0, 0.78, 0.4)
	verre.emission_energy_multiplier = 0.0
	n.add_child(vitre)
	var toit := MeshInstance3D.new(); var tc := CylinderMesh.new()
	tc.top_radius = 0.08; tc.bottom_radius = r_lan + 0.7; tc.height = 2.3; tc.radial_segments = 10
	toit.mesh = tc; toit.material_override = _mat(CUIVRE); toit.position.y = y_lan + h_lan + 1.15
	n.add_child(toit)
	var boule := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.35; sm.height = 0.7
	boule.mesh = sm; boule.material_override = _mat(Color(0.55, 0.35, 0.2)); boule.position.y = y_lan + h_lan + 2.45
	n.add_child(boule)
	# Lumières chaudes : des lanternes murales le long de l'escalier, une grosse dans la salle du gardien.
	for k in 5:
		var y := 1.6 + k * hauteur / 5.0
		var a := a0 + (y / hauteur) * marches * da - 0.5
		# Les appliques : une vraie petite lanterne sur une potence de fer (avant : un pavé blanc brûlé), et la
		# lumière un peu décollée du mur (collée, elle rasait les pierres en grosses facettes claires).
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.68, 0.4); o.light_energy = 2.2; o.omni_range = 9.0; o.omni_attenuation = 1.2
		o.position = Vector3(sin(a) * (interieur - 0.75), y + 1.35, cos(a) * (interieur - 0.75))
		n.add_child(o)
		var lan := KitObjets.lanterne_main()
		lan.scale = Vector3.ONE * 0.55
		lan.position = Vector3(sin(a) * (interieur - 0.32), y + 1.1, cos(a) * (interieur - 0.32))
		n.add_child(lan)
		_bloc(n, Vector3(0.05, 0.05, 0.36), Vector3(sin(a) * (interieur - 0.16), y + 1.55, cos(a) * (interieur - 0.16)), a, Color(0.16, 0.15, 0.14))
	var salle := OmniLight3D.new()
	salle.light_color = Color(1.0, 0.7, 0.42); salle.light_energy = 3.0; salle.omni_range = 10.0; salle.omni_attenuation = 1.1
	salle.position = Vector3(0, hauteur + 2.7, 0)
	n.add_child(salle)
	# Quelques pierres saillantes dans le mur intérieur.
	for k in 60:
		var a := r.randf() * TAU
		var y := r.randf_range(0.3, haut_mur - 0.3)
		if absf(sin(a) * rayon) < porte_l / 2.0 + 0.3 and cos(a) > 0.0 and (y < porte_h + 0.3 or (y > hauteur and y < hauteur + porte_h + 0.3)):
			continue
		# Elles dépassent peu (8 cm) et ont la teinte du mur : du relief, pas des briques qui flottent.
		var t := Vector3(r.randf_range(0.45, 0.9), r.randf_range(0.26, 0.42), 0.36)
		var ton := Color(0.6, 0.52, 0.41).darkened(r.randf_range(0.0, 0.18))
		_bloc(n, t, Vector3(sin(a) * (interieur + 0.1), y, cos(a) * (interieur + 0.1)), a, ton)
	n.set_meta("portes", [Vector3(0, 0, rayon), Vector3(0, hauteur, rayon)])
	n.set_meta("lampe", Vector3(0, y_lan + h_lan * 0.45, 0))
	n.set_meta("hauteur_salle", hauteur)
	n.set_meta("escalier", {"a0": a0, "a_fin": a_fin, "r_mi": r_mi, "r_esc": r_esc, "interieur": interieur, "marches": marches, "marche_h": marche_h, "da": da})
	return n


# ---------------------------------------------------------------- Bâtiments en pierre (NavigxBatisseur, "materiau": "pierre")
# Même encombrement qu'un mur de KitBois.mur : de x = 0 à GRILLE, de y = 0 à HAUTEUR, centré en z. Moellons en assises
# de hauteurs inégales, joints en retrait sur un fond de mortier, arêtes vives (un coin éclaté de temps en temps),
# grosses pierres d'angle, linteau d'une seule pierre au-dessus des ouvertures, appui sous les fenêtres. Un seul
# maillage par mur (couleurs par sommet, shader peint avec mousse).

static func _moellons(st: SurfaceTool, r: RandomNumberGenerator, x0: float, x1: float, y0: float, y1: float, e: float, trous: Array) -> void:
	# Vieux moellons (critique DA : la 1re version faisait de la brique en papier peint) : chaque pierre a sa hauteur et
	# sa forme, les assises ondulent, il y a de grosses pierres, des joints épais et irréguliers, de la mousse en bas.
	var y := y0
	var rang := 0
	while y < y1 - 0.05:
		var hb := minf(r.randf_range(0.22, 0.5), y1 - y)
		var x := x0 - (r.randf_range(0.0, 0.35) if rang % 2 == 1 else 0.0)
		while x < x1 - 0.04:
			var grosse := r.randf() < 0.12
			var lb := r.randf_range(0.55, 1.0) if grosse else r.randf_range(0.22, 0.7)
			var hs := hb * (r.randf_range(1.1, 1.2) if grosse else r.randf_range(0.96, 1.0))   # serrées (critique DA : grands vides clairs)
			var ys := y + hb * 0.5 + r.randf_range(-0.012, 0.012) + (hs - hb) * 0.5
			var a := maxf(x, x0); var b := minf(x + lb, x1)
			# Les ouvertures coupent les pierres.
			var morceaux := [[a, b]]
			for tr in trous:
				var nouv := []
				for m in morceaux:
					if ys + hs * 0.5 > tr.position.y and ys - hs * 0.5 < tr.end.y and m[1] > tr.position.x and m[0] < tr.end.x:
						if m[0] < tr.position.x: nouv.append([m[0], tr.position.x])
						if m[1] > tr.end.x: nouv.append([tr.end.x, m[1]])
					else:
						nouv.append(m)
				morceaux = nouv
			for m in morceaux:
				var l: float = m[1] - m[0]
				if l < 0.08:
					continue
				var c := Color(0.6, 0.55, 0.47).lerp(Color(0.47, 0.47, 0.46), r.randf()).darkened(r.randf_range(0.0, 0.22))
				if r.randf() < 0.18:
					c = c.lerp(Color(0.64, 0.5, 0.36), r.randf_range(0.3, 0.6))
				# Mousse : en bas du mur, et sous les appuis des fenêtres.
				var sous_appui := false
				for tr in trous:
					if tr.position.y > 0.1 and absf(ys - (tr.position.y - 0.35)) < 0.3 and (m[0] + m[1]) * 0.5 > tr.position.x - 0.2 and (m[0] + m[1]) * 0.5 < tr.end.x + 0.2:
						sous_appui = true
				var mousse := (1.0 - smoothstep(0.15, 0.9, ys)) * r.randf_range(0.3, 0.8) + (r.randf_range(0.2, 0.5) if sous_appui else 0.0)
				c = c.lerp(Color(0.3, 0.38, 0.2), clampf(mousse, 0.0, 0.7))
				var joint := r.randf_range(0.02, 0.04)   # joints de 1 à 3 cm
				var xf := Transform3D(Basis(Vector3.FORWARD, r.randf_range(-0.04, 0.04)) * Basis(Vector3.UP, r.randf_range(-0.035, 0.035)) * Basis(Vector3.RIGHT, r.randf_range(-0.035, 0.035)), Vector3((m[0] + m[1]) * 0.5, ys, r.randf_range(-0.02, 0.03)))
				KitBois.boite(st, xf, Vector3(l - joint, hs - joint, e + r.randf_range(0.0, 0.07)), c, r.randf_range(0.012, 0.035), 0.35)
			x += lb
		y += hb
		rang += 1


static func mur_pierre(sorte := 0, graine := 0, dehors := 1.0, longueur := 3.0, hauteur := 3.8) -> Node3D:
	var n := Node3D.new()
	n.name = ["MurPierre", "MurPierrePorte", "MurPierreFenetre"][sorte]
	var r := RandomNumberGenerator.new(); r.seed = graine * 7919 + sorte + 31
	var st := KitBois._lot()
	var e := 0.5
	var trous: Array = []
	if sorte == 1:
		trous.append(Rect2(0.5, 0.0, 2.0, 3.0))
	elif sorte == 2:
		trous.append(Rect2(0.8, 1.3, 1.4, 1.2))
	# Le mortier, en retrait, derrière les joints (gris clair).
	var mortier := Color(0.27, 0.25, 0.22)   # mortier sombre, 4 cm en retrait (critique DA : enduit clair et plat)
	var pleins := [Rect2(0, 0, longueur, hauteur)]
	for tr in trous:
		pleins = [Rect2(0, 0, tr.position.x, hauteur), Rect2(tr.end.x, 0, longueur - tr.end.x, hauteur), Rect2(tr.position.x, tr.end.y, tr.size.x, hauteur - tr.end.y), Rect2(tr.position.x, 0, tr.size.x, tr.position.y)]
	for pr in pleins:
		if pr.size.x > 0.02 and pr.size.y > 0.02:
			KitBois.boite(st, Transform3D(Basis(), Vector3(pr.get_center().x, pr.get_center().y, 0)), Vector3(pr.size.x, pr.size.y, e - 0.08), mortier, 0.0, 0.0)
	_moellons(st, r, 0.0, longueur, 0.0, hauteur, e, trous)
	# Linteau (une pierre) et appui.
	for tr in trous:
		KitBois.boite(st, Transform3D(Basis(), Vector3(tr.get_center().x, tr.end.y + 0.17, 0)), Vector3(tr.size.x + 0.6, 0.34, e + 0.06), Color(0.6, 0.56, 0.5).darkened(r.randf_range(0.0, 0.1)), 0.02, 0.2)
		if tr.position.y > 0.1:
			KitBois.boite(st, Transform3D(Basis(), Vector3(tr.get_center().x, tr.position.y - 0.06, dehors * 0.08)), Vector3(tr.size.x + 0.3, 0.12, e + 0.16), Color(0.56, 0.53, 0.48), 0.02, 0.1)
	# Pierre d'angle (chaîne) à x = 0 : grosses pierres alternées qui débordent un peu.
	var y := 0.0
	var k := 0
	while y < hauteur - 0.1:
		var hb := minf(r.randf_range(0.36, 0.48), hauteur - y)
		KitBois.boite(st, Transform3D(Basis(), Vector3(0.0, y + hb * 0.5, 0)), Vector3(0.62 if k % 2 == 0 else 0.42, hb - 0.03, e + 0.1), Color(0.62, 0.58, 0.52).darkened(r.randf_range(0.0, 0.12)), 0.02, 0.2)
		y += hb
		k += 1
	var mi := MeshInstance3D.new(); mi.name = "Pierres"
	mi.mesh = st.commit()
	mi.material_override = KitBois.mat_peint(Color.WHITE, 0.0, 0.6)
	n.add_child(mi)
	# Collisions (comme KitBois.mur).
	if trous.is_empty():
		KitBois._collision(n, Vector3(longueur, hauteur, e), Vector3(longueur / 2.0, hauteur / 2.0, 0))
	else:
		for pr in pleins:
			if pr.size.x > 0.02 and pr.size.y > 0.02:
				KitBois._collision(n, Vector3(pr.size.x, pr.size.y, e), Vector3(pr.get_center().x, pr.get_center().y, 0))
	return n


## Un pignon de pierre (triangle) pour un toit à deux pans : base « profondeur » le long de Z, sommet « hauteur ».
static func pignon_pierre(profondeur: float, hauteur: float, graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = "PignonPierre"
	var r := RandomNumberGenerator.new(); r.seed = graine + 913
	var st := KitBois._lot()
	var e := 0.5
	var y := 0.0
	while y < hauteur - 0.15:
		var hb := r.randf_range(0.26, 0.4)
		var demi := profondeur * 0.5 * (1.0 - (y + hb * 0.5) / hauteur)
		var z := profondeur * 0.5 - demi
		while z < profondeur * 0.5 + demi - 0.05:
			var lb := minf(r.randf_range(0.32, 0.7), profondeur * 0.5 + demi - z)
			var c := Color(0.58, 0.54, 0.48).lerp(Color(0.5, 0.5, 0.49), r.randf()).darkened(r.randf_range(0.0, 0.18))
			KitBois.boite(st, Transform3D(Basis(), Vector3(0, y + hb * 0.5, z + lb * 0.5)), Vector3(e, hb - 0.025, lb - 0.025), c, 0.015, 0.2)
			z += lb
		KitBois.boite(st, Transform3D(Basis(), Vector3(0, y + hb * 0.5, profondeur * 0.5)), Vector3(e - 0.08, hb, demi * 2.0), Color(0.27, 0.25, 0.22), 0.0, 0.0)
		y += hb
	var mi := MeshInstance3D.new(); mi.name = "Pierres"
	mi.mesh = st.commit()
	mi.material_override = KitBois.mat_peint(Color.WHITE, 0.0, 0.6)
	n.add_child(mi)
	return n
