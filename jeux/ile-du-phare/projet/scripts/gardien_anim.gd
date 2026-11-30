# Le corps du gardien : ses animations (une seule source : celles faites par Meshy pour SON squelette),
# le mélange repos / marche / course selon la vitesse, les pieds posés sur le sol (IK), l'inclinaison
# dans les virages, et les objets tenus en main (points de prise).
#
# Utilisation (joueur.gd) :
#   corps = preload("res://scripts/gardien_anim.gd").new()
#   add_child(corps)
#   corps.lier(jeu, modele) ; corps.tenir(...) puis corps.preparer(jeu, modele)   # après la mise à la taille
#   corps.mettre_a_jour(vitesse_sol, au_sol, delta)   # chaque image de physique
#   corps.attaquer() -> {"duree", "touche"} ; corps.coup_recu() ; corps.mourir()
extends Node3D

# Vitesses du jeu (m/s). La cadence des pas en découle : les pieds ne glissent pas.
const VITESSE_MARCHE := 2.2
const VITESSE_COURSE := 5.0
# Le coup de sabre : « taillade » (Meshy Left_Slash, coup d'une main) ; « attaque » (Meshy Attack) est un saut à deux mains.
const ATTAQUE := "taillade"
const ACCELERE_ATTAQUE := 1.7   # l'animation d'attaque Meshy est lente (2,8 s) : on la joue plus vite
const ACCELERE_COUP := 1.4

var jeu: Node3D
var modele: Node3D
var sk: Skeleton3D
var lecteur: AnimationPlayer
var arbre: AnimationTree
var anims := {}                 # repos, marcher, courir, attaque, coup, mort → nom dans le lecteur
var vitesse_naturelle := {}     # vitesse des pieds au sol dans chaque animation (m/s), mesurée au départ
var attaque_touche := 0.5       # moment du coup (fraction de l'animation), mesuré : la main droite va le plus vite
var _roulis := 0.0
var _cap_avant := 0.0
var _pieds: PiedsAuSol
var _ik: TwoBoneIK3D
var lanterne_porteur: Node3D    # suit la main gauche mais reste pendue droite (pendule)
var _pendule := Vector2.ZERO
var _pendule_v := Vector2.ZERO
var _main_g_avant := Vector3.ZERO


## Relie le corps au modèle (à faire avant tenir() et preparer()).
func lier(le_jeu: Node3D, le_modele: Node3D) -> void:
	jeu = le_jeu
	modele = le_modele
	sk = NavigxPerso.squelette(modele)


func preparer(le_jeu: Node3D, le_modele: Node3D) -> bool:
	lier(le_jeu, le_modele)
	if sk == null:
		return false
	for a in ["repos", "marcher", "courir", ATTAQUE, "coup-recu", "mort"]:
		var f: String = jeu.trouver(["gardien", "anim-" + a + "."])
		if f != "":
			NavigxPerso.animations(modele, f, "attaque" if a == ATTAQUE else a)
	lecteur = NavigxPerso.lecteur(modele)
	for n in lecteur.get_animation_list():
		var lib := n.get_slice("/", 0)
		var cle: String = {"coup-recu": "coup"}.get(lib, lib)
		if n.contains("/") and not anims.has(cle):
			anims[cle] = n
	for k in ["repos", "marcher", "courir"]:
		if anims.has(k):
			lecteur.get_animation(anims[k]).loop_mode = Animation.LOOP_LINEAR
	for k in ["attaque", "coup", "mort"]:
		if anims.has(k):
			lecteur.get_animation(anims[k]).loop_mode = Animation.LOOP_NONE
	_mesurer()
	_arbre()
	_ik_pieds()
	return true


# ---------------------------------------------------------------- Mesures (une fois, au départ)

func _pos_os(nom: String) -> Vector3:
	# Position d'un os dans le repère du modèle, en vrais mètres (le modèle a été mis à l'échelle).
	var i := sk.find_bone(nom)
	var t := modele.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_pose(i)
	return t.origin * modele.scale


## Vitesse des pieds posés au sol : quand un pied touche le sol, il recule (dans le repère du perso)
## exactement à la vitesse où le perso doit avancer pour qu'il ne glisse pas.
func _vitesse_pas(nom: String) -> float:
	var a := lecteur.get_animation(nom)
	var n := 60
	var dt := a.length / n
	var pieds := ["LeftFoot", "RightFoot"]
	var y := {}; var z := {}
	for p in pieds:
		y[p] = []; z[p] = []
	for s in n + 1:
		lecteur.play(nom); lecteur.seek(dt * s, true)
		for p in pieds:
			var q := _pos_os(p)
			y[p].append(q.y); z[p].append(q.z)
	var somme := 0.0; var nb := 0
	for p in pieds:
		var bas: float = (y[p] as Array).min()
		for s in n:
			if y[p][s] < bas + 0.025 and y[p][s + 1] < bas + 0.025:
				somme += (z[p][s] - z[p][s + 1]) / dt
				nb += 1
	return somme / nb if nb > 0 else 0.0


func _mesurer() -> void:
	for k in ["marcher", "courir"]:
		if anims.has(k):
			vitesse_naturelle[k] = maxf(0.3, _vitesse_pas(anims[k]))
	# Le moment du coup : quand la main droite va le plus vite.
	if anims.has("attaque"):
		var a := lecteur.get_animation(anims["attaque"])
		var n := 60
		var avant := Vector3.ZERO
		var plus := 0.0
		for s in n + 1:
			lecteur.play(anims["attaque"]); lecteur.seek(a.length * s / n, true)
			var m := _pos_os("RightHand")
			if s > 0 and m.distance_to(avant) > plus:
				plus = m.distance_to(avant)
				attaque_touche = float(s) / n
			avant = m
	lecteur.stop()


# ---------------------------------------------------------------- Le mélange d'animations

func _arbre() -> void:
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace1D.new()
	loco.sync = true
	loco.min_space = 0.0
	loco.max_space = 10.0
	for k in ["repos", "marcher", "courir"]:
		if anims.has(k):
			var n := AnimationNodeAnimation.new()
			n.animation = anims[k]
			loco.add_blend_point(n, 0.0 if k == "repos" else vitesse_naturelle[k], -1, k)
	bt.add_node("loco", loco, Vector2(0, 0))
	bt.add_node("cadence", AnimationNodeTimeScale.new(), Vector2(200, 0))
	bt.connect_node("cadence", 0, "loco")
	var dernier := "cadence"
	var x := 400
	for k in ["attaque", "coup", "mort"]:
		if not anims.has(k):
			continue
		var an := AnimationNodeAnimation.new()
		an.animation = anims[k]
		bt.add_node(k + "_anim", an, Vector2(x, 200))
		var ts := AnimationNodeTimeScale.new()
		bt.add_node(k + "_vite", ts, Vector2(x, 300))
		bt.connect_node(k + "_vite", 0, k + "_anim")
		var os := AnimationNodeOneShot.new()
		os.fadein_time = 0.12
		os.fadeout_time = 0.25 if k != "mort" else 0.4
		os.mix_mode = AnimationNodeOneShot.MIX_MODE_BLEND
		bt.add_node(k, os, Vector2(x, 0))
		bt.connect_node(k, 0, dernier)
		bt.connect_node(k, 1, k + "_vite")
		dernier = k
		x += 200
	bt.connect_node("output", 0, dernier)
	arbre = AnimationTree.new()
	arbre.name = "Arbre"
	arbre.tree_root = bt
	modele.add_child(arbre)
	arbre.anim_player = arbre.get_path_to(lecteur)
	arbre.process_mode = Node.PROCESS_MODE_ALWAYS
	arbre.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	arbre.active = true
	if anims.has("attaque"): arbre.set("parameters/attaque_vite/scale", ACCELERE_ATTAQUE)
	if anims.has("coup"): arbre.set("parameters/coup_vite/scale", ACCELERE_COUP)
	if anims.has("mort"): arbre.set("parameters/mort_vite/scale", 1.0)


## Position dans le mélange et cadence pour une vitesse au sol donnée : les pieds au sol reculent
## exactement à la vitesse du perso (pas de glisse).
func _melange(v: float) -> Vector2:
	var vm: float = vitesse_naturelle.get("marcher", 1.0)
	var vc: float = vitesse_naturelle.get("courir", 2.5)
	if v < 0.05:
		return Vector2(0.0, 1.0)
	var pos: float
	if v <= VITESSE_MARCHE:
		pos = vm * v / VITESSE_MARCHE          # du repos à la marche
	else:
		pos = lerpf(vm, vc, clampf((v - VITESSE_MARCHE) / (VITESSE_COURSE - VITESSE_MARCHE), 0.0, 1.0))
	# Cadence = vitesse voulue / vitesse des pieds de l'animation à ce point du mélange.
	var cadence := v / maxf(pos, 0.05) if pos >= vm * 0.5 else v / maxf(vm * 0.5, 0.05)
	return Vector2(pos, clampf(cadence, 0.6, 2.6))


func mettre_a_jour(vitesse: float, au_sol: bool, delta: float) -> void:
	if arbre == null:
		return
	var m := _melange(vitesse)
	var actuel: float = arbre.get("parameters/loco/blend_position")
	arbre.set("parameters/loco/blend_position", lerpf(actuel, m.x, 1.0 - exp(-10.0 * delta)))
	arbre.set("parameters/cadence/scale", m.y)
	# Il se penche dans les virages (roulis), plus fort quand il court.
	var cap := modele.rotation.y
	var tourne := wrapf(cap - _cap_avant, -PI, PI) / maxf(delta, 0.001)
	_cap_avant = cap
	var voulu := clampf(-tourne * 0.05 * clampf(vitesse / VITESSE_COURSE, 0.0, 1.0), -0.2, 0.2)
	_roulis = lerpf(_roulis, voulu, 1.0 - exp(-6.0 * delta))
	modele.rotation.z = _roulis
	# Les pieds collés au sol seulement quand il y est.
	if _ik != null:
		_ik.influence = lerpf(_ik.influence, 1.0 if au_sol else 0.0, 1.0 - exp(-12.0 * delta))
	_balancer_lanterne(delta)


func attaquer() -> Dictionary:
	if not anims.has("attaque"):
		return {"duree": 0.45, "touche": 0.25}
	arbre.set("parameters/attaque/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	var d := lecteur.get_animation(anims["attaque"]).length / ACCELERE_ATTAQUE
	return {"duree": d, "touche": d * attaque_touche}


func coup_recu() -> void:
	if anims.has("coup"):
		arbre.set("parameters/coup/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func mourir() -> void:
	if anims.has("mort"):
		arbre.set("parameters/mort/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func attaque_en_cours() -> bool:
	return arbre != null and anims.has("attaque") and bool(arbre.get("parameters/attaque/active"))


# ---------------------------------------------------------------- Les pieds sur le sol (IK)

func _ik_pieds() -> void:
	var cibles := []
	var poles := []
	for cote in ["G", "D"]:
		var c := Marker3D.new(); c.name = "CiblePied" + cote; c.top_level = true
		add_child(c); cibles.append(c)
		var p := Marker3D.new(); p.name = "Genou" + cote
		modele.add_child(p)
		# Les genoux plient vers l'avant : le pôle est devant le genou.
		p.position = Vector3(0.25 if cote == "G" else -0.25, 0.55, 1.2) / modele.scale
		poles.append(p)
	# 1) Ce modificateur lit la pose de l'animation et place les cibles au-dessus du vrai sol.
	_pieds = PiedsAuSol.new()
	_pieds.name = "PiedsAuSol"
	_pieds.corps = self
	_pieds.cibles = cibles
	sk.add_child(_pieds)
	# 2) L'IK à deux os (cuisse, tibia) amène chaque pied sur sa cible.
	_ik = TwoBoneIK3D.new()
	_ik.name = "IKPieds"
	sk.add_child(_ik)
	_ik.set_setting_count(2)
	var os_jambes := [["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"], ["RightUpperLeg", "RightLowerLeg", "RightFoot"]]
	for i in 2:
		_ik.set_root_bone_name(i, os_jambes[i][0])
		_ik.set_middle_bone_name(i, os_jambes[i][1])
		_ik.set_end_bone_name(i, os_jambes[i][2])
		_ik.set_target_node(i, _ik.get_path_to(cibles[i]))
		_ik.set_pole_node(i, _ik.get_path_to(poles[i]))
	_ik.influence = 1.0


## Hauteur du sol sous un point (terrain du jeu).
func sol(x: float, z: float) -> float:
	return jeu.hauteur(x, z)


class PiedsAuSol extends SkeletonModifier3D:
	# Passe 1 du bas du corps, juste après l'animation et avant l'IK :
	#  - remet les bottes presque droit devant (lacet mesuré à chaque image) ;
	#  - « verrouille » le pied posé à l'endroit du sol où il s'est posé (il ne glisse plus) ;
	#  - place les cibles de l'IK sur le vrai sol, et descend le bassin si un pied doit aller plus bas.
	var corps
	var cibles: Array = []
	var _bas := 0.0
	var _min := [INF, INF]            # hauteur la plus basse du pied dans l'animation (lentement oubliée)
	var _verrou := [false, false]
	var _ou := [Vector3.ZERO, Vector3.ZERO]
	var _poids := [0.0, 0.0]
	const LACET_VOULU := 14.0         # degrés (os cheville → orteils) ; vu sur le maillage : environ 4° vers l'extérieur
	const CONTACT := 0.035            # m au-dessus du plus bas : le pied est posé

	func _lacet(sq: Skeleton3D, b: int, orteil: int) -> float:
		var d := sq.get_bone_global_pose(orteil).origin - sq.get_bone_global_pose(b).origin
		return rad_to_deg(atan2(d.x, d.z))

	func _process_modification_with_delta(delta: float) -> void:
		var sq := get_skeleton()
		if sq == null or corps == null or cibles.size() < 2:
			return
		var joueur: Node3D = corps.get_parent()
		var base: float = joueur.global_position.y   # le sol sous la capsule
		var noms := [["LeftFoot", "LeftToes", 1.0], ["RightFoot", "RightToes", -1.0]]
		var haut := (sq.global_transform.basis.inverse() * Vector3.UP).normalized()
		var ecarts := []
		for i in 2:
			var b := sq.find_bone(noms[i][0])
			var o := sq.find_bone(noms[i][1])
			var signe: float = noms[i][2]
			# 1) Les bottes presque droit devant : on enlève ce qui dépasse LACET_VOULU vers l'extérieur.
			if o >= 0:
				var dehors := _lacet(sq, b, o) * signe          # > 0 : le pied pointe vers l'extérieur
				var corr := deg_to_rad(clampf(dehors - LACET_VOULU, -5.0, 35.0)) * -signe
				var g := sq.get_bone_global_pose(b)
				var parent := sq.get_bone_parent(b)
				var pg := sq.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
				sq.set_bone_pose_rotation(b, (pg.basis.inverse() * (Basis(haut, corr) * g.basis)).get_rotation_quaternion())
			# 2) Où l'animation met le pied (monde) et à quelle hauteur par rapport au corps.
			var monde: Vector3 = sq.global_transform * sq.get_bone_global_pose(b).origin
			var h := monde.y - base
			_min[i] = minf(float(_min[i]) + 0.15 * delta, h)
			var pose: bool = h < float(_min[i]) + CONTACT
			var sol_ici: float = corps.sol(monde.x, monde.z)
			var e: float = clampf(sol_ici - base, -0.45, 0.45)
			var cible := monde + Vector3(0, e, 0)
			# 3) Verrou : le pied posé reste où il s'est posé, jusqu'à ce qu'il se lève (ou s'éloigne trop).
			if pose and not _verrou[i]:
				_verrou[i] = true
				_ou[i] = cible
			elif not pose or Vector2(cible.x - _ou[i].x, cible.z - _ou[i].z).length() > 0.35:
				_verrou[i] = false
			_poids[i] = lerpf(_poids[i], 1.0 if _verrou[i] else 0.0, 1.0 - exp(-(25.0 if _verrou[i] else 12.0) * delta))
			var fixe := Vector3(_ou[i].x, cible.y, _ou[i].z)
			cibles[i].global_position = cible.lerp(fixe, _poids[i])
			ecarts.append(e)
		# 4) Le bassin descend pour que le pied le plus bas atteigne son sol (sinon la jambe ne peut pas s'allonger).
		var voulu := minf(0.0, minf(ecarts[0], ecarts[1]))
		_bas = lerpf(_bas, voulu, 1.0 - exp(-10.0 * delta))
		var hb := sq.find_bone("Hips")
		var echelle := sq.global_transform.basis.get_scale().y
		sq.set_bone_pose_position(hb, sq.get_bone_pose_position(hb) + Vector3(0, _bas / maxf(echelle, 0.0001), 0))


# ---------------------------------------------------------------- Les objets en main

## Le point de prise d'une main, défini une fois dans le repère de l'os de la main :
##  - la position : le milieu du gant (sommets du maillage attachés surtout à cet os, en pose de repos) ;
##  - la direction : `axe_repos` (repère du gardien : devant = +Z, sa gauche = +X), voulue quand il est AU REPOS.
##    On la convertit dans le repère de la main sur la 1re image de l'animation de repos : ensuite elle suit la main.
func prise_main(os_main: String, axe_repos: Vector3) -> Transform3D:
	var i := sk.find_bone(os_main)
	var somme := Vector3.ZERO
	var nb := 0
	for mi in modele.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.skin == null:
			continue
		var lien := -1
		for k in m.skin.get_bind_count():
			if m.skin.get_bind_name(k) == os_main or m.skin.get_bind_bone(k) == i:
				lien = k
		if lien < 0:
			continue
		var arr := m.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var poids: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var par := bones.size() / v.size()
		for s in v.size():
			for w in par:
				if bones[s * par + w] == lien and poids[s * par + w] > 0.6:
					somme += v[s]
					nb += 1
	var main_repos := sk.get_bone_global_rest(i)
	var centre_local := main_repos.affine_inverse() * (somme / nb if nb > 0 else main_repos.origin)
	# La direction voulue, vue depuis la main sur la pose de repos de l'animation.
	var main_anim := main_repos
	if anims.has("repos"):
		var actif := arbre != null and arbre.active
		if arbre != null: arbre.active = false
		lecteur.play(anims["repos"]); lecteur.seek(0.0, true)
		main_anim = sk.get_bone_global_pose(i)
		lecteur.stop()
		if arbre != null: arbre.active = actif
	var axe_local := (main_anim.basis.inverse() * axe_repos.normalized()).normalized()
	return Transform3D(Basis(Quaternion(Vector3.UP, axe_local)), centre_local)


## Colle un objet (déjà mis dans son porteur : origine = sa prise, +Y = sa direction) dans une main.
## À appeler après preparer() (il faut l'animation de repos).
func tenir(porteur: Node3D, os_main: String, axe_repos := Vector3(0, 0.6, 0.8)) -> BoneAttachment3D:
	var t := prise_main(os_main, axe_repos)
	var b := BoneAttachment3D.new()
	b.name = "Main_" + os_main
	b.bone_name = os_main
	sk.add_child(b)
	b.add_child(porteur)
	porteur.transform = t
	return b


## La lanterne pend droite sous la main et se balance un peu quand il bouge (pendule amorti).
func _balancer_lanterne(delta: float) -> void:
	if lanterne_porteur == null or delta <= 0.0:
		return
	var p := lanterne_porteur.global_position
	var vit := (p - _main_g_avant) / delta
	_main_g_avant = p
	var droite := modele.global_transform.basis.x.normalized()
	var avant := modele.global_transform.basis.z.normalized()
	# La lanterne traîne derrière le mouvement de la main.
	var pousse := Vector2(vit.dot(avant), vit.dot(droite)) * 0.06
	_pendule_v += (-pousse - _pendule * 9.0) * delta * 12.0
	_pendule_v *= exp(-3.0 * delta)
	_pendule += _pendule_v * delta
	_pendule = _pendule.clamp(Vector2(-0.6, -0.6), Vector2(0.6, 0.6))
	var cap := Basis(Vector3.UP, modele.global_rotation.y)
	var incl := Basis(cap * Vector3.RIGHT, _pendule.x) * Basis(cap * Vector3.FORWARD, _pendule.y)
	lanterne_porteur.global_basis = incl * cap
