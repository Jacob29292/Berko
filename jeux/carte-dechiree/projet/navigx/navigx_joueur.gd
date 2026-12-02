# Kit Navigx — un joueur à la 3e personne tout prêt (trou trouvé par la 2e scène test : chaque jeu réécrivait le sien).
# Capsule + personnage animé (le mannequin de la Universal Animation Library de Quaternius, CC0, s'il est dans le
# projet : res://animations/quaternius/UAL1_Standard.glb ; il marche, trottine, reste au repos), sinon une silhouette
# simple. Caméra du kit (NavigxCamera), marche / course, petites marches enjambées, indication peinte, touche d'action.
#   var j := NavigxJoueur.new()
#   j.jeu = self                                       # le jeu : hauteur(x, z) ; dans_un_batiment(p) (optionnel)
#   j.action = func(): ...                             # touche E (optionnel)
#   add_child(j); j.global_position = ...
#   j.indiquer("E  ouvrir", ou)                        # chaque image, "" pour effacer
# Il est trouvé par les tests du kit (navigx_test_camera : un CharacterBody3D qui a « camera »).
class_name NavigxJoueur
extends CharacterBody3D

var jeu: Node3D
var action: Callable
var vitesse_marche := 2.2
var vitesse_course := 5.0
var modele: Node3D                 # ce qui est dessiné (le mannequin animé, la silhouette, ou ton modèle)
var modele_anime := "res://animations/quaternius/UAL1_Standard.glb"
var anims := {"repos": "Idle", "marche": "Walk", "course": "Jog_Fwd"}   # noms dans le modèle animé
## La tenue du mannequin (couleurs sourdes) : peau, cheveux, chemise, ceinture, pantalon, bottes. {} = garder son matériau.
var tenue := {"peau": Color(0.78, 0.6, 0.48), "cheveux": Color(0.28, 0.2, 0.14), "chemise": Color(0.66, 0.6, 0.47), "ceinture": Color(0.3, 0.2, 0.13), "pantalon": Color(0.3, 0.33, 0.37), "bottes": Color(0.25, 0.18, 0.13)}
var _lecteur: AnimationPlayer
var _anim := ""
var camera: NavigxCamera
var _indic: Label3D
var _texte := ""
var _ou := Vector3.ZERO


func _ready() -> void:
	collision_mask = 1 | 4
	var forme := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	forme.shape = cap; forme.position.y = 0.9
	add_child(forme)
	if modele == null and modele_anime != "" and ResourceLoader.exists(modele_anime):
		modele = (load(modele_anime) as PackedScene).instantiate()
		modele.name = "Personnage"
		if not tenue.is_empty():
			_habiller(modele)
	if modele == null:
		modele = _silhouette()
	add_child(modele)
	for a in modele.find_children("*", "AnimationPlayer", true, false):
		_lecteur = a
	if _lecteur != null:
		for nom in anims.values():
			if _lecteur.has_animation(nom):
				_lecteur.get_animation(nom).loop_mode = Animation.LOOP_LINEAR
	camera = NavigxCamera.suivre(self, 5.0)
	_indic = NavigxMonde.indication(self)


## Habille le mannequin : des couleurs par zone du corps, calculées une fois sur sa pose de repos (bras écartés), puis
## le shader peint du kit (critique DA : un mannequin orange nu en slip violet). Le maillage garde son squelette.
func _habiller(n: Node) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var neuf := ArrayMesh.new()
		for s in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ab := mi.mesh.get_aabb()
			var h := ab.size.y
			var cols := PackedColorArray(); cols.resize(pos.size())
			for i in pos.size():
				var v := pos[i]
				var y := (v.y - ab.position.y) / h          # 0 aux pieds, 1 au sommet du crâne
				var x := absf(v.x - ab.get_center().x) / h  # écart au milieu du corps (bras en T)
				var c: Color = tenue["pantalon"]
				if y > 0.94: c = tenue["cheveux"]
				elif y > 0.82 and x < 0.1: c = tenue["peau"]
				elif x > 0.4: c = tenue["peau"]                 # les mains
				elif y > 0.5: c = tenue["chemise"]
				elif y > 0.47: c = tenue["ceinture"]
				elif y < 0.11: c = tenue["bottes"]
				cols[i] = Color(c.r, c.g, c.b, 0.0)
			arr[Mesh.ARRAY_COLOR] = cols
			var drapeaux := 0
			if arr[Mesh.ARRAY_BONES] != null and (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() == pos.size() * 8:
				drapeaux = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			neuf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, drapeaux)
		mi.mesh = neuf
		mi.material_override = KitBois.mat_peint(Color.WHITE, 0.0, 0.0)
		mi.set_meta("navigx_garder", true)


## Une silhouette simple et lisible (corps, tête, chapeau, sac) au shader peint : pour essayer un jeu sans modèle.
func _silhouette() -> Node3D:
	var n := Node3D.new(); n.name = "Silhouette"
	var st := KitBois._lot()
	KitObjets.ellipsoide(st, Transform3D(Basis(), Vector3(0, 0.95, 0)), Vector3(0.32, 0.55, 0.26), Color(0.33, 0.42, 0.55))
	KitObjets.ellipsoide(st, Transform3D(Basis(), Vector3(0, 1.62, 0.02)), Vector3(0.17, 0.2, 0.17), Color(0.85, 0.66, 0.5))
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, 1.78, 0)), 0.3, 0.3, 0.04, Color(0.45, 0.3, 0.18), 18, 0.1)
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, 1.82, 0)), 0.18, 0.15, 0.16, Color(0.45, 0.3, 0.18), 18, 0.1)
	KitBois.boite(st, Transform3D(Basis(), Vector3(0, 1.05, -0.28)), Vector3(0.36, 0.42, 0.18), Color(0.5, 0.36, 0.22), 0.04, 0.2)
	for s in [-1.0, 1.0]:
		KitObjets.cylindre(st, Transform3D(Basis(), Vector3(s * 0.13, 0.0, 0)), 0.09, 0.08, 0.5, Color(0.25, 0.2, 0.17), 8, 0.2)
	KitBois._fermer(n, st, "Corps")
	return n


func indiquer(texte: String, ou: Vector3) -> void:
	_texte = texte; _ou = ou


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_E and action.is_valid():
		action.call()


func _physics_process(delta: float) -> void:
	var entree := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var v := vitesse_course if Input.is_physical_key_pressed(KEY_SHIFT) else vitesse_marche
	var dir := camera.direction(entree)
	velocity.x = lerpf(velocity.x, dir.x * v, 1.0 - exp(-10.0 * delta))
	velocity.z = lerpf(velocity.z, dir.z * v, 1.0 - exp(-10.0 * delta))
	if not is_on_floor():
		velocity.y -= 14.0 * delta
	move_and_slide()
	if dir.length() > 0.1:
		modele.rotation.y = lerp_angle(modele.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-10.0 * delta))
	# Les marches jusqu'à 50 cm (perron, seuil, pierre) : on enjambe.
	if is_on_wall() and dir.length() > 0.1:
		for haut in [0.25, 0.5]:
			if not test_move(global_transform, Vector3.UP * haut) and not test_move(global_transform.translated(Vector3.UP * haut), dir.normalized() * 0.3):
				global_position += Vector3.UP * haut + dir.normalized() * 0.15
				break
	var dedans := false
	if jeu != null and jeu.has_method("dans_un_batiment"):
		dedans = bool(jeu.dans_un_batiment(global_position))
	camera.vue_lieu(delta, dedans)
	# L'animation suit la vraie vitesse (pas de glisse) : repos, marche, puis trot ; la cadence s'adapte à la vitesse.
	if _lecteur != null:
		var vh := Vector2(velocity.x, velocity.z).length()
		var voulu: String = anims["repos"] if vh < 0.25 else (anims["marche"] if vh < 3.2 else anims["course"])
		if voulu != _anim and _lecteur.has_animation(voulu):
			_anim = voulu
			_lecteur.play(voulu, 0.25)
		_lecteur.speed_scale = 1.0 if vh < 0.25 else clampf(vh / (1.45 if vh < 3.2 else 3.6), 0.6, 1.6)
	NavigxMonde.montrer(_indic, _texte, _ou, delta)
