# Kit Navigx — l'éclairage de nuit « comme un éclairagiste » (venu de « L'île du phare ») :
#   NavigxLumiere.contour_personnages(self, cam, [joueur], ["crabes"])  # liseré bleu lune à contre-jour (couche à part)
#   NavigxLumiere.flaques_aux_lanternes(self, [joueur]) # une flaque de lumière chaude, nette, au sol sous chaque lanterne
#   NavigxLumiere.flaque(lanterne, rayon, couleur)     # la même pour une lumière précise
#   NavigxLumiere.reglages_nuit(env)                   # appelé par NavigxStyle pour « nuit » : brume plus dense au loin,
#                                                     # brume basse au ras de l'eau, ombres bleu-violet (jamais noires)
class_name NavigxLumiere
extends RefCounted

const BLEU_LUNE := Color(0.55, 0.7, 1.0)
const CHAUD := Color(1.0, 0.66, 0.36)


const COUCHE_PERSONNAGES := 1 << 18   # couche 19 : seuls les personnages reçoivent la lumière de contour


## Lumière de contour des personnages (comme au cinéma) : une lumière directionnelle bleu lune placée à contre-jour par
## rapport à la caméra (elle suit son angle), sans ombres, qui n'éclaire QUE la couche « personnages ». Les faces
## tournées vers la caméra ne la reçoivent pas : il reste un liseré net sur la silhouette.
##   NavigxLumiere.contour_personnages(self, camera, [joueur], ["crabes"])
static func contour_personnages(parent: Node, camera_suivie: Node, noeuds: Array = [], groupes: Array = [], couleur := Color(0.72, 0.8, 0.96), force := 1.6) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.name = "ContourPersonnages"
	l.set_meta("navigx_pas_soleil", true)
	l.light_color = couleur
	l.light_energy = force
	l.light_specular = 0.6
	l.shadow_enabled = false
	l.light_cull_mask = COUCHE_PERSONNAGES
	l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	l.light_volumetric_fog_energy = 0.0   # (la couche ne compte pas pour la brume : sans ça, toute l'image était délavée)
	parent.add_child(l)
	var suivi := Node.new()
	suivi.name = "SuiviContour"
	var script := GDScript.new()
	script.source_code = """extends Node
var lumiere: DirectionalLight3D
var cam: Node
var noeuds: Array = []
var groupes: Array = []
var _t := 0.0
func _process(delta: float) -> void:
	var c: Camera3D = get_viewport().get_camera_3d()
	if c == null or lumiere == null:
		return
	# À contre-jour : la lumière vient de derrière les personnages et un peu d'en haut, vers la caméra.
	var arriere := c.global_basis.z
	arriere.y = 0.0
	var dir := (arriere.normalized() * 0.9 + Vector3.DOWN * 0.22 + c.global_basis.x * 0.3).normalized()   # rasant : les côtés, pas le dessus
	lumiere.global_basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
	_t -= delta
	if _t <= 0.0:
		_t = 1.0   # les créatures qui apparaissent après coup entrent dans la couche
		for n in noeuds:
			if is_instance_valid(n): NavigxLumiere.mettre_en_couche(n)
		for g in groupes:
			for n in get_tree().get_nodes_in_group(g): NavigxLumiere.mettre_en_couche(n)
"""
	script.reload()
	suivi.set_script(script)
	suivi.set("lumiere", l)
	suivi.set("cam", camera_suivie)
	suivi.set("noeuds", noeuds)
	suivi.set("groupes", groupes)
	parent.add_child(suivi)
	return l


## Ajoute la couche « personnages » aux maillages de ce nœud (ils gardent leurs autres couches : le reste de
## l'éclairage ne change pas).
static var lisere_materiau := 0.0

static func mettre_en_couche(n: Node, oui := true) -> void:
	if n.get_meta("navigx_couche_perso", -1) == int(oui):
		return
	n.set_meta("navigx_couche_perso", int(oui))
	var liste: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		liste.append(n)
	for mi: MeshInstance3D in liste:
		if not oui:
			mi.layers &= ~COUCHE_PERSONNAGES
			continue
		if mi.layers & COUCHE_PERSONNAGES:
			continue
		mi.layers |= COUCHE_PERSONNAGES
		if lisere_materiau > 0.0:
			mi.set_instance_shader_parameter("lisere_lune", lisere_materiau)   # terme RIM des shaders peints (essai : 0,9 blanchissait le chapeau)


## Une flaque de lumière chaude au sol sous une lumière : une 2e lumière courte, posée bas, à la chute presque plate
## (bord net, lisible) ; au-delà de son rayon, la lumière douce de la lanterne fait la transition vers le bleu.
## (Un décalque a été essayé : invisible ou en carré à l'image.)
static func flaque(source: Node3D, rayon := 2.4, couleur := CHAUD, force := 1.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "Flaque"
	l.light_color = couleur
	l.light_energy = 1.3 * force
	l.omni_range = rayon
	l.omni_attenuation = 0.35
	l.shadow_enabled = false
	l.light_specular = 0.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.distance_fade_length = 10.0
	source.add_child(l)
	l.position = Vector3(0, 0.1, 0)
	return l


## Une flaque sous chaque lanterne allumée du kit (nœud « Lanterne… » qui porte une lumière), sauf sous exclus.
static func flaques_aux_lanternes(racine: Node, exclus: Array = [], rayon := 2.6) -> int:
	var nb := 0
	for l in racine.find_children("Lanterne*", "Node3D", true, false):
		var dehors := true
		for e in exclus:
			if e != null and (e == l or (e as Node).is_ancestor_of(l)):
				dehors = false
		var lum := l.find_children("*", "OmniLight3D", false, false)
		if not dehors or lum.is_empty():
			continue
		flaque(l as Node3D, rayon)
		nb += 1
	return nb


## Les réglages de nuit d'un éclairagiste (appelés par NavigxStyle pour l'éclairage « nuit ») : brume plus dense au
## loin et posée dans les creux, ombres bleu-violet foncé lisibles (une ombre noire « troue » l'image).
static func reglages_nuit(e: Environment, densite := 1.0) -> void:
	e.fog_depth_begin = 30.0
	e.fog_depth_end = 420.0
	e.fog_height = 0.35          # au ras de l'eau et dans les creux bas seulement (à 2,2 m elle délavait toute la plage)
	e.fog_height_density = 0.12 * densite
	e.ambient_light_color = e.ambient_light_color.lerp(Color(0.36, 0.38, 0.6), 0.55)
	e.ambient_light_energy = maxf(e.ambient_light_energy, 0.7)


## Pour un jeu qui règle lui-même sa nuit : applique reglages_nuit à l'environnement en place.
static func nuit_profonde(vp: Viewport, densite := 1.0) -> void:
	for w in vp.get_tree().root.find_children("*", "WorldEnvironment", true, false):
		if (w as WorldEnvironment).environment != null:
			reglages_nuit((w as WorldEnvironment).environment, densite)


static var _mats_faisceau: Array = []

## Le faisceau d'un phare qui balaie : une bande de reflet sur la mer et le dessous des nuages bas éclairé, dans les
## shaders (aucune vraie lumière, aucune ombre). À appeler chaque image : position de la lampe, direction (horizontale)
## du faisceau, force (0 = éteint).
static func faisceau(racine: Node, ou: Vector3, direction: Vector3, force := 1.0) -> void:
	if _mats_faisceau.is_empty() or not is_instance_valid(_mats_faisceau[0]):
		_mats_faisceau.clear()
		for o in racine.get_tree().root.find_children("*", "NavigxOcean", true, false):
			if (o as GeometryInstance3D).material_override != null:
				_mats_faisceau.append((o as GeometryInstance3D).material_override)
		for w in racine.get_tree().root.find_children("*", "WorldEnvironment", true, false):
			var e: Environment = (w as WorldEnvironment).environment
			if e != null and e.sky != null and e.sky.sky_material != null:
				_mats_faisceau.append(e.sky.sky_material)
	var d2 := Vector2(direction.x, direction.z)
	for m in _mats_faisceau:
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("faisceau_pos", ou)
			(m as ShaderMaterial).set_shader_parameter("faisceau_dir", d2)
			(m as ShaderMaterial).set_shader_parameter("faisceau_force", force)


## Liseré des personnages en post-traitement : un SubViewport rend SEULEMENT la couche « personnages » (sans éclairage,
## fond transparent) avec la même caméra ; un shader d'écran trace un trait fin bleu pâle juste autour de la silhouette,
## du côté de la lune. Les faces ne sont pas touchées. noeuds / groupes : les personnages (mis dans la couche).
static func lisere_personnages(parent: Node, noeuds: Array = [], groupes: Array = [], force := 0.55) -> CanvasLayer:
	var vp := SubViewport.new()
	vp.name = "MasquePersonnages"
	vp.transparent_bg = true
	vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED   # pas d'éclairage : un masque, presque rien à calculer
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.use_occlusion_culling = false
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.world_3d = parent.get_viewport().world_3d
	parent.add_child(vp)
	var cam := Camera3D.new()
	cam.cull_mask = COUCHE_PERSONNAGES
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0, 0, 0, 0)
	cam.environment = env
	vp.add_child(cam)
	var couche := CanvasLayer.new()
	couche.name = "LiserePersonnages"
	couche.layer = -6                     # sous l'étalonnage et l'interface
	parent.add_child(couche)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_lisere.gdshader")
	m.set_shader_parameter("masque", vp.get_texture())
	m.set_shader_parameter("force", force)
	r.material = m
	couche.add_child(r)
	var suivi := Node.new()
	suivi.name = "SuiviLisere"
	var s := GDScript.new()
	s.source_code = """extends Node
var vp: SubViewport
var cam: Camera3D
var mat: ShaderMaterial
var noeuds: Array = []
var groupes: Array = []
var _lune: Node3D
var _n := 0
func _process(_delta: float) -> void:
	var c: Camera3D = get_viewport().get_camera_3d()
	if c == null or c == cam:
		return
	_n += 1
	# Coût : le masque est rendu une image sur trois, à mi-résolution ; la visibilité est testée une image sur six.
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE if _n % 3 == 0 else SubViewport.UPDATE_DISABLED
	vp.size = get_viewport().get_visible_rect().size * 0.5
	cam.global_transform = c.global_transform
	cam.fov = c.fov; cam.near = c.near; cam.far = c.far
	if _lune == null or not is_instance_valid(_lune):
		for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			if not l.has_meta("navigx_pas_soleil"):
				_lune = l
				break
	if _lune != null:
		var vers_lune: Vector3 = _lune.global_basis.z
		var dx := vers_lune.dot(c.global_basis.x); var dy := vers_lune.dot(c.global_basis.y)
		if Vector2(dx, dy).length() > 0.05: mat.set_shader_parameter("cote", Vector2(dx, -dy).normalized())
	if _n % 6 != 0:
		return
	# Seuls les personnages ENTIÈREMENT visibles ont un liseré (le masque ne connaît pas les murs : sinon le trait
	# se dessine sur un pilier devant le personnage). Rayons de la caméra vers la tête, le buste et les pieds.
	var esp := c.get_world_3d().direct_space_state
	var tous: Array = noeuds.duplicate()
	for g in groupes:
		tous.append_array(get_tree().get_nodes_in_group(g))
	for n in tous:
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		var vu := c.global_position.distance_to((n as Node3D).global_position) < 35.0
		if vu:
			for h in [0.15, 0.9, 1.6]:
				var q := PhysicsRayQueryParameters3D.create(c.global_position, (n as Node3D).global_position + Vector3.UP * h, 1 | 2)
				if n is CollisionObject3D: q.exclude = [(n as CollisionObject3D).get_rid()]
				var r := esp.intersect_ray(q)
				if not r.is_empty() and not (r.collider == n or (n as Node).is_ancestor_of(r.collider)):
					vu = false
					break
		NavigxLumiere.mettre_en_couche(n, vu)
"""
	s.reload()
	suivi.set_script(s)
	suivi.set("vp", vp); suivi.set("cam", cam); suivi.set("mat", m)
	suivi.set("noeuds", noeuds); suivi.set("groupes", groupes)
	parent.add_child(suivi)
	return couche
