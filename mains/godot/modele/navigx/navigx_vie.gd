# Kit Navigx — la petite vie qui rend une île habitée la nuit (venu de « L'île du phare ») :
#   var vie := NavigxVie.new(); vie.cible = joueur; vie.hauteur = hauteur; add_child(vie)
#   vie.lucioles(position_lanterne)                 # lucioles autour + papillons de nuit tout près de la flamme
#   vie.lucioles_aux_lanternes(self, [joueur])      # la même chose à chaque lanterne allumée du kit (KitObjets.lanterne)
#   vie.oiseaux([p1, p2, …])                        # oiseaux de mer endormis (tête sous l'aile) ; ils s'envolent si on approche
#   vie.petits_crabes(centre, rayon, nombre)        # minuscules crabes du sable : ils fuient vers l'eau et s'y enfouissent
#   vie.drapeau(position, hauteur_mat, couleur)     # fanion sur un mât, qui bat au vent (vent dans le shader)
#   vie.fumee(position)                             # fumée légère d'une cheminée (ex. méta « cheminee » d'un NavigxBatisseur)
# Coût : lucioles, tissu et fumée bougent dans leurs shaders (0 calcul par image) ; oiseaux et crabes ne sont calculés
# que si la cible est à moins de 45 m. Les objets fins (mât) s'arrêtent sur la caméra comme le reste du kit.
class_name NavigxVie
extends Node3D

var cible: Node3D
var hauteur: Callable
var vent := Vector3(1.0, 0.0, 0.35)
var _oiseaux: Array = []
var _crabes: Array = []
var _rng := RandomNumberGenerator.new()

const BLANC := Color(0.74, 0.75, 0.75)       # gris-blanc : un blanc pur brûle sous la lune
const GRIS_AILE := Color(0.36, 0.39, 0.44)   # le dos et les ailes, plus foncés
const BEC := Color(0.92, 0.66, 0.2)
const CRABE := Color(1.0, 0.52, 0.3)   # corail vif : on les voit bouger à 5 m


func _ready() -> void:
	_rng.seed = 4242


## Lucioles (points vert-jaune qui s'allument et s'éteignent, dans un rayon de 3 m) et papillons de nuit (vol nerveux
## autour de la flamme). ou : la position de la lanterne posée (sa base).
func lucioles(ou: Vector3, nombre := 14, papillons := 3, rayon := 3.0) -> void:
	var p := Node3D.new(); p.name = "Lucioles%d" % get_child_count()
	add_child(p)
	p.global_position = ou
	_essaim(p, nombre, 0, rayon, 1.4, 0.25, Color(0.78, 1.0, 0.4), 0.12)
	if papillons > 0:
		_essaim(p, papillons, 1, 0.55, 0.35, 0.5, Color(1.0, 0.82, 0.6), 0.09)


func _essaim(p: Node3D, nombre: int, papillon: int, rayon: float, haut: float, bas: float, c: Color, taille: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new(); q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = nombre
	for k in nombre:
		mm.set_instance_transform(k, Transform3D.IDENTITY)
	mm.custom_aabb = AABB(Vector3(-rayon - 1.0, -0.5, -rayon - 1.0), Vector3(2.0 * rayon + 2.0, bas + haut + 1.5, 2.0 * rayon + 2.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_lucioles.gdshader")
	m.set_shader_parameter("couleur", c)
	m.set_shader_parameter("rayon", rayon)
	m.set_shader_parameter("haut", haut)
	m.set_shader_parameter("bas", bas)
	m.set_shader_parameter("papillon", float(papillon))
	m.set_shader_parameter("taille", taille)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 45.0
	mi.set_meta("navigx_garder", true)
	mi.set_meta("navigx_vie", true)   # des bêtes qui volent : pas des touffes posées (tests de placement)
	p.add_child(mi)


## Des lucioles à chaque lanterne allumée du kit (nœud « Lanterne… » avec sa lumière) sous racine, sauf sous exclus.
func lucioles_aux_lanternes(racine: Node, exclus: Array = []) -> int:
	var nb := 0
	for l in racine.find_children("Lanterne*", "Node3D", true, false):
		var dehors := true
		for e in exclus:
			if e != null and (e == l or (e as Node).is_ancestor_of(l)):
				dehors = false
		if not dehors or l.find_children("*", "OmniLight3D", true, false).is_empty():
			continue
		lucioles((l as Node3D).global_position, 12 + nb % 4, 3)
		nb += 1
	return nb


## Oiseaux de mer endormis, posés aux positions données (tête sous l'aile, ils respirent). Si la cible approche à moins
## de 4,5 m, ils se réveillent et s'envolent vers le large ; ils reviennent se poser quand elle est loin (> 16 m).
func oiseaux(places: Array) -> void:
	for k in places.size():
		var o := _oiseau(k)
		o.add_to_group("navigx_oiseaux")
		add_child(o)
		var pl: Vector3 = places[k]
		o.global_position = pl
		o.rotation.y = _rng.randf_range(-PI, PI)
		o.scale = Vector3.ONE * 1.4
		_oiseaux.append({"n": o, "place": pl, "angle": o.rotation.y, "etat": 0, "t": _rng.randf() * 10.0, "v": Vector3.ZERO})


func _oiseau(graine: int) -> Node3D:
	var o := Node3D.new(); o.name = "OiseauDeMer%d" % graine
	# Le corps : un œuf à facettes (style low-poly peint), plus la queue.
	var corps := MeshInstance3D.new(); corps.name = "Corps"
	var sm := SphereMesh.new(); sm.radius = 0.1; sm.height = 0.2; sm.radial_segments = 9; sm.rings = 5
	corps.mesh = sm
	corps.material_override = KitBois.mat_peint(BLANC, 0.0, 0.0)
	corps.position = Vector3(0, 0.15, 0); corps.scale = Vector3(1.0, 0.85, 1.75)
	corps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.add_child(corps)
	var dos := MeshInstance3D.new(); dos.name = "Dos"   # le manteau gris foncé sur le dos
	var sd := SphereMesh.new(); sd.radius = 0.1; sd.height = 0.2; sd.radial_segments = 9; sd.rings = 5
	dos.mesh = sd; dos.material_override = KitBois.mat_peint(GRIS_AILE.lightened(0.12), 0.0, 0.0)
	dos.position = Vector3(0, 0.19, -0.03); dos.scale = Vector3(0.88, 0.42, 1.45)
	dos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.add_child(dos)
	var st := KitBois._lot()
	KitBois.boite(st, Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, 0.17, -0.2)), Vector3(0.09, 0.035, 0.14), GRIS_AILE.darkened(0.35), 0.015, 0.1)   # la queue
	KitBois._fermer(o, st, "Queue").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tete := Node3D.new(); tete.name = "Tete"; o.add_child(tete)
	var tm := MeshInstance3D.new(); tm.name = "Crane"
	var sm2 := SphereMesh.new(); sm2.radius = 0.06; sm2.height = 0.12; sm2.radial_segments = 8; sm2.rings = 4
	tm.mesh = sm2; tm.material_override = KitBois.mat_peint(BLANC, 0.0, 0.0)
	tm.scale = Vector3(0.95, 0.95, 1.1)
	tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tete.add_child(tm)
	var st2 := KitBois._lot()
	KitObjets.cylindre(st2, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, -0.01, 0.06)), 0.018, 0.006, 0.08, BEC, 6, 0.0)
	KitBois._fermer(tete, st2, "TeteMaillage").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st4 := KitBois._lot()
	KitBois.boite(st4, Transform3D(Basis(), Vector3(0.056, 0.02, 0.03)), Vector3(0.005, 0.018, 0.018), Color(0.05, 0.05, 0.05), 0.0, 0.0)
	KitBois.boite(st4, Transform3D(Basis(), Vector3(-0.056, 0.02, 0.03)), Vector3(0.005, 0.018, 0.018), Color(0.05, 0.05, 0.05), 0.0, 0.0)
	KitBois._fermer(tete, st4, "Yeux").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in [-1.0, 1.0]:
		var aile := Node3D.new(); aile.name = "Aile%s" % ("G" if s < 0.0 else "D"); o.add_child(aile)
		aile.position = Vector3(s * 0.09, 0.2, 0.0)
		var st3 := KitBois._lot()
		KitBois.boite(st3, Transform3D(Basis(), Vector3(s * 0.19, 0, -0.02)), Vector3(0.38, 0.022, 0.17), GRIS_AILE, 0.008, 0.0)
		KitBois.boite(st3, Transform3D(Basis(Vector3.UP, s * 0.25), Vector3(s * 0.36, 0, -0.04)), Vector3(0.1, 0.024, 0.11), Color(0.15, 0.15, 0.17), 0.008, 0.0)   # bouts noirs
		KitBois._fermer(aile, st3, "AileMaillage").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_poser_oiseau(o, true)
	return o


func _poser_oiseau(o: Node3D, dort: bool) -> void:
	var tete: Node3D = o.get_node("Tete")
	if dort:
		# La tête rentrée, tournée vers l'arrière, le bec sous l'aile ; les ailes pliées le long du corps.
		tete.position = Vector3(0.05, 0.22, -0.04); tete.rotation = Vector3(0.55, 2.75, 0.0)
	else:
		tete.position = Vector3(0, 0.235, 0.15); tete.rotation = Vector3.ZERO
	(tete.get_node("Yeux") as Node3D).visible = not dort
	for s in [-1.0, 1.0]:
		var aile: Node3D = o.get_node("Aile%s" % ("G" if s < 0.0 else "D"))
		# Pliée : l'aile tourne vers l'arrière et se couche le long du flanc (bouts noirs croisés sur la queue).
		aile.rotation = Vector3(0, s * 1.66, s * 0.1) if dort else Vector3.ZERO
		aile.scale = Vector3(0.55, 1, 0.5) if dort else Vector3.ONE
		aile.position = Vector3(s * 0.07, 0.225, 0.08) if dort else Vector3(s * 0.09, 0.2, 0.0)


## Minuscules crabes du sable autour de centre (rayon en m), là où le sol est entre 0,1 et 1,1 m au-dessus de l'eau.
func petits_crabes(centre: Vector3, rayon := 8.0, nombre := 6) -> void:
	for k in nombre:
		var c := _petit_crabe(k)
		add_child(c)
		var d := {"n": c, "centre": centre, "rayon": rayon, "etat": 0, "t": _rng.randf() * 3.0, "dir": Vector3.ZERO, "pas": 0.0}
		c.scale = Vector3.ONE * 1.45   # carapace ~13 cm, ~25 cm pattes comprises : on les voit à 5 m
		_crabes.append(d)
		_replacer_crabe(d, null)


func _petit_crabe(graine: int) -> Node3D:
	var c := Node3D.new(); c.name = "PetitCrabe%d" % graine
	var st := KitBois._lot()
	var teinte := CRABE.darkened(_rng.randf_range(0.0, 0.12))
	KitBois.boite(st, Transform3D(Basis(), Vector3(0, 0.035, 0)), Vector3(0.13, 0.04, 0.1), teinte, 0.018, 0.3)
	for s in [-1.0, 1.0]:
		KitBois.boite(st, Transform3D(Basis(Vector3.UP, s * 0.4), Vector3(s * 0.06, 0.04, 0.07)), Vector3(0.04, 0.025, 0.035), teinte.lightened(0.1), 0.008, 0.1)   # pinces
		for k in 3:
			KitBois.boite(st, Transform3D(Basis(Vector3.FORWARD, s * 0.6), Vector3(s * 0.085, 0.02, -0.025 + k * 0.03)), Vector3(0.06, 0.008, 0.008), teinte.darkened(0.2), 0.0, 0.0)
		KitBois.boite(st, Transform3D(Basis(), Vector3(s * 0.025, 0.07, 0.045)), Vector3(0.008, 0.02, 0.008), Color(0.08, 0.05, 0.04), 0.0, 0.0)   # yeux
	KitBois._fermer(c, st, "CorpsCrabe").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c


func _replacer_crabe(d: Dictionary, loin_de: Node3D) -> bool:
	var centre: Vector3 = d["centre"]
	for essai in 24:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * float(d["rayon"])
		var p := centre + Vector3(cos(a), 0, sin(a)) * r
		var h: float = hauteur.call(p.x, p.z)
		if h < 0.1 or h > 1.1:
			continue
		if loin_de != null and Vector2(p.x - loin_de.global_position.x, p.z - loin_de.global_position.z).length() < 12.0:
			continue
		var c: Node3D = d["n"]
		c.global_position = Vector3(p.x, h, p.z)
		c.rotation.y = _rng.randf() * TAU
		c.visible = true
		d["etat"] = 0
		return true
	(d["n"] as Node3D).visible = false
	return false


## Un fanion sur un mât de bois (le mât arrête la caméra, pas besoin d'y penser).
## Un fanion de marin inventé (pas le drapeau d'un pays) : en pointe, délavé, une étoile cousue près du mât.
func drapeau(ou: Vector3, hauteur_mat := 3.6, couleur := Color(0.7, 0.52, 0.26), longueur := 1.1, motif := Color(0.3, 0.38, 0.5)) -> Node3D:
	var n := Node3D.new(); n.name = "Drapeau"
	add_child(n)
	n.global_position = ou
	var st := KitBois._lot()
	KitObjets.cylindre(st, Transform3D(), 0.06, 0.045, hauteur_mat, Color(0.42, 0.32, 0.22), 8, 0.2)
	KitObjets.cylindre(st, Transform3D(Basis(), Vector3(0, hauteur_mat, 0)), 0.06, 0.02, 0.08, Color(0.3, 0.24, 0.18), 8, 0.0)
	KitBois._fermer(n, st, "Mat")
	KitBois._collision(n, Vector3(0.14, hauteur_mat, 0.14), Vector3(0, hauteur_mat / 2.0, 0))
	var tissu := MeshInstance3D.new(); tissu.name = "Tissu"
	var pm := PlaneMesh.new()
	pm.orientation = PlaneMesh.FACE_Z
	pm.size = Vector2(longueur, longueur * 0.55)
	pm.subdivide_width = 14; pm.subdivide_depth = 4
	tissu.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://navigx/navigx_tissu.gdshader")
	m.set_shader_parameter("couleur", couleur)
	m.set_shader_parameter("bande", motif)
	m.set_shader_parameter("longueur", longueur)
	tissu.material_override = m
	tissu.position = Vector3(longueur / 2.0 + 0.05, hauteur_mat - longueur * 0.3, 0)
	tissu.set_meta("navigx_garder", true)
	var support := Node3D.new(); n.add_child(support)
	support.rotation.y = atan2(-vent.z, vent.x)   # le fanion flotte dans le sens du vent
	support.add_child(tissu)
	return n


## Fumée légère qui monte d'une cheminée et part avec le vent (particules sur la carte graphique).
func fumee(ou: Vector3) -> GPUParticles3D:
	var f := GPUParticles3D.new(); f.name = "Fumee"
	add_child(f)
	f.global_position = ou
	f.amount = 22
	f.lifetime = 7.0
	f.preprocess = 7.0
	f.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(10, 10, 10))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 14.0
	pm.initial_velocity_min = 0.3; pm.initial_velocity_max = 0.45
	pm.gravity = vent.normalized() * 0.32 + Vector3(0, 0.04, 0)
	pm.damping_min = 0.02; pm.damping_max = 0.05
	pm.angle_min = -180.0; pm.angle_max = 180.0
	pm.angular_velocity_min = -12.0; pm.angular_velocity_max = 12.0
	pm.scale_min = 0.8; pm.scale_max = 1.2
	var courbe := Curve.new(); courbe.add_point(Vector2(0, 0.3)); courbe.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new(); ct.curve = courbe
	pm.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(0.3, 0.32, 0.38, 0.0)); g.set_color(1, Color(0.32, 0.35, 0.42, 0.0))
	g.add_point(0.1, Color(0.3, 0.32, 0.37, 0.18))
	g.add_point(0.55, Color(0.32, 0.35, 0.42, 0.09))
	var gt := GradientTexture1D.new(); gt.gradient = g
	pm.color_ramp = gt
	f.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(2.2, 2.2)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var rond := GradientTexture2D.new()
	rond.fill = GradientTexture2D.FILL_RADIAL
	rond.fill_from = Vector2(0.5, 0.5); rond.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0))
	rond.gradient = gr
	rond.width = 64; rond.height = 64
	mat.albedo_texture = rond
	q.material = mat
	f.draw_pass_1 = q
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.visibility_range_end = 90.0
	return f


func _process(delta: float) -> void:
	if cible == null or not is_instance_valid(cible):
		return
	var pc := cible.global_position
	for d in _oiseaux:
		_vivre_oiseau(d, pc, delta)
	for d in _crabes:
		_vivre_crabe(d, pc, delta)


func _vivre_oiseau(d: Dictionary, pc: Vector3, delta: float) -> void:
	var o: Node3D = d["n"]
	var place: Vector3 = d["place"]
	var loin := Vector2(pc.x - place.x, pc.z - place.z).length()
	d["t"] = float(d["t"]) + delta
	var t: float = d["t"]
	match int(d["etat"]):
		0:
			if loin > 45.0:
				return
			# Il dort : il respire, et de temps en temps se cale un peu.
			(o.get_node("Corps") as Node3D).scale = Vector3(1.0, 0.85 * (1.0 + 0.04 * sin(t * 2.2)), 1.75)
			if loin < 4.5:
				_poser_oiseau(o, false)
				var fuite := Vector3(place.x - pc.x, 0, place.z - pc.z).normalized()
				if fuite.length() < 0.1:
					fuite = Vector3(1, 0, 0)
				fuite = fuite.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
				d["v"] = fuite * 1.5 + Vector3.UP * 2.4
				d["etat"] = 1; d["t"] = 0.0
		1:
			# Il s'envole : battements rapides, il prend de la vitesse et monte vers le large.
			var v: Vector3 = d["v"]
			var plat := Vector3(v.x, 0, v.z)
			plat = plat.normalized() * minf(plat.length() + delta * 2.5, 6.0)
			v = Vector3(plat.x, maxf(v.y - delta * 0.6, 0.9), plat.z)
			d["v"] = v
			o.global_position += v * delta
			o.rotation.y = lerp_angle(o.rotation.y, atan2(v.x, v.z), 1.0 - exp(-6.0 * delta))
			o.rotation.x = -0.25
			var batt := sin(t * 16.0) * 0.95
			(o.get_node("AileG") as Node3D).rotation = Vector3(0, 0, -batt)
			(o.get_node("AileD") as Node3D).rotation = Vector3(0, 0, batt)
			if t > 7.0:
				o.visible = false
				d["etat"] = 2; d["t"] = 0.0
		2:
			# Parti : il revient se poser (endormi) quand la cible est loin et qu'il est resté parti assez longtemps.
			if t > 20.0 and loin > 16.0:
				o.global_position = place
				o.rotation = Vector3(0, float(d["angle"]), 0)
				_poser_oiseau(o, true)
				o.visible = true
				d["etat"] = 0; d["t"] = 0.0


func _vivre_crabe(d: Dictionary, pc: Vector3, delta: float) -> void:
	var c: Node3D = d["n"]
	d["t"] = float(d["t"]) + delta
	var etat := int(d["etat"])
	if etat == 2:
		if float(d["t"]) > 14.0:
			_replacer_crabe(d, cible)
			d["t"] = 0.0
		return
	var p := c.global_position
	var loin := Vector2(pc.x - p.x, pc.z - p.z).length()
	if loin > 45.0:
		return
	var vitesse := 0.0
	if etat == 0:
		# Il trottine un peu puis s'arrête ; si on approche (< 3,5 m), il file.
		if float(d["t"]) > float(d["pas"]):
			d["t"] = 0.0
			d["pas"] = _rng.randf_range(1.0, 3.5)
			var a := _rng.randf() * TAU
			d["dir"] = Vector3(cos(a), 0, sin(a)) if _rng.randf() < 0.8 else Vector3.ZERO
		vitesse = 0.5
		if loin < 3.5:
			d["etat"] = 1; d["t"] = 0.0
	if int(d["etat"]) == 1:
		# Il fuit en crabe (de côté) : loin de la cible, vers la pente qui descend à l'eau.
		var e := 0.4
		var pente := Vector3(float(hauteur.call(p.x - e, p.z)) - float(hauteur.call(p.x + e, p.z)), 0, float(hauteur.call(p.x, p.z - e)) - float(hauteur.call(p.x, p.z + e)))
		var fuite := Vector3(p.x - pc.x, 0, p.z - pc.z).normalized()
		d["dir"] = (fuite + pente.normalized() * 0.8).normalized()
		vitesse = 2.4
		if loin > 7.0 and float(d["t"]) > 2.5:
			d["etat"] = 0; d["t"] = 0.0
	var dir: Vector3 = d["dir"]
	if dir.length() > 0.1 and vitesse > 0.0:
		var q := p + dir * vitesse * delta
		var h: float = hauteur.call(q.x, q.z)
		if h > 1.4 and int(d["etat"]) == 0:
			d["dir"] = -dir   # pas dans l'herbe : il reste sur le sable
			return
		c.global_position = Vector3(q.x, h + 0.005 + absf(sin(float(d["t"]) * 30.0)) * 0.006, q.z)
		c.rotation.y = lerp_angle(c.rotation.y, atan2(dir.x, dir.z) + PI / 2.0, 1.0 - exp(-10.0 * delta))
		if h < -0.06:
			# Dans l'eau : il s'enfouit (disparaît) ; il reviendra ailleurs sur la plage, loin de la cible.
			c.visible = false
			d["etat"] = 2; d["t"] = 0.0
