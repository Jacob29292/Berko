extends SceneTree
# Vérifie le placement des objets de l'île (outil de développement).
#   godot --headless --path . -s res://outils/verif_placement.gd
# - FLOTTE : le dessous de l'objet est au-dessus du sol plus bas que lui sur son emprise (on voit du vide dessous).
# - CHEVAUCHE : deux objets « solides » (rochers, palmiers, caisses, tonneaux, cabane, phare, coffres) se rentrent dedans.
# - COFFRE / CRABE : un coffre ou un crabe dans l'eau, dans un rocher ou sur le sentier.
var n := 0
var jeu: Node3D
const SOLIDES := ["rocher", "palmier", "caisse", "tonneau", "coffre"]


func _initialize() -> void:
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _boite_monde(o: Node3D) -> AABB:
	var b := AABB(); var premier := true
	for mi in o.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var a: AABB = m.global_transform * m.mesh.get_aabb()
		b = a if premier else b.merge(a); premier = false
	return b


func _process(_d: float) -> bool:
	n += 1
	if n < 5:
		return false
	var objets: Array[Node3D] = []
	for c in jeu.get_children():
		if c is Node3D and c.has_meta("pose"):
			objets.append(c)
	var flotte := []
	for o in objets:
		var b := _boite_monde(o)
		if b.size == Vector3.ZERO:
			continue
		if o.has_meta("sur_quai") or o.has_meta("dans_grotte"):
			continue   # posés sur le quai ou sur le sol de la grotte (pas sur le relief)
		# Emprise : le cœur de l'objet (pas les feuilles qui débordent) ; pour un palmier, juste le pied du tronc.
		var plus_bas := INF
		var pied: bool = o.get_meta("dispo_type", "") == "palmier"
		for i in 5:
			for k in 5:
				var x := lerpf(b.position.x + b.size.x * 0.25, b.end.x - b.size.x * 0.25, i / 4.0)
				var z := lerpf(b.position.z + b.size.z * 0.25, b.end.z - b.size.z * 0.25, k / 4.0)
				if pied:
					x = o.global_position.x + (i - 2) * 0.15
					z = o.global_position.z + (k - 2) * 0.15
				plus_bas = minf(plus_bas, jeu.hauteur(x, z))
		var vide := b.position.y - maxf(plus_bas, 0.0 if plus_bas < 0.0 else plus_bas)
		if vide > 0.12:
			flotte.append("%s en (%.1f, %.1f) : %.2f m de vide" % [o.get_meta("pose"), o.global_position.x, o.global_position.z, vide])
	var solides: Array = objets.filter(func(o): return o.get_meta("dispo_type", "") in SOLIDES or str(o.get_meta("pose")) in ["phare", "cabane"])
	var chev := []
	for i in solides.size():
		var a: Node3D = solides[i]
		var ba := _boite_monde(a)
		var ra: float = 0.35 if a.get_meta("dispo_type", "") == "palmier" else minf(ba.size.x, ba.size.z) * 0.3
		for j in range(i + 1, solides.size()):
			var c: Node3D = solides[j]
			var bc := _boite_monde(c)
			var rc: float = 0.35 if c.get_meta("dispo_type", "") == "palmier" else minf(bc.size.x, bc.size.z) * 0.3
			var d := Vector2(a.global_position.x - c.global_position.x, a.global_position.z - c.global_position.z).length()
			if d < (ra + rc) * 0.9 and ba.intersects(bc):
				chev.append("%s (%.1f, %.1f) et %s (%.1f, %.1f) : %.2f m entre eux, il faudrait %.2f" % [a.get_meta("pose"), a.global_position.x, a.global_position.z, c.get_meta("pose"), c.global_position.x, c.global_position.z, d, (ra + rc) * 0.9])
	var autres := []
	for c in jeu.get_tree().get_nodes_in_group("coffres"):
		var p: Vector3 = c.global_position
		if jeu.hauteur(p.x, p.z) < 0.05 and not c.has_meta("sur_quai"): autres.append("coffre dans l'eau en (%.1f, %.1f)" % [p.x, p.z])
	for c in jeu.get_tree().get_nodes_in_group("crabes"):
		var p: Vector3 = c.global_position
		if jeu.hauteur(p.x, p.z) < -0.2: autres.append("crabe dans l'eau en (%.1f, %.1f)" % [p.x, p.z])
		for o in solides:
			if o.get_meta("dispo_type", "") == "rocher" and Vector2(p.x - o.global_position.x, p.z - o.global_position.z).length() < minf(_boite_monde(o).size.x, _boite_monde(o).size.z) * 0.3:
				autres.append("crabe dans un rocher en (%.1f, %.1f)" % [p.x, p.z])
	# Rien ne doit pousser ni être posé dans un bâtiment (ni à moins d'1 m de ses murs) : végétation, rochers, touffes.
	var dedans := []
	for o in objets:
		var pose := str(o.get_meta("pose"))
		if pose in ["phare", "cabane", "coffre"] or o.get_meta("dispo_type", "") == "batiment":
			continue
		if jeu.sous_batiment(o.global_position, 1.0):
			dedans.append("%s en (%.1f, %.1f)" % [pose, o.global_position.x, o.global_position.z])
	var touffes := 0
	for mmi in jeu.find_children("*", "MultiMeshInstance3D", true, false):
		if mmi.has_meta("navigx_vie"):
			continue   # lucioles et papillons (kit NavigxVie) : ils volent, ce ne sont pas des touffes
		var mm: MultiMesh = (mmi as MultiMeshInstance3D).multimesh
		for k in mm.instance_count:
			var t: Vector3 = (mmi as Node3D).global_transform * mm.get_instance_transform(k).origin
			if jeu.sous_batiment(t, 1.0):
				touffes += 1
	print("VERIF dans un bâtiment : %d objets, %d touffes d'herbe" % [dedans.size(), touffes])
	for d in dedans: print("  DANS UN BÂTIMENT ", d)
	print("VERIF objets posés : %d, solides : %d" % [objets.size(), solides.size()])
	print("VERIF flottent : %d" % flotte.size())
	for f in flotte: print("  FLOTTE ", f)
	print("VERIF chevauchements : %d" % chev.size())
	for c in chev: print("  CHEVAUCHE ", c)
	print("VERIF coffres et crabes mal placés : %d" % autres.size())
	for a in autres: print("  MAL PLACÉ ", a)
	return true
