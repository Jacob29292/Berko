# La carte de l'île en papier (interface dans le monde, 2e passe) : touche M (ou Tab), le gardien sort de sa poche
# une vieille carte dessinée à l'encre. Elle glisse devant la caméra, ondule un peu, et se range de la même façon.
# Dessinée une fois, au premier dépliage, d'après le relief du jeu (côte, courbes de niveau) et le plan (sentier,
# lieux). Les noms sont écrits à la plume (Label3D posés sur le papier). Les coffres sont marqués d'un « ? »,
# barré d'une croix rouge quand il a été ouvert. Pas de point « vous êtes ici » : on se repère comme un vrai marin.
class_name CartePapier
extends Node3D

var jeu: Node3D
var ouverte := false
var _feuille: MeshInstance3D
var _t := 0.0                 # 0 = rangée, 1 = dépliée devant les yeux
var _coffres: Array = []      # [nœud, croix Label3D]
var _x0 := -70.0
var _z0 := -70.0
var _taille := 140.0
const TEX := 640
const COTE_M := 0.44          # taille de la feuille (m) à 0,5 m de l'œil


func basculer() -> void:
	if _feuille == null:
		_fabriquer()
	ouverte = not ouverte
	NavigxPunch.flash(Color(0.9, 0.82, 0.6), 0.08)


func _process(delta: float) -> void:
	if _feuille == null:
		return
	_t = move_toward(_t, 1.0 if ouverte else 0.0, delta * 3.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _feuille.get_parent() != cam:
		_feuille.get_parent().remove_child(_feuille)
		cam.add_child(_feuille)
	var e := _t * _t * (3.0 - 2.0 * _t)
	_feuille.visible = _t > 0.001
	var tps := Time.get_ticks_msec() / 1000.0
	# Elle monte du bas de l'écran (la poche) en se redressant, puis respire un peu dans les mains.
	_feuille.position = Vector3(0.01 + 0.012 * sin(tps * 0.7), lerpf(-0.6, -0.03, e) + 0.005 * sin(tps * 1.3), -0.5)
	# Jamais parfaitement face à la caméra : un peu tournée et penchée, comme tenue par quelqu'un.
	_feuille.rotation = Vector3(lerpf(-1.2, -0.16, e), 0.1 + 0.02 * sin(tps * 0.5), lerpf(0.25, 0.05 + 0.012 * sin(tps * 0.9), e))
	for cf in _coffres:
		(cf[1] as Label3D).visible = (cf[0] as Node).get_meta("ouvert", false)


## Le creux de la feuille au point uv (-0.5..0.5) : la même courbure que dans carte_papier.gdshader.
func _courbe(uv: Vector2) -> float:
	var v := uv.y + 0.5
	return -uv.x * uv.x * 0.10 + absf(uv.x) * 0.012 - pow(1.0 - v, 2.0) * 0.03


func _vers_carte(p: Vector3) -> Vector2:
	# Monde (x, z) -> coordonnées de la feuille (-0.5..0.5), nord (−z) en haut.
	return Vector2((p.x - _x0) / _taille - 0.5, (p.z - _z0) / _taille - 0.5)


func _fabriquer() -> void:
	var plan: Dictionary = jeu.plan
	# Le cadre : la côte du plan, plus une marge de mer.
	var mn := Vector2(INF, INF); var mx := Vector2(-INF, -INF)
	for c in plan["cote"]:
		mn = mn.min(Vector2(c[0], c[1])); mx = mx.max(Vector2(c[0], c[1]))
	var centre := (mn + mx) / 2.0
	_taille = maxf(mx.x - mn.x, mx.y - mn.y) + 36.0
	_x0 = centre.x - _taille / 2.0
	_z0 = centre.y - _taille / 2.0
	var img := _dessiner()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/carte_papier.gdshader")
	mat.set_shader_parameter("papier", ImageTexture.create_from_image(img))
	_feuille = MeshInstance3D.new()
	_feuille.name = "CartePapier"
	var q := PlaneMesh.new()
	q.size = Vector2(COTE_M, COTE_M)
	q.orientation = PlaneMesh.FACE_Z
	q.subdivide_width = 12; q.subdivide_depth = 12
	_feuille.mesh = q
	_feuille.material_override = mat
	_feuille.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_feuille.visible = false
	add_child(_feuille)
	_mains()
	# Les noms, à la plume.
	var lieux := [["Le phare", Vector3(plan["phare"][0], 0, plan["phare"][1]), Vector2(0, -0.045)]]
	lieux.append(["Cabane", Vector3(plan["cabane"]["ou"][0], 0, plan["cabane"]["ou"][1]), Vector2(0, 0.04)])
	lieux.append(["Grotte", Vector3(plan["grotte"]["ou"][0], 0, plan["grotte"]["ou"][1]), Vector2(0, 0.04)])
	lieux.append(["Ruines", Vector3(plan["ruines"]["ou"][0], 0, plan["ruines"]["ou"][1]), Vector2(0, 0.04)])
	var qa: Dictionary = plan["quai"]
	lieux.append(["Quai", Vector3(qa["fin"][0], 0, qa["fin"][1]), Vector2(0, 0.035)])
	if plan.has("epave"):
		lieux.append(["Épave", Vector3(plan["epave"]["ou"][0], 0, plan["epave"]["ou"][1]), Vector2(0, 0.04)])
	for l in lieux:
		var uv: Vector2 = _vers_carte(l[1]) + l[2]
		_ecrire(l[0], uv, 30, Color(0.22, 0.13, 0.07))
	_ecrire("L'île du phare", Vector2(-0.18, -0.4), 36, Color(0.25, 0.13, 0.06))
	# Les coffres : « ? » à l'encre, et une croix rouge par-dessus une fois ouvert.
	for c in get_tree().get_nodes_in_group("coffres_tous"):
		var uv := _vers_carte((c as Node3D).global_position)
		_ecrire("?", uv, 34, Color(0.3, 0.16, 0.08))
		var croix := _ecrire("✕", uv, 52, Color(0.62, 0.12, 0.08))
		croix.visible = false
		_coffres.append([c, croix])


func _ecrire(texte: String, uv: Vector2, taille: int, couleur: Color) -> Label3D:
	var l := Label3D.new()
	l.text = texte
	if NavigxUI.police_titre != null:
		l.font = NavigxUI.police_titre
	l.font_size = taille
	l.pixel_size = 0.00028
	l.modulate = couleur
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.render_priority = 2
	l.position = Vector3(uv.x * COTE_M, -uv.y * COTE_M, _courbe(uv) + 0.002)
	_feuille.add_child(l)
	return l


## Le papier et l'encre, pixel par pixel (une seule fois).
func _dessiner() -> Image:
	var N := TEX
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var bruit := FastNoiseLite.new(); bruit.seed = 77; bruit.frequency = 0.012
	var fin := FastNoiseLite.new(); fin.seed = 78; fin.frequency = 0.08
	# Le relief, échantillonné en grille grossière puis lissé (courbes de niveau propres).
	var G := 160
	var h := PackedFloat32Array(); h.resize(G * G)
	for j in G:
		for i in G:
			var x := _x0 + (i + 0.5) / G * _taille
			var z := _z0 + (j + 0.5) / G * _taille
			h[j * G + i] = float(jeu.hauteur(x, z))
	var hauteur_a := func(u: float, v: float) -> float:
		var fx := clampf(u * G - 0.5, 0.0, G - 1.001); var fy := clampf(v * G - 0.5, 0.0, G - 1.001)
		var ix := int(fx); var iy := int(fy); var tx := fx - ix; var ty := fy - iy
		var a := lerpf(h[iy * G + ix], h[iy * G + ix + 1], tx)
		var b := lerpf(h[(iy + 1) * G + ix], h[(iy + 1) * G + ix + 1], tx)
		return lerpf(a, b, ty)
	var papier := Color(0.86, 0.77, 0.58)
	var terre := Color(0.82, 0.72, 0.5)
	var encre := Color(0.24, 0.15, 0.08)
	var mer := Color(0.74, 0.74, 0.62)
	# La côte tracée à la main : on fait trembler le niveau de la mer avec un bruit (caps, criques, pas d'ovale lisse).
	var trace := FastNoiseLite.new(); trace.seed = 91; trace.frequency = 0.018
	var trace_fin := FastNoiseLite.new(); trace_fin.seed = 92; trace_fin.frequency = 0.07
	var main_levee := func(u: float, v: float) -> float:
		return float(hauteur_a.call(u, v)) + trace.get_noise_2d(u * N, v * N) * 0.8 + trace_fin.get_noise_2d(u * N, v * N) * 0.18
	for y in N:
		for x in N:
			var u := (x + 0.5) / N; var v := (y + 0.5) / N
			var hh: float = main_levee.call(u, v)
			var c := mer.lerp(papier, 0.35) if hh < 0.0 else terre.lerp(Color(0.72, 0.66, 0.44), clampf(hh / 14.0, 0.0, 1.0) * 0.5)
			# Taches du vieux papier, bords brunis.
			var t := bruit.get_noise_2d(x, y) * 0.5 + 0.5
			c = c.darkened(0.1 * t + 0.04 * fin.get_noise_2d(x, y))
			var bord := maxf(absf(u - 0.5), absf(v - 0.5)) * 2.0
			c = c.darkened(smoothstep(0.78, 1.0, bord) * 0.35)
			# Pliures (une verticale, une horizontale).
			c = c.darkened(0.08 * (1.0 - smoothstep(0.0, 0.004, absf(u - 0.5))) + 0.08 * (1.0 - smoothstep(0.0, 0.004, absf(v - 0.5))))
			# Une vieille tache (rond de tasse) en haut à droite, et une plus petite, pâle, en bas.
			for t2 in [[Vector2(0.73, 0.27), 0.085, 0.16], [Vector2(0.2, 0.72), 0.045, 0.08]]:
				var dt := Vector2(u, v).distance_to(t2[0]) / float(t2[1])
				if dt < 1.15:
					var anneau := 1.0 - smoothstep(0.0, 0.08, absf(dt - 1.0 + 0.04 * fin.get_noise_2d(x * 4.0, y * 4.0)))
					c = c.darkened(float(t2[2]) * (0.35 * (1.0 - smoothstep(0.0, 1.0, dt)) + anneau)).lerp(Color(0.55, 0.38, 0.2), 0.08 * anneau)
			img.set_pixel(x, y, c)
	# L'encre : la côte (trait épais), les courbes de niveau tous les 3 m (trait fin), des vaguelettes au large.
	var pas := 1.0 / N
	for y in range(1, N - 1):
		for x in range(1, N - 1):
			var u := (x + 0.5) / N; var v := (y + 0.5) / N
			var hc: float = main_levee.call(u, v)
			var hx: float = main_levee.call(u + pas, v)
			var hy: float = main_levee.call(u, v + pas)
			if (hc < 0.0) != (hx < 0.0) or (hc < 0.0) != (hy < 0.0):
				_tache(img, x, y, 1.1 + 0.9 * (trace_fin.get_noise_2d(x * 3.0, y * 3.0) * 0.5 + 0.5), encre, 0.95)
			elif hc > 0.5:
				var n0 := floorf(hc / 3.0); var nx := floorf(hx / 3.0); var ny := floorf(hy / 3.0)
				if n0 != nx or n0 != ny:
					_tache(img, x, y, 0.7, encre, 0.45)
	var r := RandomNumberGenerator.new(); r.seed = 5
	for k in 70:
		var x := r.randi_range(20, N - 40); var y := r.randi_range(20, N - 20)
		if hauteur_a.call((x + 0.5) / N, (y + 0.5) / N) < -1.5:
			for d in 14:
				_tache(img, x + d, y + int(sin(d * 0.9) * 2.0), 0.6, encre, 0.35)
	# Le sentier : des pointillés.
	var sp: Array = jeu.plan["sentier"]
	for i in sp.size() - 1:
		var a := _vers_px(Vector3(sp[i][0], 0, sp[i][1])); var b := _vers_px(Vector3(sp[i + 1][0], 0, sp[i + 1][1]))
		var long := a.distance_to(b)
		var nb := int(long / 3.0)
		for k in nb:
			if k % 3 != 2:
				var p := a.lerp(b, float(k) / maxf(nb, 1))
				_tache(img, int(p.x), int(p.y), 1.0, Color(0.45, 0.2, 0.1), 0.7)
	# Les lieux : petits dessins à la plume.
	var ph := _vers_px(Vector3(jeu.plan["phare"][0], 0, jeu.plan["phare"][1]))
	for k in 10:
		_trait(img, ph + Vector2(-4 + k * 0.2, 8 - k * 1.6), ph + Vector2(4 - k * 0.2, 8 - k * 1.6), encre, 0.8)
	_trait(img, ph + Vector2(-4, 8), ph + Vector2(-2, -8), encre, 1.0)
	_trait(img, ph + Vector2(4, 8), ph + Vector2(2, -8), encre, 1.0)
	for a in 8:
		var d := Vector2(cos(a * TAU / 8.0), sin(a * TAU / 8.0))
		_trait(img, ph + Vector2(0, -10) + d * 4.0, ph + Vector2(0, -10) + d * 9.0, Color(0.6, 0.38, 0.1), 0.6)
	var cb := _vers_px(Vector3(jeu.plan["cabane"]["ou"][0], 0, jeu.plan["cabane"]["ou"][1]))
	_trait(img, cb + Vector2(-6, 0), cb + Vector2(6, 0), encre, 1.0)
	_trait(img, cb + Vector2(-6, 0), cb + Vector2(0, -6), encre, 1.0)
	_trait(img, cb + Vector2(6, 0), cb + Vector2(0, -6), encre, 1.0)
	_trait(img, cb + Vector2(-5, 0), cb + Vector2(-5, 6), encre, 1.0)
	_trait(img, cb + Vector2(5, 0), cb + Vector2(5, 6), encre, 1.0)
	_trait(img, cb + Vector2(-5, 6), cb + Vector2(5, 6), encre, 1.0)
	var gr := _vers_px(Vector3(jeu.plan["grotte"]["ou"][0], 0, jeu.plan["grotte"]["ou"][1]))
	for k in 12:
		var a0 := PI + k * PI / 12.0; var a1 := PI + (k + 1) * PI / 12.0
		_trait(img, gr + Vector2(cos(a0), sin(a0)) * 6.0, gr + Vector2(cos(a1), sin(a1)) * 6.0, encre, 1.4)
	var ru := _vers_px(Vector3(jeu.plan["ruines"]["ou"][0], 0, jeu.plan["ruines"]["ou"][1]))
	for k in 3:
		_trait(img, ru + Vector2(-5 + k * 5, 5), ru + Vector2(-5 + k * 5, -4 + (k % 2) * 3), encre, 1.1)
	var qa: Dictionary = jeu.plan["quai"]
	_trait(img, _vers_px(Vector3(qa["depart"][0], 0, qa["depart"][1])), _vers_px(Vector3(qa["fin"][0], 0, qa["fin"][1])), Color(0.4, 0.24, 0.1), 1.8)
	# La rose des vents, en bas à droite.
	var rv := Vector2(N * 0.84, N * 0.84)
	for a in 4:
		var d := Vector2(cos(a * PI / 2.0 - PI / 2.0), sin(a * PI / 2.0 - PI / 2.0))
		var lat := Vector2(-d.y, d.x)
		_trait(img, rv + d * 30.0, rv + lat * 6.0, encre, 1.0)
		_trait(img, rv + d * 30.0, rv - lat * 6.0, encre, 1.0)
	for k in 32:
		var a0 := k * TAU / 32.0
		_tache(img, int(rv.x + cos(a0) * 14.0), int(rv.y + sin(a0) * 14.0), 0.7, encre, 0.6)
	return img


func _vers_px(p: Vector3) -> Vector2:
	var uv := _vers_carte(p) + Vector2(0.5, 0.5)
	return uv * TEX


func _trait(img: Image, a: Vector2, b: Vector2, c: Color, r: float) -> void:
	var nb := int(a.distance_to(b) * 1.5) + 1
	for k in nb + 1:
		var p := a.lerp(b, float(k) / nb)
		_tache(img, int(p.x), int(p.y), r, c, 0.9)


func _tache(img: Image, x: int, y: int, r: float, c: Color, force: float) -> void:
	var ri := int(ceil(r))
	for dy in range(-ri, ri + 1):
		for dx in range(-ri, ri + 1):
			var px := x + dx; var py := y + dy
			if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height():
				continue
			var d := sqrt(float(dx * dx + dy * dy))
			var a := clampf(r + 0.5 - d, 0.0, 1.0) * force
			if a > 0.0:
				img.set_pixel(px, py, img.get_pixel(px, py).lerp(c, a))


## Les deux mains du gardien qui tiennent la carte par les bords du bas : la paume et les doigts derrière la
## feuille, le pouce posé dessus, la manche du ciré qui descend hors de l'écran. Couleurs « éclairées par la
## lanterne » posées dans les sommets (matériau sans lumière, comme la feuille).
func _mains() -> void:
	# Les gants de cuir brun du gardien (comme sur le modèle) : épais, doigts gros et arrondis (2e passe : les mains
	# roses et fines faisaient des pinces en plastique).
	var cuir := Color(0.4, 0.26, 0.15)
	var manche := Color(0.66, 0.52, 0.24)
	for s in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var uv := Vector2(s * 0.47, 0.36 - (0.03 if s > 0 else 0.0))
		var o := Vector3(uv.x * COTE_M, -uv.y * COTE_M, _courbe(uv))
		# La paume et les doigts, derrière la feuille : gros doigts ronds qui dépassent sur le côté.
		KitObjets.ellipsoide(st, Transform3D(Basis(Vector3(0, 0, 1), s * 0.5), o + Vector3(s * 0.024, -0.008, -0.03)), Vector3(0.05, 0.062, 0.028), cuir.darkened(0.2), cuir.darkened(0.5), 10, 14)
		for k in 4:
			KitObjets.ellipsoide(st, Transform3D(Basis(Vector3(0, 0, 1), s * (0.15 + k * 0.13)), o + Vector3(s * (0.05 + k * 0.003), 0.04 - k * 0.022, -0.016)), Vector3(0.028, 0.017, 0.019), cuir.darkened(0.08), cuir.darkened(0.42), 8, 12)
		# Le pouce ganté, épais, posé sur la carte ; une couture plus claire sur le dessus.
		KitObjets.ellipsoide(st, Transform3D(Basis(Vector3(0, 0, 1), s * -0.5), o + Vector3(-s * 0.008, 0.02, 0.012)), Vector3(0.019, 0.036, 0.015), cuir.lightened(0.06), cuir.darkened(0.35), 10, 14)
		KitObjets.ellipsoide(st, Transform3D(Basis(Vector3(0, 0, 1), s * -0.5), o + Vector3(-s * 0.012, 0.024, 0.026)), Vector3(0.003, 0.028, 0.002), cuir.lightened(0.14), Color(-1, 0, 0), 4, 8)
		# Le revers du gant (manchette évasée) avant la manche.
		KitObjets.cylindre(st, Transform3D(Basis(Vector3(0, 0, 1), s * 0.55) * Basis(Vector3(1, 0, 0), -0.3), o + Vector3(s * 0.026, -0.05, -0.028)), 0.05, 0.046, 0.035, cuir.darkened(0.1), 14, 0.3)
		# La manche du ciré (poignet épais), qui part vers le bas et l'extérieur.
		KitObjets.cylindre(st, Transform3D(Basis(Vector3(0, 0, 1), s * 0.55) * Basis(Vector3(1, 0, 0), -0.3), o + Vector3(s * 0.03, -0.075, -0.03)), 0.05, 0.042, 0.09, manche, 14, 0.35)
		st.index()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "Main" + ("D" if s > 0 else "G")
		_feuille.add_child(mi)
