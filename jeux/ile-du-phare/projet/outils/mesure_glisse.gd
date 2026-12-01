extends SceneTree
# Mesure la glisse des pieds du gardien (outil de développement).
#   godot --headless --path . -s res://outils/mesure_glisse.gd
# Le gardien marche puis court tout droit. À chaque image de physique (une seule mesure par image), on lit la pose
# FINALE du squelette (après l'IK, signal skeleton_updated). Un pied est « posé » quand sa cheville est à moins de
# 3 cm au-dessus de sa hauteur au repos sur le sol. Glisse = vitesse horizontale du pied posé (0 = parfaitement planté).
var n := 0
var mesure_n := -1
var j: CharacterBody3D
var phase := ""
var cheville_sol := 0.0
var vitesses := {"LeftFoot": [], "RightFoot": []}
var avant := {}
var bassin := []
var bassin_repos := 0.0

func _initialize() -> void:
	root.add_child(load("res://main.tscn").instantiate())

func _touche(k: Key, bas: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = bas
	Input.parse_input_event(e)

func _os(nom: String) -> Vector3:
	var sk: Skeleton3D = j.corps.sk
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(nom)).origin

func _image() -> void:
	if n == mesure_n or j == null:
		return
	mesure_n = n
	var dt := 1.0 / Engine.physics_ticks_per_second
	for p in vitesses:
		var w := _os(p)
		var haut: float = w.y - j.corps.sol(w.x, w.z)
		if avant.has(p) and phase != "":
			var a: Vector3 = avant[p]
			vitesses[p].append([haut, Vector2(w.x - a.x, w.z - a.z).length() / dt])
		avant[p] = w
	if phase != "":
		bassin.append(_os("Hips").y - j.global_position.y)

func _bilan(titre: String) -> void:
	var t := ""
	for p in vitesses:
		# Posé = à moins de 3 cm de la hauteur la plus basse de la cheville pendant cette phase.
		var bas := INF
		for e in vitesses[p]: bas = minf(bas, e[0])
		var v: Array = []
		for e in vitesses[p]:
			if e[0] < bas + 0.03: v.append(e[1])
		v.sort()
		if v.is_empty():
			t += " %s: jamais posé" % p
			continue
		t += " | %s posé %d/%d images (cheville à %.2f m), glisse médiane %.2f m/s, 90 %% %.2f m/s, max %.2f" % [p, v.size(), vitesses[p].size(), bas, v[v.size() / 2], v[int(v.size() * 0.9)], v[-1]]
	var b := 0.0
	for x in bassin: b += x
	b /= maxf(bassin.size(), 1)
	print("GLISSE %s (vitesse %.2f m/s) bassin %.2f m = %.0f %% du repos%s" % [titre, Vector2(j.velocity.x, j.velocity.z).length(), b, 100.0 * b / maxf(bassin_repos, 0.01), t])
	vitesses = {"LeftFoot": [], "RightFoot": []}
	bassin = []

func _physics_process(_delta: float) -> bool:
	n += 1
	if n == 15:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
	if n == 40:
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c and "corps" in c and c.corps != null:
				j = c
		j.corps.sk.skeleton_updated.connect(_image)
	if n == 90:
		# Repos : hauteur de la cheville posée et du bassin.
		cheville_sol = minf(_os("LeftFoot").y - j.corps.sol(_os("LeftFoot").x, _os("LeftFoot").z), _os("RightFoot").y - j.corps.sol(_os("RightFoot").x, _os("RightFoot").z))
		bassin_repos = _os("Hips").y - j.global_position.y
		print("REPOS cheville posée à %.2f m, bassin à %.2f m" % [cheville_sol, bassin_repos])
		_touche(KEY_W, true)
	if n == 130: phase = "marche"
	if n == 280:
		_bilan("MARCHE"); phase = ""
		_touche(KEY_SHIFT, true)
	if n == 320: phase = "course"
	if n == 440:
		_bilan("COURSE")
		return true
	return false
