# Le ruban de falaise d'Enez Hir : un profil sculpté (bancs en retrait, contreforts, surplombs) suit la côte ; en haut, une lèvre
# d'herbe déborde du rocher et se fond dans le plateau. Blocs tombés au pied. Peint par terrain_peint.gdshader.
class_name IleFalaise
extends RefCounted


static func poser(ile: Node3D) -> void:
	var t0 := Time.get_ticks_msec()
	var relief := FastNoiseLite.new(); relief.seed = 9; relief.frequency = 0.045
	var grain := FastNoiseLite.new(); grain.seed = 12; grain.frequency = 0.22
	# la côte, rééchantillonnée tous les 1,5 m, un peu lissée
	var P := PackedVector2Array()
	var C: Array = ile.COTE
	for i in C.size():
		var a: Vector2 = C[i]; var b: Vector2 = C[(i + 1) % C.size()]
		var n := maxi(1, int(a.distance_to(b) / 1.5))
		for k in n: P.append(a.lerp(b, float(k) / n))
	for passe in 2:
		var Q := P.duplicate()
		for i in P.size(): Q[i] = (P[(i - 1 + P.size()) % P.size()] + P[i] * 2.0 + P[(i + 1) % P.size()]) / 4.0
		P = Q
	var N := PackedVector2Array(); N.resize(P.size())
	for i in P.size():      # vers la terre, moyennée sur 6 m : les rangées ne se croisent pas dans les angles
		var s := Vector2.ZERO
		for k in range(-2, 3):
			var t := P[(i + k + 1 + P.size()) % P.size()] - P[(i + k - 1 + P.size()) % P.size()]
			s += Vector2(-t.y, t.x).normalized()
		s = s.normalized()
		if not ile._dedans(P[i] + s * 2.0): s = -s
		N[i] = s
	var LONG := 64      # tronçons : hors champ, pas dessinés
	var rangs := 13
	var tri_tot := 0
	var deb := 0
	while deb < P.size():
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
		var pts := []; var cols := []; var ok := []
		for c in range(deb, mini(deb + LONG, P.size()) + 1):
			var i := c % P.size()
			var p := P[i]; var n := N[i]
			var hf: float = ile.haut_falaise(p.x, p.y)
			var fondu := smoothstep(1.4, 3.2, hf)
			ok.append(hf > 1.4)
			var arr := (p + n * 8.0)
			var haut: float = ile.hauteur(arr.x, arr.y)
			var col := []; var ccol := []
			for j in rangs:
				var t := float(j) / (rangs - 1)
				var y := lerpf(-2.6, haut - 0.35, t)
				var contrefort := relief.get_noise_2d(p.x + p.y * 0.4, p.y - p.x * 0.4) * 2.6 * (1.0 - t * 0.55)
				var banc := roundf((y + relief.get_noise_2d(p.x * 0.6, p.y * 0.6) * 6.0) / 1.7)      # marches de 1,7 m, inégales
				var marche := (fposmod(sin(banc * 12.9898) * 43758.5, 1.0) - 0.5) * 1.1
				var d := lerpf(-1.4, 2.6, pow(t, 1.4)) - contrefort + marche + grain.get_noise_3d(p.x, y, p.y) * 0.7
				d = lerpf(0.5, clampf(d, -4.0, 4.2), fondu)
				col.append(Vector3(p.x + n.x * d, y, p.y + n.y * d)); ccol.append(Color(0, 0, 0))
			var dernier: Vector3 = col[rangs - 1]
			var dl := Vector2(dernier.x - p.x, dernier.z - p.y).dot(n)
			var deborde := 0.35 + 0.3 * grain.get_noise_2d(p.x * 2.0, p.y * 2.0)
			# la lèvre : déborde, s'arrondit, rejoint le plateau
			for l in [[dl - deborde, haut - 0.55 + grain.get_noise_2d(p.x * 3.0, p.y) * 0.25], [dl - deborde - 0.08, haut - 0.22], [dl - deborde + 0.35, haut + 0.05]]:
				col.append(Vector3(p.x + n.x * l[0], l[1], p.y + n.y * l[0])); ccol.append(Color(0, 0, 1))
			for dd in [maxf(dl + 1.0, 4.6), 6.3, 7.6, 9.0]:
				var q: Vector2 = p + n * dd
				var ys: float = ile.hauteur(q.x, q.y)
				var f := smoothstep(4.0, 8.0, dd)
				col.append(Vector3(q.x, lerpf(haut + 0.06, ys + 0.05, f) if dd < 8.5 else ys - 0.2, q.y)); ccol.append(Color(0, 0, 1))
			pts.append(col); cols.append(ccol)
		var nt := 0
		for c in pts.size() - 1:
			if not ok[c] or not ok[c + 1]: continue
			for j in (pts[c] as Array).size() - 1:
				for q in [[c, j], [c + 1, j + 1], [c + 1, j], [c, j], [c, j + 1], [c + 1, j + 1]]:
					st.set_color(cols[q[0]][q[1]]); st.add_vertex(pts[q[0]][q[1]])
				nt += 2
		if nt > 0:
			st.index(); st.generate_normals()
			var m := st.commit()
			# sens des faces : la première doit regarder la mer
			var f0 := m.surface_get_arrays(0)
			var mi := MeshInstance3D.new(); mi.name = "Falaise_%d" % deb; mi.mesh = m; mi.material_override = ile.mat_sol
			mi.set_meta("navigx_garder", true); ile.add_child(mi)
			var i0: PackedInt32Array = f0[Mesh.ARRAY_INDEX]; var nn: PackedVector3Array = f0[Mesh.ARRAY_NORMAL]; var vv: PackedVector3Array = f0[Mesh.ARRAY_VERTEX]
			var vers := 0.0
			for k in range(0, i0.size(), 97):
				var v := vv[i0[k]]; var dd2 := Vector2(v.x, v.z)
				if nn[i0[k]].y < 0.4:
					vers += 1.0 if not ile._dedans(dd2 + Vector2(nn[i0[k]].x, nn[i0[k]].z) * 5.0) else -1.0
			if vers < 0.0: push_warning("falaise à l'envers %d" % deb); print("ECHEC FALAISE à l'envers ", deb)
			var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = m.create_trimesh_shape(); sb.add_child(cs); ile.add_child(sb)
			tri_tot += nt
		deb += LONG
	print("FALAISE ", tri_tot, " triangles, ", Time.get_ticks_msec() - t0, " ms")
