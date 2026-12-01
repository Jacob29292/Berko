# Le corps du crabe géant fait en code (semaine 3) : carapace, 8 pattes à 2 segments, 2 pinces à 3 segments.
# Animation procédurale « de studio » :
#   - marche : les pattes se posent en alternance (4 et 4) ; pendant l'appui, le pied recule EXACTEMENT de la distance
#     parcourue par le corps (la phase avance avec la distance, pas avec le temps) : 0 % de glissement ;
#     chaque patte est pliée par une IK à deux segments (genou vers le haut et l'extérieur) ;
#   - la carapace tangue et se balance un peu ; les yeux sur pédoncules suivent ;
#   - attaque : la pince se lève (anticipation), s'ouvre, claque, revient ;
#   - « mort » : retourné sur le dos, pattes qui gigotent puis se replient (le jeu le fait ensuite fuir à la mer).
extends Node3D

const L1 := 0.62            # segment haut de patte (m)
const L2 := 0.78            # segment bas
const FOULEE := 0.7         # longueur d'un pas (m)

const ROUGE := Color(0.6, 0.25, 0.13)        # rouge-orangé sombre : ressort moins sur l'herbe la nuit
const ROUGE_CLAIR := Color(0.74, 0.38, 0.2)
const CREME := Color(0.82, 0.7, 0.52)
const NOIR := Color(0.08, 0.06, 0.05)

var _pattes: Array = []     # [hanche locale, pied repos local, phase décalée, seg1, seg2]
var _pinces: Array = []     # [noeud bras, noeud avant-bras, mâchoire mobile, côté]
var _carapace: Node3D
var _yeux: Array = []
var _phase := 0.0
var _attaque := 0.0         # 0 = rien ; décroît de 1 à 0 pendant l'attaque
var _cote_attaque := 1.0
var _dos := 0.0             # 0 = sur ses pattes, 1 = sur le dos
var _t := 0.0
var appuis: Array[bool] = []      # pour les mesures : patte au sol ?
var pieds: Array[Vector3] = []    # position monde de chaque pied


func _ready() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 314
	_carapace = Node3D.new(); _carapace.name = "Carapace"
	add_child(_carapace)
	var st := KitBois._lot()
	# Carapace : large ovale bombé fait de tranches, bord en dents, dessous crème.
	var tr := 7
	for k in tr:
		var t := float(k) / (tr - 1)
		var y := 0.5 + t * 0.32
		var rx := lerpf(0.72, 0.18, pow(t, 1.6)); var rz := lerpf(0.5, 0.12, pow(t, 1.6))
		var c := ROUGE.lerp(ROUGE_CLAIR, t * 0.6).darkened(r.randf_range(0.0, 0.06))
		KitObjets.cylindre(st, Transform3D(Basis.from_scale(Vector3(rx, 1.0, rz)), Vector3(0, y, 0)), 1.0, 1.0, 0.33 / tr + 0.01, c, 18, 0.0)
	KitObjets.cylindre(st, Transform3D(Basis.from_scale(Vector3(0.7, 1.0, 0.48)), Vector3(0, 0.42, 0)), 1.0, 1.0, 0.1, CREME, 18, 0.2)
	for k in 9:
		var a := (k + 0.5) / 9.0 * PI - PI / 2.0
		KitBois.boite(st, Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 0.74, 0.53, cos(a) * 0.5)), Vector3(0.1, 0.07, 0.16), ROUGE.darkened(0.15), 0.02, 0.0)
	# Taches peintes plus claires sur le dessus.
	for k in 10:
		var p := Vector3(r.randf_range(-0.45, 0.45), 0.0, r.randf_range(-0.3, 0.3))
		p.y = 0.78 - (p.x * p.x + p.z * p.z) * 0.5
		KitObjets.cylindre(st, Transform3D(Basis(), p), 0.06, 0.05, 0.015, ROUGE_CLAIR.lightened(0.15), 10, 0.0)
	KitBois._fermer(_carapace, st, "Carapace")
	# Yeux sur pédoncules.
	for s in [-1.0, 1.0]:
		var oe := Node3D.new(); oe.position = Vector3(s * 0.16, 0.78, 0.36)
		_carapace.add_child(oe)
		var se := KitBois._lot()
		KitObjets.cylindre(se, Transform3D(), 0.035, 0.03, 0.2, ROUGE_CLAIR, 8, 0.1)
		KitObjets.cylindre(se, Transform3D(Basis(), Vector3(0, 0.2, 0)), 0.055, 0.04, 0.07, NOIR, 10, 0.0)
		KitBois._fermer(oe, se, "Oeil")
		_yeux.append(oe)
	# Pattes : 4 de chaque côté.
	for s in [-1.0, 1.0]:
		for k in 4:
			var z := 0.28 - k * 0.2
			var hanche := Vector3(s * 0.6, 0.5, z)
			var pied := Vector3(s * 1.25, 0.0, z * 1.6)
			var decal := (0.0 if (k + (1 if s > 0 else 0)) % 2 == 0 else 0.5)
			_pattes.append([hanche, pied, decal, _segment(L1, 0.09, 0.07), _segment(L2, 0.07, 0.025)])
	# Pinces.
	for s in [-1.0, 1.0]:
		var bras := Node3D.new(); bras.position = Vector3(s * 0.45, 0.55, 0.42)
		_carapace.add_child(bras)
		var sb := KitBois._lot()
		KitDecor._poutre(sb, Vector3.ZERO, Vector3(s * 0.15, 0.05, 0.45), 0.14, 0.14, ROUGE)
		KitBois._fermer(bras, sb, "Bras")
		var avant := Node3D.new(); avant.position = Vector3(s * 0.15, 0.05, 0.45)
		bras.add_child(avant)
		var sa := KitBois._lot()
		# La pince : grosse main bombée + mâchoire fixe.
		KitObjets.cylindre(sa, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.0)), 0.17, 0.2, 0.4, ROUGE_CLAIR, 14, 0.15)
		KitDecor._poutre(sa, Vector3(0, -0.05, 0.4), Vector3(s * -0.03, -0.08, 0.72), 0.1, 0.09, ROUGE.darkened(0.1))
		KitDecor._poutre(sa, Vector3(s * -0.03, -0.08, 0.72), Vector3(s * -0.01, -0.02, 0.8), 0.06, 0.05, CREME)
		KitBois._fermer(avant, sa, "Pince")
		var machoire := Node3D.new(); machoire.position = Vector3(0, 0.07, 0.38)
		avant.add_child(machoire)
		var sm := KitBois._lot()
		KitDecor._poutre(sm, Vector3.ZERO, Vector3(s * -0.03, 0.05, 0.34), 0.09, 0.08, ROUGE.darkened(0.05))
		KitDecor._poutre(sm, Vector3(s * -0.03, 0.05, 0.34), Vector3(s * -0.01, 0.0, 0.42), 0.055, 0.045, CREME)
		KitBois._fermer(machoire, sm, "Machoire")
		_pinces.append([bras, avant, machoire, s])
	for mi in find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("navigx_garder", true)


## Un segment de patte : maillage le long de +Y, de longueur l (il sera orienté par l'IK).
func _segment(l: float, r_haut: float, r_bas: float) -> Node3D:
	var st := KitBois._lot()
	KitObjets.cylindre(st, Transform3D(), r_haut, r_bas, l, ROUGE.darkened(0.05), 8, 0.0)
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, -0.03, 0)), r_haut * 1.25, r_haut * 1.15, 0.07, ROUGE_CLAIR, 8, 0.0)
	var n := Node3D.new()
	add_child(n)
	var mi := KitBois._fermer(n, st, "Patte")
	mi.set_meta("navigx_garder", true)
	return n


func attaquer() -> void:
	_attaque = 1.0
	_cote_attaque = -_cote_attaque


## À appeler à chaque image : vitesse dans le repère du crabe (x = côté, z = avant), dos : 0..1.
func maj(delta: float, vitesse_locale: Vector3, sur_le_dos: bool) -> void:
	_t += delta
	var v := Vector2(vitesse_locale.x, vitesse_locale.z)
	var vit := v.length()
	# La phase avance avec la DISTANCE parcourue : pied d'appui fixe au sol.
	_phase = fposmod(_phase + vit * delta / FOULEE * 0.5, 1.0)
	var dir := v / vit if vit > 0.01 else Vector2.ZERO
	_dos = move_toward(_dos, 1.0 if sur_le_dos else 0.0, delta * 3.0)
	# Carapace : tangage et balancement à la cadence des pas, et retournement.
	var pas := sin(_phase * TAU * 2.0)
	# Retourné : on pivote autour du centre de la carapace (≈ 0,62 m), pas autour du sol (sinon elle s'enterre).
	_carapace.position = Vector3(0, absf(pas) * 0.03 * minf(vit, 2.0) + _dos * 1.24 - sin(_dos * PI) * -0.3, 0)
	_carapace.rotation = Vector3(0.0, 0.0, pas * 0.05 * minf(vit, 2.0) / 2.0 + _dos * PI)
	for i in _yeux.size():
		(_yeux[i] as Node3D).rotation = Vector3(sin(_t * 1.7 + i) * 0.2, 0, sin(_t * 1.3 + i * 2.0) * 0.15)
	# Pattes.
	var corps := _carapace.transform
	appuis.clear(); pieds.clear()
	for p in _pattes:
		var hanche: Vector3 = corps * (p[0] as Vector3)
		var repos: Vector3 = p[1]
		var ph := fposmod(_phase * 2.0 + float(p[2]), 1.0)
		var off := Vector2.ZERO; var leve := 0.0
		if ph < 0.5:
			off = dir * FOULEE * (0.25 - ph)          # appui : recule de la distance parcourue
		else:
			var u := (ph - 0.5) * 2.0
			off = dir * FOULEE * (-0.25 + 0.5 * u)
			leve = sin(u * PI) * 0.2 * minf(vit * 2.0, 1.0)
		var pied := repos + Vector3(off.x, leve, off.y)
		if _dos > 0.01:
			# Sur le dos : les pattes gigotent en l'air, puis se replient.
			var agite := sin(_t * 14.0 + float(p[2]) * 9.0 + repos.z * 6.0) * 0.25 * (1.0 - smoothstep(1.2, 2.5, _t_dos))
			var replie := Vector3(repos.x * 0.6, 1.3 + agite, repos.z * 0.8)
			pied = pied.lerp(corps * Vector3(repos.x * 0.7, -0.7 + agite, repos.z), _dos)
			pied = pied.lerp(replie, 0.0)
		_ik(hanche, pied, p[3], p[4], signf(repos.x))
		appuis.append(ph < 0.5 and _dos < 0.01)
		pieds.append(global_transform * pied)
	# Pinces : au repos légèrement levées et qui respirent ; attaque = anticipation, frappe, retour.
	_attaque = maxf(0.0, _attaque - delta * 2.2)
	for pc in _pinces:
		var s: float = pc[3]
		var a := 0.0; var ouv := 0.12 + sin(_t * 2.0 + s) * 0.05
		if _attaque > 0.0 and s == _cote_attaque:
			var u := 1.0 - _attaque
			if u < 0.35:
				a = -0.9 * smoothstep(0.0, 0.35, u); ouv = 0.6
			elif u < 0.55:
				a = lerpf(-0.9, 0.5, smoothstep(0.35, 0.55, u)); ouv = lerpf(0.6, 0.0, smoothstep(0.45, 0.55, u))
			else:
				a = lerpf(0.5, 0.0, smoothstep(0.55, 1.0, u)); ouv = 0.0
		(pc[0] as Node3D).rotation = Vector3(-0.25 + a, s * -0.25, 0)
		(pc[1] as Node3D).rotation = Vector3(0.3 + a * 0.4, s * 0.35, 0)
		(pc[2] as Node3D).rotation = Vector3(-ouv, 0, 0)
	if sur_le_dos:
		_t_dos += delta
	else:
		_t_dos = 0.0


var _t_dos := 0.0


## IK à deux segments : genou vers le haut et l'extérieur.
func _ik(hanche: Vector3, pied: Vector3, s1: Node3D, s2: Node3D, cote: float) -> void:
	var d := pied - hanche
	var long := clampf(d.length(), 0.05, L1 + L2 - 0.001)
	var dir := d.normalized()
	var cos_a := clampf((L1 * L1 + long * long - L2 * L2) / (2.0 * L1 * long), -1.0, 1.0)
	var a := acos(cos_a)
	var dehors := Vector3(cote, 0, 0)
	var axe := dir.cross(Vector3.UP + dehors * 0.3).normalized()
	if axe.length() < 0.01:
		axe = Vector3.FORWARD
	var genou := hanche + dir.rotated(axe, a * (1.0 if cote > 0 else -1.0)) * L1
	if genou.y < hanche.y - 0.05:
		genou = hanche + dir.rotated(axe, -a * (1.0 if cote > 0 else -1.0)) * L1
	_orienter(s1, hanche, genou)
	_orienter(s2, genou, pied)


func _orienter(seg: Node3D, a: Vector3, b: Vector3) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	seg.transform = Transform3D(Basis(x, y, z), a)
