# Kit Navigx — végétation construite en code : palmiers (tronc courbe, palmes au vent, collision caméra sur le tronc).
# La végétation faite en code (semaine 2) : palmiers (tronc annelé gris-brun peu tordu, palmes qui bougent au vent),
# buissons. Shader peint pour le tronc, feuille.gdshader (deux faces + vent) pour le feuillage.
class_name KitVege
extends RefCounted

static var _mat_feuille: ShaderMaterial
static var _cache := {}


static func mat_feuille() -> ShaderMaterial:
	if _mat_feuille == null:
		_mat_feuille = ShaderMaterial.new()
		_mat_feuille.shader = load("res://navigx/navigx_feuille.gdshader")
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
	# Le tronc arrête la CAMÉRA (couche 2 seulement : le gardien, lui, ne s'y cogne pas plus qu'avant) : sans ça, la
	# caméra entrait dans les troncs penchés (écran noir, critique du testeur).
	var cam_corps := StaticBody3D.new()
	cam_corps.collision_layer = 2
	cam_corps.collision_mask = 0
	var courbe: float = m[2]
	for k in 4:
		var t0 := k / 4.0; var t1 := (k + 1) / 4.0
		var a := Vector3(courbe * t0 * t0, t0, 0); var b := Vector3(courbe * t1 * t1, t1, 0)
		var f := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
		cap.radius = lerpf(0.075, 0.045, t0); cap.height = a.distance_to(b) + cap.radius * 2.0
		f.shape = cap
		f.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) / 2.0)
		cam_corps.add_child(f)
	n.add_child(cam_corps)
	return n


static func _palmier_maillages(graine: int) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = 500 + graine * 13
	var h := 1.0
	var courbe := r.randf_range(0.14, 0.24)      # une seule courbe douce, bien visible
	var axe := func(t: float) -> Vector3:
		return Vector3(courbe * t * t, t * h, 0.0)
	# Le tronc : un seul tube continu qui s'amincit, courbe douce, bourrelets en léger relief (pas des cylindres
	# séparés), brun-gris chaud plus sombre dans les sillons, base évasée enfoncée dans le sable.
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lignes := 64; var tours := 18
	var bourrelets := 15.0
	var anneau := func(t: float) -> Array:
		var p: Vector3 = axe.call(t)
		var dir: Vector3 = ((axe.call(minf(t + 0.01, 1.0)) as Vector3) - (axe.call(maxf(t - 0.01, 0.0)) as Vector3)).normalized()
		var bs := Basis(Quaternion(Vector3.UP, dir))
		var b := fposmod(t * bourrelets, 1.0)
		var relief := 1.0 + 0.09 * smoothstep(0.55, 0.9, b) - 0.05 * smoothstep(0.9, 1.0, b)
		var rayon := lerpf(0.062, 0.032, pow(t, 0.8)) * relief * (1.0 + 0.7 * (1.0 - smoothstep(0.0, 0.07, t)))
		var sillon := smoothstep(0.88, 1.0, b)
		# Brun chaud et fibreux (2e passe : gris-blanc lisse, il faisait poteau en béton), sillons bien marqués.
		var c := Color(0.48, 0.36, 0.25).lerp(Color(0.6, 0.47, 0.33), 0.5 + 0.5 * sin(t * 37.0)).darkened(0.38 * sillon + 0.12 * (1.0 - t))
		return [p, bs, rayon, c]
	var prec_an: Array = anneau.call(-0.04)
	for i in range(1, lignes + 1):
		var t := float(i) / lignes
		var cur: Array = anneau.call(t)
		for k in tours:
			var a0 := k * TAU / tours; var a1 := (k + 1) * TAU / tours
			var pts := []
			for e in [[prec_an, a0], [cur, a0], [cur, a1], [prec_an, a1]]:
				var an: Array = e[0]; var a: float = e[1]
				var ndir := (an[1] as Basis) * Vector3(cos(a), 0, sin(a))
				pts.append([(an[0] as Vector3) + ndir * float(an[2]), ndir, an[3]])
			for idx in [0, 2, 1, 0, 3, 2]:
				var v: Array = pts[idx]
				var cc: Color = v[2]
				st.set_color(Color(cc.r, cc.g, cc.b, 0.0))
				st.set_normal(v[1])
				st.add_vertex(v[0])
		prec_an = cur
	# Noix de coco sous la couronne.
	var tete: Vector3 = axe.call(1.0)
	for k in r.randi_range(3, 5):
		var a := k * TAU / 4.0 + r.randf() * 0.5
		var p := tete + Vector3(cos(a) * 0.035, -0.03 - r.randf() * 0.02, sin(a) * 0.035)
		KitObjets.cylindre(st, Transform3D(Basis(), p - Vector3(0, 0.02, 0)), 0.022, 0.022, 0.04, Color(0.36, 0.3, 0.16), 8, 0.2)
	var m_tronc := st.commit()
	# Les palmes : 10-13, une nervure courbe qui retombe, des folioles en V de chaque côté.
	var sf := SurfaceTool.new(); sf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nb := r.randi_range(14, 18)
	var mortes := r.randi_range(2, 4)
	for i in nb + mortes:
		var morte := i >= nb
		var a := i * TAU / nb + r.randf_range(-0.15, 0.15) if not morte else r.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var long := r.randf_range(0.45, 0.6) if not morte else r.randf_range(0.3, 0.4)
		var monte := r.randf_range(0.04, 0.2) if not morte else -0.25
		var vert := (Color(0.2, 0.4, 0.18) if r.randf() < 0.5 else Color(0.33, 0.5, 0.2)).lerp(Color(0.42, 0.5, 0.22), r.randf() * 0.3)
		if morte:
			vert = Color(0.5, 0.38, 0.22).lerp(Color(0.42, 0.32, 0.2), r.randf())
		var segs := 14
		var prec := tete
		var lat := Vector3(-dir.z, 0, dir.x)
		for s in segs:
			var t := float(s + 1) / segs
			var p := tete + dir * long * t + Vector3(0, monte * t - (monte + 0.2) * t * t, 0)
			if morte:
				p = tete + dir * long * 0.35 * t + Vector3(0, -long * t, 0)
			var largeur := 0.12 * sin(t * PI * 0.9 + 0.12) + 0.02
			# Trois folioles fines par segment et par côté, qui tombent (palme en V qui pend).
			for f in 3:
				var u := (float(s) + (f + 0.5) / 3.0) / segs
				var q := tete + dir * long * u + Vector3(0, monte * u - (monte + 0.2) * u * u, 0)
				if morte:
					q = tete + dir * long * 0.35 * u + Vector3(0, -long * u, 0)
				for cote in [-1.0, 1.0]:
					var bout: Vector3 = q + lat * cote * largeur * 1.15 + Vector3(0, -largeur * 0.9, 0) + dir * 0.02
					var c := vert.darkened(r.randf_range(0.0, 0.15))
					var ep := 0.006
					var tri := [[q - dir * ep, u], [q + dir * ep * 2.0, u], [bout, u + 0.15]]
					for v in tri:
						sf.set_color(Color(c.r, c.g, c.b, clampf(float(v[1]), 0.0, 1.0) * (0.6 if morte else 1.0)))
						sf.add_vertex(v[0])
			var c2 := vert.darkened(0.3)
			for v in [[prec + lat * 0.005, float(s) / segs], [p + lat * 0.005, t], [p - lat * 0.005, t], [prec + lat * 0.005, float(s) / segs], [p - lat * 0.005, t], [prec - lat * 0.005, float(s) / segs]]:
				sf.set_color(Color(c2.r, c2.g, c2.b, float(v[1])))
				sf.add_vertex(v[0])
			prec = p
	sf.generate_normals()
	return [m_tronc, sf.commit(), courbe]
