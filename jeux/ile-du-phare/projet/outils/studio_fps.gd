extends SceneTree
# La vue à la 1re personne (touche V) en 6 lieux : plage, quai, cabane (dedans), phare (dedans), combat, balcon.
#   godot --path . --fixed-fps 30 -s res://outils/studio_fps.gd -- --images=C:/d/fps
var n := 0
var jeu: Node3D
var j: CharacterBody3D
var images := ""
var vues: Array = []   # [nom, position, point regardé]
var k := 0
var t0 := 0


func _initialize() -> void:
	seed(20261201)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
	DirAccess.make_dir_recursive_absolute(images)
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _v(a) -> Vector3:
	return Vector3(a[0], 0, a[1])


func _sol(p: Vector3) -> Vector3:
	return Vector3(p.x, float(jeu.hauteur(p.x, p.z)) + 0.2, p.z) if p.y < 0.05 else p


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
		ui.pause_active = false
	if n == 25:
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c and "corps" in c and c.corps != null:
				j = c
		j.camera.sensibilite = 0.0
		j.camera.vitesse_touches = 0.0
		var p: Dictionary = jeu.plan
		var dep := _v(p["depart"])
		var qa := _v(p["quai"]["depart"]); var qf := _v(p["quai"]["fin"])
		var bat: Node3D = null
		for b in jeu.get_children():
			if b.has_meta("dispo_type") and b.get_meta("dispo_type") == "batiment":
				bat = b
		var g := bat.global_transform
		var c: Vector3 = jeu.phare.global_position
		var hs: float = jeu.phare.get_meta("hauteur_salle")
		var crabe: Node3D = null
		for cr in jeu.get_tree().get_nodes_in_group("crabes"):
			crabe = cr; break
		vues = [["1-plage", dep + Vector3(-6, 0, -2), dep + Vector3(-6, 0, -2) + Vector3(dep.x, 0, dep.z).normalized() * 20.0],
			["2-quai", qa.lerp(qf, 0.4), qf + (qf - qa).normalized() * 10.0],
			["3-cabane", g * Vector3(3.2, 0, 5.0), g * Vector3(9.2, 1.4, 4.0)],
			["4-phare", c + Vector3(3.2, 0.1, 1.4), c + Vector3(-2.0, 1.5, -1.0)],
			["5-combat", crabe.global_position + Vector3(0, 0, 4.2) if crabe != null else dep, crabe.global_position + Vector3(0, 0.4, 0) if crabe != null else dep + Vector3(0, 0, -5)],
			["6-balcon", c + Vector3(sin(0.7) * 6.3, hs + 0.2, cos(0.7) * 6.3), c + Vector3(sin(0.7) * 40.0, hs - 6.0, cos(0.7) * 40.0)]]
		j.camera.basculer_vue(true)
		t0 = n
	if j == null or n < 30:
		return false
	if k >= vues.size():
		return true
	var tl := n - t0
	var v: Array = vues[k]
	if tl % 40 == 1:
		var pos := _sol(v[1])
		j.global_position = pos
		j.velocity = Vector3.ZERO
	var cible: Vector3 = v[2]
	var d: Vector3 = cible - (j.camera.camera.global_position as Vector3)
	j.camera.lacet = atan2(-d.x, -d.z)
	j.camera.tangage = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.2, 1.0)
	j.modele.rotation.y = atan2(d.x, d.z)
	if tl % 40 == 35:
		root.get_viewport().get_texture().get_image().save_png(images.path_join(str(v[0]) + ".png"))
		k += 1
	return false
