# Kit Navigx — l'interface DANS le monde (pas de barres ni de chiffres à l'écran ; venue de « L'île du phare ») :
#  - une indication peinte près de l'objet (« E  ouvrir ») : texte crème au contour brun, en fondu, toujours lisible,
#    et jamais plus haute que taille_max (6 % de l'écran par défaut) :
#      var ind := NavigxMonde.indication(self)                  # une fois (enfant du joueur)
#      NavigxMonde.montrer(ind, "E  ouvrir", position, delta)   # chaque image ; texte "" = elle s'efface
#  - un objet trouvé qui s'envole en arc vers le personnage (un éclat vers sa ceinture) :
#      NavigxMonde.envoler(self, objet_a_copier, depart, cible, func(): objet.visible = true)
#  - NavigxMonde.cristal(hauteur, rayon) : le maillage d'un petit cristal (éclat, gemme).
# La santé se lit sur le personnage : voir NavigxVivant (blessure) ; une lampe tenue peut faiblir avec la vie.
class_name NavigxMonde
extends RefCounted

const CREME := Color(0.96, 0.89, 0.72)
const BRUN := Color(0.24, 0.14, 0.07)


static func indication(parent: Node, taille_police := 64) -> Label3D:
	var l := Label3D.new()
	l.name = "IndicationPeinte"
	l.add_to_group("navigx_indication")    # le test caméra du kit vérifie sa taille
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var ui := parent.get_node_or_null("/root/NavigxUI")
	if ui != null and ui.police_texte != null:
		l.font = ui.police_texte
	l.font_size = taille_police
	l.pixel_size = 0.0042
	l.no_depth_test = true      # toujours lisible, même si un rocher passe devant
	l.render_priority = 5
	l.outline_size = 18
	l.modulate = Color(CREME, 0.0)
	l.outline_modulate = Color(BRUN, 0.0)
	l.top_level = true
	l.visible = false
	l.set_meta("taille_max", 0.06)
	parent.add_child(l)
	return l


## À chaque image. texte "" : l'indication s'efface en fondu. taille_max : part de la hauteur de l'écran.
static func montrer(l: Label3D, texte: String, ou: Vector3, delta: float, taille_max := 0.06) -> void:
	if texte != "":
		l.text = texte
		l.global_position = ou + Vector3(0, 0.04 * sin(Time.get_ticks_msec() * 0.002), 0)
		var cam := l.get_viewport().get_camera_3d()
		if cam != null:
			var dcam := maxf(0.3, cam.global_position.distance_to(l.global_position))
			var haut_ecran := 2.0 * dcam * tan(deg_to_rad(cam.fov) / 2.0)
			l.pixel_size = minf(0.0042, taille_max * haut_ecran / float(l.font_size))
	var cible := 1.0 if texte != "" else 0.0
	var al := lerpf(l.modulate.a, cible, 1.0 - exp(-6.0 * delta))
	l.modulate.a = al
	l.outline_modulate.a = al
	l.visible = al > 0.01


## Un objet (copie de « modele ») jaillit de « depart » et vole en arc jusqu'à « cible » (un nœud qui peut bouger),
## avec sa lueur ; à l'arrivée il disparaît et « fini » est appelé (montrer l'objet à sa place).
static func envoler(parent: Node, modele: MeshInstance3D, depart: Vector3, cible: Node3D, fini: Callable, couleur := Color(0.55, 0.82, 1.0)) -> void:
	var vol := MeshInstance3D.new()
	vol.mesh = modele.mesh
	vol.material_override = modele.material_override.duplicate() if modele.material_override != null else null
	if vol.material_override is StandardMaterial3D:
		(vol.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0
	vol.top_level = true
	parent.add_child(vol)
	var lv := OmniLight3D.new(); lv.light_color = couleur; lv.light_energy = 1.6; lv.omni_range = 3.0
	vol.add_child(lv)
	vol.global_position = depart
	vol.scale = Vector3.ONE * 2.2
	var vole := func(u: float) -> void:
		var arrivee := cible.global_position
		var sommet := (depart + arrivee) / 2.0 + Vector3(0, 1.6, 0)
		var a1 := depart.lerp(sommet, u); var a2 := sommet.lerp(arrivee, u)
		vol.global_position = a1.lerp(a2, u)
		vol.rotation.y = u * 9.0
		vol.scale = Vector3.ONE * lerpf(2.2, 1.0, u)
	var tv := parent.create_tween()
	tv.tween_interval(0.35)
	tv.tween_method(vole, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tv.tween_callback(func() -> void:
		vol.queue_free()
		fini.call())


## Un cristal à 6 faces, pointu aux deux bouts (plus long en haut).
static func cristal(h: float, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var haut := Vector3(0, h * 0.75, 0)
	var bas := Vector3(0, -h * 0.25, 0)
	for i in 6:
		var a0 := i * TAU / 6.0
		var a1 := (i + 1) * TAU / 6.0
		var p0 := Vector3(cos(a0) * r, h * 0.1, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, h * 0.1, sin(a1) * r)
		for v in [haut, p1, p0, bas, p0, p1]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()
