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
		# Repos : une image figée de « marcher » (bras le long du corps). Les idle de la bibliothèque Quaternius
		# passent mal sur le squelette Meshy (mains croisées devant le ventre).
		if _anim.has("marcher"):
			var lib := AnimationLibrary.new()
			lib.add_animation("repos", _repos_depuis(_anim["marcher"]))
			lecteur.add_animation_library("gardien", lib)
			_anim["repos"] = "gardien/repos"
		for k in ["marcher", "courir", "repos"]:
			if _anim.has(k):
				lecteur.get_animation(_anim[k]).loop_mode = Animation.LOOP_LINEAR
	# La lanterne (main gauche) et le sabre (main droite).
	var lan_chemin: String = jeu.trouver(["gardien", "lanterne"])
	var lan: Node3D = (load(lan_chemin) as PackedScene).instantiate() if lan_chemin != "" else _forme_lanterne()
	jeu.mettre_a_la_taille(lan, 0.42)
	_faire_briller(lan)
	lanterne = OmniLight3D.new()
	lanterne.light_color = Color(1.0, 0.62, 0.28)
	lanterne.omni_range = 9.0
	lanterne.light_energy = 2.0
	lanterne.shadow_enabled = false  # ombres de lampe : trop coûteuses et laides en rendu web
	var sab_chemin: String = jeu.trouver(["gardien", "sabre"])
	sabre = (load(sab_chemin) as PackedScene).instantiate() if sab_chemin != "" else _forme_sabre()
	jeu.mettre_a_la_taille(sabre, 0.8)
	if NavigxPerso.squelette(modele) != null:
		# On place les objets sur la pose de repos (bras le long du corps), pas sur la pose en T du modèle.
		if _anim.has("repos"):
			lecteur.play(_anim["repos"])
			lecteur.seek(0.0, true)
		# Lanterne : tenue par sa poignée (le haut), qui pend droite, bien à côté de la cuisse (visible de dos).
		var lan_p := _poignee(lan, false, 0.0)
		if _tenir(lan_p, "main_gauche", Vector3.UP, Vector3(0.14, -0.02, 0.02)):
			lan_p.add_child(lanterne)
			lanterne.position = Vector3(0.1, -0.15, 0.3)   # au milieu de la lanterne, un peu devant (pour éclairer dehors)
		else:
			lan_p.free()
		# Sabre : tenu par la poignée, lame vers l'avant et le haut.
		var sab_p := _poignee(sabre, true, 0.85)
		if not _tenir(sab_p, "main_droite", Vector3(0, 0.75, 0.66).normalized(), Vector3(0, 0, 0.03)):
			sab_p.free()
	else:
		modele.add_child(lan); lan.position = Vector3(-0.45, 0.85, 0.1)
		modele.add_child(lanterne); lanterne.position = Vector3(-0.45, 0.9, 0.1)
		modele.add_child(sabre); sabre.position = Vector3(0.45, 0.9, -0.2); sabre.rotation.x = -0.6
	if lanterne.get_parent() == null:
		add_child(lanterne); lanterne.position = Vector3(-0.45, 1.0, 0.1)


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


## Colle le porteur à l'os de la main ; son axe +Y suit `direction` et sa prise est à `decalage` de la main
## (les deux dans le repère du gardien : devant = +Z, sa gauche = +X), sur la pose actuelle. Vrai si c'est fait.
func _tenir(porteur: Node3D, os: String, direction: Vector3, decalage: Vector3) -> bool:
	var sk := NavigxPerso.squelette(modele)
	var b := NavigxPerso.attacher(modele, porteur, os)
	if b == null:
		return false
	var i := sk.find_bone(b.bone_name)
	var main_g := sk.global_transform * sk.get_bone_global_pose(i)
	var base := modele.global_transform.basis.orthonormalized()
	var voulu := Transform3D(base * Basis(Quaternion(Vector3.UP, direction.normalized())), main_g.origin + base * decalage)
	porteur.transform = main_g.affine_inverse() * voulu
	return true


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


## Une image figée de l'animation `nom` : les mains près des hanches (de face) et les deux pieds au sol.
func _repos_depuis(nom: String) -> Animation:
	var a := lecteur.get_animation(nom)
	var sk := NavigxPerso.squelette(modele)
	var mains := [sk.find_bone("LeftHand"), sk.find_bone("RightHand")]
	var pieds := [sk.find_bone("LeftFoot"), sk.find_bone("RightFoot")]
	var hanches := sk.find_bone("Hips")
	var meilleur_t := 0.0
	var meilleur := INF
	if mains[0] >= 0 and mains[1] >= 0 and hanches >= 0:
		for k in 24:
			var t := a.length * k / 24.0
			lecteur.play(nom)
			lecteur.seek(t, true)
			var hz := sk.get_bone_global_pose(hanches).origin.z
			var e := absf(sk.get_bone_global_pose(mains[0]).origin.z - hz) + absf(sk.get_bone_global_pose(mains[1]).origin.z - hz)
			if pieds[0] >= 0 and pieds[1] >= 0:
				e += 3.0 * absf(sk.get_bone_global_pose(pieds[0]).origin.y - sk.get_bone_global_pose(pieds[1]).origin.y)
			if e < meilleur:
				meilleur = e
				meilleur_t = t
	var f := Animation.new()
	f.length = 0.1
	for t in a.get_track_count():
		var type := a.track_get_type(t)
		if type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var i := f.add_track(type)
		f.track_set_path(i, a.track_get_path(t))
		match type:
			Animation.TYPE_POSITION_3D:
				f.position_track_insert_key(i, 0.0, a.position_track_interpolate(t, meilleur_t))
			Animation.TYPE_ROTATION_3D:
				f.rotation_track_insert_key(i, 0.0, a.rotation_track_interpolate(t, meilleur_t))
			Animation.TYPE_SCALE_3D:
				f.scale_track_insert_key(i, 0.0, a.scale_track_interpolate(t, meilleur_t))
	return f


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
