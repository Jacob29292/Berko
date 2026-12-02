# Kit Navigx — réparations automatiques des collisions d'une scène, une fois tout posé (ce que mesure
# navigx_test_collisions.gd) :
#   NavigxReparer.collisions_manquantes(self)          # chaque objet visible à portée reçoit une forme de collision
#   NavigxReparer.decoincer(self, ["tonneau", "caisse"]) # les petits objets mobiles qui entrent dans un autre sont décalés
# Exceptions : méta « navigx_traversable », plantes (herbe, fougères, algues, coquillages), méta « navigx_vie ».
class_name NavigxReparer
extends RefCounted

static var _re_passe := RegEx.create_from_string("(?i)fern|fougere|herbe|grass|fleur|flower|algue|plant|bush|buisson|touffe|liane|coquillage|shell")


static func _unites(jeu: Node) -> Dictionary:
	var unites := {}
	for mi: MeshInstance3D in jeu.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null or absf(mi.global_transform.basis.determinant()) < 1e-6:
			continue
		var p: Node = mi
		var u: Node = null
		var passe := false
		while p != null and p != jeu:
			if p.has_meta("navigx_vie") or p.has_meta("navigx_traversable") or p is CharacterBody3D or p.name in ["SolIle", "Lointain", "Ocean", "Mer", "Ciel"]:
				passe = true
			if p.has_meta("navigx_pose"):
				u = p
			if p.get_parent() == jeu and u == null:
				u = p
			p = p.get_parent()
		if passe or u == null:
			continue
		if mi.material_override is ShaderMaterial:
			var sh := (mi.material_override as ShaderMaterial).shader
			if sh != null and (sh.resource_path.contains("ocean") or sh.resource_path.contains("navigx_sol") or sh.resource_path.contains("riviere")):
				continue
		if not unites.has(u): unites[u] = []
		unites[u].append(mi)
	return unites


static func _nom(u: Node) -> String:
	var s := str(u.name)
	if u.scene_file_path != "":
		s = u.scene_file_path.get_base_dir().get_file() + "/" + u.scene_file_path.get_file()
	for mi: MeshInstance3D in u.find_children("*", "MeshInstance3D", true, false):
		s += " " + str(mi.name)
		break
	for c in u.get_children():
		s += " " + str(c.name)
	return s


## Chaque objet visible, à portée du joueur (le bas à moins de 2,2 m du sol), plus haut que 35 cm, sans collision,
## reçoit une forme : la vraie forme (triangles) pour les grands (rochers, entrée de grotte), une boîte un peu rentrée
## pour les petits (seau, lanterne, bouée). Renvoie le nombre d'objets réparés.
static func collisions_manquantes(jeu: Node3D) -> int:
	var nb := 0
	var unites := _unites(jeu)
	for u in unites:
		if _re_passe.search(_nom(u)) != null:
			continue
		if not (u as Node).find_children("*", "CollisionObject3D", true, false).is_empty() or u is CollisionObject3D:
			continue
		var b := AABB(); var premiere := true
		for mi: MeshInstance3D in unites[u]:
			var ab: AABB = mi.global_transform * mi.get_aabb()
			b = ab if premiere else b.merge(ab)
			premiere = false
		var c := b.get_center()
		var sol := float(jeu.call("hauteur", c.x, c.z)) if jeu.has_method("hauteur") else -INF
		if b.size.y < 0.35 or maxf(b.size.x, b.size.z) < 0.25 or b.position.y > sol + 2.2:
			continue
		var sb := StaticBody3D.new(); sb.name = "CollisionAjoutee"
		(u as Node).add_child(sb)
		sb.global_transform = Transform3D()
		if maxf(b.size.x, maxf(b.size.y, b.size.z)) > 2.0:
			for mi: MeshInstance3D in unites[u]:
				var f := CollisionShape3D.new(); f.shape = mi.mesh.create_trimesh_shape()
				sb.add_child(f); f.global_transform = mi.global_transform
		else:
			var f := CollisionShape3D.new(); var bx := BoxShape3D.new()
			bx.size = b.size * Vector3(0.85, 0.95, 0.85)
			f.shape = bx
			sb.add_child(f); f.global_position = c
		sb.set_meta("navigx_ajoute", true)
		nb += 1
	return nb


static var _re_mineral := RegEx.create_from_string("(?i)rock|roche|rocher|falaise|arche|pan-de|grotte|cliff|stone|pierre|galet")


static func _unite_de(jeu: Node, n: Node) -> Node:
	var p := n
	var pose: Node = null
	while p != null and p != jeu:
		if p.has_meta("navigx_pose"):
			pose = p
		if p.get_parent() == jeu:
			return pose if pose != null else p
		p = p.get_parent()
	return pose


static func _vegetal(u: Node) -> bool:
	return u.has_meta("kit_vege") or _re_passe.search(_nom(u)) != null


## Les objets mobiles (noms qui contiennent un des mots) qui entrent de plus de 3 cm dans un autre objet solide (pas
## le sol) sont re-posés au plus près : d'abord un peu plus haut (sortir d'un plancher), puis à plat, jusqu'à 2,5 m.
## Des rochers entre eux, des plantes entre elles : voulu, pas compté. Renvoie le nombre d'objets déplacés.
static func decoincer(jeu: Node3D, mots: Array, garder: Array = []) -> int:
	var esp := jeu.get_world_3d().direct_space_state
	var unites := _unites(jeu)
	var bouges := 0
	for u in unites:
		var nom := _nom(u).to_lower()
		var mobile := false
		for m in mots:
			if nom.contains(String(m).to_lower()):
				mobile = true
		if mots.has("palmier") and u.has_meta("kit_vege"):
			mobile = true
		if not mobile or garder.has(u) or not (u is Node3D):
			continue
		var mineral := _re_mineral.search(_nom(u)) != null
		var vegetal := _vegetal(u)
		var propres: Array[RID] = []
		for o: CollisionObject3D in (u as Node).find_children("*", "CollisionObject3D", true, false):
			propres.append(o.get_rid())
		var essais := []
		for f: CollisionShape3D in (u as Node).find_children("*", "CollisionShape3D", true, false):
			if f.shape != null and not (f.shape is ConcavePolygonShape3D):
				essais.append([f.shape, f.global_transform])
		if essais.is_empty():
			var b := AABB(); var premiere := true
			for mi: MeshInstance3D in unites[u]:
				var ab: AABB = mi.global_transform * mi.get_aabb()
				b = ab if premiere else b.merge(ab)
				premiere = false
			var bx := BoxShape3D.new(); bx.size = b.size * 0.9
			essais.append([bx, Transform3D(Basis(), b.get_center())])
		var profond := func(decalage: Vector3) -> float:
			var pire := 0.0
			for e in essais:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = e[0]; q.transform = (e[1] as Transform3D).translated(decalage); q.collision_mask = 1 | 2; q.exclude = propres
				var touches := esp.intersect_shape(q, 12)
				for tch in touches:
					var o: Object = tch["collider"]
					if not (o is Node) or o is CharacterBody3D or (o as Node).get_parent() == jeu:
						continue   # (le sol, les limites du monde)
					var uo := _unite_de(jeu, o as Node)
					if uo == null or uo == u or not unites.has(uo):
						continue
					if (mineral and _re_mineral.search(_nom(uo)) != null) or (vegetal and _vegetal(uo)) or _re_passe.search(_nom(uo)) != null:
						continue
					var q2 := PhysicsShapeQueryParameters3D.new()
					q2.shape = e[0]; q2.transform = q.transform; q2.collision_mask = 1 | 2
					var ex := propres.duplicate()
					for autre in touches:
						if autre["collider"] != o: ex.append(autre["rid"])
					q2.exclude = ex
					var pts := esp.collide_shape(q2, 8)
					for k in range(0, pts.size() - 1, 2):
						pire = maxf(pire, (pts[k] as Vector3).distance_to(pts[k + 1]))
			return pire
		if float(profond.call(Vector3.ZERO)) <= 0.025:
			continue
		var essais_d: Array[Vector3] = []
		for hy: float in [0.04, 0.08, 0.14, 0.22, 0.32]:
			essais_d.append(Vector3(0, hy, 0))
		for r: float in [0.15, 0.3, 0.45, 0.6, 0.8, 1.0, 1.3, 1.6, 2.0, 2.5]:
			for k in 16:
				var a := k * TAU / 16.0
				essais_d.append(Vector3(cos(a), 0, sin(a)) * r)
		for d in essais_d:
			if float(profond.call(d)) <= 0.015:
				(u as Node3D).global_position += d
				bouges += 1
				break
	return bouges
