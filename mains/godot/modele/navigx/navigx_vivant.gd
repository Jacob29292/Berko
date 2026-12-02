# Kit Navigx — un personnage humanoïde « vivant » (os Chest, Shoulders, Neck, Head, Spine du squelette commun) :
# au repos il respire, son regard balaie les alentours, son poids change ; blessé, il souffle court, le dos voûté.
# Tout s'efface quand il court. À ajouter APRÈS l'animation et l'IK dans le squelette :
#   var v := NavigxVivant.new(); v.modele = modele; squelette.add_child(v)
#   chaque image : v.vitesse = vitesse au sol (m/s) ; v.blessure = 0 (en forme) à 1 (à bout)
#   v.regarder(Vector2(lacet, tangage), duree)    # ex. baisser les yeux vers sa ceinture : Vector2(0.55, 0.5), 1.6 s
#   v.paupieres(squelette, maillage, [oeil_g, oeil_d], rayon)   # yeux peints dans la texture : des paupières qui clignent
#   v.regard_groupes = ["crabes", "navigx_regard"]  # au calme, la tête suit l'objet proche (< regard_portee m, devant)
class_name NavigxVivant
extends SkeletonModifier3D

var modele: Node3D        # le nœud du modèle (son axe X = sa droite)
var vitesse := 0.0
var blessure := 0.0
var _regard_t := 0.0
var _regard_force := Vector2.ZERO
var regard_groupes: Array[String] = ["navigx_regard"]
var regard_portee := 7.0
var _paupieres: Array[Node3D] = []
var _cligne_dans := 2.0
var _cligne_t := -1.0
var _double := false


## Des paupières pour des yeux PEINTS dans la texture (modèles Meshy, etc.) : deux petites coques à la couleur de la peau
## juste au-dessus de chaque œil, attachées à l'os Head, qui descendent couvrir l'œil le temps d'un clignement (0,12 s,
## toutes les 3 à 6 s, parfois double). yeux : la place de chaque œil dans le repère de l'os Head AU REPOS (mesurée une
## fois : voir outils/yeux_gardien.gd de L'île du phare) ; rayon : la demi-largeur de l'œil (m, dans ce repère).
## La couleur de la peau est lue dans la texture du maillage, juste au-dessus de chaque œil.
func paupieres(sq: Skeleton3D, maillage: MeshInstance3D, yeux: Array, rayon := 0.022) -> void:
	var tete := sq.find_bone("Head")
	if tete < 0:
		return
	var rest := sq.get_bone_global_rest(tete)
	var attache := BoneAttachment3D.new(); attache.name = "Paupieres"; attache.bone_name = "Head"
	sq.add_child(attache)
	for oeil in yeux:
		var o: Vector3 = oeil
		var peau := _couleur_peau(sq, maillage, rest * (o + Vector3(0, rayon * 1.6, 0)))
		if maillage != null and maillage.get_surface_override_material_count() > 0 and maillage.get_surface_override_material(0) is BaseMaterial3D:
			peau *= (maillage.get_surface_override_material(0) as BaseMaterial3D).albedo_color   # la teinte que le jeu a donnée au modèle
		peau = Color(clampf(peau.r, 0, 1), clampf(peau.g, 0, 1), clampf(peau.b, 0, 1)).darkened(0.22)   # (mesuré : plus clair que la peau autour sinon)
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Une demi-coque (le haut d'un ellipsoïde aplati), un peu plus large que l'œil.
		var anneaux := 5; var seg := 12
		for i in anneaux:
			for j in seg:
				var pts := []
				for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var th: float = 0.15 + 2.55 * float(c[0]) / anneaux   # du haut (0,99) au bas (-0,9) de l'œil
					var ph: float = PI * float(c[1]) / seg            # devant seulement (demi-tour)
					pts.append(Vector3(cos(ph) * sin(th) * 1.15, cos(th), sin(ph) * sin(th) * 0.7))
				for k in [0, 1, 2, 0, 2, 3]:
					var v: Vector3 = pts[k]
					st.set_normal(Vector3(v.x, v.y, v.z * 1.6).normalized())
					# Le bord bas de la paupière fermée : la ligne des cils, plus sombre.
					st.set_color(peau.darkened(0.45 * smoothstep(-0.45, -0.85, v.y)))
					st.add_vertex(v)
		var mi := MeshInstance3D.new(); mi.name = "Paupiere"
		mi.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.8
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pivot := Node3D.new(); pivot.name = "Oeil"
		attache.add_child(pivot)
		pivot.transform = Transform3D(Basis.from_scale(Vector3.ONE * rayon), o + Vector3(0, 0, rayon * 0.15))
		pivot.add_child(mi)
		pivot.set_meta("ouvert", true)
		_paupieres.append(pivot)
	_fermer(0.0)


static func _couleur_peau(sq: Skeleton3D, maillage: MeshInstance3D, p_sq: Vector3) -> Color:
	var defaut := Color(0.72, 0.48, 0.36)
	if maillage == null or maillage.mesh == null:
		return defaut
	var vers_sq := sq.global_transform.affine_inverse() * maillage.global_transform
	var meilleur := INF; var couleur := defaut
	for s in maillage.mesh.get_surface_count():
		var mat := maillage.get_active_material(s) as BaseMaterial3D
		if mat == null or mat.albedo_texture == null:
			continue
		var img := mat.albedo_texture.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		var arr := maillage.mesh.surface_get_arrays(s)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		for i in pos.size():
			var d := (vers_sq * pos[i]).distance_squared_to(p_sq)
			if d < meilleur:
				meilleur = d
				couleur = img.get_pixel(clampi(int(uv[i].x * img.get_width()), 0, img.get_width() - 1), clampi(int(uv[i].y * img.get_height()), 0, img.get_height() - 1)) * mat.albedo_color
	return Color(couleur.r, couleur.g, couleur.b, 1.0)


## 0 = paupière ouverte (repliée sous le sourcil), 1 = œil fermé.
func _fermer(f: float) -> void:
	for p in _paupieres:
		var mi := p.get_child(0) as Node3D
		mi.scale = Vector3(1.0, maxf(f, 0.04), 1.0)
		mi.position = Vector3(0, (1.0 - f) * 0.95, 0)
		mi.visible = f > 0.02   # cachées les yeux ouverts (rien à dessiner)


func _cligner(delta: float) -> void:
	if _paupieres.is_empty():
		return
	if _cligne_t >= 0.0:
		_cligne_t += delta
		var d := 0.12 if _bl < 0.5 else 0.2   # blessé : des clignements plus lents
		var f := 1.0 - absf(_cligne_t / d * 2.0 - 1.0)
		_fermer(clampf(f * 1.4, 0.0, 1.0))
		if _cligne_t >= d:
			_cligne_t = -1.0
			_fermer(0.0)
			if _double:
				_double = false; _cligne_dans = 0.12
	else:
		_cligne_dans -= delta
		if _cligne_dans <= 0.0:
			_cligne_t = 0.0
			_cligne_dans = randf_range(3.0, 6.0)
			_double = randf() < 0.15


## Le point à regarder : l'objet le plus proche des groupes regard_groupes, devant lui, à moins de regard_portee m.
func _cible_regard(m: Node3D) -> Variant:
	var meilleur := regard_portee; var cible = null
	var tete := m.global_position + Vector3.UP * 1.5
	for g in regard_groupes:
		for n in m.get_tree().get_nodes_in_group(g):
			if not (n is Node3D) or not (n as Node3D).is_visible_in_tree():
				continue
			var p := (n as Node3D).global_position
			var d := p.distance_to(tete)
			var loc := m.global_transform.affine_inverse() * p
			if d < meilleur and loc.z > 0.2 * loc.length():
				meilleur = d; cible = p
	return cible


func regarder(direction: Vector2, duree: float) -> void:
	_regard_force = direction
	_regard_t = duree

# Le gardien ne reste jamais figé : quand il marche peu ou s'arrête, il respire (poitrine et épaules qui se
# soulèvent), son regard balaie les alentours par petits coups (tête puis cou, avec des pauses), et de temps en
# temps il redresse le dos ou penche la tête. Tout s'efface en douceur dès qu'il court.
var _t := 0.0
var _regard := Vector2.ZERO       # lacet, tangage voulus (rad)
var _regard_lisse := Vector2.ZERO
var _prochain := 1.5
var _calme := 1.0
var _bl := 0.0
var _phase := 0.0

func _tourner(sq: Skeleton3D, nom: String, axe: Vector3, angle: float) -> void:
	var b := sq.find_bone(nom)
	if b < 0 or absf(angle) < 0.0001:
		return
	var g := sq.get_bone_global_pose(b)
	var parent := sq.get_bone_parent(b)
	var pg := sq.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
	var axe_local: Vector3 = (sq.global_transform.basis.inverse() * axe).normalized()
	sq.set_bone_pose_rotation(b, (pg.basis.inverse() * (Basis(axe_local, angle) * g.basis)).get_rotation_quaternion())

func _process_modification_with_delta(delta: float) -> void:
	var sq := get_skeleton()
	if sq == null or modele == null or delta <= 0.0:
		return
	_t += delta
	_cligner(delta)   # même en courant
	var v: float = vitesse
	_calme = lerpf(_calme, 1.0 - clampf((v - 0.3) / 2.0, 0.0, 1.0), 1.0 - exp(-3.0 * delta))
	# La santé se lit sur le personnage (interface dans le monde) : blessé, il souffle fort et vite, le dos voûté,
	# la tête basse, même en marchant. Il se redresse quand il guérit.
	_bl = lerpf(_bl, blessure, 1.0 - exp(-2.0 * delta))
	_regard_t = maxf(0.0, _regard_t - delta)
	if _calme < 0.02 and _bl < 0.02 and _regard_t <= 0.0:
		return
	var m: Node3D = modele
	var haut := Vector3.UP
	var droite := m.global_transform.basis.x.normalized()
	var fort := maxf(_calme, _bl * 0.8)
	# Respiration : 4,5 s par souffle (1,6 s quand il est à bout), la poitrine se soulève, les épaules suivent.
	_phase += delta * TAU / lerpf(4.5, 1.6, _bl)
	var souffle := sin(_phase)
	var ampl := 1.0 + 2.2 * _bl
	_tourner(sq, "Chest", droite, -0.025 * ampl * souffle * fort)
	_tourner(sq, "LeftShoulder", m.global_transform.basis.z, 0.03 * ampl * souffle * fort)
	_tourner(sq, "RightShoulder", m.global_transform.basis.z, -0.03 * ampl * souffle * fort)
	if _bl > 0.01:
		_tourner(sq, "Spine", droite, 0.2 * _bl)
		_tourner(sq, "Chest", droite, 0.1 * _bl)
		_tourner(sq, "Head", droite, 0.1 * _bl)
	# Regard : un nouveau point toutes les 1,5 à 4 s, la tête y va vite puis se pose (saccade + pause).
	_prochain -= delta
	if _prochain <= 0.0:
		_prochain = randf_range(1.5, 4.0)
		_regard = Vector2(randf_range(-0.6, 0.6), randf_range(-0.12, 0.18))
		if randf() < 0.25:
			_regard = Vector2.ZERO          # revient regarder devant lui
		# Un objet proche (un crabe, une lanterne, un coffre) attire le regard : la tête le suit.
		var c = _cible_regard(m)
		if c != null:
			var loc: Vector3 = (m.global_transform.affine_inverse() * (c as Vector3)) / m.scale
			var yeux := 1.55
			_regard = Vector2(clampf(atan2(loc.x, loc.z), -0.7, 0.7), clampf(-atan2(loc.y - yeux, Vector2(loc.x, loc.z).length()), -0.3, 0.45))
			_prochain = 0.4
	if _regard_t > 0.0:
		_regard = _regard_force       # il baisse les yeux vers les éclats de sa ceinture (côté gauche)
		_prochain = 0.6
		_calme = maxf(_calme, 0.9)
	_regard_lisse = _regard_lisse.lerp(_regard, 1.0 - exp(-6.0 * delta))
	_tourner(sq, "Neck", haut, _regard_lisse.x * 0.4 * _calme)
	_tourner(sq, "Head", haut, _regard_lisse.x * 0.6 * _calme)
	_tourner(sq, "Head", droite, _regard_lisse.y * _calme)
	# Le poids passe d'une jambe à l'autre très lentement (le bassin se balance de quelques degrés).
	_tourner(sq, "Spine", m.global_transform.basis.z, 0.025 * sin(_t * TAU / 9.0) * _calme)
