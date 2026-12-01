# Ajouté par Navigx : une vraie caméra à la 3e personne, derrière l'épaule du joueur.
# Elle tourne avec la souris (ou les touches J/L et I/K), se rapproche avec la molette,
# et ne passe jamais à travers les murs, les maisons ni le sol. Ne pas modifier : Navigx la remplace au besoin.
#
# Utilisation (dans le script du joueur ou dans main.gd) :
#   var camera := NavigxCamera.suivre(joueur)            # joueur = le CharacterBody3D
#   # Pour bouger le joueur par rapport à la caméra (W = vers où la caméra regarde) :
#   var dir := camera.direction(Input.get_vector("gauche", "droite", "avancer", "reculer"))
#   velocity.x = dir.x * vitesse ; velocity.z = dir.z * vitesse
#   # Pour tourner le personnage vers où il va : if dir.length() > 0.1: joueur.rotation.y = lerp_angle(joueur.rotation.y, atan2(-dir.x, -dir.z), 10 * delta)
#   camera.avant()  # le devant de la caméra, à plat (pour viser ou lancer droit devant)
# La souris est capturée pendant le jeu et relâchée dans les menus (titre, pause, fin) tout seul.
# Ce qui se trouve entre la caméra et le joueur (maison, arbre) s'estompe tout seul : rien à coder pour ça.
class_name NavigxCamera
extends Node3D

var cible: Node3D
var distance := 4.5            # mètres derrière le joueur
var distance_min := 2.0
var distance_max := 8.0
var hauteur := 1.6             # le point visé, au-dessus des pieds (les épaules)
var epaule := 0.55             # décalage vers la droite (0 = centré)
var sensibilite := 0.0025      # souris (radians par pixel)
var vitesse_touches := 2.2     # J/L, I/K (radians par seconde)
var inclinaison_min := -65.0   # regarder vers le bas (degrés)
var inclinaison_max := 35.0    # regarder vers le haut
var douceur := 14.0            # suivi (plus grand = plus collé)

var lacet := 0.0               # rotation gauche-droite
var tangage := -0.3            # rotation haut-bas
var _bras: SpringArm3D
var _epaule_lisse := 0.55
var camera: Camera3D
var _distance_voulue := 4.5
var estomper_obstacles := true
var _estompes := {}            # objet → quantité actuelle
# Mode intérieur (règle IMMERSION, venu de « L'île du phare ») : voir vue_lieu().
var reglage_dehors := {"epaule": 0.55, "hauteur": 1.6, "recul": 5.0}
var reglage_dedans := {"epaule": 0.8, "hauteur": 1.55, "recul": 3.0, "inclinaison": -7.0}   # par-dessus l'épaule
var portes: Array[Vector3] = []       # positions des portes (monde) : la caméra se rapproche en douceur avant de passer
var recul_portes_dedans := 2.7        # m : jamais plus près aux portes, dedans (sinon le chapeau remplit l'image)
var recul_portes_dehors := 2.2
var fondus_pres: Array = []           # [GeometryInstance3D au shader peint, hauteur du point (m)] : trame tout près
var groupes_effaces: Array = []       # groupes dont les membres s'effacent à moins de 1,8 m de la caméra
var _hauteur_lieu := 1.6
var dedans := false
var _cote := 1.0                      # 1 : épaule droite, -1 : gauche (côté libre)
var _envie_cote := 0.0
var _retour_cote := 0.0


## Crée la caméra et la fait suivre ce nœud. À appeler une fois (ex. dans _ready du joueur).
static func suivre(joueur: Node3D, recul := 4.5) -> NavigxCamera:
	var c := NavigxCamera.new()
	c.name = "NavigxCamera"
	c.cible = joueur
	c.distance = recul
	c._distance_voulue = recul
	c.lacet = joueur.global_rotation.y
	var parent := joueur.get_tree().current_scene if joueur.get_tree().current_scene != null else joueur.get_parent()
	parent.add_child.call_deferred(c)
	return c


func _ready() -> void:
	top_level = true
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_bras = SpringArm3D.new()
	_bras.spring_length = distance
	_bras.margin = 0.12
	var forme := SphereShape3D.new()
	forme.radius = 0.3
	_bras.shape = forme
	_bras.collision_mask = 1 | 2     # couche 2 : ce qui n'arrête que la caméra (troncs fins, poteaux, mâts)
	add_child(_bras)
	if cible is CollisionObject3D:
		_bras.add_excluded_object((cible as CollisionObject3D).get_rid())
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.05      # plan proche petit : collée contre un mur, la caméra ne « coupe » pas le mur
	_bras.add_child(camera)
	camera.current = true
	if cible != null:
		global_position = cible.global_position + Vector3.UP * hauteur
	_actions()


func _actions() -> void:
	for a in [["camera_gauche", KEY_J], ["camera_droite", KEY_L], ["camera_haut", KEY_I], ["camera_bas", KEY_K]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var k := InputEventKey.new()
			k.physical_keycode = a[1]
			InputMap.action_add_event(a[0], k)


## Pendant un test de Navigx (captures, touches simulées), on ne prend jamais la souris de la personne.
var _test: bool = Array(OS.get_cmdline_user_args()).any(func(a): return str(a).begins_with("--navigx-"))
var _focus := true
var _attendre_clic := false     # après être sorti de la fenêtre : on reprend la souris seulement sur un clic

func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focus = false
		_attendre_clic = true
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif quoi == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focus = true


func _peut_capturer() -> bool:
	return not _test and _focus and DisplayServer.window_is_focused()


func _en_jeu() -> bool:
	var ui := get_node_or_null("/root/NavigxUI")
	return ui == null or ui.en_jeu


func _unhandled_input(e: InputEvent) -> void:
	if not _en_jeu():
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := e as InputEventMouseMotion
		lacet -= m.relative.x * sensibilite
		tangage -= m.relative.y * sensibilite
	elif e is InputEventMouseButton and e.pressed:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance_voulue = maxf(distance_min, _distance_voulue - 0.5)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance_voulue = minf(distance_max, _distance_voulue + 0.5)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and _peut_capturer():
			_attendre_clic = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if cible == null or not is_instance_valid(cible):
		return
	if _en_jeu():
		# Sur le web, le navigateur exige un clic avant de capturer la souris (voir _unhandled_input).
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not OS.has_feature("web") and not _attendre_clic and _peut_capturer():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		lacet += (Input.get_action_strength("camera_gauche") - Input.get_action_strength("camera_droite")) * vitesse_touches * delta
		tangage += (Input.get_action_strength("camera_haut") - Input.get_action_strength("camera_bas")) * vitesse_touches * delta
	tangage = clampf(tangage, deg_to_rad(inclinaison_min), deg_to_rad(inclinaison_max))
	distance = lerpf(distance, _distance_voulue, 1.0 - exp(-8.0 * delta))
	_bras.spring_length = distance
	var voulu := cible.global_position + Vector3.UP * hauteur
	global_position = global_position.lerp(voulu, 1.0 - exp(-douceur * delta))
	rotation = Vector3(tangage, lacet, 0.0)
	# Le départ du bras ne doit JAMAIS être dans un mur (sinon le bras ne voit pas le mur et la caméra passe au travers) :
	# on vérifie la ligne tête → pivot → épaule, et on la raccourcit si elle touche quelque chose.
	var espace := get_world_3d().direct_space_state
	var tete := cible.global_position + Vector3.UP * minf(hauteur, 1.5)
	var exclus: Array[RID] = []
	if cible is CollisionObject3D:
		exclus.append((cible as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(tete, global_position)
	q.exclude = exclus
	var h := espace.intersect_ray(q)
	if not h.is_empty():
		global_position = h.position + (tete - h.position).normalized() * 0.45
	# Changer d'épaule vers le côté libre (revue DA 3 : dos à la cabane en combat, la caméra s'écrasait contre le mur).
	# Bras comprimé : on sonde derrière à gauche et à droite ; si l'autre côté a nettement plus de place pendant 0,3 s,
	# on passe sur l'autre épaule (en douceur, par _epaule_lisse) ; on revient quand le côté d'origine est dégagé.
	if _bras.is_inside_tree():
		var libre_bras := _bras.get_hit_length()
		if libre_bras < _distance_voulue * 0.6:
			var sonde := func(s: float) -> float:
				var dirs := (global_basis * Vector3(s * 0.75, 0.0, 1.0)).normalized()
				var qs := PhysicsRayQueryParameters3D.create(global_position, global_position + dirs * _distance_voulue, _bras.collision_mask)
				qs.exclude = exclus
				var hs := espace.intersect_ray(qs)
				return _distance_voulue if hs.is_empty() else global_position.distance_to(hs.position)
			var ici: float = sonde.call(_cote)
			var la: float = sonde.call(-_cote)
			_envie_cote = _envie_cote + delta if la > ici + 0.8 else 0.0
			if _envie_cote > 0.3:
				_cote = -_cote
				_envie_cote = 0.0
		elif _cote < 0.0 and libre_bras >= _distance_voulue * 0.95:
			_retour_cote += delta
			if _retour_cote > 1.5:
				_cote = 1.0
				_retour_cote = 0.0
		else:
			_retour_cote = 0.0
	var epaule_c := epaule * _cote
	var epaule_monde := global_basis.x * epaule_c
	var q2 := PhysicsRayQueryParameters3D.create(global_position, global_position + epaule_monde * 1.6)
	q2.exclude = exclus
	var h2 := espace.intersect_ray(q2)
	var ep := epaule_c
	if not h2.is_empty():
		ep = maxf(0.0, epaule_c * (global_position.distance_to(h2.position) / (epaule_c * 1.6)) - 0.3)
	if epaule_c < 0.0:
		# Épaule gauche : même vérification de l'autre côté.
		var q2b := PhysicsRayQueryParameters3D.create(global_position, global_position + epaule_monde * 1.6)
		q2b.exclude = exclus
		var h2b := espace.intersect_ray(q2b)
		ep = epaule_c if h2b.is_empty() else minf(0.0, epaule_c * (global_position.distance_to(h2b.position) / (absf(epaule_c) * 1.6)) + 0.3)
	_epaule_lisse = lerpf(_epaule_lisse, ep, 1.0 - exp(-6.0 * delta)) if (absf(ep) >= absf(_epaule_lisse) or signf(ep) != signf(_epaule_lisse)) else ep
	# Décalage d'épaule : le bras part un peu à droite du joueur.
	_bras.position = Vector3(_epaule_lisse, 0, 0)
	# Le joueur doit rester visible : si un montant de porte ou un coin de mur passe entre la caméra et sa tête,
	# la caméra se rapproche tout de suite (et repart en douceur ensuite, avec « distance »).
	if camera != null and camera.is_inside_tree():
		var q3 := PhysicsRayQueryParameters3D.create(tete, camera.global_position)
		q3.exclude = exclus
		var h3 := espace.intersect_ray(q3)
		if not h3.is_empty():
			distance = maxf(0.4, minf(distance, tete.distance_to(h3.position) - 0.35))
			_bras.spring_length = distance
	# Collée tout près (montant de porte, mur dans un virage) : la caméra se tourne vers la tête du joueur, sinon il
	# sort de l'image par le côté. Plus loin, elle reprend son axe normal.
	if camera != null and camera.is_inside_tree():
		camera.rotation = Vector3.ZERO
		var vise := cible.global_position + Vector3.UP * (minf(hauteur, 1.5) + 0.1)
		var proche := clampf((1.4 - camera.global_position.distance_to(vise)) / 0.7, 0.0, 1.0)
		if proche > 0.0 and camera.global_position.distance_to(vise) > 0.05:
			var t := camera.global_transform.looking_at(vise, Vector3.UP)
			camera.global_basis = camera.global_basis.slerp(t.basis.orthonormalized(), proche)
		# La tête sort du cadre (virage serré, caméra en retard) : on tourne doucement vers elle, sans à-coup.
		if not camera.is_position_behind(vise):
			var sp := camera.unproject_position(vise)
			var taille := camera.get_viewport().get_visible_rect().size
			if sp.x > taille.x * 0.85:
				lacet -= minf((sp.x / taille.x - 0.85) * 6.0, 3.0) * delta
			elif sp.x < taille.x * 0.15:
				lacet += minf((0.15 - sp.x / taille.x) * 6.0, 3.0) * delta
			if sp.y < taille.y * 0.08:
				tangage += minf((0.08 - sp.y / taille.y) * 6.0, 2.0) * delta
			# Tout à fait hors du cadre (virage serré contre un mur, porte) : on corrige tout de suite cette image-ci
			# (la caméra regarde la tête), sinon le joueur disparaît le temps d'une image.
			if sp.x < taille.x * 0.04 or sp.x > taille.x * 0.96 or sp.y < taille.y * 0.03:
				var tv := camera.global_transform.looking_at(vise, Vector3.UP)
				camera.global_basis = camera.global_basis.slerp(tv.basis.orthonormalized(), 0.6)
		else:
			camera.global_basis = camera.global_transform.looking_at(vise, Vector3.UP).basis.orthonormalized()
	# Dernier filet (règle IMMERSION) : si, cette image-ci, la caméra se retrouve quand même dans un mur (le bras
	# à ressort a une image de retard dans les virages serrés), on la ramène tout de suite devant le mur.
	if camera != null and camera.is_inside_tree():
		var esp := get_world_3d().direct_space_state
		var boule := PhysicsShapeQueryParameters3D.new()
		var sb := SphereShape3D.new(); sb.radius = 0.08
		boule.shape = sb
		boule.transform = Transform3D(Basis(), camera.global_position)
		boule.collision_mask = _bras.collision_mask
		if cible is CollisionObject3D:
			boule.exclude = [(cible as CollisionObject3D).get_rid()]
		if not esp.intersect_shape(boule, 1).is_empty():
			var tete2 := cible.global_position + Vector3.UP * minf(hauteur, 1.5)
			var qr := PhysicsRayQueryParameters3D.create(tete2, camera.global_position, _bras.collision_mask)
			qr.exclude = boule.exclude
			var hr := esp.intersect_ray(qr)
			if not hr.is_empty():
				camera.global_position = hr.position + (tete2 - hr.position).normalized() * 0.3
			# Toujours dedans (le rayon partait déjà d'un mur, ou un plancher épais) : on avance vers la tête jusqu'à
			# trouver de l'air.
			for essai in 8:
				boule.transform = Transform3D(Basis(), camera.global_position)
				if esp.intersect_shape(boule, 1).is_empty():
					break
				camera.global_position = camera.global_position.lerp(tete2, 0.3)
	if estomper_obstacles:
		_estomper_obstacles(delta)
	_estomper_joueur()


var _fondu_joueur := 0.0

## Collée contre un mur, la caméra frôle le joueur : on l'estompe un peu pour voir devant.
func _estomper_joueur() -> void:
	var style := get_node_or_null("/root/NavigxStyle")
	if style == null or camera == null or not camera.is_inside_tree():
		return
	var d := camera.global_position.distance_to(cible.global_position + Vector3.UP * hauteur)
	var q := snappedf(clampf((1.5 - d) / 0.8, 0.0, 0.7), 0.1)
	if q != _fondu_joueur:
		_fondu_joueur = q
		style.estomper(cible, q)


## Estompe ce qui cache le joueur (rayons de la caméra vers sa tête et son ventre), et remet le reste.
func _estomper_obstacles(delta: float) -> void:
	var style := get_node_or_null("/root/NavigxStyle")
	if style == null or camera == null or not camera.is_inside_tree():
		return
	var espace := get_world_3d().direct_space_state
	var vus := {}
	var exclus: Array[RID] = []
	if cible is CollisionObject3D:
		exclus.append((cible as CollisionObject3D).get_rid())
	for h in [0.9, hauteur]:
		var q := PhysicsRayQueryParameters3D.create(camera.global_position, cible.global_position + Vector3.UP * h)
		q.exclude = exclus.duplicate()
		for i in 4:
			var r := espace.intersect_ray(q)
			if r.is_empty():
				break
			var objet := _objet_de(r.collider as Node)
			if objet != null and objet != cible and not cible.is_ancestor_of(objet):
				vus[objet] = true
			q.exclude.append(r.rid)
	# Ce qui touche presque la caméra (à moins de 1 m) s'efface aussi en entier, même s'il ne cache pas le joueur
	# (une lanterne sur une caisse qui remplissait la moitié de l'écran). Seulement les petits objets (< 3 m).
	var boule := PhysicsShapeQueryParameters3D.new()
	var sb := SphereShape3D.new(); sb.radius = 1.0
	boule.shape = sb
	boule.transform = Transform3D(Basis(), camera.global_position)
	boule.collision_mask = _bras.collision_mask
	boule.exclude = exclus
	for rr in espace.intersect_shape(boule, 6):
		var objet2 := _objet_de(rr.collider as Node)
		if objet2 != null and objet2 != cible and not cible.is_ancestor_of(objet2) and _petit(objet2):
			vus[objet2] = true
	for objet in vus:
		if not _estompes.has(objet):
			_estompes[objet] = 0.0
	for objet in _estompes.keys():
		if not is_instance_valid(objet):
			_estompes.erase(objet)
			continue
		var voulu := 0.6 if vus.has(objet) else 0.0
		var q2 := move_toward(_estompes[objet], voulu, 3.0 * delta)
		if q2 != _estompes[objet]:
			_estompes[objet] = q2
			style.estomper(objet, q2)
		if q2 == 0.0 and voulu == 0.0:
			_estompes.erase(objet)


## Le « gros » objet qui contient ce collider (une maison entière, pas toutes les maisons) :
## on remonte jusqu'à la scène, la carte, ou un groupe qui contient plusieurs objets solides.
func _objet_de(n: Node) -> Node:
	var scene := get_tree().current_scene
	while n != null and n.get_parent() != null:
		var p := n.get_parent()
		if p == scene or str(p.name).begins_with("Carte_") or p.get_parent() == null or _est_un_groupe(p):
			return n
		n = p
	return n


var _groupes := {}
var _tailles := {}

## Un petit objet (moins de 3 m) : on peut l'effacer en entier près de la caméra (pas une maison).
func _petit(o: Node) -> bool:
	if not _tailles.has(o):
		var t := 0.0
		for mi in o.find_children("*", "MeshInstance3D", true, false) + ([o] if o is MeshInstance3D else []):
			var ab := (mi as MeshInstance3D).get_aabb()
			t = maxf(t, maxf(ab.size.x, maxf(ab.size.y, ab.size.z)) * (mi as Node3D).global_transform.basis.get_scale().x)
		_tailles[o] = t < 3.0 and t > 0.0
	return _tailles[o]

func _est_un_groupe(p: Node) -> bool:
	if _groupes.has(p):
		return _groupes[p]
	var solides := 0
	for e in p.get_children():
		if e is CollisionObject3D or not e.find_children("*", "CollisionObject3D", true, false).is_empty():
			solides += 1
	_groupes[p] = solides >= 3
	return _groupes[p]


## Le devant de la caméra, à plat (sans le haut-bas).
func avant() -> Vector3:
	return Vector3(-sin(lacet), 0.0, -cos(lacet))


## Transforme l'entrée du joueur (Input.get_vector(gauche, droite, avancer, reculer)) en direction dans le monde.
func direction(entree: Vector2) -> Vector3:
	var av := avant()
	var droite := Vector3(-av.z, 0.0, av.x)
	var d := droite * entree.x - av * entree.y
	return d.limit_length(1.0)


## À appeler à chaque image par le jeu (après avoir rempli « portes ») : dehors ou dedans, la caméra prend la bonne place.
## reglage (facultatif) remplace des valeurs : epaule (m, négatif = à gauche), hauteur (m), recul (m), inclinaison (degrés).
func vue_lieu(delta: float, est_dedans: bool, reglage := {}) -> void:
	dedans = est_dedans
	var r: Dictionary = (reglage_dedans if est_dedans else reglage_dehors).duplicate()
	r.merge(reglage, true)
	epaule = float(r["epaule"])
	if r.has("inclinaison"):
		tangage = lerp_angle(tangage, deg_to_rad(float(r["inclinaison"])), 1.0 - exp(-2.5 * delta))
	# Plus la caméra est près (bras raccourci par un mur, un montant de porte), moins elle se décale sur le côté.
	epaule *= clampf((distance - 0.5) / 2.0, 0.15, 1.0)
	_hauteur_lieu = lerpf(_hauteur_lieu, float(r["hauteur"]), 1.0 - exp(-4.0 * delta))
	hauteur = _hauteur_lieu
	var dist := float(r["recul"])
	var proche := INF
	for pt in portes:
		var dp: Vector3 = pt - cible.global_position
		if absf(dp.y) < 2.5:
			proche = minf(proche, Vector2(dp.x, dp.z).length())
	if proche < 4.5:
		dist = minf(dist, lerpf(recul_portes_dedans if est_dedans else recul_portes_dehors, dist, clampf((proche - 1.0) / 3.5, 0.0, 1.0)))
	_distance_voulue = dist
	if not is_inside_tree():
		return     # la caméra entre dans l'arbre à l'image suivante (NavigxCamera.suivre)
	var style := get_node_or_null("/root/NavigxStyle")
	if style != null and camera != null:
		for g in groupes_effaces:
			for o in get_tree().get_nodes_in_group(g):
				var d := camera.global_position.distance_to((o as Node3D).global_position + Vector3.UP * 0.5)
				var voulu := 0.9 if d < 1.8 else 0.0
				if o.get_meta("fondu_cam", 0.0) != voulu:
					o.set_meta("fondu_cam", voulu)
					style.estomper(o, voulu)
	if camera != null:
		for f in fondus_pres:
			if is_instance_valid(f[0]):
				var dch := camera.global_position.distance_to(cible.global_position + Vector3.UP * float(f[1]))
				(f[0] as GeometryInstance3D).set_instance_shader_parameter("fondu", clampf((1.5 - dch) / 0.4, 0.0, 0.7))


## Tout ce qui est construit en code au shader peint et plus grand que taille_min (poteaux, potences, mâts, rambardes,
## quai…) arrête la CAMÉRA (couche 2 : le joueur n'y est pas bloqué). exclus : nœuds à ignorer (le joueur) ;
## groupes_exclus : ce qui bouge (créatures). Renvoie le nombre d'objets. À appeler une fois après la construction.
static func arreter_sur_objets_construits(racine: Node, exclus: Array = [], groupes_exclus: Array = [], taille_min := 1.2) -> int:
	var formes := {}
	var nb := 0
	for mi in racine.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null or exclus.any(func(e): return e != null and (e as Node).is_ancestor_of(m3)):
			continue
		var mat := m3.material_override as ShaderMaterial
		if mat == null or mat.shader == null or not mat.shader.resource_path.ends_with("peint.gdshader"):
			continue
		var g := m3.get_parent()
		var dans_groupe := false
		while g != null and g != racine:
			for gr in groupes_exclus:
				if g.is_in_group(gr):
					dans_groupe = true
			g = g.get_parent()
		if dans_groupe:
			continue
		var ab := m3.get_aabb()
		if maxf(ab.size.x, maxf(ab.size.y, ab.size.z)) * m3.global_transform.basis.get_scale().x < taille_min:
			continue
		if not formes.has(m3.mesh):
			var fa := m3.mesh.get_faces()
			var propres := PackedVector3Array()
			for t in range(0, fa.size() - 2, 3):
				if (fa[t + 1] - fa[t]).cross(fa[t + 2] - fa[t]).length_squared() > 1e-10:
					propres.append(fa[t]); propres.append(fa[t + 1]); propres.append(fa[t + 2])
			var cp := ConcavePolygonShape3D.new()
			cp.set_faces(propres)
			formes[m3.mesh] = cp
		var c := StaticBody3D.new()
		c.collision_layer = 2
		c.collision_mask = 0
		var f := CollisionShape3D.new()
		f.shape = formes[m3.mesh]
		c.add_child(f)
		m3.add_child(c)
		nb += 1
	return nb
