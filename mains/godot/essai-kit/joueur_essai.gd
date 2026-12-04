extends CharacterBody3D
# Le joueur de l'essai : une capsule avec un « chapeau », la caméra du kit (mode intérieur dans la cabane),
# l'interface dans le monde (indication peinte, cristal qui s'envole vers la ceinture), la carte papier (M).
var jeu: Node3D
var camera: NavigxCamera
var carte: NavigxCartePapier
var indic: Label3D
var chapeau: MeshInstance3D
var cristal: MeshInstance3D


func _ready() -> void:
	collision_mask = 1 | 4
	var forme := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	forme.shape = cap; forme.position.y = 0.9
	add_child(forme)
	var corps := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.35; cm.height = 1.8
	corps.mesh = cm; corps.position.y = 0.9
	var mc := StandardMaterial3D.new(); mc.albedo_color = Color(0.78, 0.5, 0.2); corps.material_override = mc
	add_child(corps)
	# Le chapeau, au shader peint du kit : il s'efface en trame quand la caméra est tout près.
	var st := KitBois._lot()
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, 0, 0)), 0.5, 0.5, 0.05, Color(0.72, 0.57, 0.24), 20, 0.2)
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, 0.05, 0)), 0.3, 0.26, 0.25, Color(0.72, 0.57, 0.24), 20, 0.2)
	var h := Node3D.new(); add_child(h); h.position.y = 1.78
	chapeau = KitBois._fermer(h, st, "Chapeau")
	# Le cristal (caché) à la ceinture.
	cristal = MeshInstance3D.new(); cristal.mesh = NavigxMonde.cristal(0.24, 0.06)
	var mk := StandardMaterial3D.new(); mk.albedo_color = Color(0.45, 0.68, 0.85); mk.emission_enabled = true; mk.emission = Color(0.45, 0.78, 1.0); mk.emission_energy_multiplier = 0.5
	cristal.material_override = mk; cristal.position = Vector3(-0.3, 1.0, -0.3); cristal.visible = false
	add_child(cristal)
	camera = NavigxCamera.suivre(self, 5.0)
	camera.groupes_effaces = ["crabes"]
	camera.groupe_combat = "crabes"
	indic = NavigxMonde.indication(self)
	carte = NavigxCartePapier.new()
	carte.hauteur = jeu.hauteur
	carte.cadre = Rect2(-40, -40, 80, 80)
	carte.titre = "Essai du kit"
	var porte: Vector3 = (jeu.cabane.get_meta("portes") as Array)[0]
	carte.chemins = [PackedVector3Array([porte + Vector3(0, 0, 2), Vector3(0, 0, 20)])]
	carte.lieux = [{"nom": "Cabane", "ou": jeu.cabane.global_position + Vector3(4.5, 0, 4.5), "dessin": "maison"},
		{"nom": "Quai", "ou": Vector3(0, 0, 23), "dessin": "ligne", "fin": Vector3(0, 0, 36)}]
	carte.groupe_marques = "navigx_marques"
	add_child(carte)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match (e as InputEventKey).physical_keycode:
			KEY_M: carte.basculer()
			KEY_K: NavigxStyle.aube(6.0)
			KEY_E: _ouvrir()


func _ouvrir() -> void:
	var c: Node3D = jeu.caisse
	if c.get_meta("ouvert", false) or c.global_position.distance_to(global_position) > 2.8:
		return
	c.set_meta("ouvert", true)
	NavigxMonde.envoler(self, cristal, c.global_position + Vector3(0, 0.9, 0), cristal, func(): cristal.visible = true)


func _physics_process(delta: float) -> void:
	var entree := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var v := 5.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.2
	var dir := camera.direction(entree)
	velocity.x = lerpf(velocity.x, dir.x * v, 1.0 - exp(-10.0 * delta))
	velocity.z = lerpf(velocity.z, dir.z * v, 1.0 - exp(-10.0 * delta))
	if not is_on_floor():
		velocity.y -= 14.0 * delta
	move_and_slide()
	# Les marches jusqu'à 50 cm (bord du quai, perron) : on enjambe.
	if is_on_wall() and dir.length() > 0.1:
		for haut in [0.25, 0.5]:
			if not test_move(global_transform, Vector3.UP * haut) and not test_move(global_transform.translated(Vector3.UP * haut), dir.normalized() * 0.3):
				global_position += Vector3.UP * haut + dir.normalized() * 0.15
				break
	# La caméra du kit : dehors, ou par-dessus l'épaule dans la cabane ; les portes ; le chapeau en trame tout près.
	camera.portes.assign(jeu.cabane.get_meta("portes"))
	camera.fondus_pres = [[chapeau, 1.85]]
	camera.vue_lieu(delta, jeu._dans_cabane(global_position))
	# L'indication peinte près de la caisse.
	var c: Node3D = jeu.caisse
	var texte := "E  ouvrir" if not c.get_meta("ouvert", false) and not carte.ouverte and c.global_position.distance_to(global_position) < 2.8 else ""
	NavigxMonde.montrer(indic, texte, c.global_position + Vector3(0, 1.3, 0), delta)
