# Un bâtiment du kit posé dans le monde : peinture, collisions, porte ou dalle mobile (extras du glb), et bascule LOD.
#   var b := KitBatiment.poser(self, "phare_complet", position, rotation_y)
#   b.mobiles : [{noeud, type, axe, course, ouvert}] ; b.actionner(k) ouvre ou ferme
class_name KitBatiment
extends Node3D

const DISTANCE_LOD := 110.0      # mesurée du bord du bâtiment (visibility_range part du centre : on ajoute le rayon)
const DISTANCE_DEDANS := 22.0

var nom_modele := ""
var mobiles: Array[Dictionary] = []
var morceaux: Array[Node3D] = []
var _rideau: Array = []


static func poser(parent: Node, nom: String, pos: Vector3, rot_y := 0.0) -> KitBatiment:
	var b := KitBatiment.new(); b.nom_modele = nom; b.name = nom.capitalize().replace(" ", "")
	parent.add_child(b)
	b.position = pos; b.rotation.y = rot_y
	b._construire()
	return b


func _construire() -> void:
	var n := (load("res://modeles/kit/%s.glb" % nom_modele) as PackedScene).instantiate() as Node3D
	add_child(n)
	KitPeinture.appliquer(n)
	var plein := n.find_child(nom_modele, true, false) as MeshInstance3D
	var r := plein.mesh.get_aabb().size.length() * 0.5 + DISTANCE_LOD
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var nom := String(mi.name)
		mi.set_meta("navigx_garder", true)
		if nom == nom_modele or nom == nom_modele + "_lod1":
			if nom == nom_modele:
				mi.visibility_range_end = r; mi.visibility_range_end_margin = 3.0
			else:
				mi.custom_aabb = plein.mesh.get_aabb()      # même centre que le détail : les deux basculent ensemble
				mi.visibility_range_begin = r; mi.visibility_range_begin_margin = 3.0
		elif nom == nom_modele + "_dedans":      # murs intérieurs, meubles, poutres : seulement de près
			mi.custom_aabb = plein.mesh.get_aabb()
			mi.visibility_range_end = r - DISTANCE_LOD + DISTANCE_DEDANS; mi.visibility_range_end_margin = 3.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nom == nom_modele + "_decor":      # plantes, filets
			mi.custom_aabb = plein.mesh.get_aabb()
			mi.visibility_range_end = r - 8.0; mi.visibility_range_end_margin = 3.0
		elif nom.ends_with("_collision"):
			mi.visible = false
			var forme := mi.mesh.create_trimesh_shape(); forme.backface_collision = true
			var cs := CollisionShape3D.new(); cs.shape = forme
			var corps: PhysicsBody3D = StaticBody3D.new()
			if nom != nom_modele + "_collision":
				var a := AnimatableBody3D.new(); a.sync_to_physics = false; corps = a
			corps.add_child(cs); mi.add_child(corps)
			corps.set_meta("navigx_solide", 1.0)
		elif nom.begins_with("carte_morceau"):
			morceaux.append(mi)
			for c in mi.get_children():      # un objet qu'on ramasse, pas un mur
				c.queue_free()
		var ex: Dictionary = mi.get_meta("extras", {})
		if ex.has("charniere_axe"):
			mobiles.append({"noeud": mi, "type": "porte", "course": deg_to_rad(float(ex["butee_deg"])), "charniere": Vector3(ex["charniere_axe"][0], ex["charniere_axe"][1], ex["charniere_axe"][2]).normalized(), "base": mi.transform, "ouvert": false})
		elif ex.has("glisse_axe"):
			var g: Array = ex["glisse_axe"]
			mobiles.append({"noeud": mi, "type": "dalle", "axe": Vector3(g[0], g[1], g[2]), "course": float(ex["course_m"]), "base": mi.transform, "ouvert": false})


func actionner(k: int, duree := 1.0) -> void:
	var m := mobiles[k]
	m["ouvert"] = not m["ouvert"]
	var cible := 1.0 if m["ouvert"] else 0.0
	if duree <= 0.0:
		placer(k, cible)
		return
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	t.tween_method(func(v: float) -> void: placer(k, v), 1.0 - cible, cible, duree * (2.5 if m["type"] == "dalle" else 1.0))


func placer(k: int, v: float) -> void:
	var m := mobiles[k]
	var n: Node3D = m["noeud"]; var b: Transform3D = m["base"]
	if m["type"] == "porte":
		n.transform = Transform3D(b.basis * Basis(m["charniere"], -m["course"] * v), b.origin)
	else:
		n.transform = b.translated(m["axe"] * float(m["course"]) * v)


## Le mobile le plus proche (porte ou dalle), ou -1.
func mobile_proche(p: Vector3, portee: float) -> int:
	var mieux := -1; var dm := portee
	for k in mobiles.size():
		var mi: MeshInstance3D = mobiles[k]["noeud"]
		var d := mi.global_transform.affine_inverse() * p
		var bo := mi.mesh.get_aabb()
		var q := d.clamp(bo.position, bo.end)
		if d.distance_to(q) < dm:
			dm = d.distance_to(q); mieux = k
	return mieux
