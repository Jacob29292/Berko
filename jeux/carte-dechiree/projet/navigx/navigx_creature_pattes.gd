# Kit Navigx — une créature à pattes faite en code (crabe géant) : carapace, 8 pattes IK à 2 segments, 2 pinces.
# Utilisé par NavigxCrabe. Réglage : peau = chemin d'un .glb de crabe (carapace et pinces greffées), "" = tout en code.
# Le corps du crabe géant fait en code (semaine 3) : carapace, 8 pattes à 2 segments, 2 pinces à 3 segments.
# Animation procédurale « de studio » :
#   - marche : les pattes se posent en alternance (4 et 4) ; pendant l'appui, le pied recule EXACTEMENT de la distance
#     parcourue par le corps (la phase avance avec la distance, pas avec le temps) : 0 % de glissement ;
#     chaque patte est pliée par une IK à deux segments (genou vers le haut et l'extérieur) ;
#   - la carapace tangue et se balance un peu ; les yeux sur pédoncules suivent ;
#   - attaque : la pince se lève (anticipation), s'ouvre, claque, revient ;
#   - « mort » : retourné sur le dos, pattes qui gigotent puis se replient (le jeu le fait ensuite fuir à la mer).
class_name NavigxCreaturePattes
extends Node3D

var peau := ""              # .glb dont on greffe la carapace et les pinces ("" : tout en code)

const L1 := 0.44            # segment haut de patte (m) : pattes courtes et trapues
const L2 := 0.52            # segment bas
const FOULEE := 0.5         # longueur d'un pas (m)

const ROUGE := Color(0.55, 0.19, 0.12)       # rouge-orangé sombre, accordé à la carapace Meshy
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
var poser_au_sol := not OS.get_cmdline_user_args().has("--sans-pieds-au-sol")   # pieds posés sur le vrai sol (rayons), corps incliné sur la pente
var _incl := Vector2.ZERO
var pieds: Array[Vector3] = []    # position monde de chaque pied


func _ready() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 314
	_carapace = Node3D.new(); _carapace.name = "Carapace"
	add_child(_carapace)
	var st := KitBois._lot()
	# Carapace : un gros ovale bombé et épais (1,6 fois plus large que long), bosse sur le dessus, dessous crème,
	# l'avant dentelé, taches peintes plus claires.
	KitObjets.ellipsoide(st, Transform3D(Basis(), Vector3(0, 0.6, 0)), Vector3(0.78, 0.3, 0.5), ROUGE, CREME, 12, 24)
	KitObjets.ellipsoide(st, Transform3D(Basis(), Vector3(0, 0.74, -0.04)), Vector3(0.55, 0.2, 0.36), ROUGE.lerp(ROUGE_CLAIR, 0.35), Color(-1, 0, 0), 8, 18)
	for k in 7:
		var a := (k + 0.5) / 7.0 * 1.6 - 0.8
		KitObjets.ellipsoide(st, Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 0.74, 0.66, cos(a) * 0.46)), Vector3(0.05, 0.05, 0.1), ROUGE_CLAIR, Color(-1, 0, 0), 5, 8)
	for k in 9:
		var p := Vector3(r.randf_range(-0.45, 0.45), 0.0, r.randf_range(-0.28, 0.28))
		p.y = 0.6 + 0.3 * sqrt(maxf(0.0, 1.0 - pow(p.x / 0.78, 2.0) - pow(p.z / 0.5, 2.0))) + 0.005
		KitObjets.ellipsoide(st, Transform3D(Basis(), p), Vector3(0.07, 0.012, 0.05), ROUGE_CLAIR.lightened(0.12), Color(-1, 0, 0), 4, 8)
	KitBois._fermer(_carapace, st, "Carapace")
	# Yeux sur pédoncules.
	for s in [-1.0, 1.0]:
		var oe := Node3D.new(); oe.position = Vector3(s * 0.15, 0.82, 0.38)
		_carapace.add_child(oe)
		var se := KitBois._lot()
		KitObjets.fuseau(se, Vector3.ZERO, Vector3(0, 0.16, 0.02), 0.035, 0.03, ROUGE_CLAIR, 2)
		KitObjets.ellipsoide(se, Transform3D(Basis(), Vector3(0, 0.19, 0.03)), Vector3(0.05, 0.05, 0.05), NOIR, Color(-1, 0, 0), 6, 10)
		KitBois._fermer(oe, se, "Oeil")
		_yeux.append(oe)
	# Pattes : 4 de chaque côté, courtes et repliées sous le corps.
	for s in [-1.0, 1.0]:
		for k in 4:
			var z := 0.22 - k * 0.16
			var hanche := Vector3(s * 0.55, 0.5, z)
			var pied := Vector3(s * 0.98, 0.0, z * 1.35)
			var decal := (0.0 if (k + (1 if s > 0 else 0)) % 2 == 0 else 0.5)
			_pattes.append([hanche, pied, decal, _segment(L1, 0.125, 0.1, true), _segment(L2, 0.1, 0.03, false)])
	# Pinces : la droite plus grosse (asymétrie), vraie forme de pince (paume renflée, doigt fixe, doigt mobile).
	for s in [-1.0, 1.0]:
		var e := 1.35 if s > 0.0 else 0.95
		var bras := Node3D.new(); bras.position = Vector3(s * 0.42, 0.56, 0.38)
		_carapace.add_child(bras)
		var sb := KitBois._lot()
		KitObjets.fuseau(sb, Vector3.ZERO, Vector3(s * 0.12, 0.04, 0.32) * e, 0.09 * e, 0.08 * e, ROUGE, 3)
		KitObjets.ellipsoide(sb, Transform3D(Basis(), Vector3(s * 0.12, 0.04, 0.32) * e), Vector3(0.085, 0.085, 0.085) * e, ROUGE_CLAIR, Color(-1, 0, 0), 6, 10)
		KitBois._fermer(bras, sb, "Bras")
		var avant := Node3D.new(); avant.position = Vector3(s * 0.12, 0.04, 0.32) * e
		bras.add_child(avant)
		var sa := KitBois._lot()
		KitObjets.ellipsoide(sa, Transform3D(Basis(), Vector3(0, 0, 0.17) * e), Vector3(0.15, 0.13, 0.21) * e, ROUGE_CLAIR.lerp(ROUGE, 0.3), CREME, 10, 18)
		# Doigt fixe, courbe, bout clair.
		var prec := Vector3(0, -0.05, 0.34) * e
		for k in 3:
			var q := prec + Vector3(s * -0.012, -0.004 + k * 0.012, 0.1) * e
			KitObjets.fuseau(sa, prec, q, lerpf(0.06, 0.025, k / 3.0) * e, lerpf(0.05, 0.018, (k + 1) / 3.0) * e, ROUGE.lerp(CREME, k / 2.5), 1)
			prec = q
		KitBois._fermer(avant, sa, "Pince")
		var machoire := Node3D.new(); machoire.position = Vector3(0, 0.06, 0.32) * e
		avant.add_child(machoire)
		var sm := KitBois._lot()
		prec = Vector3.ZERO
		for k in 3:
			var q := prec + Vector3(s * -0.012, 0.004 - k * 0.014, 0.1) * e
			KitObjets.fuseau(sm, prec, q, lerpf(0.055, 0.022, k / 3.0) * e, lerpf(0.045, 0.016, (k + 1) / 3.0) * e, ROUGE.lerp(CREME, k / 2.5), 1)
			prec = q
		KitBois._fermer(machoire, sm, "Machoire")
		_pinces.append([bras, avant, machoire, s])
	# Hybride (choisi après comparaison) : la carapace et les pinces du modèle Meshy (plus de caractère : piquants,
	# gros yeux, bouche), découpées en morceaux et posées sur NOTRE squelette animé (pattes IK, pinces qui frappent).
	if peau != "" and ResourceLoader.exists(peau) and not OS.get_cmdline_user_args().has("--crabe-code-pur"):
		_greffer_meshy()
	for mi in find_children("*", "MeshInstance3D", true, false):
		if mi.get_meta("meshy", false):
			continue
		mi.set_meta("navigx_garder", true)


## Un segment de patte : maillage le long de +Y, de longueur l (il sera orienté par l'IK).
func _segment(l: float, r_haut: float, r_bas: float, genou: bool) -> Node3D:
	var st := KitBois._lot()
	var teinte := Color(0.52, 0.17, 0.11)          # la teinte de la carapace Meshy (assombrie pour la nuit)
	KitObjets.fuseau(st, Vector3.ZERO, Vector3(0, l, 0), r_haut, r_bas, teinte, 3)
	KitObjets.ellipsoide(st, Transform3D(Basis(), Vector3.ZERO), Vector3.ONE * r_haut * 1.12, teinte.lightened(0.06), Color(-1, 0, 0), 6, 10)
	if not genou:
		KitObjets.fuseau(st, Vector3(0, l * 0.8, 0), Vector3(0, l, 0), r_bas * 1.3, r_bas * 0.6, teinte.darkened(0.55), 1)   # pointe foncée
	var n := Node3D.new()
	add_child(n)
	var mi := KitBois._fermer(n, st, "Patte")
	mi.set_meta("navigx_garder", true)
	return n


func attaquer() -> void:
	_attaque = 1.0
	_cote_attaque = -_cote_attaque


## Une menace : une seule pince se lève, s'ouvre et reste un moment en l'air (sans frapper).
func menacer() -> void:
	_menace_t = 1.0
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
	# Le vrai sol (passe collisions) : le corps s'incline sur la pente, chaque pied se pose sur ce qu'il y a dessous
	# (sol, rocher, quai) au lieu d'un plan à plat (les pattes entraient dans le sol et les rochers).
	var esp: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if poser_au_sol and is_inside_tree() else null
	if esp != null and _dos < 0.01:
		var h := func(local: Vector3) -> float:
			var w := global_transform * local
			var q := PhysicsRayQueryParameters3D.create(w + Vector3.UP * 0.7, w + Vector3.DOWN * 0.9, 1)
			var hit := esp.intersect_ray(q)
			return (hit["position"] as Vector3).y if not hit.is_empty() else w.y
		var e := 0.6
		var av: float = h.call(Vector3(0, 0, e)); var ar: float = h.call(Vector3(0, 0, -e))
		var dr: float = h.call(Vector3(e, 0, 0)); var ga: float = h.call(Vector3(-e, 0, 0))
		var s := maxf(global_transform.basis.get_scale().x, 0.01)
		_incl = _incl.lerp(Vector2(clampf(-atan2(av - ar, 2.0 * e * s), -0.5, 0.5), clampf(atan2(dr - ga, 2.0 * e * s), -0.5, 0.5)), 1.0 - exp(-8.0 * delta))
		rotation.x = _incl.x; rotation.z = _incl.y
	# Pattes.
	var corps := _carapace.transform
	# Profilage : immobile (vitesse nulle, pas retourné), les pattes ne bougent pas d'une image à l'autre ; on ne refait
	# pas l'IK des 8 pattes (même image, beaucoup moins de calcul quand une dizaine de crabes attendent).
	var fige := vit < 0.02 and _dos < 0.001
	if not (fige and _pattes_figees):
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
				# Elles gigotent un instant puis se replient contre la carapace (avant : dressées tout droit, le crabe
				# retourné faisait un « cactus » rouge hérissé, critique du testeur).
				var replie := corps * Vector3(repos.x * 0.45, -0.25 + agite * 0.3, repos.z * 0.6)
				pied = pied.lerp(corps * Vector3(repos.x * 0.85, -0.45 + agite, repos.z), _dos)
				pied = pied.lerp(replie, _dos * smoothstep(0.3, 0.9, _t_dos))
			if esp != null and _dos < 0.01:
				var w := global_transform * Vector3(pied.x, 0.0, pied.z)
				var q := PhysicsRayQueryParameters3D.create(w + Vector3.UP * 0.6, w + Vector3.DOWN * 0.8, 1)
				var hit := esp.intersect_ray(q)
				if not hit.is_empty():
					var s2 := maxf(global_transform.basis.get_scale().x, 0.01)
					pied.y += clampf(((hit["position"] as Vector3).y - w.y) / s2, -0.35, 0.35) + 0.05   # (+5 cm : l'épaisseur du bout de la patte)
			_ik(hanche, pied, p[3], p[4], signf(repos.x))
			appuis.append(ph < 0.5 and _dos < 0.01)
			pieds.append(global_transform * pied)
	_pattes_figees = fige
	# Pinces : au repos légèrement levées et qui respirent ; attaque = anticipation, frappe, retour.
	_attaque = maxf(0.0, _attaque - delta * 2.2)
	_menace_t = maxf(0.0, _menace_t - delta * 0.7)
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
		if _menace_t > 0.0 and s == _cote_attaque and _attaque <= 0.0:
			var m := sin(clampf(1.0 - _menace_t, 0.0, 1.0) * PI)
			a = -1.1 * m; ouv = 0.12 + 0.55 * m
		(pc[0] as Node3D).rotation = Vector3(-0.25 + a, s * -0.25, 0)
		(pc[1] as Node3D).rotation = Vector3(0.3 + a * 0.4, s * 0.35, 0)
		(pc[2] as Node3D).rotation = Vector3(-ouv, 0, 0)
	if sur_le_dos:
		_t_dos += delta
	else:
		_t_dos = 0.0


var _t_dos := 0.0
var _pattes_figees := false
var _menace_t := 0.0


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


## Découpe le crabe Meshy en carapace + pince gauche + pince droite (ses petites pattes sont retirées : ce sont les
## nôtres qui marchent), et remplace notre carapace et nos pinces par ces morceaux.
func _greffer_meshy() -> void:
	var src := (load(peau) as PackedScene).instantiate()
	var mis := src.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		src.free()
		return
	var mi0 := mis[0] as MeshInstance3D
	var arr := mi0.mesh.surface_get_arrays(0)
	var mat := mi0.mesh.surface_get_material(0)
	var ab := mi0.mesh.get_aabb()
	src.free()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var e := 0.86                          # même taille que l'ancien crabe (0,9 m de haut)
	var lev := 0.2                         # la carapace est levée : nos pattes la portent
	var groupes := {"corps": SurfaceTool.new(), "g": SurfaceTool.new(), "d": SurfaceTool.new()}
	for g in groupes.values():
		(g as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var pivots := {"g": Vector3(-0.42, 0.5, 0.42), "d": Vector3(0.42, 0.5, 0.42)}
	for t in range(0, idx.size(), 3):
		var c := (vs[idx[t]] + vs[idx[t + 1]] + vs[idx[t + 2]]) / 3.0
		var nx := (c.x - ab.get_center().x) / (ab.size.x * 0.5)
		var ny := (c.y - ab.position.y) / ab.size.y
		var nz := (c.z - ab.get_center().z) / (ab.size.z * 0.5)
		var g := "corps"
		if nz > 0.1 and absf(nx) > 0.38 and ny < 0.62:
			g = "d" if nx > 0.0 else "g"
		elif ny < 0.3 and absf(nx) > 0.5:
			continue                       # ses petites pattes : remplacées par les nôtres
		for k in 3:
			var i := idx[t + k]
			var p := Vector3(vs[i].x - ab.get_center().x, vs[i].y - ab.position.y, vs[i].z - ab.get_center().z) * e + Vector3(0, lev, 0)
			if g != "corps":
				p -= pivots[g]
			var st: SurfaceTool = groupes[g]
			st.set_normal(ns[i]); st.set_uv(uvs[i]); st.add_vertex(p)
	# Notre carapace et nos pinces disparaissent ; les yeux aussi (ceux du modèle ont plus de caractère).
	for c in _carapace.get_children():
		c.queue_free()
	_yeux.clear()
	var teinte := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D if mat is BaseMaterial3D else null
	if teinte != null:
		# Un peu plus sombre et moins saturé (moins criard la nuit), et chaque crabe le sien (revue DA 3 : des clones) :
		# du rouge brique à l'orange brûlé, certains plus vieux et plus sombres.
		var v := randf()
		teinte.albedo_color = Color(0.72, 0.5, 0.48).lerp(Color(1.0, 0.95, 0.5), v).darkened(randf() * 0.12)   # brique sombre → orange brûlé
	var corps_mi := MeshInstance3D.new(); corps_mi.name = "CarapaceMeshy"
	corps_mi.mesh = (groupes["corps"] as SurfaceTool).commit()
	if teinte != null:
		corps_mi.material_override = teinte
	_carapace.add_child(corps_mi)
	# Le dessous : une plaque crème segmentée qui couvre le dessous sombre du modèle (on la voit quand il est retourné).
	var sv := KitBois._lot()
	KitObjets.ellipsoide(sv, Transform3D(Basis(), Vector3(0, lev + 0.1, -0.02)), Vector3(0.66, 0.07, 0.46), CREME, CREME, 8, 20)
	for k in 4:
		var z := -0.24 + k * 0.15
		KitObjets.ellipsoide(sv, Transform3D(Basis(), Vector3(0, lev + 0.03, z)), Vector3(0.5 - absf(z) * 0.6, 0.012, 0.012), CREME.darkened(0.3), Color(-1, 0, 0), 4, 12)
	KitBois._fermer(_carapace, sv, "Dessous")
	_pinces.clear()
	for cote in ["g", "d"]:
		var piv := Node3D.new(); piv.position = pivots[cote]
		_carapace.add_child(piv)
		var pm := MeshInstance3D.new(); pm.mesh = (groupes[cote] as SurfaceTool).commit()
		if teinte != null:
			pm.material_override = teinte
		piv.add_child(pm)
		var vide1 := Node3D.new(); var vide2 := Node3D.new()
		piv.add_child(vide1); piv.add_child(vide2)
		_pinces.append([piv, vide1, vide2, 1.0 if cote == "d" else -1.0])
