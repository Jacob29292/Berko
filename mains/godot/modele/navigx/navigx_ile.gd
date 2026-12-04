# Kit Navigx — le sol d'une île au bord de la mer, avec le bon look PAR DÉFAUT (venu de « L'île du phare ») :
# une plage en pente douce qui entre dans l'eau (jamais une marche nette), le sable mouillé au ras de l'eau, le fond
# clair puis plus sombre sous l'eau, l'herbe plus haut, peinte (navigx_sol.gdshader). L'écume du bord vient de NavigxOcean.
#   var sol := NavigxIle.terrain(self, hauteur, 90.0, 1.0, positions_des_rochers)   # hauteur : func(x, z) -> float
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


## Le sol : un maillage carré centré, peint par navigx_sol.gdshader (le sol de « L'île du phare ») : grandes taches
## de deux verts, touffes, bosses plus sèches, creux plus sombres, sable aux ondulations, sable mouillé au ras de
## l'eau, fond clair puis sombre. rochers : positions (Vector3) autour desquelles l'herbe est plus sombre (rayon m).
## chemin (optionnel) : func(x, z) -> 0..1 pour un sentier de terre battue. Collision à sa forme.
## Loin de la mer (forêt, plaine) : niveau_eau = le niveau de la rivière ou du lac, largeur_plage = largeur du sable (0 : aucun).
static func terrain(parent: Node3D, hauteur: Callable, taille := 90.0, pas := 1.0, rochers: Array = [], rayon_rocher := 3.0, chemin := Callable(), niveau_eau := 0.0, largeur_plage := 1.9) -> Node3D:
	var n := Node3D.new(); n.name = "SolIle"
	parent.add_child(n)
	var N := int(taille / pas) + 1
	var o := -taille / 2.0
	var h := PackedFloat32Array(); h.resize(N * N)
	for k in N:
		for i in N:
			h[k * N + i] = float(hauteur.call(o + i * pas, o + k * pas))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c3 := maxi(1, int(round(1.5 / pas)))
	for k in N:
		for i in N:
			var x := o + i * pas; var z := o + k * pas; var y := h[k * N + i]
			var ix0 := maxi(i - 1, 0); var ix1 := mini(i + 1, N - 1); var kz0 := maxi(k - 1, 0); var kz1 := mini(k + 1, N - 1)
			st.set_normal(Vector3(h[k * N + ix0] - h[k * N + ix1], 2.0 * pas, h[kz0 * N + i] - h[kz1 * N + i]).normalized())
			var sable := 1.0 - smoothstep(largeur_plage * 0.52, largeur_plage, y - niveau_eau)   # (largeur_plage : 0 = pas de sable, pour un sol loin de la mer)
			var sentier := clampf(float(chemin.call(x, z)), 0.0, 1.0) if chemin.is_valid() else 0.0
			st.set_color(Color(sable, sentier, 0.0, 0.0))   # le sable mouillé est calculé au pixel par le shader
			var courbure := 0.0
			if i >= c3 and k >= c3 and i < N - c3 and k < N - c3:
				courbure = (h[k * N + i - c3] + h[k * N + i + c3] + h[(k - c3) * N + i] + h[(k + c3) * N + i]) / 4.0 - y
			var pied := 0.0
			for r in rochers:
				var d := Vector2(x - (r as Vector3).x, z - (r as Vector3).z).length()
				pied = maxf(pied, 1.0 - smoothstep(rayon_rocher * 0.4, rayon_rocher, d))
			st.set_uv2(Vector2(courbure, pied))
			st.add_vertex(Vector3(x, y, z))
	for k in N - 1:
		for i in N - 1:
			var a := k * N + i
			for v in [a, a + 1, a + N + 1, a, a + N + 1, a + N]:
				st.add_index(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_sol.gdshader")
	m.set_shader_parameter("niveau_eau", niveau_eau)
	mi.material_override = m
	mi.set_meta("navigx_garder", true)
	n.add_child(mi)
	var corps := StaticBody3D.new()
	var f := CollisionShape3D.new(); f.shape = mi.mesh.create_trimesh_shape()
	corps.add_child(f); n.add_child(corps)
	return n
