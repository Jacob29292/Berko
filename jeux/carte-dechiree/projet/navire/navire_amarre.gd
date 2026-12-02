# Le navire au quai, où l'on monte et qu'on mène (navire_jouable.gd) : collisions à la vraie forme (coque, ponts, cabine, mâts, barre, cabestan), porte de
# la cabine à la touche d'action, escalier d'embarquement sur le quai, par-dessus le pavois tribord, puis marches vers le pont.
class_name NavireAmarre
extends Node3D

const SOLIDES := ["voilier_navire_coque", "voilier_navire_ponts", "voilier_navire_cabine", "roue", "canot", "porte_cabine",
	"mat_misaine_bas", "mat_grand_bas", "mat_tapecul_bas", "voilier_navire_figure"]
const EMB_Z := -4.6       # où l'on embarque, en long (repère du navire : z = arrière) : le long de l'écoutille, entre les haubans
var porte: Node3D
var _porte_base: Transform3D
var ouverte := false


static func poser(parent: Node, pos: Vector3, rot_y: float, quai_y: float) -> NavireAmarre:
	var n := NavireAmarre.new(); n.name = "Navire"; parent.add_child(n)
	n.position = pos; n.rotation.y = rot_y
	var m := (load("res://modeles/navire_peint.glb") as PackedScene).instantiate() as Node3D
	n.add_child(m)
	load("res://navire/cordages.gd").installer(m)
	preload("res://navire/peinture.gd").appliquer(m)
	for nom: String in SOLIDES:
		var mi := m.find_child(nom, true, false) as MeshInstance3D
		if mi == null: continue
		var f := mi.mesh.create_trimesh_shape(); f.backface_collision = true
		var cs := CollisionShape3D.new(); cs.shape = f
		var corps: PhysicsBody3D
		var a := AnimatableBody3D.new(); a.sync_to_physics = false; corps = a      # le navire bouge : corps mobiles, entraînés par lui
		corps.add_child(cs); mi.add_child(corps); corps.set_meta("navigx_solide", 1.0)
	n.porte = m.find_child("pivot_porte_cabine", true, false)
	if n.porte != null: n._porte_base = n.porte.transform
	# cabestan : seulement le tambour (les barres pleines bouchaient le passage vers la cabine : 70 cm, la largeur du corps)
	n._cylindre(Vector3(-1.4, 3.4, 2.6), 0.42, 1.0)
	n.emb = Node3D.new(); n.emb.name = "Embarquement"; parent.add_child(n.emb)      # reste au quai
	n.emb.position = pos; n.emb.rotation.y = rot_y
	n._embarquement(quai_y - pos.y)
	n.poste_quai = Transform3D(Basis(Vector3.UP, rot_y), pos)
	n.jeu = NavireJouable.new(); n.add_child(n.jeu)
	n.jeu.installer(n, m)
	n.jeu.set_process(false)      # mené au pas physique, avec ceux qui sont à bord
	n.jeu.vent = Vector3(-0.25, 0, 0.97)      # vent de terre : il pousse hors de l'anse
	n.jeu.bordage = 60.0; n.jeu._bordage = 60.0
	return n


var emb: Node3D
var jeu: NavireJouable
var poste_quai: Transform3D
var joueur: NavigxJoueur
var mer: Node                      # NavigxOcean : houle
var terre: Callable                # distance_cote(x, z) : positive à terre
var etat := "quai"                 # quai, manoeuvre, mer
var poste := ""                    # "", barre, cabestan
var _t := 0.0
var _man_t := 0.0
var _man_de: Transform3D
var _man_sens := 1.0
var _recul := 0.0
const POSTES := {"barre": Vector3(-1.0, 2.95, 4.55), "cabestan": Vector3(-0.35, 2.95, 2.0)}
const DUREE_MANOEUVRE := 16.0
const LARGE := Vector3(0, 0, 262)      # où la manoeuvre dépose le navire, cap au sud


func a_bord(p: Vector3) -> bool:
	var l := global_transform.affine_inverse() * p
	return absf(l.x) < 3.75 and l.z > -13.0 and l.z < 13.3 and l.y > -1.2 and l.y < 9.0


func _physics_process(delta: float) -> void:
	_t += delta
	var avant := global_transform
	if etat == "mer":
		if poste == "barre":
			jeu.barre_vers(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), delta)
			for v in jeu.hisse: jeu.hisser(v, float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)), delta)
			jeu.border(float(Input.is_physical_key_pressed(KEY_R)) - float(Input.is_physical_key_pressed(KEY_F)), delta)
	if poste == "cabestan" and etat != "manoeuvre":
		jeu.virer_cabestan(float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)), delta)
	var pos := position
	var cap := jeu.cap
	rotation = Vector3(0, jeu.cap, 0)
	jeu._process(delta)
	if etat == "quai":
		position = pos; jeu.cap = poste_quai.basis.get_euler().y; jeu.vitesse = 0.0
	elif etat == "manoeuvre":
		_manoeuvre(delta)
	else:
		position.y = 0.0
		if terre.is_valid():
			for q in [Vector3(0, 0, -13), Vector3(3, 0, -6), Vector3(-3, 0, -6), Vector3(3, 0, 8), Vector3(-3, 0, 8), Vector3(0, 0, 12)]:
				var g := to_global(q)
				if float(terre.call(g.x, g.z)) > -3.0 and _recul <= 0.0:
					_recul = 6.0; jeu.vitesse = 0.0      # talonné : le navire cule et se dégage
		if _recul > 0.0:
			_recul -= delta
			jeu.vitesse = 0.0; jeu.cap = cap
			position = pos + global_transform.basis.z * 1.1 * delta; position.y = 0.0
	var houle := 0.0; var tang := 0.0; var roul := 0.0
	if etat == "mer" and mer != null:
		var h := []
		for q in [Vector3(0, 0, -9), Vector3(0, 0, 9), Vector3(-3, 0, 0), Vector3(3, 0, 0)]: h.append(float(mer.hauteur_a(to_global(q))))
		houle = (h[0] + h[1] + h[2] + h[3]) / 4.0 * 0.5
		tang = atan2(h[0] - h[1], 18.0) * 0.5; roul = -atan2(h[3] - h[2], 6.0) * 0.3 - deg_to_rad(jeu.vitesse * 0.5)
	else:
		houle = 0.035 * sin(_t * 0.9); roul = deg_to_rad(0.35) * sin(_t * 0.7); tang = deg_to_rad(0.15) * sin(_t * 0.55)
	_houle = lerpf(_houle, houle, 1.0 - exp(-delta * 1.5)); _tang = lerpf(_tang, tang, 1.0 - exp(-delta * 1.2)); _roul = lerpf(_roul, roul, 1.0 - exp(-delta * 1.2))
	position.y = _houle
	rotation = Vector3(_tang, jeu.cap, _roul)
	# ceux qui sont à bord suivent le navire
	if joueur != null and is_instance_valid(joueur):
		var l := avant.affine_inverse() * joueur.global_position
		if absf(l.x) < 3.75 and l.z > -13.0 and l.z < 13.3 and l.y > -1.2 and l.y < 9.0:
			joueur.global_position = global_transform * l
			var dy := wrapf(jeu.cap - avant.basis.get_euler().y, -PI, PI)
			joueur.camera.lacet += dy
			joueur.modele.rotation.y += dy
		if poste != "":
			joueur.global_position = to_global(POSTES[poste])
			joueur.velocity = Vector3.ZERO
			joueur.modele.rotation.y = jeu.cap + PI
			NavigxMonde.montrer(joueur._indic, texte_poste(), to_global(POSTES[poste] + Vector3(0, 2.3, 0)), delta)


var _houle := 0.0
var _tang := 0.0
var _roul := 0.0


func texte_poste() -> String:
	if poste == "cabestan":
		return "W lever l'ancre · S la mouiller (%d %%) · E lâcher" % int(100.0 - jeu._cabestan / 7.2)
	if etat == "quai": return "ESPACE larguer les amarres · E lâcher"
	if etat == "manoeuvre": return "Manoeuvre…"
	var bout := " · ESPACE accoster" if peut_accoster() else ""
	return "A/D barre · W/S voiles · R/F border · %.0f noeuds · ancre %s%s · E lâcher" % [jeu.vitesse * 1.94, "au fond (cabestan)" if jeu._cabestan > 5.0 else "à poste", bout]


func peut_accoster() -> bool:
	return etat == "mer" and Vector2(position.x - LARGE.x, position.z - LARGE.z).length() < 90.0 and jeu.vitesse < 2.5


## Larguer : on déhale le navire hors de l'anse, trop étroite pour virer (16 s) ; accoster : l'inverse.
func larguer_ou_accoster() -> void:
	if poste != "barre": return
	if etat == "quai":
		if jeu.cabestan > 5.0: return      # l'ancre d'abord
		_man_sens = 1.0
	elif peut_accoster(): _man_sens = -1.0
	else: return
	_man_de = Transform3D(Basis(Vector3.UP, jeu.cap), Vector3(position.x, 0, position.z)); _man_t = 0.0; etat = "manoeuvre"


func _manoeuvre(delta: float) -> void:
	_man_t += delta / DUREE_MANOEUVRE
	var u := smoothstep(0.0, 1.0, clampf(_man_t, 0.0, 1.0))
	var fin_cap := PI if _man_sens > 0.0 else poste_quai.basis.get_euler().y
	var fin := LARGE if _man_sens > 0.0 else poste_quai.origin
	var de := _man_de.origin
	var mil := Vector3(0, 0, 214)
	var p := (de.lerp(mil, u)).lerp(mil.lerp(fin, u), u)
	# on ne tourne qu'une fois dégagé du quai : l'arrière balaie 13 m
	var ur := smoothstep(0.4, 1.0, u) if _man_sens > 0.0 else smoothstep(0.0, 0.6, u)
	jeu.cap = lerp_angle(_man_de.basis.get_euler().y, fin_cap, ur)
	position = Vector3(p.x, 0, p.z)
	jeu.vitesse = 0.0; jeu.roue = 0.0
	if _man_t >= 1.0:
		etat = "mer" if _man_sens > 0.0 else "quai"
		if etat == "quai":
			position = poste_quai.origin
			for v in jeu.hisse: jeu.hisse[v] = 0.0


## Touche E à bord : poste le plus proche (pris ou lâché), sinon la porte de la cabine.
func agir() -> bool:
	if poste != "":
		poste = ""; joueur.set_physics_process(true); joueur.camera._distance_voulue = 5.0
		return true
	for nom: String in POSTES:
		if joueur.global_position.distance_to(to_global(POSTES[nom])) < 0.95:
			poste = nom; joueur.set_physics_process(false)
			joueur.camera._distance_voulue = 8.0
			if joueur._lecteur != null: joueur._lecteur.play(joueur.anims["repos"], 0.25)
			joueur._anim = ""
			return true
	return actionner_si_pres(joueur.global_position + Vector3(0, 0.9, 0), 2.2)


func indication() -> Array:
	for nom: String in POSTES:
		if joueur.global_position.distance_to(to_global(POSTES[nom])) < 0.95:
			return ["E  prendre la barre" if nom == "barre" else "E  virer au cabestan (ancre)", to_global(POSTES[nom] + Vector3(0, 2.2, 0))]
	if porte != null and (porte.global_position + Vector3(0, 1, 0)).distance_to(joueur.global_position + Vector3(0, 0.9, 0)) < 2.8:
		return ["E  " + ("fermer" if ouverte else "ouvrir"), porte.global_position + Vector3(0, 2.2, 0)]
	return []


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_SPACE and poste == "barre":
		larguer_ou_accoster()


func _cylindre(c: Vector3, r: float, h: float) -> void:
	var b := AnimatableBody3D.new(); b.sync_to_physics = false
	var cs := CollisionShape3D.new(); var f := CylinderShape3D.new(); f.radius = r; f.height = h; cs.shape = f
	b.add_child(cs); add_child(b); b.position = c


func _planche(centre: Vector3, taille: Vector3, ton := 0.0, collision := true) -> void:
	var dans: Node3D = self if centre.x < 3.0 else emb
	var sb := AnimatableBody3D.new(); sb.sync_to_physics = false; var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = taille; mi.mesh = b
	var sm := ShaderMaterial.new(); sm.shader = _bois()
	sm.set_shader_parameter("ton", ton)
	mi.material_override = sm; mi.set_meta("navigx_garder", true); sb.add_child(mi)
	if collision:
		var cs := CollisionShape3D.new(); var f := BoxShape3D.new(); f.size = taille; cs.shape = f; sb.add_child(cs)
	dans.add_child(sb); sb.position = centre


static var _sh: Shader
static func _bois() -> Shader:
	if _sh == null:
		_sh = Shader.new()
		_sh.code = "shader_type spatial; render_mode specular_disabled; uniform float ton; varying vec3 p;
void vertex() { p = VERTEX + vec3(ton * 7.0); }
float h(float n) { return fract(sin(n * 12.9898) * 43758.5); }
void fragment() { float v = sin(p.z * 60.0 + sin(p.x * 3.0 + ton * 20.0) * 4.0) * sin(p.x * 55.0 + sin(p.z * 3.0) * 4.0); vec3 c = mix(vec3(0.2, 0.125, 0.07), vec3(0.34, 0.22, 0.125), 0.5 + 0.22 * v + 0.35 * (h(floor(ton * 10.0)) - 0.5)); ALBEDO = c; ROUGHNESS = 1.0; }"
	return _sh


func _embarquement(quai: float) -> void:
	var haut := 4.25             # au-dessus du pavois
	var pont := 2.95
	var n := 14
	var pas := 0.32
	var h := (haut - quai) / n
	# le quai est à tribord (x de 3,8 à 8,3) ; l'escalier monte vers l'arrière, contre le bord du quai
	var x0 := 4.35; var x1 := 6.05
	var z0 := EMB_Z - 0.9 - n * pas
	for k in n:
		var y := quai + (k + 1) * h
		_planche(Vector3((x0 + x1) / 2, y - 0.04, z0 + (k + 0.5) * pas), Vector3(x1 - x0, 0.08, pas + 0.03), 0.1 * (k % 5), false)
		_planche(Vector3((x0 + x1) / 2, y - h / 2 - 0.04, z0 + k * pas + 0.02), Vector3(x1 - x0 - 0.1, h, 0.04), 0.55, false)
	_pente(Vector3(0, quai - 0.02, z0 - 0.15), Vector3(0, haut, EMB_Z - 0.86), x0, x1)
	# palier, puis passerelle par-dessus le pavois
	for k in 7:
		_planche(Vector3(x1 - 0.14 - k * 0.245, haut - 0.05, EMB_Z), Vector3(0.235, 0.1, 1.8), 0.13 * (k % 4))
	for k in 5:
		_planche(Vector3((x0 + 2.75) / 2, haut - 0.05, EMB_Z - 0.72 + k * 0.36), Vector3(x0 - 2.75, 0.1, 0.35), 0.17 * (k % 3))
	# palier à l'intérieur du pavois, puis marches le long du bord, vers l'arrière
	for k in 5:
		_planche(Vector3(2.45, haut - 0.05, EMB_Z - 0.72 + k * 0.36), Vector3(1.15, 0.1, 0.35), 0.17 * (k % 3))
	var m := 8
	var hm := (haut - pont) / m
	for k in m - 1:
		_planche(Vector3(2.45, haut - (k + 1) * hm - 0.04, EMB_Z + 0.9 + (k + 0.5) * 0.3), Vector3(1.1, 0.08, 0.33), 0.1 * (k % 5), false)
	_pente(Vector3(0, pont - 0.02, EMB_Z + 0.9 + m * 0.3), Vector3(0, haut + 0.005, EMB_Z + 0.8), 1.9, 3.0)
	for p in [[1.8, EMB_Z - 0.84], [1.8, EMB_Z + 0.95], [2.97, EMB_Z - 0.84]]:
		_planche(Vector3(p[0], (haut + 0.95 + pont) / 2, p[1]), Vector3(0.1, haut + 0.95 - pont, 0.1), 0.7)
	_planche(Vector3(1.8, haut + 0.9, EMB_Z), Vector3(0.07, 0.09, 1.8), 0.6)
	_planche(Vector3(2.45, haut + 0.9, EMB_Z - 0.84), Vector3(1.1, 0.09, 0.07), 0.6)
	# écoutille : le pont du modèle recouvre les deux dernières marches (64 cm à franchir) ; marches de raccord, à corriger dans Blender
	var a := Vector3(0, 0.74, -5.05); var b := Vector3(0, 2.98, -2.68)
	for k in 12:
		var q := a.lerp(b, (k + 0.5) / 12.0)
		_planche(q + Vector3(0, 0.02, 0), Vector3(2.15, 0.07, 0.22), 0.1 * (k % 5), false)
	_pente(a, b, -1.08, 1.08)      # pente continue : on n'y bute pas
	# poteaux, limons et garde-corps
	for p in [[x0 + 0.06, EMB_Z - 0.84], [x1 - 0.06, EMB_Z - 0.84], [x0 + 0.06, EMB_Z + 0.84], [x1 - 0.06, EMB_Z + 0.84]]:
		_planche(Vector3(p[0], (haut + 1.0 + quai) / 2, p[1]), Vector3(0.12, haut + 1.0 - quai, 0.12), 0.7)
	_planche(Vector3(x1 - 0.06, haut + 0.95, EMB_Z), Vector3(0.08, 0.1, 1.8), 0.6)
	_planche(Vector3(x1 - 0.06, haut + 0.5, EMB_Z), Vector3(0.06, 0.08, 1.8), 0.6)
	_planche(Vector3((x0 + x1) / 2, haut + 0.95, EMB_Z + 0.84), Vector3(x1 - x0, 0.1, 0.08), 0.6)
	_planche(Vector3((x0 + x1) / 2, haut + 0.5, EMB_Z + 0.84), Vector3(x1 - x0, 0.08, 0.06), 0.6)
	for s in [-1.0, 1.0]:      # mains courantes de la passerelle
		_planche(Vector3((x0 + 3.15) / 2, haut + 0.95, EMB_Z + s * 0.86), Vector3(x0 - 3.15, 0.08, 0.06), 0.6)
		if s < 0.0: _planche(Vector3(2.8, haut + 0.45, EMB_Z + s * 0.86), Vector3(0.08, 1.0, 0.08), 0.7)


func _pente(a: Vector3, b: Vector3, xa: float, xb: float) -> void:
	var sb := AnimatableBody3D.new(); sb.sync_to_physics = false; var cs := CollisionShape3D.new(); var f := ConvexPolygonShape3D.new()
	var pp := PackedVector3Array()
	for x in [xa, xb]: pp.append_array([a + Vector3(x, 0, 0), b + Vector3(x, 0, 0), b + Vector3(x, -0.25, 0), a + Vector3(x, -0.3, 0)])
	f.points = pp; cs.shape = f; sb.add_child(cs); (self if xa < 3.0 else emb).add_child(sb)


## Porte de la cabine : à moins de la portée, on l'ouvre ou on la ferme.
func actionner_si_pres(p: Vector3, portee: float) -> bool:
	if porte == null: return false
	if (porte.global_position + Vector3(0, 1.0, 0)).distance_to(p) > portee + 0.6: return false
	ouverte = not ouverte
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	var a := 0.0 if ouverte else 1.0
	t.tween_method(func(v: float) -> void: porte.transform = Transform3D(_porte_base.basis * Basis(Vector3.UP, deg_to_rad(-95.0) * v), _porte_base.origin), a, 1.0 - a, 1.0)
	return true
