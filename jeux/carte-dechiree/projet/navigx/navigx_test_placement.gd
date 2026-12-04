extends SceneTree
# Kit Navigx — le test de placement, pour n'importe quel jeu :
#   godot --headless --path . -s res://navigx/navigx_test_placement.gd
# Le jeu marque ce qu'il pose : node.set_meta("navigx_pose", "nom") (et "navigx_solide" = rayon en m pour ce qui ne doit
# pas se chevaucher). La scène principale a hauteur(x, z). On vérifie :
#   - FLOTTE : le dessous de l'objet est à plus de 12 cm au-dessus du sol le plus bas sous son emprise ;
#   - CHEVAUCHE : deux objets solides plus proches que la somme de leurs rayons (× 0,9).
var n := 0
var jeu: Node


func _initialize() -> void:
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _boite(o: Node3D) -> AABB:
	var total := AABB(); var premier := true
	for mi in o.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		var b := m3.global_transform * m3.get_aabb()
		total = b if premier else total.merge(b)
		premier = false
	return total


func _process(_d: float) -> bool:
	n += 1
	if n < 5:
		return false
	var objets := []
	for c in jeu.find_children("*", "Node3D", true, false):
		if c.has_meta("navigx_pose"):
			objets.append(c)
	var flotte := []
	for o in objets:
		var b := _boite(o)
		if b.size == Vector3.ZERO:
			continue
		# L'emprise au sol : la boîte, ou un disque du rayon « navigx_solide » (un arbre touche le sol par son tronc,
		# pas par sa couronne).
		var sol := INF
		var rs := float(o.get_meta("navigx_solide", -1.0))
		for dx in [0.25, 0.5, 0.75]:
			for dz in [0.25, 0.5, 0.75]:
				var px: float = b.position.x + b.size.x * dx; var pz: float = b.position.z + b.size.z * dz
				if rs > 0.0:
					px = o.global_position.x + (dx - 0.5) * rs * 2.0; pz = o.global_position.z + (dz - 0.5) * rs * 2.0
				sol = minf(sol, float(jeu.hauteur(px, pz)))
		if b.position.y - maxf(sol, -0.2) > 0.12 and not o.get_meta("navigx_suspendu", false):
			flotte.append("%s en (%.1f, %.1f) : %.2f m de vide" % [o.get_meta("navigx_pose"), o.global_position.x, o.global_position.z, b.position.y - sol])
	var solides := objets.filter(func(o): return o.has_meta("navigx_solide"))
	var chev := []
	for a in solides.size():
		for c in range(a + 1, solides.size()):
			var oa: Node3D = solides[a]; var oc: Node3D = solides[c]
			var d := Vector2(oa.global_position.x - oc.global_position.x, oa.global_position.z - oc.global_position.z).length()
			var lim := (float(oa.get_meta("navigx_solide")) + float(oc.get_meta("navigx_solide"))) * 0.9
			if d < lim:
				chev.append("%s et %s : %.2f m, il faudrait %.2f" % [oa.get_meta("navigx_pose"), oc.get_meta("navigx_pose"), d, lim])
	print("TEST_PLACEMENT objets posés : %d, solides : %d" % [objets.size(), solides.size()])
	print("TEST_PLACEMENT flottent : %d" % flotte.size())
	for f in flotte: print("  FLOTTE ", f)
	print("TEST_PLACEMENT chevauchements : %d" % chev.size())
	for f in chev: print("  CHEVAUCHE ", f)
	return true
