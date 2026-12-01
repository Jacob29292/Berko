# Kit Navigx — arbres, buissons, fougères et une forêt posée autour d'un lieu (trou trouvé par la 2e scène test : le
# kit n'avait que des palmiers). Tout en code, au shader peint ; le tronc arrête le joueur, le houppier la caméra.
#   var a := NavigxForet.arbre(graine, 9.0, "rond")   # formes : rond, haut, penche (feuillus), sapin, pin ; "" = hasard
#   var b := NavigxForet.buisson(graine) ; var f := NavigxForet.fougere(graine)
#   NavigxForet.peupler(self, hauteur, centre, 16.0, 55.0, 90, interdit)   # lisière dense + forêt + sous-bois
class_name NavigxForet
extends RefCounted

const ECORCE := Color(0.36, 0.29, 0.23)
const FEUILLES := [Color(0.24, 0.36, 0.17), Color(0.3, 0.42, 0.2), Color(0.38, 0.45, 0.22), Color(0.45, 0.42, 0.2)]
const AIGUILLES := [Color(0.13, 0.25, 0.18), Color(0.16, 0.29, 0.2), Color(0.11, 0.22, 0.17)]
const FORMES := ["rond", "haut", "penche", "sapin", "pin"]


## Un arbre. forme : "rond" (chêne), "haut" (peuplier, étroit), "penche" (tronc incliné, houppier décalé), "sapin"
## (cônes étagés), "pin" (tronc nu, couronne plate en haut) ; "" = au hasard selon la graine.
static func arbre(graine: int, haut := 9.0, forme := "") -> Node3D:
	var r := RandomNumberGenerator.new(); r.seed = graine
	if forme == "":
		forme = FORMES[r.randi() % FORMES.size()]
	var n := Node3D.new(); n.name = "Arbre_" + forme
	var st := KitBois._lot()
	var rayon := haut * (0.04 if forme in ["haut", "pin"] else 0.05)
	var dir := Vector3(r.randf_range(-0.08, 0.08), 1.0, r.randf_range(-0.08, 0.08)).normalized()
	if forme == "penche":
		var a0 := r.randf() * TAU
		dir = Vector3(cos(a0) * 0.45, 1.0, sin(a0) * 0.45).normalized()
	var h_tronc: float = haut * float({"rond": 0.42, "haut": 0.3, "penche": 0.45, "sapin": 0.95, "pin": 0.72}[forme])
	# Pied élargi (racines), puis le tronc en 4 tronçons qui se tordent un peu.
	branche(st, Vector3(0, -0.25, 0), Vector3(0, 0.5, 0), rayon * 1.8, rayon, ECORCE.darkened(0.12), 8)
	var bas := Vector3.ZERO
	for k in 4:
		var hk := bas + dir * h_tronc / 4.0
		branche(st, bas, hk, rayon, rayon * 0.85, ECORCE.darkened(r.randf_range(0.0, 0.12)), 7)
		bas = hk
		rayon *= 0.85
		if forme in ["rond", "penche", "haut"]:
			dir = (dir + Vector3(r.randf_range(-0.12, 0.12), 0.0, r.randf_range(-0.12, 0.12))).normalized()
	var tete := bas
	var bouts: Array[Vector3] = []
	if forme == "sapin":
		# Des étages de cônes, du bas vers la pointe, un peu décalés et penchés : pas un cône parfait.
		var etages := r.randi_range(4, 6)
		for k in etages:
			var y := haut * (0.18 + 0.78 * float(k) / etages)
			var rk := haut * 0.26 * (1.0 - float(k) / (etages + 0.6))
			var c: Color = (AIGUILLES[r.randi() % AIGUILLES.size()] as Color).lightened(0.04 * k)
			KitObjets.cylindre(st, Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.06, 0.06), r.randf() * TAU, r.randf_range(-0.06, 0.06))), Vector3(r.randf_range(-0.1, 0.1), y, r.randf_range(-0.1, 0.1))), rk, rk * 0.12, haut * 0.3, c, 9, 0.4)
	elif forme == "pin":
		# Quelques branches nues, puis une couronne plate et large en haut.
		for k in r.randi_range(3, 4):
			var a := r.randf() * TAU
			var fin := tete + Vector3(cos(a), 0.25, sin(a)) * haut * r.randf_range(0.14, 0.22)
			branche(st, tete - dir * r.randf_range(0.3, 1.0), fin, rayon * 0.8, rayon * 0.3, ECORCE.darkened(0.1), 5)
			bouts.append(fin)
		for b in bouts:
			var t2 := haut * r.randf_range(0.12, 0.17)
			var c2: Color = AIGUILLES[r.randi() % AIGUILLES.size()]
			KitObjets.ellipsoide(st, Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), b + Vector3(0, t2 * 0.2, 0)), Vector3(t2 * 1.3, t2 * 0.5, t2 * 1.3), c2, c2.darkened(0.45), 4, 8)
	else:
		# Feuillus : le tronc se divise en 2 ou 3 grosses branches, chacune finit en touffes de feuilles.
		var nb := r.randi_range(2, 3) if forme != "haut" else 2
		var ouvert: float = float({"rond": 0.75, "haut": 0.25, "penche": 0.6}[forme])
		for k in nb:
			var a := r.randf() * TAU
			var fin := tete + (Vector3(cos(a) * ouvert, 1.0, sin(a) * ouvert).normalized() + dir * 0.4).normalized() * haut * r.randf_range(0.22, 0.32)
			branche(st, tete, fin, rayon, rayon * 0.45, ECORCE.darkened(0.06), 6)
			bouts.append(fin)
			var a2 := a + r.randf_range(-1.0, 1.0)
			var mi_b := tete.lerp(fin, 0.55)
			var fin2 := mi_b + Vector3(cos(a2) * ouvert, 0.7, sin(a2) * ouvert).normalized() * haut * 0.16
			branche(st, mi_b, fin2, rayon * 0.5, rayon * 0.2, ECORCE.darkened(0.06), 5)
			bouts.append(fin2)
		bouts.append(tete + dir * haut * 0.25)
		var largeur_h: float = float({"rond": 1.0, "haut": 0.6, "penche": 0.9}[forme])
		for b in bouts:
			for k in r.randi_range(2, 4):
				var c: Color = (FEUILLES[r.randi() % FEUILLES.size()] as Color).darkened(r.randf_range(0.0, 0.12))
				var tt := haut * r.randf_range(0.09, 0.15)
				var ou := b + Vector3(r.randf_range(-1, 1) * largeur_h, r.randf_range(-0.4, 0.7), r.randf_range(-1, 1) * largeur_h) * tt * 0.8
				var etire := Vector3(tt * largeur_h, tt * (1.5 if forme == "haut" else 0.8), tt * largeur_h) * r.randf_range(0.85, 1.2)
				KitObjets.ellipsoide(st, Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), r.randf() * TAU, r.randf_range(-0.3, 0.3))) * Basis.from_scale(Vector3(-1, 1, 1)), ou), etire, c, c.darkened(0.5), 4, 7)
	KitBois._fermer(n, st, "Arbre")
	# Le tronc arrête le joueur (et donc la caméra) ; le houppier n'arrête que la caméra (couche 2).
	var corps := StaticBody3D.new()
	var f := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = haut * 0.05; cy.height = minf(h_tronc, 4.0)
	f.shape = cy; f.position.y = cy.height / 2.0
	corps.add_child(f); n.add_child(corps)
	var cam := StaticBody3D.new(); cam.collision_layer = 2; cam.collision_mask = 0
	var f2 := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = haut * 0.24
	f2.shape = sp; f2.position = tete + Vector3(0, haut * 0.12, 0)
	cam.add_child(f2); n.add_child(cam)
	n.set_meta("navigx_solide", haut * 0.06)
	return n


## Un tronc ou une branche : un vrai cône tronqué lisse (KitObjets.fuseau empile des boules : de près on voyait une
## « vis »). seg côtés, normales arrondies, couleur par sommet un peu plus sombre en bas.
static func branche(st: SurfaceTool, a: Vector3, b: Vector3, r_a: float, r_b: float, c: Color, seg := 7) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	for k in seg:
		var a0 := TAU * k / seg; var a1 := TAU * (k + 1) / seg
		var n0 := x * cos(a0) + z * sin(a0); var n1 := x * cos(a1) + z * sin(a1)
		var q := [[a + n0 * r_a, n0, c.darkened(0.12)], [b + n0 * r_b, n0, c], [b + n1 * r_b, n1, c], [a + n1 * r_a, n1, c.darkened(0.12)]]
		for i in [0, 2, 1, 0, 3, 2]:
			var cc: Color = q[i][2]
			st.set_color(Color(cc.r, cc.g, cc.b, 0.0)); st.set_normal(q[i][1]); st.add_vertex(q[i][0])


static func buisson(graine: int, taille := 1.1) -> Node3D:
	var r := RandomNumberGenerator.new(); r.seed = graine
	var n := Node3D.new(); n.name = "Buisson"
	var st := KitBois._lot()
	for k in r.randi_range(3, 5):
		var c: Color = (FEUILLES[r.randi() % FEUILLES.size()] as Color).darkened(0.08)
		var t := taille * r.randf_range(0.35, 0.55)
		KitObjets.ellipsoide(st, Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3(r.randf_range(-0.5, 0.5) * taille, t * 0.6, r.randf_range(-0.5, 0.5) * taille)), Vector3(t, t * 0.75, t), c, c.darkened(0.4), 4, 8)
	KitBois._fermer(n, st, "Buisson").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## Une fougère : des frondes plates en éventail, vert franc.
static func fougere(graine: int, taille := 0.8) -> Node3D:
	var r := RandomNumberGenerator.new(); r.seed = graine
	var n := Node3D.new(); n.name = "Fougere"
	var st := KitBois._lot()
	for k in r.randi_range(6, 9):
		var a := k * TAU / 8.0 + r.randf_range(-0.2, 0.2)
		var c := Color(0.26, 0.42, 0.18).lerp(Color(0.38, 0.48, 0.2), r.randf())
		var l := taille * r.randf_range(0.7, 1.1)
		var base := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -r.randf_range(0.55, 0.95))
		KitObjets.ellipsoide(st, Transform3D(base * Basis.from_scale(Vector3(-1, 1, 1)), base * Vector3(0, 0, l * 0.5)), Vector3(l * 0.16, 0.02, l * 0.5), c, c.darkened(0.3), 3, 6)
	KitBois._fermer(n, st, "Frondes").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## Une forêt autour d'une clairière : d'abord la LISIÈRE (un anneau dense d'arbres serrés, de buissons et de fougères
## juste après rayon_vide : elle ferme la clairière), puis le reste de la forêt jusqu'à « rayon », avec du sous-bois
## (buissons, fougères) au pied des arbres. Jamais là où interdit(p) est vrai (rivière, chemin, bâtiment).
## mur_a : où commence le « mur » de forêt (troncs serrés, couronnes qui se touchent, hauts buissons devant), qui
## bouche la vue jusqu'à l'horizon (critique DA : on voyait entre les arbres) ; 0 = rayon_vide + 9 m.
static func peupler(parent: Node3D, hauteur: Callable, centre: Vector3, rayon_vide: float, rayon: float, nombre: int, interdit := Callable(), graine := 7, mur_a := 0.0) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = graine
	var poses: Array[Vector3] = []
	var noeuds := []
	if mur_a <= 0.0:
		mur_a = rayon_vide + 9.0
	# Passes : la lisière (devant), le mur (dense), puis le reste de la forêt.
	var passes := [[rayon_vide, rayon_vide + 6.0, 2.6, 0.22, Vector2(6.5, 10.0)], [mur_a, mur_a + 14.0, 1.9, 0.53, Vector2(10.0, 14.0)], [mur_a + 14.0, rayon, 3.2, 0.25, Vector2(9.0, 13.0)]]
	for passe in 3:
		var pp: Array = passes[passe]
		var rmin: float = pp[0]
		var rmax: float = pp[1]
		var ecart: float = pp[2]
		var n_voulu := int(nombre * float(pp[3]))
		var tailles: Vector2 = pp[4]
		var faits := 0
		for essai in n_voulu * 14:
			if faits >= n_voulu:
				break
			var a := r.randf() * TAU
			var d := sqrt(r.randf_range(rmin * rmin, rmax * rmax))
			var p := centre + Vector3(cos(a), 0, sin(a)) * d
			if interdit.is_valid() and interdit.call(p):
				continue
			if poses.any(func(o): return o.distance_to(p) < ecart):
				continue
			poses.append(p)
			var arb := arbre(r.randi(), r.randf_range(tailles.x, tailles.y))
			parent.add_child(arb)
			arb.global_position = Vector3(p.x, float(hauteur.call(p.x, p.z)) - 0.1, p.z)
			arb.rotation.y = r.randf() * TAU
			arb.set_meta("navigx_pose", "arbre")
			noeuds.append(arb)
			faits += 1
			# Sous-bois au pied : buissons et fougères (plus dense dans la lisière).
			for k in r.randi_range(2, 4) if passe < 2 else r.randi_range(1, 2):
				var q := p + Vector3(r.randf_range(-2.2, 2.2), 0, r.randf_range(-2.2, 2.2))
				if interdit.is_valid() and interdit.call(q):
					continue
				var grand := passe == 1 and r.randf() < 0.6   # devant le mur : hauts buissons (2-3 m) qui bouchent les trous
				var sb: Node3D = buisson(r.randi(), r.randf_range(2.0, 3.2) if grand else r.randf_range(0.7, 1.5)) if (grand or r.randf() < 0.5) else fougere(r.randi(), r.randf_range(0.6, 1.0))
				parent.add_child(sb)
				sb.global_position = Vector3(q.x, float(hauteur.call(q.x, q.z)) - 0.02, q.z)
				sb.rotation.y = r.randf() * TAU
	return noeuds


## Le sol d'un sous-bois ou d'une clairière : herbes hautes, fleurs et feuilles mortes, en MultiMesh (peu coûteux).
## « nombre » touffes entre rayon_min et rayon autour de centre, jamais là où interdit(p) est vrai.
static func sol_forestier(parent: Node3D, hauteur: Callable, centre: Vector3, rayon: float, nombre := 900, interdit := Callable(), graine := 3, rayon_min := 0.0) -> Node3D:
	var r := RandomNumberGenerator.new(); r.seed = graine
	var n := Node3D.new(); n.name = "SolForestier"
	parent.add_child(n)
	# Les trois touffes : herbe haute (brins fins penchés), fleurs (tiges + têtes de couleur), feuilles mortes (à plat).
	var sh := KitBois._lot()
	for k in 7:
		var a := k * TAU / 7.0
		var base := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.28)
		var c := Color(0.36, 0.45, 0.2).lerp(Color(0.55, 0.52, 0.28), float(k % 3) / 3.0)
		KitObjets.ellipsoide(sh, Transform3D(base * Basis.from_scale(Vector3(-1, 1, 1)), base * Vector3(0, 0.3, 0)), Vector3(0.025, 0.32, 0.012), c, c.darkened(0.3), 3, 5)
	var sf := KitBois._lot()
	var teintes := [Color(0.85, 0.82, 0.62), Color(0.72, 0.5, 0.62), Color(0.88, 0.7, 0.32), Color(0.62, 0.64, 0.8)]
	for k in 5:
		var a := k * TAU / 5.0
		var p := Vector3(cos(a), 0, sin(a)) * 0.12
		KitObjets.ellipsoide(sf, Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), p + Vector3(0, 0.15, 0)), Vector3(0.012, 0.15, 0.012), Color(0.3, 0.42, 0.2), Color(0.2, 0.3, 0.15), 3, 4)
		var c2: Color = teintes[k % teintes.size()]
		KitObjets.ellipsoide(sf, Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), p + Vector3(0, 0.31, 0)), Vector3(0.045, 0.03, 0.045), c2, c2.darkened(0.3), 3, 6)
	var sl := KitBois._lot()
	for k in 6:
		var c3 := Color(0.5, 0.33, 0.18).lerp(Color(0.62, 0.48, 0.22), r.randf())
		KitObjets.ellipsoide(sl, Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3(-1, 1, 1)), Vector3(r.randf_range(-0.3, 0.3), 0.01, r.randf_range(-0.3, 0.3))), Vector3(0.07, 0.008, 0.04), c3, c3.darkened(0.2), 2, 5)
	var sortes := [[sh, 0.55], [sf, 0.15], [sl, 0.3]]
	for so in sortes:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (so[0] as SurfaceTool).commit()
		var places: Array[Transform3D] = []
		for essai in int(nombre * float(so[1])) * 3:
			if places.size() >= int(nombre * float(so[1])):
				break
			var a := r.randf() * TAU
			var d := sqrt(r.randf_range(rayon_min * rayon_min, rayon * rayon))
			var q := centre + Vector3(cos(a), 0, sin(a)) * d
			if interdit.is_valid() and interdit.call(q):
				continue
			var s := r.randf_range(0.7, 1.4)
			places.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), Vector3(q.x, float(hauteur.call(q.x, q.z)) - 0.02, q.z)))
		mm.instance_count = places.size()
		for i in places.size():
			mm.set_instance_transform(i, places[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = KitBois.mat_peint(Color.WHITE, 0.0, 0.0)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 45.0
		mmi.set_meta("navigx_garder", true)
		mmi.set_meta("navigx_vie", true)
		n.add_child(mmi)
	return n
