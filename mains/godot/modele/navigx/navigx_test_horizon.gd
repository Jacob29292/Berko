extends SceneTree
# Kit Navigx — le test de l'horizon (critique DA : « un mur de sucettes », « on ne voit pas les collines ») :
#   godot --path . --fixed-fps 30 -s res://navigx/navigx_test_horizon.gd [-- --images=C:/dossier]
# Depuis 4 points du sol (à mi-chemin entre le centre et le bord du terrain, à hauteur d'yeux), on regarde vers
# l'extérieur (nord, est, sud, ouest : donc aussi vers le soleil et dos au soleil). Pour chaque vue, on compare l'image
# à la même vue sans aucun objet (le ciel seul) :
#   - la ligne des cimes : pour chaque colonne, le premier pixel qui n'est pas du ciel ; lissée sur ±4 % de la largeur ;
#   - CIEL SOUS LES CIMES : la part de ciel visible sous cette ligne (trous entre les arbres) — viser < 5 % ;
#   - AMPLITUDE : de combien la ligne monte et descend (en % de la hauteur de l'image) — jamais plate (> 3 %) ;
#   - CONTRASTE : l'écart entre ce qui touche le ciel (juste sous la ligne) et le ciel, en /255 — viser >= 10.
# La taille du terrain vient du lointain du kit (NavigxLointain, méta « taille ») ou de « navigx_taille_monde ».
var n := 0
var jeu: Node
var cam: Camera3D
var vues: Array = []
var k := 0
var images := ""
var objets: Array = []
var avec: Image
var resultats: Array = []


func _initialize() -> void:
	seed(20261201)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
	if images != "":
		DirAccess.make_dir_recursive_absolute(images)
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node_or_null("NavigxUI")
		if ui != null and ui.get("_action_titre") != null and (ui._action_titre as Callable).is_valid():
			ui._action_titre.call()
	if n == 20:
		var lo := jeu.get_node_or_null("Lointain")
		var taille := float(jeu.get_meta("navigx_taille_monde", 80.0))
		if lo != null and lo.has_meta("taille"):
			taille = float(lo.get_meta("taille"))
		var demi := taille * 0.25
		for d in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
			vues.append([Vector3(d.x * demi, 0, d.y * demi), Vector3(d.x, 0, d.y)])
		cam = Camera3D.new(); cam.fov = 62.0; cam.far = 4000.0
		jeu.add_child(cam); cam.current = true
		for g in jeu.find_children("*", "GeometryInstance3D", true, false):
			objets.append(g)
		var j = jeu.get("joueur")
		if j != null and j is Node3D:
			(j as Node3D).visible = false   # le joueur n'est pas l'horizon
	if n < 30 or k >= vues.size():
		if k >= vues.size() and n > 30:
			_bilan()
			return true
		return false
	# Pour chaque vue : 12 images pour poser la caméra, capture avec les objets, puis sans (le ciel seul).
	var t := (n - 30) % 30
	if t == 0:
		var p: Vector3 = vues[k][0]
		var h := float(jeu.hauteur(p.x, p.z)) + 1.7
		cam.global_position = Vector3(p.x, h, p.z)
		cam.look_at(cam.global_position + vues[k][1] * 100.0 + Vector3.UP * 2.0)
	elif t == 12:
		avec = root.get_viewport().get_texture().get_image()
		for g in objets:
			if is_instance_valid(g): g.set_meta("_vis", g.visible); g.visible = false
	elif t == 24:
		var ciel := root.get_viewport().get_texture().get_image()
		for g in objets:
			if is_instance_valid(g): g.visible = g.get_meta("_vis", true)
		_mesurer(avec, ciel, k)
		k += 1
	return false


func _mesurer(img: Image, ciel: Image, i: int) -> void:
	var w := img.get_width(); var h := img.get_height()
	var pas := 2
	var ligne := PackedFloat32Array(); ligne.resize(w / pas)
	var diff := func(x: int, y: int) -> float:
		var a := img.get_pixel(x, y); var b := ciel.get_pixel(x, y)
		return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))
	for c in w / pas:
		var x := c * pas
		var y := h - 1
		for yy in range(0, h, 2):
			if diff.call(x, yy) > 0.035:
				y = yy; break
		ligne[c] = y
	# La ligne des cimes : le maximum (le plus bas) sur ±4 % de la largeur, puis le minimum (fermeture) : les trous
	# étroits entre deux couronnes restent SOUS la ligne (ils comptent comme ciel sous les cimes).
	var r := int(w * 0.04 / pas)
	var basse := PackedFloat32Array(); basse.resize(ligne.size())
	for c in ligne.size():
		var m := 0.0
		for o in range(-r, r + 1):
			m = maxf(m, ligne[clampi(c + o, 0, ligne.size() - 1)])
		basse[c] = m
	var cimes := PackedFloat32Array(); cimes.resize(ligne.size())
	for c in ligne.size():
		var m := 1e9
		for o in range(-r, r + 1):
			m = minf(m, basse[clampi(c + o, 0, ligne.size() - 1)])
		cimes[c] = m
	var ciel_sous := 0; var total := 0
	var contrastes: Array[float] = []
	var haut := 1e9; var bas := -1e9
	for c in ligne.size():
		var x := c * pas
		haut = minf(haut, cimes[c]); bas = maxf(bas, cimes[c])
		for y in range(int(cimes[c]), h, 3):
			total += 1
			if diff.call(x, y) <= 0.035:
				ciel_sous += 1
		var ys := clampi(int(ligne[c]) + 3, 0, h - 1)
		if ligne[c] < h - 4:
			contrastes.append(diff.call(x, ys) * 255.0)
	contrastes.sort()
	var med := contrastes[contrastes.size() / 2] if not contrastes.is_empty() else 0.0
	var res := {"ciel": 100.0 * ciel_sous / maxf(total, 1), "amplitude": 100.0 * (bas - haut) / h, "contraste": med, "ligne": 100.0 * (h - (haut + bas) * 0.5) / h}
	resultats.append(res)
	print("HORIZON vue %d (%s) : ciel sous les cimes %.1f %%, amplitude de la ligne %.1f %% de la hauteur, contraste %.0f/255, ligne à %.0f %% du bas" % [i, ["nord", "est", "sud", "ouest"][i], res["ciel"], res["amplitude"], res["contraste"], res["ligne"]])
	if images != "":
		img.save_png(images + "/horizon_%d.png" % i)


func _bilan() -> void:
	var pire_ciel := 0.0; var pire_amp := 1e9; var pire_contraste := 1e9
	for r in resultats:
		pire_ciel = maxf(pire_ciel, r["ciel"]); pire_amp = minf(pire_amp, r["amplitude"]); pire_contraste = minf(pire_contraste, r["contraste"])
	print("HORIZON bilan : ciel sous les cimes au pire %.1f %% (viser < 5), amplitude au pire %.1f %% (viser > 3), contraste au pire %.0f/255 (viser >= 10)" % [pire_ciel, pire_amp, pire_contraste])
