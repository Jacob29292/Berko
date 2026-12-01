# Kit Navigx — le sol d'une île au bord de la mer, avec le bon look PAR DÉFAUT (venu de « L'île du phare ») :
# une plage en pente douce qui entre dans l'eau (jamais une marche nette), le sable mouillé au ras de l'eau, le fond
# clair puis plus sombre sous l'eau, l'herbe plus haut, le tout au shader peint. L'écume du bord vient de NavigxOcean.
#   var sol := NavigxIle.terrain(self, hauteur, 90.0)   # hauteur : func(x, z) -> float ; taille du carré (m)
#   NavigxIle.adoucir_rivage(h, x, z, pente_max)          # (outil) : la hauteur adoucie au bord de l'eau
# Règle : au niveau de l'eau, la pente du sol ne dépasse pas ~12° sur 3 m de chaque côté (vérifié par
# navigx_test_rives.gd). Si ta fonction hauteur fait une falaise au bord, passe-la dans NavigxIle.plage().
class_name NavigxIle
extends RefCounted

const SABLE := Color(0.86, 0.77, 0.58)
const SABLE_MOUILLE := Color(0.66, 0.57, 0.43)
const FOND := Color(0.72, 0.68, 0.55)
const HERBE := Color(0.36, 0.52, 0.27)
const HERBE_SECHE := Color(0.55, 0.58, 0.33)


## Une fonction hauteur dont le bord de mer est une plage douce : là où la vraie hauteur passe de +haut_plage à
## -profond_plage, on la remplace par une pente régulière (pente en m/m, 0,2 ≈ 11°).
static func plage(hauteur: Callable, pente := 0.2, haut_plage := 1.2) -> Callable:
	return func(x: float, z: float) -> float:
		var h: float = hauteur.call(x, z)
		if h > haut_plage or h < -2.0:
			return h
		# Distance approximative au rivage : la hauteur divisée par la pente locale (bornée), puis pente douce.
		var e := 0.5
		var g := Vector2(float(hauteur.call(x + e, z)) - float(hauteur.call(x - e, z)), float(hauteur.call(x, z + e)) - float(hauteur.call(x, z - e))).length() / (2.0 * e)
		if g <= pente:
			return h
		var d := h / maxf(g, 0.001)
		return lerpf(d * pente, h, smoothstep(haut_plage * 0.6, haut_plage, h))


## Le sol : un maillage carré centré, couleurs peintes selon la hauteur et la pente, collision à sa forme.
static func terrain(parent: Node3D, hauteur: Callable, taille := 90.0, pas := 1.0) -> Node3D:
	var n := Node3D.new(); n.name = "SolIle"
	parent.add_child(n)
	var N := int(taille / pas)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bruit := FastNoiseLite.new(); bruit.seed = 11; bruit.frequency = 0.08
	var pt := func(i: int, k: int) -> Vector3:
		var x := -taille / 2.0 + taille * i / N; var z := -taille / 2.0 + taille * k / N
		return Vector3(x, float(hauteur.call(x, z)), z)
	var couleur := func(v: Vector3) -> Color:
		var b := bruit.get_noise_2d(v.x, v.z) * 0.5 + 0.5
		var h := v.y
		if h < -0.05:
			return FOND.lerp(FOND.darkened(0.35), clampf(-h / 2.5, 0.0, 1.0))
		if h < 0.25:
			return SABLE_MOUILLE.lerp(SABLE, smoothstep(0.0, 0.25, h))
		if h < 1.1 + b * 0.4:
			return SABLE.darkened(b * 0.06)
		return HERBE.lerp(HERBE_SECHE, b * 0.6).lerp(SABLE, (1.0 - smoothstep(1.1, 1.6 + b * 0.4, h)) * 0.5)
	for i in N:
		for k in N:
			var a: Vector3 = pt.call(i, k); var b2: Vector3 = pt.call(i + 1, k); var c: Vector3 = pt.call(i + 1, k + 1); var d: Vector3 = pt.call(i, k + 1)
			for v in [a, b2, c, a, c, d]:
				var cc: Color = couleur.call(v)
				st.set_color(Color(cc.r, cc.g, cc.b, 0.0))
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := KitBois.mat_peint(Color.WHITE, 0.0, 0.0)
	mi.material_override = m
	mi.set_meta("navigx_garder", true)
	n.add_child(mi)
	var corps := StaticBody3D.new()
	var f := CollisionShape3D.new(); f.shape = mi.mesh.create_trimesh_shape()
	corps.add_child(f); n.add_child(corps)
	return n
