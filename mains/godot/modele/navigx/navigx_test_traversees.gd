# Kit Navigx — la mesure DYNAMIQUE des traversées, pendant une partie (testeur, partie automatique) : à ajouter à la
# scène (jeu.add_child(NavigxTestTraversees.new())) ; le bilan s'écrit à la fin (bilan()) ou à la sortie.
# Toutes les 3 images, pour chaque personnage (CharacterBody3D) et créature :
#   - ses objets rigides (chapeau, sabre, lanterne, ceinture, carapace...) : des points de leurs maillages ;
#   - ses os d'extrémité (mains, pieds, tête ; pattes) : leur position ;
# on regarde si le point est DANS un objet solide du décor (corps statique, couche 1) ou SOUS le sol (hauteur(x, z) de
# la scène) de plus de 3 cm. Et : deux créatures qui se traversent (leurs centres plus proches que leurs rayons),
# le sabre (méta « navigx_arme » sur l'objet) qui entre dans le corps de son porteur.
# Ignorés : la méta « navigx_traversable » (herbe, fumée) et les objets dont le joueur peut traverser la forme.
class_name NavigxTestTraversees
extends Node

var jeu: Node
var n := 0
var images := 0
var fautes := {}          # « genre » → nombre d'images
var exemples := {}        # « genre » → premier exemple (texte)
var seuil := 0.03
var _sommets := {}
var _paires := {}         # « genre : a ↔ b » → images


func _ready() -> void:
	jeu = get_tree().current_scene if jeu == null else jeu
	process_priority = 1000


var _cette_image := {}

func _noter(genre: String, texte: String, paire := "") -> void:
	# Une faute par genre et par personnage et par image au plus (pas un compte de points).
	var cle := genre + "|" + paire
	if _cette_image.has(cle):
		return
	_cette_image[cle] = true
	fautes[genre] = int(fautes.get(genre, 0)) + 1
	if paire != "":
		_paires[genre + " : " + paire] = int(_paires.get(genre + " : " + paire, 0)) + 1
	if not exemples.has(genre):
		exemples[genre] = texte


func _physics_process(_d: float) -> void:
	n += 1
	if n % 3 != 0 or jeu == null:
		return
	images += 1
	_cette_image.clear()
	var esp: PhysicsDirectSpaceState3D = (jeu as Node3D).get_world_3d().direct_space_state
	var corps := jeu.find_children("*", "CharacterBody3D", true, false)
	var creatures := []
	for c in corps:
		if not (c as Node3D).is_visible_in_tree():
			continue
		var cb := c as CharacterBody3D
		var exclus: Array[RID] = [cb.get_rid()]
		for autre in corps:
			exclus.append((autre as CharacterBody3D).get_rid())
		var points := []   # [position, nom]
		for mi: MeshInstance3D in cb.find_children("*", "MeshInstance3D", true, false):
			if not mi.is_visible_in_tree() or mi.mesh == null or mi.skin != null or mi.has_meta("navigx_traversable"):
				continue
			var ab := mi.get_aabb()
			if ab.size.length() < 0.06:
				continue
			# 16 sommets du maillage (gardés une fois) : la vraie forme, même pour un objet fin (le coin de la boîte
			# d'un sabre courbe est dans le vide).
			var cle := mi.mesh.get_rid()
			if not _sommets.has(cle):
				var f := mi.mesh.get_faces()
				var s := PackedVector3Array()
				var pas := maxi(1, f.size() / 16)
				for k in range(0, f.size(), pas):
					s.append(f[k])
				_sommets[cle] = s
			for v: Vector3 in _sommets[cle]:
				points.append([mi.global_transform * v, str(mi.name)])
		for sq: Skeleton3D in cb.find_children("*", "Skeleton3D", true, false):
			for b in sq.get_bone_count():
				var nom := sq.get_bone_name(b)
				if sq.get_bone_children(b).is_empty() or nom.contains("Hand") or nom.contains("Foot") or nom == "Head":
					points.append([sq.global_transform * sq.get_bone_global_pose(b).origin, nom])
		for pp in points:
			var p: Vector3 = pp[0]
			if jeu.has_method("hauteur") and p.y < float(jeu.hauteur(p.x, p.z)) - seuil and not _sur_un_plancher(esp, p, exclus):
				_noter("sous le sol", "%s de %s, %.0f cm sous le sol vers %s" % [pp[1], cb.name, (float(jeu.hauteur(p.x, p.z)) - p.y) * 100.0, str(p.snapped(Vector3.ONE * 0.1))], "%s/%s" % [_genre(cb), pp[1]])
				continue
			var q := PhysicsPointQueryParameters3D.new()
			q.position = p; q.collision_mask = 1; q.exclude = exclus
			var h := esp.intersect_point(q, 1)
			if not h.is_empty():
				var o: Object = h[0]["collider"]
				if o is Node and not (o as Node).has_meta("navigx_traversable") and (o as Node).get_parent() != jeu:   # (le sol : compté par « sous le sol »)
					var dans := str((o as Node).get_parent().name) if (o as Node).get_parent() != null else str(o)
					_noter("dans le décor", "%s de %s dans %s vers %s" % [pp[1], cb.name, dans, str(p.snapped(Vector3.ONE * 0.1))], "%s/%s ↔ %s" % [_genre(cb), pp[1], dans.rstrip("0123456789_").replace("@", "")])
		if cb.get("camera") == null:
			creatures.append(cb)
		# Le sabre dans le corps de son porteur : une capsule hanches → cou.
		for arme in cb.find_children("*", "Node3D", true, false):
			if not (arme as Node).has_meta("navigx_arme"):
				continue
			for sq: Skeleton3D in cb.find_children("*", "Skeleton3D", true, false):
				var bh := sq.find_bone("Hips"); var bc := sq.find_bone("Neck")
				if bh < 0 or bc < 0:
					continue
				var a := sq.global_transform * sq.get_bone_global_pose(bh).origin
				var b2 := sq.global_transform * sq.get_bone_global_pose(bc).origin
				var bout := (arme as Node3D).global_transform * Vector3(0, 0.6, 0)
				var milieu := (arme as Node3D).global_transform * Vector3(0, 0.35, 0)
				for p in [bout, milieu]:
					var proj := Geometry3D.get_closest_point_to_segment(p, a, b2)
					if p.distance_to(proj) < 0.13:
						_noter("arme dans le porteur", "%s vers %s" % [cb.name, str(p.snapped(Vector3.ONE * 0.1))], _genre(cb))
	# Deux créatures qui se traversent.
	for i in creatures.size():
		for j in range(i + 1, creatures.size()):
			var a: CharacterBody3D = creatures[i]; var b: CharacterBody3D = creatures[j]
			var ra := float(a.get_meta("navigx_solide", 0.5)); var rb := float(b.get_meta("navigx_solide", 0.5))
			var d := Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()
			if d < (ra + rb) * 0.7 and absf(a.global_position.y - b.global_position.y) < 0.8:
				_noter("créatures l'une dans l'autre", "%s et %s (%.2f m)" % [a.name, b.name, d], "%s ↔ %s" % [_genre(a), _genre(b)])


## Sur un plancher (un bâtiment au-dessus du relief) : le sol ne compte pas là.
func _sur_un_plancher(esp: PhysicsDirectSpaceState3D, p: Vector3, exclus: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, p + Vector3.DOWN * 0.5, 1)
	q.exclude = exclus
	var h := esp.intersect_ray(q)
	return not h.is_empty() and (h["position"] as Vector3).y > float(jeu.hauteur(p.x, p.z)) + 0.02


func _genre(c: Node) -> String:
	if c.get("camera") != null:
		return "joueur"
	for g in c.get_groups():
		if not str(g).begins_with("_"):
			return str(g)
	return "créature"


func bilan() -> void:
	var total := 0
	for g in fautes: total += int(fautes[g])
	print("TRAVERSEES images testées : %d, fautes (par image et par personnage) : %d" % [images, total])
	for g in fautes:
		print("  %s : %d ; ex. %s" % [g, fautes[g], exemples[g]])
	var liste := []
	for k in _paires: liste.append([_paires[k], k])
	liste.sort_custom(func(a, b): return a[0] > b[0])
	for k in mini(liste.size(), 15):
		print("  PIRE %d × %s" % liste[k])


func _exit_tree() -> void:
	bilan()
