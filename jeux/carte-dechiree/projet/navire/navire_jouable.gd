# Le navire qu'on mène seule : chaque commande agit sur une vraie pièce du modèle (pivots du .glb), avec les butées
# mesurées dans Blender (extras glTF), et la marche du navire en découle.
#   var n := NavireJouable.new(); n.installer(noeud_navire, modele)   # noeud_navire : le Node3D qui flotte
#   n.barre_vers(±1) ; n.border(angle) ; n.hisser(nom, 0..1) ; n.virer_cabestan(±1) ; n.amener_canot()
# Marche : la vitesse vient du vent apparent sur les voiles hissées et bordées au bon angle ; l'ancre mouillée
# arrête le navire ; le safran le fait tourner d'autant plus vite qu'il avance.
class_name NavireJouable
extends Node

const VOILES := ["misaine", "grand", "tapecul"]
const FOCS := ["foc", "trinquette"]
const ANGLE_CORNE := {"misaine": 35.0, "grand": 38.0, "tapecul": 32.0}
const R_GORGE := 0.46            # la gorge de la corne est à ~46 cm derrière l'axe du mât (navire_asset.py)
const VITESSE_MAX := 6.0         # m/s (≈ 12 nœuds au grand largue, voiles pleines)
const PROFONDEUR_ANCRE := 9.0

var navire: Node3D                # ce qui flotte et avance
var modele: Node                  # l'instance du .glb
var p := {}                       # nom de pivot → Node3D
var base := {}                    # nom de pivot → Transform3D au repos
var formes := {}                  # nom de voile → MeshInstance3D
var limites := {}                 # nom de pivot → [min, max] en degrés

# État (cibles) et état courant (lissé : les pièces ont de l'inertie)
var roue := 0.0                   # degrés, ±540
var bordage := -20.0              # angle des gui/cornes (negatif = bâbord) ; les focs suivent
var hisse := {"misaine": 0.0, "grand": 0.0, "tapecul": 0.0, "foc": 0.0, "trinquette": 0.0}
var cabestan := 720.0             # 720° = ancre au fond ; 0° = ancre à poste
var canot := 0.0                  # 0 hissé, 1 à l'eau
var _roue := 0.0
var _bordage := -20.0
var _hisse := {}
var _cabestan := 720.0
var _canot := 0.0
var vent := Vector3(1, 0, 0)      # le vent souffle vers +X (il vient de l'ouest)
var vitesse := 0.0
var cap := 0.0                    # radians, rotation du navire autour de Y


var serrees := {}


func installer(n: Node3D, m: Node) -> void:
	navire = n; modele = m
	for nom in ["roue", "safran", "cabestan", "ancre", "canot"] + VOILES.map(func(v): return "vergue_" + v) \
			+ FOCS.map(func(f): return "foc_" + f):
		var q := modele.find_child("pivot_" + nom, true, false) as Node3D
		if q:
			p[nom] = q; base[nom] = q.transform
			var ex = q.get_meta("extras", {})
			if typeof(ex) == TYPE_DICTIONARY and ex.has("rotation_min_deg"):
				limites[nom] = [float(ex["rotation_min_deg"]), float(ex["rotation_max_deg"])]
	for v in VOILES:
		formes[v] = modele.find_child("voile_" + v, true, false)
		var c := modele.find_child("vergue_" + v, true, false) as Node3D
		if c: p["corne_" + v] = c; base["corne_" + v] = c.transform
		var ex = c.get_meta("extras", {}) if c else {}
		p["course_" + v] = float(ex.get("hisse_course_m", 10.0)) if typeof(ex) == TYPE_DICTIONARY else 10.0
	for f in FOCS:
		formes[f] = modele.find_child("voile_foc_" + f, true, false)
	for v in VOILES:
		var sr := modele.find_child("serree_" + v, true, false) as Node3D
		var gui := modele.find_child("gui_" + v, true, false) as Node3D
		if sr and gui:
			sr.get_parent().remove_child(sr); sr.owner = null; gui.add_child(sr); sr.transform = Transform3D.IDENTITY; serrees[v] = sr
	_hisse = hisse.duplicate()
	cap = navire.rotation.y
	print("NAVIRE JOUABLE : %d pivots, butées %s" % [p.size(), limites])


func borne(nom: String, a: float) -> float:
	if limites.has(nom):
		return clampf(a, limites[nom][0], limites[nom][1])
	return a


# --- commandes (ce que la joueuse fait)
func barre_vers(sens: float, delta: float) -> void:
	roue = clampf(roue + sens * 220.0 * delta, -540.0, 540.0)


func border(sens: float, delta: float) -> void:
	bordage = clampf(bordage + sens * 25.0 * delta, -69.0, 69.0)


func hisser(nom: String, sens: float, delta: float) -> void:
	hisse[nom] = clampf(hisse[nom] + sens * 0.25 * delta, 0.0, 1.0)


func virer_cabestan(sens: float, delta: float) -> void:
	cabestan = clampf(cabestan - sens * 90.0 * delta, 0.0, 720.0)


func amener_canot(sens: float, delta: float) -> void:
	canot = clampf(canot + sens * 0.15 * delta, 0.0, 1.0)


# --- pièces et marche
func _forme(mi: MeshInstance3D, nom: String, v: float) -> void:
	if mi == null:
		return
	var i := mi.find_blend_shape_by_name(nom)
	if i >= 0:
		mi.set_blend_shape_value(i, v)


func _process(delta: float) -> void:
	if navire == null:
		return
	var k := 1.0 - exp(-delta * 3.0)
	_roue = lerpf(_roue, roue, k)
	_bordage = lerpf(_bordage, bordage, 1.0 - exp(-delta * 1.5))
	_cabestan = move_toward(_cabestan, cabestan, 120.0 * delta)
	_canot = move_toward(_canot, canot, 0.2 * delta)
	for nom in hisse:
		_hisse[nom] = move_toward(_hisse[nom], hisse[nom], 0.3 * delta)
	# Roue → safran (±540° → ±35°), cabestan → ancre (2 tours), canot sur ses bossoirs.
	if p.has("roue"): p["roue"].transform = base["roue"] * Transform3D(Basis(Vector3.UP, deg_to_rad(_roue)), Vector3.ZERO)
	if p.has("safran"): p["safran"].transform = base["safran"] * Transform3D(Basis(Vector3.UP, deg_to_rad(_roue / 540.0 * 35.0)), Vector3.ZERO)
	if p.has("cabestan"): p["cabestan"].transform = base["cabestan"] * Transform3D(Basis(Vector3.UP, deg_to_rad(_cabestan)), Vector3.ZERO)
	if p.has("ancre"): p["ancre"].transform = base["ancre"].translated_local(Vector3(0, -PROFONDEUR_ANCRE * _cabestan / 720.0, 0))
	if p.has("canot"): p["canot"].transform = base["canot"].translated_local(Vector3(0, -3.6 * _canot, 0))
	# Voilure : gui et corne tournent autour du mât ; la corne descend et se couche quand on amène.
	for v in VOILES:
		var nom: String = "vergue_" + v
		if p.has(nom):
			p[nom].transform = base[nom] * Transform3D(Basis(Vector3.UP, deg_to_rad(borne(nom, _bordage))), Vector3.ZERO)
		var am: float = 1.0 - _hisse[v]
		if p.has("corne_" + v):
			var g := Vector3(0, 0, R_GORGE)
			var rot := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-ANGLE_CORNE[v] * am)), Vector3.ZERO)
			p["corne_" + v].transform = base["corne_" + v] * Transform3D(Basis(), Vector3(0, -am * float(p["course_" + v]), 0)) \
				* Transform3D(Basis(), g) * rot * Transform3D(Basis(), -g)
		_forme(formes[v], "affalee", am)
		if serrees.has(v):      # voile basse : serrée en boudin sur son gui
			serrees[v].visible = am > 0.9; (formes[v] as Node3D).visible = am <= 0.9
	for f in FOCS:
		var nom: String = "foc_" + f
		if p.has(nom):
			p[nom].transform = base[nom] * Transform3D(Basis(Vector3.UP, deg_to_rad(borne(nom, _bordage * 0.3))), Vector3.ZERO)
		_forme(formes[f], "affalee", 1.0 - _hisse[f])
		if formes[f]: (formes[f] as Node3D).visible = _hisse[f] > 0.03      # affalés : rangés, plus de zigzag en l'air
	# Marche : efficacité des voiles selon l'angle entre le vent et l'avant du navire, et le bordage.
	var avant := -navire.global_transform.basis.z
	var angle_vent := rad_to_deg(acos(clampf(avant.dot(vent.normalized()), -1.0, 1.0)))   # 0 = vent arrière
	var bon_bordage := clampf(90.0 - angle_vent * 0.5, 10.0, 69.0)   # au près on borde, au portant on choque
	var eff := clampf(1.0 - absf(absf(_bordage) - bon_bordage) / 50.0, 0.0, 1.0)
	if angle_vent > 150.0:
		eff *= 0.15   # vent debout : les voiles faseyent
	var voilure := 0.0
	for nom in _hisse:
		voilure += _hisse[nom] * {"misaine": 0.28, "grand": 0.34, "tapecul": 0.14, "foc": 0.14, "trinquette": 0.1}[nom]
	var ancre_tient := clampf(_cabestan / 120.0, 0.0, 1.0)   # dès que l'ancre touche le fond, elle retient
	var cible := VITESSE_MAX * voilure * eff * (1.0 - ancre_tient)
	vitesse = lerpf(vitesse, cible, 1.0 - exp(-delta * 0.25))
	for v in VOILES:   # toile gonflée à la vitesse, faseyante si mal bordée
		_forme(formes[v], "vent_fort", clampf(vitesse / VITESSE_MAX, 0.0, 1.0) * eff)
		_forme(formes[v], "faseye", (1.0 - eff) * _hisse[v] * 0.6)
	cap += -deg_to_rad(_roue / 540.0 * 35.0) * vitesse * 0.012 * delta
	navire.rotation.y = cap
	navire.global_position += avant * vitesse * delta
