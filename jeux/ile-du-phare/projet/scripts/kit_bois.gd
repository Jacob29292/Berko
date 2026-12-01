# Le kit de construction en bois de l'île : des pièces sur une grille de 2 m, comme un kit modulaire de studio.
# Chaque pièce est faite de vraies planches (un peu de travers, de longueurs et de teintes différentes : rien de droit),
# avec sa collision. Les pièces se posent bout à bout : un mur de 2 m, une porte de 2 m, un plancher de 2 x 2 m…
#
#   var kit := preload("res://scripts/kit_bois.gd")
#   add_child(kit.mur(kit.PORTE))        # un pan de mur de 2 m avec une porte, posé sur X, épaisseur vers +Z
#   add_child(kit.plancher())            # 2 x 2 m
#   add_child(kit.toit(6.0, 4.0, 1.4))   # un toit à deux pans sur 6 x 4 m
#   add_child(kit.escalier(1.0, 2.6))    # un escalier droit
class_name KitBois
extends RefCounted

# Échelle « 3e personne » (studio) : environ 1,5 fois le vrai : la caméra a de la place derrière le gardien.
const GRILLE := 3.0          # m : la taille d'une case
const HAUTEUR := 3.8         # m : hauteur d'un mur (plafond)
const PORTE_H := 3.0         # m : hauteur d'une porte (2 m de large)
const EPAISSEUR := 0.12      # m
const PLEIN := 0
const PORTE := 1
const FENETRE := 2

const BOIS := [Color(0.42, 0.29, 0.18), Color(0.36, 0.25, 0.16), Color(0.47, 0.33, 0.21), Color(0.31, 0.22, 0.14)]
const BOIS_FONCE := Color(0.24, 0.17, 0.11)

static var _mats := {}


static func _mat(c: Color) -> StandardMaterial3D:
	var cle := c.to_html()
	if not _mats.has(cle):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.95
		_mats[cle] = m
	return _mats[cle]


static func _planche(parent: Node3D, taille: Vector3, ou: Vector3, couleur: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = taille
	mi.mesh = b
	mi.material_override = _mat(couleur)
	mi.position = ou
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _collision(parent: Node3D, taille: Vector3, ou: Vector3) -> void:
	var c := StaticBody3D.new()
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = taille
	f.shape = b
	c.position = ou
	c.add_child(f)
	parent.add_child(c)


static func _hasard(graine: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = graine
	return r


## Un pan de mur de GRILLE m le long de X (de 0 à GRILLE), planches verticales, poteaux aux coins.
## sorte : PLEIN, PORTE (ouverture de 1 m x 2 m au milieu) ou FENETRE (ouverture de 0,8 x 0,7 m).
static func mur(sorte := PLEIN, graine := 0) -> Node3D:
	var n := Node3D.new()
	n.name = ["Mur", "MurPorte", "MurFenetre"][sorte]
	var r := _hasard(graine * 7919 + sorte)
	var largeur_planche := 0.24
	var nb := int(GRILLE / largeur_planche)
	var porte := Vector2(0.5, 2.5)     # x de l'ouverture de porte (2 m)
	var fen_x := Vector2(0.8, 2.2); var fen_y := Vector2(1.3, 2.5)
	for i in nb:
		var x := (i + 0.5) * largeur_planche
		var c: Color = BOIS[r.randi() % BOIS.size()]
		var h := HAUTEUR + r.randf_range(-0.06, 0.04)
		var penche := Vector3(0, 0, r.randf_range(-0.012, 0.012))
		if sorte == PORTE and x > porte.x and x < porte.y:
			# Au-dessus de la porte seulement.
			_planche(n, Vector3(largeur_planche - 0.02, h - PORTE_H, EPAISSEUR), Vector3(x, PORTE_H + (h - PORTE_H) / 2.0, 0), c, penche)
			continue
		if sorte == FENETRE and x > fen_x.x and x < fen_x.y:
			_planche(n, Vector3(largeur_planche - 0.02, fen_y.x, EPAISSEUR), Vector3(x, fen_y.x / 2.0, 0), c, penche)
			_planche(n, Vector3(largeur_planche - 0.02, h - fen_y.y, EPAISSEUR), Vector3(x, fen_y.y + (h - fen_y.y) / 2.0, 0), c, penche)
			continue
		_planche(n, Vector3(largeur_planche - 0.02, h, EPAISSEUR), Vector3(x, h / 2.0, 0), c, penche)
	# Traverses horizontales (dedans), poteaux d'angle, cadres des ouvertures.
	for y in [0.35, HAUTEUR - 0.35]:
		_planche(n, Vector3(GRILLE, 0.14, 0.06), Vector3(GRILLE / 2.0, y, EPAISSEUR * 0.5 + 0.03), BOIS_FONCE, Vector3(0, 0, r.randf_range(-0.01, 0.01)))
	_planche(n, Vector3(0.16, HAUTEUR + 0.1, 0.16), Vector3(0.0, (HAUTEUR + 0.1) / 2.0, 0.02), BOIS_FONCE)
	if sorte == PORTE:
		_planche(n, Vector3(0.14, PORTE_H + 0.05, 0.18), Vector3(porte.x, (PORTE_H + 0.05) / 2.0, 0.0), BOIS_FONCE)
		_planche(n, Vector3(0.14, PORTE_H + 0.05, 0.18), Vector3(porte.y, (PORTE_H + 0.05) / 2.0, 0.0), BOIS_FONCE)
		_planche(n, Vector3(porte.y - porte.x + 0.2, 0.16, 0.2), Vector3(GRILLE / 2.0, PORTE_H + 0.05, 0.0), BOIS_FONCE)
		# Collisions : de chaque côté de la porte et au-dessus (on passe par l'ouverture).
		_collision(n, Vector3(porte.x, HAUTEUR, 0.2), Vector3(porte.x / 2.0, HAUTEUR / 2.0, 0))
		_collision(n, Vector3(GRILLE - porte.y, HAUTEUR, 0.2), Vector3((GRILLE + porte.y) / 2.0, HAUTEUR / 2.0, 0))
		_collision(n, Vector3(porte.y - porte.x, HAUTEUR - PORTE_H, 0.2), Vector3(GRILLE / 2.0, PORTE_H + (HAUTEUR - PORTE_H) / 2.0, 0))
	else:
		if sorte == FENETRE:
			for x in [fen_x.x, fen_x.y]:
				_planche(n, Vector3(0.08, fen_y.y - fen_y.x + 0.1, 0.18), Vector3(x, (fen_y.x + fen_y.y) / 2.0, 0.0), BOIS_FONCE)
			for y in [fen_y.x, fen_y.y]:
				_planche(n, Vector3(fen_x.y - fen_x.x + 0.12, 0.08, 0.2), Vector3(GRILLE / 2.0, y, 0.0), BOIS_FONCE)
			# Une croix de bois dans la fenêtre.
			_planche(n, Vector3(0.04, fen_y.y - fen_y.x, 0.04), Vector3(GRILLE / 2.0, (fen_y.x + fen_y.y) / 2.0, 0.0), BOIS_FONCE)
			_planche(n, Vector3(fen_x.y - fen_x.x, 0.04, 0.04), Vector3(GRILLE / 2.0, (fen_y.x + fen_y.y) / 2.0, 0.0), BOIS_FONCE)
		_collision(n, Vector3(GRILLE, HAUTEUR, 0.2), Vector3(GRILLE / 2.0, HAUTEUR / 2.0, 0))
	return n


## Un plancher de GRILLE x GRILLE m (de 0 à 2 sur X et Z), lames dans le sens de Z, posé sur des solives.
static func plancher(graine := 0) -> Node3D:
	var n := Node3D.new()
	n.name = "Plancher"
	var r := _hasard(graine * 104729 + 3)
	var l := 0.2
	for i in int(GRILLE / l):
		var c: Color = BOIS[r.randi() % BOIS.size()].darkened(0.05)
		_planche(n, Vector3(l - 0.015, 0.05, GRILLE - 0.01), Vector3((i + 0.5) * l, 0.0 + r.randf_range(-0.005, 0.005), GRILLE / 2.0), c)
	for z in [0.15, GRILLE - 0.15]:
		_planche(n, Vector3(GRILLE, 0.12, 0.12), Vector3(GRILLE / 2.0, -0.09, z), BOIS_FONCE)
	_collision(n, Vector3(GRILLE, 0.1, GRILLE), Vector3(GRILLE / 2.0, -0.02, GRILLE / 2.0))
	return n


## Un toit à deux pans de bardeaux qui couvre largeur (X) x profondeur (Z), faîtage le long de X, avec un débord.
static func toit(largeur: float, profondeur: float, hauteur: float, graine := 0) -> Node3D:
	var n := Node3D.new()
	n.name = "Toit"
	var r := _hasard(graine * 15485863 + 11)
	var deborde := 0.35
	var demi := profondeur / 2.0 + deborde
	var pente := atan2(hauteur, profondeur / 2.0)
	var long_pan := sqrt(demi * demi + (hauteur * demi / (profondeur / 2.0)) * (hauteur * demi / (profondeur / 2.0)))
	for cote in [-1.0, 1.0]:
		var pan := Node3D.new()
		n.add_child(pan)
		pan.position = Vector3(largeur / 2.0, hauteur, profondeur / 2.0)
		pan.rotation = Vector3(cote * pente, 0, 0)
		# Rangées de bardeaux qui se chevauchent, chacune un peu de travers.
		var rangs := int(long_pan / 0.3)
		for k in rangs:
			var z: float = cote * ((k + 0.5) * long_pan / rangs)
			var c: Color = BOIS[r.randi() % BOIS.size()].darkened(0.15 + r.randf() * 0.1)
			_planche(pan, Vector3(largeur + deborde * 2.0 + r.randf_range(-0.05, 0.05), 0.05, long_pan / rangs + 0.06), Vector3(0, 0.03 + k * 0.004, z), c, Vector3(0, r.randf_range(-0.01, 0.01), 0))
	# Faîtage et pignons (triangles de planches aux deux bouts).
	_planche(n, Vector3(largeur + deborde * 2.0, 0.16, 0.22), Vector3(largeur / 2.0, hauteur + 0.08, profondeur / 2.0), BOIS_FONCE)
	for x in [0.0, largeur]:
		var nb := int(profondeur / 0.24)
		for i in nb:
			var z := (i + 0.5) * profondeur / nb
			var h := hauteur * (1.0 - absf(z - profondeur / 2.0) / (profondeur / 2.0))
			if h > 0.05:
				_planche(n, Vector3(EPAISSEUR, h, profondeur / nb - 0.02), Vector3(x, h / 2.0, z), BOIS[r.randi() % BOIS.size()])
	return n


## Un escalier droit de 1 m de large qui monte de hauteur m vers +Z.
static func escalier(largeur: float, hauteur: float, graine := 0) -> Node3D:
	var n := Node3D.new()
	n.name = "Escalier"
	var r := _hasard(graine + 77)
	var marches := int(hauteur / 0.2)
	var giron := 0.28
	for k in marches:
		_planche(n, Vector3(largeur, 0.05, giron + 0.03), Vector3(largeur / 2.0, (k + 1) * hauteur / marches, (k + 0.5) * giron), BOIS[r.randi() % BOIS.size()])
	for x in [0.05, largeur - 0.05]:
		var long := sqrt(pow(marches * giron, 2) + hauteur * hauteur)
		_planche(n, Vector3(0.08, 0.22, long), Vector3(x, hauteur / 2.0, marches * giron / 2.0), BOIS_FONCE, Vector3(-atan2(hauteur, marches * giron), 0, 0))
	# Une rampe invisible pour marcher dessus.
	var c := StaticBody3D.new(); var f := CollisionShape3D.new(); var b := BoxShape3D.new()
	var long2 := sqrt(pow(marches * giron, 2) + hauteur * hauteur)
	b.size = Vector3(largeur, 0.1, long2)
	f.shape = b; c.add_child(f)
	c.position = Vector3(largeur / 2.0, hauteur / 2.0, marches * giron / 2.0)
	c.rotation.x = -atan2(hauteur, marches * giron)
	n.add_child(c)
	return n


# ---------------------------------------------------------------- Meubles (simples, en planches)

static func table(graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = "Table"
	n.scale = Vector3.ONE * 1.2   # les meubles un peu plus grands que nature, comme la pièce
	var r := _hasard(graine + 5)
	for i in 5:
		_planche(n, Vector3(1.4, 0.05, 0.16), Vector3(0, 0.78, -0.32 + i * 0.16), BOIS[r.randi() % BOIS.size()], Vector3(0, r.randf_range(-0.02, 0.02), 0))
	for p in [Vector2(-0.6, -0.3), Vector2(0.6, -0.3), Vector2(-0.6, 0.3), Vector2(0.6, 0.3)]:
		_planche(n, Vector3(0.08, 0.76, 0.08), Vector3(p.x, 0.38, p.y), BOIS_FONCE, Vector3(r.randf_range(-0.03, 0.03), 0, r.randf_range(-0.03, 0.03)))
	_collision(n, Vector3(1.4, 0.8, 0.8), Vector3(0, 0.4, 0))
	return n


static func lit(graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = "Lit"
	n.scale = Vector3.ONE * 1.2
	var r := _hasard(graine + 9)
	_planche(n, Vector3(0.95, 0.3, 2.0), Vector3(0, 0.2, 0), BOIS_FONCE)
	# Matelas et couverture (tissu : on garde des teintes chaudes et passées).
	_planche(n, Vector3(0.85, 0.16, 1.9), Vector3(0, 0.42, 0), Color(0.78, 0.72, 0.6))
	_planche(n, Vector3(0.88, 0.08, 1.2), Vector3(0, 0.52, 0.32), Color(0.55, 0.22, 0.18), Vector3(r.randf_range(-0.03, 0.03), 0, 0.02))
	_planche(n, Vector3(0.6, 0.12, 0.35), Vector3(0, 0.56, -0.72), Color(0.86, 0.82, 0.72))
	_planche(n, Vector3(0.95, 0.7, 0.08), Vector3(0, 0.45, -1.0), BOIS[1])
	_collision(n, Vector3(0.95, 0.6, 2.0), Vector3(0, 0.3, 0))
	return n


static func tabouret(graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = "Tabouret"
	_planche(n, Vector3(0.38, 0.05, 0.38), Vector3(0, 0.45, 0), BOIS[graine % BOIS.size()])
	for p in [Vector2(-0.14, -0.14), Vector2(0.14, -0.14), Vector2(-0.14, 0.14), Vector2(0.14, 0.14)]:
		_planche(n, Vector3(0.05, 0.44, 0.05), Vector3(p.x, 0.22, p.y), BOIS_FONCE)
	return n


static func etagere(graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = "Etagere"
	n.scale = Vector3.ONE * 1.25
	var r := _hasard(graine + 13)
	for y in [0.0, 0.6, 1.2, 1.8]:
		_planche(n, Vector3(1.2, 0.04, 0.32), Vector3(0, y + 0.02, 0), BOIS[r.randi() % BOIS.size()])
	for x in [-0.58, 0.58]:
		_planche(n, Vector3(0.05, 1.86, 0.32), Vector3(x, 0.93, 0), BOIS_FONCE)
	# Quelques bocaux et livres (petites boîtes de couleur).
	for k in 7:
		var c: Color = [Color(0.5, 0.4, 0.3), Color(0.3, 0.42, 0.45), Color(0.6, 0.5, 0.3), Color(0.45, 0.25, 0.2)][k % 4]
		_planche(n, Vector3(0.1, r.randf_range(0.15, 0.3), 0.18), Vector3(-0.45 + k * 0.14, 0.62 + 0.6 * (k % 2) + 0.1, 0), c)
	_collision(n, Vector3(1.2, 1.9, 0.34), Vector3(0, 0.95, 0))
	return n


# ---------------------------------------------------------------- Petits objets (la vie d'une pièce)

static func _cyl(parent: Node3D, r_haut: float, r_bas: float, h: float, ou: Vector3, c: Color, segments := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_haut; cm.bottom_radius = r_bas; cm.height = h; cm.radial_segments = segments; cm.rings = 1
	mi.mesh = cm
	mi.material_override = _mat(c)
	mi.position = ou
	parent.add_child(mi)
	return mi


## Un objet par son nom : assiette, chope, carte, bougie, cordage, caisse_petrole, outils, filet, ciré, livre, bouteille.
static func objet(nom: String, graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = nom
	var r := _hasard(graine + nom.hash())
	match nom:
		"assiette":
			_cyl(n, 0.12, 0.09, 0.025, Vector3(0, 0.012, 0), Color(0.82, 0.8, 0.74), 16)
			_cyl(n, 0.07, 0.07, 0.01, Vector3(0, 0.026, 0), Color(0.55, 0.38, 0.2), 10)   # un reste de pain
		"chope":
			_cyl(n, 0.055, 0.06, 0.14, Vector3(0, 0.07, 0), Color(0.5, 0.36, 0.22))
			_planche(n, Vector3(0.02, 0.09, 0.05), Vector3(0.075, 0.075, 0), BOIS_FONCE)
		"carte":
			_planche(n, Vector3(0.5, 0.005, 0.36), Vector3(0, 0.003, 0), Color(0.84, 0.76, 0.56), Vector3(0, r.randf_range(-0.3, 0.3), 0))
			_planche(n, Vector3(0.18, 0.006, 0.12), Vector3(0.05, 0.006, 0.03), Color(0.36, 0.5, 0.45))   # une île dessinée
			_cyl(n, 0.012, 0.012, 0.18, Vector3(-0.2, 0.012, -0.1), Color(0.3, 0.2, 0.12), 6).rotation.z = PI / 2.0
		"bougie":
			_cyl(n, 0.05, 0.06, 0.02, Vector3(0, 0.01, 0), Color(0.45, 0.4, 0.3))
			_cyl(n, 0.022, 0.024, 0.12, Vector3(0, 0.08, 0), Color(0.92, 0.88, 0.75))
			var flamme := _cyl(n, 0.0, 0.012, 0.035, Vector3(0, 0.16, 0), Color(1, 0.75, 0.35), 6)
			var fm := StandardMaterial3D.new(); fm.albedo_color = Color(1, 0.75, 0.35); fm.emission_enabled = true
			fm.emission = Color(1, 0.65, 0.3); fm.emission_energy_multiplier = 4.0; fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flamme.material_override = fm
			flamme.set_meta("navigx_garder", true)
			var l := OmniLight3D.new(); l.light_color = Color(1, 0.68, 0.38); l.light_energy = 0.7; l.omni_range = 2.5
			l.omni_attenuation = 1.5; l.position = Vector3(0, 0.22, 0)
			n.add_child(l)
		"cordage":
			for k in 4:
				var mi := MeshInstance3D.new(); var tm := TorusMesh.new()
				tm.inner_radius = 0.16 - k * 0.012; tm.outer_radius = 0.22 - k * 0.012; tm.rings = 12; tm.ring_segments = 6
				mi.mesh = tm; mi.material_override = _mat(Color(0.62, 0.52, 0.34).darkened(k * 0.04))
				mi.position = Vector3(r.randf_range(-0.02, 0.02), 0.03 + k * 0.05, r.randf_range(-0.02, 0.02))
				n.add_child(mi)
		"caisse_petrole":
			_planche(n, Vector3(0.5, 0.36, 0.34), Vector3(0, 0.18, 0), BOIS[r.randi() % BOIS.size()])
			for x in [-0.23, 0.23]:
				_planche(n, Vector3(0.04, 0.37, 0.35), Vector3(x, 0.18, 0), BOIS_FONCE)
			_planche(n, Vector3(0.26, 0.12, 0.005), Vector3(0, 0.2, 0.172), Color(0.75, 0.62, 0.3))   # l'étiquette
			_cyl(n, 0.06, 0.06, 0.06, Vector3(0.12, 0.39, 0.05), Color(0.35, 0.36, 0.38))           # un bidon dessus
		"outils":
			# Une pelle et une gaffe appuyées au mur.
			var pelle := Node3D.new(); n.add_child(pelle); pelle.rotation.z = -0.25
			_cyl(pelle, 0.02, 0.02, 1.1, Vector3(0, 0.65, 0), Color(0.5, 0.36, 0.22), 6)
			_planche(pelle, Vector3(0.2, 0.26, 0.02), Vector3(0, 0.1, 0), Color(0.4, 0.4, 0.42))
			var gaffe := Node3D.new(); n.add_child(gaffe); gaffe.position.x = 0.35; gaffe.rotation.z = -0.18
			_cyl(gaffe, 0.018, 0.018, 1.6, Vector3(0, 0.8, 0), Color(0.45, 0.32, 0.2), 6)
			_planche(gaffe, Vector3(0.1, 0.03, 0.02), Vector3(0.04, 1.58, 0), Color(0.35, 0.35, 0.37))
		"filet":
			# Un filet de pêche suspendu : une grille de fils un peu affaissée.
			for i in 7:
				var y := 0.0 - i * 0.14
				_planche(n, Vector3(0.9, 0.012, 0.012), Vector3(0, y - sin(i * 0.5) * 0.02, 0), Color(0.55, 0.5, 0.38))
			for i in 8:
				_planche(n, Vector3(0.012, 0.9, 0.012), Vector3(-0.42 + i * 0.12, -0.42, 0), Color(0.55, 0.5, 0.38))
			for i in 3:
				_cyl(n, 0.035, 0.035, 0.03, Vector3(-0.3 + i * 0.3, -0.86, 0.02), Color(0.75, 0.45, 0.2), 8)   # flotteurs
		"cire":
			# Un vieux ciré jaune pendu à un clou.
			_planche(n, Vector3(0.04, 0.04, 0.08), Vector3(0, 0, -0.03), BOIS_FONCE)
			_planche(n, Vector3(0.5, 0.75, 0.08), Vector3(0, -0.42, 0), Color(0.78, 0.62, 0.18), Vector3(0, 0, r.randf_range(-0.05, 0.05)))
			_planche(n, Vector3(0.18, 0.5, 0.07), Vector3(-0.28, -0.35, 0), Color(0.72, 0.57, 0.16), Vector3(0, 0, 0.15))
			_planche(n, Vector3(0.18, 0.5, 0.07), Vector3(0.28, -0.35, 0), Color(0.72, 0.57, 0.16), Vector3(0, 0, -0.15))
		"livre":
			_planche(n, Vector3(0.22, 0.05, 0.16), Vector3(0, 0.025, 0), Color(0.42, 0.22, 0.16), Vector3(0, r.randf_range(-0.4, 0.4), 0))
		"bouteille":
			_cyl(n, 0.035, 0.04, 0.2, Vector3(0, 0.1, 0), Color(0.22, 0.38, 0.3))
			_cyl(n, 0.012, 0.03, 0.08, Vector3(0, 0.24, 0), Color(0.22, 0.38, 0.3))
		"poele":
			# Un petit poêle en fonte : sa porte rougeoie et réchauffe la pièce.
			_cyl(n, 0.32, 0.36, 0.75, Vector3(0, 0.45, 0), Color(0.16, 0.15, 0.15), 14)
			for p4 in [Vector2(-0.22, -0.22), Vector2(0.22, -0.22), Vector2(-0.22, 0.22), Vector2(0.22, 0.22)]:
				_planche(n, Vector3(0.06, 0.1, 0.06), Vector3(p4.x, 0.05, p4.y), Color(0.12, 0.12, 0.12))
			_cyl(n, 0.08, 0.08, 2.4, Vector3(0, 2.0, 0), Color(0.18, 0.17, 0.17), 10)
			var porte := _planche(n, Vector3(0.3, 0.22, 0.04), Vector3(0, 0.42, 0.34), Color(1, 0.5, 0.2))
			var pm := StandardMaterial3D.new(); pm.albedo_color = Color(1, 0.5, 0.2); pm.emission_enabled = true
			pm.emission = Color(1, 0.42, 0.12); pm.emission_energy_multiplier = 3.0
			porte.material_override = pm
			porte.set_meta("navigx_garder", true)
			var l := OmniLight3D.new(); l.light_color = Color(1, 0.5, 0.22); l.light_energy = 2.2; l.omni_range = 7.0
			l.omni_attenuation = 1.3; l.position = Vector3(0, 0.6, 0.7)
			n.add_child(l)
			_collision(n, Vector3(0.75, 0.9, 0.75), Vector3(0, 0.45, 0))
		"chaise":
			_planche(n, Vector3(0.42, 0.05, 0.42), Vector3(0, 0.45, 0), BOIS[1])
			for p in [Vector2(-0.17, -0.17), Vector2(0.17, -0.17), Vector2(-0.17, 0.17), Vector2(0.17, 0.17)]:
				_planche(n, Vector3(0.05, 0.45, 0.05), Vector3(p.x, 0.22, p.y), BOIS_FONCE)
			_planche(n, Vector3(0.42, 0.5, 0.05), Vector3(0, 0.72, -0.19), BOIS[2])
	return n
