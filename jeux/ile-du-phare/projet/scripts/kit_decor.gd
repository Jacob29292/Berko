# Le décor construit en code avec les kits (même volume, même shader peint que les bâtiments) :
# le quai, les ruines de la butte ouest, l'entrée de la grotte, l'épave de la plage.
# Bible artistique : tout est épais, biseauté, un peu de travers, usé aux arêtes, plus sombre au pied.
class_name KitDecor
extends RefCounted

const BOIS_QUAI := [Color(0.55, 0.42, 0.3), Color(0.5, 0.39, 0.29), Color(0.6, 0.47, 0.34), Color(0.47, 0.4, 0.33)]
const BOIS_MOUILLE := Color(0.26, 0.24, 0.18)    # le bas des pilotis : mouillé, algues
const PIERRE_CHAUDE := Color(0.62, 0.54, 0.43)


static func _xf(ou: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), ou)


## Une poutre de a à b (section l x h), tournée pour suivre le segment.
static func _poutre(st: SurfaceTool, a: Vector3, b: Vector3, l: float, h: float, c: Color, roulis := 0.0, ombre := 0.2) -> void:
	var d := b - a
	var long := d.length()
	if long < 0.01:
		return
	var x := d / long
	var haut := Vector3.UP if absf(x.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var z := x.cross(haut).normalized()
	var y := z.cross(x).normalized()
	var bs := Basis(x, y, z) * Basis(Vector3.RIGHT, roulis)
	KitBois.boite(st, Transform3D(bs, (a + b) / 2.0), Vector3(long, h, l), c, minf(0.035, minf(l, h) * 0.2), ombre)


static func _pierre(n: Node3D, r: RandomNumberGenerator, taille: Vector3, ou: Vector3, angle: float, col := true) -> void:
	var ton := PIERRE_CHAUDE.darkened(r.randf_range(0.0, 0.22)).lerp(Color(0.66, 0.52, 0.36), r.randf() * 0.35)
	KitPierre._bloc(n, taille, ou, angle, ton)
	if col:
		KitPierre._collision_box(n, taille, ou, angle)


# ------------------------------------------------------------------ Le quai

## Le vieux quai : pilotis par paires (gros, octogonaux, mouillés en bas), chapeaux et longerons épais,
## contreventements en croix, planches de 9 cm de largeurs variées avec des jours, bittes d'amarrage, échelle,
## et le bout casse_ici qui s'affaisse dans l'eau. Renvoie le nœud (collision jusqu'à la cassure).
static func quai(jeu: Node3D, q: Dictionary, r: RandomNumberGenerator) -> Node3D:
	var a := Vector3(q["depart"][0], 0, q["depart"][1]); var b := Vector3(q["fin"][0], 0, q["fin"][1])
	var dir := (b - a).normalized()
	var cote := Vector3(-dir.z, 0, dir.x)
	var long := a.distance_to(b)
	var largeur: float = maxf(float(q["largeur"]), 3.0)       # règle ESPACE : on y passe à l'aise
	var casse: float = q["casse_a"]
	var n := Node3D.new(); n.name = "Quai"
	jeu.add_child(n)
	var niveau := maxf(float(jeu.hauteur(a.x, a.z)), 0.0) + 0.55
	var st := KitBois._lot()
	var affaisse := func(t: float) -> float:
		return 0.0 if t <= casse else (t - casse) / (1.0 - casse) * 1.2
	# Pilotis tous les 2,4 m.
	var n_pi := int(long / 2.4) + 1
	for k in n_pi:
		var t := float(k) / (n_pi - 1)
		var centre := a.lerp(b, t)
		var haut_y: float = niveau - 0.42 - affaisse.call(t)
		for s in [-1.0, 1.0]:
			var p: Vector3 = centre + cote * s * (largeur * 0.5 - 0.05)
			var bas := minf(float(jeu.hauteur(p.x, p.z)), 0.0) - 0.5
			var casse_ici := t > casse and r.randf() < 0.5
			var hy := haut_y - (r.randf_range(0.3, 0.9) if casse_ici else 0.0)
			var pen := Vector3(r.randf_range(-0.04, 0.04), 0, r.randf_range(-0.04, 0.04))
			KitBois.boite(st, _xf(Vector3(p.x, (bas + hy) / 2.0, p.z), pen), Vector3(0.36, hy - bas, 0.36), KitBois.BOIS_FONCE.lightened(0.08), 0.1, 0.0)
			# Le bas mouillé (algues, coquillages) : un manchon plus sombre jusqu'à la marée haute.
			var mouille := minf(0.35, hy) - bas
			if mouille > 0.1:
				KitBois.boite(st, _xf(Vector3(p.x, bas + mouille / 2.0, p.z), pen), Vector3(0.39, mouille, 0.39), BOIS_MOUILLE, 0.1, 0.1)
		# Chapeau (poutre transversale) sur chaque paire.
		if t <= casse + 0.05:
			_poutre(st, centre - cote * (largeur * 0.5 + 0.3) + Vector3(0, haut_y + 0.12, 0), centre + cote * (largeur * 0.5 + 0.3) + Vector3(0, haut_y + 0.12, 0), 0.26, 0.26, KitBois.BOIS_FONCE, 0.0, 0.25)
		# Croix de contreventement entre deux paires.
		if k < n_pi - 1 and t < casse:
			var suivant := a.lerp(b, float(k + 1) / (n_pi - 1))
			for s in [-1.0, 1.0]:
				var p0: Vector3 = centre + cote * s * (largeur * 0.5 + 0.12)
				var p1: Vector3 = suivant + cote * s * (largeur * 0.5 + 0.12)
				_poutre(st, p0 + Vector3(0, haut_y - 0.1, 0), p1 + Vector3(0, -0.1, 0), 0.07, 0.16, KitBois.BOIS_FONCE.lightened(0.05))
	# Longerons sous les planches.
	for s in [-0.33, 0.33]:
		var l0: Vector3 = a + cote * s * largeur + Vector3(0, niveau - 0.17, 0)
		var lc: Vector3 = a.lerp(b, casse) + cote * s * largeur + Vector3(0, niveau - 0.17, 0)
		_poutre(st, l0 - dir * 0.3, lc, 0.2, 0.24, KitBois.BOIS_FONCE.lightened(0.04))
		_poutre(st, lc, b + cote * s * largeur + Vector3(0, niveau - 0.17 - 1.2, 0), 0.2, 0.24, KitBois.BOIS_FONCE.lightened(0.02), r.randf_range(-0.1, 0.1))
	# Planches : 9 cm d'épaisseur, largeurs variées, jours entre elles, quelques-unes manquantes au bout.
	var d := 0.0
	while d < long:
		var lp := r.randf_range(0.22, 0.32)
		var t := (d + lp / 2.0) / long
		d += lp + r.randf_range(0.015, 0.04)
		if (t > casse and r.randf() < 0.4) or (t <= casse and r.randf() < 0.03):
			continue
		var p := a.lerp(b, t) + cote * r.randf_range(-0.06, 0.06)
		var y: float = niveau - 0.045 - affaisse.call(t)
		var rot := Vector3(r.randf_range(-0.02, 0.02) + (0.15 if t > casse else 0.0), atan2(dir.x, dir.z) + r.randf_range(-0.03, 0.03), r.randf_range(-0.015, 0.015))
		var c: Color = BOIS_QUAI[r.randi() % BOIS_QUAI.size()].darkened(r.randf_range(0.0, 0.1))
		KitBois.boite(st, _xf(Vector3(p.x, y + r.randf_range(-0.01, 0.01), p.z), rot), Vector3(largeur * r.randf_range(0.94, 1.0), 0.09, lp), c, 0.02, 0.15)
	# Bittes d'amarrage (gros poteaux courts qui dépassent du plancher), avec une corde enroulée sur l'une.
	for tt in [0.2, casse - 0.05]:
		for s in [-1.0, 1.0]:
			var p: Vector3 = a.lerp(b, tt) + cote * s * (largeur * 0.5 - 0.15)
			KitBois.boite(st, _xf(Vector3(p.x, niveau + 0.3, p.z), Vector3(0, r.randf(), 0)), Vector3(0.3, 0.6, 0.3), KitBois.BOIS_FONCE.lightened(0.1), 0.06, 0.25)
			KitBois.boite(st, _xf(Vector3(p.x, niveau + 0.62, p.z), Vector3(0, r.randf(), 0)), Vector3(0.38, 0.07, 0.38), KitBois.BOIS_FONCE, 0.03, 0.0)
	# Une échelle qui descend dans l'eau, côté large.
	var pe := a.lerp(b, casse * 0.6) + cote * (largeur * 0.5 + 0.08)
	for s in [-0.3, 0.3]:
		_poutre(st, pe + dir * s + Vector3(0, niveau + 0.6, 0), pe + dir * s + Vector3(0, -0.8, 0), 0.08, 0.1, KitBois.BOIS_FONCE.lightened(0.06))
	for k in 6:
		var y := niveau - 0.15 - k * 0.3
		_poutre(st, pe - dir * 0.34 + Vector3(0, y, 0), pe + dir * 0.34 + Vector3(0, y, 0), 0.07, 0.07, BOIS_QUAI[k % 4].darkened(0.2))
	KitBois._fermer(n, st, "Quai")
	# On marche sur le quai jusqu'à la cassure.
	var corps := StaticBody3D.new(); var f := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(largeur, 0.2, long * casse)
	f.shape = bx; corps.add_child(f)
	corps.position = a.lerp(b, casse / 2.0) + Vector3(0, niveau - 0.1, 0)
	corps.rotation.y = atan2(dir.x, dir.z)
	n.add_child(corps)
	for tt in [0.2, casse - 0.05]:
		for s in [-1.0, 1.0]:
			var p: Vector3 = a.lerp(b, tt) + cote * s * (largeur * 0.5 - 0.15)
			KitBois._collision(n, Vector3(0.4, 0.7, 0.4), Vector3(p.x, niveau + 0.35, p.z))
	n.set_meta("niveau", niveau)
	return n


# ------------------------------------------------------------------ Les ruines

## Les ruines de la butte ouest : un ancien poste de guet en pierre. Murs bas en L au sommet casse_ici en escalier,
## un encadrement de porte encore debout (jambages + linteau), des dalles de sol disjointes, deux bases de colonnes,
## des blocs tombés. Tout en pierre chaude, à la vraie taille, avec collisions.
static func ruines(jeu: Node3D, o: Vector3, r: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new(); n.name = "Ruines"
	jeu.add_child(n)
	var y0 := float(jeu.hauteur(o.x, o.z)) - 0.15
	n.global_position = Vector3(o.x, y0, o.z)
	n.rotation.y = 0.35
	var sol_de := func(p: Vector3) -> float:
		var m := n.global_transform * Vector3(p.x, 0, p.z)
		return float(jeu.hauteur(m.x, m.z)) - y0
	var cote := 9.0        # un carré de 9 m (règle ESPACE)
	# Dalles de sol, de travers, certaines manquantes ou soulevées.
	var pas := 1.15
	for i in int(cote / pas):
		for k in int(cote / pas):
			if r.randf() < 0.22:
				continue
			var p := Vector3(-cote / 2.0 + (i + 0.5) * pas + r.randf_range(-0.06, 0.06), 0.0, -cote / 2.0 + (k + 0.5) * pas + r.randf_range(-0.06, 0.06))
			var sol: float = sol_de.call(p)
			var t := Vector3(pas - r.randf_range(0.05, 0.14), r.randf_range(0.14, 0.22), pas - r.randf_range(0.05, 0.14))
			KitPierre._bloc(n, t, Vector3(p.x, sol + 0.02, p.z), r.randf_range(-0.08, 0.08), PIERRE_CHAUDE.darkened(r.randf_range(0.05, 0.3)))
	# Murs en L (nord et ouest), assises de blocs ; le haut est casse_ici en escalier.
	# Trois murs (nord, ouest, est) : on en voit toujours un, d'où qu'on arrive.
	var murs := [[Vector3(-cote / 2.0, 0, -cote / 2.0), Vector3(1, 0, 0), cote], [Vector3(-cote / 2.0, 0, -cote / 2.0), Vector3(0, 0, 1), cote * 0.8],
		[Vector3(cote / 2.0, 0, -cote / 2.0), Vector3(0, 0, 1), cote * 0.6]]
	for m in murs:
		var depart: Vector3 = m[0]; var sens: Vector3 = m[1]; var lm: float = m[2]
		var angle := atan2(sens.x, sens.z) - PI / 2.0
		var x := 0.0
		while x < lm:
			var lb := r.randf_range(0.55, 1.05)
			var reste := clampf(1.0 - x / lm, 0.0, 1.0)
			var assises := int(round(lerpf(1.0, 6.0, pow(reste, 0.7) * r.randf_range(0.7, 1.0))))
			var y := 0.0
			for a2 in assises:
				var hb := r.randf_range(0.34, 0.48)
				var p: Vector3 = depart + sens * (x + lb / 2.0)
				var sol: float = sol_de.call(p)
				if a2 == 0:
					y = sol - 0.15
				_pierre(n, r, Vector3(lb - 0.04, hb, 0.75 + r.randf_range(-0.06, 0.06)), p + Vector3(0, y + hb / 2.0, 0) + sens.cross(Vector3.UP) * r.randf_range(-0.04, 0.04), angle + r.randf_range(-0.03, 0.03))
				y += hb - 0.01
			x += lb
	# L'encadrement de porte encore debout, sur le côté sud : deux jambages et un linteau un peu de travers.
	var porte := Vector3(1.0, 0, cote / 2.0)
	var sol_p: float = sol_de.call(porte)
	for s in [-1.0, 1.0]:
		var y := sol_p - 0.1
		for k in 5:
			var hb := r.randf_range(0.55, 0.7)
			_pierre(n, r, Vector3(0.6, hb, 0.7), porte + Vector3(s * 1.35, y + hb / 2.0, 0), r.randf_range(-0.04, 0.04))
			y += hb - 0.01
		if s > 0:
			_pierre(n, r, Vector3(3.6, 0.6, 0.78), porte + Vector3(0.05, y + 0.28, 0), 0.03)
	# Deux bases de colonnes et des blocs tombés.
	for c in [Vector3(2.2, 0, -1.5), Vector3(-1.8, 0, 1.6)]:
		var sol: float = sol_de.call(c)
		_pierre(n, r, Vector3(1.0, 0.35, 1.0), c + Vector3(0, sol + 0.1, 0), r.randf())
		var h := r.randf_range(0.6, 1.6)
		KitPierre._bloc(n, Vector3(0.62, h, 0.62), c + Vector3(0, sol + 0.27 + h / 2.0, 0), r.randf(), PIERRE_CHAUDE.darkened(0.1))
		KitPierre._collision_box(n, Vector3(0.62, h, 0.62), c + Vector3(0, sol + 0.27 + h / 2.0, 0), 0.0)
	for k in 7:
		var p := Vector3(r.randf_range(-cote * 0.7, cote * 0.7), 0, r.randf_range(-cote * 0.7, cote * 0.7))
		if absf(p.x - porte.x) < 2.0 and absf(p.z - porte.z) < 2.5:
			continue
		var sol: float = sol_de.call(p)
		var t := Vector3(r.randf_range(0.5, 1.0), r.randf_range(0.35, 0.5), r.randf_range(0.6, 0.8))
		KitPierre._bloc_xf(n, t, Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.25, 0.25), r.randf() * TAU, r.randf_range(-0.25, 0.25))), p + Vector3(0, sol + t.y * 0.35, 0)), PIERRE_CHAUDE.darkened(r.randf_range(0.05, 0.3)))
	n.set_meta("dispo_type", "ruines")
	return n


# ------------------------------------------------------------------ L'entrée de la grotte

## Un cadre de mine en gros bois à la bouche de la grotte (deux poteaux, un chapeau, des jambes de force),
## des planches clouées en travers à moitié arrachées, une lanterne accrochée et des éboulis au pied.
static func entree_grotte(jeu: Node3D, bouche: Vector3, vers: Vector3, r: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new(); n.name = "EntreeGrotte"
	jeu.add_child(n)
	var sol := float(jeu.hauteur(bouche.x, bouche.z))
	n.global_position = Vector3(bouche.x, sol, bouche.z)
	n.rotation.y = atan2(vers.x, vers.z)
	var sol_de := func(p: Vector3) -> float:
		var m := n.global_transform * Vector3(p.x, 0, p.z)
		return float(jeu.hauteur(m.x, m.z)) - sol
	var st := KitBois._lot()
	# Un gros pieu planté à côté de la bouche, avec une potence et une lanterne : on voit l'entrée de loin.
	var pieu := Vector3(2.0, 0, 3.0)
	pieu.y = sol_de.call(pieu) - 0.2
	KitBois.boite(st, _xf(pieu + Vector3(0, 1.3, 0), Vector3(0.04, 0, -0.05)), Vector3(0.3, 3.0, 0.3), KitBois.BOIS_FONCE.lightened(0.06), 0.06, 0.35)
	_poutre(st, pieu + Vector3(0, 2.6, 0), pieu + Vector3(-0.9, 2.65, 0), 0.14, 0.16, KitBois.BOIS_FONCE)
	_poutre(st, pieu + Vector3(0, 2.0, 0), pieu + Vector3(-0.55, 2.6, 0), 0.1, 0.1, KitBois.BOIS_FONCE)
	# Des planches de l'ancienne barricade tombées par terre, devant l'entrée.
	for k in 4:
		var p := Vector3(r.randf_range(-1.4, 1.4), 0, r.randf_range(1.0, 2.6))
		p.y = sol_de.call(p) + 0.05 + k * 0.03
		KitBois.boite(st, _xf(p, Vector3(r.randf_range(-0.08, 0.08), r.randf() * TAU, r.randf_range(-0.08, 0.08))), Vector3(1.4, 0.07, 0.24), BOIS_QUAI[k], 0.02, 0.0)
	KitBois._fermer(n, st, "Pieu")
	KitBois._collision(n, Vector3(0.35, 3.0, 0.35), pieu + Vector3(0, 1.3, 0))
	KitBois._planche(n, Vector3(0.03, 0.35, 0.03), pieu + Vector3(-0.85, 2.45, 0), Color(0.2, 0.18, 0.15))
	KitBois._planche(n, Vector3(0.28, 0.38, 0.28), pieu + Vector3(-0.85, 2.1, 0), Color(0.3, 0.27, 0.22))
	var l := 3.6
	# Éboulis de part et d'autre.
	for k in 9:
		var s := -1.0 if k % 2 == 0 else 1.0
		var p := Vector3(s * r.randf_range(l / 2.0 + 0.3, l / 2.0 + 1.8), 0, r.randf_range(0.6, 2.4))
		p.y = sol_de.call(p)
		var t := Vector3(r.randf_range(0.35, 0.8), r.randf_range(0.25, 0.55), r.randf_range(0.35, 0.8))
		KitPierre._bloc_xf(n, t, Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), r.randf() * TAU, r.randf_range(-0.3, 0.3))), p + Vector3(0, t.y * 0.3, 0)), Color(0.55, 0.5, 0.42).darkened(r.randf_range(0.0, 0.25)))
	return n


# ------------------------------------------------------------------ L'épave

## Une petite épave échouée sur le sable, couchée sur le flanc : quille, étrave, membrures (côtes) qui sortent,
## bordages en partie arrachés, un tronçon de mât, du sable qui la recouvre à moitié.
static func epave(jeu: Node3D, ou: Vector3, tourne: float, r: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new(); n.name = "Epave"
	jeu.add_child(n)
	var sol := float(jeu.hauteur(ou.x, ou.z))
	n.global_position = Vector3(ou.x, sol - 0.2, ou.z)
	n.rotation = Vector3(0, tourne, 0.28)          # couchée sur le flanc
	var st := KitBois._lot()
	var long := 9.0; var larg := 3.2; var creux := 1.6
	var membrures := 13
	# La forme : demi-largeur et creux le long de la coque (pointue à l'avant, plus large à l'arrière).
	var forme := func(t: float) -> Vector2:
		var w := sin(clampf(t, 0.0, 1.0) * PI * 0.92 + 0.12)
		return Vector2(larg / 2.0 * pow(maxf(w, 0.0), 0.7), creux * (0.75 + 0.25 * maxf(w, 0.0)))
	# Quille et étrave.
	_poutre(st, Vector3(-long / 2.0 - 0.2, 0.0, 0), Vector3(long / 2.0, 0.0, 0), 0.3, 0.32, KitBois.BOIS_FONCE)
	_poutre(st, Vector3(long / 2.0 - 0.1, -0.05, 0), Vector3(long / 2.0 + 0.7, creux + 0.4, 0), 0.28, 0.3, KitBois.BOIS_FONCE)
	_poutre(st, Vector3(-long / 2.0, -0.05, 0), Vector3(-long / 2.0 - 0.25, creux + 0.1, 0), 0.28, 0.3, KitBois.BOIS_FONCE)
	# Membrures : des côtes en 4 segments de chaque côté ; certaines casse_icies net.
	for i in membrures:
		var t := float(i) / (membrures - 1)
		var x := -long / 2.0 + t * long
		var f: Vector2 = forme.call(t)
		for s in [-1.0, 1.0]:
			var prec := Vector3(x, 0.05, 0)
			var segs := 4 if r.randf() > 0.25 else r.randi_range(2, 3)
			for k in segs:
				var ang := (k + 1) / 4.0 * PI / 2.0
				var p := Vector3(x, f.y * (1.0 - cos(ang)) + 0.05, s * f.x * sin(ang))
				_poutre(st, prec, p, 0.14, 0.18, KitBois.BOIS_FONCE.lightened(0.05))
				prec = p
	# Bordages (planches de coque) : rangées le long de la coque, beaucoup arrachées sur le flanc du dessus.
	for s in [-1.0, 1.0]:
		for rg in 6:
			var ang := (rg + 0.5) / 6.0 * PI / 2.0
			var ti := 0
			while ti < membrures - 1:
				var long_pl := r.randi_range(2, 4)
				var tj := mini(ti + long_pl, membrures - 1)
				var manque := r.randf() < (0.3 if s > 0.0 else 0.04)
				if not manque:
					var t0 := float(ti) / (membrures - 1); var t1 := float(tj) / (membrures - 1)
					var f0: Vector2 = forme.call(t0); var f1: Vector2 = forme.call(t1)
					var p0 := Vector3(-long / 2.0 + t0 * long, f0.y * (1.0 - cos(ang)) + 0.05, s * (f0.x * sin(ang) + 0.08))
					var p1 := Vector3(-long / 2.0 + t1 * long, f1.y * (1.0 - cos(ang)) + 0.05, s * (f1.x * sin(ang) + 0.08))
					_poutre(st, p0, p1, 0.08, 0.3, BOIS_QUAI[r.randi() % 4].darkened(r.randf_range(0.05, 0.2)), s * (ang - PI / 2.0) * 0.8, 0.1)
				ti = tj
	# Plat-bord et tronçon de mât casse_ici.
	for s in [-1.0, 1.0]:
		var prec := Vector3.ZERO
		for i in membrures:
			var t := float(i) / (membrures - 1)
			var f: Vector2 = forme.call(t)
			var p := Vector3(-long / 2.0 + t * long, f.y + 0.08, s * f.x)
			if i > 0 and (s < 0.0 or r.randf() < 0.6):
				_poutre(st, prec, p, 0.16, 0.12, KitBois.BOIS_FONCE.lightened(0.1))
			prec = p
	KitBois.boite(st, _xf(Vector3(0.6, creux * 0.9, 0), Vector3(0, 0, -0.15)), Vector3(0.34, creux * 1.8, 0.34), KitBois.BOIS_FONCE.lightened(0.08), 0.08, 0.3)
	KitBois._fermer(n, st, "Coque")
	# Collision : une boîte qui suit la coque (on la contourne ou on monte un peu dessus).
	var corps := StaticBody3D.new(); var cf := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(long + 0.8, creux, larg * 0.8)
	cf.shape = bx; corps.add_child(cf)
	corps.position = Vector3(0, creux * 0.45, 0)
	n.add_child(corps)
	n.set_meta("dispo_type", "epave")
	return n
