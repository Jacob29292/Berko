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
# Quelle animation (fichier dans modeles/gardien) pour quelle action. Choisies en les mesurant (outils/mesure_anims.gd)
# et en les regardant (outils/studio_gardien.gd). « attaque » = Meshy Left_Slash (coup d'une main) : Meshy Attack est un
# saut avec un coup à deux mains (la lanterne passait au-dessus de la tête).
# Chantier A étape 3 : animations SUR MESURE d'Uthana (texte → mouvement, sur notre squelette) pour ce qui se fait
# sur place : repos (bouclé par Uthana), coup de sabre, coup reçu.
# Étape 4 : la marche vient d'Uthana AVEC son vrai déplacement (anim-r-…) : _cycle_racine() en tire un cycle bouclé
# et sa vraie vitesse (1,19 m/s) ; glisse mesurée 0,27-0,33 m/s à 2,2 m/s, comme Meshy, mais le buste est droit.
# La course reste celle de Meshy (Uthana avec déplacement : 1,0-1,1 m/s de glisse contre 0,55-0,67 pour Meshy).
# Les versions Uthana « sur place » (anim-u-…-boucle) faisaient glisser les pieds de 1,2 à 4 m/s : abandonnées.
var FICHIERS := {
	"repos": "uthana/anim-u-repos-boucle",
	"marcher": "uthana/anim-r-marcher_v2b",   # marche rapide Uthana (1er déc.) : 9 % de glissement sur sol plat, contre 12-15 %
	"courir": "anim-courir",
	"attaque": "uthana/anim-u-attaque_v2a",   # coup ample et horizontal (1er déc.), le corps tourne avec le sabre
	"coup-recu": "uthana/anim-u-coup",
	"mort": "anim-mort",
}
const ACCELERE_ATTAQUE := 1.15  # le coup de sabre Uthana dure 1,5 s : à peine accéléré
const ACCELERE_COUP := 1.1
# Posture (mesurée avec outils/mesure_anims.gd) : les animations Meshy plient beaucoup les genoux (environ 145° en marche,
# 105° en course) : le gardien avait l'air de se faufiler. On remonte le bassin (les pieds restent au sol grâce à l'IK),
# on lève moins les pieds, et le bassin se balance vers le pied posé.
const REDRESSE_MARCHE := 0.06     # m de bassin en plus en marche
const REDRESSE_COURSE := 0.07
const MONTEE_PIED := 0.7          # le pied qui avance monte à 70 % de la hauteur de l'animation
const BALANCE_BASSIN := 0.03      # m vers le pied posé

var jeu: Node3D
var modele: Node3D
var sk: Skeleton3D
var lecteur: AnimationPlayer
var arbre: AnimationTree
var anims := {}                 # repos, marcher, courir, attaque, coup, mort → nom dans le lecteur
var vitesse_naturelle := {}     # vitesse des pieds au sol dans chaque animation (m/s), mesurée au départ
var attaque_touche := 0.5       # moment du coup (fraction de l'animation), mesuré : la main droite va le plus vite
var redresse := 0.0             # m : de combien le bassin remonte en ce moment (voir REDRESSE_*)
var longueur_jambe := 0.8       # m (cuisse + tibia), mesurée au départ
var cycles := {}               # infos des cycles tirés des animations avec déplacement
var vitesse_racine := {}       # m/s : avance réelle du bassin dans une animation « avec déplacement » (mesurée)
var cadence_corr := 1.0         # réglage fin de la cadence (essais : -- --gardien-cadence=1.2)
var seuil_verrou := 3.2         # m/s : vitesse à partir de laquelle on verrouille les pieds (-- --verrou-marche : 0,5)
var course_corr := 0.8          # réglage de la cadence en course (mesuré sur sol plat : outils/mesure_pieds.gd)
# Verrou des pieds posés : DÉSACTIVÉ. Mesuré (outils/mesure_glisse.gd) : sans verrou, glisse médiane 0,3 m/s en marche
# et 0,5 m/s en course, sans à-coups ; avec verrou, 0,05 à 0,14 m/s mais le pied saute de 30 cm quand l'appui lâche.
# Un saut se voit plus qu'une petite glisse. À reprendre avec une animation dont les pieds sont vraiment immobiles au sol.
var verrou_pieds := true        # verrou des pieds en course (mesuré : 2-8 % au lieu de 10-22 %) ; -- --sans-verrou
var _roulis := 0.0
var _cap_avant := 0.0
var _pieds: PiedsAuSol
var blessure := 0.0:             # 0 = en pleine forme, 1 = presque évanoui (posé par joueur.gd) : se lit sur le corps
	set(v):
		blessure = v
		if _vivant != null:
			_vivant.blessure = v
var regard_ceinture := 0.0:      # s : il baisse les yeux vers sa ceinture (éclats) pendant ce temps (kit NavigxVivant)
	set(v):
		regard_ceinture = v
		if _vivant != null:
			_vivant.regarder(Vector2(0.55, 0.5), v)
var _vivant: NavigxVivant
var vitesse_actuelle := 0.0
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
	# Essai d'une autre animation sans toucher au code : -- --gardien-anim=repos:essais/anim-12
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gardien-cadence="):
			cadence_corr = float(arg.substr(18))
		if arg.begins_with("--gardien-course="):
			course_corr = float(arg.substr(17))
		if arg == "--verrou-marche":
			seuil_verrou = 0.5
		if arg == "--sans-verrou":
			verrou_pieds = false
		if arg == "--gardien-verrou":
			verrou_pieds = true
		if arg.begins_with("--gardien-anim="):
			FICHIERS[arg.substr(15).get_slice(":", 0)] = arg.substr(15).get_slice(":", 1)
	for cle in FICHIERS:
		var f: String = jeu.trouver(["gardien", FICHIERS[cle] + "."])
		if f != "":
			NavigxPerso.animations(modele, f, cle)
	lecteur = NavigxPerso.lecteur(modele)
	for n in lecteur.get_animation_list():
		var lib := n.get_slice("/", 0)
		var cle: String = {"coup-recu": "coup"}.get(lib, lib)
		if n.contains("/") and not anims.has(cle):
			anims[cle] = n
	# Marche / course « avec vrai déplacement » (fichiers uthana/anim-r-…) : on en tire un cycle qui boucle,
	# et on retire l'avance du bassin (sa tendance) : la vitesse du perso = la vitesse de l'animation.
	for k in ["marcher", "courir"]:
		if anims.has(k) and str(FICHIERS.get(k, "")).contains("anim-r-"):
			_cycle_racine(k)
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
			y[p].append(q.y); z[p].append(Vector2(q.x, q.z))
	# Vitesse horizontale du pied posé (dans n'importe quelle direction : le modèle ne regarde pas forcément +Z ;
	# avec le signe de z, un modèle tourné donnait une vitesse négative → 0,3 m/s → les pieds glissaient en course).
	var somme := 0.0; var nb := 0
	for p in pieds:
		var bas: float = (y[p] as Array).min()
		for s in n:
			if y[p][s] < bas + 0.025 and y[p][s + 1] < bas + 0.025:
				somme += ((z[p][s] as Vector2) - (z[p][s + 1] as Vector2)).length() / dt
				nb += 1
	return somme / nb if nb > 0 else 0.0


## Animation avec vrai déplacement (root motion) → cycle bouclé sur place :
##  1) on cherche deux instants t1 < t2 où la pose des jambes et des bras est la même (un cycle de 2 pas) ;
##  2) on recopie l'animation entre t1 et t2 ;
##  3) on retire du bassin son avance moyenne (la droite qui va de t1 à t2) : il reste le balancement, sans dérive.
## La vitesse réelle de l'animation (avance du bassin / durée) est gardée dans vitesse_racine : c'est à cette
## vitesse-là que les pieds posés ne glissent pas.
func _cycle_racine(cle: String) -> void:
	var nom: String = anims[cle]
	var a := lecteur.get_animation(nom)
	var os_pose := ["LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftUpperArm", "RightUpperArm", "Spine"]
	var pistes := {}
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var b := str(a.track_get_path(t)).get_slice(":", 1)
			if b in os_pose:
				pistes[b] = t
	var fps := 30.0
	var n := int(a.length * fps)
	var poses := []
	for i in n + 1:
		var q := []
		for b in os_pose:
			q.append(a.rotation_track_interpolate(pistes[b], i / fps) if pistes.has(b) else Quaternion())
		poses.append(q)
	var cycle_min := 0.7 if cle == "marcher" else 0.45
	var meilleur := INF; var i1 := 0; var i2 := n
	for i in range(int(0.1 * fps), int(n * 0.5)):
		for j in range(i + int(cycle_min * fps), n - 1):
			var d := 0.0
			for k in os_pose.size():
				d += poses[i][k].angle_to(poses[j][k])
			if d < meilleur:
				meilleur = d; i1 = i; i2 = j
	var t1 := i1 / fps; var t2 := i2 / fps
	# Vitesse réelle : avance du bassin entre t1 et t2, en vrais mètres.
	lecteur.play(nom); lecteur.seek(t1, true); var h1 := _pos_os("Hips")
	lecteur.play(nom); lecteur.seek(t2, true); var h2 := _pos_os("Hips")
	lecteur.stop()
	vitesse_racine[cle] = maxf(0.3, Vector2(h2.x - h1.x, h2.z - h1.z).length() / (t2 - t1))
	# Le nouveau cycle.
	var c := Animation.new()
	c.length = t2 - t1
	c.loop_mode = Animation.LOOP_LINEAR
	for t in a.get_track_count():
		var type := a.track_get_type(t)
		if type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var k := c.add_track(type)
		c.track_set_path(k, a.track_get_path(t))
		var p0 := Vector3.ZERO; var p1 := Vector3.ZERO
		if type == Animation.TYPE_POSITION_3D:
			p0 = a.position_track_interpolate(t, t1); p1 = a.position_track_interpolate(t, t2)
		# Le bassin : on recentre aussi le cycle sur sa position de repos (x, z). Sans ça, une animation qui
		# commence loin de l'origine laisse le corps à 2 m devant sa capsule (marche « lanterne levée »).
		var recentre := Vector3.ZERO
		var os_piste := str(a.track_get_path(t)).get_slice(":", 1)
		if type == Animation.TYPE_POSITION_3D and os_piste == "Hips" and sk.find_bone("Hips") >= 0:
			var somme := Vector3.ZERO
			var nb := 0
			for i in range(i1, i2 + 1):
				var u0 := (i / fps - t1) / (t2 - t1)
				somme += a.position_track_interpolate(t, i / fps) - (p1 - p0) * u0
				nb += 1
			var moy := somme / maxf(nb, 1)
			var repos := sk.get_bone_rest(sk.find_bone("Hips")).origin
			recentre = Vector3(moy.x - repos.x, 0.0, moy.z - repos.z)
		for i in range(i1, i2 + 1):
			var temps := i / fps
			var u := (temps - t1) / (t2 - t1)
			match type:
				Animation.TYPE_POSITION_3D:
					var v := a.position_track_interpolate(t, temps)
					# On retire l'avance (x et z) : le cycle revient à son point de départ, le balancement reste.
					var tendance := (p1 - p0) * u
					c.position_track_insert_key(k, temps - t1, v - Vector3(tendance.x, 0.0, tendance.z) - recentre)
				Animation.TYPE_ROTATION_3D:
					c.rotation_track_insert_key(k, temps - t1, a.rotation_track_interpolate(t, temps))
				Animation.TYPE_SCALE_3D:
					c.scale_track_insert_key(k, temps - t1, a.scale_track_interpolate(t, temps))
	var lib := lecteur.get_animation_library(nom.get_slice("/", 0))
	lib.add_animation("cycle", c)
	anims[cle] = nom.get_slice("/", 0) + "/cycle"
	print_verbose("cycle %s : %.2f-%.2f s, écart de pose %.1f rad, vitesse réelle %.2f m/s" % [cle, t1, t2, meilleur, vitesse_racine[cle]])
	cycles[cle] = {"debut": t1, "fin": t2, "ecart": meilleur, "vitesse": vitesse_racine[cle]}


func _mesurer() -> void:
	var c := sk.find_bone("LeftUpperLeg"); var g := sk.find_bone("LeftLowerLeg"); var pi := sk.find_bone("LeftFoot")
	longueur_jambe = (sk.get_bone_global_rest(c).origin.distance_to(sk.get_bone_global_rest(g).origin) + sk.get_bone_global_rest(g).origin.distance_to(sk.get_bone_global_rest(pi).origin)) * sk.global_transform.basis.get_scale().y
	for k in ["marcher", "courir"]:
		if anims.has(k):
			vitesse_naturelle[k] = vitesse_racine[k] if vitesse_racine.has(k) else maxf(0.3, _vitesse_pas(anims[k]))
	if OS.get_cmdline_user_args().has("--gardien-debug"):
		print("GARDIEN vitesses naturelles ", vitesse_naturelle, " anims ", anims)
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
	var c_course := lerpf(1.0, course_corr, clampf((pos - vm) / maxf(vc - vm, 0.01), 0.0, 1.0))
	return Vector2(pos, clampf(cadence * cadence_corr * c_course, 0.5, 3.0))


func mettre_a_jour(vitesse: float, au_sol: bool, delta: float) -> void:
	vitesse_actuelle = vitesse
	if _vivant != null:
		_vivant.vitesse = vitesse
	# Le vent de la course (et une petite brise de mer qui varie) sur la barbe et le pan du manteau.
	if (not tissus.is_empty() or not rabats.is_empty()) and modele != null:
		var t_s := Time.get_ticks_msec() * 0.001
		var air := -modele.global_transform.basis.z.normalized() * vitesse * 0.6 + Vector3(0.25 + 0.2 * sin(t_s * 0.7), 0, 0.15 * sin(t_s * 1.3))
		for s in tissus:
			NavigxTissu.vent(s, air)
		for r in rabats:
			r.vent = Vector3(0.6 + 0.5 * sin(t_s * 0.9), 0, 0.3 * sin(t_s * 1.7))
	if arbre == null:
		return
	var m := _melange(vitesse)
	var actuel: float = arbre.get("parameters/loco/blend_position")
	arbre.set("parameters/loco/blend_position", lerpf(actuel, m.x, 1.0 - exp(-10.0 * delta)))
	arbre.set("parameters/cadence/scale", m.y)
	var r := 0.0
	if vitesse > 0.3:
		r = lerpf(REDRESSE_MARCHE, REDRESSE_COURSE, clampf((vitesse - VITESSE_MARCHE) / (VITESSE_COURSE - VITESSE_MARCHE), 0.0, 1.0))
	redresse = lerpf(redresse, r if au_sol else 0.0, 1.0 - exp(-6.0 * delta))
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

var tissus: Array[SpringBoneSimulator3D] = []
var rabats: Array = []


## La barbe (sous la bouche, grise) et les pans arrière du manteau (sous les hanches, ocre), choisis dans le maillage
## d'un seul morceau par leur place et leur couleur ; deux pans (gauche, droite) qui ne traversent pas les jambes.
func _tissus() -> void:
	var maillage: MeshInstance3D = null
	for mi: MeshInstance3D in modele.find_children("*", "MeshInstance3D", true, false):
		if mi.skin != null:
			maillage = mi
	if maillage == null:
		return
	var tete := sk.get_bone_global_rest(sk.find_bone("Head"))
	var hanches := sk.get_bone_global_rest(sk.find_bone("Hips")).origin
	var pied := sk.get_bone_global_rest(sk.find_bone("LeftFoot")).origin
	var orteil := sk.get_bone_global_rest(sk.find_bone("LeftToes")).origin if sk.find_bone("LeftToes") >= 0 else pied + Vector3(0, 0, 1)
	var devant := signf((orteil - pied).z) if absf((orteil - pied).z) > 0.001 else 1.0   # +Z ou -Z : le devant du modèle
	# Des poids qui ne dépendent QUE de la place (lisses d'un sommet à l'autre) : avec la couleur de la texture, deux
	# sommets voisins recevaient des poids très différents et le maillage se déchirait en pointes.
	var barbe := NavigxTissu.pan(sk, maillage, "Barbe", "Head", func(p: Vector3, _c: Color, os: String) -> float:
		if not (os.contains("Head") or os.contains("Neck")):
			return 0.0   # l'écharpe et le manteau (portés par la poitrine) ne sont pas la barbe
		var l := tete.affine_inverse() * p
		return smoothstep(0.07, -0.16, l.y) * smoothstep(0.02, 0.1, l.z * devant) * (1.0 - smoothstep(0.1, 0.2, absf(l.x))) * 0.85, 3, Vector3.DOWN, {"raideur": 0.9, "trainee": 0.3, "gravite": 1.5, "rayon": 0.03})
	if barbe != null:
		tissus.append(barbe)
	# (Pas encore assez bons pour le jeu : le dos du manteau s'évase plus que la place mesurée, les pans rentrent dedans.
	# Essai seulement avec -- --pans-manteau.)
	if not OS.get_cmdline_user_args().has("--pans-manteau"):
		print("TISSU chaînes : ", tissus.size(), " ; pans : 0")
		return
	# Les pans du manteau : deux morceaux séparés (re-peser le maillage d'un seul morceau le déchirait), posés sur le bas
	# du dos (la place du dos est lue dans le maillage), à la couleur du manteau, avec leur ressort ; jamais vers les jambes.
	var m_sq := sk.global_transform.affine_inverse() * maillage.global_transform
	var pos: PackedVector3Array = maillage.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var teinte := Color.WHITE
	if maillage.get_surface_override_material_count() > 0 and maillage.get_surface_override_material(0) is BaseMaterial3D:
		teinte = (maillage.get_surface_override_material(0) as BaseMaterial3D).albedo_color
	var y0 := hanches.y + 0.02   # sous la ceinture
	# Le dos du manteau à cette hauteur : le sommet le plus en arrière, sur toute la largeur des hanches.
	var dos := -INF
	for v in pos:
		var p := m_sq * v
		if absf(p.y - y0) < 0.05 and absf(p.x - hanches.x) < 0.16:
			dos = maxf(dos, -(p.z - hanches.z) * devant)
	for cote in [-1.0, 1.0]:
		var xc: float = hanches.x + cote * 0.085
		if dos == -INF:
			continue
		var point := Vector3(xc, y0, hanches.z - devant * (dos + 0.025))
		var c := NavigxVivant._couleur_peau(sk, maillage, point + Vector3(0, -0.1, devant * 0.02)) * teinte
		var r := NavigxTissu.rabat(sk, "Hips", point, Vector3(0, 0, -devant), Vector2(0.19, 0.5), Color(1, 0, 0) if OS.get_cmdline_user_args().has("--rabat-rouge") else Color(clampf(c.r, 0, 1), clampf(c.g, 0, 1), clampf(c.b, 0, 1)), 1.1, 0.26)
		if r != null:
			rabats.append(r)
	print("TISSU chaînes : ", tissus.size(), " ; pans : ", rabats.size(), " ; devant ", devant, " ; hanches ", hanches)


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
	# 3) La vie au repos (après l'IK) : respiration, regard qui balaie, poids qui change.
	_vivant = NavigxVivant.new()
	_vivant.name = "Vivant"
	_vivant.modele = modele
	sk.add_child(_vivant)
	# Les yeux sont peints dans la texture Meshy : des paupières qui clignent (place des yeux mesurée : yeux.json).
	# Le gardien vivant (paupières, barbe) est mis de côté (priorité : les collisions) : seulement avec -- --gardien-vivant.
	var vivant_on := OS.get_cmdline_user_args().has("--gardien-vivant")
	var rg: Array[String] = []
	if vivant_on:
		rg = ["crabes", "navigx_regard"]   # il suit des yeux un crabe ou un objet proche
	_vivant.regard_groupes = rg
	if vivant_on and FileAccess.file_exists("res://modeles/gardien-v2/yeux.json") and not OS.get_cmdline_user_args().has("--sans-paupieres"):
		var y: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modeles/gardien-v2/yeux.json"))
		var maillage: MeshInstance3D = null
		for mi: MeshInstance3D in modele.find_children("*", "MeshInstance3D", true, false):
			if mi.skin != null:
				maillage = mi
		var yeux := []
		for k in ["oeil0", "oeil1"]:
			var h: Array = y[k]["head"]
			yeux.append(Vector3(h[0], h[1], h[2]))
		_vivant.paupieres(sk, maillage, yeux, float(y.get("rayon", 0.022)))
	# La barbe et les pans du manteau bougent (ressorts du kit NavigxTissu) : ils suivent la course, les arrêts, le vent.
	if vivant_on and not OS.get_cmdline_user_args().has("--sans-tissu"):
		_tissus()
	var os_jambes := [["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"], ["RightUpperLeg", "RightLowerLeg", "RightFoot"]]
	for i in 2:
		_ik.set_root_bone_name(i, os_jambes[i][0])
		_ik.set_middle_bone_name(i, os_jambes[i][1])
		_ik.set_end_bone_name(i, os_jambes[i][2])
		_ik.set_target_node(i, _ik.get_path_to(cibles[i]))
		_ik.set_pole_node(i, _ik.get_path_to(poles[i]))
	_ik.influence = 1.0


## Hauteur du sol sous un point (terrain du jeu).
var sol_fixe := NAN          # outils de mesure : un sol plat de test à cette hauteur (NAN = le vrai terrain)


func sol(x: float, z: float) -> float:
	return sol_fixe if not is_nan(sol_fixe) else jeu.hauteur(x, z)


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
	var _avant := [Vector3.ZERO, Vector3.ZERO]
	var _monte := 0.0
	var _libre := [true, true]
	var _bascule := 0.0
	const LACET_VOULU := 14.0         # degrés (os cheville → orteils) ; vu sur le maillage : environ 4° vers l'extérieur
	const CONTACT := 0.035            # m au-dessus du plus bas : le pied est posé
	const LEVE := 0.07                # m au-dessus du plus bas : le pied est levé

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
			# Pas lourds : le pied qui avance se lève moins haut que dans l'animation (MONTEE_PIED).
			var leve: float = maxf(0.0, h - float(_min[i])) * (1.0 - corps.MONTEE_PIED)
			var cible := monde + Vector3(0, e - leve, 0)
			# 3) Verrou (méthode classique) : appui = pied bas ET quasi immobile dans le monde selon l'animation ;
			#    pendant l'appui, la cible de l'IK est figée au sol ; au décollage (pied qui monte, ou jambe qui ne
			#    peut plus atteindre), on relâche en fondu sur ~0,1 s.
			var v_anim: float = Vector2(monde.x - _avant[i].x, monde.z - _avant[i].z).length() / maxf(delta, 0.0001)
			_avant[i] = monde
			var v_corps: float = Vector2(joueur.velocity.x, joueur.velocity.z).length() if "velocity" in joueur else 0.0
			var leve_pied: bool = h > float(_min[i]) + LEVE
			var appui: bool = pose and v_anim < maxf(0.6, v_corps * 0.6)
			var cuisse_os := sq.find_bone(["LeftUpperLeg", "RightUpperLeg"][i])
			var hanche_m: Vector3 = sq.global_transform * sq.get_bone_global_pose(cuisse_os).origin
			var trop_loin: bool = _verrou[i] and hanche_m.distance_to(Vector3(_ou[i].x, cible.y, _ou[i].z)) > corps.longueur_jambe * 1.1
			if leve_pied:
				_libre[i] = true
			# En marche, le verrou fait pire (mesuré 20-30 %) : seulement à partir du petit trot.
			if appui and not _verrou[i] and _libre[i] and corps.verrou_pieds and v_corps > corps.seuil_verrou:
				_verrou[i] = true
				_libre[i] = false
				_ou[i] = cible
			elif _verrou[i] and (leve_pied or trop_loin):
				_verrou[i] = false
			_poids[i] = move_toward(_poids[i], 1.0 if _verrou[i] else 0.0, delta / (0.04 if _verrou[i] else 0.1))
			var fixe := Vector3(_ou[i].x, cible.y, _ou[i].z)
			cibles[i].global_position = cible.lerp(fixe, float(_poids[i]))
			ecarts.append(e)
		# 4) Le bassin : il descend si un pied doit aller plus bas que le corps (pente) ; il REMONTE pour redresser
		#    les genoux (corps.redresse) tant que les jambes peuvent encore atteindre leurs pieds ; et il se balance
		#    vers le pied posé (un gardien lourd passe son poids d'un pied à l'autre).
		var voulu := minf(0.0, minf(ecarts[0], ecarts[1]))
		_bas = lerpf(_bas, voulu, 1.0 - exp(-10.0 * delta))
		var monte: float = corps.redresse
		for i in 2:
			var cuisse := sq.find_bone(["LeftUpperLeg", "RightUpperLeg"][i])
			var u: Vector3 = sq.global_transform * sq.get_bone_global_pose(cuisse).origin
			var t: Vector3 = cibles[i].global_position
			var horiz := Vector2(t.x - u.x, t.z - u.z).length()
			var l: float = corps.longueur_jambe * 0.97
			if horiz < l:
				monte = minf(monte, (t.y - u.y) + sqrt(l * l - horiz * horiz) - _bas)
		monte = maxf(0.0, monte)
		_monte = lerpf(_monte, monte, 1.0 - exp(-8.0 * delta))
		var bascule: float = (float(_poids[0]) - float(_poids[1])) * corps.BALANCE_BASSIN
		_bascule = lerpf(_bascule, bascule, 1.0 - exp(-8.0 * delta))
		var hb := sq.find_bone("Hips")
		var echelle := sq.global_transform.basis.get_scale().y
		var gauche: Vector3 = (sq.global_transform.basis.inverse() * (corps.modele.global_transform.basis.x.normalized())).normalized()
		sq.set_bone_pose_position(hb, sq.get_bone_pose_position(hb) + (haut * (_bas + _monte) + gauche * _bascule) / maxf(echelle, 0.0001))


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
