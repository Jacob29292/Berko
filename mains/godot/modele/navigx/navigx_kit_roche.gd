# Kit Navigx — rochers et pans de falaise construits en code (strates, fissures, mousse).
# Les rochers et les falaises faits en code (semaine 2) : formes grosses et lisibles, en strates, avec des fissures,
# des arêtes éclaircies, de la mousse sur les dessus et un pied plus sombre (shader peint, couleurs par sommet).
# Le maillage est construit à 1 m de haut, posé sur y = 0 ; main.gd → poser() le met à la taille voulue.
# Sortes : "falaise" (pan haut et plat, strates marquées), "rocher_1/2/3" (blocs plus ronds), "galet".
class_name KitRoche
extends RefCounted

static var _cache := {}
const N := 18                    # subdivisions par face du cube


static func _forme(sorte: String) -> Dictionary:
	match sorte:
		"falaise": return {"taille": Vector3(1.2, 1.0, 0.62), "strates": 0.12, "creux": 0.16, "bosses": 0.1, "fissures": 0.09, "carre": 0.75}
		"rocher_1": return {"taille": Vector3(1.45, 1.0, 1.2), "strates": 0.2, "creux": 0.12, "bosses": 0.12, "fissures": 0.06, "carre": 0.6}
		"rocher_2": return {"taille": Vector3(1.2, 1.0, 1.05), "strates": 0.17, "creux": 0.12, "bosses": 0.13, "fissures": 0.06, "carre": 0.62}
		"rocher_3": return {"taille": Vector3(1.7, 1.0, 1.15), "strates": 0.15, "creux": 0.13, "bosses": 0.11, "fissures": 0.07, "carre": 0.68}
		_: return {"taille": Vector3(1.4, 1.0, 1.2), "strates": 0.3, "creux": 0.0, "bosses": 0.25, "fissures": 0.0, "carre": 0.2}


## Un rocher (nœud avec son maillage) ; la collision est ajoutée par poser().
static func rocher(sorte: String, graine: int) -> Node3D:
	var cle := "%s_%d" % [sorte, graine % 6]
	if not _cache.has(cle):
		_cache[cle] = _maillage(sorte, graine % 6)
	var n := Node3D.new(); n.name = "Rocher"
	var mi := MeshInstance3D.new()
	mi.mesh = _cache[cle]
	mi.material_override = KitBois.mat_peint(Color.WHITE, 0.0, 1.0)
	mi.set_meta("navigx_garder", true)
	n.add_child(mi)
	n.set_meta("kit_roche", true)
	# Sa collision à sa vraie forme (enveloppe convexe, gardée en cache avec le maillage) : un rocher se touche.
	var cle_c := cle + "_col"
	if not _cache.has(cle_c):
		_cache[cle_c] = (_cache[cle] as ArrayMesh).create_convex_shape(true, true)
	var sb := StaticBody3D.new(); var f := CollisionShape3D.new(); f.shape = _cache[cle_c]
	sb.add_child(f); n.add_child(sb)
	return n


static func _maillage(sorte: String, graine: int) -> ArrayMesh:
	var f := _forme(sorte)
	var taille: Vector3 = f["taille"]
	var bruit := FastNoiseLite.new(); bruit.seed = 1000 + graine * 17 + sorte.length() * 101; bruit.frequency = 1.0
	bruit.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var r := RandomNumberGenerator.new(); r.seed = graine * 31 + 7
	# Teinte du rocher : gris chaud ocre, lisible au clair de lune (bible §5-6).
	var base := Color(0.7, 0.57, 0.42).lerp(Color(0.64, 0.58, 0.5), r.randf() * 0.5).darkened(r.randf_range(-0.04, 0.08))
	var hs: float = f["strates"]
	var decal := r.randf() * 10.0
	# Un point de la surface : cube arrondi + bosses + strates (corniches) + fissures verticales ; pied aplati.
	var surface := func(d: Vector3) -> Array:
		var cube := d / maxf(absf(d.x), maxf(absf(d.y), absf(d.z)))
		var p := d.normalized().lerp(cube * 0.8, float(f["carre"]))
		p *= 1.0 + float(f["bosses"]) * bruit.get_noise_3dv(d * 0.9 + Vector3(decal, 0, 0))
		var y := p.y * 0.5 + 0.5
		# Strates en dalles empilées : chaque couche a son propre retrait (corniches décalées), bord net en bas.
		var yy := (y + 0.025 * bruit.get_noise_3dv(d * 2.0)) / hs
		var couche: float = floorf(yy)
		var s := fposmod(yy, 1.0)
		var h_couche := fposmod(sin(couche * 12.9898 + decal) * 43758.5453, 1.0)
		var retrait := h_couche * float(f["creux"]) + (1.0 - smoothstep(0.0, 0.12, s)) * float(f["creux"]) * 0.45
		var ang := atan2(d.x, d.z)
		var fis := absf(bruit.get_noise_2d(ang * 2.2 + decal, y * 0.6))
		var fissure := (1.0 - smoothstep(0.0, 0.07, fis)) * float(f["fissures"])
		var h := Vector2(p.x, p.z) * (1.0 - retrait - fissure)
		# Le dessus un peu aplati (plateau pour la mousse), le pied à plat.
		if y > 0.82:
			y = lerpf(y, 0.86 + (y - 0.82) * 0.4, 0.7)
		y = maxf(y, 0.0)
		var arete := clampf((1.0 - smoothstep(0.0, 0.12, s)) * 1.2 + maxf(0.0, bruit.get_noise_3dv(d * 2.0 + Vector3(0, 7, 0))) * 0.6, 0.0, 1.0)
		var bande := 1.0 + (fposmod(couche * 0.618 + decal, 1.0) - 0.5) * 0.24
		return [Vector3(h.x * taille.x * 0.5, y * taille.y, h.y * taille.z * 0.5), arete, bande, y, fissure]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)      # facettes nettes (style peint, pas de pâte lisse)
	var axes := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for ax in axes:
		var nrm: Vector3 = ax[0]; var u: Vector3 = ax[1]; var v: Vector3 = ax[2]
		var grille := []
		for i in N + 1:
			var ligne := []
			for j in N + 1:
				var d := nrm + u * (2.0 * i / N - 1.0) + v * (2.0 * j / N - 1.0)
				ligne.append(surface.call(d))
			grille.append(ligne)
		for i in N:
			for j in N:
				var q := [grille[i][j], grille[i + 1][j], grille[i + 1][j + 1], grille[i][j + 1]]
				for tri in [[0, 1, 2], [0, 2, 3]]:
					var a: Vector3 = q[tri[0]][0]; var b: Vector3 = q[tri[1]][0]; var c: Vector3 = q[tri[2]][0]
					var centre := (a + b + c) / 3.0 - Vector3(0, taille.y * 0.5, 0)
					var ordre: Array = tri if (b - a).cross(c - a).dot(centre) < 0.0 else [tri[0], tri[2], tri[1]]
					for k in ordre:
						var e: Array = q[k]
						var y: float = e[3]
						var ombre := 0.68 + 0.32 * smoothstep(0.0, 0.45, y)          # pied plus sombre (terre, humidité)
						var fond := 1.0 - float(e[4]) * 5.0                             # fond des fissures plus sombre
						var col := base * float(e[2]) * ombre * clampf(fond, 0.55, 1.0)
						st.set_color(Color(col.r, col.g, col.b, float(e[1])))
						st.add_vertex(e[0])
	st.generate_normals()
	return st.commit()
