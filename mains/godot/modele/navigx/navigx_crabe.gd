# Kit Navigx — un crabe géant : il erre autour de sa place, court de côté vers la cible quand elle approche et pince.
# Au plus « attaquants_max » l'attaquent à la fois ; les suivants tournent autour en menaçant, les autres rentrent.
# 3 coups (toucher()) pour le chasser : il se retourne sur le dos puis fuit vers la mer.
#   var c := NavigxCrabe.new(); c.cible = joueur; c.centre_fuite = centre_de_l_ile
#   c.zone_interdite = func(p: Vector3) -> bool: return dans_un_batiment(p)   # (facultatif)
#   add_child(c); c.global_position = ...
class_name NavigxCrabe
extends CharacterBody3D

var cible: Node3D                # ce qu'il attaque (le joueur)
var centre_fuite := Vector3.ZERO # il fuit en s'éloignant de ce point (le centre de l'île)
var zone_interdite: Callable     # func(p: Vector3) -> bool : il n'y entre jamais (bâtiments)
var hauteur: Callable            # func(x, z) -> float (optionnel) : de loin, il glisse sur le sol sans physique (beaucoup moins cher)
var groupe := "crabes"
var rayon_poursuite := 8.0       # m : il ne poursuit qu'à cette distance de sa place
var attaquants_max := 2
var ecart_min := 2.8              # m : distance gardée entre crabes (revue DA 3 : plus de paquets serrés)
var peau := ""                   # .glb de crabe à greffer sur le corps animé (voir NavigxCreaturePattes)
var vie := 3
var modele: Node3D
var _corps_y := 0.0
var _cible_errance := Vector3.ZERO
var _attente := 0.0
var _elan := 0.0              # temps restant de la charge
var _recharge := 0.0
var _touche := 0.0
var _fuite := false
var _phase := 0.0
var _origine := Vector3.ZERO
var corps: Node3D = null     # le corps animé (crabe_corps.gd), si on l'utilise
var _sur_le_dos := 0.0       # temps restant retourné sur le dos (assommé avant de fuir)
var engage := false          # il poursuit le gardien en ce moment
var _menace := 0.0
var _sens_tour := 1.0
var _cumul := 0.0
var _loin := false
var _compte := 0


func _ready() -> void:
	add_to_group(groupe)
	# Couche 3 : la caméra ne s'y cogne pas (sinon, collée à un crabe, l'écran se remplissait de carapace rouge).
	collision_layer = 4
	collision_mask = 1 | 4
	var forme := CollisionShape3D.new()
	var b := SphereShape3D.new(); b.radius = 0.55
	forme.shape = b; forme.position.y = 0.55
	add_child(forme)
	# Le crabe fait en code, animé pattes par pattes (NavigxCreaturePattes).
	corps = NavigxCreaturePattes.new()
	corps.peau = peau
	modele = corps
	add_child(modele)
	modele.scale = Vector3.ONE * 0.85 * randf_range(0.75, 1.22)   # pas deux crabes de la même taille
	# La boule de collision couvre la carapace et le haut des pattes (passe collisions : avec 0,55 m pour tous, les
	# pattes et la carapace des gros crabes entraient dans les rochers).
	b.radius = maxf(0.55, 0.82 * modele.scale.x); forme.position.y = b.radius
	_corps_y = modele.position.y
	_phase = randf() * TAU
	_menace = randf_range(0.5, 4.0)
	_sens_tour = -1.0 if randf() < 0.5 else 1.0
	_compte = randi() % 4   # les crabes lointains ne sont pas tous calculés à la même image
	_origine = global_position
	_cible_errance = global_position


func toucher(depuis: Vector3) -> void:
	if _fuite:
		return
	vie -= 1
	_touche = 0.35
	var pousse := global_position - depuis; pousse.y = 0
	velocity = pousse.normalized() * 6.0 + Vector3.UP * 2.5
	NavigxPunch.impact(global_position + Vector3.UP * 0.6, 0.5, Color(1.0, 0.72, 0.35))
	if vie <= 0:
		fuir()


func fuir() -> void:
	# Il ne meurt pas : il s'enfuit dans l'océan.
	if _fuite:
		return
	_fuite = true
	remove_from_group(groupe)
	engage = false
	_sur_le_dos = 2.2 if corps != null else 0.0
	NavigxPunch.eclats(global_position + Vector3.UP * 0.5, Color(1.0, 0.75, 0.4), 14)
	var dehors: Vector3 = (global_position - centre_fuite); dehors.y = 0
	_cible_errance = global_position + dehors.normalized() * 30.0
	get_tree().create_timer(8.5).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	# Niveau de détail (profilage : 11 crabes = 80 % du temps de physique) : de près, ou quand il poursuit, attaque ou
	# fuit, chaque image ; à plus de 18 m de la caméra une image sur 2, à plus de 35 m une sur 4 (même trajet, même
	# pas, juste moins souvent : à cette distance il fait quelques pixels).
	_cumul += delta
	_compte += 1
	var cam := get_viewport().get_camera_3d()
	var dc := cam.global_position.distance_to(global_position) if cam != null else 0.0
	var saut := 1 if (dc < 18.0 or engage or _fuite or _elan > 0.0 or _touche > 0.0 or _sur_le_dos > 0.0) else (2 if dc < 35.0 else 4)
	_loin = saut > 1
	if _compte % saut != 0:
		return
	delta = _cumul
	_cumul = 0.0
	_recharge = maxf(0.0, _recharge - delta)
	_touche = maxf(0.0, _touche - delta)
	var joueur: Node3D = cible
	var vers := Vector3.ZERO
	var vitesse := 1.5
	var d := 999.0
	engage = false
	if joueur != null and not _fuite:
		var dj := joueur.global_position - global_position; dj.y = 0
		d = dj.length()
		# Il ne poursuit le gardien qu'à moins de 8 m de son coffre (avant 18 m : tous les crabes de l'île finissaient
		# en essaim autour de lui).
		if d < 11.0 and _origine.distance_to(joueur.global_position) < rayon_poursuite:
			engage = true
			# Deux attaquants au plus : les plus proches. Les autres tournent autour à 4 m en menaçant.
			var devant := 0
			for autre in get_tree().get_nodes_in_group(groupe):
				if autre != self and autre.engage and (autre as Node3D).global_position.distance_to(joueur.global_position) < d:
					devant += 1
			if devant >= attaquants_max + 2:
				# Au-delà de 4 crabes autour du gardien, les autres rentrent garder leur coffre (plus d'essaim).
				engage = false
				vers = ((_origine - global_position) * Vector3(1, 0, 1)).limit_length(1.0)
				vitesse = 1.8
			elif devant < attaquants_max:
				vers = dj.normalized()
				vitesse = 3.4
				if d < 2.3 and _recharge <= 0.0 and _elan <= 0.0:
					_elan = 0.35
					_recharge = 1.6
					if corps != null:
						corps.attaquer()
			else:
				# Il tourne autour, à distance, de côté (comme un crabe), en gardant le gardien en face.
				var rayon_v := 4.2 + 0.6 * float(devant - attaquants_max)
				var radial := -dj.normalized()
				var tangente := radial.cross(Vector3.UP) * _sens_tour
				var vise := joueur.global_position + radial * rayon_v
				vers = ((vise - global_position) * Vector3(1, 0, 1)).limit_length(1.0) + tangente * 0.7
				vers = vers.normalized()
				vitesse = 1.6
				# Menace : une pince levée de temps en temps, chacun à son rythme (jamais tous ensemble).
				_menace -= delta
				if _menace <= 0.0:
					_menace = randf_range(2.2, 4.5)
					if corps != null and corps.has_method("menacer"):
						corps.menacer()
	if _fuite:
		vers = (_cible_errance - global_position); vers.y = 0; vers = vers.normalized()
		vitesse = 6.0
	elif vers == Vector3.ZERO:
		_attente -= delta
		if _attente <= 0.0 or global_position.distance_to(_cible_errance) < 1.0:
			var a := randf() * TAU
			_cible_errance = _origine + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, 5.0)
			_attente = randf_range(2.0, 5.0)
		vers = (_cible_errance - global_position); vers.y = 0
		vers = vers.normalized() if vers.length() > 0.5 else Vector3.ZERO
	if _elan > 0.0:
		_elan -= delta
		vitesse = 7.0
		if d < 1.4 and joueur.has_method("blesser"):
			joueur.blesser(global_position)
			_elan = 0.0
	if _touche > 0.0 or _sur_le_dos > 0.0:
		vers = Vector3.ZERO
	# Les crabes n'entrent jamais dans les bâtiments (cabane, phare) : ils attendent dehors.
	if vers != Vector3.ZERO and zone_interdite.is_valid() and zone_interdite.call(global_position + vers * 0.8) and not zone_interdite.call(global_position):
		vers = Vector3.ZERO
	# Ils gardent leurs distances (avant : 3 ou 4 crabes s'entassaient en un amas rouge hérissé).
	for autre in get_tree().get_nodes_in_group(groupe):
		if autre != self:
			var ecart: Vector3 = global_position - (autre as Node3D).global_position
			ecart.y = 0
			if ecart.length() <= 0.01:
				ecart = Vector3(cos(float(get_instance_id() % 628) / 100.0), 0, sin(float(get_instance_id() % 628) / 100.0)) * 0.02   # posés au même endroit : on les sépare
			if ecart.length() < ecart_min:
				vers += ecart.normalized() * (ecart_min - ecart.length()) * 1.6
			# Jamais l'un dans l'autre (passe collisions) : trop près, on les écarte tout de suite.
			if ecart.length() < 1.1:
				global_position += ecart.normalized() * (1.1 - ecart.length()) * 0.5
	_sur_le_dos = maxf(0.0, _sur_le_dos - delta)
	var voulu := vers * vitesse
	velocity.x = lerpf(velocity.x, voulu.x, 1.0 - exp(-6.0 * delta))
	velocity.z = lerpf(velocity.z, voulu.z, 1.0 - exp(-6.0 * delta))
	if not is_on_floor():
		velocity.y -= 14.0 * delta
	# move_and_slide avance d'une image de physique : on lui fait parcourir les images sautées.
	if _loin and hauteur.is_valid():
		# Loin de la caméra (> 18 m, il ne poursuit personne) : il glisse sur le sol (hauteur du jeu) sans la physique
		# de collision, de loin on ne voit pas la différence et ça ne coûte presque rien.
		global_position += Vector3(velocity.x, 0, velocity.z) * delta
		global_position.y = float(hauteur.call(global_position.x, global_position.z))
		velocity.y = 0.0
	else:
		var k := delta / maxf(get_physics_process_delta_time(), 0.0001)
		velocity *= k
		move_and_slide()
		velocity /= k
	# Animation faite par le code : il trotte de côté (corps qui sautille et se balance), il se cabre pour pincer.
	var v := Vector3(velocity.x, 0, velocity.z).length()
	_phase += delta * (4.0 + v * 4.0)
	if v > 0.2 or (joueur != null and d < 11.0):
		var regard := (joueur.global_position - global_position) if (joueur != null and d < 11.0 and not _fuite) else velocity
		regard.y = 0
		if regard.length() > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(regard.x, regard.z), 1.0 - exp(-8.0 * delta))
	if corps != null:
		var vl := global_transform.basis.inverse() * Vector3(velocity.x, 0, velocity.z)
		corps.maj(delta, vl / 0.85, _sur_le_dos > 0.0)
		return
	modele.position.y = _corps_y + absf(sin(_phase)) * 0.06 * minf(v, 3.0)
	modele.rotation.z = sin(_phase) * 0.08 * minf(v, 3.0) / 3.0
	modele.rotation.x = lerpf(modele.rotation.x, -0.45 if _elan > 0.0 else 0.0, 1.0 - exp(-14.0 * delta))
