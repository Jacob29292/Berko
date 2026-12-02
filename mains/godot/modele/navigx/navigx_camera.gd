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
var groupe_combat := ""                # ex. "crabes" : un membre « engage » à moins de 7 m → caméra de combat
var recul_combat := 4.5
var combat: Node3D = null              # l'adversaire cadré en ce moment (lu par les tests)
var _combat_t := 0.0
var _monte := 0.0                      # 0-1 : la caméra monte et plonge quand elle n'a pas la place derrière
var _grands := {}                      # gros obstacles tout près qui couvrent > 15 % de l'image (effacés en trame)
var _grille_n := 0
var _cote := 1.0                      # 1 : épaule droite, -1 : gauche (côté libre)
## 1re personne (touche V : bascule 3e ↔ 1re) : la caméra à hauteur des yeux, un peu devant le visage ; le corps reste
## (on voit ses mains, sa lanterne, son sabre en baissant les yeux) ; masquer_premiere : ce qui gênerait la vue (le
## chapeau, des cheveux...). Mêmes règles : jamais dans un mur (elle recule vers la poitrine si le visage touche).
var premiere_personne := false
var yeux := 1.62                      # m au-dessus des pieds
var oeil: Node3D = null               # sinon : un nœud qui suit la tête (ex. BoneAttachment3D sur l'os Head)
var avance_oeil := 0.12               # m devant les yeux (on ne voit pas l'intérieur de la tête)
var masquer_premiere: Array = []
## Les bras « de vue » en 1re personne (comme les jeux de studio) : un nœud fait par NavigxCamera.bras_de_vue(), enfant
## de la caméra ; ils se balancent en marchant, frappent (frapper_premiere()), et reculent si un mur est collé.
var bras: Node3D = null
var _bras_frappe := 0.0
var _bras_pas := 0.0
var _bras_recul := 0.0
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
	for a in [["camera_gauche", KEY_J], ["camera_droite", KEY_L], ["camera_haut", KEY_I], ["camera_bas", KEY_K], ["camera_vue", KEY_V]]:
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
	if e.is_action_pressed("camera_vue"):
		basculer_vue()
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
	if premiere_personne:
		tangage = clampf(tangage, deg_to_rad(-80.0), deg_to_rad(70.0))
		_premiere()
		return
	tangage = clampf(tangage, deg_to_rad(inclinaison_min), deg_to_rad(inclinaison_max))
	# Caméra de combat (revue DA 3) : dès qu'un adversaire est engagé tout près, elle recule et monte un peu, et se
	# tourne doucement pour cadrer le joueur ET l'adversaire (comme les jeux d'action à la 3e personne).
	combat = _adversaire()
	_combat_t = move_toward(_combat_t, 1.0 if combat != null else 0.0, delta * (2.0 if combat != null else 0.7))
	if _combat_t > 0.0 and not dedans:
		_distance_voulue = lerpf(_distance_voulue, maxf(_distance_voulue, recul_combat), _combat_t)
		if combat != null:
			var dv := combat.global_position - cible.global_position
			dv.y = 0.0
			# On ne tourne que si l'adversaire sort du cadre (bords de l'image) : sinon la caméra tournerait sans cesse et
			# changerait la direction des touches pendant que le joueur se bat.
			var hors := true
			if camera != null and camera.is_inside_tree() and not camera.is_position_behind(combat.global_position):
				var spc := camera.unproject_position(combat.global_position + Vector3.UP * 0.5)
				var tl := camera.get_viewport().get_visible_rect().size
				hors = spc.x < tl.x * 0.12 or spc.x > tl.x * 0.88
			if dv.length() > 0.3 and hors:
				lacet = lerp_angle(lacet, atan2(-dv.x, -dv.z), 1.0 - exp(-1.3 * delta * _combat_t))
	distance = lerpf(distance, _distance_voulue, 1.0 - exp(-8.0 * delta))
	_bras.spring_length = distance
	# Pas la place derrière (dehors, dos à un mur, au combat) : la caméra MONTE et plonge (vue de 3/4 au-dessus) au
	# lieu de venir se coller à la tête (revue DA 3). Le bras garde ainsi ~2,5 m même devant un mur.
	var libre := _bras.get_hit_length() if _bras.is_inside_tree() else distance
	var monte_voulu := 0.0 if dedans else clampf((2.5 - libre) / 1.4, 0.0, 1.0)
	for pt in portes:
		if Vector2(pt.x - cible.global_position.x, pt.z - cible.global_position.z).length() < 3.5:
			monte_voulu = 0.0   # près d'une porte, l'avant-toit est au-dessus : on ne monte pas (vérifié au test caméra)   # (essayé 3 m / +1,5 m : le pivot entrait dans les avant-toits, pire)
	_monte = lerpf(_monte, monte_voulu, 1.0 - exp(-(6.0 if monte_voulu > _monte else 1.2) * delta))
	# On ne monte que dans l'air libre au-dessus de la tête (sinon le pivot entre dans un avant-toit, vérifié au testeur).
	var monte_m := 1.2 * _monte
	if monte_m > 0.05:
		var tete_l := cible.global_position + Vector3.UP * hauteur
		var qh := PhysicsRayQueryParameters3D.create(tete_l, tete_l + Vector3.UP * (monte_m + 0.4), _bras.collision_mask)
		if cible is CollisionObject3D:
			qh.exclude = [(cible as CollisionObject3D).get_rid()]
		var hh := get_world_3d().direct_space_state.intersect_ray(qh)
		if not hh.is_empty():
			monte_m = maxf(0.0, tete_l.distance_to(hh.position) - 0.4)
	var voulu := cible.global_position + Vector3.UP * (hauteur + 0.6 * _combat_t + monte_m)
	global_position = global_position.lerp(voulu, 1.0 - exp(-douceur * delta))
	# Retard vertical plafonné EN DESCENTE seulement (une chute, un saut en bas d'une marche : la tête sortait par le bas
	# de l'image, caméra proche). En montée (escaliers du phare), le retard doux reste : le plafonner bloquait le testeur.
	global_position.y = minf(global_position.y, voulu.y + 0.15)
	rotation = Vector3(tangage - 0.75 * _monte, lacet, 0.0)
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


## 3e personne ↔ 1re personne.
func basculer_vue(premiere = null) -> void:
	premiere_personne = (not premiere_personne) if premiere == null else bool(premiere)
	for m in masquer_premiere:
		if is_instance_valid(m) and m is Node3D:
			(m as Node3D).visible = not premiere_personne
	if bras != null and is_instance_valid(bras):
		if bras.get_parent() != camera and camera != null:
			if bras.get_parent() != null:
				bras.get_parent().remove_child(bras)
			camera.add_child(bras)
		bras.visible = premiere_personne
	if premiere_personne:
		tangage = clampf(tangage + 0.2, deg_to_rad(-80.0), deg_to_rad(70.0))
		var style := get_node_or_null("/root/NavigxStyle")
		if style != null and style.has_method("estomper"):
			style.estomper(cible, 0.0)
		_fondu_joueur = 0.0


func _premiere() -> void:
	if camera == null or not camera.is_inside_tree():
		return
	var tete: Vector3 = oeil.global_position if oeil != null and is_instance_valid(oeil) else cible.global_position + Vector3.UP * yeux
	var regard := Basis.from_euler(Vector3(tangage, lacet, 0.0))
	var devant_plat := Vector3(-sin(lacet), 0, -cos(lacet))
	var voulu := tete + devant_plat * avance_oeil
	# Jamais dans un mur : de la poitrine vers le point voulu ; si ça touche, on s'arrête 12 cm avant.
	var esp := get_world_3d().direct_space_state
	var poitrine := cible.global_position + Vector3.UP * (yeux * 0.75)
	var q := PhysicsRayQueryParameters3D.create(poitrine, voulu + (voulu - poitrine).normalized() * 0.12, _bras.collision_mask)
	if cible is CollisionObject3D:
		q.exclude = [(cible as CollisionObject3D).get_rid()]
	var h := esp.intersect_ray(q)
	if not h.is_empty():
		voulu = (h.position as Vector3) - (voulu - poitrine).normalized() * 0.12
	global_position = tete
	camera.global_transform = Transform3D(regard, voulu)
	_bras_de_vue(esp, q.exclude)
	# Un crabe (ou autre membre de groupes_effaces) collé au visage s'efface en trame (jamais l'écran rempli de carapace).
	var style := get_node_or_null("/root/NavigxStyle")
	if style != null and style.has_method("estomper"):
		for g in groupes_effaces:
			for m in get_tree().get_nodes_in_group(g):
				if m is Node3D:
					style.estomper(m, 0.75 if (m as Node3D).global_position.distance_to(voulu) < 1.6 else 0.0)


var _fondu_joueur := 0.0

## Collée contre un mur, la caméra frôle le joueur : on l'estompe un peu pour voir devant.
func _estomper_joueur() -> void:
	if premiere_personne:
		return
	var style := get_node_or_null("/root/NavigxStyle")
	if style == null or camera == null or not camera.is_inside_tree():
		return
	# Revue DA 3 : le joueur ne s'efface JAMAIS (un gardien « fantôme » casse l'illusion) ; la caméra s'éloigne plutôt
	# (caméra de combat, épaule libre) et c'est le décor qui s'efface. (Seul le chapeau peut s'effacer tout près.)
	var q := 0.0
	if q != _fondu_joueur:
		_fondu_joueur = q
		style.estomper(cible, q)


## Mesures pour les tests (règle IMMERSION) : la part de l'image bouchée par un obstacle à moins de 1,2 m de la caméra
## qui n'est PAS effacé en trame (grille de 7 x 7 rayons), et si un morceau du joueur est effacé (hors chapeau).
static func part_obstacle(cam: Camera3D, j: CollisionObject3D) -> float:
	var espace := cam.get_world_3d().direct_space_state
	var taille := cam.get_viewport().get_visible_rect().size
	var bouche := 0
	for gy in 7:
		for gx in 7:
			var px := Vector2((gx + 0.5) / 7.0 * taille.x, (gy + 0.5) / 7.0 * taille.y)
			var o := cam.project_ray_origin(px)
			var q := PhysicsRayQueryParameters3D.create(o, o + cam.project_ray_normal(px) * 1.2, 1 | 2)
			q.exclude = [j.get_rid()]
			var h := espace.intersect_ray(q)
			if h.is_empty() or absf((h.normal as Vector3).y) > 0.7:
				continue   # sol, plancher, plafond : pas un « obstacle » (on regarde le sol)
			# Le morceau visible touché (même règle que l'effacement de la caméra) : est-il effacé en trame ?
			var efface := false
			var o2 := (h.collider as Node).get_parent()
			while o2 != null and o2.get_parent() != null and o2.get_parent() != o2.get_tree().current_scene and not (o2.get_parent() is Window):
				o2 = o2.get_parent()
			var m2 := maillage_au_point(h.collider as Node, h.position)
			for m in ([m2] if m2 != null else []) + ((o2.find_children("*", "MeshInstance3D", true, false) if o2 != null and o2.find_children("*", "MeshInstance3D", true, false).size() < 40 else [])):
				if float(m.get_meta("navigx_fondu", 0.0)) >= 0.3:
					efface = true
			if not efface:
				bouche += 1
	return bouche / 49.0


static func joueur_efface(j: Node, exceptions: Array = []) -> bool:
	for m in j.find_children("*", "MeshInstance3D", true, false):
		if float(m.get_meta("navigx_fondu", 0.0)) > 0.0:
			var sauf := false
			for e in exceptions:
				if e is Array and e.size() > 0 and (e[0] == m or (e[0] as Node).is_ancestor_of(m)):
					sauf = true
			if not sauf:
				return true
	return false


## L'adversaire à cadrer : le membre de groupe_combat « engage » le plus proche, à moins de 7 m.
func _adversaire() -> Node3D:
	if groupe_combat == "" or cible == null:
		return null
	var mieux: Node3D = null
	var dm := 7.0
	for a in get_tree().get_nodes_in_group(groupe_combat):
		if a is Node3D and ("engage" in a) and a.engage:
			var d := (a as Node3D).global_position.distance_to(cible.global_position)
			if d < dm:
				dm = d; mieux = a
	return mieux


## Les gros obstacles collés à la caméra (poteau, coin de mur) qui couvrent plus de 15 % de l'image : une grille de
## 5 x 5 rayons partant de la caméra (1,6 m). On efface en trame le morceau touché (le maillage),
## pas tout le bâtiment. Chaque image (vérifié : une image sur 3 laissait passer des images bouchées).
func _gros_obstacles(espace: PhysicsDirectSpaceState3D, exclus: Array[RID]) -> void:
	_grille_n += 1
	var taille := camera.get_viewport().get_visible_rect().size
	var compte := {}
	for gy in 5:
		for gx in 5:
			var px := Vector2((gx + 0.5) / 5.0 * taille.x, (gy + 0.5) / 5.0 * taille.y)
			var o := camera.project_ray_origin(px)
			var q := PhysicsRayQueryParameters3D.create(o, o + camera.project_ray_normal(px) * 1.6, _bras.collision_mask)
			q.exclude = exclus
			var h := espace.intersect_ray(q)
			if h.is_empty() or absf((h.normal as Vector3).y) > 0.7:
				continue   # jamais le sol ni un plancher : seulement poteaux et murs
			var m := _maillage_de(h.collider as Node, h.position)
			if m != null and m != cible and not cible.is_ancestor_of(m):
				compte[m] = int(compte.get(m, 0)) + 1
	_grands.clear()
	for m in compte:
		if compte[m] >= 4:          # 4 rayons sur 25 = 16 %
			_grands[m] = true


## Le maillage à effacer pour ce collider : le petit objet entier, sinon le maillage qui porte la collision, sinon (murs
## d'un bâtiment, dont la collision est une boîte à part) le plus petit maillage du bâtiment qui contient le point touché.
func _maillage_de(c: Node, point: Vector3) -> Node:
	var o := _objet_de(c)
	if o != null and _petit(o):
		return o
	return maillage_au_point(c, point)


static func maillage_au_point(c: Node, point: Vector3) -> Node:
	var p := c.get_parent()
	if p is MeshInstance3D:
		return p
	var racine := p
	while racine != null and racine.get_parent() != null and not (racine.get_parent() is Window) and racine.get_parent() != racine.get_tree().current_scene:
		racine = racine.get_parent()
	var mieux: Node = null
	var vol := INF
	for mi in (racine.find_children("*", "MeshInstance3D", true, false) if racine != null else []):
		var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		if ab.grow(0.15).has_point(point) and ab.get_volume() < vol:
			vol = ab.get_volume(); mieux = mi
	return mieux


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
	_gros_obstacles(espace, exclus)
	for g in _grands:
		if is_instance_valid(g):
			vus[g] = true
	for objet in vus:
		if not _estompes.has(objet):
			_estompes[objet] = 0.0
	for objet in _estompes.keys():
		if not is_instance_valid(objet):
			_estompes.erase(objet)
			continue
		var voulu := (0.75 if _grands.has(objet) else 0.6) if vus.has(objet) else 0.0
		# Un gros obstacle collé à la caméra s'efface tout de suite (sinon il bouche l'image le temps du fondu).
		var q2 := voulu if (_grands.has(objet) and voulu > _estompes[objet]) else move_toward(_estompes[objet], voulu, 3.0 * delta)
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
				# Dehors, le chapeau ne s'efface que si la caméra est vraiment dedans (< 0,5 m) ; dedans, comme avant (pièces
				# étroites, caméra par-dessus l'épaule).
				var fq := clampf((1.5 - dch) / 0.4, 0.0, 0.7) if dedans else clampf((0.5 - dch) / 0.25, 0.0, 0.7)
				(f[0] as GeometryInstance3D).set_instance_shader_parameter("fondu", fq)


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


## Un coup (clic) : le bras droit et son arme frappent devant (0,35 s).
func frapper_premiere() -> void:
	_bras_frappe = 0.35


func _bras_de_vue(esp: PhysicsDirectSpaceState3D, exclus: Array) -> void:
	if bras == null or not is_instance_valid(bras) or not premiere_personne:
		return
	var dt := get_process_delta_time()
	var v := 0.0
	if cible is CharacterBody3D:
		v = Vector2((cible as CharacterBody3D).velocity.x, (cible as CharacterBody3D).velocity.z).length()
	_bras_pas += dt * (2.0 + v * 2.2)
	var balance := Vector3(sin(_bras_pas) * 0.012, -absf(cos(_bras_pas)) * 0.016, 0.0) * minf(v / 2.0, 1.6)
	# Un mur collé devant : les bras reculent et descendent (jamais dans le mur, rien n'est dessiné par-dessus).
	var o := camera.global_position
	var q := PhysicsRayQueryParameters3D.create(o, o - camera.global_basis.z * 0.85, _bras.collision_mask)
	q.exclude = exclus
	var h := esp.intersect_ray(q)
	var recul := 0.0
	if not h.is_empty():
		recul = clampf(0.85 - o.distance_to(h["position"]), 0.0, 0.6)
	_bras_recul = lerpf(_bras_recul, recul, 1.0 - exp(-14.0 * dt))
	bras.position = balance + Vector3(0, -_bras_recul * 0.5, _bras_recul)
	var droit := bras.get_node_or_null("BrasDroit") as Node3D
	if droit != null:
		_bras_frappe = maxf(0.0, _bras_frappe - dt)
		var u := 1.0 - _bras_frappe / 0.35 if _bras_frappe > 0.0 else 1.0
		var a := sin(clampf(u, 0.0, 1.0) * PI)
		droit.rotation = Vector3(-1.1 * a, 0.5 * a, -0.4 * a) if _bras_frappe > 0.0 else Vector3.ZERO


## Les bras de vue : deux avant-bras (manche, poignet, main) qui entrent par le bas de l'image, un objet dans chaque main
## (ex. la lanterne à gauche, le sabre à droite : des copies des objets du personnage). Repère de la caméra.
static func bras_de_vue(manche: Color, peau: Color, objet_gauche: Node3D = null, objet_droit: Node3D = null) -> Node3D:
	var racine := Node3D.new(); racine.name = "BrasDeVue"
	for cote in [-1.0, 1.0]:
		var pivot := Node3D.new(); pivot.name = "BrasDroit" if cote > 0 else "BrasGauche"
		var coude := Vector3(0.36 * cote, -0.5, -0.12)
		var main := Vector3(0.24 * cote, -0.27, -0.5)
		pivot.position = coude
		racine.add_child(pivot)
		var st := KitBois._lot()
		var dir := (main - coude).normalized()
		var b := Basis(Quaternion(Vector3.UP, dir))
		var long := coude.distance_to(main)
		KitObjets.cylindre(st, Transform3D(b, Vector3.ZERO), 0.075, 0.062, long * 0.82, manche, 10, 0.25)
		KitObjets.cylindre(st, Transform3D(b, dir * long * 0.8), 0.068, 0.066, long * 0.08, manche.darkened(0.35), 10, 0.0)
		KitObjets.ellipsoide(st, Transform3D(b * Basis.from_scale(Vector3(-1, 1, 1)), dir * long * 0.97), Vector3(0.05, 0.065, 0.04), peau, peau.darkened(0.3), 6, 10)
		var mi := MeshInstance3D.new(); mi.name = "Bras"
		mi.mesh = st.commit()
		mi.material_override = KitBois.mat_peint(Color.WHITE, 0.0, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("navigx_garder", true)
		pivot.add_child(mi)
		var objet := objet_droit if cote > 0 else objet_gauche
		if objet != null:
			var prise := Node3D.new(); prise.name = "Prise"
			prise.position = main - coude
			pivot.add_child(prise)
			if objet.get_parent() != null:
				objet.get_parent().remove_child(objet)
			prise.add_child(objet)
			objet.transform = Transform3D()
			for g in objet.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	racine.visible = false
	return racine
