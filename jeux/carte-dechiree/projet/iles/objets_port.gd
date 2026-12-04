# Objets d'usage du port, du village et des maisons (objets_port.glb), posés d'après objets_pose.json.
# Le même fichier sert au contrôle dans Blender (outils/blender/kit/verif_pose.py).
class_name ObjetsPort
extends Node3D

const LANTERNE := Color(1.0, 0.7, 0.36)
const PENCHE := {"maison_longue": [0.6, 0.9], "maison_ell": [1.6, 0.4], "maison_etage": [-2.2, 0.5], "maison_trapue": [2.0, -0.8]}
var poses: Array[Dictionary] = []
var _modele: Node3D
var _cache := {}


static func poser(ile: Node3D) -> ObjetsPort:
	var o := ObjetsPort.new(); o.name = "Objets"; ile.add_child(o)
	o._tout(ile)
	return o


func _tout(ile: Node3D) -> void:
	_modele = (load("res://modeles/kit/objets_port.glb") as PackedScene).instantiate()
	KitPeinture.appliquer(_modele, _cache)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://iles/objets_pose.json"))
	for lieu: String in d:
		for l: Array in d[lieu]:
			var rz := deg_to_rad(float(l[4]))
			var t := Transform3D(Basis(Vector3.UP, rz), Vector3(float(l[1]), float(l[3]), -float(l[2])))
			match lieu:
				"quai": t = ile.port.global_transform * Transform3D(t.basis, t.origin + Vector3(0, 1.8, 0))
				"sol": t = _au_sol(ile, l, rz)
				_:
					var b: KitBatiment = ile.batiments.filter(func(q: KitBatiment) -> bool: return q.nom_modele == lieu)[0]
					if float(l[5]) > 0.0:      # pendu au mur : prend le penchement du mur
						var p: Array = PENCHE[lieu]
						t.basis = Basis(Vector3.RIGHT, Vector3(tan(deg_to_rad(p[0])), 1, -tan(deg_to_rad(p[1]))), Vector3.BACK) * t.basis
					t = b.global_transform * t
			_un(l[0], t, lieu)
	_modele.queue_free()


## Suit la pente du sol sous l'objet ; les poteaux restent droits et s'enfoncent.
func _au_sol(ile: Node3D, l: Array, rz: float) -> Transform3D:
	var x := float(l[1]); var z := float(l[2])
	var m := _modele.find_child(String(l[0]), true, false) as MeshInstance3D
	var bo := m.mesh.get_aabb(); var b := Basis(Vector3.UP, rz)
	var h := func(dx: float, dz: float) -> float:
		var q := b * Vector3(dx, 0, dz)
		return ile.sol_vite(x + q.x, z + q.z)
	var x0 := bo.position.x * 0.7; var x1 := bo.end.x * 0.7; var z0 := bo.position.z * 0.7; var z1 := bo.end.z * 0.7
	if String(l[0]) in ["obj_linge", "obj_filet_seche", "obj_lanterne", "obj_bouees"]:
		return Transform3D(b, Vector3(x, minf(minf(h.call(x0, 0.0), h.call(x1, 0.0)), h.call(0.0, 0.0)) - 0.05, z))
	var pente_x: float = (h.call(x1, 0.0) - h.call(x0, 0.0)) / maxf(x1 - x0, 0.1)
	var pente_z: float = (h.call(0.0, z1) - h.call(0.0, z0)) / maxf(z1 - z0, 0.1)
	var haut := Vector3(-pente_x, 1.0, -pente_z).normalized()
	var ax := (Vector3.RIGHT - haut * haut.x).normalized()
	return Transform3D(b * Basis(ax, haut, ax.cross(haut)), Vector3(x, h.call(0.0, 0.0) - 0.02 + float(l[3]), z))


func _un(nom: String, t: Transform3D, lieu: String) -> void:
	var src := _modele.find_child(nom, true, false) as MeshInstance3D
	if src == null:
		push_error("objet absent du modèle : " + nom)
		return
	var mi := MeshInstance3D.new(); mi.name = nom; mi.mesh = src.mesh
	for s in src.mesh.get_surface_count(): mi.set_surface_override_material(s, src.get_surface_override_material(s))
	mi.set_meta("navigx_garder", true)
	mi.visibility_range_end = 25.0 + 30.0 * src.mesh.get_aabb().size.length(); mi.visibility_range_end_margin = 4.0      # petit : on ne le voit plus de loin
	if lieu.begins_with("maison"): mi.visibility_range_end = minf(mi.visibility_range_end, 40.0)
	add_child(mi); mi.global_transform = t
	var col := _modele.find_child(nom + "_collision", true, false) as MeshInstance3D
	if col != null and col.mesh != null and col.mesh.get_surface_count() > 0:
		var cs := CollisionShape3D.new(); cs.shape = col.mesh.create_trimesh_shape()
		var sb := StaticBody3D.new(); sb.name = "corps"; sb.add_child(cs); mi.add_child(sb); sb.set_meta("navigx_solide", 1.0)
	if nom in ["obj_lanterne", "obj_lampe"]:
		var o := OmniLight3D.new(); o.light_color = LANTERNE; o.omni_attenuation = 1.3
		var dehors := nom == "obj_lanterne"
		o.light_energy = 1.1 if dehors else 0.7; o.omni_range = 7.0 if dehors else 4.0
		o.distance_fade_enabled = true; o.distance_fade_begin = 45.0 if dehors else 20.0; o.distance_fade_length = 10.0
		mi.add_child(o); o.position = Vector3(0.52, 2.2, 0) if dehors else Vector3(0, 0.16, 0)
	poses.append({"nom": nom, "lieu": lieu, "noeud": mi})
