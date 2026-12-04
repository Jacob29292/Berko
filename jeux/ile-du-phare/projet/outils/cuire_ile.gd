extends SceneTree
# Cuisson du relief de l'île à partir du plan de level design (outil de développement).
#   godot --headless --path . -s res://outils/cuire_ile.gd
# Lit res://plan/plan-ile.json et écrit :
#   res://plan/ile.bin       : hauteurs (float) + masques (sable, sentier, humide, falaise) sur une grille régulière
#   res://plan/plan-ile.png  : la vue de dessus du plan (lisible par un humain)
# Le jeu (main.gd) ne fait que LIRE ile.bin : retoucher le plan, recuire, relancer.

var plan: Dictionary
var cote: PackedVector2Array
var n_cote := 0


func _init() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string("res://plan/plan-ile.json"))
	for p in plan["cote"]:
		cote.append(Vector2(p[0], p[1]))
	n_cote = cote.size()
	var taille: float = plan["taille"]
	var pas: float = plan["pas"]
	var n := int(taille / pas) + 1
	var centre := Vector2(plan["centre"][0], plan["centre"][1])
	var origine := centre - Vector2(taille, taille) / 2.0
	var h := PackedFloat32Array(); h.resize(n * n)
	var masques := PackedByteArray(); masques.resize(n * n * 4)
	var t0 := Time.get_ticks_msec()
	for j in n:
		for i in n:
			var p := origine + Vector2(i, j) * pas
			var r := _point(p)
			h[j * n + i] = r[0]
			for k in 4:
				masques[(j * n + i) * 4 + k] = int(clampf(r[1 + k], 0.0, 1.0) * 255.0)
	# Le sentier lisse le relief en travers (on marche à plat), sans creuser de tranchée.
	h = _lisser_sentier(h, masques, n)
	var f := FileAccess.open("res://plan/ile.bin", FileAccess.WRITE)
	f.store_32(n)
	f.store_float(pas)
	f.store_float(origine.x)
	f.store_float(origine.y)
	f.store_buffer(h.to_byte_array())
	f.store_buffer(masques)
	f.close()
	_image_plan(h, masques, n, origine, pas)
	print("CUIT %d x %d points en %d ms" % [n, n, Time.get_ticks_msec() - t0])
	quit()


# ---------------------------------------------------------------- Géométrie du plan

func _dans(p: Vector2) -> bool:
	var dedans := false
	var j := n_cote - 1
	for i in n_cote:
		var a := cote[i]; var b := cote[j]
		if ((a.y > p.y) != (b.y > p.y)) and (p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x):
			dedans = not dedans
		j = i
	return dedans


## Distance signée au rivage : + dans les terres, - en mer.
func _rivage(p: Vector2) -> float:
	var d := INF
	for i in n_cote:
		d = minf(d, _dist_segment(p, cote[i], cote[(i + 1) % n_cote]))
	return d if _dans(p) else -d


func _dist_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _dist_ligne(p: Vector2, pts: Array) -> float:
	var d := INF
	for i in pts.size() - 1:
		d = minf(d, _dist_segment(p, Vector2(pts[i][0], pts[i][1]), Vector2(pts[i + 1][0], pts[i + 1][1])))
	return d


func _bruit(p: Vector2) -> float:
	# Bruit de valeur lissé, en plusieurs octaves (déterministe).
	var s := 0.0; var amp := 1.0; var fr := 0.07; var tot := 0.0
	for o in 4:
		s += _valeur(p * fr) * amp
		tot += amp; amp *= 0.5; fr *= 2.1
	return s / tot * 2.0 - 1.0


func _valeur(p: Vector2) -> float:
	var i := p.floor(); var f := p - i
	var u := f * f * (Vector2(3, 3) - 2.0 * f)
	return lerpf(lerpf(_h(i), _h(i + Vector2(1, 0)), u.x), lerpf(_h(i + Vector2(0, 1)), _h(i + Vector2(1, 1)), u.x), u.y)


func _h(i: Vector2) -> float:
	return fposmod(sin(i.dot(Vector2(127.1, 311.7))) * 43758.5453, 1.0)


# ---------------------------------------------------------------- Le relief d'un point

## [hauteur, sable, sentier, humide, falaise]
func _point(p: Vector2) -> Array:
	var b := _bruit(p)
	var d := _rivage(p) + b * 1.2                        # rivage un peu irrégulier
	# Plages (sable doux) et falaises : poids selon la distance à leurs lignes.
	var w_plage := 0.0; var largeur_plage := 0.0
	for pl in plan["plages"]:
		var dl := _dist_ligne(p, pl["points"])
		var w := 1.0 - smoothstep(pl["largeur"] * 0.8, pl["largeur"] * 1.6, dl)
		if w > w_plage:
			w_plage = w; largeur_plage = pl["largeur"]
	var w_fal := 0.0; var h_fal := 0.0
	for fa in plan["falaises"]:
		var w := 1.0 - smoothstep(fa["largeur"] * 0.6, fa["largeur"] * 1.4, _dist_ligne(p, fa["points"]))
		if w > w_fal:
			w_fal = w; h_fal = fa["hauteur"]
	var h := 0.0
	# Grandes ondulations du plateau (creux et bosses), plus fortes loin du bord.
	var ondule := (_valeur(p * 0.035) * 2.0 - 1.0) * 1.3 + (_valeur(p * 0.09 + Vector2(7, 3)) * 2.0 - 1.0) * 0.5
	if d < 0.0:
		# Sous l'eau : le sable continue en pente douce sur une dizaine de mètres (pas de marche), puis le fond plonge.
		var douce := lerpf(0.16, 0.09, w_plage)
		h = -0.1 + d * douce if d > -9.0 else -0.1 - 9.0 * douce + (d + 9.0) * 0.4
		h = maxf(-7.0, h)
	else:
		# Les terres montent PROGRESSIVEMENT depuis l'eau (pas de rebord de gâteau) : vite sur les côtes rocheuses,
		# lentement sur les plages.
		var montee := 3.0 * (1.0 - exp(-d / 7.0))
		var plage_h := 2.4 * (1.0 - exp(-d / 16.0))
		h = lerpf(montee, plage_h, w_plage)
		h += ondule * smoothstep(4.0, 16.0, d) * (1.0 - w_plage * 0.6)
		# Dunes derrière la plage du sud : de longues vagues de sable.
		var du: Dictionary = plan["dunes"]
		if w_plage > 0.0 and d > du["de"] and d < du["a"] + 4.0:
			var dd: float = (d - du["de"]) / (du["a"] - du["de"])
			h += du["hauteur"] * sin(clampf(dd, 0.0, 1.0) * PI * 2.0) * (0.6 + 0.4 * _valeur(p * 0.15)) * w_plage
		# Falaises : le terrain monte presque à pic juste après le rivage.
		if w_fal > 0.0:
			var fal := h_fal * smoothstep(0.2, 2.2, d) + 1.2 + b * 0.8
			h = lerpf(h, maxf(h, fal), w_fal)
	# Collines (profil en cloche, sommet un peu aplati).
	for c in plan["collines"]:
		var dc := p.distance_to(Vector2(c["centre"][0], c["centre"][1]))
		var x := clampf(dc / c["rayon"], 0.0, 1.0)
		# « plateau » : le sommet reste plat sur cette part du rayon (on y pose un phare, pas sur une pointe).
		var pl: float = c.get("plateau", 0.0)
		x = clampf((x - pl) / (1.0 - pl), 0.0, 1.0)
		var bosse: float = c["hauteur"] * (1.0 - x * x * (3.0 - 2.0 * x))   # monte progressivement (courbe en S)
		if d > -2.0:
			h += bosse * smoothstep(-2.0, 3.0, d)
	# La grotte : une petite cuvette au pied des falaises (le toit est fait de rochers posés par le jeu).
	var gr: Dictionary = plan["grotte"]
	var dg := p.distance_to(Vector2(gr["ou"][0], gr["ou"][1]))
	if dg < 4.5:
		h = lerpf(h, minf(h, 2.0), 1.0 - smoothstep(2.0, 4.5, dg))
	# Aplats sous les bâtiments (le terrain ne perce pas leur sol) : on descend sous le niveau du centre.
	for ap in plan.get("aplats", []):
		var da := p.distance_to(Vector2(ap["ou"][0], ap["ou"][1]))
		var fondu := float(ap.get("fondu", 1.5))
		if da < float(ap["rayon"]) + fondu:
			var cible: float = float(ap.get("hauteur", h)) - float(ap.get("creux", 0.4))
			h = lerpf(minf(h, cible), h, smoothstep(float(ap["rayon"]), float(ap["rayon"]) + fondu, da))
	# Masques.
	var sentier := 1.0 - smoothstep(plan["largeur_sentier"] * 0.5, plan["largeur_sentier"] * 0.5 + 0.6, _dist_ligne(p, plan["sentier"]))
	var bord_herbe := largeur_plage * 0.75 + _bruit(p * 3.0) * 1.6        # bord net mais irrégulier
	var est_sable := 1.0 if (w_plage > 0.3 and d < bord_herbe) else 0.0
	if d < 1.5 + b and w_fal < 0.4:
		est_sable = 1.0                                                     # toujours un liseré de sable au bord
	var humide := (1.0 - smoothstep(0.02, 0.35, h)) if h > -1.0 else 1.0
	return [h, est_sable, sentier, humide, w_fal]


func _lisser_sentier(h: PackedFloat32Array, m: PackedByteArray, n: int) -> PackedFloat32Array:
	var sortie := h.duplicate()
	for j in range(2, n - 2):
		for i in range(2, n - 2):
			var w := m[(j * n + i) * 4 + 1] / 255.0
			if w <= 0.0:
				continue
			var moy := 0.0
			for dj in range(-2, 3):
				for di in range(-2, 3):
					moy += h[(j + dj) * n + i + di]
			# Le sentier est un peu creusé par les pas (plus au milieu), sans tranchée : on y marche toujours à plat.
			sortie[j * n + i] = lerpf(h[j * n + i], moy / 25.0 - 0.04 - 0.1 * w * w, w)
	return sortie


# ---------------------------------------------------------------- Image du plan (vue de dessus)

func _image_plan(h: PackedFloat32Array, m: PackedByteArray, n: int, origine: Vector2, pas: float) -> void:
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var lum := Vector3(-0.5, 0.75, -0.45).normalized()
	for j in n:
		for i in n:
			var k := j * n + i
			var hh := h[k]
			var c: Color
			if hh < 0.0:
				c = Color(0.06, 0.32, 0.42).lerp(Color(0.02, 0.1, 0.22), clampf(-hh / 6.0, 0.0, 1.0))
			else:
				var sable := m[k * 4] / 255.0
				var fal := m[k * 4 + 3] / 255.0
				c = Color(0.35, 0.55, 0.27).lerp(Color(0.9, 0.82, 0.62), sable)
				c = c.lerp(Color(0.55, 0.5, 0.46), fal * 0.7)
				c = c.lerp(Color(0.6, 0.44, 0.3), m[k * 4 + 1] / 255.0)
				# Ombrage du relief.
				if i > 0 and j > 0 and i < n - 1 and j < n - 1:
					var nx := h[k - 1] - h[k + 1]
					var nz := h[k - n] - h[k + n]
					var nor := Vector3(nx, 2.0 * pas, nz).normalized()
					c = c * (0.55 + 0.6 * maxf(0.0, nor.dot(lum)))
			img.set_pixel(i, j, c)
	var pix := func(x: float, z: float) -> Vector2i: return Vector2i(int((x - origine.x) / pas), int((z - origine.y) / pas))
	_rond(img, pix.call(plan["phare"][0], plan["phare"][1]), 6, Color(0.9, 0.15, 0.1))
	_rond(img, pix.call(plan["cabane"]["ou"][0], plan["cabane"]["ou"][1]), 4, Color(0.45, 0.25, 0.1))
	_rond(img, pix.call(plan["depart"][0], plan["depart"][1]), 4, Color(1, 1, 1))
	for c in plan["coffres"]:
		_rond(img, pix.call(c["ou"][0], c["ou"][1]), 4, Color(1.0, 0.8, 0.1))
	for v in plan["points_de_vue"]:
		_rond(img, pix.call(v[0], v[1]), 3, Color(0.3, 0.8, 1.0))
	var q: Dictionary = plan["quai"]
	var a: Vector2i = pix.call(q["depart"][0], q["depart"][1]); var b: Vector2i = pix.call(q["fin"][0], q["fin"][1])
	for s in 40:
		_rond(img, Vector2i(Vector2(a).lerp(Vector2(b), s / 40.0)), 2, Color(0.5, 0.33, 0.18))
	img.save_png("res://plan/plan-ile.png")


func _rond(img: Image, c: Vector2i, r: int, col: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r and c.x + x >= 0 and c.y + y >= 0 and c.x + x < img.get_width() and c.y + y < img.get_height():
				img.set_pixel(c.x + x, c.y + y, col)
