# Un crabe géant : il erre, court de côté vers le gardien quand il le voit, et pince.
# 3 coups de sabre pour le chasser. Son animation est faite par le code (il n'a pas de squelette).
extends CharacterBody3D

var jeu: Node3D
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


func _ready() -> void:
	add_to_group("crabes")
	var forme := CollisionShape3D.new()
	var b := SphereShape3D.new(); b.radius = 0.55
	forme.shape = b; forme.position.y = 0.55
	add_child(forme)
	var chemin: String = jeu.trouver(["crabe"])
	if not OS.get_cmdline_user_args().has("--anciens-crabes"):
		# Le crabe fait en code, animé pattes par pattes (crabe_corps.gd).
		corps = Node3D.new()
		corps.set_script(load("res://scripts/crabe_corps.gd"))
		modele = corps
		add_child(modele)
		modele.scale = Vector3.ONE * 0.85
	else:
		if chemin != "":
			modele = (load(chemin) as PackedScene).instantiate()
		else:
			modele = _forme()
		add_child(modele)
		jeu.mettre_a_la_taille(modele, 0.9)
	_corps_y = modele.position.y
	_phase = randf() * TAU
	_origine = global_position
	_cible_errance = global_position


func _forme() -> Node3D:
	var n := Node3D.new()
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.82, 0.3, 0.16)
	var c := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.6; s.height = 0.5
	c.mesh = s; c.position.y = 0.55; c.material_override = mat; n.add_child(c)
	for cote in [-1, 1]:
		var p := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.35, 0.28, 0.45)
		p.mesh = bm; p.position = Vector3(cote * 0.6, 0.65, 0.55); p.material_override = mat; n.add_child(p)
		for k in 3:
			var l := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.04; cy.bottom_radius = 0.05; cy.height = 0.7
			l.mesh = cy; l.position = Vector3(cote * 0.65, 0.3, -0.25 + k * 0.25); l.rotation.z = cote * 0.9; l.material_override = mat; n.add_child(l)
	return n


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
	remove_from_group("crabes")
	_sur_le_dos = 2.2 if corps != null else 0.0
	NavigxPunch.eclats(global_position + Vector3.UP * 0.5, Color(1.0, 0.75, 0.4), 14)
	var dehors: Vector3 = (global_position - jeu.CENTRE); dehors.y = 0
	_cible_errance = global_position + dehors.normalized() * 30.0
	get_tree().create_timer(8.5).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	_recharge = maxf(0.0, _recharge - delta)
	_touche = maxf(0.0, _touche - delta)
	var joueur: Node3D = jeu.joueur
	var vers := Vector3.ZERO
	var vitesse := 1.5
	var d := 999.0
	if joueur != null and not _fuite:
		var dj := joueur.global_position - global_position; dj.y = 0
		d = dj.length()
		if d < 11.0 and _origine.distance_to(joueur.global_position) < 18.0:
			vers = dj.normalized()
			vitesse = 3.4
			if d < 2.3 and _recharge <= 0.0 and _elan <= 0.0:
				_elan = 0.35
				_recharge = 1.6
				if corps != null:
					corps.attaquer()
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
	# Ils gardent leurs distances (avant : 3 ou 4 crabes s'entassaient en un amas rouge hérissé).
	for autre in get_tree().get_nodes_in_group("crabes"):
		if autre != self:
			var ecart: Vector3 = global_position - (autre as Node3D).global_position
			ecart.y = 0
			if ecart.length() < 2.4 and ecart.length() > 0.01:
				vers += ecart.normalized() * (2.4 - ecart.length()) * 0.8
	_sur_le_dos = maxf(0.0, _sur_le_dos - delta)
	var voulu := vers * vitesse
	velocity.x = lerpf(velocity.x, voulu.x, 1.0 - exp(-6.0 * delta))
	velocity.z = lerpf(velocity.z, voulu.z, 1.0 - exp(-6.0 * delta))
	if not is_on_floor():
		velocity.y -= 14.0 * delta
	move_and_slide()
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
