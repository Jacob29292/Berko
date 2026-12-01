extends SceneTree
# Mesures indépendantes du gardien (outil de développement), en temps réel, à chaque image affichée :
#   - glissement des pieds en marche et en course (vitesse du pied d'appui ÷ vitesse du corps) ;
#   - pieds parallèles (écart d'angle entre les deux pieds, au repos et en marche) ;
#   - poignée : distance entre la prise de la lanterne / du sabre et la paume, pendant toutes les actions.
#   godot --path . -s res://outils/mesure_pieds.gd
var n := 0
var t := 0.0
var j: CharacterBody3D
var phase := ""
var echant := {}            # phase → liste de [temps, pos pied G, pos pied D, vitesse corps]
var angles := {}            # phase → liste d'écarts d'angle
var poignees: Array[float] = []
var images := ""
var cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
			DirAccess.make_dir_recursive_absolute(images)
	root.add_child(load("res://main.tscn").instantiate())


func _touche(k: Key, bas: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.keycode = k; e.pressed = bas
	Input.parse_input_event(e)


func _os(nom: String) -> Transform3D:
	var sk: Skeleton3D = j.corps.sk
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(nom))


func _cap(tr: Transform3D) -> float:
	# Direction du pied (vers les orteils) projetée au sol.
	var sk: Skeleton3D = j.corps.sk
	var orteils := sk.find_bone("LeftToes")
	var d := tr.basis.z
	return atan2(d.x, d.z)


func _physics_process(delta: float) -> bool:
	n += 1
	t += delta
	if n == 15:
		var ui = root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
		ui.pause_active = false
	if n == 40:
		for c in root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c and "corps" in c and c.corps != null:
				j = c
		j.camera.sensibilite = 0.0
		# Sol plat de test, très grand, en hauteur (loin de tout relief) : la mesure n'est faussée ni par les pentes
		# ni par les obstacles.
		if not OS.get_cmdline_user_args().has("--sur-l-ile"):
			var plat := StaticBody3D.new(); var f := CollisionShape3D.new(); var bx := BoxShape3D.new()
			bx.size = Vector3(400, 1, 400); f.shape = bx; plat.add_child(f)
			root.get_child(root.get_child_count() - 1).add_child(plat)
			plat.global_position = Vector3(0, 59.5, 0)
			j.global_position = Vector3(0, 60.2, 150.0)
			j.velocity = Vector3.ZERO
			j.corps.sol_fixe = 60.0
			j.camera.lacet = 0.0
		phase = "repos"
	if j == null:
		return false
	if n == 120:
		phase = ""
		_touche(KEY_W, true)
	if n == 170: phase = "marche"
	if n == 320:
		phase = ""; _touche(KEY_SHIFT, true)
	if n == 440: phase = "course"
	if n == 600:
		phase = ""; _touche(KEY_SHIFT, false); _touche(KEY_W, false)
	if n == 600:
		phase = "virage"; _touche(KEY_W, true)
	if n == 610:
		j.camera.lacet += PI * 0.75        # virage serré : 135° d'un coup (la souris)
	if n == 640:
		_touche(KEY_W, false)
		phase = "attaque"
		j._recharge = 0.0
		j._frapper()
	if n == 700:
		_bilan()
		return true
	if images != "" and j != null and n >= 130 and n % 3 == 0:
		if cam == null:
			cam = Camera3D.new(); cam.fov = 45.0
			root.get_child(root.get_child_count() - 1).add_child(cam); cam.current = true
		var c3 := (n / 150) % 2 == 0
		var off := Vector3(3.2, 1.0, 0.0) if c3 else Vector3(2.3, 1.2, -2.3)
		cam.global_position = j.global_position + off
		cam.look_at(j.global_position + Vector3(0, 0.8, 0), Vector3.UP)
		root.get_viewport().get_texture().get_image().save_png(images.path_join("img-%04d.png" % n))
	if not _relie and j != null:
		j.corps.sk.skeleton_updated.connect(_echantillon)
		_relie = true
	return false


var _relie := false
var _dernier_n := -1


## Lue après l'animation ET les modificateurs (IK, pieds au sol) : la pose réellement affichée.
func _echantillon() -> void:
	if phase == "" or n == _dernier_n:
		return
	_dernier_n = n
	var g := _os("LeftFoot"); var d := _os("RightFoot")
	var v := Vector2(j.velocity.x, j.velocity.z).length()
	if not echant.has(phase):
		echant[phase] = []; angles[phase] = []
	var sk0: Skeleton3D = j.corps.sk
	var lg := sk0.get_bone_global_pose(sk0.find_bone("LeftFoot")).origin
	var ld := sk0.get_bone_global_pose(sk0.find_bone("RightFoot")).origin
	# Hauteur au-dessus du SOL sous le pied (le terrain monte et descend : une hauteur absolue fausse tout).
	var hg: float = g.origin.y - j.corps.sol(g.origin.x, g.origin.z)
	var hdd: float = d.origin.y - j.corps.sol(d.origin.x, d.origin.z)
	echant[phase].append([t, g.origin, d.origin, v, lg, ld, hg, hdd])
	var dg := g.basis.y; var dd := d.basis.y    # l'os du pied pointe vers les orteils (axe Y de l'os)
	var ecart := absf(wrapf(atan2(dg.x, dg.z) - atan2(dd.x, dd.z), -PI, PI))
	angles[phase].append(rad_to_deg(ecart))
	# Poignées : la lanterne (main gauche) et le sabre (main droite) : prise ↔ paume.
	for nom in ["Main_LeftHand", "Main_RightHand"]:
		var b: Node3D = j.corps.sk.get_node_or_null(nom)
		if b != null and b.get_child_count() > 0:
			var prise: Vector3 = (b.get_child(0) as Node3D).global_position
			var os_main := "LeftHand" if nom.ends_with("LeftHand") else "RightHand"
			var paume: Vector3 = _os(os_main).origin
			# La paume est un peu au-delà du poignet (l'os « Hand » est au poignet) : vers le majeur.
			var majeur: int = j.corps.sk.find_bone(os_main.replace("Hand", "MiddleProximal"))
			if majeur >= 0:
				paume = paume.lerp((j.corps.sk.global_transform * j.corps.sk.get_bone_global_pose(majeur)).origin, 0.6)
			poignees.append(prise.distance_to(paume))


func _glisse(liste: Array) -> String:
	if liste.size() < 10:
		return "trop peu d'images"
	var res := ""
	for k in [1, 2]:
		var bas := INF
		for e in liste: bas = minf(bas, float(e[5 + k]))
		var vits: Array[float] = []
		var corps := 0.0
		for i in range(1, liste.size()):
			var a: Array = liste[i - 1]; var b: Array = liste[i]
			if (a[4] as Vector3).is_equal_approx(b[4]) and (a[5] as Vector3).is_equal_approx(b[5]):
				continue      # pose pas encore mise à jour (image sans pas de physique)
			if float(a[5 + k]) < bas + 0.03 and float(b[5 + k]) < bas + 0.03:
				var dt: float = b[0] - a[0]
				if dt > 0.0:
					vits.append(Vector2((b[k] as Vector3).x - (a[k] as Vector3).x, (b[k] as Vector3).z - (a[k] as Vector3).z).length() / dt)
					corps += float(b[3])
		if vits.is_empty():
			res += " pied %d jamais posé" % k
			continue
		vits.sort()
		var med := vits[vits.size() / 2]
		var vc := corps / vits.size()
		res += " | pied %s posé %d images, glisse médiane %.2f m/s pour %.2f m/s = %.0f %%" % ["G" if k == 1 else "D", vits.size(), med, vc, 100.0 * med / maxf(vc, 0.01)]
	return res


func _bilan() -> void:
	for ph in ["marche", "course"]:
		print("PIEDS glisse %s :%s" % [ph, _glisse(echant.get(ph, []))])
	for ph in ["repos", "marche", "virage"]:
		var a: Array = angles.get(ph, [])
		if a.is_empty():
			continue
		var tri := a.duplicate(); tri.sort()
		print("PIEDS parallèles %s : écart médian %.1f°, max %.1f°" % [ph, tri[tri.size() / 2], tri[-1]])
	if not poignees.is_empty():
		var tp := poignees.duplicate(); tp.sort()
		print("PIEDS poignée ↔ paume : médiane %.1f cm, max %.1f cm (%d mesures)" % [100.0 * tp[tp.size() / 2], 100.0 * tp[-1], tp.size()])
