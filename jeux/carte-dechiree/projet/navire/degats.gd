# Dégâts du navire en jeu (A6) : trous dans le bordé qui font embarquer l'eau, réparation avec des planches, mât qui
# casse puis qu'on remplace. Agit sur les pièces du .glb : panneaux degat_<k>_intact / _troue / _repare, pivots
# pivot_mat_<m>_haut, éclats eclats_<m>, voilure du mât.
#   var d := Degats.new(); add_child(d); d.installer(navire_node, modele, jeu_navire)
#   d.trouer(k) ; d.reparer(k, delta) -> bool ; d.casser_mat(nom) ; d.remplacer_mat(nom, delta) -> bool ; d.ecoper(delta)
class_name Degats
extends Node

const DEBIT_TROU := 0.08        # m de hauteur d'eau par seconde et par trou (sous la flottaison)
const NIVEAU_PLANCHER := -0.45  # l'eau devient visible au-dessus du plancher de l'entrepont
const NIVEAU_MAX := 1.6         # au-delà, le navire coulerait (on s'arrête là)
const TEMPS_REPARER := 3.0      # secondes pour clouer les planches sur un trou
const TEMPS_MAT := 6.0          # secondes pour dresser le mât de rechange

var navire: Node3D
var modele: Node
var jeu: Node                    # NavireJouable (pour cacher la voilure du mât cassé)
var etat := {}                   # k -> "intact" | "troue" | "repare"
var _avance := {}                # k -> secondes de réparation faites
var niveau := -0.9               # hauteur de l'eau embarquée (repère du navire)
var eau: MeshInstance3D
var casse := {}                  # nom du mât -> angle de chute courant (0 = debout)
var _cible_casse := {}
var _base_mat := {}
var _avance_mat := {}
var _chute := {"misaine": -65.0, "grand": -85.0, "tapecul": -90.0}


func installer(n: Node3D, m: Node, j: Node) -> void:
	navire = n; modele = m; jeu = j
	for k in 6:
		if modele.find_child("degat_%d_intact" % k, true, false):
			etat[k] = "intact"
			_montrer(k)
	for nom in ["misaine", "grand", "tapecul"]:
		var p := modele.find_child("pivot_mat_%s_haut" % nom, true, false) as Node3D
		if p:
			_base_mat[nom] = p.transform
			casse[nom] = 0.0; _cible_casse[nom] = 0.0
			var ex = p.get_meta("extras", {})
			if typeof(ex) == TYPE_DICTIONARY and ex.has("chute_deg"):
				_chute[nom] = float(ex["chute_deg"])
	# L'eau embarquée : un plan bleu-vert dans la coque, visible seulement au-dessus du plancher de l'entrepont.
	eau = MeshInstance3D.new(); eau.name = "EauEmbarquee"
	var pm := PlaneMesh.new(); pm.size = Vector2(5.6, 17.0); eau.mesh = pm
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.12, 0.38, 0.42, 0.82)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.roughness = 0.1
	eau.material_override = mat
	eau.position = Vector3(0, niveau, -1.0)
	navire.add_child(eau)
	print("DÉGÂTS : %d panneaux de bordé, %d mâts cassables" % [etat.size(), _base_mat.size()])


func _montrer(k: int) -> void:
	for e in ["intact", "troue", "repare"]:
		var n := modele.find_child("degat_%d_%s" % [k, e], true, false) as Node3D
		if n:
			n.visible = (e == etat[k])


func trouer(k: int) -> void:
	if etat.get(k, "") != "":
		etat[k] = "troue"; _avance[k] = 0.0
		_montrer(k)
		_bouillon(k, true)
		print("DÉGÂTS : trou dans le bordé, panneau %d" % k)


var _bouillons := {}


## Bouillon d'écume au trou : l'eau s'y engouffre (signe lisible de loin, même quand la vague couvre le trou).
func _bouillon(k: int, oui: bool) -> void:
	if not oui:
		if _bouillons.has(k):
			_bouillons[k].emitting = false
		return
	var mi := modele.find_child("degat_%d_troue" % k, true, false) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	var centre := mi.global_transform * mi.mesh.get_aabb().get_center()
	var cote := signf(navire.to_local(centre).x)
	var pa := CPUParticles3D.new()
	pa.amount = 90; pa.lifetime = 0.9; pa.explosiveness = 0.0
	pa.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; pa.emission_box_extents = Vector3(0.1, 0.25, 0.6)
	pa.direction = Vector3(cote, 0.6, 0); pa.spread = 35.0
	pa.initial_velocity_min = 0.6; pa.initial_velocity_max = 1.6
	pa.gravity = Vector3(0, -4.0, 0)
	pa.scale_amount_min = 0.6; pa.scale_amount_max = 1.4
	var sm := SphereMesh.new(); sm.radius = 0.06; sm.height = 0.12; sm.radial_segments = 6; sm.rings = 3
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.95, 0.98, 1.0); mat.roughness = 0.4
	sm.material = mat
	pa.mesh = sm
	navire.add_child(pa)
	pa.global_position = centre + Vector3(cote * 0.15, 0.1, 0)
	pa.emitting = true
	_bouillons[k] = pa


func reparer(k: int, delta: float) -> bool:
	if etat.get(k, "") != "troue":
		return true
	_avance[k] = _avance.get(k, 0.0) + delta
	if _avance[k] >= TEMPS_REPARER:
		etat[k] = "repare"; _montrer(k); _bouillon(k, false)
		print("DÉGÂTS : panneau %d réparé (planches clouées)" % k)
		return true
	return false


func ecoper(delta: float) -> void:
	niveau = maxf(-2.4, niveau - 0.05 * delta)


func casser_mat(nom: String) -> void:
	_cible_casse[nom] = _chute[nom]
	var ec := modele.find_child("eclats_" + nom, true, false) as Node3D
	if ec: ec.visible = true
	for prefixe in ["voile_", "vergue_", "gui_"]:
		var v := modele.find_child(prefixe + nom, true, false) as Node3D
		if v: v.visible = false
	for cote in ["tribord", "babord"]:
		var h := modele.find_child("haubans_%s_%s_raidis" % [nom, cote], true, false) as Node3D
		if h: h.visible = false
	print("DÉGÂTS : le mât %s casse" % nom)


func remplacer_mat(nom: String, delta: float) -> bool:
	if _cible_casse.get(nom, 0.0) == 0.0:
		return true
	_avance_mat[nom] = _avance_mat.get(nom, 0.0) + delta
	if _avance_mat[nom] >= TEMPS_MAT:
		_cible_casse[nom] = 0.0; _avance_mat[nom] = 0.0
		casse[nom] = 0.0
		var ec := modele.find_child("eclats_" + nom, true, false) as Node3D
		if ec: ec.visible = false
		for prefixe in ["voile_", "vergue_", "gui_"]:
			var v := modele.find_child(prefixe + nom, true, false) as Node3D
			if v: v.visible = true
		for cote in ["tribord", "babord"]:
			var h := modele.find_child("haubans_%s_%s_raidis" % [nom, cote], true, false) as Node3D
			if h: h.visible = true
		print("DÉGÂTS : mât %s remplacé (mât de rechange dressé)" % nom)
		return true
	return false


func trous_ouverts() -> int:
	var n := 0
	for k in etat:
		if etat[k] == "troue":
			n += 1
	return n


func _process(delta: float) -> void:
	if navire == null:
		return
	# L'eau embarque par chaque trou ouvert (les zones de dégâts sont autour de la flottaison).
	niveau = minf(NIVEAU_MAX, niveau + DEBIT_TROU * trous_ouverts() * delta)
	eau.position.y = niveau
	eau.visible = niveau > NIVEAU_PLANCHER
	# Le navire alourdi s'enfonce et gîte un peu du côté des trous (tribord : k = 0..2).
	var lourd := clampf((niveau + 2.4) / 4.0, 0.0, 1.0)
	# (Gîte vers bâbord : l'eau embarquée roule du côté opposé au vent qui pousse les voiles ; le flanc tribord, où
	# sont les trous de la démonstration, se lève, et le trou reste lisible au ras de l'eau.)
	navire.set_meta("enfoncement", lourd * 0.35)
	navire.set_meta("gite", -lourd * 3.0 - (4.0 if trous_ouverts() > 0 else 0.0))
	# Mâts : le tronçon cassé s'écarte, glisse et bascule (même mouvement que dans Blender, navire_asset.py).
	for nom in _base_mat:
		casse[nom] = move_toward(casse[nom], _cible_casse[nom], 70.0 * delta)
		var p := modele.find_child("pivot_mat_%s_haut" % nom, true, false) as Node3D
		var a: float = casse[nom]
		var f := clampf(absf(a) / 30.0, 0.0, 1.0)
		var ecart := -clampf(absf(a) / 10.0, 0.0, 1.0) * 0.9
		var hm: float = {"misaine": 19.0, "grand": 21.0, "tapecul": 12.0}[nom]
		p.transform = _base_mat[nom] * Transform3D(Basis(), Vector3(ecart, -f * (0.42 * hm - 1.3), 0)) \
			* Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(-a)), Vector3.ZERO)
