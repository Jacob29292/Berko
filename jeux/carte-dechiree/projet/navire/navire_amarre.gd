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


static func poser(parent: Node, pos: Vector3, rot_y: float, _quai_y: float) -> NavireAmarre:
	var n := NavireAmarre.new(); n.name = "Navire"; parent.add_child(n)
	n.position = pos; n.rotation.y = rot_y
	var m := (load("res://modeles/navire_peint.glb") as PackedScene).instantiate() as Node3D
	n.add_child(m)
	var hab := (load("res://modeles/navire_habillage.glb") as PackedScene).instantiate() as Node3D      # château, tableau, préceintes, lisses
	var vieux := m.find_child("voilier_navire_figure", true, false) as MeshInstance3D      # sa forme solide reste, le nouveau goéland la couvre
	if vieux: vieux.layers = 0
	hab.name = "Habillage"; (m.find_child("navire", true, false) if m.find_child("navire", true, false) else m).add_child(hab)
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
	n.poste_quai = Transform3D(Basis(Vector3.UP, rot_y), pos)
	n.jeu = NavireJouable.new(); n.add_child(n.jeu)
	n.jeu.installer(n, m)
	n.jeu.set_process(false)      # mené au pas physique, avec ceux qui sont à bord
	n.jeu.vent = Vector3(-0.25, 0, 0.97)      # vent de terre : il pousse hors de l'anse
	n.jeu.bordage = 60.0; n.jeu._bordage = 60.0
	return n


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


## Amarres au quai : trois cordages tendus du pavois aux bittes, redessinés quand le navire bouge ; largués en mer.
const AMARRES := [[Vector3(2.3, 4.35, -10.4), Vector3(-15, 2.4, 176.35), 0.35], [Vector3(2.75, 4.35, 9.3), Vector3(17, 2.4, 176.35), 0.35], [Vector3(3.3, 4.15, -1.0), Vector3(6, 2.4, 176.35), 0.25]]
var _amarres: MeshInstance3D
var _im := ImmediateMesh.new()


func _process(_d: float) -> void:
	if _amarres == null:
		_amarres = MeshInstance3D.new(); _amarres.mesh = _im; _amarres.top_level = true; _amarres.set_meta("navigx_garder", true)
		var sh := Shader.new()
		sh.code = "shader_type spatial; render_mode specular_disabled; void fragment() { float t = sin((UV.y * 38.0 + UV.x) * 6.2832); ALBEDO = mix(vec3(0.16, 0.11, 0.065), vec3(0.33, 0.24, 0.15), 0.5 + 0.5 * t); ROUGHNESS = 1.0; }"
		var m := ShaderMaterial.new(); m.shader = sh; _amarres.material_override = m
		add_child(_amarres); _amarres.global_transform = Transform3D.IDENTITY
	_amarres.visible = etat == "quai"
	_im.clear_surfaces()
	if etat != "quai": return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in AMARRES:
		var A: Vector3 = to_global(a[0]); var B: Vector3 = a[1]
		var N := 14; var C := 6; var l := A.distance_to(B)
		var P := []
		for k in N + 1:
			var t := float(k) / N
			P.append(A.lerp(B, t) + Vector3(0, -float(a[2]) * 4.0 * t * (1.0 - t), 0))
		for k in N:
			var d: Vector3 = (P[k + 1] - P[k]).normalized(); var u := d.cross(Vector3.UP).normalized(); var w := u.cross(d)
			for c in C:
				var c0 := TAU * c / C; var c1 := TAU * (c + 1) / C
				var n0 := u * cos(c0) + w * sin(c0); var n1 := u * cos(c1) + w * sin(c1)
				for q in [[k, n0, 0], [k, n1, 1], [k + 1, n1, 1], [k, n0, 0], [k + 1, n1, 1], [k + 1, n0, 0]]:
					_im.surface_set_normal(q[1]); _im.surface_set_uv(Vector2(float(c + q[2]) / C, l * q[0] / N / 4.0)); _im.surface_add_vertex(P[q[0]] + (q[1] as Vector3) * 0.035)
	_im.surface_end()


## Les marches du bord (pièce « marches_bord » du port) montent à bord : elles suivent le navire.
func recevoir_marches(port: KitBatiment) -> void:
	var m := port.find_child("marches_bord", true, false) as MeshInstance3D
	if m == null: return
	m.get_parent().remove_child(m); add_child(m)
	m.transform = Transform3D.IDENTITY


## Porte de la cabine : à moins de la portée, on l'ouvre ou on la ferme.
func actionner_si_pres(p: Vector3, portee: float) -> bool:
	if porte == null: return false
	if (porte.global_position + Vector3(0, 1.0, 0)).distance_to(p) > portee + 0.6: return false
	ouverte = not ouverte
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	var a := 0.0 if ouverte else 1.0
	t.tween_method(func(v: float) -> void: porte.transform = Transform3D(_porte_base.basis * Basis(Vector3.UP, deg_to_rad(-95.0) * v), _porte_base.origin), a, 1.0 - a, 1.0)
	return true
