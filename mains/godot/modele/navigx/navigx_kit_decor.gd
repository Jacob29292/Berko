# Kit Navigx — décors construits en code : quai sur pilotis (avec échelle praticable), ruines, épave, entrée de grotte.
# Convention : le nœud « jeu » passé en paramètre a une fonction hauteur(x, z) -> float (hauteur du sol).
# Le décor construit en code avec les kits (même volume, même shader peint que les bâtiments) :
# le quai, les ruines de la butte ouest, l'entrée de la grotte, l'épave de la plage.
# Bible artistique : tout est épais, biseauté, un peu de travers, usé aux arêtes, plus sombre au pied.
class_name KitDecor
extends RefCounted

const BOIS_QUAI := [Color(0.55, 0.42, 0.3), Color(0.5, 0.39, 0.29), Color(0.6, 0.47, 0.34), Color(0.47, 0.4, 0.33)]
const BOIS_MOUILLE := Color(0.26, 0.24, 0.18)    # le bas des pilotis : mouillé, algues
const PIERRE_CHAUDE := Color(0.62, 0.54, 0.43)
## Les pilotis qui ont les pieds dans l'eau (l'écume animée s'y accroche, voir ecume.gd).
static var pilotis_dans_eau: Array[Vector3] = []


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
	pilotis_dans_eau.clear()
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
			# De l'écume au pied des pilotis qui sont dans l'eau.
			# (2e passe : l'anneau fixe est remplacé par de l'écume animée qui tourne et dérive, voir ecume.gd.)
			if bas < -0.3:
				pilotis_dans_eau.append(Vector3(p.x, 0.06, p.z))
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
	# L'échelle se monte pour de vrai (2e passe : tombé à l'eau, le gardien ne pouvait plus remonter sur le quai) :
	# une rampe invisible de 40° environ part du fond, au pied de l'échelle, jusqu'au bord du plancher.
	var bas_e: Vector3 = pe + cote * 1.9
	bas_e.y = float(jeu.hauteur(bas_e.x, bas_e.z))
	var haut_e: Vector3 = pe - cote * 0.15 + Vector3(0, niveau, 0)
	var rampe := StaticBody3D.new(); rampe.name = "RampeEchelle"
	var fr := CollisionShape3D.new(); var br := BoxShape3D.new()
	br.size = Vector3(0.9, 0.12, bas_e.distance_to(haut_e))
	fr.shape = br; rampe.add_child(fr)
	rampe.transform = Transform3D(Basis.looking_at((haut_e - bas_e).normalized(), Vector3.UP), (bas_e + haut_e) / 2.0 - Vector3(0, 0.06, 0))
	n.add_child(rampe)
	n.set_meta("echelle", [bas_e, haut_e])
	# La barque du gardien, amarrée le long du quai (c'est comme ça qu'il est arrivé), avec son bout.
	var tb := casse * 0.8
	var pb := a.lerp(b, tb) - cote * (largeur * 0.5 + 1.25)
	var barque: Node3D = KitObjets.barque(r)
	n.add_child(barque)
	barque.global_position = Vector3(pb.x, 0.3, pb.z)   # au-dessus des vagues (sinon l'eau passe dans la coque)
	barque.rotation = Vector3(0.02, atan2(dir.x, dir.z) + PI / 2.0 + 0.08, 0.03)
	barque.set_script(load("res://navigx/navigx_flotte.gd"))
	var bitte := a.lerp(b, 0.2) - cote * (largeur * 0.5 - 0.15) + Vector3(0, niveau + 0.45, 0)
	var proue: Vector3 = barque.global_transform * Vector3(2.0, 0.7, 0)
	var stc := KitBois._lot()
	var milieu := (bitte + proue) / 2.0 + Vector3(0, -0.35, 0)
	KitDecor._poutre(stc, bitte, milieu, 0.035, 0.035, KitObjets.CORDE, 0.0, 0.0)
	KitDecor._poutre(stc, milieu, proue, 0.035, 0.035, KitObjets.CORDE, 0.0, 0.0)
	KitBois._fermer(n, stc, "Bout")
	n.set_meta("niveau", niveau)
	return n


# ------------------------------------------------------------------ Les ruines

## Un mur de pierres de tailles variées, assise par assise, avec un profil de hauteur cassé (haut près de l'angle,
## sommet irrégulier) et un cœur de mortier sombre derrière les pierres (on voit les joints en creux).
static func _mur_pierres(n: Node3D, r: RandomNumberGenerator, depart: Vector3, sens: Vector3, lm: float, h_max: float, ep: float, sol_de: Callable) -> void:
	var angle := atan2(sens.x, sens.z) - PI / 2.0
	var lat := sens.cross(Vector3.UP).normalized()
	var graine := r.randf() * 100.0
	var profil := func(x: float) -> float:
		var t := clampf(x / lm, 0.0, 1.0)
		var bosse := 0.65 + 0.35 * sin(t * 9.0 + graine) * sin(t * 3.7 + graine * 0.5)
		return h_max * pow(1.0 - t, 0.55) * bosse
	# Cœur de mortier (un peu en retrait, plus sombre), qui suit le profil par tronçons de 1 m.
	var x := 0.0
	while x < lm:
		var lx := minf(1.0, lm - x)
		var hm: float = profil.call(x + lx / 2.0) - 0.15
		if hm > 0.2:
			var p := depart + sens * (x + lx / 2.0)
			var sol: float = sol_de.call(p)
			KitPierre._bloc(n, Vector3(lx, hm, ep - 0.16), p + Vector3(0, sol - 0.2 + hm / 2.0, 0), angle, Color(0.42, 0.38, 0.32))
			KitPierre._collision_box(n, Vector3(lx, hm, ep), p + Vector3(0, sol - 0.2 + hm / 2.0, 0), angle)
		x += lx
	# Les pierres, assise par assise, en quinconce.
	var y := 0.0
	var assise := 0
	while y < h_max:
		var hb := r.randf_range(0.28, 0.5)
		x = r.randf_range(-0.3, 0.0) if assise % 2 == 0 else r.randf_range(-0.7, -0.4)
		while x < lm:
			var lb := r.randf_range(0.38, 1.15)
			var x0 := maxf(x, 0.0); var x1 := minf(x + lb, lm)
			x += lb
			if x1 - x0 < 0.2:
				continue
			var xm := (x0 + x1) / 2.0
			if y + hb * 0.5 > profil.call(xm):
				continue
			var p := depart + sens * xm
			var sol: float = sol_de.call(p)
			for face in [-1.0, 1.0]:
				var ton := PIERRE_CHAUDE.darkened(r.randf_range(0.0, 0.25)).lerp(Color(0.68, 0.55, 0.38), r.randf() * 0.35)
				var t := Vector3(x1 - x0 - 0.05, hb - 0.04, ep * 0.5 + r.randf_range(-0.04, 0.05))
				KitPierre._bloc(n, t, p + lat * face * (ep * 0.25 + r.randf_range(-0.02, 0.02)) + Vector3(0, sol - 0.2 + y + hb / 2.0, 0), angle + r.randf_range(-0.035, 0.035), ton)
		y += hb
		assise += 1


## Les ruines de la butte ouest : un ancien poste de guet. Dalles qui suivent la pente et s'enfoncent, de tailles
## variées, certaines soulevées ou cassées en deux, herbe dans les joints ; trois murs de pierres de tailles variées au
## sommet cassé ; un encadrement de porte massif ; un muret de soutènement côté aval ; colonnes et blocs tombés.
static func ruines(jeu: Node3D, o: Vector3, r: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new(); n.name = "Ruines"
	jeu.add_child(n)
	var y0 := float(jeu.hauteur(o.x, o.z)) - 0.15
	n.global_position = Vector3(o.x, y0, o.z)
	n.rotation.y = 0.35
	var sol_de := func(p: Vector3) -> float:
		var m := n.global_transform * Vector3(p.x, 0, p.z)
		return float(jeu.hauteur(m.x, m.z)) - y0
	var normale_de := func(p: Vector3) -> Vector3:
		var e := 0.5
		var hx: float = sol_de.call(p + Vector3(e, 0, 0)) - sol_de.call(p - Vector3(e, 0, 0))
		var hz: float = sol_de.call(p + Vector3(0, 0, e)) - sol_de.call(p - Vector3(0, 0, e))
		return Vector3(-hx, 2.0 * e, -hz).normalized()
	var cote := 9.0
	var herbe: PackedScene = null
	var ch: String = jeu.trouver(["grass_common_short"]) if jeu.has_method("trouver") else ""
	if ch != "":
		herbe = load(ch)
	# Dalles : une grille irrégulière (rangées de largeurs variées), chaque dalle suit la pente et s'enfonce.
	var st_mousse := KitBois._lot()
	var z := -cote / 2.0
	while z < cote / 2.0:
		var lz := r.randf_range(0.7, 1.5)
		var x := -cote / 2.0 + r.randf_range(-0.3, 0.0)
		while x < cote / 2.0:
			var lx := r.randf_range(0.6, 1.6)
			var c := Vector3(x + lx / 2.0, 0, z + lz / 2.0)
			x += lx
			if r.randf() < 0.18 or absf(c.x) > cote / 2.0 or absf(c.z) > cote / 2.0:
				continue
			var nrm: Vector3 = normale_de.call(c)
			var bx := (Vector3.RIGHT - nrm * nrm.dot(Vector3.RIGHT)).normalized()
			var bz := bx.cross(nrm).normalized()
			var base := Basis(bx, nrm, bz) * Basis(Vector3.UP, r.randf_range(-0.06, 0.06))
			var souleve := r.randf() < 0.12
			if souleve:
				base = base * Basis(Vector3.RIGHT, r.randf_range(0.12, 0.25))
			var ep := r.randf_range(0.16, 0.24)
			# Roche chaude (critique : sous la lune, les dalles viraient au gris) ; saturation < 0,4 : reste « pierre ».
			var tirage := r.randf()   # un seul tirage : le générateur est partagé avec le jeu (ne pas déplacer la suite du décor)
			var ton := PIERRE_CHAUDE.lerp(Color(0.8, 0.67, 0.5), 0.5 + 0.4 * tirage).darkened(fposmod(tirage * 7.31, 1.0) * 0.12)
			var ou := Vector3(c.x, sol_de.call(c) - ep * 0.35 + (0.08 if souleve else 0.0), c.z)
			# Revue DA 3 (« des tuiles toutes pareilles posées sur l'herbe ») : une 2e source de hasard, tirée de la place de
			# la dalle (le générateur r est partagé avec le jeu : on y tire exactement autant qu'avant, sinon tout le décor
			# de l'île bouge). Tailles plus inégales, enfoncées à des profondeurs différentes, quelques-unes manquantes,
			# certaines penchées ; mousse et herbe dans les joints.
			var rl := RandomNumberGenerator.new(); rl.seed = hash(Vector2i(roundi(c.x * 10.0), roundi(c.z * 10.0)))
			var manque := rl.randf() < 0.1
			var echelle := rl.randf_range(0.85, 1.02)
			ou.y += rl.randf_range(-0.035, 0.03)   # (vérifié à l'image : à -0,1 m, la plupart disparaissaient sous l'herbe)
			if rl.randf() < 0.2:
				base = base * Basis(Vector3.FORWARD, rl.randf_range(-0.14, 0.14))
			if r.randf() < 0.18:
				# Cassée en deux : deux morceaux avec une fente.
				for s in [-1.0, 1.0]:
					var t_c := ton.darkened(r.randf_range(0.0, 0.08))
					if not manque:
						KitPierre._bloc_xf(n, Vector3(lx / 2.0 - 0.09, ep, lz - 0.08) * Vector3(echelle, 1.0, echelle), Transform3D(base * Basis(Vector3.FORWARD, s * 0.04), ou + base.x * s * lx * 0.25), t_c, 1.8)
			else:
				# Une grande dalle plate se lisait comme un aplat sans texture : elle est faite de 2 à 4 pierres
				# jointoyées, chacune un peu plus haute ou plus basse et de teinte différente.
				var nx := 2 if lx > 0.9 else 1
				var nz := 2 if lz > 0.9 else 1
				for ix in nx:
					for iz in nz:
						var sx := (lx - 0.07) / nx; var sz := (lz - 0.07) / nz
						var dec := base.x * ((ix + 0.5) * sx - (lx - 0.07) * 0.5) + base.z * ((iz + 0.5) * sz - (lz - 0.07) * 0.5)
						var b2 := base * Basis.from_euler(Vector3(r.randf_range(-0.04, 0.04), r.randf_range(-0.05, 0.05), r.randf_range(-0.04, 0.04)))
						var ep2 := ep * r.randf_range(0.85, 1.1)
						var dy := r.randf_range(-0.02, 0.025)
						var t_p := ton.darkened(r.randf_range(-0.06, 0.12))
						if manque or rl.randf() < 0.08:
							continue
						var e2 := echelle * rl.randf_range(0.9, 1.0)
						KitPierre._bloc_xf(n, Vector3(sx - 0.05, ep2, sz - 0.05) * Vector3(e2, 1.0, e2), Transform3D(b2, ou + dec + base.y * (dy + rl.randf_range(-0.02, 0.015))), t_p, rl.randf_range(1.2, 2.2))
			# Mousse et herbe rase dans les joints (petites plaques plates, vert sombre), et à la place des dalles manquantes.
			for k in (3 if manque else rl.randi_range(0, 2)):
				var pj := c + Vector3(rl.randf_range(-0.5, 0.5) * lx, 0.0, rl.randf_range(-0.5, 0.5) * lz)
				var rm := Vector3(rl.randf_range(0.12, 0.3), 0.025, rl.randf_range(0.06, 0.16)) * (1.6 if manque else 1.0)
				var xm := Transform3D(Basis(Vector3.UP, rl.randf() * TAU) * Basis.from_scale(Vector3(-1, 1, 1)), Vector3(pj.x, sol_de.call(pj) + 0.01, pj.z))
				KitObjets.ellipsoide(st_mousse, xm, rm, Color(0.24, 0.33, 0.17).lerp(Color(0.36, 0.4, 0.2), rl.randf()), Color(-1, 0, 0), 3, 7)
			if herbe != null and r.randf() < 0.35:
				var hb := herbe.instantiate() as Node3D
				n.add_child(hb)
				hb.position = Vector3(c.x + lx / 2.0, sol_de.call(c) - 0.02, c.z + r.randf_range(-lz, lz) * 0.4)
				hb.scale = Vector3.ONE * r.randf_range(0.5, 0.8)
				hb.rotation.y = r.randf() * TAU
		z += lz
	KitBois._fermer(n, st_mousse, "Mousse").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Des gravats au pied des murs (petites pierres à facettes, tirées sans toucher au générateur du jeu).
	var rg := RandomNumberGenerator.new(); rg.seed = 1717
	var st_gravats := KitBois._lot()
	for k in 26:
		var cote_m := rg.randi() % 3
		var u := rg.randf_range(-0.5, 0.5) * cote
		var pg := Vector3(u, 0, -cote / 2.0 + rg.randf_range(0.3, 1.1)) if cote_m == 0 else Vector3((-1.0 if cote_m == 1 else 1.0) * (cote / 2.0 - rg.randf_range(0.3, 1.1)), 0, u * 0.8)
		var rr := Vector3(rg.randf_range(0.06, 0.2), 0.0, rg.randf_range(0.05, 0.16)); rr.y = rr.x * rg.randf_range(0.5, 0.8)
		var xg := Transform3D(Basis.from_euler(Vector3(rg.randf_range(-0.3, 0.3), rg.randf() * TAU, rg.randf_range(-0.3, 0.3))) * Basis.from_scale(Vector3(-1, 1, 1)), Vector3(pg.x, sol_de.call(pg) + rr.y * 0.3, pg.z))
		KitObjets.ellipsoide(st_gravats, xg, rr, PIERRE_CHAUDE.darkened(rg.randf_range(0.05, 0.3)), PIERRE_CHAUDE.darkened(0.45), 3, 6)
	KitBois._fermer(n, st_gravats, "Gravats")
	# Trois murs (nord, ouest, est), pierres de tailles variées, sommet cassé.
	_mur_pierres(n, r, Vector3(-cote / 2.0, 0, -cote / 2.0), Vector3(1, 0, 0), cote, 2.6, 0.8, sol_de)
	_mur_pierres(n, r, Vector3(-cote / 2.0, 0, -cote / 2.0 + 0.4), Vector3(0, 0, 1), cote * 0.8, 2.3, 0.8, sol_de)
	_mur_pierres(n, r, Vector3(cote / 2.0, 0, -cote / 2.0 + 0.4), Vector3(0, 0, 1), cote * 0.55, 1.6, 0.8, sol_de)
	# L'encadrement de porte (sud) : montants larges en grosses pierres, linteau massif d'un seul bloc.
	var porte := Vector3(0.8, 0, cote / 2.0)
	var sol_p: float = sol_de.call(porte)
	var haut_porte := 3.2
	for s in [-1.0, 1.0]:
		var y := sol_p - 0.2
		var k := 0
		while y < sol_p + haut_porte:
			var hb := r.randf_range(0.5, 0.75)
			var larg := 0.9 if k % 2 == 0 else 0.75
			_pierre(n, r, Vector3(larg, hb - 0.03, 0.9), porte + Vector3(s * (1.25 + larg / 2.0), y + hb / 2.0, r.randf_range(-0.03, 0.03)), r.randf_range(-0.03, 0.03))
			y += hb
			k += 1
	# Linteau en trois pierres (deux sommiers et une clé plus haute), au lieu d'une seule « planche » de pierre plate.
	_pierre(n, r, Vector3(1.75, 0.8, 1.0), porte + Vector3(-1.5, sol_p + haut_porte + 0.24, 0), 0.03)
	_pierre(n, r, Vector3(1.75, 0.8, 1.0), porte + Vector3(1.5, sol_p + haut_porte + 0.24, 0), -0.03)
	_pierre(n, r, Vector3(1.15, 1.0, 1.08), porte + Vector3(0.0, sol_p + haut_porte + 0.34, 0), 0.0)
	# Muret de soutènement côté aval (là où la butte descend le plus).
	var aval := Vector3.ZERO; var plus_bas := INF
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var hd: float = sol_de.call(d * (cote / 2.0 + 1.5))
		if hd < plus_bas:
			plus_bas = hd; aval = d
	var lat := aval.cross(Vector3.UP)
	var debut_s := aval * (cote / 2.0 + 0.9) - lat * (cote / 2.0)
	_mur_pierres(n, r, debut_s, lat, cote, 1.1, 0.7, sol_de)
	# Deux bases de colonnes et des blocs tombés (posés de travers, à moitié enfoncés).
	for c in [Vector3(2.2, 0, -1.5), Vector3(-1.8, 0, 1.6)]:
		var sol: float = sol_de.call(c)
		# La base de colonne : deux pierres empilées, un peu de travers et ébréchées (une seule dalle plate se
		# lisait comme un carré de terrain sans texture sous la lumière de la lanterne).
		KitPierre._bloc_xf(n, Vector3(1.15, 0.32, 1.05), Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.06, 0.06), r.randf(), r.randf_range(-0.06, 0.06))), c + Vector3(0, sol + 0.02, 0)), PIERRE_CHAUDE.darkened(r.randf_range(0.1, 0.25)))
		KitPierre._bloc_xf(n, Vector3(0.85, 0.24, 0.8), Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.08, 0.08), r.randf(), r.randf_range(-0.08, 0.08))), c + Vector3(0.05, sol + 0.27, -0.04)), PIERRE_CHAUDE.darkened(r.randf_range(0.0, 0.18)))
		KitPierre._collision_box(n, Vector3(1.15, 0.5, 1.05), c + Vector3(0, sol + 0.12, 0), 0.0)
		var h := r.randf_range(0.7, 1.7)
		KitPierre._bloc(n, Vector3(0.66, h, 0.66), c + Vector3(0, sol + 0.25 + h / 2.0, 0), r.randf(), PIERRE_CHAUDE.darkened(0.1))
		KitPierre._collision_box(n, Vector3(0.66, h, 0.66), c + Vector3(0, sol + 0.25 + h / 2.0, 0), 0.0)
	for k in 8:
		var p := Vector3(r.randf_range(-cote * 0.75, cote * 0.75), 0, r.randf_range(-cote * 0.75, cote * 0.75))
		if absf(p.x - porte.x) < 2.5 and absf(p.z - porte.z) < 2.5:
			continue
		var sol: float = sol_de.call(p)
		var t := Vector3(r.randf_range(0.5, 1.1), r.randf_range(0.35, 0.55), r.randf_range(0.5, 0.9))
		KitPierre._bloc_xf(n, t, Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), r.randf() * TAU, r.randf_range(-0.3, 0.3))), p + Vector3(0, sol + t.y * 0.2, 0)), PIERRE_CHAUDE.darkened(r.randf_range(0.05, 0.3)))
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
	# La lanterne de la potence est allumée : une lueur chaude qui signale l'entrée de loin.
	var lan := KitObjets.lanterne(true, 2.6, 10.0)
	n.add_child(lan)
	lan.position = pieu + Vector3(-0.85, 1.85, 0)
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

const BOIS_DELAVE := [Color(0.72, 0.58, 0.42), Color(0.66, 0.52, 0.37), Color(0.76, 0.63, 0.47), Color(0.62, 0.5, 0.38)]


## Une coque de bateau (membrures en arc, bordages, plat-bord) dans un SurfaceTool. Renvoie rien ; « trou » = les
## bordages arrachés (t0, t1, rang0, rang1) sur le flanc +Z. Servira aussi pour la barque (petite).
static func coque(st: SurfaceTool, r: RandomNumberGenerator, long: float, larg: float, creux: float, membrures: int, teintes: Array, trou := Vector4(-1, -1, 0, 0), manque := 0.0, ep := 0.08) -> void:
	var forme := func(t: float) -> Vector2:
		var w := sin(clampf(t, 0.0, 1.0) * PI * 0.94 + 0.1)
		return Vector2(larg / 2.0 * pow(maxf(w, 0.0), 0.6), creux * (0.82 + 0.18 * maxf(w, 0.0)))
	var section := func(t: float, ang: float, s: float, dehors: float) -> Vector3:
		var f: Vector2 = forme.call(t)
		# Arc de la membrure : demi-ellipse aplatie au fond (une vraie coque, pas un U carré).
		return Vector3(-long / 2.0 + t * long, f.y * (1.0 - cos(ang)) + 0.05, s * (f.x * pow(sin(ang), 0.8) + dehors))
	var fonce := KitBois.BOIS_FONCE.lightened(0.25)
	KitDecor._poutre(st, Vector3(-long / 2.0 - 0.2, 0.0, 0), Vector3(long / 2.0, 0.0, 0), 0.3, 0.32, fonce)
	KitDecor._poutre(st, Vector3(long / 2.0 - 0.15, -0.05, 0), Vector3(long / 2.0 + creux * 0.5, creux + 0.45, 0), 0.28, 0.3, fonce)
	KitDecor._poutre(st, Vector3(-long / 2.0, -0.05, 0), Vector3(-long / 2.0 - creux * 0.18, creux + 0.15, 0), 0.28, 0.3, fonce)
	# Membrures : arcs en 7 segments de chaque côté.
	for i in membrures:
		var t := float(i) / (membrures - 1)
		for s in [-1.0, 1.0]:
			var prec: Vector3 = section.call(t, 0.0, s, 0.0)
			for k in 7:
				var ang := (k + 1) / 7.0 * PI / 2.0
				var p: Vector3 = section.call(t, ang, s, 0.0)
				KitDecor._poutre(st, prec, p, 0.13, 0.16, fonce.lightened(r.randf_range(0.0, 0.1)))
				prec = p
	# Bordages : 7 rangées par flanc, planches qui couvrent 2 à 4 intervalles de membrures.
	for s in [-1.0, 1.0]:
		for rg in 7:
			var ang := (rg + 0.5) / 7.0 * PI / 2.0
			# Une longue planche continue de l'étrave à la poupe, en petits tronçons qui suivent la courbe
			# (une seule teinte par rangée, légèrement variée : on lit une planche, pas des briques).
			var c_rang: Color = teintes[r.randi() % teintes.size()].darkened(r.randf_range(-0.04, 0.08))
			var nb_t := (membrures - 1) * 2
			for ti in nb_t:
				var t0 := float(ti) / nb_t; var t1 := float(ti + 1) / nb_t
				var dans_trou: bool = s > 0.0 and t0 >= trou.x and t1 <= trou.y and rg >= int(trou.z) and rg <= int(trou.w)
				if dans_trou or r.randf() < manque:
					continue
				var p0: Vector3 = section.call(t0, ang, s, 0.09)
				var p1: Vector3 = section.call(t1, ang, s, 0.09)
				KitDecor._poutre(st, p0 - (p1 - p0) * 0.03, p1 + (p1 - p0) * 0.03, ep, (PI / 2.0 / 7.0) * creux * 1.35, c_rang.darkened(r.randf_range(-0.02, 0.03)), s * (ang - PI / 2.0), 0.05)
	# Plat-bord.
	for s in [-1.0, 1.0]:
		var prec: Vector3 = section.call(0.0, PI / 2.0, s, 0.0)
		for i in range(1, membrures):
			var t := float(i) / (membrures - 1)
			var p: Vector3 = section.call(t, PI / 2.0, s, 0.0)
			var dans_trou: bool = s > 0.0 and t > trou.x and t < trou.y
			if not dans_trou:
				KitDecor._poutre(st, prec + Vector3(0, 0.06, 0), p + Vector3(0, 0.06, 0), 0.16, 0.12, fonce.lightened(0.1))
			prec = p


## Une épave de 10,5 m échouée, couchée sur le flanc, à moitié ensablée : coque courbe lisible, un grand trou
## dans le flanc (on peut entrer), mât cassé couché dans le sable, planches éparpillées, bois délavé par le sel.
static func epave(jeu: Node3D, ou: Vector3, tourne: float, r: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new(); n.name = "Epave"
	jeu.add_child(n)
	var sol := float(jeu.hauteur(ou.x, ou.z))
	n.global_position = Vector3(ou.x, sol - 0.45, ou.z)
	n.rotation = Vector3(0, tourne, 0.0)
	var coque_n := Node3D.new(); coque_n.name = "Coque"
	n.add_child(coque_n)
	coque_n.rotation = Vector3(-0.52, 0, 0.05)      # couchée sur le flanc -Z, le trou (flanc +Z) vers le ciel et la plage
	var long := 10.5; var larg := 3.8; var creux := 2.0
	var st := KitBois._lot()
	coque(st, r, long, larg, creux, 15, BOIS_DELAVE, Vector4(0.32, 0.62, 1, 5), 0.02, 0.09)
	# Le mât cassé, encore dans son emplanture.
	KitBois.boite(st, _xf(Vector3(0.8, creux * 0.9, 0), Vector3(0, 0, -0.12)), Vector3(0.36, creux * 1.8, 0.36), BOIS_DELAVE[3].darkened(0.15), 0.08, 0.3)
	KitBois._fermer(coque_n, st, "Coque")
	# Collisions : fond, flanc bas, flanc haut en deux morceaux autour du trou, bouts.
	var col := func(taille: Vector3, ou2: Vector3) -> void:
		var c := StaticBody3D.new(); var f := CollisionShape3D.new(); var b := BoxShape3D.new()
		b.size = taille; f.shape = b; c.add_child(f); c.position = ou2
		coque_n.add_child(c)
	col.call(Vector3(long, 0.3, larg * 0.6), Vector3(0, 0.15, 0))
	col.call(Vector3(long, creux, 0.3), Vector3(0, creux / 2.0, -larg / 2.0))
	col.call(Vector3(long * 0.32, creux, 0.3), Vector3(-long * 0.34, creux / 2.0, larg / 2.0))
	col.call(Vector3(long * 0.38, creux, 0.3), Vector3(long * 0.31, creux / 2.0, larg / 2.0))
	# Le sable accumulé contre le flanc bas et qui remplit le fond : des monticules aplatis.
	var mat_sable := KitBois.mat_peint(Color(0.74, 0.6, 0.42), 0.0, 0.0)   # même teinte que le sable autour (la nuit)
	for k in 4:
		var tas := MeshInstance3D.new(); var sm := SphereMesh.new()
		sm.radius = 1.0; sm.height = 2.0; sm.radial_segments = 16; sm.rings = 8
		tas.mesh = sm; tas.material_override = mat_sable
		tas.position = Vector3(-long * 0.35 + k * long * 0.24, 0.1, -larg * 0.75 + r.randf_range(-0.3, 0.3))
		tas.scale = Vector3(r.randf_range(2.2, 3.0), r.randf_range(0.35, 0.55), r.randf_range(1.4, 2.0))
		n.add_child(tas)
	# Le haut du mât, couché dans le sable, et des planches éparpillées.
	var st2 := KitBois._lot()
	KitObjets.cylindre(st2, Transform3D(Basis.from_euler(Vector3(0, 0.3, PI / 2.0 - 0.06)), Vector3(4.5, 0.25, larg * 0.95)), 0.16, 0.12, 6.5, BOIS_DELAVE[1].darkened(0.1), 10)
	for k in 6:
		var p := Vector3(r.randf_range(-long * 0.6, long * 0.7), 0.42, r.randf_range(larg * 0.7, larg * 1.8))
		KitBois.boite(st2, _xf(p, Vector3(r.randf_range(-0.06, 0.06), r.randf() * TAU, r.randf_range(-0.06, 0.06))), Vector3(r.randf_range(1.2, 2.4), 0.07, 0.26), BOIS_DELAVE[r.randi() % 4].darkened(0.08), 0.02, 0.0)
	KitBois._fermer(n, st2, "Debris")
	n.set_meta("dispo_type", "epave")
	return n
