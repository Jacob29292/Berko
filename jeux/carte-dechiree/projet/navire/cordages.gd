# Cordages courants du navire (drisses, écoutes, drosses, chaîne d'ancre, palans du canot), recalculés à chaque image
# entre leurs points d'attache. Même principe que les cordes de Rare (SIGGRAPH 2018) : on ne modélise pas la corde, on
# exporte ses points d'attache (vides « corde_* » dans le .glb) et on redessine une chaînette entre eux.
# La liste des cordes vient des extras glTF du nœud « navire » : corde_dyn_<nom> = "socket_a,socket_b,...".
class_name Cordages
extends MeshInstance3D

const COTES := 5            # côtés du tube
const PAS := 0.5            # longueur d'un segment (m)
var cordes: Array = []      # [nom, rayon, mou, [Node3D]]
var _mat_corde: StandardMaterial3D
var _mat_chaine: StandardMaterial3D


## Met chaque pièce dans son état au repos (extras glTF « etat_initial » : visible / cache) : les panneaux troués,
## les éclats des mâts et les haubans du bord sous le vent sont cachés au départ.
static func etat_initial(n: Node) -> int:
	var caches := 0
	var ex = n.get_meta("extras", {})
	if n is Node3D and typeof(ex) == TYPE_DICTIONARY and ex.get("etat_initial", "") == "cache":
		(n as Node3D).visible = false
		caches += 1
	for c in n.get_children():
		caches += etat_initial(c)
	return caches


static func installer(modele: Node) -> Cordages:
	print("ÉTAT INITIAL : %d pièces cachées" % etat_initial(modele))
	var navire := modele.find_child("navire", true, false)
	if navire == null:
		return null
	var c := Cordages.new()
	c.name = "Cordages"
	c.top_level = true            # coordonnées monde : les points d'attache sont lus en monde
	modele.add_child(c)
	var extras: Dictionary = navire.get_meta("extras", {})
	for cle in extras:
		if not String(cle).begins_with("corde_dyn_"):
			continue
		var nom := String(cle).substr(10)
		var pts: Array = []
		for s in String(extras[cle]).split(","):
			var n := navire.find_child("corde_" + s, true, false)
			if n: pts.append(n)
		if pts.size() >= 2:
			var chaine := nom == "chaine"
			c.cordes.append([nom, 0.035 if chaine else 0.02, 0.004 if chaine else 0.012, pts])
	c._mat_corde = StandardMaterial3D.new(); c._mat_corde.albedo_color = Color("5A4A36"); c._mat_corde.roughness = 0.9
	c._mat_chaine = StandardMaterial3D.new(); c._mat_chaine.albedo_color = Color("3A3D40"); c._mat_chaine.metallic = 0.6
	c._mat_corde.cull_mode = BaseMaterial3D.CULL_DISABLED; c._mat_chaine.cull_mode = BaseMaterial3D.CULL_DISABLED
	print("CORDAGES : %d cordes courantes" % c.cordes.size())
	return c


## Chaînette approchée : la corde pend d'un mou proportionnel à sa longueur, surtout quand elle est horizontale.
func _chainette(a: Vector3, b: Vector3, mou: float) -> PackedVector3Array:
	var l := a.distance_to(b)
	var n := maxi(2, int(ceil(l / PAS)))
	var horiz := 1.0 - absf((b - a).normalized().y)
	var f := (mou * l + 0.01) * (0.3 + 0.7 * horiz)
	var r := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		r.append(a.lerp(b, t) + Vector3.DOWN * 4.0 * f * t * (1.0 - t))
	return r


func _process(_d: float) -> void:
	var am := ArrayMesh.new()
	for c in cordes:
		var pts := PackedVector3Array()
		var noeuds: Array = c[3]
		for i in noeuds.size() - 1:
			var seg := _chainette((noeuds[i] as Node3D).global_position, (noeuds[i + 1] as Node3D).global_position, c[2])
			if pts.size() > 0:
				seg.remove_at(0)
			pts.append_array(seg)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rayon: float = c[1]
		for i in pts.size() - 1:
			var a := pts[i]; var b := pts[i + 1]
			var d := (b - a).normalized()
			var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
			var v := d.cross(u)
			for k in COTES:
				var a0 := TAU * k / COTES; var a1 := TAU * (k + 1) / COTES
				var o0 := (u * cos(a0) + v * sin(a0)) * rayon
				var o1 := (u * cos(a1) + v * sin(a1)) * rayon
				st.set_normal(o0.normalized()); st.add_vertex(a + o0)
				st.set_normal(o1.normalized()); st.add_vertex(b + o1)
				st.set_normal(o0.normalized()); st.add_vertex(b + o0)
				st.set_normal(o0.normalized()); st.add_vertex(a + o0)
				st.set_normal(o1.normalized()); st.add_vertex(a + o1)
				st.set_normal(o1.normalized()); st.add_vertex(b + o1)
		st.set_material(_mat_chaine if c[0] == "chaine" else _mat_corde)
		st.commit(am)
	mesh = am
