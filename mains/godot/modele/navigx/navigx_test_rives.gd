extends SceneTree
# Kit Navigx — vérifie qu'on ne reste jamais coincé dans l'eau. Convention : la scène principale a hauteur(x, z) ;
# la mer est au niveau 0, et les rivières et lacs du kit (NavigxRiviere, NavigxLac : groupe « navigx_eaux ») ont leur
# propre niveau, lu point par point.
# Grille de 0,5 m sur ±80 m (ou la méta « navigx_taille_monde » de la scène) : les cases d'eau où le gardien a pied
# (fond à moins de 1,6 m sous la surface) sont regroupées en « bassins » (on passe d'une case à l'autre si la pente fait
# moins de 45°). Chaque bassin doit toucher une case de terre où l'on peut remonter (pente < 45°, ou marche de moins de
# 0,5 m : le gardien enjambe). Sinon : PIÈGE. Les berges raides (> 30°) sont comptées à part pour la mer et pour les
# rivières et lacs (une rivière du kit doit avoir des berges douces : 0 % voulu).
#   godot --headless --path . -s res://navigx/navigx_test_rives.gd
var n := 0
var jeu
var eaux: Array = []


func _initialize() -> void:
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)


## Le niveau de l'eau en (x, z) : la mer (0) si le sol y est sous 0, sinon la rivière ou le lac qui couvre ce point ;
## -INF s'il n'y a pas d'eau. Le 2e nombre : 1 si c'est une rivière ou un lac.
func _niveau(x: float, z: float, h: float) -> Vector2:
	var niv := -INF; var douce := 0.0
	if h < 0.0:
		niv = 0.0
	var p := Vector3(x, 0, z)
	for e in eaux:
		var m: Dictionary = e
		if m.get("sorte") == "riviere":
			var lit: PackedVector3Array = m["lit"]
			var pr := NavigxRiviere.proche(lit, p)
			# Au-delà des deux bouts du lit, il n'y a plus d'eau (le ruban s'arrête là).
			var avant := Vector2(x - lit[0].x, z - lit[0].z).dot(Vector2(lit[1].x - lit[0].x, lit[1].z - lit[0].z)) < 0.0
			var n2 := lit.size()
			var apres := Vector2(x - lit[n2 - 1].x, z - lit[n2 - 1].z).dot(Vector2(lit[n2 - 1].x - lit[n2 - 2].x, lit[n2 - 1].z - lit[n2 - 2].z)) > 0.0
			if not avant and not apres and pr.x < float(m["largeur"]) * 0.5 + 0.6 and pr.y > niv:
				niv = pr.y; douce = 1.0
		elif m.get("sorte") == "lac":
			var c: Vector3 = m["centre"]
			if Vector2(x - c.x, z - c.z).length() < float(m["rayon"]) + 1.0 and c.y > niv:
				niv = c.y; douce = 1.0
	return Vector2(niv, douce)


func _process(_d: float) -> bool:
	n += 1
	if n < 5:
		return false
	for node in root.get_tree().get_nodes_in_group("navigx_eaux"):
		if node.has_meta("navigx_eau"):
			eaux.append(node.get_meta("navigx_eau"))
	var pas := 0.5
	var demi := float(jeu.get_meta("navigx_taille_monde", 160.0)) * 0.5
	var x0 := -demi; var z0 := -demi; var N := int(demi * 2.0 / pas)
	var h := PackedFloat32Array(); h.resize(N * N)
	var niv := PackedFloat32Array(); niv.resize(N * N)
	var douce := PackedByteArray(); douce.resize(N * N)
	for j in N:
		for i in N:
			var x := x0 + i * pas; var z := z0 + j * pas
			var k := j * N + i
			h[k] = float(jeu.hauteur(x, z))
			var e := _niveau(x, z, h[k])
			niv[k] = e.x; douce[k] = int(e.y)
	var eau := func(k: int) -> bool: return h[k] < niv[k]
	var montable := func(a: float, b: float) -> bool:
		return absf(a - b) < 0.5 or absf(a - b) / pas < 1.0
	var bassin := PackedInt32Array(); bassin.resize(N * N); bassin.fill(-1)
	var nb := 0
	var pieges := []
	for j in range(1, N - 1):
		for i in range(1, N - 1):
			var k := j * N + i
			if bassin[k] != -1 or not eau.call(k) or niv[k] - h[k] > 1.6:
				continue
			# Remplissage du bassin.
			var pile := [k]; bassin[k] = nb
			var sortie := false; var taille := 0; var exemple := Vector2(x0 + i * pas, z0 + j * pas)
			while not pile.is_empty():
				var c: int = pile.pop_back()
				taille += 1
				var ci := c % N; var cj := c / N
				for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					var ni: int = ci + d[0]; var nj: int = cj + d[1]
					if ni < 1 or nj < 1 or ni >= N - 1 or nj >= N - 1:
						sortie = true     # le bord de la grille : la mer ouverte (on peut longer)
						continue
					var v := nj * N + ni
					if not montable.call(h[c], h[v]):
						continue
					if not eau.call(v):
						sortie = true     # une berge où l'on remonte
					elif niv[v] - h[v] <= 1.6 and bassin[v] == -1:
						bassin[v] = nb
						pile.append(v)
			if not sortie and taille > 3:
				pieges.append("bassin de %d cases (%.0f m²) vers (%.1f, %.1f)" % [taille, taille * pas * pas, exemple.x, exemple.y])
			nb += 1
	# Le bord de l'eau : une plage ou une berge douce par défaut (pente < 30° là où le sol passe sous l'eau). Les falaises
	# voulues comptent aussi : regarde le pourcentage (une île « plage » et une rivière du kit doivent être presque à 0 %).
	var bord := [0, 0]; var raide := [0, 0]
	var exemples_raides := []
	for j in range(1, N - 1):
		for i in range(1, N - 1):
			var k := j * N + i
			for v in [k + 1, k + N]:
				if eau.call(k) != eau.call(v):
					var s := maxi(douce[k], douce[v])
					bord[s] += 1
					if absf(h[k] - h[v]) / pas > 0.58:
						raide[s] += 1
						if s == 1 and exemples_raides.size() < 5:
							exemples_raides.append("(%.1f, %.1f)" % [x0 + (k % N) * pas, z0 + (k / N) * pas])
	print("RIVES bord de l'eau : %d cases, dont %d raides (> 30°) : %.0f %%" % [bord[0], raide[0], 100.0 * raide[0] / maxf(bord[0], 1)])
	print("RIVES rivières et lacs : %d eaux, bord %d cases, dont %d raides (> 30°) : %.0f %%" % [eaux.size(), bord[1], raide[1], 100.0 * raide[1] / maxf(bord[1], 1)])
	for e in exemples_raides: print("  BERGE RAIDE vers ", e)
	print("RIVES bassins d'eau où l'on a pied : %d, pièges sans sortie : %d" % [nb, pieges.size()])
	for p in pieges: print("  PIÈGE ", p)
	return true
