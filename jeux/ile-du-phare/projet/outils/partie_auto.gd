extends Node
# (Version « nœud » de outils/partie_complete.gd, générée pour le jeu EXPORTÉ : là, l'option -s ne lance pas les
#  scripts d'outils. Le jeu l'ajoute lui-même quand on le lance avec  -- --partie-auto .)
# Test de bout en bout (outil de développement) : on fait toute la partie, en accéléré.
#   godot --path . --fixed-fps 30 -s res://outils/partie_complete.gd -- [--images=C:/dossier]
# Pour chaque coffre : le gardien arrive à côté, combat les crabes qui le gardent (jusqu'à ce qu'ils fuient),
# ouvre le coffre (touche E). Puis il va à la porte du phare et le rallume (E). On vérifie chaque étape.
# Les trajets se font par « téléportation » (les marches à pied sont testées par outils/video_visite.gd).
var n := 0
var jeu: Node3D
var j: CharacterBody3D
var images := ""
var etapes: Array = []
var i_etape := 0
var attente := 0
var resultats := []
var coffres: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			images = a.substr(9)
	if images != "":
		DirAccess.make_dir_recursive_absolute(images)
	jeu = get_tree().current_scene


func _sol_libre(centre: Vector3, rayon: float) -> Vector3:
	# Un point au sol à « rayon » m du centre, hors de l'eau, sans rien de solide (on essaie plusieurs directions).
	var espace := j.get_world_3d().direct_space_state
	var sp := PhysicsShapeQueryParameters3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.4; cap.height = 1.8
	sp.shape = cap
	sp.exclude = [j.get_rid()]
	# On garde le point libre dont le sol est le plus proche de la hauteur du coffre (pas en haut d'une falaise).
	var meilleur := centre + Vector3(0, 0.5, 0)
	var ecart := INF
	for k in 36:
		var a := k * TAU / 36.0
		var p := centre + Vector3(cos(a), 0, sin(a)) * rayon
		var h: float = jeu.hauteur(p.x, p.z)
		if h < 0.2 or absf(h - centre.y) > ecart:
			continue
		# Capsule un peu soulevée : sur une pente, son bas touchait le sol en amont et le point était refusé à tort
		# (depuis que les rochers ont leur vraie forme, il ne restait plus de place « libre » près du coffre 1).
		sp.transform = Transform3D(Basis(), Vector3(p.x, h + 1.3, p.z))
		var touche := espace.intersect_shape(sp, 1)
		if OS.get_cmdline_user_args().has("--debug-sol"):
			print("SOL %d h=%.2f %s" % [k, h, ("libre" if touche.is_empty() else str(touche[0].collider.name) + " / " + str(touche[0].collider.get_parent().name))])
		if touche.is_empty():
			meilleur = Vector3(p.x, h + 0.1, p.z)
			ecart = absf(h - centre.y)
	return meilleur


func _placer(p: Vector3, regarde: Vector3) -> void:
	j.global_position = p
	j.velocity = Vector3.ZERO
	var d := regarde - p
	j.modele.rotation.y = atan2(d.x, d.z)
	j.camera.lacet = atan2(-d.x, -d.z)
	j.camera.global_position = p + Vector3.UP * 1.6


func _process(d: float) -> void:
	if _etape(d):
		get_tree().quit()


func _etape(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = get_tree().root.get_node("NavigxUI")
		if ui._action_titre.is_valid():
			ui._action_titre.call()
		ui.pause_active = false
	if n == 25:
		for c in get_tree().root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c and "corps" in c and c.corps != null:
				j = c
				# La souris de la personne qui passe devant l'écran ne doit pas bouger la caméra pendant le test.
				j.camera.sensibilite = 0.0
				j.camera.vitesse_touches = 0.0
		coffres = jeu.get_tree().get_nodes_in_group("coffres").duplicate()
		print("PARTIE coffres : %d, crabes : %d" % [coffres.size(), jeu.get_tree().get_nodes_in_group("crabes").size()])
		for c in coffres:
			etapes.append(["coffre", c])
		etapes.append(["phare", null])
		etapes.append(["vue", null])
	if j == null or n < 30:
		return false
	if attente > 0:
		attente -= 1
		_image()
		return false
	if i_etape >= etapes.size():
		var ok := resultats.all(func(r): return r[1])
		print("PARTIE résultat : %s" % ("TOUT OK" if ok else "ÉCHEC"))
		for r in resultats: print("  ", "OK  " if r[1] else "RATÉ", r[0])
		return true
	var e: Array = etapes[i_etape]
	match e[0]:
		"coffre":
			var c: Node3D = e[1]
			var eclats_avant: int = jeu.eclats
			var p := _sol_libre(c.global_position, 1.8)
			_placer(p, c.global_position)
			# Les crabes gardiens (à moins de 7 m) : on les combat jusqu'à ce qu'ils fuient.
			var fuis := 0; var gardes := 0
			for cr in jeu.get_tree().get_nodes_in_group("crabes"):
				var crabe := cr as Node3D
				if crabe.global_position.distance_to(c.global_position) > 7.0:
					continue
				gardes += 1
				crabe.global_position = p + (c.global_position - p).normalized().rotated(Vector3.UP, 0.6) * 1.6
				for coup in 6:
					if crabe._fuite:
						break
					j._recharge = 0.0
					j._frapper()
					j._coup_donne = false
					j._attaque = j._touche - 0.01
					j._coup(0.016)
				if crabe._fuite:
					fuis += 1
			resultats.append(["coffre %d : %d crabe(s) gardien(s), %d en fuite après le combat" % [i_etape + 1, gardes, fuis], fuis == gardes])
			print("PARTIE coffre %d : gardien à %.2f m du coffre (3D), coffre en %s, gardien en %s" % [i_etape + 1, j.global_position.distance_to(c.global_position), c.global_position, j.global_position])
			j._agir()
			resultats.append(["coffre %d ouvert (éclats %d → %d)" % [i_etape + 1, eclats_avant, jeu.eclats], jeu.eclats == eclats_avant + 1])
			attente = 45
		"phare":
			var porte: Vector3 = jeu._porte_phare
			var dehors: Vector3 = porte + (porte - jeu.phare.global_position).normalized() * 1.2
			_placer(Vector3(dehors.x, jeu.hauteur(dehors.x, dehors.z) + 0.1, dehors.z), jeu.phare.global_position)
			j._agir()
			resultats.append(["phare rallumé (3 éclats : %s)" % str(jeu.eclats >= 3), jeu.allume])
			attente = 60
		"vue":
			# Plan large de fin : le gardien recule sur le sentier et regarde le phare rallumé.
			var ph: Vector3 = jeu.phare.global_position
			var loin: Vector3 = ph + (jeu._porte_phare - ph).normalized() * 34.0
			_placer(Vector3(loin.x, jeu.hauteur(loin.x, loin.z) + 0.1, loin.z), ph + Vector3(0, 14, 0))
			j.camera.tangage = 0.28
			attente = 120
	i_etape += 1
	_image()
	return false


func _image() -> void:
	if images != "" and n % 3 == 0:
		get_tree().root.get_viewport().get_texture().get_image().save_png(images.path_join("img-%04d.png" % (n / 3)))
