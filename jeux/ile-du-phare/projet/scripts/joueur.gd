# Le gardien du phare (le joueur). Sa lanterne EST sa vie : plus il est blessé, plus elle faiblit et vacille.
# Pas de barre de vie à l'écran : on regarde la lanterne.
extends CharacterBody3D

const VIE_MAX := 5
var jeu: Node3D
var vie := VIE_MAX
var camera: NavigxCamera
var modele: Node3D
var corps   # scripts/gardien_anim.gd : animations, pieds au sol, objets en main
var lanterne: OmniLight3D
var sabre: Node3D
var _attaque := 0.0          # temps restant du coup de sabre
var _recharge := 0.0
var _invincible := 0.0
var _touche := 0.25         # moment du coup dans l'attaque (s avant la fin)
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
	# La lanterne (main gauche) et le sabre (main droite).
	var lan_chemin: String = jeu.trouver(["gardien", "lanterne"])
	var lan: Node3D = (load(lan_chemin) as PackedScene).instantiate() if lan_chemin != "" else _forme_lanterne()
	jeu.mettre_a_la_taille(lan, 0.42)
	_faire_briller(lan)
	lanterne = OmniLight3D.new()
	lanterne.light_color = Color(1.0, 0.6, 0.32)    # orange chaud (le jaune pâle virait au vert sur l'herbe)
	lanterne.omni_range = 10.0
	lanterne.light_energy = 0.9
	lanterne.omni_attenuation = 1.6                 # la lumière s'éteint doucement : pas de cercle net au sol
	lanterne.shadow_enabled = false  # ombres de lampe : trop coûteuses et laides en rendu web
	var sab_chemin: String = jeu.trouver(["gardien", "sabre"])
	sabre = (load(sab_chemin) as PackedScene).instantiate() if sab_chemin != "" else _forme_sabre()
	jeu.mettre_a_la_taille(sabre, 0.8)
	if NavigxPerso.squelette(modele) != null:
		corps = preload("res://scripts/gardien_anim.gd").new()
		corps.name = "Corps"
		add_child(corps)
		corps.preparer(jeu, modele)
		# Les objets en main : la lanterne pend (elle reste droite, voir corps._balancer_lanterne) ;
		# le sabre, porté comme un vrai sabre : lame vers le bas et l'arrière, le long de la jambe (lisible de dos).
		var lan_p := _poignee(lan, false, 0.0)
		corps.tenir(lan_p, "LeftHand", Vector3.UP)
		corps.lanterne_porteur = lan_p
		lan_p.add_child(lanterne)
		lanterne.position = Vector3(0.15, -0.25, 0.5)   # un peu devant et à côté : le gardien n'est pas brûlé d'orange de près
		corps.tenir(_poignee(sabre, true, 0.85), "RightHand", Vector3(-0.12, -0.85, -0.5))
	else:
		modele.add_child(lan); lan.position = Vector3(-0.45, 0.85, 0.1)
		modele.add_child(lanterne); lanterne.position = Vector3(-0.45, 0.9, 0.1)
		modele.add_child(sabre); sabre.position = Vector3(0.45, 0.9, -0.2); sabre.rotation.x = -0.6


## Met `objet` dans un porteur dont l'origine est la prise en main et l'axe +Y la direction de l'objet.
## allonge = false : prise en haut au centre (lanterne), axe vertical.
## allonge = true : objet long (sabre) ; axe = sa plus grande longueur, de la poignée (le bout le plus bas) vers la pointe,
## remis à la longueur `longueur` (m) ; prise à 8 % depuis la poignée.
func _poignee(objet: Node3D, allonge: bool, longueur: float) -> Node3D:
	var pts: Array[Vector3] = []
	for mi in objet.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var t: Transform3D = objet.transform * jeu._relatif(objet, m)
		for k in m.mesh.get_surface_count():
			for v in m.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				pts.append(t * v)
	if objet is MeshInstance3D and pts.is_empty() and (objet as MeshInstance3D).mesh != null:
		var bm := (objet as MeshInstance3D).mesh.get_aabb()
		for c in 8:
			pts.append(objet.transform * bm.get_endpoint(c))
	var porteur := Node3D.new()
	porteur.name = "Prise_" + objet.name
	porteur.add_child(objet)
	if pts.is_empty():
		return porteur
	var centre := Vector3.ZERO
	for p in pts:
		centre += p
	centre /= pts.size()
	var prise: Vector3
	var axe := Vector3.UP
	if not allonge:
		var haut := -INF
		for p in pts:
			haut = maxf(haut, p.y)
		prise = Vector3(centre.x, haut, centre.z)
	else:
		# Le grand axe : le point le plus loin du centre, puis le plus loin de celui-là.
		var a := centre
		for p in pts:
			if p.distance_squared_to(centre) > a.distance_squared_to(centre): a = p
		var b := a
		for p in pts:
			if p.distance_squared_to(a) > b.distance_squared_to(a): b = p
		var poignee := a if a.y < b.y else b
		var pointe := b if a.y < b.y else a
		axe = (pointe - poignee).normalized()
		var l := poignee.distance_to(pointe)
		if longueur > 0.0 and l > 0.01:
			var e := longueur / l
			objet.transform = Transform3D(Basis().scaled(Vector3.ONE * e), Vector3.ZERO) * objet.transform
			poignee *= e
			pointe *= e
		prise = poignee.lerp(pointe, 0.08)
	var r := Basis(Quaternion(axe, Vector3.UP))
	objet.transform = Transform3D(r, -(r * prise)) * objet.transform
	return porteur


## Un peu de lueur propre sur l'objet (lanterne) : il se voit même loin de la lumière.
func _faire_briller(objet: Node3D) -> void:
	for mi in objet.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for k in m.mesh.get_surface_count():
			var mat := m.get_active_material(k) as StandardMaterial3D
			if mat == null:
				continue
			var d := mat.duplicate() as StandardMaterial3D
			d.emission_enabled = true
			d.emission = Color(1.0, 0.6, 0.25)
			# Lueur orange chaude partout (la texture claire la rendait blanc pâle).
			d.albedo_color = Color(1.0, 0.78, 0.5)
			d.emission = Color(1.0, 0.55, 0.2)
			d.emission_energy_multiplier = 1.6
			d.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED   # le verre transparent la rendait pâle
			m.set_surface_override_material(k, d)
		m.set_meta("navigx_garder", true)   # le style peint ne doit pas éteindre la lampe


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
	lanterne.light_color = Color(1.0, 0.6, 0.32).lerp(Color(0.6, 0.85, 1.0), n / 6.0)


func blesser(depuis: Vector3) -> void:
	if _invincible > 0.0 or jeu.allume:
		return
	vie -= 1
	_invincible = 1.0
	var pousse := (global_position - depuis); pousse.y = 0
	velocity += pousse.normalized() * 7.0 + Vector3.UP * 3.0
	NavigxPunch.impact(global_position + Vector3.UP, 0.6, Color(1, 0.4, 0.3))
	NavigxPunch.flash(Color(0.9, 0.2, 0.15), 0.3)
	if corps != null:
		corps.coup_recu()
	if vie <= 0:
		_tomber()


func _tomber() -> void:
	# On se réveille sur la plage, la lanterne rallumée. Les éclats trouvés restent.
	NavigxUI.annonce("Tu t'es évanoui…", "#ff9a7a")
	if corps != null:
		corps.mourir()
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
	_coup_donne = false
	if corps != null:
		var a: Dictionary = corps.attaquer()
		_attaque = a["duree"]
		_touche = a["duree"] - a["touche"]   # le coup part quand il reste ce temps
		_recharge = a["duree"] * 0.8
	else:
		_attaque = 0.45
		_touche = 0.25
		_recharge = 0.6


func pret_a_frapper() -> bool:
	return _recharge <= 0.0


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
	var v: float = 5.0 if course else 2.2   # = VITESSE_COURSE / VITESSE_MARCHE de gardien_anim.gd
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
	if corps != null:
		corps.mettre_a_jour(Vector3(velocity.x, 0, velocity.z).length(), is_on_floor(), delta)
	_lanterne(delta)
	_aide()
	_camera_interieur(delta)


func _coup(delta: float) -> void:
	if _attaque <= 0.0:
		if corps == null and sabre != null:
			sabre.rotation.x = lerpf(sabre.rotation.x, -0.6, 1.0 - exp(-10.0 * delta))
		return
	_attaque -= delta
	if corps == null and sabre != null:
		sabre.rotation.x = lerpf(-0.6, 1.4, 1.0 - _attaque / 0.45)
	# Le coup touche au milieu du geste, une seule fois.
	if not _coup_donne and _attaque < _touche:
		_coup_donne = true
		var avant := Vector3(sin(modele.rotation.y), 0, cos(modele.rotation.y))
		for c in get_tree().get_nodes_in_group("crabes"):
			var d: Vector3 = (c as Node3D).global_position - global_position
			d.y = 0
			if d.length() < 2.4 and avant.dot(d.normalized()) > 0.2:
				c.toucher(global_position)


## Dans un lieu fermé (cabane, phare), comme dans les jeux de studio :
##  - la caméra monte au-dessus de l'épaule et regarde vers le bas, plus près (on voit la pièce, pas un mur) ;
##  - le toit de la cabane disparaît ; dans le phare, les pans de mur côté caméra et l'escalier au-dessus
##    de la tête se cachent (vue en coupe).
var _dedans := ""
var _hauteur_vue := 1.6
var _sorti := 0.0
func _camera_interieur(delta: float) -> void:
	var lieu := ""
	var phare: Node3D = jeu.phare
	if phare != null and phare.has_meta("lampe"):
		var dp := Vector2(global_position.x - phare.global_position.x, global_position.z - phare.global_position.z).length()
		if dp < 2.3 and global_position.y < phare.global_position.y + 11.2:
			lieu = "phare"
	for b in jeu.get_children():
		if b.has_meta("dispo_type") and b.get_meta("dispo_type") == "batiment":
			var local: Vector3 = (b as Node3D).global_transform.affine_inverse() * global_position
			var dedans_b: bool = local.x > -0.1 and local.z > -0.1 and local.x < 6.1 and local.z < 4.1 and local.y > -0.6 and local.y < 2.5
			var toit := (b as Node3D).find_child("Toit", false, false) as Node3D
			if toit != null:
				toit.visible = not dedans_b
			if dedans_b:
				lieu = "cabane"
	_dedans = lieu
	var haut_voulu := 1.6 if lieu == "" else (2.3 if lieu == "cabane" else 1.9)
	_hauteur_vue = lerpf(_hauteur_vue, haut_voulu, 1.0 - exp(-5.0 * delta))
	camera.hauteur = _hauteur_vue
	# Dedans, le bras de la caméra ne bute pas sur les murs (on les voit en coupe) : sinon il colle au dos du gardien.
	camera._bras.collision_mask = 1 if lieu == "" else 0
	camera._distance_voulue = 5.0 if lieu == "" else (3.4 if lieu == "cabane" else 2.6)
	if lieu != "":
		# Vue de 3/4, pas plongeante : on voit la pièce et le gardien, pas le dessus de sa tête.
		camera.tangage = lerp_angle(camera.tangage, deg_to_rad(-30.0 if lieu == "cabane" else -24.0), 1.0 - exp(-3.0 * delta))
		_sorti = 1.5
	elif _sorti > 0.0:
		# En sortant, la caméra redescend doucement à hauteur d'épaule.
		_sorti -= delta
		camera.tangage = lerp_angle(camera.tangage, deg_to_rad(-12.0), 1.0 - exp(-3.0 * delta))
	# La vue en coupe du phare.
	if phare != null:
		var vers_cam := camera.camera.global_position - phare.global_position
		var a_cam := atan2(vers_cam.x, vers_cam.z)
		for m in get_tree().get_nodes_in_group("phare_mur"):
			(m as Node3D).visible = lieu != "phare" or absf(wrapf(float(m.get_meta("angle")) - a_cam, -PI, PI)) > 1.0
		# Le palier du haut se cache tant qu'on est dessous (la caméra ne passe jamais « dans » le plancher).
		for m in get_tree().get_nodes_in_group("phare_palier"):
			(m as Node3D).visible = lieu != "phare"
		for m in get_tree().get_nodes_in_group("phare_marche"):
			(m as Node3D).visible = lieu != "phare" or float(m.get_meta("y")) < global_position.y - phare.global_position.y + 2.0


func _lanterne(delta: float) -> void:
	# La vie se voit dans la lanterne : moins de portée, plus de vacillement.
	var f := float(vie) / VIE_MAX
	var vacille := (1.0 - f) * 0.6 * (sin(Time.get_ticks_msec() * 0.023) * 0.5 + randf() * 0.5)
	lanterne.light_energy = lerpf(lanterne.light_energy, (0.35 + 0.6 * f) * (1.0 - vacille), 1.0 - exp(-12.0 * delta))
	lanterne.omni_range = lerpf(lanterne.omni_range, 7.0 + 6.0 * f, 1.0 - exp(-4.0 * delta))
