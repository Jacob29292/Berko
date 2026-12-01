extends SceneTree
# Mesure des images par seconde (outil de développement), SANS --fixed-fps : la caméra fait toujours le même
# parcours (tour de l'île en 20 s, à hauteur d'épaule puis de haut) et on note la moyenne et le 1 % le plus lent.
#   godot --path . -s res://outils/mesure_fps.gd -- --qualite=haut
var t := 0.0
var n := 0
var jeu: Node3D
var cam: Camera3D
var durees: Array[float] = []
const DUREE := 20.0


func _initialize() -> void:
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _process(delta: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node_or_null("NavigxUI")
		if ui != null:
			if ui._action_titre.is_valid():
				ui._action_titre.call()
			ui.pause_active = false
	if n == 30:
		cam = Camera3D.new(); cam.fov = 62.0
		jeu.add_child(cam); cam.current = true
	if n < 60:
		return false
	t += delta
	durees.append(delta)
	# Parcours : un grand cercle autour de l'île à 3 m du sol, puis de 3 à 25 m de haut.
	var a := t / DUREE * TAU
	var r := 28.0
	var y := 4.0 + 20.0 * clampf((t - DUREE * 0.6) / (DUREE * 0.4), 0.0, 1.0)
	cam.global_position = Vector3(sin(a) * r, y, cos(a) * r - 6.0)
	cam.look_at(Vector3(0, 2.0, -8.0), Vector3.UP)
	if t >= DUREE:
		var tri := durees.duplicate(); tri.sort()
		var moy := durees.size() / maxf(t, 0.001)
		var pire: float = tri[int(tri.size() * 0.99)]
		var q := "?"
		for nd in root.get_children():
			if "qualite" in nd:
				q = str(nd.qualite)
		print("FPS qualite=%s : moyenne %.1f img/s, 1 %% le plus lent %.1f img/s (%d images)" % [q, moy, 1.0 / maxf(pire, 0.0001), durees.size()])
		return true
	return false
