# Kit Navigx — l'éclairage de nuit « comme un éclairagiste » (venu de « L'île du phare ») :
#   NavigxLumiere.contour(personnage)                  # liseré bleu lune (2e passe) — ESSAI : sur le gardien de l'île il
#                                                     # faisait des taches rose-blanc (col rouge + bleu) ; à revoir à l'image
#   NavigxLumiere.flaques_aux_lanternes(self, [joueur]) # une flaque de lumière chaude, nette, au sol sous chaque lanterne
#   NavigxLumiere.flaque(lanterne, rayon, couleur)     # la même pour une lumière précise
#   NavigxLumiere.reglages_nuit(env)                   # appelé par NavigxStyle pour « nuit » : brume plus dense au loin,
#                                                     # brume basse au ras de l'eau, ombres bleu-violet (jamais noires)
class_name NavigxLumiere
extends RefCounted

const BLEU_LUNE := Color(0.55, 0.7, 1.0)
const CHAUD := Color(1.0, 0.66, 0.36)


## Ajoute le liseré de lune à toutes les surfaces de noeud (MeshInstance3D, y compris animés).
static func contour(noeud: Node, couleur := BLEU_LUNE, force := 0.6) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_contour.gdshader")
	m.set_shader_parameter("couleur", couleur)
	m.set_shader_parameter("force", force)
	var lune := _vers_lune(noeud)
	m.set_shader_parameter("vers_lune", lune)
	var liste: Array = noeud.find_children("*", "MeshInstance3D", true, false)
	if noeud is MeshInstance3D:
		liste.append(noeud)
	for mi: MeshInstance3D in liste:
		if mi.mesh == null:
			continue
		if mi.material_override != null:
			var o := mi.material_override.duplicate() as Material
			o.next_pass = m
			mi.material_override = o
			continue
		for i in mi.mesh.get_surface_count():
			var a := mi.get_active_material(i)
			if a == null:
				continue
			var b := a.duplicate() as Material
			b.next_pass = m
			mi.set_surface_override_material(i, b)


static func _vers_lune(n: Node) -> Vector3:
	if n.is_inside_tree():
		for l in n.get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			return (l as Node3D).global_basis.z.normalized()
	return Vector3(0.3, 0.8, 0.5).normalized()


## Une flaque de lumière chaude au sol sous une lumière : une 2e lumière courte, posée bas, à la chute presque plate
## (bord net, lisible) ; au-delà de son rayon, la lumière douce de la lanterne fait la transition vers le bleu.
## (Un décalque a été essayé : invisible ou en carré à l'image.)
static func flaque(source: Node3D, rayon := 2.4, couleur := CHAUD, force := 1.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "Flaque"
	l.light_color = couleur
	l.light_energy = 1.3 * force
	l.omni_range = rayon
	l.omni_attenuation = 0.35
	l.shadow_enabled = false
	l.light_specular = 0.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.distance_fade_length = 10.0
	source.add_child(l)
	l.position = Vector3(0, 0.1, 0)
	return l


## Une flaque sous chaque lanterne allumée du kit (nœud « Lanterne… » qui porte une lumière), sauf sous exclus.
static func flaques_aux_lanternes(racine: Node, exclus: Array = [], rayon := 2.6) -> int:
	var nb := 0
	for l in racine.find_children("Lanterne*", "Node3D", true, false):
		var dehors := true
		for e in exclus:
			if e != null and (e == l or (e as Node).is_ancestor_of(l)):
				dehors = false
		var lum := l.find_children("*", "OmniLight3D", false, false)
		if not dehors or lum.is_empty():
			continue
		flaque(l as Node3D, rayon)
		nb += 1
	return nb


## Les réglages de nuit d'un éclairagiste (appelés par NavigxStyle pour l'éclairage « nuit ») : brume plus dense au
## loin et posée dans les creux, ombres bleu-violet foncé lisibles (une ombre noire « troue » l'image).
static func reglages_nuit(e: Environment, densite := 1.0) -> void:
	e.fog_depth_begin = 30.0
	e.fog_depth_end = 420.0
	e.fog_height = 0.35          # au ras de l'eau et dans les creux bas seulement (à 2,2 m elle délavait toute la plage)
	e.fog_height_density = 0.12 * densite
	e.ambient_light_color = e.ambient_light_color.lerp(Color(0.36, 0.38, 0.6), 0.55)
	e.ambient_light_energy = maxf(e.ambient_light_energy, 0.7)


## Pour un jeu qui règle lui-même sa nuit : applique reglages_nuit à l'environnement en place.
static func nuit_profonde(vp: Viewport, densite := 1.0) -> void:
	for w in vp.get_tree().root.find_children("*", "WorldEnvironment", true, false):
		if (w as WorldEnvironment).environment != null:
			reglages_nuit((w as WorldEnvironment).environment, densite)
