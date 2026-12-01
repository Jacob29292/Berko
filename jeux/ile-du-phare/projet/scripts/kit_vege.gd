# La végétation faite en code (semaine 2) : palmiers (tronc annelé gris-brun peu tordu, palmes qui bougent au vent),
# buissons. Shader peint pour le tronc, feuille.gdshader (deux faces + vent) pour le feuillage.
class_name KitVege
extends RefCounted

static var _mat_feuille: ShaderMaterial
static var _cache := {}


static func mat_feuille() -> ShaderMaterial:
	if _mat_feuille == null:
		_mat_feuille = ShaderMaterial.new()
		_mat_feuille.shader = load("res://scripts/feuille.gdshader")
	return _mat_feuille


## Un palmier de 1 m de haut (poser() le met à la taille) : il penche vers +X (on tourne +X vers la mer).
static func palmier(graine: int) -> Node3D:
	var cle := graine % 5
	if not _cache.has(cle):
		_cache[cle] = _palmier_maillages(cle)
	var m: Array = _cache[cle]
	var n := Node3D.new(); n.name = "Palmier"
	var tronc := MeshInstance3D.new(); tronc.mesh = m[0]; tronc.material_override = KitBois.mat_peint(Color.WHITE, 1.0, 0.0)
	tronc.set_meta("navigx_garder", true)
	n.add_child(tronc)
	var palmes := MeshInstance3D.new(); palmes.mesh = m[1]; palmes.material_override = mat_feuille()
	palmes.set_meta("navigx_garder", true)
	n.add_child(palmes)
	n.set_meta("kit_vege", true)
	return n


static func _palmier_maillages(graine: int) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = 500 + graine * 13
	var h := 1.0
	var courbe := r.randf_range(0.08, 0.16)      # peu tordu : une seule courbe douce
	var axe := func(t: float) -> Vector3:
		return Vector3(courbe * t * t, t * h, 0.0)
	# Le tronc : anneaux légèrement évasés (bourrelets), gris-brun, plus sombre en bas.
	var st := KitBois._lot()
	var anneaux := 16
	for k in anneaux:
		var t0 := float(k) / anneaux; var t1 := float(k + 1) / anneaux
		var p0: Vector3 = axe.call(t0); var p1: Vector3 = axe.call(t1)
		var rb := lerpf(0.058, 0.034, t0); var rh := lerpf(0.058, 0.034, t1)
		var c := Color(0.62, 0.54, 0.43).lerp(Color(0.68, 0.6, 0.48), r.randf() * 0.5).darkened(0.1 * (1.0 - t0))
		var dir := (p1 - p0).normalized()
		var bs := Basis(Quaternion(Vector3.UP, dir))
		KitObjets.cylindre(st, Transform3D(bs, p0), rb * 1.06, rh * 0.98, (p1 - p0).length() * 1.02, c, 10, 0.12)
	# Noix de coco sous la couronne.
	var tete: Vector3 = axe.call(1.0)
	for k in r.randi_range(3, 5):
		var a := k * TAU / 4.0 + r.randf() * 0.5
		var p := tete + Vector3(cos(a) * 0.035, -0.03 - r.randf() * 0.02, sin(a) * 0.035)
		KitObjets.cylindre(st, Transform3D(Basis(), p - Vector3(0, 0.02, 0)), 0.022, 0.022, 0.04, Color(0.36, 0.3, 0.16), 8, 0.2)
	var m_tronc := st.commit()
	# Les palmes : 10-13, une nervure courbe qui retombe, des folioles en V de chaque côté.
	var sf := SurfaceTool.new(); sf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nb := r.randi_range(10, 13)
	for i in nb:
		var a := i * TAU / nb + r.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a), 0, sin(a))
		var long := r.randf_range(0.42, 0.58)
		var monte := r.randf_range(0.05, 0.22)
		var vert := Color(0.24, 0.44, 0.2).lerp(Color(0.36, 0.52, 0.22), r.randf()).lerp(Color(0.5, 0.48, 0.24), 0.15 if r.randf() < 0.2 else 0.0)
		var segs := 9
		var prec := tete
		var lat := Vector3(-dir.z, 0, dir.x)
		for s in segs:
			var t := float(s + 1) / segs
			# La nervure monte un peu puis retombe (arc).
			var p := tete + dir * long * t + Vector3(0, monte * t - (monte + 0.18) * t * t, 0)
			var largeur := 0.11 * sin(t * PI * 0.95 + 0.1) + 0.015
			for cote in [-1.0, 1.0]:
				# Une foliole : un triangle allongé, penché vers le bas (palme en V).
				var bout: Vector3 = (prec + p) * 0.5 + lat * cote * largeur + Vector3(0, -largeur * 0.45, 0)
				var c := vert.darkened(r.randf_range(0.0, 0.12))
				var sa := float(s) / segs; var sb := t
				for v in [[prec, sa], [p, sb], [bout, (sa + sb) * 0.5 + 0.08]]:
					sf.set_color(Color(c.r, c.g, c.b, clampf(float(v[1]), 0.0, 1.0)))
					sf.add_vertex(v[0])
			# La nervure elle-même (une bande étroite).
			var c2 := vert.darkened(0.25)
			for v in [[prec + lat * 0.006, float(s) / segs], [p + lat * 0.006, t], [p - lat * 0.006, t], [prec + lat * 0.006, float(s) / segs], [p - lat * 0.006, t], [prec - lat * 0.006, float(s) / segs]]:
				sf.set_color(Color(c2.r, c2.g, c2.b, float(v[1])))
				sf.add_vertex(v[0])
			prec = p
	sf.generate_normals()
	return [m_tronc, sf.commit()]
