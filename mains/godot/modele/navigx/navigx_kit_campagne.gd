# Kit Navigx — objets de la campagne (2e scène test du kit) : roue à aubes qui tourne seule, souche.
#   var roue := KitCampagne.roue_a_aubes(2.2, 1.0, 0.6)   # rayon, largeur, vitesse (rad/s) ; axe X
#   var s := KitCampagne.souche(graine)
class_name KitCampagne
extends RefCounted

const BOIS := Color(0.42, 0.32, 0.22)


static func roue_a_aubes(rayon := 2.2, largeur := 1.0, vitesse := 0.6) -> Node3D:
	var n := Node3D.new(); n.name = "RoueAAubes"
	var roue := Node3D.new(); roue.name = "Roue"
	var r := RandomNumberGenerator.new(); r.seed = 3
	var st := KitBois._lot()
	# Deux couronnes, les rayons, et les aubes (planches) entre les couronnes. L'axe est X.
	for s in [-0.5, 0.5]:
		KitObjets.tore(st, Transform3D(Basis(Vector3.FORWARD, PI / 2.0), Vector3(s * largeur, 0, 0)), rayon, 0.07, BOIS.darkened(0.15), 24, 5)
		for k in 8:
			var a := k * TAU / 8.0
			KitObjets.fuseau(st, Vector3(s * largeur, 0, 0), Vector3(s * largeur, sin(a) * rayon, cos(a) * rayon), 0.07, 0.05, BOIS.darkened(0.1), 3)
	for k in 16:
		var a := k * TAU / 16.0
		KitBois.boite(st, Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, sin(a) * (rayon - 0.15), cos(a) * (rayon - 0.15))), Vector3(largeur + 0.05, 0.4, 0.05), BOIS.darkened(r.randf_range(0.0, 0.2)), 0.01, 0.1)
	KitObjets.cylindre(st, Transform3D(Basis(Vector3.FORWARD, PI / 2.0), Vector3(0, 0, 0)), 0.14, 0.14, largeur + 0.8, Color(0.2, 0.18, 0.17), 10, 0.0)
	KitBois._fermer(roue, st, "RoueMaillage")
	var s2 := GDScript.new()
	s2.source_code = "extends Node3D\nvar vitesse := 0.6\nfunc _process(d: float) -> void:\n\trotation.x += vitesse * d\n"
	s2.reload()
	roue.set_script(s2)
	roue.set("vitesse", vitesse)
	n.add_child(roue)
	KitBois._collision(n, Vector3(largeur + 0.3, rayon * 2.0, rayon * 2.0), Vector3.ZERO)
	return n


static func souche(graine: int) -> Node3D:
	var r := RandomNumberGenerator.new(); r.seed = graine
	var n := Node3D.new(); n.name = "Souche"
	var st := KitBois._lot()
	var rr := r.randf_range(0.3, 0.5)
	var h := r.randf_range(0.35, 0.6)
	KitObjets.cylindre(st, Transform3D(), rr * 1.25, rr, h, BOIS.darkened(0.1), 10, 0.3)
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, h, 0)), rr * 0.9, rr * 0.9, 0.02, Color(0.72, 0.6, 0.42), 10, 0.0)
	for k in 4:
		var a := k * TAU / 4.0 + r.randf()
		KitObjets.fuseau(st, Vector3(0, 0.1, 0), Vector3(cos(a), -0.05, sin(a)) * rr * 2.2, rr * 0.35, 0.04, BOIS.darkened(0.2), 3)
	KitBois._fermer(n, st, "SoucheMaillage")
	KitBois._collision(n, Vector3(rr * 2, h, rr * 2), Vector3(0, h / 2.0, 0))
	n.set_meta("navigx_solide", rr)
	return n
