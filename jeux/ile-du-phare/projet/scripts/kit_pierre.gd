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


static func _bloc(parent: Node3D, taille: Vector3, ou: Vector3, angle: float, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = taille
	mi.mesh = b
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
	for k in rangs:
		var y := (k + 0.5) * h_rang
		var bande := int(y / 2.2) % 2 == 0
		var base_c := ROUGE if bande else BLANC
		var decale := (k % 2) * 0.5
		var rr := rayon - k * 0.012          # le phare s'affine un peu en montant
		for i in nb:
			var a := (i + decale) / nb * TAU
			var x := sin(a) * (rr - ep / 2.0); var z := cos(a) * (rr - ep / 2.0)
			# La porte (vers +Z) et deux meurtrières qui tournent avec l'escalier.
			if y < porte_h and absf(x) < porte_l / 2.0 and z > 0.0:
				continue
			var meur := false
			for m in [3.5, 6.5, 9.5]:
				if absf(y - m) < 0.35 and absf(wrapf(a - m * 0.9, -PI, PI)) < 0.15:
					meur = true
			if meur:
				continue
			var c := base_c.darkened(r.randf_range(0.0, 0.12)).lightened(r.randf_range(0.0, 0.05))
			var largeur := TAU * rr / nb - 0.03
			_bloc(n, Vector3(largeur * r.randf_range(0.96, 1.02), h_rang - 0.03, ep * r.randf_range(0.95, 1.05)), Vector3(x, y, z), a, c)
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
		_bloc(n, Vector3(0.62, 0.07, long), ou, a, BOIS.lightened(r.randf_range(0.0, 0.1)))
		_collision_box(n, Vector3(0.66, 0.12, long), ou - Vector3(0, 0.03, 0), a)
	# Le palier sous la lanterne, en 12 parts : celle où arrive l'escalier reste ouverte (une trémie), sinon on se cogne.
	var a_fin := PI + tours * TAU
	for i in 12:
		var a := (i + 0.5) / 12.0 * TAU
		var trou := absf(wrapf(a - a_fin, -PI, PI)) < 0.6
		var r0 := rayon + 0.25 if trou else rayon * 0.5 + 0.12
		var longueur := (rayon + 0.25) - (0.0 if trou else 0.0)
		if trou:
			# Seulement le balcon dehors (au-delà du mur) au-dessus de la trémie.
			var ou_b := Vector3(sin(a) * (rayon + 0.05), hauteur + 0.15, cos(a) * (rayon + 0.05))
			_bloc(n, Vector3(TAU * rayon / 12.0 + 0.1, 0.3, 0.5), ou_b, a, PIERRE)
			_collision_box(n, Vector3(TAU * rayon / 12.0 + 0.1, 0.3, 0.5), ou_b, a)
			continue
		var ou := Vector3(sin(a) * (rayon + 0.25) / 2.0, hauteur + 0.15, cos(a) * (rayon + 0.25) / 2.0)
		_bloc(n, Vector3(TAU * (rayon + 0.25) / 12.0 + 0.15, 0.3, rayon + 0.25), ou, a, PIERRE.darkened(r.randf_range(0.0, 0.1)))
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
