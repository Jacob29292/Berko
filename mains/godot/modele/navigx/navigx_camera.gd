# Ajouté par Navigx : une vraie caméra à la 3e personne, derrière l'épaule du joueur.
# Elle tourne avec la souris (ou les touches J/L et I/K), se rapproche avec la molette,
# et ne passe jamais à travers les murs, les maisons ni le sol. Ne pas modifier : Navigx la remplace au besoin.
#
# Utilisation (dans le script du joueur ou dans main.gd) :
#   var camera := NavigxCamera.suivre(joueur)            # joueur = le CharacterBody3D
#   # Pour bouger le joueur par rapport à la caméra (W = vers où la caméra regarde) :
#   var dir := camera.direction(Input.get_vector("gauche", "droite", "avancer", "reculer"))
#   velocity.x = dir.x * vitesse ; velocity.z = dir.z * vitesse
#   # Pour tourner le personnage vers où il va : if dir.length() > 0.1: joueur.rotation.y = lerp_angle(joueur.rotation.y, atan2(-dir.x, -dir.z), 10 * delta)
#   camera.avant()  # le devant de la caméra, à plat (pour viser ou lancer droit devant)
# La souris est capturée pendant le jeu et relâchée dans les menus (titre, pause, fin) tout seul.
class_name NavigxCamera
extends Node3D

var cible: Node3D
var distance := 4.5            # mètres derrière le joueur
var distance_min := 2.0
var distance_max := 8.0
var hauteur := 1.6             # le point visé, au-dessus des pieds (les épaules)
var epaule := 0.55             # décalage vers la droite (0 = centré)
var sensibilite := 0.0025      # souris (radians par pixel)
var vitesse_touches := 2.2     # J/L, I/K (radians par seconde)
var inclinaison_min := -65.0   # regarder vers le bas (degrés)
var inclinaison_max := 35.0    # regarder vers le haut
var douceur := 14.0            # suivi (plus grand = plus collé)

var lacet := 0.0               # rotation gauche-droite
var tangage := -0.3            # rotation haut-bas
var _bras: SpringArm3D
var camera: Camera3D
var _distance_voulue := 4.5


## Crée la caméra et la fait suivre ce nœud. À appeler une fois (ex. dans _ready du joueur).
static func suivre(joueur: Node3D, recul := 4.5) -> NavigxCamera:
	var c := NavigxCamera.new()
	c.name = "NavigxCamera"
	c.cible = joueur
	c.distance = recul
	c._distance_voulue = recul
	c.lacet = joueur.global_rotation.y
	var parent := joueur.get_tree().current_scene if joueur.get_tree().current_scene != null else joueur.get_parent()
	parent.add_child.call_deferred(c)
	return c


func _ready() -> void:
	top_level = true
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_bras = SpringArm3D.new()
	_bras.spring_length = distance
	_bras.margin = 0.25
	var forme := SphereShape3D.new()
	forme.radius = 0.25
	_bras.shape = forme
	add_child(_bras)
	if cible is CollisionObject3D:
		_bras.add_excluded_object((cible as CollisionObject3D).get_rid())
	camera = Camera3D.new()
	camera.fov = 62.0
	_bras.add_child(camera)
	camera.current = true
	if cible != null:
		global_position = cible.global_position + Vector3.UP * hauteur
	_actions()


func _actions() -> void:
	for a in [["camera_gauche", KEY_J], ["camera_droite", KEY_L], ["camera_haut", KEY_I], ["camera_bas", KEY_K]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var k := InputEventKey.new()
			k.physical_keycode = a[1]
			InputMap.action_add_event(a[0], k)


func _en_jeu() -> bool:
	var ui := get_node_or_null("/root/NavigxUI")
	return ui == null or ui.en_jeu


func _unhandled_input(e: InputEvent) -> void:
	if not _en_jeu():
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := e as InputEventMouseMotion
		lacet -= m.relative.x * sensibilite
		tangage -= m.relative.y * sensibilite
	elif e is InputEventMouseButton and e.pressed:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance_voulue = maxf(distance_min, _distance_voulue - 0.5)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance_voulue = minf(distance_max, _distance_voulue + 0.5)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if cible == null or not is_instance_valid(cible):
		return
	if _en_jeu():
		# Sur le web, le navigateur exige un clic avant de capturer la souris (voir _unhandled_input).
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not OS.has_feature("web"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		lacet += (Input.get_action_strength("camera_gauche") - Input.get_action_strength("camera_droite")) * vitesse_touches * delta
		tangage += (Input.get_action_strength("camera_haut") - Input.get_action_strength("camera_bas")) * vitesse_touches * delta
	tangage = clampf(tangage, deg_to_rad(inclinaison_min), deg_to_rad(inclinaison_max))
	distance = lerpf(distance, _distance_voulue, 1.0 - exp(-8.0 * delta))
	_bras.spring_length = distance
	var voulu := cible.global_position + Vector3.UP * hauteur
	global_position = global_position.lerp(voulu, 1.0 - exp(-douceur * delta))
	rotation = Vector3(tangage, lacet, 0.0)
	# Décalage d'épaule : le bras part un peu à droite du joueur.
	_bras.position = Vector3(epaule, 0, 0)


## Le devant de la caméra, à plat (sans le haut-bas).
func avant() -> Vector3:
	return Vector3(-sin(lacet), 0.0, -cos(lacet))


## Transforme l'entrée du joueur (Input.get_vector(gauche, droite, avancer, reculer)) en direction dans le monde.
func direction(entree: Vector2) -> Vector3:
	var av := avant()
	var droite := Vector3(-av.z, 0.0, av.x)
	var d := droite * entree.x - av * entree.y
	return d.limit_length(1.0)
