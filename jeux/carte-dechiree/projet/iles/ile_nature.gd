# La nature d'Enez Hir : herbes, ajoncs, rochers qui sortent du sol, murets de pierre sèche le long des chemins. Tout est en
# MultiMesh par carrés de 48 m (affichés jusqu'à une distance), formes basses polygones, couleurs aux sommets.
class_name IleNature
extends Node3D

const CARRE := 32.0
var ile: Node3D
var rng := RandomNumberGenerator.new()
var bruit := FastNoiseLite.new()
var comptes := {}


static func poser(sur: Node3D) -> IleNature:
	var n := IleNature.new(); n.name = "Nature"; n.ile = sur; sur.add_child(n); n._semer()
	return n


func _mat(code: String) -> ShaderMaterial:
	var sh := Shader.new(); sh.code = code
	var m := ShaderMaterial.new(); m.shader = sh
	return m


func _maillage(v: PackedVector3Array, c: PackedColorArray, nrm := PackedVector3Array()) -> ArrayMesh:
	if nrm.is_empty():      # facettes
		for k in range(0, v.size(), 3):
			var n := (v[k + 2] - v[k]).cross(v[k + 1] - v[k]).normalized()
			nrm.append_array([n, n, n])
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nrm; a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Volume doux (bloc aux arêtes rondes, boule de feuillage) : superellipsoïde bosselé, normales lissées. COLOR.r = hauteur
## relative (creux sombre au pied), le reste est peint par le shader.
func _doux(v: PackedVector3Array, c: PackedColorArray, n: PackedVector3Array, centre: Vector3, r: Vector3, carre: float, bosses: float, n_lat: int, n_lon: int, gonfle := Vector3.INF) -> void:
	var fn := FastNoiseLite.new(); fn.seed = rng.randi(); fn.frequency = 0.75
	var P := []
	for i in n_lat + 1:
		var l := []
		for j in n_lon + 1:
			var th := PI * i / n_lat; var ph := TAU * (j % n_lon) / n_lon
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var e := Vector3(signf(d.x) * pow(absf(d.x), carre), signf(d.y) * pow(absf(d.y), carre), signf(d.z) * pow(absf(d.z), carre))
			l.append(centre + e * r * (1.0 + bosses * fn.get_noise_3dv(d)))
		P.append(l)
	var Nn := []
	for i in n_lat + 1:
		var l := []
		for j in n_lon + 1:
			var a: Vector3 = P[i][(j + 1) % n_lon] - P[i][(j - 1 + n_lon) % n_lon]
			var b: Vector3 = P[mini(i + 1, n_lat)][j] - P[maxi(i - 1, 0)][j]
			var nn := b.cross(a)
			if nn.length() < 1e-6: nn = P[i][j] - centre
			nn = nn.normalized()
			if nn.dot(P[i][j] - centre) < 0.0: nn = -nn
			if gonfle != Vector3.INF: nn = (nn * 0.45 + (P[i][j] - gonfle).normalized()).normalized()
			l.append(nn)
		Nn.append(l)
	for i in n_lat:
		for j in n_lon:
			for t in [[[i, j], [i + 1, j + 1], [i, j + 1]], [[i, j], [i + 1, j], [i + 1, j + 1]]]:
				var A: Vector3 = P[t[0][0]][t[0][1]]; var B: Vector3 = P[t[1][0]][t[1][1]]; var K: Vector3 = P[t[2][0]][t[2][1]]
				if (B - A).cross(K - A).length() < 1e-6: continue
				for q in t:
					var p: Vector3 = P[q[0]][q[1]]
					v.append(p); n.append(Nn[q[0]][q[1]]); c.append(Color(clampf(p.y, 0.0, 1.0), 0, 0))


const BRUIT_SH := "
varying vec3 pm; varying vec3 nm; varying vec3 ol;
float h1(vec3 p) { p = fract(p * vec3(0.1031, 0.1103, 0.0973)); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y) * p.z); }
float b3(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
 return mix(mix(mix(h1(i), h1(i + vec3(1,0,0)), f.x), mix(h1(i + vec3(0,1,0)), h1(i + vec3(1,1,0)), f.x), f.y), mix(mix(h1(i + vec3(0,0,1)), h1(i + vec3(1,0,1)), f.x), mix(h1(i + vec3(0,1,1)), h1(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; nm = normalize(mat3(MODEL_MATRIX) * NORMAL); ol = VERTEX; }
"
const ROCHE_SH := "shader_type spatial; render_mode specular_disabled;" + BRUIT_SH + "
vec3 facette(vec3 p, out float bord) {
 vec3 i = floor(p); float m1 = 9.0, m2 = 9.0; vec3 id = vec3(0.0);
 for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
  vec3 o = i + vec3(float(x), float(y), float(z)); vec3 q = o + vec3(h1(o), h1(o + 13.0), h1(o + 29.0));
  float e = distance(p, q); if (e < m1) { m2 = m1; m1 = e; id = o; } else if (e < m2) m2 = e; }
 bord = m2 - m1; return id; }
void fragment() {
 vec3 q = pm + 0.35 * (vec3(b3(pm * 1.3), b3(pm * 1.3 + 9.0), b3(pm * 1.3 + 17.0)) - 0.5);
 float bd; vec3 id = facette(q * vec3(1.25, 1.9, 1.25), bd);      // pans taillés
 float bd2; vec3 id2 = facette(q * vec3(3.4, 4.6, 3.4) + 7.0, bd2);      // éclats
 float t = h1(id + 3.0);
 vec3 c = mix(vec3(0.26, 0.235, 0.245), vec3(0.46, 0.40, 0.33), smoothstep(0.1, 0.9, t * 0.75 + b3(q * 0.9) * 0.35));
 c = mix(c, vec3(0.60, 0.53, 0.42), step(0.80, t) * 0.6);
 c *= 0.90 + 0.20 * h1(id2);
 vec3 bosse = normalize(vec3(h1(id), h1(id + 5.0), h1(id + 9.0)) - 0.5);
 float pan = dot(normalize(nm + bosse * 0.75), normalize(vec3(0.35, 0.85, 0.3)));      // chaque pan prend le jour à sa façon
 c *= 0.60 + 0.62 * smoothstep(-0.35, 0.95, pan);
 c *= 1.0 - 0.55 * (1.0 - smoothstep(0.015, 0.07, bd)) * smoothstep(0.35, 0.6, b3(q * 2.0 + 4.0));      // fissures, interrompues
 c *= 1.0 + 0.34 * smoothstep(0.06, 0.10, bd) * (1.0 - smoothstep(0.10, 0.19, bd)) * smoothstep(0.1, 0.7, nm.y);      // arête usée, claire
 c *= 1.0 - 0.14 * (1.0 - smoothstep(0.02, 0.07, bd2));
 float mo = smoothstep(0.62, 0.70, nm.y * 0.55 + b3(pm * 2.2) * 0.55);
 c = mix(c, mix(vec3(0.10, 0.19, 0.05), vec3(0.24, 0.36, 0.09), smoothstep(0.35, 0.6, b3(pm * 5.0))), mo * 0.85 * MOUSSE);
 float li = smoothstep(0.70, 0.73, b3(pm * 6.5 + 31.0)); c = mix(c, vec3(0.60, 0.50, 0.22), li * 0.35); c = mix(c, vec3(0.62, 0.62, 0.55), smoothstep(0.72, 0.75, b3(pm * 8.0 + 77.0)) * 0.35);
 c *= mix(vec3(0.46, 0.42, 0.52), vec3(1.0), smoothstep(0.0, 0.5, COLOR.r));
 NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nm + bosse * 0.34 * smoothstep(0.0, 0.1, bd)), 0.0)).xyz);
 ALBEDO = c; ROUGHNESS = 1.0; }"
const AJONC_SH := "shader_type spatial; render_mode specular_disabled;" + BRUIT_SH + "
void fragment() {
 float tf = b3(pm * 8.5); float t = b3(pm * 2.2) * 0.4 + tf * 0.6;
 vec3 c = mix(vec3(0.045, 0.1, 0.04), vec3(0.14, 0.24, 0.07), smoothstep(0.35, 0.65, t) * 0.6 + 0.4 * smoothstep(-0.2, 0.9, nm.y));
 c *= 0.55 + 0.75 * smoothstep(0.30, 0.62, tf);      // chaque touffe : dessus clair, creux sombre
 float ep = b3(pm * vec3(34.0, 12.0, 34.0)); c = mix(c, c * 1.75, smoothstep(0.58, 0.64, ep)); c = mix(c, c * 0.55, smoothstep(0.40, 0.34, ep));      // épines
 NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nm + 0.9 * (vec3(b3(pm * 8.5 + vec3(0.5, 0.0, 0.0)), b3(pm * 8.5 + vec3(0.0, 0.5, 0.0)), b3(pm * 8.5 + vec3(0.0, 0.0, 0.5))) - tf)), 0.0)).xyz);
 float massif = smoothstep(0.42, 0.62, b3(pm * 1.6 + 5.0) + 0.16 * nm.y);
 float fleur = smoothstep(0.55, 0.62, b3(pm * 11.0 + 3.0)) * massif * smoothstep(-0.25, 0.35, nm.y);
 c = mix(c, mix(vec3(0.6, 0.36, 0.03), vec3(0.88, 0.66, 0.09), smoothstep(0.4, 0.7, b3(pm * 19.0))), fleur);
 c *= 0.5 + 0.5 * smoothstep(0.0, 0.5, COLOR.r);
 ALBEDO = c; ROUGHNESS = 1.0; }"


func _touffe(lames: int, simple := false) -> ArrayMesh:
	var v := PackedVector3Array(); var c := PackedColorArray(); var n := PackedVector3Array()
	for k in lames:
		var a := TAU * k / float(lames) + rng.randf_range(-0.3, 0.3); var d := Vector3(cos(a), 0, sin(a)); var t := Vector3(-d.z, 0, d.x) * rng.randf_range(0.032, 0.06)
		var b := d * rng.randf_range(0.02, 0.3); var h := rng.randf_range(0.3, 0.62)
		var m := b + d * 0.06 + Vector3(0, h * 0.6, 0); var s := b + d * rng.randf_range(0.12, 0.24) + Vector3(0, h, 0)
		if simple: t *= 2.2
		for tri in ([[b - t, b + t, s]] if simple else [[b - t, b + t, m + t * 0.7], [b - t, m + t * 0.7, m - t * 0.7], [m - t * 0.7, m + t * 0.7, s]]):
			for q: Vector3 in tri:
				v.append(q); n.append(Vector3.UP); c.append(Color(0, 0, float(k % 3 == 0)))
	return _maillage(v, c, n)


func _semer() -> void:
	rng.seed = 41; bruit.seed = 5; bruit.frequency = 0.02
	var t0 := Time.get_ticks_msec()
	var herbe_mat := _mat("shader_type spatial; render_mode cull_disabled, specular_disabled;
#include \"res://iles/herbe_couleur.gdshaderinc\"
varying vec3 teinte; varying float ht;
void vertex() { vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz; float f = VERTEX.y * VERTEX.y;
 vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
 float raf = smoothstep(0.35, 0.75, br(o.xz * 0.09 - vec2(TIME * 0.55, TIME * 0.2)));      // rafales qui défilent
 float bal = sin(TIME * 2.1 + o.x * 0.7 + o.z * 0.5) * 0.14 + raf * 0.6;
 vec3 vent = inverse(mat3(MODEL_MATRIX)) * vec3(bal, -bal * bal * 0.35, bal * 0.35);
 VERTEX += vent * f;
 ht = clamp(VERTEX.y / 0.55, 0.0, 1.0);
 teinte = herbe_couleur(o.xz, o.y) * (0.85 + 0.35 * fract(sin(dot(o.xz, vec2(12.9, 78.2))) * 437.5));
 teinte *= 1.0 + raf * 0.25; }
void fragment() { vec3 c = mix(teinte * 0.62, teinte * vec3(1.55, 1.38, 1.1), smoothstep(0.0, 1.0, ht)); c = mix(c, c * vec3(1.2, 1.06, 0.7), smoothstep(0.75, 1.0, ht) * COLOR.b);
 ALBEDO = c; ROUGHNESS = 1.0; NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }")
	var roche_mat := _mat(ROCHE_SH.replace("MOUSSE", "1.0")); var ajonc_mat := _mat(AJONC_SH); var pierre_mat := _mat(ROCHE_SH.replace("MOUSSE", "0.35"))
	# formes : [près, loin]
	var touffes := []; var ajoncs := []; var rochers := []; var pierres := []
	for k in 3: touffes.append([_touffe(11), _touffe(6, true)])
	for k in 3:
		var l2 := []
		var boules := []
		for b in 7:
			var r := rng.randf_range(0.3, 0.46)
			var a := TAU * b / 6.0
			boules.append([Vector3(cos(a) * 0.5, r * 0.6 + rng.randf_range(0, 0.12), sin(a) * 0.5) if b < 6 else Vector3(0, 0.55, 0), r])
		for niveau in 2:
			var v := PackedVector3Array(); var c := PackedColorArray(); var n := PackedVector3Array()
			if niveau == 0:
				for b in boules: _doux(v, c, n, b[0], Vector3.ONE * b[1] * 1.12, 1.0, 0.45, 6, 9, Vector3(0, 0.15, 0))
			else: _doux(v, c, n, Vector3(0, 0.38, 0), Vector3(0.88, 0.55, 0.88), 1.0, 0.4, 5, 8)
			l2.append(_maillage(v, c, n))
		ajoncs.append(l2)
	for k in 4:
		var l2 := []; var g := rng.randi(); var ht := rng.randf_range(0.6, 0.9)
		for niveau in 2:
			rng.seed = g
			var v := PackedVector3Array(); var c := PackedColorArray(); var n := PackedVector3Array()
			var la := 10 if niveau == 0 else 5; var lo := 16 if niveau == 0 else 8
			_doux(v, c, n, Vector3(0, 0.25, 0), Vector3(1.0, ht, 0.8), 0.5, 0.34, la, lo)
			if k % 2 == 0: _doux(v, c, n, Vector3(0.95, 0.1, 0.45), Vector3(0.5, 0.42, 0.45), 0.62, 0.4, la, lo)
			l2.append(_maillage(v, c, n))
		rochers.append(l2)
	for k in 4:
		var l2 := []; var g := rng.randi()
		for niveau in 2:
			rng.seed = g
			var v := PackedVector3Array(); var c := PackedColorArray(); var n := PackedVector3Array()
			_doux(v, c, n, Vector3.ZERO, Vector3.ONE * 0.52, 0.45, 0.18, 6 if niveau == 0 else 3, 10 if niveau == 0 else 4)
			for q in c.size(): c[q] = Color(0.45, 0, 0)
			l2.append(_maillage(v, c, n))
		pierres.append(l2)
	rng.seed = 41
	# semis
	var lots := {}
	var ajouter := func(sorte: String, i: int, t: Transform3D) -> void:
		var cle := "%s|%d|%d|%d" % [sorte, i, int(floor(t.origin.x / CARRE)), int(floor(t.origin.z / CARRE))]
		if not lots.has(cle): lots[cle] = []
		lots[cle].append(t)
	var libre := func(p: Vector2, marge: float) -> bool:
		for a in ile.ASSISES:
			var d: Vector2 = (p - a[0]).abs() - (a[1] as Vector2)
			if maxf(d.x, d.y) < marge: return false
		return ile._dist_chemin(p.x, p.y) > 2.1 + marge
	var mur := func(p: Vector2) -> float:
		var q := 99.0
		for a in ile.ASSISES:
			if a[0] == ile.PLACE: continue
			var d: Vector2 = (p - a[0]).abs() - (a[1] as Vector2)
			q = minf(q, maxf(d.x, d.y))
		return q
	var sur_place := func(p: Vector2) -> bool:
		var d: Vector2 = (p - ile.PLACE).abs() - Vector2(11.6, 10.6)
		return maxf(d.x, d.y) < 0.0
	for k in 300000:
		var p := Vector2(rng.randf_range(-320, 360), rng.randf_range(-215, 200))
		var dc: float = ile._dist_chemin(p.x, p.y)
		# plus dense au bord des chemins, des murets et des murs ; plus rare au milieu
		var pres := 1.0 - smoothstep(2.2, 8.0, dc)
		for a in ile.ASSISES:
			var dm: Vector2 = (p - a[0]).abs() - (a[1] as Vector2)
			pres = maxf(pres, 1.0 - smoothstep(0.0, 5.0, absf(maxf(dm.x, dm.y))))
		if bruit.get_noise_2d(p.x, p.y) + pres * 0.9 < rng.randf_range(-0.3, 0.6): continue
		var y: float = ile.sol_vite(p.x, p.y)
		if y < 4.6 or ile.pente_vite(p.x, p.y) > 0.75 or dc < 1.75 or not libre.call(p, -0.6): continue
		var e := rng.randf_range(0.7, 1.5)
		var forme := rng.randi() % 3
		var base := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(e, e * rng.randf_range(0.8, 1.2), e))
		var m := mur.call(p) as float
		if sur_place.call(p): continue
		ajouter.call("herbe", forme, Transform3D(base.scaled(Vector3.ONE * lerpf(0.5, 1.0, smoothstep(1.0, 4.0, m))), Vector3(p.x, y - 0.03, p.y)))
	# l'herbe du village, plus serrée (hasard à part : rochers et ajoncs ne bougent pas)
	var r2 := RandomNumberGenerator.new(); r2.seed = 77
	for k in 150000:
		var p := Vector2(r2.randf_range(-50, 100), r2.randf_range(30, 150))
		var m := mur.call(p) as float
		var dc: float = ile._dist_chemin(p.x, p.y)
		if m < 3.0 or dc < 1.9 or sur_place.call(p) or bruit.get_noise_2d(p.x, p.y) + 0.35 < r2.randf_range(-0.3, 0.6): continue
		var y: float = ile.sol_vite(p.x, p.y)
		if y < 4.6 or ile.pente_vite(p.x, p.y) > 0.75: continue
		var e := r2.randf_range(0.6, 1.2) * lerpf(0.55, 1.0, smoothstep(3.0, 7.0, m)) * lerpf(0.6, 1.0, smoothstep(1.9, 4.0, dc))
		ajouter.call("herbe", r2.randi() % 3, Transform3D(Basis(Vector3.UP, r2.randf() * TAU).scaled(Vector3(e, e * r2.randf_range(0.8, 1.2), e)), Vector3(p.x, y - 0.03, p.y)))
	# reste de l'île : herbe en nappes, là où le bruit en voulait déjà
	for k in 260000:
		var p := Vector2(r2.randf_range(-320, 360), r2.randf_range(-215, 200))
		if p.x > -50 and p.x < 100 and p.y > 30 and p.y < 150: continue
		if bruit.get_noise_2d(p.x, p.y) + 0.15 < r2.randf_range(-0.3, 0.6): continue
		var y: float = ile.sol_vite(p.x, p.y)
		if y < 4.6 or ile.pente_vite(p.x, p.y) > 0.75 or ile._dist_chemin(p.x, p.y) < 1.9 or not libre.call(p, 0.4): continue
		var e := r2.randf_range(0.6, 1.25)
		ajouter.call("herbe", r2.randi() % 3, Transform3D(Basis(Vector3.UP, r2.randf() * TAU).scaled(Vector3(e, e * r2.randf_range(0.8, 1.2), e)), Vector3(p.x, y - 0.03, p.y)))
	for k in 5200:
		var p := Vector2(rng.randf_range(-320, 360), rng.randf_range(-215, 200))
		if bruit.get_noise_2d(p.x * 1.4 + 300, p.y * 1.4) < 0.18: continue
		var y: float = ile.sol_vite(p.x, p.y)
		if y < 3.5 or ile.pente_vite(p.x, p.y) > 0.8 or not libre.call(p, 1.6): continue
		var e := rng.randf_range(0.7, 1.7)
		ajouter.call("ajonc", rng.randi() % 3, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(e, e * 0.9, e)), Vector3(p.x, y - 0.1, p.y)))
	for k in 1500:
		var p := Vector2(rng.randf_range(-320, 360), rng.randf_range(-215, 200))
		var y: float = ile.sol_vite(p.x, p.y)
		var pente: float = ile.pente_vite(p.x, p.y)
		if y < 1.0 or rng.randf() > (0.12 + pente * 0.9 + (0.25 if y > 24 else 0.0)) or not libre.call(p, 2.2): continue
		var e := rng.randf_range(0.5, 2.2) * (1.6 if pente > 0.5 else 1.0)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
		ajouter.call("rocher", rng.randi() % 4, Transform3D(b.scaled(Vector3.ONE * e), Vector3(p.x, y - 0.25 * e, p.y)))
		if e > 1.0: _corps_boite(Vector3(p.x, y + 0.2 * e, p.y), Vector3(1.3, 0.9, 1.1) * e, b)
	# murets : pierre sèche, d'un côté du chemin, par tronçons, avec des brèches
	for ch in ile.CHEMINS:
		for i in ch.size() - 1:
			var a: Vector2 = ch[i]; var b: Vector2 = ch[i + 1]; var L := a.distance_to(b); var u := (b - a) / L
			var cote := 1.0 if rng.randf() < 0.5 else -1.0
			var n := Vector2(-u.y, u.x) * cote * 3.1
			var s := 4.0
			while s < L - 4.0:
				var fin := minf(s + rng.randf_range(9, 22), L - 4.0)
				while s < fin:
					var p := a + u * (s + 1.0) + n
					var y: float = ile.sol_vite(p.x, p.y)
					if y > 3.0 and ile._dist_chemin(p.x, p.y) > 2.6 and libre.call(p, 0.4) and ile.pente_vite(p.x, p.y) < 0.6:
						for rang in 4:
							var x := 0.0
							while x < 2.0:
								var l := rng.randf_range(0.28, 0.6)
								if rang < 3 or rng.randf() < 0.7:
									var q := a + u * (s + x + l / 2) + n
									var yy: float = ile.sol_vite(q.x, q.y)
									var bs := Basis(Vector3.UP, -u.angle() + rng.randf_range(-0.08, 0.08)) * Basis.from_scale(Vector3(l * 1.06, 0.3, 0.55 - rang * 0.05 + rng.randf_range(-0.04, 0.04)))
									ajouter.call("pierre", rng.randi() % 4, Transform3D(bs, Vector3(q.x, yy + 0.06 + rang * 0.26 + rng.randf_range(-0.02, 0.02), q.y)))
								x += l
						_corps_boite(Vector3(p.x, y + 0.5, p.y), Vector3(2.0, 1.1, 0.55), Basis(Vector3.UP, -u.angle()))
					s += 2.0
				s += rng.randf_range(6, 26)
	for k in 1400:
		var i: int = rng.randi() % int(ile.COTE.size())
		var a: Vector2 = ile.COTE[i]; var b: Vector2 = ile.COTE[(i + 1) % ile.COTE.size()]
		var m := a.lerp(b, rng.randf())
		if ile.haut_falaise(m.x, m.y) < 4.0 or bruit.get_noise_2d(m.x * 2.0, m.y * 2.0) < 0.05: continue
		var u := (b - a).normalized(); var n := Vector2(-u.y, u.x)
		if ile._dedans(m + n * 3.0): n = -n
		var d := rng.randf_range(0.5, 6.0)
		var p := m + n * d
		var e := rng.randf_range(0.5, 2.4) * (1.1 - d * 0.08)
		ajouter.call("rocher", rng.randi() % 4, Transform3D((Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))).scaled(Vector3.ONE * e), Vector3(p.x, -0.75 + 0.1 * e, p.y)))
	var portees := {"herbe": [30.0, 120.0], "ajonc": [70.0, 0.0], "rocher": [90.0, 0.0], "pierre": [60.0, 330.0]}
	var formes := {"herbe": touffes, "ajonc": ajoncs, "rocher": rochers, "pierre": pierres}
	for cle: String in lots:
		var m := cle.split("|")
		var sorte := m[0]; var T: Array = lots[cle]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = formes[sorte][int(m[1])][0]
		mm.instance_count = T.size()
		var o := Vector3((int(m[2]) + 0.5) * CARRE, 0, (int(m[3]) + 0.5) * CARRE)
		for k in T.size():
			mm.set_instance_transform(k, Transform3D(T[k].basis, T[k].origin - o))
		for niveau in 2:
			var mi := MultiMeshInstance3D.new(); mi.position = o
			if niveau == 0: mi.multimesh = mm
			else:
				var m2 := MultiMesh.new(); m2.transform_format = MultiMesh.TRANSFORM_3D
				m2.mesh = formes[sorte][int(m[1])][1]; m2.instance_count = T.size()
				for k in T.size(): m2.set_instance_transform(k, Transform3D(T[k].basis, T[k].origin - o))
				mi.multimesh = m2
				mi.visibility_range_begin = portees[sorte][0]
			mi.visibility_range_end = portees[sorte][niveau]
			mi.material_override = {"herbe": herbe_mat, "ajonc": ajonc_mat, "rocher": roche_mat, "pierre": pierre_mat}[sorte]
			mi.set_meta("navigx_garder", true)
			if sorte == "herbe" or (niveau == 1 and sorte != "rocher"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		comptes[sorte] = int(comptes.get(sorte, 0)) + T.size()
	print("NATURE ", comptes, " en ", Time.get_ticks_msec() - t0, " ms, ", lots.size(), " lots")


func _corps_boite(c: Vector3, t: Vector3, b: Basis) -> void:
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var f := BoxShape3D.new(); f.size = t; cs.shape = f
	sb.add_child(cs); add_child(sb); sb.transform = Transform3D(b.orthonormalized(), c)
