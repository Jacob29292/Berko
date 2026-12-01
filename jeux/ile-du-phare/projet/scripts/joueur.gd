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
# Interface dans le monde (2e passe) : pas de barres ni de chiffres à l'écran.
var _eclats_ceinture: Array = []   # [cristal, lumière] par attache de la ceinture
var _indic: Label3D                # l'indication peinte près de l'objet (« E · ouvrir »)
var _indic_voulu := ""
var indications := true          # false : pas d'indication peinte (tournage de la bande-annonce)
var _indic_force := 0.0           # s : un message imposé (« il manque des éclats »)
var carte: CartePapier
var _mat_cristal: StandardMaterial3D
var _flamme: Node3D
var _chapeau: MeshInstance3D
var _verre: ShaderMaterial


func _ready() -> void:
	add_to_group("joueur")
	collision_mask = 1 | 4     # le sol et les décors (1) + les crabes (couche 3)
	var forme := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	forme.shape = cap; forme.position.y = 0.9
	add_child(forme)
	_modele()
	camera = NavigxCamera.suivre(self, 5.0)
	_indic = Label3D.new()
	_indic.name = "IndicationPeinte"
	_indic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if NavigxUI.police_texte != null:
		_indic.font = NavigxUI.police_texte
	_indic.font_size = 64
	_indic.pixel_size = 0.0042
	_indic.no_depth_test = true      # toujours lisible, même si un rocher passe devant
	_indic.render_priority = 5
	_indic.outline_size = 18
	_indic.modulate = Color(0.96, 0.89, 0.72, 0.0)
	_indic.outline_modulate = Color(0.24, 0.14, 0.07, 0.0)
	_indic.top_level = true
	_indic.visible = false
	add_child(_indic)
	carte = CartePapier.new()
	carte.jeu = jeu
	add_child(carte)


var _v2 := false


func _modele() -> void:
	var chemin: String = jeu.trouver(["gardien", "rig"])
	# Le gardien v2 (semaine 3) : corps refait en A-pose (manteau ciré, grosses mains), rig Meshy.
	if ResourceLoader.exists("res://modeles/gardien-v2/gardien-v2-corps.glb") and not OS.get_cmdline_user_args().has("--ancien-gardien"):
		chemin = "res://modeles/gardien-v2/gardien-v2-corps.glb"
		_v2 = true
	if chemin != "":
		modele = (load(chemin) as PackedScene).instantiate()
	else:
		modele = Node3D.new()
		var c := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.35; cm.height = 1.8
		c.mesh = cm; c.position.y = 0.9
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.85, 0.7, 0.2); c.material_override = m
		modele.add_child(c)
	add_child(modele)
	if _v2:
		# Le manteau tire vers l'ocre du concept (la texture Meshy est un peu brune la nuit).
		for mi in modele.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			for i in m3.mesh.get_surface_count():
				var mat := m3.get_active_material(i)
				if mat is BaseMaterial3D:
					var md := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
					md.albedo_color = Color(1.18, 0.98, 0.66)   # plus d'ocre : sous la lune il virait au beige-gris
					# Détail de près (2e passe) : la trame du tissu (sergé doux, fils d'environ 9 mm) sur le manteau,
					# le chapeau et le tablier seulement (masque tiré de la texture : pas sur la peau, la barbe, le cuir).
					if ResourceLoader.exists("res://modeles/gardien-v2/trame-tissu.png") and not OS.get_cmdline_user_args().has("--sans-trame"):
						md.detail_enabled = true
						md.detail_albedo = load("res://modeles/gardien-v2/trame-tissu.png")
						md.detail_mask = load("res://modeles/gardien-v2/gardien-v2-masque-tissu.png")
						md.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
						md.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
						md.uv2_triplanar = true
						md.uv2_triplanar_sharpness = 4.0
						md.uv2_scale = Vector3(14, 14, 14)
					m3.set_surface_override_material(i, md)
	jeu.mettre_a_la_taille(modele, 1.8)
	# La lanterne (main gauche) et le sabre (main droite).
	var lan_chemin: String = jeu.trouver(["gardien", "lanterne"])
	var lan: Node3D
	if OS.get_cmdline_user_args().has("--ancienne-lanterne") and lan_chemin != "":
		lan = (load(lan_chemin) as PackedScene).instantiate()
		jeu.mettre_a_la_taille(lan, 0.42)
		_faire_briller(lan)
	else:
		# 2e passe : la lanterne faite en code (cage sombre, verre qui luit, flamme) : de dos on lit sa forme.
		lan = KitObjets.lanterne_main()
		jeu.mettre_a_la_taille(lan, 0.42)
		_flamme = lan.get_node_or_null("Flamme")
		var vr := lan.get_node_or_null("Verre") as MeshInstance3D
		if vr != null:
			_verre = vr.material_override as ShaderMaterial
	lanterne = OmniLight3D.new()
	lanterne.light_color = Color(1.0, 0.52, 0.24)    # orange chaud (le jaune pâle virait au vert sur l'herbe)
	lanterne.omni_range = 10.0
	lanterne.light_energy = 0.7
	lanterne.omni_attenuation = 1.6                 # la lumière s'éteint doucement : pas de cercle net au sol
	lanterne.shadow_enabled = false  # ombres de lampe : trop coûteuses et laides en rendu web
	var sab_chemin: String = jeu.trouver(["gardien", "sabre"])
	# Le sabre fait en code (acier patiné, garde en laiton, poignée en cuir) ; le modèle acheté avait une lame bleue.
	sabre = _sabre_peint() if not OS.get_cmdline_user_args().has("--ancien-sabre") else ((load(sab_chemin) as PackedScene).instantiate() if sab_chemin != "" else _forme_sabre())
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
		if not OS.get_cmdline_user_args().has("--sans-tenue"):
			_habiller()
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
	lanterne.light_color = Color(1.0, 0.52, 0.24).lerp(Color(0.6, 0.85, 1.0), n / 6.0)
	# L'éclat va sur sa ceinture : un petit cristal qui luit (on compte les éclats en regardant le gardien).
	if n >= 1 and n <= _eclats_ceinture.size():
		var cr: Node3D = _eclats_ceinture[n - 1][0]
		var lu: OmniLight3D = _eclats_ceinture[n - 1][1]
		var echelle := cr.scale
		var montrer := func() -> void:
			cr.visible = true
			lu.visible = true
			cr.scale = echelle * 0.1
			create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(cr, "scale", echelle, 0.6)
		# L'éclat jaillit du coffre et vole en arc jusqu'à sa place sur la ceinture (avec sa lueur).
		if jeu.has_meta("dernier_coffre") and cr.is_inside_tree():
			var vol := MeshInstance3D.new()
			vol.mesh = (cr as MeshInstance3D).mesh
			vol.material_override = (cr as MeshInstance3D).material_override.duplicate()
			(vol.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0
			vol.top_level = true
			add_child(vol)
			var lv := OmniLight3D.new(); lv.light_color = Color(0.55, 0.82, 1.0); lv.light_energy = 1.6; lv.omni_range = 3.0
			vol.add_child(lv)
			var depart: Vector3 = jeu.get_meta("dernier_coffre")
			vol.global_position = depart
			vol.scale = Vector3.ONE * 2.2
			var vole := func(u: float) -> void:
				var arrivee := cr.global_position
				var sommet := (depart + arrivee) / 2.0 + Vector3(0, 1.6, 0)
				var a1 := depart.lerp(sommet, u); var a2 := sommet.lerp(arrivee, u)
				vol.global_position = a1.lerp(a2, u)
				vol.rotation.y = u * 9.0
				vol.scale = Vector3.ONE * lerpf(2.2, 1.0, u)
			var tv := create_tween()
			tv.tween_interval(0.35)
			tv.tween_method(vole, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tv.tween_callback(func() -> void:
				vol.queue_free()
				montrer.call())
		else:
			montrer.call()
	if corps != null:
		corps.regard_ceinture = 1.6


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
			KEY_M, KEY_TAB: carte.basculer()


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
			# Pas de chiffre à l'écran : il regarde sa ceinture, et l'indication peinte de la porte le dit.
			_indic_voulu = "Il manque des éclats"
			_indic_force = 2.5
			if corps != null:
				corps.regard_ceinture = 1.8


func _haut_porte() -> Vector3:
	var pp: Vector3 = jeu._porte_phare
	return Vector3(pp.x, float(jeu.hauteur(pp.x, pp.z)) + 2.7, pp.z)


func _aide(delta: float) -> void:
	# Interface dans le monde : l'indication est peinte près de l'objet (texte crème, contour brun), elle apparaît en
	# fondu quand on s'approche et s'efface quand on s'éloigne. Plus rien en bas de l'écran.
	var ou := Vector3.INF
	var texte := ""
	for c in get_tree().get_nodes_in_group("coffres"):
		if not c.get_meta("ouvert", false) and (c as Node3D).global_position.distance_to(global_position) < 2.8:
			ou = (c as Node3D).global_position + Vector3(0, 1.35, 0)
			texte = "E  ouvrir"
	if texte == "" and jeu.pres_du_phare(global_position) and not jeu.allume:
		ou = _haut_porte()
		texte = "E  rallumer" if jeu.eclats >= 3 else "E  la porte"
	_indic_force = maxf(0.0, _indic_force - delta)
	if _indic_force > 0.0:
		texte = _indic_voulu
		if ou == Vector3.INF:
			ou = _haut_porte()
	if not indications or not NavigxUI.en_jeu or (carte != null and carte.ouverte):
		texte = ""
	if texte != "":
		_indic.text = texte
		_indic.global_position = ou + Vector3(0, 0.04 * sin(Time.get_ticks_msec() * 0.002), 0)
		# Jamais plus grand que 6 % de la hauteur de l'écran (de près, dans une porte, il devenait géant et coupé).
		var cam3 := get_viewport().get_camera_3d()
		if cam3 != null:
			var dcam := maxf(0.3, cam3.global_position.distance_to(_indic.global_position))
			var haut_ecran := 2.0 * dcam * tan(deg_to_rad(cam3.fov) / 2.0)
			_indic.pixel_size = minf(0.0042, 0.06 * haut_ecran / float(_indic.font_size))
	var cible := 1.0 if texte != "" else 0.0
	var al := lerpf(_indic.modulate.a, cible, 1.0 - exp(-6.0 * delta))
	_indic.modulate.a = al
	_indic.outline_modulate.a = al
	_indic.visible = al > 0.01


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
	if carte != null and carte.ouverte:
		v = 1.2      # il marche doucement, la carte dépliée devant lui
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
	# Monter les petites marches (jusqu'à 50 cm : bord du quai depuis le sable, dalles des ruines, rebords de rochers) :
	# le corps du joueur ne sait pas « enjamber », il restait coincé contre le moindre rebord (vu par le testeur).
	if is_on_wall() and dir.length() > 0.1 and velocity.y <= 0.5:
		var avance := dir.normalized() * 0.3
		for haut in [0.25, 0.5]:
			if not test_move(global_transform, Vector3.UP * haut) and not test_move(global_transform.translated(Vector3.UP * haut), avance):
				global_position += Vector3.UP * haut + avance * 0.5
				velocity.y = 0.0
				break
	if dir.length() > 0.1:
		# Pivot progressif : le corps tourne à vitesse limitée (les pieds ont le temps de se replanter), plus vite
		# en course qu'à l'arrêt ; pas de demi-tour instantané (les pieds tordus à 60° dans les virages).
		var voulu := atan2(dir.x, dir.z)
		var ecart := wrapf(voulu - modele.rotation.y, -PI, PI)
		var vmax := lerpf(5.0, 8.0, clampf(Vector2(velocity.x, velocity.z).length() / 5.0, 0.0, 1.0)) * delta
		var pas := clampf(ecart * (1.0 - exp(-10.0 * delta)), -vmax, vmax)
		modele.rotation.y = wrapf(modele.rotation.y + pas, -PI, PI)
	_coup(delta)
	if corps != null:
		corps.mettre_a_jour(Vector3(velocity.x, 0, velocity.z).length(), is_on_floor(), delta)
	_lanterne(delta)
	_aide(delta)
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


## Dans un lieu fermé (cabane, phare) : la MÊME caméra 3e personne qu'à l'extérieur, derrière l'épaule, avec les vrais
## murs et plafonds (immersion). Elle se rapproche un peu et remonte légèrement ; dans l'escalier du phare, plus courte
## et un peu plus haute. Le bras de la caméra (SpringArm3D, sphère) bute sur tous les murs, plafonds et marches.
var _dedans := ""
var _hauteur_vue := 1.6
func _camera_interieur(delta: float) -> void:
	var lieu := ""
	var phare: Node3D = jeu.phare
	if phare != null and phare.has_meta("escalier"):
		var e: Dictionary = phare.get_meta("escalier")
		var rel := global_position - phare.global_position
		if Vector2(rel.x, rel.z).length() < float(e["interieur"]) and rel.y < float(phare.get_meta("hauteur_salle")) + 4.0:
			lieu = "escalier" if rel.y > 0.6 and rel.y < float(phare.get_meta("hauteur_salle")) - 0.3 else "phare"
	for b in jeu.get_children():
		if b.has_meta("dispo_type") and b.get_meta("dispo_type") == "batiment":
			var local: Vector3 = (b as Node3D).global_transform.affine_inverse() * global_position
			var taille: Vector2 = b.get_meta("taille", Vector2(12, 9))
			if local.x > -0.1 and local.z > -0.1 and local.x < taille.x + 0.1 and local.z < taille.y + 0.1 and local.y > -0.6 and local.y < 3.5:
				lieu = "cabane"
	_dedans = lieu
	# Dans l'escalier : la caméra se met côté vide (l'épaule vers le centre de la tour), plus courte et plus haute,
	# pour ne pas se coller au mur extérieur dans la courbe.
	# Dedans (2e passe, critique du testeur) : la caméra passe « par-dessus l'épaule » — décalée sur le côté, à hauteur
	# de tête, presque à l'horizontale — au lieu de plonger sur le chapeau (on ne voyait qu'un disque ocre).
	if lieu == "escalier":
		var vers_centre := phare.global_position - global_position
		vers_centre.y = 0
		var droite := camera.global_basis.x
		camera.epaule = 0.85 if droite.dot(vers_centre) > 0.0 else -0.85
		camera.tangage = lerp_angle(camera.tangage, deg_to_rad(-6.0), 1.0 - exp(-2.5 * delta))
	elif lieu != "":
		camera.epaule = 0.8
		camera.tangage = lerp_angle(camera.tangage, deg_to_rad(-7.0), 1.0 - exp(-2.5 * delta))
	else:
		camera.epaule = 0.55
	# Plus la caméra est près (bras raccourci par un mur, un montant de porte), moins elle se décale sur le côté :
	# sinon, à 70 cm, le gardien sortait de l'image (vu par le test caméra).
	camera.epaule *= clampf((camera.distance - 0.5) / 2.0, 0.15, 1.0)
	var haut_voulu: float = {"": 1.6, "cabane": 1.55, "phare": 1.55, "escalier": 1.65}[lieu]
	# Sous le plancher de la salle (fin de l'escalier) : la caméra redescend à hauteur d'épaule pour passer la trémie.
	if lieu == "escalier" and global_position.y - phare.global_position.y > float(phare.get_meta("hauteur_salle")) - 3.6:
		haut_voulu = 1.5
	_hauteur_vue = lerpf(_hauteur_vue, haut_voulu, 1.0 - exp(-4.0 * delta))
	camera.hauteur = _hauteur_vue
	var dist: float = {"": 5.0, "cabane": 3.0, "phare": 3.4, "escalier": 2.6}[lieu]
	# Aux portes : la caméra anticipe et se rapproche en douceur quand le gardien approche d'une porte.
	var proche := INF
	for b in jeu.get_children():
		if b.has_meta("portes"):
			for pt in b.get_meta("portes"):
				var monde: Vector3 = pt if b.has_meta("dispo_type") else (b as Node3D).global_transform * (pt as Vector3)
				var dp: Vector3 = monde - global_position
				if absf(dp.y) < 2.5:
					proche = minf(proche, Vector2(dp.x, dp.z).length())
	if proche < 4.5:
		dist = minf(dist, lerpf(2.7 if _dedans != "" else 2.2, dist, clampf((proche - 1.0) / 3.5, 0.0, 1.0)))   # dedans : pas trop près (le chapeau remplissait l'image)
	camera._distance_voulue = dist
	# Un crabe tout près de la caméra (entre elle et le gardien) : il s'efface presque entièrement, sinon l'écran se
	# remplissait d'une carapace rouge géante.
	var sty = get_node_or_null("/root/NavigxStyle")
	if sty != null and camera.camera != null:
		for cr in get_tree().get_nodes_in_group("crabes"):
			var dcr := camera.camera.global_position.distance_to((cr as Node3D).global_position + Vector3.UP * 0.5)
			var voulu := 0.9 if dcr < 1.8 else 0.0
			if cr.get_meta("fondu_cam", 0.0) != voulu:
				cr.set_meta("fondu_cam", voulu)
				sty.estomper(cr, voulu)
	# Caméra tout près (dedans, contre un mur) : seul le chapeau s'efface en trame, pour voir devant lui.
	if _chapeau != null and camera.camera != null:
		var dch := camera.camera.global_position.distance_to(global_position + Vector3.UP * 1.8)
		_chapeau.set_instance_shader_parameter("fondu", clampf((1.5 - dch) / 0.4, 0.0, 0.7))   # seulement tout près : sinon on voyait le crâne rose à travers la trame


func _lanterne(delta: float) -> void:
	# La vie se voit dans la lanterne : moins de portée, plus de vacillement.
	var f := float(vie) / VIE_MAX
	if corps != null:
		corps.blessure = clampf((1.0 - f) * 1.25 - 0.1, 0.0, 1.0)   # se lit sur le corps (gardien_anim.gd, Vivant)
	var vacille := (1.0 - f) * 0.6 * (sin(Time.get_ticks_msec() * 0.023) * 0.5 + randf() * 0.5)
	lanterne.light_energy = lerpf(lanterne.light_energy, (0.28 + 0.45 * f) * (1.0 - vacille), 1.0 - exp(-12.0 * delta))
	# La flamme et le verre suivent la lumière : quand il est blessé, la flamme rapetisse et tremble.
	var vif := lanterne.light_energy / 0.73
	if _flamme != null:
		_flamme.scale = Vector3(1.0, 1.0, 1.0) * clampf(0.55 + 0.5 * vif, 0.4, 1.1) * Vector3(1.0, 1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.03), 1.0)
	if _verre != null:
		_verre.set_shader_parameter("force", clampf(0.45 + 0.6 * vif, 0.35, 1.1))
	lanterne.omni_range = lerpf(lanterne.omni_range, 7.0 + 6.0 * f, 1.0 - exp(-4.0 * delta))


## La tenue du gardien en morceaux, attachés aux os (semaine 3) : chapeau ciré à large bord (tête), écharpe rouge
## brique avec deux bouts qui pendent (cou), ceinture de cuir à boucle de laiton avec clé, gourde et corne (hanches).
## Faits en code avec le kit (shader peint) : silhouette lisible de loin (chapeau + lanterne).
func _habiller() -> void:
	var sk: Skeleton3D = corps.sk
	var os_pos := func(nom: String) -> Vector3:
		var i := sk.find_bone(nom)
		return sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else Vector3.INF
	var tete: Vector3 = os_pos.call("Head")
	var cou: Vector3 = os_pos.call("Neck")
	var hanches: Vector3 = os_pos.call("Hips")
	if tete == Vector3.INF or cou == Vector3.INF or hanches == Vector3.INF:
		var noms := []
		for i in sk.get_bone_count(): noms.append(sk.get_bone_name(i))
		print("TENUE : os introuvables ", noms)
		return
	var rot := Basis(Vector3.UP, modele.global_rotation.y)
	var avant := rot * Vector3(0, 0, 1)
	# La taille de la tête et des hanches d'après l'écart des épaules et des cuisses (le gardien a une grosse tête).
	var ep_g: Vector3 = os_pos.call("LeftUpperArm"); var ep_d: Vector3 = os_pos.call("RightUpperArm")
	var cu_g: Vector3 = os_pos.call("LeftUpperLeg"); var cu_d: Vector3 = os_pos.call("RightUpperLeg")
	var epaules := ep_g.distance_to(ep_d) if ep_g != Vector3.INF and ep_d != Vector3.INF else 0.4
	var bassin := cu_g.distance_to(cu_d) if cu_g != Vector3.INF and cu_d != Vector3.INF else 0.25
	var hd := maxf(epaules * 0.95, 0.3)                        # « taille de tête » (m)
	var poser_sur := func(nom_os: String, noeud: Node3D, ou: Vector3) -> void:
		var b := BoneAttachment3D.new(); b.bone_name = nom_os; b.name = "Tenue_" + nom_os
		sk.add_child(b)
		b.add_child(noeud)
		# La pose de l'os maintenant (l'attache ne sera à jour qu'à la prochaine image).
		var os_g := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(nom_os))
		noeud.transform = os_g.affine_inverse() * Transform3D(rot, ou)
	# Le chapeau ciré (sou'wester) : calotte ronde, large bord plus long derrière, jugulaire.
	var ocre := Color(0.72, 0.57, 0.24)
	var st := KitBois._lot()
	var rb := hd * 0.72     # bord réduit de 15 % : en intérieur, il prenait trop de place dans l'image
	KitObjets.cylindre(st, Transform3D(Basis(Vector3.RIGHT, -0.16) * Basis.from_scale(Vector3(1.0, 1.0, 1.2)), Vector3(0, 0, -hd * 0.1)), rb, rb * 0.92, hd * 0.05, ocre.darkened(0.08), 24, 0.25)
	# Calotte plus haute (2e passe) : le haut de la tête la perçait (un point rose au sommet du chapeau, vu de haut).
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, -hd * 0.02, 0)), hd * 0.5, hd * 0.45, hd * 0.34, ocre, 20, 0.2)
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, hd * 0.32, 0)), hd * 0.45, hd * 0.3, hd * 0.12, ocre.lightened(0.05), 20, 0.0)
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, hd * 0.01, 0)), hd * 0.47, hd * 0.47, hd * 0.05, ocre.darkened(0.35), 20, 0.0)
	var chapeau := Node3D.new(); chapeau.name = "Chapeau"
	_chapeau = KitBois._fermer(chapeau, st, "Chapeau")
	# (le « point rose » était le crâne chauve du modèle, plus large et plus haut que l'ancienne calotte)
	poser_sur.call("Head", chapeau, tete + Vector3.UP * hd * 0.36 + avant * hd * 0.02)   # un peu en avant : le front perçait la calotte (point rose)
	# L'écharpe : un gros boudin autour du cou, deux bouts qui pendent devant à gauche.
	var brique := Color(0.58, 0.2, 0.14)
	var se := KitBois._lot()
	KitObjets.tore(se, Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(0, hd * 0.02, hd * 0.05)), hd * 0.42, hd * 0.12, brique, 18, 6)
	for k in 2:
		var x := hd * (0.12 + k * 0.14)
		KitDecor._poutre(se, Vector3(x, -hd * 0.05, hd * 0.36), Vector3(x + hd * 0.05, -hd * (0.7 - k * 0.15), hd * 0.46), hd * 0.16, hd * 0.05, brique.darkened(k * 0.08), 0.0, 0.1)
	var echarpe := Node3D.new(); echarpe.name = "Echarpe"
	KitBois._fermer(echarpe, se, "Echarpe")
	poser_sur.call("Neck", echarpe, cou + Vector3.UP * hd * 0.05)
	# La ceinture, sa boucle et les outils accrochés.
	var cuir := Color(0.3, 0.19, 0.11)
	var sc := KitBois._lot()
	var rc := maxf(bassin * 1.6, hd * 0.78)
	KitObjets.cylindre(sc, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.78)), Vector3.ZERO), rc, rc, hd * 0.2, cuir, 24, 0.1)
	KitBois.boite(sc, Transform3D(Basis(), Vector3(0, hd * 0.0, rc * 0.79)), Vector3(0.09, 0.075, 0.025), Color(0.55, 0.46, 0.28), 0.008, 0.0)
	# Grosse clé (côté gauche), gourde (côté droit), corne à poudre (derrière).
	var cle_p := Vector3(-rc * 0.95, -hd * 0.1, rc * 0.2)
	KitDecor._poutre(sc, cle_p, cle_p + Vector3(0, -hd * 0.55, 0), hd * 0.05, hd * 0.05, Color(0.35, 0.33, 0.3))
	KitObjets.tore(sc, Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), cle_p + Vector3(0, hd * 0.02, 0)), hd * 0.09, hd * 0.025, Color(0.35, 0.33, 0.3), 12, 4)
	KitBois.boite(sc, Transform3D(Basis(), cle_p + Vector3(0, -hd * 0.5, hd * 0.06)), Vector3(hd * 0.04, hd * 0.12, hd * 0.12), Color(0.35, 0.33, 0.3), hd * 0.01, 0.0)
	var gourde := Vector3(rc * 0.95, -hd * 0.32, rc * 0.1)
	KitObjets.cylindre(sc, Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), gourde + Vector3(hd * 0.1, 0, 0)), hd * 0.22, hd * 0.22, hd * 0.2, Color(0.5, 0.36, 0.2), 16, 0.2)
	KitObjets.cylindre(sc, Transform3D(Basis(), gourde + Vector3(0, hd * 0.2, 0)), hd * 0.05, hd * 0.05, hd * 0.1, Color(0.2, 0.14, 0.1), 8, 0.0)
	# (La corne à poudre est retirée : de dos, elle faisait une corne blanche bizarre.)
	var ceinture := Node3D.new(); ceinture.name = "Ceinture"
	KitBois._fermer(ceinture, sc, "Ceinture")
	poser_sur.call("Hips", ceinture, hanches + Vector3.UP * hd * 0.02)
	# Les 3 attaches des éclats de lentille, derrière à gauche sur la ceinture (on les voit de dos, caméra derrière) :
	# un petit godet de cuir vide ; l'éclat trouvé y brille (interface dans le monde, voir recevoir_eclat).
	var mat_cristal := StandardMaterial3D.new()
	mat_cristal.albedo_color = Color(0.45, 0.68, 0.85)
	mat_cristal.emission_enabled = true
	mat_cristal.emission = Color(0.45, 0.78, 1.0)
	mat_cristal.emission_energy_multiplier = 0.45
	mat_cristal.roughness = 0.15
	_mat_cristal = mat_cristal
	for k in 3:
		var th := deg_to_rad(205.0 + k * 24.0)
		var pos := Vector3(sin(th) * rc * 1.04, -hd * 0.06, cos(th) * rc * 0.78 * 1.04)
		var sg := KitBois._lot()
		KitObjets.cylindre(sg, Transform3D(Basis(), Vector3(0, -hd * 0.07, 0)), hd * 0.06, hd * 0.075, hd * 0.11, cuir.darkened(0.15), 10, 0.25)
		var godet := Node3D.new()
		godet.name = "Godet%d" % k
		KitBois._fermer(godet, sg, "Godet")
		var cristal := MeshInstance3D.new()
		cristal.name = "Eclat%d" % k
		cristal.mesh = _cristal_mesh(hd * 0.24, hd * 0.06)
		cristal.material_override = mat_cristal
		cristal.position = Vector3(0, hd * 0.02, 0)
		cristal.rotation = Vector3(0.15 * (k - 1), k * 0.7, 0.1)
		cristal.visible = false
		godet.add_child(cristal)
		var lu := OmniLight3D.new()
		lu.light_color = Color(0.5, 0.8, 1.0)
		lu.light_energy = 0.12
		lu.omni_range = 0.9
		lu.shadow_enabled = false
		lu.visible = false
		lu.position = Vector3(0, hd * 0.1, 0)
		godet.add_child(lu)
		_eclats_ceinture.append([cristal, lu])
		poser_sur.call("Hips", godet, hanches + Vector3.UP * hd * 0.02 + rot * pos)
		for m in godet.find_children("*", "MeshInstance3D", true, false):
			m.set_meta("navigx_garder", true)
	for mi in [chapeau, echarpe, ceinture]:
		for m in (mi as Node3D).find_children("*", "MeshInstance3D", true, false):
			m.set_meta("navigx_garder", true)


## Un sabre d'abordage (0,85 m, le long de +Y, poignée en bas) : lame courbe d'acier gris patiné avec un tranchant
## clair, garde en laiton en coquille, poignée en cuir tressé, pommeau.
func _sabre_peint() -> Node3D:
	var st := KitBois._lot()
	var cuir := Color(0.28, 0.17, 0.1)
	var laiton := Color(0.62, 0.5, 0.28)
	var acier := Color(0.6, 0.58, 0.55)   # acier patiné, un peu chaud (sinon la lune le rend bleu)
	KitObjets.ellipsoide(st, Transform3D(Basis(), Vector3(0, 0.0, 0)), Vector3(0.028, 0.03, 0.028), laiton, Color(-1, 0, 0), 6, 10)
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, 0.01, 0)), 0.02, 0.018, 0.15, cuir, 10, 0.1)
	for k in 5:
		KitObjets.tore(st, Transform3D(Basis(), Vector3(0, 0.03 + k * 0.026, 0)), 0.02, 0.004, cuir.darkened(0.3), 10, 4)
	KitObjets.ellipsoide(st, Transform3D(Basis(), Vector3(0.0, 0.17, 0.02)), Vector3(0.05, 0.02, 0.07), laiton, Color(-1, 0, 0), 6, 12)
	KitDecor._poutre(st, Vector3(0, 0.17, 0.06), Vector3(0, 0.03, 0.05), 0.01, 0.012, laiton)
	# La lame : 6 tronçons qui se courbent, le dos épais et le tranchant clair.
	var prec := Vector3(0, 0.18, 0)
	for k in 6:
		var t := float(k + 1) / 6.0
		var p := Vector3(0, 0.18 + t * 0.67, -0.06 * t * t)
		var larg := lerpf(0.042, 0.03, t) if k < 5 else 0.018
		KitDecor._poutre(st, prec, p, larg * 1.3, 0.012, acier.darkened(0.08 * (1.0 - t)), 0.0, 0.0)
		KitDecor._poutre(st, prec + Vector3(0, 0, larg * 0.6), p + Vector3(0, 0, larg * 0.6), larg * 0.3, 0.008, acier.lightened(0.5), 0.0, 0.0)
		prec = p
	var n := Node3D.new(); n.name = "Sabre"
	var mi := KitBois._fermer(n, st, "Sabre")
	mi.set_meta("navigx_garder", true)
	return n


## Un éclat de lentille : un cristal à 6 faces, pointu aux deux bouts (plus long en haut).
static func _cristal_mesh(h: float, r: float) -> ArrayMesh:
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


func _process(_delta: float) -> void:
	# Les éclats de la ceinture respirent doucement (lueur qui pulse).
	if _mat_cristal != null:
		_mat_cristal.emission_energy_multiplier = 0.4 + 0.15 * sin(Time.get_ticks_msec() * 0.003)   # lueur discrète (c'étaient deux lampes)
