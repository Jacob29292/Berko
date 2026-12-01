extends SceneTree
# Gros plans « à 1 m » (outil de développement, 2e passe) : bois de la cabane, du quai, de l'épave, pierre du phare et
# des ruines, tissu du manteau du gardien. Pour juger le détail peint de près.
#   godot --path . --fixed-fps 30 -s res://outils/studio_detail.gd -- --sortie=C:/d/detail [--sans-trame]
var n := 0
var cam: Camera3D
var jeu
var D := "user://detail"
var vues := []
func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="): D = a.substr(9)
	DirAccess.make_dir_recursive_absolute(D)
	jeu = load("res://main.tscn").instantiate(); root.add_child(jeu)
func _v(a) -> Vector3:
	return Vector3(a[0], 0, a[1])
func _vise(depuis: Vector3, vers: Vector3, recul := 1.0) -> Array:
	var q := PhysicsRayQueryParameters3D.create(depuis, vers)
	q.exclude = [jeu.joueur.get_rid()]
	var r: Dictionary = jeu.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return [depuis, vers]
	var h: Vector3 = r["position"]
	var dir := (depuis - vers).normalized()
	return [h + dir * recul + Vector3(0, 0.25, 0), h]
func _process(_d):
	n += 1
	if n == 10:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid(): ui._action_titre.call()
		ui.pause_active = false
	if n == 30:
		cam = Camera3D.new(); cam.fov = 55.0; jeu.add_child(cam); cam.current = true
		for cr in jeu.get_tree().get_nodes_in_group("crabes"):
			cr.set_physics_process(false); cr.global_position += Vector3(0, -300, 0)
		var p: Dictionary = jeu.plan
		var cab := _v(p["cabane"]["ou"]); var t: float = p["cabane"]["tourne"]
		var av := Basis(Vector3.UP, t) * Vector3(0, 0, 1)
		var cote := Basis(Vector3.UP, t) * Vector3(1, 0, 0)
		var hc: float = jeu.hauteur(cab.x, cab.z)
		vues.append(["bois-cabane", _vise(cab + cote * 10 + Vector3(0, hc + 1.4, 0), cab + Vector3(0, hc + 1.2, 0))])
		var ph := _v(p["phare"]); var hp: float = jeu.hauteur(ph.x, ph.z)
		var pp: Vector3 = jeu._porte_phare
		var dp := (pp - ph).normalized().rotated(Vector3.UP, 0.7)
		vues.append(["pierre-phare", _vise(ph + dp * 12 + Vector3(0, hp + 1.8, 0), ph + Vector3(0, hp + 1.5, 0))])
		var ru := _v(p["ruines"]["ou"]); var hr: float = jeu.hauteur(ru.x, ru.z)
		vues.append(["pierre-ruines", [ru + Vector3(1.0, hr + 1.3, 1.0), ru + Vector3(0, hr + 0.3, 0)]])
		var qa: Dictionary = p["quai"]
		var qm := _v(qa["depart"]).lerp(_v(qa["fin"]), 0.3)
		vues.append(["bois-quai", _vise(qm + Vector3(0.6, 3, 0.6), qm + Vector3(0, -1, 0), 1.1)])
		var ep := _v(p["epave"]["ou"]); var he: float = jeu.hauteur(ep.x, ep.z)
		vues.append(["bois-epave", _vise(ep + Vector3(3, he + 1.5, 2), ep + Vector3(0, he + 0.8, 0), 1.0)])
		vues.append(["tissu-gardien", []])
	if n < 40: return false
	var k := (n - 40) / 20
	if k >= vues.size(): return true
	var v: Array = vues[k]
	if v[0] == "tissu-gardien":
		var j = jeu.joueur
		var avj := Vector3(sin(j.modele.rotation.y), 0, cos(j.modele.rotation.y))
		cam.global_position = j.global_position + avj * 0.75 + avj.cross(Vector3.UP) * 0.35 + Vector3(0, 1.25, 0)
		cam.look_at(j.global_position + Vector3(0, 1.05, 0))
		var sty = root.get_node_or_null("NavigxStyle")
		if sty != null: sty.estomper(j, 0.0)
		j.camera.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		cam.global_position = v[1][0]
		cam.look_at(v[1][1])
	if (n - 40) % 20 == 19:
		root.get_viewport().get_texture().get_image().save_png(D + "/" + v[0] + ".png")
	return false
