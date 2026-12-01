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
		st.set_normal(nrm); st.add_vertex(a); st.set_normal(nrm); st.add_vertex(b); st.set_normal(nrm); st.add_vertex(d)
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


static func _bloc(parent: Node3D, taille: Vector3, ou: Vector3, angle: float, c: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _boite_biseautee()
	mi.scale = taille
	mi.material_override = _mat(c)
	mi.position = ou
	mi.rotation.y = angle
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


## hauteur : jusqu'au palier de la lanterne (m). La porte regarde vers +Z.
static func phare(hauteur := 12.0, rayon := 2.6, graine := 7) -> Node3D:
	var n := Node3D.new()
	n.name = "Phare"
	var r := RandomNumberGenerator.new(); r.seed = graine
	var ep := 0.45                       # épaisseur du mur
	var h_rang := 0.42
	var rangs := int(hauteur / h_rang)
	var nb := 22                         # pierres par rangée
	var porte_l := 1.2; var porte_h := 2.2
	# Les pierres du mur sont rangées en 8 secteurs (meta « angle ») : quand le gardien est dedans,
	# le jeu cache ceux qui sont entre la caméra et lui (vue en coupe, comme dans les jeux de studio).
	var secteurs: Array[Node3D] = []
	for i in 8:
		var sct := Node3D.new(); sct.name = "Mur_%d" % i
		sct.set_meta("angle", (i + 0.5) / 8.0 * TAU)
		sct.add_to_group("phare_mur")
		n.add_child(sct)
		secteurs.append(sct)
	# Le mur : par secteur, un panneau courbe (dehors, dedans, chants), découpé en colonnes de 0,25 rad et
	# rangées de 0,5 m pour ouvrir la porte et les meurtrières. Les pierres, le mortier, l'enduit et les bandes
	# sont peints par le shader res://scripts/phare_mur.gdshader (petites pierres, enduit usé).
	var mat_mur := ShaderMaterial.new()
	mat_mur.shader = load("res://scripts/phare_mur.gdshader")
	for s_i in 8:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a0 := s_i / 8.0 * TAU; var a1 := (s_i + 1) / 8.0 * TAU
		var cols := 6; var lignes := int(ceil(hauteur / 0.5))
		for ci in cols:
			var aa := lerpf(a0, a1, float(ci) / cols); var ab := lerpf(a0, a1, float(ci + 1) / cols)
			for li in lignes:
				var y0 := li * 0.5; var y1 := minf(hauteur, (li + 1) * 0.5)
				var am := (aa + ab) / 2.0; var ym := (y0 + y1) / 2.0
				var xm := sin(am) * rayon; var zm := cos(am) * rayon
				if ym < porte_h and absf(xm) < porte_l / 2.0 and zm > 0.0:
					continue
				var meur := false
				for m in [3.25, 6.25, 9.25]:
					if absf(ym - m) < 0.3 and absf(wrapf(am - m * 0.9, -PI, PI)) < 0.14:
						meur = true
				if meur:
					continue
				for face in [[rayon, 1.0], [rayon - ep, 0.0]]:
					var rf: float = face[0]
					var col := Color(face[1], 0, 0)
					var p00 := Vector3(sin(aa) * rf, y0, cos(aa) * rf); var p10 := Vector3(sin(ab) * rf, y0, cos(ab) * rf)
					var p01 := Vector3(sin(aa) * rf, y1, cos(aa) * rf); var p11 := Vector3(sin(ab) * rf, y1, cos(ab) * rf)
					var u0 := aa * rayon; var u1 := ab * rayon
					var nrm_a := Vector3(sin(aa), 0, cos(aa)) * (1.0 if face[1] > 0.5 else -1.0)
					var nrm_b := Vector3(sin(ab), 0, cos(ab)) * (1.0 if face[1] > 0.5 else -1.0)
					var tri := [[p00, nrm_a, Vector2(u0, y0)], [p10, nrm_b, Vector2(u1, y0)], [p11, nrm_b, Vector2(u1, y1)], [p00, nrm_a, Vector2(u0, y0)], [p11, nrm_b, Vector2(u1, y1)], [p01, nrm_a, Vector2(u0, y1)]]
					if face[1] > 0.5:   # (Godot : sens horaire = face avant) la face extérieure regarde dehors
						tri = [tri[0], tri[2], tri[1], tri[3], tri[5], tri[4]]
					for t in tri:
						st.set_color(col); st.set_normal(t[1]); st.set_uv(t[2]); st.add_vertex(t[0])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat_mur
		mi.set_meta("navigx_garder", true)
		secteurs[s_i].add_child(mi)
	# Les chants (épaisseur) de la porte et des meurtrières : des pierres d'encadrement.
	for m in [3.25, 6.25, 9.25]:
		var am: float = m * 0.9
		_bloc(n, Vector3(0.42, 0.62, ep + 0.04), Vector3(sin(am) * (rayon - ep / 2.0), m, cos(am) * (rayon - ep / 2.0)), am, PIERRE.darkened(0.35))
	# Le soubassement : une couronne de grosses pierres au pied (le phare sort du rocher).
	for i in 20:
		var a := (i + 0.5) / 20.0 * TAU
		if absf(sin(a) * rayon) < porte_l / 2.0 + 0.2 and cos(a) > 0.0:
			continue
		_bloc(n, Vector3(TAU * (rayon + 0.15) / 20.0 * r.randf_range(0.9, 1.05), r.randf_range(0.35, 0.55), 0.3), Vector3(sin(a) * (rayon + 0.08), 0.15, cos(a) * (rayon + 0.08)), a, PIERRE.darkened(r.randf_range(0.0, 0.2)))
	# Collision du mur : des boîtes autour, sauf devant la porte.
	for i in 16:
		var a := (i + 0.5) / 16.0 * TAU
		var x := sin(a) * (rayon - ep / 2.0); var z := cos(a) * (rayon - ep / 2.0)
		var taille := Vector3(TAU * rayon / 16.0, hauteur, ep)
		if absf(x) < porte_l / 2.0 + 0.3 and z > 0.0:
			_collision_box(n, Vector3(taille.x, hauteur - porte_h, ep), Vector3(x, porte_h + (hauteur - porte_h) / 2.0, z), a)
			continue
		_collision_box(n, taille, Vector3(x, hauteur / 2.0, z), a)
	# Encadrement de la porte (pierre sombre) et le seuil.
	for s in [-1.0, 1.0]:
		_bloc(n, Vector3(0.22, porte_h + 0.1, ep + 0.1), Vector3(s * (porte_l / 2.0 + 0.08), (porte_h + 0.1) / 2.0, rayon - ep / 2.0), 0.0, PIERRE)
	_bloc(n, Vector3(porte_l + 0.5, 0.3, ep + 0.12), Vector3(0, porte_h + 0.12, rayon - ep / 2.0), 0.0, PIERRE)
	# Sol intérieur.
	var sol := MeshInstance3D.new(); var cyl := CylinderMesh.new()
	cyl.top_radius = rayon - ep + 0.02; cyl.bottom_radius = rayon - ep + 0.02; cyl.height = 0.1
	sol.mesh = cyl; sol.material_override = _mat(PIERRE.darkened(0.2)); sol.position.y = 0.05
	n.add_child(sol)
	_collision_box(n, Vector3((rayon - ep) * 1.6, 0.1, (rayon - ep) * 1.6), Vector3(0, 0.05, 0), 0.0)
	# Le pilier central et l'escalier en colimaçon (marches en bois tout autour, 2 tours et demi).
	var pilier := MeshInstance3D.new(); var pc := CylinderMesh.new()
	pc.top_radius = 0.32; pc.bottom_radius = 0.36; pc.height = hauteur
	pilier.mesh = pc; pilier.material_override = _mat(PIERRE); pilier.position.y = hauteur / 2.0
	n.add_child(pilier)
	_collision_box(n, Vector3(0.6, hauteur, 0.6), Vector3(0, hauteur / 2.0, 0), 0.0)
	var marches := int(hauteur / 0.2)
	var tours := hauteur / 4.8
	var interieur := rayon - ep
	for k in marches:
		var a := PI + k / float(marches) * tours * TAU      # on commence à droite de la porte, dos à elle
		var y := (k + 1) * hauteur / marches
		var milieu := (0.35 + interieur) / 2.0
		var long := interieur - 0.38
		var ou := Vector3(sin(a) * milieu, y, cos(a) * milieu)
		var marche := Node3D.new(); marche.set_meta("y", y); marche.add_to_group("phare_marche")
		n.add_child(marche)
		_bloc(marche, Vector3(0.62, 0.07, long), ou, a, BOIS.lightened(r.randf_range(0.0, 0.1)))
		# Collision : une rampe hélicoïdale (chaque morceau incliné dans le sens de la montée) : on monte sans buter.
		var arc := tours * TAU * milieu / marches
		var cb := StaticBody3D.new(); var cf := CollisionShape3D.new(); var bb := BoxShape3D.new()
		bb.size = Vector3(sqrt(arc * arc + pow(hauteur / marches, 2)) + 0.12, 0.1, long)
		cf.shape = bb; cb.add_child(cf)
		cb.transform = Transform3D(Basis(Vector3.UP, a) * Basis(Vector3(0, 0, 1), atan2(hauteur / marches, arc)), ou - Vector3(0, 0.1, 0))
		n.add_child(cb)
	# Le palier sous la lanterne, en 12 parts : celle où arrive l'escalier reste ouverte (une trémie), sinon on se cogne.
	var a_fin := PI + tours * TAU
	var palier_n := Node3D.new(); palier_n.name = "Palier"; palier_n.add_to_group("phare_palier"); n.add_child(palier_n)
	for i in 12:
		var a := (i + 0.5) / 12.0 * TAU
		# La trémie couvre le dernier quart de tour (+ une marge) : on y monte sans se cogner la tête.
		var avance := wrapf(a_fin - a, -PI, PI)
		var trou := avance > -0.35 or avance < -2.6   # plus de la moitié du tour : les dalles (rectangulaires) débordent sur les voisines ; la tête (1,85 m) passe
		var r0 := rayon + 0.25 if trou else rayon * 0.5 + 0.12
		var longueur := (rayon + 0.25) - (0.0 if trou else 0.0)
		if trou:
			# Seulement le balcon dehors (au-delà du mur) au-dessus de la trémie.
			var ou_b := Vector3(sin(a) * (rayon + 0.05), hauteur + 0.15, cos(a) * (rayon + 0.05))
			_bloc(n, Vector3(TAU * rayon / 12.0 + 0.1, 0.3, 0.5), ou_b, a, PIERRE)
			_collision_box(n, Vector3(TAU * rayon / 12.0 + 0.1, 0.3, 0.5), ou_b, a)
			continue
		var ou := Vector3(sin(a) * (rayon + 0.25) / 2.0, hauteur + 0.15, cos(a) * (rayon + 0.25) / 2.0)
		_bloc(palier_n, Vector3(TAU * (rayon + 0.25) / 12.0 + 0.15, 0.3, rayon + 0.25), ou, a, PIERRE.darkened(r.randf_range(0.0, 0.1)))
		_collision_box(n, Vector3(TAU * (rayon + 0.25) / 12.0 + 0.15, 0.3, rayon + 0.25), ou, a)
	# La lanterne vitrée : montants de cuivre, vitres claires, un garde-corps, le toit conique et sa boule.
	var h_lan := 2.2
	var r_lan := rayon * 0.62
	for i in 8:
		var a := i / 8.0 * TAU
		_bloc(n, Vector3(0.1, h_lan, 0.1), Vector3(sin(a) * r_lan, hauteur + 0.3 + h_lan / 2.0, cos(a) * r_lan), a, CUIVRE)
	var verre := StandardMaterial3D.new()
	verre.albedo_color = Color(0.7, 0.85, 0.9, 0.25)
	verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	verre.roughness = 0.05
	var vitre := MeshInstance3D.new(); var vc := CylinderMesh.new()
	vc.top_radius = r_lan - 0.03; vc.bottom_radius = r_lan - 0.03; vc.height = h_lan; vc.radial_segments = 8
	vc.cap_top = false; vc.cap_bottom = false
	vitre.mesh = vc; vitre.material_override = verre; vitre.position.y = hauteur + 0.3 + h_lan / 2.0
	vitre.set_meta("navigx_garder", true)
	n.add_child(vitre)
	for i in 16:
		var a := i / 16.0 * TAU
		_bloc(n, Vector3(0.05, 0.9, 0.05), Vector3(sin(a) * (rayon + 0.15), hauteur + 0.75, cos(a) * (rayon + 0.15)), a, Color(0.15, 0.15, 0.15))
	var rampe := MeshInstance3D.new(); var tm := TorusMesh.new()
	tm.inner_radius = rayon + 0.12; tm.outer_radius = rayon + 0.18
	rampe.mesh = tm; rampe.material_override = _mat(Color(0.15, 0.15, 0.15)); rampe.position.y = hauteur + 1.2
	n.add_child(rampe)
	var toit := MeshInstance3D.new(); var tc := CylinderMesh.new()
	tc.top_radius = 0.05; tc.bottom_radius = r_lan + 0.45; tc.height = 1.5; tc.radial_segments = 8
	toit.mesh = tc; toit.material_override = _mat(CUIVRE); toit.position.y = hauteur + 0.3 + h_lan + 0.75
	n.add_child(toit)
	var boule := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.22; sm.height = 0.44
	boule.mesh = sm; boule.material_override = _mat(Color(0.55, 0.35, 0.2)); boule.position.y = hauteur + 0.3 + h_lan + 1.55
	n.add_child(boule)
	# Des lanternes accrochées au mur, le long de l'escalier : on voit où on met les pieds.
	for k in 3:
		var y := 1.8 + k * hauteur / 3.0
		var a := PI + (y / hauteur) * tours * TAU + 0.8
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.75, 0.48)
		o.light_energy = 1.3
		o.omni_range = 4.5
		o.omni_attenuation = 1.3
		o.position = Vector3(sin(a) * (interieur - 0.2), y, cos(a) * (interieur - 0.2))
		n.add_child(o)
		_bloc(n, Vector3(0.18, 0.26, 0.18), o.position, a, Color(1.0, 0.7, 0.35))
	n.set_meta("lampe", Vector3(0, hauteur + 0.3 + h_lan * 0.5, 0))
	n.set_meta("hauteur_totale", hauteur + 0.3 + h_lan + 1.8)
	return n
