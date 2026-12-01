# Kit Navigx — une rivière qui coule (trou trouvé par la 2e scène test : le kit n'avait que la mer).
# Le lit suit une ligne de points (x, niveau de l'eau, z) qui descend ; le sol est creusé en pente douce de chaque
# côté (on peut toujours sortir de l'eau), l'eau est un ruban animé (navigx_riviere.gdshader).
#   var lit := PackedVector3Array([Vector3(-40, 2.0, -10), Vector3(0, 1.6, 0), Vector3(40, 1.1, 12)])
#   hauteur = NavigxRiviere.creuser(hauteur_de_base, lit, 5.0, 1.0)   # AVANT de faire le sol
#   NavigxRiviere.creer(self, lit, 5.0)                                # l'eau
#   NavigxRiviere.distance(lit, p) / niveau(lit, p)                     # pour placer des objets
# Un lac : NavigxLac. Le test des rives (navigx_test_rives.gd) trouve les rivières et les lacs (groupe « navigx_eaux »).
class_name NavigxRiviere
extends RefCounted


## Distance horizontale au lit, et le niveau de l'eau au point le plus proche : Vector2(distance, niveau).
static func proche(lit: PackedVector3Array, p: Vector3) -> Vector2:
	var meilleur := INF
	var niveau := lit[0].y
	for i in lit.size() - 1:
		var a := Vector2(lit[i].x, lit[i].z); var b := Vector2(lit[i + 1].x, lit[i + 1].z)
		var ab := b - a
		var t := clampf((Vector2(p.x, p.z) - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := Vector2(p.x, p.z).distance_to(a + ab * t)
		if d < meilleur:
			meilleur = d
			niveau = lerpf(lit[i].y, lit[i + 1].y, t)
	return Vector2(meilleur, niveau)


static func distance(lit: PackedVector3Array, p: Vector3) -> float:
	return proche(lit, p).x


static func niveau(lit: PackedVector3Array, p: Vector3) -> float:
	return proche(lit, p).y


## Une fonction hauteur creusée par la rivière : le lit sous l'eau (profondeur au milieu), des berges en pente douce
## (« berge » m de large, ~20°), et le sol remonté juste au-dessus de l'eau si le terrain était plus bas (pas d'eau
## qui flotte au-dessus d'un creux).
static func creuser(hauteur: Callable, lit: PackedVector3Array, largeur := 5.0, profondeur := 1.0, berge := 3.5) -> Callable:
	return func(x: float, z: float) -> float:
		var h: float = hauteur.call(x, z)
		var pn := proche(lit, Vector3(x, 0, z))
		var d := pn.x; var eau := pn.y
		var demi := largeur * 0.5
		if d < demi:
			# Sous l'eau : le fond, qui remonte en douceur jusqu'au bord (pente nulle au ras de l'eau).
			return minf(h, eau - profondeur * (1.0 - smoothstep(largeur * 0.15, demi, d)))
		# Au-dessus : une berge en pente douce (0,35 ≈ 19°, « berge » règle la largeur de la grève) taillée dans le terrain
		# (vérifié par navigx_test_rives.gd : l'ancienne berge fondue dans une colline faisait 40 % de bords > 30°).
		var pente := 1.2 / maxf(berge, 0.5)
		var rive := eau + (d - demi) * minf(pente, 0.35)
		if d > demi + 25.0:
			return h
		var sol := minf(h, rive)
		if d < demi + berge:
			sol = maxf(sol, minf(rive, eau + 0.25))   # jamais un creux sous l'eau juste à côté de la rivière
		return sol


## L'eau : un ruban qui suit le lit (un peu plus large que l'eau : ses bords passent sous les berges).
## rochers : [[position, rayon], ...] des rochers posés dans l'eau (écume autour), 8 au plus.
static func creer(parent: Node3D, lit: PackedVector3Array, largeur := 5.0, vitesse := 0.8, rochers: Array = []) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# On recoupe le lit tous les ~1,5 m (courbes douces).
	var pts := PackedVector3Array()
	for i in lit.size() - 1:
		var n := maxi(1, int(lit[i].distance_to(lit[i + 1]) / 1.5))
		for k in n:
			pts.append(lit[i].lerp(lit[i + 1], float(k) / n))
	pts.append(lit[lit.size() - 1])
	var long := 0.0
	var demi := largeur * 0.5 + 0.6
	var pentes: Array[float] = []
	for i in pts.size() - 1:
		pentes.append((pts[i].y - pts[i + 1].y) / maxf(Vector2(pts[i].x - pts[i + 1].x, pts[i].z - pts[i + 1].z).length(), 0.01))
	for i in pts.size() - 1:
		var a := pts[i]; var b := pts[i + 1]
		var da := ((pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) * Vector3(1, 0, 1)).normalized()
		var db := ((pts[mini(i + 2, pts.size() - 1)] - pts[i]) * Vector3(1, 0, 1)).normalized()
		var la := Vector3(-da.z, 0, da.x) * demi; var lb := Vector3(-db.z, 0, db.x) * demi
		var l2 := long + a.distance_to(b)
		var q := [[a - la, Vector2(long, 0)], [a + la, Vector2(long, 1)], [b + lb, Vector2(l2, 1)], [b - lb, Vector2(l2, 0)]]
		# La pente (une chute : écume au pied), lissée d'un sommet à l'autre (pas de marche entre deux morceaux).
		var pa := (pentes[maxi(i - 1, 0)] + pentes[i]) * 0.5
		var pb := (pentes[i] + pentes[mini(i + 1, pentes.size() - 1)]) * 0.5
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[idx][1]); st.set_uv2(Vector2(pa if idx < 2 else pb, 0)); st.set_normal(Vector3.UP); st.add_vertex(q[idx][0])
		long = l2
	var mi := MeshInstance3D.new()
	mi.name = "Riviere"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_riviere.gdshader")
	m.set_shader_parameter("vitesse", vitesse)
	var rr := PackedVector4Array(); rr.resize(8)
	for k in mini(rochers.size(), 8):
		var ro: Array = rochers[k]
		rr[k] = Vector4((ro[0] as Vector3).x, (ro[0] as Vector3).y, (ro[0] as Vector3).z, float(ro[1]))
	m.set_shader_parameter("rochers", rr)
	# Chaque rocher dans les coordonnées du lit (distance le long, position en travers) : son sillage d'écume part vers l'aval.
	var rl := PackedVector4Array(); rl.resize(8)
	for k in mini(rochers.size(), 8):
		var p: Vector3 = rochers[k][0]
		var meilleur := INF
		var cumul := 0.0
		for i in pts.size() - 1:
			var a := pts[i] * Vector3(1, 0, 1); var b := pts[i + 1] * Vector3(1, 0, 1)
			var ab := b - a
			var u := clampf((p * Vector3(1, 0, 1) - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var d := (a + ab * u).distance_to(p * Vector3(1, 0, 1))
			if d < meilleur:
				meilleur = d
				var dir := ab.normalized()
				var lat := Vector3(-dir.z, 0, dir.x)
				rl[k] = Vector4(cumul + ab.length() * u, 0.5 + (p * Vector3(1, 0, 1) - a).dot(lat) / (2.0 * demi), float(rochers[k][1]), 0.0)
			cumul += pts[i].distance_to(pts[i + 1])
	m.set_shader_parameter("rochers_lit", rl)
	m.set_shader_parameter("demi_largeur", demi)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("navigx_garder", true)
	# Le test des rives la trouve (on doit pouvoir sortir de l'eau partout).
	mi.add_to_group("navigx_eaux")
	mi.set_meta("navigx_eau", {"sorte": "riviere", "lit": lit, "largeur": largeur})
	parent.add_child(mi)
	return mi
