# Kit Navigx — arbres feuillus, buissons et une forêt posée autour d'un lieu (trou trouvé par la 2e scène test : le
# kit n'avait que des palmiers). Tout en code, au shader peint ; le tronc arrête le joueur et la caméra.
#   var a := NavigxForet.arbre(graine, 9.0)                 # un feuillu de 9 m (tronc tordu, houppier en touffes)
#   var b := NavigxForet.buisson(graine)
#   NavigxForet.peupler(self, hauteur, centre, 14.0, 40.0, 60, interdit)   # arbres hors d'une clairière de 14 m
class_name NavigxForet
extends RefCounted

const ECORCE := Color(0.36, 0.29, 0.23)
const FEUILLES := [Color(0.24, 0.36, 0.17), Color(0.3, 0.42, 0.2), Color(0.38, 0.45, 0.22), Color(0.45, 0.42, 0.2)]


static func arbre(graine: int, haut := 9.0) -> Node3D:
	var r := RandomNumberGenerator.new(); r.seed = graine
	var n := Node3D.new(); n.name = "Feuillu"
	var st := KitBois._lot()
	# Le tronc : 4 tronçons qui se tordent un peu, de plus en plus fins, avec un pied élargi.
	var bas := Vector3.ZERO
	var dir := Vector3(r.randf_range(-0.12, 0.12), 1.0, r.randf_range(-0.12, 0.12)).normalized()
	var rayon := haut * 0.045
	var h_tronc := haut * 0.55
	branche(st, Vector3(0, -0.2, 0), Vector3(0, 0.6, 0), rayon * 1.7, rayon, ECORCE.darkened(0.1), 5)
	for k in 4:
		var haut_k := bas + dir * h_tronc / 4.0
		branche(st, bas, haut_k, rayon, rayon * 0.82, ECORCE.darkened(r.randf_range(0.0, 0.12)), 5)
		bas = haut_k
		rayon *= 0.82
		dir = (dir + Vector3(r.randf_range(-0.18, 0.18), 0.0, r.randf_range(-0.18, 0.18))).normalized()
	var tete := bas
	# Quelques grosses branches qui partent vers le houppier.
	var bouts: Array[Vector3] = [tete]
	for k in r.randi_range(3, 5):
		var a := r.randf() * TAU
		var depart := tete - dir * r.randf_range(0.2, 1.4)
		var fin := depart + Vector3(cos(a), r.randf_range(0.5, 0.9), sin(a)).normalized() * haut * r.randf_range(0.18, 0.28)
		branche(st, depart, fin, rayon * 0.9, rayon * 0.35, ECORCE.darkened(0.08), 4)
		bouts.append(fin)
	# Le houppier : des touffes (ellipsoïdes à facettes) autour des bouts de branches, plus sombres dessous.
	for b in bouts:
		for k in r.randi_range(2, 3):
			var c: Color = FEUILLES[r.randi() % FEUILLES.size()]
			var t := haut * r.randf_range(0.13, 0.2)
			var ou := b + Vector3(r.randf_range(-1, 1), r.randf_range(-0.3, 0.6), r.randf_range(-1, 1)) * t * 0.6
			KitObjets.ellipsoide(st, Transform3D(Basis.from_euler(Vector3(0, r.randf() * TAU, 0)) * Basis.from_scale(Vector3(-1, 1, 1)), ou), Vector3(t, t * 0.8, t), c, c.darkened(0.45), 5, 9)
	KitBois._fermer(n, st, "Arbre")
	# Le tronc arrête le joueur (et donc la caméra) ; le houppier n'arrête que la caméra (couche 2).
	var corps := StaticBody3D.new()
	var f := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = haut * 0.05; cy.height = h_tronc
	f.shape = cy; f.position.y = h_tronc / 2.0
	corps.add_child(f); n.add_child(corps)
	var cam := StaticBody3D.new(); cam.collision_layer = 2; cam.collision_mask = 0
	var f2 := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = haut * 0.28
	f2.shape = sp; f2.position = tete + Vector3(0, haut * 0.1, 0)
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
			st.set_color(Color(q[i][2].r, q[i][2].g, q[i][2].b, 0.0)); st.set_normal(q[i][1]); st.add_vertex(q[i][0])


static func buisson(graine: int, taille := 1.1) -> Node3D:
	var r := RandomNumberGenerator.new(); r.seed = graine
	var n := Node3D.new(); n.name = "Buisson"
	var st := KitBois._lot()
	for k in r.randi_range(3, 5):
		var c: Color = FEUILLES[r.randi() % FEUILLES.size()].darkened(0.08)
		var t := taille * r.randf_range(0.35, 0.55)
		KitObjets.ellipsoide(st, Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3(r.randf_range(-0.5, 0.5) * taille, t * 0.6, r.randf_range(-0.5, 0.5) * taille)), Vector3(t, t * 0.75, t), c, c.darkened(0.4), 4, 8)
	KitBois._fermer(n, st, "Buisson").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## Une forêt : « nombre » arbres entre rayon_vide et rayon autour de centre (une clairière au milieu), jamais à moins de
## 3,5 m l'un de l'autre, ni là où interdit(p) est vrai (rivière, chemin, bâtiment). Des buissons entre eux.
static func peupler(parent: Node3D, hauteur: Callable, centre: Vector3, rayon_vide: float, rayon: float, nombre: int, interdit := Callable(), graine := 7) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = graine
	var poses: Array[Vector3] = []
	var noeuds := []
	for essai in nombre * 12:
		if poses.size() >= nombre:
			break
		var a := r.randf() * TAU
		var d := sqrt(r.randf_range(rayon_vide * rayon_vide, rayon * rayon))
		var p := centre + Vector3(cos(a), 0, sin(a)) * d
		if interdit.is_valid() and interdit.call(p):
			continue
		if poses.any(func(o): return o.distance_to(p) < 3.5):
			continue
		poses.append(p)
		var arb := arbre(r.randi(), r.randf_range(7.5, 11.5))
		parent.add_child(arb)
		arb.global_position = Vector3(p.x, float(hauteur.call(p.x, p.z)) - 0.1, p.z)
		arb.rotation.y = r.randf() * TAU
		arb.set_meta("navigx_pose", "arbre")
		noeuds.append(arb)
		if r.randf() < 0.7:
			var q := p + Vector3(r.randf_range(-2.5, 2.5), 0, r.randf_range(-2.5, 2.5))
			if not (interdit.is_valid() and interdit.call(q)):
				var bu := buisson(r.randi(), r.randf_range(0.8, 1.4))
				parent.add_child(bu)
				bu.global_position = Vector3(q.x, float(hauteur.call(q.x, q.z)), q.z)
	return noeuds
