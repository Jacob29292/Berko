# Le gardien du phare (le joueur). Sa lanterne EST sa vie : plus il est blessé, plus elle faiblit et vacille.
# Pas de barre de vie à l'écran : on regarde la lanterne.
extends CharacterBody3D

const VIE_MAX := 5
var jeu: Node3D
var vie := VIE_MAX
var camera: NavigxCamera
var modele: Node3D
var lecteur: AnimationPlayer
var lanterne: OmniLight3D
var sabre: Node3D
var _attaque := 0.0          # temps restant du coup de sabre
var _recharge := 0.0
var _invincible := 0.0
var _anim_attaque := ""
var _anim := {}
var _coup_donne := false


func _ready() -> void:
	add_to_group("joueur")
	var forme := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	forme.shape = cap; forme.position.y = 0.9
	add_child(forme)
	_modele()
	camera = NavigxCamera.suivre(self, 5.0)


func _modele() -> void:
	var chemin: String = jeu.trouver(["gardien", "rig"])
	if chemin != "":
		modele = (load(chemin) as PackedScene).instantiate()
	else:
		modele = Node3D.new()
		var c := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.35; cm.height = 1.8
		c.mesh = cm; c.position.y = 0.9
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.85, 0.7, 0.2); c.material_override = m
		modele.add_child(c)
	add_child(modele)
	jeu.mettre_a_la_taille(modele, 1.8)
	# Animations : celles du gardien + la bibliothèque commune (attaque à l'épée).
	if NavigxPerso.squelette(modele) != null:
		for a in ["marcher", "courir"]:
			var f: String = jeu.trouver(["gardien", "anim-" + a])
			if f != "":
				NavigxPerso.animations(modele, f, a)
		var ual: String = jeu.trouver(["ual"])
		if ual != "":
			NavigxPerso.animations(modele, ual, "ual")
		lecteur = NavigxPerso.lecteur(modele)
		for n in lecteur.get_animation_list():
			var l := n.to_lower()
			if l.begins_with("marcher/") and not _anim.has("marcher"): _anim["marcher"] = n
			if l.begins_with("courir/") and not _anim.has("courir"): _anim["courir"] = n
			if (l.ends_with("/idle") or l.ends_with("/idle_loop")) and not _anim.has("repos"): _anim["repos"] = n
			if (l.contains("sword") or l.contains("slash")) and l.contains("attack") and _anim_attaque == "": _anim_attaque = n
		for n in lecteur.get_animation_list():
			var l := n.to_lower()
			if not _anim.has("repos") and l.contains("idle") and not ["crouch", "sit", "swim", "pistol", "spell"].any(func(w): return l.contains(w)):
				_anim["repos"] = n
			if _anim_attaque == "" and (n.to_lower().contains("attack") or n.to_lower().contains("punch")):
				_anim_attaque = n
		for k in ["marcher", "courir", "repos"]:
			if _anim.has(k):
				lecteur.get_animation(_anim[k]).loop_mode = Animation.LOOP_LINEAR
	# La lanterne (main gauche) et le sabre (main droite).
	var lan_chemin: String = jeu.trouver(["gardien", "lanterne"])
	var lan: Node3D = (load(lan_chemin) as PackedScene).instantiate() if lan_chemin != "" else _forme_lanterne()
	jeu.mettre_a_la_taille(lan, 0.35)
	lanterne = OmniLight3D.new()
	lanterne.light_color = Color(1.0, 0.62, 0.28)
	lanterne.omni_range = 9.0
	lanterne.light_energy = 2.0
	lanterne.shadow_enabled = false  # ombres de lampe : trop coûteuses et laides en rendu web
	var sab_chemin: String = jeu.trouver(["gardien", "sabre"])
	sabre = (load(sab_chemin) as PackedScene).instantiate() if sab_chemin != "" else _forme_sabre()
	jeu.mettre_a_la_taille(sabre, 0.8)
	if NavigxPerso.squelette(modele) != null:
		var b := NavigxPerso.attacher(modele, lan, "main_gauche", Vector3(0, -0.12, 0))
		if b != null:
			b.add_child(lanterne)
			lanterne.position = Vector3(0, -0.2, 0) / NavigxPerso.squelette(modele).global_transform.basis.get_scale()
		NavigxPerso.attacher(modele, sabre, "main_droite", Vector3(0, 0.05, 0), Vector3(90, 0, 0))
	else:
		modele.add_child(lan); lan.position = Vector3(-0.45, 0.85, 0.1)
		modele.add_child(lanterne); lanterne.position = Vector3(-0.45, 0.9, 0.1)
		modele.add_child(sabre); sabre.position = Vector3(0.45, 0.9, -0.2); sabre.rotation.x = -0.6
	if lanterne.get_parent() == null:
		add_child(lanterne); lanterne.position = Vector3(-0.45, 1.0, 0.1)


func _forme_lanterne() -> Node3D:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.2, 0.3, 0.2); m.mesh = b
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(1, 0.75, 0.35); mat.emission_enabled = true; mat.emission = Color(1, 0.6, 0.2); mat.emission_energy_multiplier = 3
	m.material_override = mat
	return m


func _forme_sabre() -> Node3D:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.05, 0.8, 0.1); m.mesh = b
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.8, 0.82, 0.85); mat.metallic = 0.6; m.material_override = mat
	return m


func recevoir_eclat(n: int) -> void:
	# Chaque éclat redonne de la vie et rend la lanterne un peu bleutée.
	vie = mini(VIE_MAX, vie + 2)
	lanterne.light_color = Color(1.0, 0.62, 0.28).lerp(Color(0.6, 0.85, 1.0), n / 6.0)


func blesser(depuis: Vector3) -> void:
	if _invincible > 0.0 or jeu.allume:
		return
	vie -= 1
	_invincible = 1.0
	var pousse := (global_position - depuis); pousse.y = 0
	velocity += pousse.normalized() * 7.0 + Vector3.UP * 3.0
	NavigxPunch.impact(global_position + Vector3.UP, 0.6, Color(1, 0.4, 0.3))
	NavigxPunch.flash(Color(0.9, 0.2, 0.15), 0.3)
	if vie <= 0:
		_tomber()


func _tomber() -> void:
	# On se réveille sur la plage, la lanterne rallumée. Les éclats trouvés restent.
	NavigxUI.annonce("Tu t'es évanoui…", "#ff9a7a")
	await get_tree().create_timer(1.2).timeout
	var p: Vector3 = jeu.DEPART
	global_position = Vector3(p.x, jeu.hauteur(p.x, p.z) + 1.0, p.z)
	velocity = Vector3.ZERO
	vie = VIE_MAX


func _input(e: InputEvent) -> void:
	if not NavigxUI.en_jeu:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_frapper()
	elif e is InputEventKey and e.pressed and not e.echo:
		match (e as InputEventKey).physical_keycode:
			KEY_F: _frapper()
			KEY_E: _agir()


func _frapper() -> void:
	if _recharge > 0.0:
		return
	_attaque = 0.45
	_recharge = 0.6
	_coup_donne = false
	if lecteur != null and _anim_attaque != "":
		lecteur.play(_anim_attaque, 0.08, 1.6)


func _agir() -> void:
	for c in get_tree().get_nodes_in_group("coffres"):
		if (c as Node3D).global_position.distance_to(global_position) < 2.5:
			jeu.ouvrir_coffre(c)
			return
	if jeu.pres_du_phare(global_position):
		if jeu.eclats >= 3:
			jeu.allumer_phare()
		else:
			NavigxUI.annonce("Il manque %d éclat(s) de lentille" % (3 - jeu.eclats), "#ffd27a")


func _aide() -> void:
	for c in get_tree().get_nodes_in_group("coffres"):
		if (c as Node3D).global_position.distance_to(global_position) < 2.5:
			NavigxUI.aide("E", "Ouvrir le coffre")
			return
	if jeu.pres_du_phare(global_position) and not jeu.allume:
		NavigxUI.aide("E", "Rallumer le phare" if jeu.eclats >= 3 else "Porte du phare")
		return
	NavigxUI.aide("", "")


func _physics_process(delta: float) -> void:
	_invincible = maxf(0.0, _invincible - delta)
	_recharge = maxf(0.0, _recharge - delta)
	var entree := Vector2.ZERO
	if NavigxUI.en_jeu:
		entree.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		entree.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var course := Input.is_physical_key_pressed(KEY_SHIFT) and entree.length() > 0.1
	NavigxPunch.sprint(course)
	var v := 6.5 if course else 3.2
	if _attaque > 0.0:
		v *= 0.35
	var dir := camera.direction(entree)
	var horiz := Vector3(velocity.x, 0, velocity.z).lerp(dir * v, 1.0 - exp(-10.0 * delta))
	velocity.x = horiz.x
	velocity.z = horiz.z
	if is_on_floor():
		if NavigxUI.en_jeu and Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = 5.0
	else:
		velocity.y -= 14.0 * delta
	move_and_slide()
	if dir.length() > 0.1:
		modele.rotation.y = lerp_angle(modele.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-12.0 * delta))
	_coup(delta)
	_animer(Vector3(velocity.x, 0, velocity.z).length())
	_lanterne(delta)
	_aide()


func _coup(delta: float) -> void:
	if _attaque <= 0.0:
		if lecteur == null and sabre != null:
			sabre.rotation.x = lerpf(sabre.rotation.x, -0.6, 1.0 - exp(-10.0 * delta))
		return
	_attaque -= delta
	if lecteur == null and sabre != null:
		sabre.rotation.x = lerpf(-0.6, 1.4, 1.0 - _attaque / 0.45)
	# Le coup touche au milieu du geste, une seule fois.
	if not _coup_donne and _attaque < 0.25:
		_coup_donne = true
		var avant := Vector3(sin(modele.rotation.y), 0, cos(modele.rotation.y))
		for c in get_tree().get_nodes_in_group("crabes"):
			var d: Vector3 = (c as Node3D).global_position - global_position
			d.y = 0
			if d.length() < 2.4 and avant.dot(d.normalized()) > 0.2:
				c.toucher(global_position)


func _animer(vitesse: float) -> void:
	if lecteur == null or (_attaque > 0.0 and _anim_attaque != ""):
		return
	var voulu := ""
	if vitesse > 4.5 and _anim.has("courir"):
		voulu = _anim["courir"]
	elif vitesse > 0.4 and _anim.has("marcher"):
		voulu = _anim["marcher"]
	elif _anim.has("repos"):
		voulu = _anim["repos"]
	if voulu != "" and lecteur.current_animation != voulu:
		lecteur.play(voulu, 0.2)
	elif voulu == "" and vitesse <= 0.4:
		lecteur.pause()


func _lanterne(delta: float) -> void:
	# La vie se voit dans la lanterne : moins de portée, plus de vacillement.
	var f := float(vie) / VIE_MAX
	var vacille := (1.0 - f) * 0.6 * (sin(Time.get_ticks_msec() * 0.023) * 0.5 + randf() * 0.5)
	lanterne.light_energy = lerpf(lanterne.light_energy, (0.6 + 1.4 * f) * (1.0 - vacille), 1.0 - exp(-12.0 * delta))
	lanterne.omni_range = lerpf(lanterne.omni_range, 4.0 + 6.0 * f, 1.0 - exp(-4.0 * delta))
