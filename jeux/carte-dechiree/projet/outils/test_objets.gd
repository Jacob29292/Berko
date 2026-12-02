# Sans fenêtre : les objets posés dehors (quai, plage, village) ne sont ni dans un mur, ni dans un rocher, ni l'un dans l'autre,
# ni en l'air, ni sur un chemin.
#   godot --headless --fixed-fps 60 --path . --script res://outils/test_objets.gd
extends SceneTree


func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	var ile: Node3D = (load("res://iles/enez_hir.tscn") as PackedScene).instantiate()
	get_root().add_child(ile)
	ile.joueur.global_position = Vector3(0, 60, 0)
	for i in 10: await physics_frame
	var esp := ile.get_world_3d().direct_space_state
	var err := 0; var vus := 0
	for p: Dictionary in ile.objets.poses:
		if p["lieu"] not in ["quai", "sol"]: continue
		vus += 1
		var mi: MeshInstance3D = p["noeud"]; var bo := mi.mesh.get_aabb(); var t := mi.global_transform
		var pos := t.origin
		# en l'air ou enterré : sous les quatre coins resserrés du bas
		for q: Vector2 in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
			if p["nom"] in ["obj_linge", "obj_filet_seche", "obj_lanterne", "obj_bouees"]: break
			var bas := t * Vector3(bo.position.x + bo.size.x * q.x, maxf(bo.position.y, 0.0), bo.position.z + bo.size.z * q.y)
			var r := PhysicsRayQueryParameters3D.create(bas + Vector3.UP * 0.5, bas + Vector3.DOWN * 2.0)
			if mi.has_node("corps"): r.exclude = [(mi.get_node("corps") as CollisionObject3D).get_rid()]
			var c := esp.intersect_ray(r)
			var jeu: float = 9.0 if c.is_empty() else bas.y - c["position"].y
			if pos.y > 2.0 and p["nom"] == "obj_caisse": break      # caisse empilée, à cheval sur deux autres
			if jeu > 0.12 or jeu < -0.2:
				err += 1; print("ECHEC hauteur %s %s : %.2f m" % [p["nom"], pos, jeu]); break
		# dans autre chose
		var corps: CollisionObject3D = mi.get_node_or_null("corps")
		var f := BoxShape3D.new(); f.size = (bo.size - Vector3(0.3, 0.3, 0.3)).max(Vector3.ONE * 0.05)
		if p["nom"] in ["obj_lanterne", "obj_linge", "obj_filet_seche"]: f.size.z = 0.2
		if p["nom"] == "obj_lanterne": f.size.x = 0.2
		var rq := PhysicsShapeQueryParameters3D.new(); rq.shape = f
		var centre := bo.get_center()
		if p["nom"] == "obj_lanterne": centre = Vector3(0, 1.4, 0)
		rq.transform = t * Transform3D(Basis.IDENTITY, centre + Vector3(0, 0.12, 0))
		if corps: rq.exclude = [corps.get_rid()]
		for h: Dictionary in esp.intersect_shape(rq, 4):
			var n := h["collider"] as Node
			if n.name == "SolCollision": continue
			if p["nom"] == "obj_caisse" and String(n.get_parent().name).begins_with("obj_caisse"): continue      # caisses empilées
			err += 1; print("ECHEC dans autre chose : %s %s / %s" % [p["nom"], pos, str(n.get_path()).right(50)])
		if p["lieu"] == "sol":
			var dch: float = ile._dist_chemin(pos.x, pos.z) - minf(bo.size.x, bo.size.z) * 0.5
			if dch < 1.6: err += 1; print("ECHEC sur le chemin : %s %s à %.1f m" % [p["nom"], pos, dch])
			if pos.y < 0.15: err += 1; print("ECHEC dans l'eau : %s %s" % [p["nom"], pos])
	print("OBJETS dehors : %d" % vus)
	print("RESULTAT %s (%d erreurs)" % ["OK" if err == 0 else "ECHEC", err])
	quit(0 if err == 0 else 1)
