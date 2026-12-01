extends SceneTree
# Kit Navigx — vérifie qu'on ne reste jamais coincé dans l'eau. Convention : la scène principale a hauteur(x, z),
# la mer est au niveau 0.
# Grille de 0,5 m autour de l'île : les cases d'eau où le gardien a pied (fond entre 0 et -1,6 m) sont regroupées en
# « bassins » (on passe d'une case à l'autre si la pente fait moins de 45°). Chaque bassin doit toucher une case de
# terre où l'on peut remonter (pente < 45°, ou marche de moins de 0,5 m : le gardien enjambe). Sinon : PIÈGE.
#   godot --headless --path . -s res://navigx/navigx_test_rives.gd
var n := 0
var jeu


func _initialize() -> void:
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)


func _process(_d: float) -> bool:
	n += 1
	if n < 5:
		return false
	var pas := 0.5
	var x0 := -80.0; var z0 := -80.0; var N := 320
	var h := PackedFloat32Array(); h.resize(N * N)
	for j in N:
		for i in N:
			h[j * N + i] = float(jeu.hauteur(x0 + i * pas, z0 + j * pas))
	var montable := func(a: float, b: float) -> bool:
		return absf(a - b) < 0.5 or absf(a - b) / pas < 1.0
	var bassin := PackedInt32Array(); bassin.resize(N * N); bassin.fill(-1)
	var nb := 0
	var pieges := []
	for j in range(1, N - 1):
		for i in range(1, N - 1):
			var k := j * N + i
			if bassin[k] != -1 or h[k] >= 0.0 or h[k] < -1.6:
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
					if h[v] >= 0.0:
						sortie = true     # une berge où l'on remonte
					elif h[v] >= -1.6 and bassin[v] == -1:
						bassin[v] = nb
						pile.append(v)
			if not sortie and taille > 3:
				pieges.append("bassin de %d cases (%.0f m²) vers (%.1f, %.1f)" % [taille, taille * pas * pas, exemple.x, exemple.y])
			nb += 1
	# Le bord de l'eau : une plage douce par défaut (pente < 30° là où le sol passe sous l'eau). Les falaises voulues
	# comptent ici aussi : regarde le pourcentage (une île « plage » doit être presque à 0 %).
	var bord := 0; var raide := 0
	for j in range(1, N - 1):
		for i in range(1, N - 1):
			var k := j * N + i
			for v in [k + 1, k + N]:
				if (h[k] >= 0.0) != (h[v] >= 0.0):
					bord += 1
					if absf(h[k] - h[v]) / pas > 0.58:
						raide += 1
	print("RIVES bord de l'eau : %d cases, dont %d raides (> 30°) : %.0f %%" % [bord, raide, 100.0 * raide / maxf(bord, 1)])
	print("RIVES bassins d'eau où l'on a pied : %d, pièges sans sortie : %d" % [nb, pieges.size()])
	for p in pieges: print("  PIÈGE ", p)
	return true
