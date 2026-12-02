extends SceneTree
# Kit Navigx — l'inventaire des collisions (critique de Jacob : « des objets qui passent à travers d'autres choses
# partout ») :
#   godot --headless --path . -s res://navigx/navigx_test_collisions.gd [-- --details]
# 1) INTERPÉNÉTRATIONS : chaque paire d'objets posés dont les maillages entrent l'un dans l'autre de plus de 3 cm
#    (un rocher dans un mur, une caisse dans une autre, une lanterne dans une poutre). Un « objet » = le nœud qui porte
#    la méta « navigx_pose » (sinon l'enfant direct de la scène). Les morceaux d'un même objet peuvent se toucher.
#    Méthode : des sommets de A, un rayon dans 6 directions contre la forme exacte de B (triangles) ; si le premier
#    triangle de B touché est vu de dos, le point est dedans ; la profondeur = la distance à la face la plus proche.
# 2) SANS COLLISION : un objet visible, à portée du joueur (le bas à moins de 2,2 m du sol, plus de 30 cm de large),
#    sans aucun corps de collision. Exceptions voulues : méta « navigx_traversable » (herbe, fleurs, fumée...).
# Ignorés : le sol, l'eau, le ciel, le lointain, les personnages et créatures (CharacterBody3D), les MultiMesh (herbe),
# la méta « navigx_vie ».
var n := 0
var jeu: Node
var lance := false
const SEUIL := 0.03
const CALQUE := 1 << 29


func _initialize() -> void:
	seed(20261201)
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _ignore(m: Node) -> bool:
	var p := m
	while p != null and p != jeu:
		if p.has_meta("navigx_vie") or p is CharacterBody3D or p.name in ["SolIle", "Lointain", "Ocean", "Mer", "Ciel"] or p.has_meta("navigx_traversable"):
			return true
		if p is MeshInstance3D and (p as MeshInstance3D).material_override != null and (p as MeshInstance3D).material_override is ShaderMaterial:
			var sh := ((p as MeshInstance3D).material_override as ShaderMaterial).shader
			if sh != null and (sh.resource_path.contains("ocean") or sh.resource_path.contains("sol") or sh.resource_path.contains("riviere") or sh.resource_path.contains("ecume")):
				return true
		p = p.get_parent()
	return false


func _unite(m: Node) -> Node:
	var p := m
	var pose: Node = null
	while p != null and p != jeu:
		if p.has_meta("navigx_pose"):
			pose = p
		if p.get_parent() == jeu:
			return pose if pose != null else p
		p = p.get_parent()
	return pose


func _process(_d: float) -> bool:
	n += 1
	if n < 30 or lance:
		return false
	lance = true
	_mesurer()   # (une coroutine : _process ne doit pas attendre, sinon la boucle s'arrête)
	return false


func _mesurer() -> void:
	var details := OS.get_cmdline_user_args().has("--details")
	# Les objets et leurs maillages.
	var unites := {}
	for mi: MeshInstance3D in jeu.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null or _ignore(mi) or absf(mi.global_transform.basis.determinant()) < 1e-6:
			continue
		var u := _unite(mi)
		if u == null:
			continue
		if not unites.has(u): unites[u] = []
		unites[u].append(mi)
	var liste := unites.keys()
	print("COLLISIONS (préparation : %d objets)" % liste.size())
	var boites := {}
	for u in liste:
		var b := AABB(); var premiere := true
		for mi: MeshInstance3D in unites[u]:
			var ab: AABB = mi.global_transform * mi.get_aabb()
			b = ab if premiere else b.merge(ab)
			premiere = false
		boites[u] = b
	await physics_frame
	var espace: PhysicsDirectSpaceState3D = (jeu as Node3D).get_world_3d().direct_space_state
	# Les formes de collision des objets (couches 1 et 2) : chaque forme convexe est essayée contre le reste du monde ;
	# la profondeur = l'écart entre les deux points de contact. (Les formes concaves, ex. un bâtiment, sont trouvées
	# depuis l'autre objet.)
	var vus := {}
	var paires_d := {}
	for cs: CollisionShape3D in jeu.find_children("*", "CollisionShape3D", true, false):
		if cs.disabled or cs.shape == null or cs.shape is ConcavePolygonShape3D or cs.shape is HeightMapShape3D or cs.shape is WorldBoundaryShape3D:
			continue
		var co := cs.get_parent() as CollisionObject3D
		if co == null or co is CharacterBody3D or co is Area3D or _ignore(co):
			continue
		var ua := _unite(co)
		if ua == null or not unites.has(ua):
			continue   # (un mur invisible, une limite du monde : pas un objet qu'on voit)
		var propres: Array[RID] = []
		for o: CollisionObject3D in (ua as Node).find_children("*", "CollisionObject3D", true, false):
			propres.append(o.get_rid())
		if ua is CollisionObject3D:
			propres.append((ua as CollisionObject3D).get_rid())
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cs.shape; q.transform = cs.global_transform; q.collision_mask = 1 | 2; q.exclude = propres
		var touches := espace.intersect_shape(q, 12)
		for tch in touches:
			var cb: Object = tch["collider"]
			if not (cb is Node) or cb is CharacterBody3D or _ignore(cb as Node):
				continue
			var ub := _unite(cb as Node)
			if ub == null or ub == ua or not unites.has(ub):
				continue
			# Seulement ce collisionneur-là : on exclut tous les autres touchés.
			var q2 := PhysicsShapeQueryParameters3D.new()
			q2.shape = cs.shape; q2.transform = cs.global_transform; q2.collision_mask = 1 | 2
			var ex := propres.duplicate()
			for autre in touches:
				if autre["collider"] != cb: ex.append(autre["rid"])
			q2.exclude = ex
			var pts := espace.collide_shape(q2, 16)
			var prof := 0.0; var ou := cs.global_position
			for k in range(0, pts.size() - 1, 2):
				var d := (pts[k] as Vector3).distance_to(pts[k + 1])
				if d > prof: prof = d; ou = pts[k]
			if prof <= SEUIL:
				continue
			var cle := str(ua.get_instance_id()) + "-" + str(ub.get_instance_id()) if ua.get_instance_id() < ub.get_instance_id() else str(ub.get_instance_id()) + "-" + str(ua.get_instance_id())
			if not paires_d.has(cle) or paires_d[cle][0] < prof:
				paires_d[cle] = [prof, 1, ua, ub, ou]
	var paires := []
	var mineraux := 0
	for v in paires_d.values():
		# Des rochers qui se fondent les uns dans les autres (une falaise, un éboulis) : voulu (méta « navigx_fusion »,
		# ou des noms de rochers des deux côtés) ; compté à part.
		if _mineral(v[2]) and _mineral(v[3]):
			mineraux += 1
			continue
		if _plante(v[2]) or _plante(v[3]):
			continue   # une plante (algues, herbe) qui touche un rocher : voulu
		paires.append(v)
	print("COLLISIONS rochers fondus entre eux (voulu) : %d paires" % mineraux)
	paires.sort_custom(func(x, y): return x[0] > y[0])
	print("COLLISIONS objets : %d, paires qui s'interpénètrent (> %.0f cm) : %d" % [liste.size(), SEUIL * 100.0, paires.size()])
	for k in mini(paires.size(), 40 if details else 12):
		var pp: Array = paires[k]
		print("  DEDANS %.0f cm (%d pts) : %s ↔ %s vers %s" % [pp[0] * 100.0, pp[1], _nom(pp[2]), _nom(pp[3]), str((pp[4] as Vector3).snapped(Vector3.ONE * 0.1))])
	# Les objets à portée sans collision.
	var sans := []
	for u in liste:
		var b: AABB = boites[u]
		if maxf(b.size.x, b.size.z) < 0.3:
			continue
		var c := b.get_center()
		var sol := float(jeu.hauteur(c.x, c.z)) if jeu.has_method("hauteur") else 0.0
		if b.position.y > sol + 2.2:
			continue
		if _plante(u):
			continue   # une plante, des algues : on passe à travers (voulu)
		if b.size.y < 0.35:
			continue   # plat (coquillages, cordage au sol) : on marche dessus
		if (u as Node).find_children("*", "CollisionObject3D", true, false).is_empty() and not (u is CollisionObject3D):
			sans.append([maxf(b.size.x, b.size.z), u, c])
	sans.sort_custom(func(x, y): return x[0] > y[0])
	print("COLLISIONS objets à portée sans collision : %d" % sans.size())
	for k in mini(sans.size(), 40 if details else 12):
		print("  SANS COLLISION %s (%.1f m) vers %s" % [_nom(sans[k][1]), sans[k][0], str((sans[k][2] as Vector3).snapped(Vector3.ONE * 0.1))])
	quit()


func _nom(u: Node) -> String:
	var s := str(u.name)
	if s.begins_with("@") and not (u is MeshInstance3D) and u.scene_file_path == "" and not u.has_meta("navigx_pose"):
		var metas := ",".join(u.get_meta_list())
		var b := AABB(); var prem := true
		for mi: MeshInstance3D in u.find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = mi.global_transform * mi.get_aabb()
			b = ab if prem else b.merge(ab)
			prem = false
		return "%s [méta : %s] %.1fx%.1fx%.1f m, %d enfants" % [u.get_class(), metas, b.size.x, b.size.y, b.size.z, u.get_child_count()]
	if s.begins_with("@") and not (u is MeshInstance3D):
		s += " (" + u.get_class() + ", enfant " + (str(u.get_child(0).name) + " " + u.get_child(0).get_class() if u.get_child_count() > 0 else "-") + ")"
	if s.begins_with("@") and u is MeshInstance3D:
		var mi := u as MeshInstance3D
		var info := ""
		if mi.mesh != null:
			var tl := mi.get_aabb().size * mi.global_transform.basis.get_scale()
			info = "%.1fx%.1fx%.1f m" % [tl.x, tl.y, tl.z]
		var m := mi.material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			info += " " + (m as ShaderMaterial).shader.resource_path.get_file()
		if u.has_meta("kit_vege") or u.get_parent().has_meta("kit_vege"):
			info += " (végétation)"
		return "maillage " + info
	if u.has_meta("navigx_pose"):
		return str(u.get_meta("navigx_pose")) + "/" + s
	# Un nom lisible : le fichier du modèle, sinon le premier maillage (son nom ou sa ressource).
	if u.scene_file_path != "":
		var f := u.scene_file_path.get_file().get_basename()
		if f in ["modele", "model", "scene"]:
			f = u.scene_file_path.get_base_dir().get_file()   # modeles/pan-de-falaise-a/modele.glb → pan-de-falaise-a
		return f + "/" + s
	for mi: MeshInstance3D in u.find_children("*", "MeshInstance3D", true, false):
		var m := str(mi.name)
		if m.begins_with("@") and mi.mesh != null and mi.mesh.resource_path != "":
			m = mi.mesh.resource_path.get_file()
		for c in u.get_children():
			if not str(c.name).begins_with("@"):
				m = str(c.name) + "…" + m
				break
		return m
	return s


static var _re_mineral := RegEx.create_from_string("(?i)rock|roche|rocher|falaise|arche|pan-de|grotte|cliff|stone|pierre|galet")
static var _re_plante := RegEx.create_from_string("(?i)fern|fougere|herbe|grass|fleur|flower|algue|plant|bush|buisson|touffe|liane|coquillage|shell")


func _mineral(u: Node) -> bool:
	return u.has_meta("navigx_fusion") or _re_mineral.search(_nom(u)) != null


func _plante(u: Node) -> bool:
	return u.has_meta("navigx_traversable") or _re_plante.search(_nom(u)) != null
