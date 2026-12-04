# Kit Navigx — objets construits en code : tonneau, caisse, bouée, ancre, rame, lanterne (et lanterne_main), casier,
# cordage, filet, seau, barque, bois flotté, coquillages, algues, ciré pendu. Fonctions de base : cylindre, tore, ellipsoïde.
# Les petits objets « qui racontent » (bible artistique §8), faits en code avec le shader peint :
# tonneau, caisse, bouée, ancre, rame, lanterne, casier, cordage, filet qui sèche, seau.
# Ils se posent en GROUPES avec une intention (voir main.gd → _details), jamais semés au hasard.
# Chaque objet est un seul maillage (couleurs par sommet) + une collision simple pour les gros.
class_name KitObjets
extends RefCounted

const FER := Color(0.2, 0.19, 0.18)
const ROUILLE := Color(0.38, 0.22, 0.13)
const CORDE := Color(0.66, 0.55, 0.36)
const ROUGE_BOUEE := Color(0.72, 0.16, 0.1)
const BLANC_BOUEE := Color(0.88, 0.85, 0.78)


static func _xf(ou: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), ou)


## Un cylindre (ou tronc de cône) dans un SurfaceTool, couleurs par sommet ; les bords des disques comptent comme arêtes.
static func cylindre(st: SurfaceTool, xf: Transform3D, r_bas: float, r_haut: float, h: float, c: Color, seg := 12, ombre := 0.2) -> void:
	var nb := func(v: Vector3, n: Vector3, a: float, f: float) -> void:
		st.set_color(Color(c.r * f, c.g * f, c.b * f, a))
		st.set_normal((xf.basis * n).normalized())
		st.add_vertex(xf * v)
	for i in seg:
		var a0 := i * TAU / seg; var a1 := (i + 1) * TAU / seg
		var p00 := Vector3(cos(a0) * r_bas, 0, sin(a0) * r_bas); var p10 := Vector3(cos(a1) * r_bas, 0, sin(a1) * r_bas)
		var p01 := Vector3(cos(a0) * r_haut, h, sin(a0) * r_haut); var p11 := Vector3(cos(a1) * r_haut, h, sin(a1) * r_haut)
		var n0 := Vector3(cos(a0), (r_bas - r_haut) / maxf(h, 0.001), sin(a0)).normalized()
		var n1 := Vector3(cos(a1), (r_bas - r_haut) / maxf(h, 0.001), sin(a1)).normalized()
		var fb := 1.0 - ombre
		# Côté (sens horaire vu de dehors pour Godot).
		# (2e passe : l'ordre était inversé, les côtés étaient vus de l'intérieur ; on voyait au travers du chapeau.)
		nb.call(p00, n0, 0.0, fb); nb.call(p11, n1, 0.0, 1.0); nb.call(p01, n0, 0.0, 1.0)
		nb.call(p00, n0, 0.0, fb); nb.call(p10, n1, 0.0, fb); nb.call(p11, n1, 0.0, 1.0)
		# Dessus et dessous.
		nb.call(Vector3(0, h, 0), Vector3.UP, 0.0, 1.0); nb.call(p11, Vector3.UP, 1.0, 1.0); nb.call(p01, Vector3.UP, 1.0, 1.0)
		nb.call(Vector3.ZERO, Vector3.DOWN, 0.0, fb); nb.call(p00, Vector3.DOWN, 1.0, fb); nb.call(p10, Vector3.DOWN, 1.0, fb)


## Un tore (anneau) couché dans le plan XZ ; couleur donnée par segment (func(i) -> Color) ou unie.
static func tore(st: SurfaceTool, xf: Transform3D, R: float, r: float, c: Color, seg := 16, segr := 6, couleur_de: Callable = Callable()) -> void:
	for i in seg:
		var a0 := i * TAU / seg; var a1 := (i + 1) * TAU / seg
		var cc: Color = couleur_de.call(i) if couleur_de.is_valid() else c
		for j in segr:
			var b0 := j * TAU / segr; var b1 := (j + 1) * TAU / segr
			var pts := []
			for ab in [[a0, b0], [a1, b0], [a1, b1], [a0, b1]]:
				var a: float = ab[0]; var b: float = ab[1]
				var centre := Vector3(cos(a) * R, 0, sin(a) * R)
				var nrm := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				pts.append([centre + nrm * r, nrm])
			for k in [0, 3, 2, 0, 2, 1]:
				var v: Array = pts[k]
				var f := 0.8 + 0.2 * maxf((v[1] as Vector3).y, 0.0)
				st.set_color(Color(cc.r * f, cc.g * f, cc.b * f, 0.0))
				st.set_normal((xf.basis * (v[1] as Vector3)).normalized())
				st.add_vertex(xf * (v[0] as Vector3))


static func _fini(st: SurfaceTool, nom: String, col := Vector3.ZERO, col_y := 0.0) -> Node3D:
	var n := Node3D.new(); n.name = nom
	KitBois._fermer(n, st, nom)
	if col != Vector3.ZERO:
		KitBois._collision(n, col, Vector3(0, col_y if col_y != 0.0 else col.y / 2.0, 0))
	return n


## Un tonneau de 1,1 m (règle ESPACE : objets 1,2 fois le vrai), douelles bombées, trois cercles de fer, couvercle.
static func tonneau(r: RandomNumberGenerator, h := 1.15) -> Node3D:
	var st := KitBois._lot()
	# Le corps en 3 troncs de cône lisses (ombrage arrondi), légèrement bombé ; de fines lignes de douelles foncées.
	var r_bout := 0.36; var r_ventre := 0.45
	var c: Color = KitBois.BOIS[r.randi() % 4].lightened(0.1)
	var prof := [[0.0, r_bout], [h * 0.3, r_ventre * 0.97], [h * 0.7, r_ventre * 0.97], [h, r_bout]]
	for k in 3:
		var y0: float = prof[k][0]; var y1: float = prof[k + 1][0]
		cylindre(st, _xf(Vector3(0, y0, 0)), float(prof[k][1]), float(prof[k + 1][1]), y1 - y0, c, 24, 0.1 if k == 0 else 0.0)
	for i in 12:
		var a := (i + 0.5) * TAU / 12.0
		for k in 3:
			var y0: float = prof[k][0]; var y1: float = prof[k + 1][0]
			var p0 := Vector3(cos(a) * (float(prof[k][1]) + 0.004), y0, sin(a) * (float(prof[k][1]) + 0.004))
			var p1 := Vector3(cos(a) * (float(prof[k + 1][1]) + 0.004), y1, sin(a) * (float(prof[k + 1][1]) + 0.004))
			KitDecor._poutre(st, p0, p1, 0.012, 0.006, c.darkened(0.45), 0.0, 0.0)
	for y in [0.12, h * 0.5, h - 0.12]:
		var rc: float = lerpf(r_bout, r_ventre, sin(y / h * PI)) + 0.02
		tore(st, _xf(Vector3(0, y, 0)), rc, 0.028, FER.lerp(ROUILLE, r.randf() * 0.6), 20, 4)
	cylindre(st, _xf(Vector3(0, h - 0.06, 0)), r_bout - 0.02, r_bout - 0.02, 0.04, KitBois.BOIS[1], 16)
	return _fini(st, "Tonneau", Vector3(0.85, h, 0.85))


## Une caisse en planches de 0,8 m avec des tasseaux d'angle et une écharpe ; « cassee » : une planche en moins.
static func caisse(r: RandomNumberGenerator, cote := 0.8, cassee := false) -> Node3D:
	var st := KitBois._lot()
	var c0: Color = KitBois.BOIS_DEHORS[r.randi() % 4]
	var nb := 4
	for f in 4:
		var rot := Vector3(0, f * PI / 2.0, 0)
		var base := Transform3D(Basis.from_euler(rot), Vector3.ZERO)
		for k in nb:
			if cassee and f == 1 and k == 2:
				continue
			var y := (k + 0.5) * cote / nb
			KitBois.boite(st, base * _xf(Vector3(0, y, cote / 2.0 - 0.02), Vector3(0, 0, r.randf_range(-0.01, 0.01))), Vector3(cote - 0.06, cote / nb - 0.015, 0.04), c0.darkened(r.randf_range(-0.05, 0.12)), 0.012, 0.1)
		# Tasseaux d'angle et écharpe.
		for s in [-1.0, 1.0]:
			KitBois.boite(st, base * _xf(Vector3(s * (cote / 2.0 - 0.05), cote / 2.0, cote / 2.0 + 0.01)), Vector3(0.08, cote, 0.05), KitBois.BOIS_FONCE.lightened(0.12), 0.015, 0.2)
		KitBois.boite(st, base * _xf(Vector3(0, cote / 2.0, cote / 2.0 + 0.015), Vector3(0, 0, 0.78 * (1.0 if f % 2 == 0 else -1.0))), Vector3(cote * 1.2, 0.07, 0.035), KitBois.BOIS_FONCE.lightened(0.18), 0.01, 0.0)
	KitBois.boite(st, _xf(Vector3(0, cote - 0.02, 0)), Vector3(cote - 0.02, 0.04, cote - 0.02), c0.darkened(0.08), 0.012, 0.0)
	return _fini(st, "Caisse", Vector3(cote, cote, cote))


## Une bouée couronne rouge et blanche, avec sa corde.
static func bouee(_r: RandomNumberGenerator) -> Node3D:
	var st := KitBois._lot()
	tore(st, _xf(Vector3.ZERO, Vector3(PI / 2.0, 0, 0)), 0.36, 0.11, ROUGE_BOUEE, 32, 10, func(i: int) -> Color: return ROUGE_BOUEE if (i / 3) % 2 == 0 else BLANC_BOUEE)
	# La corde : quatre petits liens autour de l'anneau.
	for k in 4:
		var ak := k * TAU / 4.0 + PI / 4.0
		tore(st, _xf(Vector3(cos(ak) * 0.36, sin(ak) * 0.36, 0), Vector3(0, 0, ak)), 0.125, 0.015, CORDE, 12, 4)
	return _fini(st, "Bouee")


## Une ancre à jas (traverse de bois) de 1,8 m, fer rouillé.
static func ancre(r: RandomNumberGenerator) -> Node3D:
	var st := KitBois._lot()
	var fer := FER.lerp(ROUILLE, 0.55)
	KitBois.boite(st, _xf(Vector3(0, 0.95, 0)), Vector3(0.13, 1.7, 0.13), fer, 0.03, 0.2)
	for s in [-1.0, 1.0]:
		KitDecor._poutre(st, Vector3(0, 0.12, 0), Vector3(s * 0.62, 0.5, 0), 0.12, 0.13, fer)
		KitBois.boite(st, _xf(Vector3(s * 0.6, 0.52, 0), Vector3(0, 0, s * 0.6)), Vector3(0.34, 0.22, 0.06), fer.lerp(ROUILLE, 0.3), 0.02, 0.0)
	KitBois.boite(st, _xf(Vector3(0, 1.62, 0)), Vector3(0.14, 0.16, 1.2), KitBois.BOIS_FONCE.lightened(0.1), 0.03, 0.2)
	tore(st, _xf(Vector3(0, 1.95, 0), Vector3(0, 0, PI / 2.0)), 0.14, 0.03, fer, 14, 4)
	return _fini(st, "Ancre", Vector3(1.3, 1.9, 0.4))


## Une rame de 2,6 m (manche rond, pelle plate).
static func rame(r: RandomNumberGenerator) -> Node3D:
	var st := KitBois._lot()
	var c: Color = KitBois.BOIS_DEHORS[r.randi() % 4]
	cylindre(st, _xf(Vector3(0, 0.6, 0)), 0.04, 0.035, 2.0, c, 8)
	KitBois.boite(st, _xf(Vector3(0, 0.32, 0)), Vector3(0.2, 0.64, 0.035), c.darkened(0.06), 0.012, 0.15)
	return _fini(st, "Rame")


## Une lanterne de 0,5 m : cadre de fer, vitres qui luisent, chapeau et anse ; « allumee » : une lumière chaude.
static func lanterne(allumee := true, energie := 1.6, portee := 6.0) -> Node3D:
	var st := KitBois._lot()
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		KitBois.boite(st, _xf(Vector3(s.x * 0.13, 0.27, s.y * 0.13)), Vector3(0.035, 0.42, 0.035), FER, 0.008, 0.0)
	KitBois.boite(st, _xf(Vector3(0, 0.04, 0)), Vector3(0.34, 0.08, 0.34), FER, 0.015, 0.2)
	cylindre(st, _xf(Vector3(0, 0.48, 0)), 0.2, 0.05, 0.16, FER, 8)
	tore(st, _xf(Vector3(0, 0.7, 0), Vector3(0, 0, PI / 2.0)), 0.08, 0.012, FER, 12, 4)
	var n := _fini(st, "Lanterne")
	var vitre := MeshInstance3D.new(); var vm := BoxMesh.new(); vm.size = Vector3(0.24, 0.36, 0.24)
	vitre.mesh = vm
	var mv := StandardMaterial3D.new(); mv.albedo_color = Color(1.0, 0.75, 0.4)
	if allumee:
		mv.emission_enabled = true; mv.emission = Color(1.0, 0.62, 0.28); mv.emission_energy_multiplier = 2.2
	vitre.material_override = mv
	vitre.position = Vector3(0, 0.27, 0)
	vitre.set_meta("navigx_garder", true)
	n.add_child(vitre)
	if allumee:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.64, 0.34); l.light_energy = energie; l.omni_range = portee; l.omni_attenuation = 1.2
		l.shadow_enabled = false
		l.position = Vector3(0, 0.35, 0)
		n.add_child(l)
	return n


## Un casier à homards : fond de planches, arceaux, lattes.
static func casier(r: RandomNumberGenerator) -> Node3D:
	var st := KitBois._lot()
	var l := 0.9; var w := 0.6
	KitBois.boite(st, _xf(Vector3(0, 0.03, 0)), Vector3(l, 0.06, w), KitBois.BOIS_DEHORS[1].darkened(0.1), 0.012, 0.0)
	for k in 3:
		var x := -l / 2.0 + 0.05 + k * (l - 0.1) / 2.0
		var prec := Vector3(x, 0.05, -w / 2.0)
		for i in 6:
			var a := (i + 1) / 6.0 * PI
			var p := Vector3(x, 0.05 + sin(a) * 0.38, -cos(a) * w / 2.0)
			KitDecor._poutre(st, prec, p, 0.03, 0.03, KitBois.BOIS_FONCE.lightened(0.15))
			prec = p
	for i in 7:
		var a := (i + 0.5) / 7.0 * PI
		KitBois.boite(st, _xf(Vector3(0, 0.05 + sin(a) * 0.38, -cos(a) * w / 2.0), Vector3(-a + PI / 2.0, 0, 0)), Vector3(l, 0.02, 0.04), KitBois.BOIS_DEHORS[r.randi() % 4], 0.006, 0.0)
	return _fini(st, "Casier", Vector3(l, 0.45, w))


## Un cordage lové (4 tours empilés).
static func cordage(r: RandomNumberGenerator, rayon := 0.32) -> Node3D:
	var st := KitBois._lot()
	for k in 4:
		tore(st, _xf(Vector3(r.randf_range(-0.02, 0.02), 0.035 + k * 0.06, r.randf_range(-0.02, 0.02))), rayon - k * 0.025, 0.035, CORDE.darkened(k * 0.04 + r.randf() * 0.05), 18, 5)
	return _fini(st, "Cordage")


## Un filet qui sèche entre deux perches (3 m) : le filet pend en chaînette, mailles en losange, flotteurs de liège.
static func filet(r: RandomNumberGenerator, largeur := 3.0) -> Node3D:
	var st := KitBois._lot()
	for s in [-1.0, 1.0]:
		KitBois.boite(st, _xf(Vector3(s * largeur / 2.0, 1.1, 0), Vector3(0, 0, s * 0.05)), Vector3(0.1, 2.2, 0.1), KitBois.BOIS_DEHORS[2].darkened(0.1), 0.02, 0.3)
	var mailles_x := 16; var mailles_y := 7
	var pt := func(i: int, j: int) -> Vector3:
		var u := float(i) / mailles_x; var v := float(j) / mailles_y
		var x := lerpf(-largeur / 2.0, largeur / 2.0, u)
		var creux := 0.45 * (1.0 - pow(2.0 * u - 1.0, 2.0))
		return Vector3(x, 2.05 - creux - v * 1.3 * (1.0 - 0.25 * sin(u * PI)), 0.08 * sin(v * 3.0 + u * 5.0))
	var c := Color(0.4, 0.42, 0.36)
	for i in mailles_x + 1:
		for j in mailles_y:
			KitDecor._poutre(st, pt.call(i, j), pt.call(i, j + 1), 0.012, 0.012, c, 0.0, 0.0)
	for j in mailles_y + 1:
		for i in mailles_x:
			KitDecor._poutre(st, pt.call(i, j), pt.call(i + 1, j), 0.012, 0.012, c, 0.0, 0.0)
	for i in range(1, mailles_x, 3):
		var p: Vector3 = pt.call(i, 0)
		cylindre(st, _xf(p + Vector3(0, -0.06, 0), Vector3(0, 0, PI / 2.0)), 0.05, 0.05, 0.12, Color(0.7, 0.55, 0.32), 8)
	return _fini(st, "Filet")


## Un seau de bois cerclé.
static func seau(r: RandomNumberGenerator) -> Node3D:
	var st := KitBois._lot()
	cylindre(st, _xf(Vector3.ZERO), 0.2, 0.25, 0.42, KitBois.BOIS[r.randi() % 4].lightened(0.08), 12)
	for y in [0.08, 0.34]:
		tore(st, _xf(Vector3(0, y, 0)), 0.21 + y * 0.12, 0.015, FER, 16, 4)
	return _fini(st, "Seau")


## La barque du gardien (4,4 m) : coque peinte (vert d'eau, liseré blanc), bancs, deux rames dedans.
static func barque(r: RandomNumberGenerator) -> Node3D:
	var st := KitBois._lot()
	var peinture := [Color(0.13, 0.25, 0.24), Color(0.15, 0.28, 0.26), Color(0.12, 0.23, 0.22), Color(0.16, 0.27, 0.24)]   # vert sombre opaque : se lit de loin
	KitDecor.coque(st, r, 4.4, 1.7, 0.8, 9, peinture, Vector4(-1, -1, 0, 0), 0.0, 0.06)
	for x in [-0.9, 0.3, 1.2]:
		KitBois.boite(st, _xf(Vector3(x, 0.6, 0)), Vector3(0.28, 0.06, 1.45), KitBois.BOIS_DEHORS[1], 0.015, 0.1)
	# Deux rames posées en travers, qui dépassent des deux bords (on les voit de loin), pelles claires.
	for s in [-1.0, 1.0]:
		var axe := Basis(Vector3.UP, s * 0.35)
		KitDecor._poutre(st, Vector3(0.1 + s * 0.5, 0.72, -1.25) * Vector3(1, 1, s), Vector3(0.1 - s * 0.3, 0.72, 1.45) * Vector3(1, 1, s), 0.07, 0.07, KitBois.BOIS_DEHORS[2])
		KitBois.boite(st, Transform3D(axe, Vector3(0.1 - s * 0.45, 0.7, 1.75 * s)), Vector3(0.22, 0.04, 0.6), KitBois.BOIS_DEHORS[0].lightened(0.15), 0.012, 0.0)
	# Un liseré clair sous le plat-bord (bande peinte) : la silhouette de la coque se détache.
	_ajoute_liseres(st)
	return _fini(st, "Barque", Vector3(4.4, 0.9, 1.7), 0.45)


static func _ajoute_liseres(st: SurfaceTool) -> void:
	# Bande claire le long du haut de la coque, de chaque côté (suit la forme de la coque de la barque).
	var long := 4.4; var larg := 1.7; var creux := 0.8
	for s in [-1.0, 1.0]:
		var prec := Vector3.ZERO
		for i in 9:
			var t := float(i) / 8.0
			var w := sin(clampf(t, 0.0, 1.0) * PI * 0.94 + 0.1)
			var p := Vector3(-long / 2.0 + t * long, creux * (0.82 + 0.18 * maxf(w, 0.0)) - 0.04, s * (larg / 2.0 * pow(maxf(w, 0.0), 0.6) + 0.13))
			if i > 0:
				KitDecor._poutre(st, prec, p, 0.04, 0.14, Color(0.82, 0.78, 0.68), 0.0, 0.0)
			prec = p


## Du bois flotté : un gros tronc tordu (3 à 4,5 m) avec sa souche et ses racines, deux branches cassées,
## blanchi par le sel mais chaud ; il est posé à moitié enfoncé dans le sable (poser avec enfonce).
static func bois_flotte(r: RandomNumberGenerator) -> Node3D:
	var st := KitBois._lot()
	var c := Color(0.8, 0.7, 0.56).darkened(r.randf_range(0.0, 0.12))
	var long := r.randf_range(3.0, 4.5)
	# Le tronc en 5 tronçons qui se tordent un peu.
	var prec := Vector3(0, 0.22, 0)
	var dir := Vector3(1, 0, 0)
	var rayon := 0.24
	for k in 5:
		dir = (dir + Vector3(0, r.randf_range(-0.06, 0.08), r.randf_range(-0.25, 0.25))).normalized()
		var p := prec + dir * long / 5.0
		var rh := rayon * 0.86
		var bs := Basis(Quaternion(Vector3.UP, (p - prec).normalized()))
		KitObjets.cylindre(st, Transform3D(bs, prec), rayon, rh, (p - prec).length() + 0.02, c.darkened(r.randf_range(0.0, 0.06)), 10, 0.15)
		if k == 2 or k == 4:
			var br := Basis(Quaternion(Vector3.UP, (dir + Vector3(0, 0.6, r.randf_range(-0.8, 0.8))).normalized()))
			KitObjets.cylindre(st, Transform3D(br, p), rh * 0.45, rh * 0.15, r.randf_range(0.6, 1.2), c, 8, 0.1)
		prec = p
		rayon = rh
	# La souche et ses racines (côté départ), qui s'écartent comme des doigts.
	KitObjets.cylindre(st, Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), Vector3(0.05, 0.22, 0)), 0.42, 0.26, 0.35, c.darkened(0.05), 12, 0.15)
	for k in 6:
		var a := k * TAU / 6.0 + r.randf() * 0.4
		var dr := Vector3(-0.4, sin(a) * 0.8, cos(a) * 0.8).normalized()
		KitObjets.cylindre(st, Transform3D(Basis(Quaternion(Vector3.UP, dr)), Vector3(-0.05, 0.22, 0)), 0.09, 0.02, r.randf_range(0.6, 1.0), c.darkened(r.randf_range(0.05, 0.15)), 7, 0.1)
	return _fini(st, "BoisFlotte")


## Une poignée de coquillages et de galets (petits cônes et disques clairs, posés en tas lâche).
static func coquillages(r: RandomNumberGenerator) -> Node3D:
	var st := KitBois._lot()
	for k in r.randi_range(5, 9):
		var p := Vector3(r.randf_range(-0.5, 0.5), 0.0, r.randf_range(-0.5, 0.5))
		# Revue DA 3 : blancs purs et trop gros, ils faisaient « gobelets en plastique ». Couleurs naturelles mates (nacre,
		# beige, rose pâle, gris-brun), un peu de sable dessus, plus petits et à moitié enfoncés (mêmes tirages).
		var c: Color = [Color(0.82, 0.79, 0.74), Color(0.8, 0.7, 0.58), Color(0.84, 0.68, 0.64), Color(0.56, 0.5, 0.44)][r.randi() % 4]
		c = c.lerp(Color(0.78, 0.68, 0.52), 0.22)
		if r.randf() < 0.5:
			KitObjets.cylindre(st, Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.4, 0.4), r.randf() * TAU, 1.3)), p + Vector3(0, 0.025, 0)), 0.045, 0.0, 0.11, c, 7, 0.25)
		else:
			KitObjets.cylindre(st, Transform3D(Basis.from_euler(Vector3(0, r.randf() * TAU, 0)), p + Vector3(0, -0.01, 0)), 0.07, 0.055, 0.03, c, 9, 0.25)
	# Parfois une grosse conque (35 cm) : spirale de cônes, intérieur rose.
	if r.randf() < 0.45:
		var base := Basis.from_euler(Vector3(0, r.randf() * TAU, 1.35))
		for k in 5:
			var t := float(k) / 5.0
			var rr := lerpf(0.13, 0.03, t)
			cylindre(st, Transform3D(base, Vector3(0.0, 0.07, 0.0) + base * Vector3(0, t * 0.32, 0)), rr, rr * 0.75, 0.08, Color(0.84, 0.75, 0.62).darkened(t * 0.18), 12, 0.2)
		cylindre(st, Transform3D(base, Vector3(0, 0.07, 0) + base * Vector3(0, -0.03, 0)), 0.1, 0.12, 0.03, Color(0.84, 0.62, 0.58), 12, 0.0)
	return _fini(st, "Coquillages")


## Des algues échouées sur le sable mouillé : rubans sombres posés à plat, un peu enroulés.
static func algues(r: RandomNumberGenerator) -> Node3D:
	var st := KitBois._lot()
	for k in r.randi_range(4, 7):
		var prec := Vector3(r.randf_range(-0.6, 0.6), 0.015, r.randf_range(-0.6, 0.6))
		var a := r.randf() * TAU
		# Brun-vert lisible sous la lune (trop foncées et trop fines, elles faisaient des fissures noires au sol).
		var c := Color(0.36, 0.38, 0.17).lerp(Color(0.5, 0.4, 0.2), r.randf())
		for s in 5:
			a += r.randf_range(-0.6, 0.6)
			var p := prec + Vector3(cos(a), 0, sin(a)) * 0.18
			KitDecor._poutre(st, prec, p, 0.12, 0.03, c.darkened(0.08 * s), 0.0, 0.0)
			prec = p
	return _fini(st, "Algues")


## Un ellipsoïde lisse (normales arrondies) dans un SurfaceTool ; le dessous (normale vers le bas) prend « dessous ».
static func ellipsoide(st: SurfaceTool, xf: Transform3D, rayons: Vector3, c: Color, dessous := Color(-1, 0, 0), anneaux := 10, seg := 18) -> void:
	var pt := func(i: int, j: int) -> Array:
		var th := PI * float(i) / anneaux
		var ph := TAU * float(j) / seg
		var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
		var v := Vector3(n.x * rayons.x, n.y * rayons.y, n.z * rayons.z)
		var nn := Vector3(n.x / rayons.x, n.y / rayons.y, n.z / rayons.z).normalized()
		var cc := c
		if dessous.r >= 0.0:
			cc = c.lerp(dessous, smoothstep(-0.1, -0.45, nn.y))
		var f := 0.82 + 0.18 * clampf(nn.y * 0.5 + 0.5, 0.0, 1.0)
		return [xf * v, (xf.basis * nn).normalized(), Color(cc.r * f, cc.g * f, cc.b * f, 0.0)]
	for i in anneaux:
		for j in seg:
			var a: Array = pt.call(i, j); var b: Array = pt.call(i + 1, j); var c2: Array = pt.call(i + 1, j + 1); var d: Array = pt.call(i, j + 1)
			for v in [a, c2, b, a, d, c2]:
				st.set_color(v[2]); st.set_normal(v[1]); st.add_vertex(v[0])


## Un « os » lisse et effilé de a à b (ellipsoïde allongé), pour pattes et doigts.
static func fuseau(st: SurfaceTool, a: Vector3, b: Vector3, r_a: float, r_b: float, c: Color, n := 3) -> void:
	for k in n:
		var t0 := float(k) / n; var t1 := float(k + 1) / n
		var p := a.lerp(b, (t0 + t1) * 0.5)
		var d := (b - a)
		var y := d.normalized()
		var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
		var z := x.cross(y)
		var r := lerpf(r_a, r_b, (t0 + t1) * 0.5)
		ellipsoide(st, Transform3D(Basis(x, y, z), p), Vector3(r, d.length() / n * 0.62, r), c, Color(-1, 0, 0), 6, 10)


## Un ciré suspendu à un crochet (2e passe : avant, c'était trois planches jaunes plates, « du plastique »).
## Un vrai volume de tissu : le col pincé par le crochet, les épaules qui tombent, le corps qui s'évase avec des plis
## verticaux, deux manches pendantes, le dos plaqué au mur (z = -0.035) et plus sombre. Jaune ciré peu saturé.
## Le point d'accroche est l'origine ; le ciré pend vers -Y, devant +Z.
static func cire_pendu(r: RandomNumberGenerator) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var jaune := Color(0.8, 0.67, 0.3)
	var graine := r.randf() * TAU
	var dos := -0.035
	# Un tube déformé : anneaux de points (rangées), chaque point a une couleur (plis plus sombres dans les creux).
	var tube := func(rangs: Array, cols: Array) -> void:
		for i in rangs.size() - 1:
			var a: Array = rangs[i]; var b: Array = rangs[i + 1]
			var n := a.size()
			for k in n:
				var k2 := (k + 1) % n
				for v in [[a[k], cols[i][k]], [b[k2], cols[i + 1][k2]], [b[k], cols[i + 1][k]], [a[k], cols[i][k]], [a[k2], cols[i][k2]], [b[k2], cols[i + 1][k2]]]:
					st.set_color(v[1]); st.add_vertex(v[0])
	var NU := 30; var NV := 26
	var rangs := []; var cols := []
	for iv in NV:
		var t := float(iv) / (NV - 1)
		var y := -0.05 - t * 1.0
		var w := lerpf(0.06, 0.25, t / 0.13) if t < 0.13 else lerpf(0.25, 0.31, (t - 0.13) / 0.87)
		var d := lerpf(0.025, 0.09, smoothstep(0.0, 0.35, t))
		var pli := smoothstep(0.08, 0.55, t)
		var anneau := []; var ca := []
		for iu in NU:
			var th := iu * TAU / NU
			var avant := maxf(sin(th), 0.0)
			var x := cos(th) * w
			var onde := sin(x * 26.0 + t * 2.5 + graine) * 0.6 + sin(x * 11.0 - t * 1.5 + graine * 2.0) * 0.4
			var z := sin(th) * d + d + dos + onde * 0.036 * pli * (0.3 + 0.7 * avant)
			x += cos(th) * onde * 0.012 * pli
			z = maxf(z, dos)
			var yy := y + (sin(th * 5.0 + graine) * 0.018 if iv == NV - 1 else 0.0)
			anneau.append(Vector3(x, yy, z))
			# Creux des plis plus sombres, dos (contre le mur) sombre, bas un peu plus foncé (le tissu boit l'eau).
			var f := (0.84 + 0.18 * onde * pli) * lerpf(0.62, 1.0, avant) * (1.0 - 0.12 * t)
			ca.append(Color(jaune.r * f, jaune.g * f, jaune.b * f, 0.0))
		rangs.append(anneau); cols.append(ca)
	tube.call(rangs, cols)
	# Dessous fermé (l'intérieur, sombre) et col pincé jusqu'au crochet.
	var bas: Array = rangs[NV - 1]; var haut: Array = rangs[0]
	var sombre := Color(jaune.r * 0.3, jaune.g * 0.28, jaune.b * 0.25, 0.0)
	var c_bas := Vector3(0, -1.03, 0.02); var c_haut := Vector3(0, -0.005, -0.01)
	for k in NU:
		var k2 := (k + 1) % NU
		for v in [c_bas, bas[k], bas[k2]]:
			st.set_color(sombre); st.add_vertex(v)
		for v in [c_haut, haut[k2], haut[k]]:
			st.set_color(Color(jaune.r * 0.8, jaune.g * 0.8, jaune.b * 0.8, 0.0)); st.add_vertex(v)
	# Les manches : des tubes qui pendent des épaules, plissés au coude, un peu devant le corps.
	for s in [-1.0, 1.0]:
		var mr := []; var mc := []
		var NM := 12
		for im in NM:
			var t := float(im) / (NM - 1)
			var centre := Vector3(s * (lerpf(0.2, 0.29, t) + 0.02 * sin(t * 5.0 + graine)), lerpf(-0.21, -0.8, t), dos + 0.07 + 0.03 * t + 0.015 * sin(t * 7.0))
			var rad := lerpf(0.045, 0.08, sqrt(t)) * (1.0 + 0.16 * sin(t * 11.0 + graine))
			var an := []; var cc := []
			for iu in 14:
				var th := iu * TAU / 14
				var p := centre + Vector3(cos(th) * rad, 0, sin(th) * rad * 0.8)
				p.z = maxf(p.z, dos)
				an.append(p)
				var f := lerpf(0.7, 1.0, maxf(sin(th), 0.0)) * (0.9 + 0.1 * sin(t * 9.0 + graine))
				cc.append(Color(jaune.r * f * 0.95, jaune.g * f * 0.95, jaune.b * f * 0.95, 0.0))
			mr.append(an); mc.append(cc)
		tube.call(mr, mc)
		var poignet: Array = mr[NM - 1]
		var cp := Vector3(s * 0.29, -0.8, dos + 0.1)
		for k in 14:
			for v in [cp, poignet[k], poignet[(k + 1) % 14]]:
				st.set_color(sombre); st.add_vertex(v)
	st.index()
	st.generate_normals()
	var n := Node3D.new(); n.name = "Cire"
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = KitBois.mat_peint(Color.WHITE, 0.0, 0.0)
	n.add_child(mi)
	# Le crochet de fer forgé, planté dans le mur.
	var sf := KitBois._lot()
	cylindre(sf, _xf(Vector3(0, 0.0, dos), Vector3(PI / 2.0, 0, 0)), 0.014, 0.012, 0.09, FER, 8, 0.1)
	cylindre(sf, _xf(Vector3(0, 0.0, dos + 0.085), Vector3(0, 0, 0)), 0.012, 0.01, 0.05, FER, 8, 0.1)
	KitBois._fermer(n, sf, "Crochet")
	return n


## La lanterne tenue à la main par le gardien (2e passe) : vue de dos, l'ancien modèle n'était qu'une tache orange
## plate. Ici : une cage de fer sombre (montants, traverses, chapeau, anse) qui reste sombre, un verre à moitié
## transparent qui luit doucement, et dedans une flamme vive sur sa mèche : on lit la forme et la lumière.
static func lanterne_main() -> Node3D:
	var st := KitBois._lot()
	var fer := FER.lightened(0.05)
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		KitBois.boite(st, _xf(Vector3(s.x * 0.12, 0.27, s.y * 0.12)), Vector3(0.03, 0.4, 0.03), fer, 0.006, 0.0)
	# Traverses au milieu de chaque face (le verre est en deux carreaux).
	for k in 4:
		var a := k * PI / 2.0
		KitBois.boite(st, Transform3D(Basis(Vector3.UP, a), Basis(Vector3.UP, a) * Vector3(0, 0.27, 0.12)), Vector3(0.24, 0.018, 0.018), fer, 0.004, 0.0)
		KitBois.boite(st, Transform3D(Basis(Vector3.UP, a), Basis(Vector3.UP, a) * Vector3(0, 0.08, 0.12)), Vector3(0.26, 0.03, 0.025), fer, 0.006, 0.0)
		KitBois.boite(st, Transform3D(Basis(Vector3.UP, a), Basis(Vector3.UP, a) * Vector3(0, 0.46, 0.12)), Vector3(0.26, 0.03, 0.025), fer, 0.006, 0.0)
	KitBois.boite(st, _xf(Vector3(0, 0.035, 0)), Vector3(0.32, 0.07, 0.32), fer, 0.012, 0.2)
	cylindre(st, _xf(Vector3(0, 0.47, 0)), 0.19, 0.05, 0.15, fer, 8)
	cylindre(st, _xf(Vector3(0, 0.62, 0)), 0.03, 0.03, 0.04, fer, 8)
	tore(st, _xf(Vector3(0, 0.72, 0), Vector3(0, 0, PI / 2.0)), 0.075, 0.011, fer, 12, 4)
	var n := _fini(st, "Lanterne")
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("navigx_garder", true)
	# Le verre : légèrement teinté, à moitié transparent, lueur douce (plus forte au centre, côté flamme).
	var vitre := MeshInstance3D.new(); var vm := BoxMesh.new(); vm.size = Vector3(0.22, 0.36, 0.22)
	vitre.mesh = vm
	var mv := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform float force = 1.0;
varying vec3 pl;
void vertex() { pl = VERTEX; }
void fragment() {
	float centre = 1.0 - smoothstep(0.0, 0.2, length(pl.xy * vec2(1.0, 0.7)));
	vec3 c = mix(vec3(1.0, 0.55, 0.22) * 0.9, vec3(1.0, 0.85, 0.55) * 1.6, centre) * force;
	ALBEDO = c;
	ALPHA = 0.42 + 0.35 * centre;
}"""
	mv.shader = sh
	vitre.material_override = mv
	vitre.position = Vector3(0, 0.27, 0)
	vitre.set_meta("navigx_garder", true)
	vitre.name = "Verre"
	n.add_child(vitre)
	# La flamme sur sa mèche.
	var fl := MeshInstance3D.new(); var fm := SphereMesh.new(); fm.radius = 0.028; fm.height = 0.1
	fl.mesh = fm
	var mf := StandardMaterial3D.new(); mf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mf.albedo_color = Color(1.0, 0.86, 0.5); mf.emission_enabled = true; mf.emission = Color(1.0, 0.7, 0.3); mf.emission_energy_multiplier = 4.0
	fl.material_override = mf
	fl.position = Vector3(0, 0.22, 0)
	fl.name = "Flamme"
	fl.set_meta("navigx_garder", true)
	n.add_child(fl)
	var meche := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.025; cm.bottom_radius = 0.035; cm.height = 0.1
	meche.mesh = cm; meche.position = Vector3(0, 0.12, 0)
	var mm := StandardMaterial3D.new(); mm.albedo_color = Color(0.35, 0.3, 0.25); meche.material_override = mm
	n.add_child(meche)
	return n
