# Kit Navigx — un personnage humanoïde « vivant » (os Chest, Shoulders, Neck, Head, Spine du squelette commun) :
# au repos il respire, son regard balaie les alentours, son poids change ; blessé, il souffle court, le dos voûté.
# Tout s'efface quand il court. À ajouter APRÈS l'animation et l'IK dans le squelette :
#   var v := NavigxVivant.new(); v.modele = modele; squelette.add_child(v)
#   chaque image : v.vitesse = vitesse au sol (m/s) ; v.blessure = 0 (en forme) à 1 (à bout)
#   v.regarder(Vector2(lacet, tangage), duree)    # ex. baisser les yeux vers sa ceinture : Vector2(0.55, 0.5), 1.6 s
class_name NavigxVivant
extends SkeletonModifier3D

var modele: Node3D        # le nœud du modèle (son axe X = sa droite)
var vitesse := 0.0
var blessure := 0.0
var _regard_t := 0.0
var _regard_force := Vector2.ZERO


func regarder(direction: Vector2, duree: float) -> void:
	_regard_force = direction
	_regard_t = duree

# Le gardien ne reste jamais figé : quand il marche peu ou s'arrête, il respire (poitrine et épaules qui se
# soulèvent), son regard balaie les alentours par petits coups (tête puis cou, avec des pauses), et de temps en
# temps il redresse le dos ou penche la tête. Tout s'efface en douceur dès qu'il court.
var _t := 0.0
var _regard := Vector2.ZERO       # lacet, tangage voulus (rad)
var _regard_lisse := Vector2.ZERO
var _prochain := 1.5
var _calme := 1.0
var _bl := 0.0
var _phase := 0.0

func _tourner(sq: Skeleton3D, nom: String, axe: Vector3, angle: float) -> void:
	var b := sq.find_bone(nom)
	if b < 0 or absf(angle) < 0.0001:
		return
	var g := sq.get_bone_global_pose(b)
	var parent := sq.get_bone_parent(b)
	var pg := sq.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
	var axe_local: Vector3 = (sq.global_transform.basis.inverse() * axe).normalized()
	sq.set_bone_pose_rotation(b, (pg.basis.inverse() * (Basis(axe_local, angle) * g.basis)).get_rotation_quaternion())

func _process_modification_with_delta(delta: float) -> void:
	var sq := get_skeleton()
	if sq == null or modele == null or delta <= 0.0:
		return
	_t += delta
	var v: float = vitesse
	_calme = lerpf(_calme, 1.0 - clampf((v - 0.3) / 2.0, 0.0, 1.0), 1.0 - exp(-3.0 * delta))
	# La santé se lit sur le personnage (interface dans le monde) : blessé, il souffle fort et vite, le dos voûté,
	# la tête basse, même en marchant. Il se redresse quand il guérit.
	_bl = lerpf(_bl, blessure, 1.0 - exp(-2.0 * delta))
	_regard_t = maxf(0.0, _regard_t - delta)
	if _calme < 0.02 and _bl < 0.02 and _regard_t <= 0.0:
		return
	var m: Node3D = modele
	var haut := Vector3.UP
	var droite := m.global_transform.basis.x.normalized()
	var fort := maxf(_calme, _bl * 0.8)
	# Respiration : 4,5 s par souffle (1,6 s quand il est à bout), la poitrine se soulève, les épaules suivent.
	_phase += delta * TAU / lerpf(4.5, 1.6, _bl)
	var souffle := sin(_phase)
	var ampl := 1.0 + 2.2 * _bl
	_tourner(sq, "Chest", droite, -0.025 * ampl * souffle * fort)
	_tourner(sq, "LeftShoulder", m.global_transform.basis.z, 0.03 * ampl * souffle * fort)
	_tourner(sq, "RightShoulder", m.global_transform.basis.z, -0.03 * ampl * souffle * fort)
	if _bl > 0.01:
		_tourner(sq, "Spine", droite, 0.2 * _bl)
		_tourner(sq, "Chest", droite, 0.1 * _bl)
		_tourner(sq, "Head", droite, 0.1 * _bl)
	# Regard : un nouveau point toutes les 1,5 à 4 s, la tête y va vite puis se pose (saccade + pause).
	_prochain -= delta
	if _prochain <= 0.0:
		_prochain = randf_range(1.5, 4.0)
		_regard = Vector2(randf_range(-0.6, 0.6), randf_range(-0.12, 0.18))
		if randf() < 0.25:
			_regard = Vector2.ZERO          # revient regarder devant lui
	if _regard_t > 0.0:
		_regard = _regard_force       # il baisse les yeux vers les éclats de sa ceinture (côté gauche)
		_prochain = 0.6
		_calme = maxf(_calme, 0.9)
	_regard_lisse = _regard_lisse.lerp(_regard, 1.0 - exp(-6.0 * delta))
	_tourner(sq, "Neck", haut, _regard_lisse.x * 0.4 * _calme)
	_tourner(sq, "Head", haut, _regard_lisse.x * 0.6 * _calme)
	_tourner(sq, "Head", droite, _regard_lisse.y * _calme)
	# Le poids passe d'une jambe à l'autre très lentement (le bassin se balance de quelques degrés).
	_tourner(sq, "Spine", m.global_transform.basis.z, 0.025 * sin(_t * TAU / 9.0) * _calme)
