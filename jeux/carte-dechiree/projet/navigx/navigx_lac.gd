# Kit Navigx — un lac ou un étang (eau calme), à côté de NavigxRiviere. Le sol est creusé en cuvette à berges douces
# (on peut toujours en sortir), l'eau est un disque au shader de la rivière sans courant (bords sombres, reflets).
#   hauteur = NavigxLac.creuser(hauteur_de_base, centre, 12.0, 1.4)   # AVANT de faire le sol (centre.y = niveau de l'eau)
#   NavigxLac.creer(self, centre, 12.0)                               # l'eau
# Le test des rives (navigx_test_rives.gd) trouve tout seul les lacs et les rivières du kit (groupe « navigx_eaux »).
class_name NavigxLac
extends RefCounted


## Une fonction hauteur creusée en cuvette : profondeur au milieu, berge de « berge » m en pente douce (~15°), sol
## remonté juste au-dessus de l'eau autour (pas d'eau qui flotte au-dessus d'un creux).
static func creuser(hauteur: Callable, centre: Vector3, rayon := 12.0, profondeur := 1.4, berge := 5.0) -> Callable:
	return func(x: float, z: float) -> float:
		var h := float(hauteur.call(x, z))
		# Une rive irrégulière (jamais un rond parfait) : le rayon varie avec l'angle.
		var a := atan2(z - centre.z, x - centre.x)
		var d := Vector2(x - centre.x, z - centre.z).length() / (1.0 + 0.14 * sin(3.0 * a + 1.3) + 0.07 * sin(5.0 * a + 0.4))
		var fond := centre.y - profondeur * (1.0 - smoothstep(rayon * 0.3, rayon, d))
		if d < rayon:
			return fond
		var t := smoothstep(rayon, rayon + berge, d)
		return lerpf(centre.y + 0.05 + (d - rayon) * 0.25, h, t)


## L'eau : un disque (un peu plus grand que le lac : son bord passe sous la berge).
static func creer(parent: Node3D, centre: Vector3, rayon := 12.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var R := (rayon + 1.0) * 1.22   # couvre la rive irrégulière (le bord visible vient du sol, au pixel : voir le shader)
	var seg := 96; var anneaux := 8
	for i in anneaux:
		for j in seg:
			var q := []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var r: float = R * float(c[0]) / anneaux
				var a: float = TAU * float(c[1]) / seg
				q.append([Vector3(cos(a) * r, 0, sin(a) * r), Vector2(a * R, 0.5 + 0.5 * r / R)])
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_uv(q[idx][1]); st.set_uv2(Vector2.ZERO); st.set_normal(Vector3.UP); st.add_vertex(q[idx][0])
	var mi := MeshInstance3D.new(); mi.name = "Lac"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_riviere.gdshader")
	m.set_shader_parameter("vitesse", 0.05)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("navigx_garder", true)
	mi.add_to_group("navigx_eaux")
	mi.set_meta("navigx_eau", {"sorte": "lac", "centre": centre, "rayon": rayon * 1.22})
	parent.add_child(mi)
	mi.global_position = centre
	return mi
