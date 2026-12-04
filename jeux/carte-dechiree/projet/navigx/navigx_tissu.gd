# Kit Navigx — ce qui pend et bouge sur un personnage (barbe, pans de manteau, cape, queue de cheval, écharpe) : une
# partie du maillage est confiée à une petite chaîne d'os NOUVEAUX, animée par un ressort (SpringBoneSimulator3D de
# Godot 4.7) qui suit la course, les arrêts brusques et le vent, sans traverser les jambes (capsules de collision).
# Marche même quand tout est d'un seul morceau (modèles Meshy, etc.) : on choisit les sommets par leur place et leur
# couleur, on les re-pèse en douceur vers la chaîne (le haut reste collé au corps).
#   var sim := NavigxTissu.pan(squelette, maillage, "Barbe", "Head", func(p: Vector3, c: Color, os: String) -> float: ..., 3)
#   NavigxTissu.collisions(sim, squelette, [["LeftUpperLeg", 0.09], ["LeftLowerLeg", 0.07], ...])
#   NavigxTissu.vent(sim, Vector3(0.6, 0, 0.2))     # (à refaire quand le vent change)
# selection(p, couleur, os) -> poids 0..1 : p = le sommet au repos dans le repère du squelette, couleur = sa couleur dans
# la texture, os = l'os qui le porte le plus. 0 = il reste au corps, 1 = il suit entièrement la chaîne.
class_name NavigxTissu
extends RefCounted


## Crée la chaîne d'os (segments os) sous os_parent, le long des sommets choisis (du plus haut au plus bas dans la
## direction donnée), re-pèse ces sommets vers elle et ajoute le ressort. Renvoie le simulateur (null si rien de choisi).
## reglages : raideur (0,3-3), trainee (0-1), gravite (m/s²), rayon (m, pour les collisions), detacher (0-1 : la part
## restée au corps passe à os_parent : pour un pan qui ne doit plus suivre les jambes).
static func pan(sq: Skeleton3D, maillage: MeshInstance3D, nom: String, os_parent: String, selection: Callable, segments := 3, direction := Vector3.DOWN, reglages := {}) -> SpringBoneSimulator3D:
	var parent := sq.find_bone(os_parent)
	if parent < 0 or maillage == null or maillage.mesh == null or maillage.skin == null:
		return null
	var skin: Skin = maillage.skin.duplicate()
	# Le repère du maillage dans celui du squelette au repos (déduit d'un os déjà lié).
	var m_sq := Transform3D()
	for i in skin.get_bind_count():
		var b := skin.get_bind_bone(i)
		if b < 0 and skin.get_bind_name(i) != "":
			b = sq.find_bone(skin.get_bind_name(i))
		if b >= 0:
			m_sq = sq.get_bone_global_rest(b) * skin.get_bind_pose(i)
			break
	# 1) Les sommets choisis (poids) et leur couleur.
	var surfaces := []
	var choisis: Array = []   # [surface, indice, position (squelette), poids]
	for s in maillage.mesh.get_surface_count():
		var arr: Array = maillage.mesh.surface_get_arrays(s)
		surfaces.append(arr)
		var img: Image = null
		var teinte := Color.WHITE
		var mat := maillage.get_active_material(s) as BaseMaterial3D
		if mat != null and mat.albedo_texture != null:
			img = mat.albedo_texture.get_image()
			if img != null and img.is_compressed():
				img.decompress()
			teinte = mat.albedo_color
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		for i in pos.size():
			var p := m_sq * pos[i]
			var c := teinte
			if img != null and uv.size() == pos.size():
				c = img.get_pixel(clampi(int(uv[i].x * img.get_width()), 0, img.get_width() - 1), clampi(int(uv[i].y * img.get_height()), 0, img.get_height() - 1))
			# L'os qui porte le plus ce sommet (ex. ne jamais prendre une botte : LeftFoot).
			var os_v: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var po_v: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var nn := os_v.size() / pos.size()
			var jm := 0
			for j in nn:
				if po_v[i * nn + j] > po_v[i * nn + jm]: jm = j
			var lien := os_v[i * nn + jm]
			var nom_os: String = String(skin.get_bind_name(lien))
			if nom_os == "" and skin.get_bind_bone(lien) >= 0:
				nom_os = sq.get_bone_name(skin.get_bind_bone(lien))
			var w := clampf(float(selection.call(p, c, nom_os)), 0.0, 1.0)
			if w > 0.01:
				choisis.append([s, i, p, w])
	if choisis.size() < 8:
		return null
	# 2) La chaîne : du plus haut au plus bas des sommets choisis (dans « direction »), un os par tranche, au centre.
	var dir := direction.normalized()
	var mini := INF; var maxi := -INF
	for c in choisis:
		var t: float = (c[2] as Vector3).dot(dir)
		mini = minf(mini, t); maxi = maxf(maxi, t)
	var centres: Array[Vector3] = []
	for k in segments + 1:
		var t0 := lerpf(mini, maxi, float(k) / segments) - 0.5 * (maxi - mini) / segments
		var t1 := t0 + (maxi - mini) / segments
		var somme := Vector3.ZERO; var nb := 0
		for c in choisis:
			var t: float = (c[2] as Vector3).dot(dir)
			if t >= t0 and t <= t1:
				somme += c[2]; nb += 1
		centres.append(somme / nb if nb > 0 else (centres[k - 1] + dir * (maxi - mini) / segments if k > 0 else Vector3.ZERO))
	# 3) Les os, enfants de os_parent, et leurs liens dans la peau.
	var os: Array[int] = []
	var prec := parent
	for k in centres.size():
		var b := sq.get_bone_count()
		sq.add_bone("%s%d" % [nom, k])
		sq.set_bone_parent(b, prec)
		var rest := sq.get_bone_global_rest(prec).affine_inverse() * Transform3D(Basis(), centres[k])
		sq.set_bone_rest(b, rest)
		sq.set_bone_pose(b, rest)
		os.append(b)
		prec = b
	var liens: Array[int] = []
	for b in os:
		if skin.get_bind_count() > 0 and skin.get_bind_name(0) != "":
			skin.add_named_bind(sq.get_bone_name(b), sq.get_bone_global_rest(b).affine_inverse() * m_sq)
		else:
			skin.add_bind(b, sq.get_bone_global_rest(b).affine_inverse() * m_sq)
		liens.append(skin.get_bind_count() - 1)
	# 4) Re-pesée : la part « w » de chaque sommet va aux deux os de la chaîne qui l'encadrent.
	for c in choisis:
		var arr: Array = surfaces[c[0]]
		var i: int = c[1]
		var w: float = c[3]
		var os_v: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var po_v: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var n := os_v.size() / (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var t := clampf(((c[2] as Vector3).dot(dir) - mini) / maxf(maxi - mini, 0.001) * segments, 0.0, float(segments))
		var k0 := mini(int(t), segments - 1); var f := t - k0
		# Garder les plus forts poids d'origine (réduits), puis (si « detacher ») l'os parent, puis les 2 os de la chaîne.
		# detacher : la part qui reste au corps passe à l'os parent au lieu des jambes (un pan de manteau qui ne suit plus
		# la cuisse : sinon le maillage se déchire entre la jambe qui recule et le pan qui traîne).
		var det := clampf(w * 2.5, 0.0, 1.0) * float(reglages.get("detacher", 0.0))
		var lien_parent := -1
		if det > 0.0:
			for bi in skin.get_bind_count():
				if skin.get_bind_bone(bi) == parent or String(skin.get_bind_name(bi)) == os_parent:
					lien_parent = bi
					break
		var libres := n - 2 - (1 if lien_parent >= 0 else 0)
		var paires := []
		for j in n:
			paires.append([po_v[i * n + j], os_v[i * n + j]])
		paires.sort_custom(func(a, b): return a[0] > b[0])
		var garde := 0.0
		for j in libres:
			garde += paires[j][0]
		for j in n:
			if j < libres:
				po_v[i * n + j] = paires[j][0] / maxf(garde, 0.0001) * (1.0 - w) * (1.0 - det if lien_parent >= 0 else 1.0)
				os_v[i * n + j] = paires[j][1]
			elif j < n - 2:
				po_v[i * n + j] = (1.0 - w) * det; os_v[i * n + j] = lien_parent
			elif j == n - 2:
				po_v[i * n + j] = w * (1.0 - f); os_v[i * n + j] = liens[k0]
			else:
				po_v[i * n + j] = w * f; os_v[i * n + j] = liens[k0 + 1]
		arr[Mesh.ARRAY_BONES] = os_v
		arr[Mesh.ARRAY_WEIGHTS] = po_v
	var neuf := ArrayMesh.new()
	for s in surfaces.size():
		var arr: Array = surfaces[s]
		var drapeaux := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() == (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 8 else 0
		neuf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, drapeaux)
		neuf.surface_set_material(s, maillage.mesh.surface_get_material(s))
	var surcharges := []
	for s in maillage.get_surface_override_material_count():
		surcharges.append(maillage.get_surface_override_material(s))
	maillage.mesh = neuf
	maillage.skin = skin
	for s in surcharges.size():
		maillage.set_surface_override_material(s, surcharges[s])
	# 5) Le ressort.
	var sim := SpringBoneSimulator3D.new()
	sim.name = "Tissu" + nom
	sq.add_child(sim)
	sim.set_setting_count(1)
	sim.set_root_bone(0, os[0])
	sim.set_end_bone(0, os[os.size() - 1])
	sim.set_extend_end_bone(0, true)
	sim.set_end_bone_length(0, (centres[centres.size() - 1] - centres[centres.size() - 2]).length())
	sim.set_stiffness(0, float(reglages.get("raideur", 1.2)))
	sim.set_drag(0, float(reglages.get("trainee", 0.35)))
	sim.set_gravity(0, float(reglages.get("gravite", 2.0)))
	sim.set_radius(0, float(reglages.get("rayon", 0.04)))
	return sim


## Des capsules autour des os (jambes, bras) que la chaîne ne traverse jamais : [[nom_os, rayon], ...] ; chaque capsule
## va de l'os à son premier enfant.
static func collisions(sim: SpringBoneSimulator3D, sq: Skeleton3D, os_rayons: Array) -> void:
	if sim == null:
		return
	for o in os_rayons:
		var b := sq.find_bone(String(o[0]))
		if b < 0:
			continue
		var enfants := sq.get_bone_children(b)
		var longueur := 0.4
		if enfants.size() > 0:
			longueur = sq.get_bone_rest(enfants[0]).origin.length()   # (dans le repère du squelette)
		var cap := SpringBoneCollisionCapsule3D.new()
		cap.name = "Capsule" + String(o[0])
		sim.add_child(cap)
		cap.set_bone(b)
		cap.set_radius(float(o[1]))
		cap.set_height(longueur + float(o[1]) * 2.0)
		cap.set_position_offset(Vector3(0, longueur * 0.5, 0))
	sim.set_enable_all_child_collisions(0, true)


## Le vent (force extérieure, m/s²) sur la chaîne.
static func vent(sim: SpringBoneSimulator3D, force: Vector3) -> void:
	if sim != null:
		sim.set_external_force(force)


## Un pan rigide en morceau séparé (pan de manteau, rabat, sacoche, queue de cape) : une plaque souple d'aspect
## (légèrement bombée) pendue à une charnière, attachée à un os, et un ressort fait en code : elle part en arrière à la
## course, se balance à l'arrêt brusque, flotte un peu au vent. Elle ne passe JAMAIS devant sa charnière (vers les
## jambes) : l'angle reste entre 0 (pendue contre le corps) et angle_max (relevée en arrière).
##   var r := NavigxTissu.rabat(squelette, "Hips", point_sq, normale_sq, Vector2(0.2, 0.45), couleur)
## point_sq : la charnière dans le repère du squelette au repos ; normale_sq : vers l'extérieur du corps (le dos).
static func rabat(sq: Skeleton3D, os: String, point_sq: Vector3, normale_sq: Vector3, taille: Vector2, couleur: Color, angle_max := 1.1, angle_repos := 0.0) -> Node3D:
	var b := sq.find_bone(os)
	if b < 0:
		return null
	var attache := BoneAttachment3D.new(); attache.name = "Rabat_" + os; attache.bone_name = os
	sq.add_child(attache)
	var charniere := Rabat.new(); charniere.name = "Charniere"
	charniere.angle_max = angle_max
	charniere.angle_repos = angle_repos   # au repos, il suit l'évasement du manteau (sinon il rentre dedans)
	attache.add_child(charniere)
	# La charnière : X le long du bord haut, -Y vers le bas, +Z vers l'extérieur (le dos).
	var z := normale_sq.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x).normalized()
	var rest := sq.get_bone_global_rest(b)
	charniere.transform = rest.affine_inverse() * Transform3D(Basis(x, y, z), point_sq)
	# La plaque : une grille un peu bombée (le milieu plus loin du corps), les deux faces, le bas un peu plus sombre.
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 6; var ny := 8
	var pt := func(i: int, j: int) -> Vector3:
		var u := float(i) / nx - 0.5; var v := float(j) / ny
		return Vector3(u * taille.x * (1.0 + v * 0.25), -v * taille.y, (1.0 - 4.0 * u * u) * 0.025 + v * 0.02)
	for i in nx:
		for j in ny:
			var q := [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
			var n: Vector3 = ((q[1] - q[0]).cross(q[3] - q[0])).normalized()
			for k in [0, 1, 2, 0, 2, 3]:
				var v: Vector3 = q[k]
				st.set_normal(-n)
				st.set_color(couleur.darkened(0.25 * (-v.y / taille.y)))
				st.add_vertex(v)
	var mi := MeshInstance3D.new(); mi.name = "Pan"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.85
	mi.material_override = m
	charniere.add_child(mi)
	charniere.pan = mi
	return charniere


## Le ressort d'un pan : un pendule amorti sur l'axe de la charnière, poussé par l'accélération du corps et le vent.
class Rabat extends Node3D:
	var pan: Node3D
	var angle_max := 1.1
	var angle_repos := 0.0
	var raideur := 26.0
	var amorti := 5.5
	var vent := Vector3.ZERO
	var _a := 0.0
	var _v := 0.0
	var _p_prec := Vector3.INF
	var _vit_prec := Vector3.ZERO
	var _lat := 0.0

	func _physics_process(dt: float) -> void:
		if pan == null or dt <= 0.0:
			return
		var p := global_position
		if _p_prec == Vector3.INF:
			_p_prec = p
		var vit := (p - _p_prec) / dt
		var acc := (vit - _vit_prec) / dt
		_p_prec = p; _vit_prec = vit
		var dehors := global_transform.basis.z.normalized()   # vers l'extérieur (le dos)
		var cote := global_transform.basis.x.normalized()
		# Ce qui relève le pan : courir vers l'avant (l'air le pousse en arrière), freiner (il continue vers l'avant :
		# il retombe et rebondit contre le corps), le vent.
		var pousse := -vit.dot(dehors) * 0.9 - acc.dot(dehors) * 0.06 + vent.dot(dehors) * 0.5
		var cible := clampf(angle_repos + pousse * 0.12, angle_repos, angle_max)
		_v += (-(raideur) * (_a - cible) - amorti * _v) * dt
		_a += _v * dt
		if _a < angle_repos * 0.6:
			_a = angle_repos * 0.6; _v = absf(_v) * 0.3   # il ne passe jamais devant (vers les jambes) : petit rebond contre le corps
		elif _a > angle_max:
			_a = angle_max; _v = 0.0
		_lat = lerpf(_lat, clampf(-acc.dot(cote) * 0.01 + vent.dot(cote) * 0.05, -0.25, 0.25), 1.0 - exp(-4.0 * dt))
		pan.transform = Transform3D(Basis(Vector3.RIGHT, -_a) * Basis(Vector3.FORWARD, _lat), Vector3.ZERO)   # (-a : vers l’extérieur)
