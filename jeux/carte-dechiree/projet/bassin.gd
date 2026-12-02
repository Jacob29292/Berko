extends Node3D
# Bassin d'essai : la mer du kit et une bouée cube qui flotte. Il servira à essayer le voilier plus tard
# (même principe : plusieurs points posés sur la houle, la hauteur et l'inclinaison suivent avec un peu de retard).
#   godot --path . res://bassin.tscn                 (fenêtre ; ambiance : -- --ambiance=soir | nuit | tempete)
#   godot --path . res://bassin.tscn -- --navigx-capture=C:/chemin/bassin.png --navigx-apres=6
#   godot --path . res://bassin.tscn --write-movie C:/chemin/images/i.png --fixed-fps 24 -- --navire=asset --duree=25
#     (le navire jouable : il flotte, tangue, ses voiles se gonflent et faseyent ; caméra qui tourne autour)
# À chaque seconde, la console affiche « BASSIN » : l'écart entre la bouée et l'eau, et son inclinaison.

const COTE := 1.5          # la bouée de corps-mort : un cube de 1,5 m (à l'échelle du voilier agrandi)
const ENFONCEMENT := 0.65  # partie sous l'eau (m)

var mer: NavigxOcean
var bouee: Node3D
var voilier: Node3D
var VOILIER := "res://modeles/navire_blocage.glb"   # le navire à 2 ponts (blocage gris) ; --navire=asset : le navire jouable
var voiles: Array[MeshInstance3D] = []
var vergues: Array[Node3D] = []
var _base_vergues: Array[Transform3D] = []
var cam: Camera3D
var _orbite := false
var animer_voiles := true   # faux quand un autre script mène le navire (navire/navire_jouable.gd)
var _duree := 0.0
var _points: Array[Vector3] = []   # points de flottaison, dans le repère de la bouée
var _t := 0.0
var _mesures := 0
var _ecart_max := 0.0
var _incl_max := 0.0
var _temps := 0.0   # le TIME du shader de la mer avance au rythme des images (pas de l'horloge) : on le suit ainsi

# Les 6 vagues de Gerstner du shader de la mer (navigx_ocean.gdshader) : direction, fraction de longueur, part de raideur.
const VAGUES := [
	[Vector2(0.956, 0.292), 1.0, 0.45], [Vector2(-0.191, 0.982), 0.731, 0.3], [Vector2(-0.731, -0.682), 0.473, 0.22],
	[Vector2(0.857, -0.515), 0.317, 0.16], [Vector2(0.515, 0.857), 0.193, 0.1], [Vector2(-0.921, 0.391), 0.131, 0.07],
]


func _param(mat: ShaderMaterial, nom: String, defaut: float) -> float:
	var v = mat.get_shader_parameter(nom)   # nul tant que la mer n'a pas encore réglé ses vagues (première image)
	return float(v) if v != null else defaut


## Hauteur exacte de l'eau en (x, z), comme le shader la dessine : les vagues déplacent aussi l'eau à l'horizontale,
## on cherche donc le point de départ qui arrive en (x, z) (3 corrections suffisent).
func hauteur_eau(x: float, z: float) -> float:
	var mat := mer.material_override as ShaderMaterial
	var hv: float = _param(mat, "hauteur_vagues", 0.6)
	var lv: float = _param(mat, "longueur_vagues", 18.0)
	var t := _temps * _param(mat, "vitesse", 1.0)
	var r := clampf(hv / lv * 6.0, 0.0, 0.9)
	var cible := Vector2(x, z)
	var p := cible
	var dep := Vector3.ZERO
	for _i in 4:
		dep = Vector3.ZERO
		for v in VAGUES:
			var d: Vector2 = (v[0] as Vector2).normalized()
			var k := TAU / (lv * float(v[1]))
			var c := sqrt(9.8 / k)
			var f := k * (d.dot(p) - c * t)
			var a := r * float(v[2]) / k
			dep += Vector3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f))
		p += cible - (p + Vector2(dep.x, dep.z))
	return mer.niveau + dep.y


func _ready() -> void:
	var ambiance := "soir"   # comme l'éclairage du style du projet (style.json : « soir »)
	var houle := -1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ambiance="): ambiance = a.substr(11)
		elif a == "--navire=asset": VOILIER = "res://modeles/navire_asset.glb"; _orbite = true
		elif a == "--navire=peint": VOILIER = "res://modeles/navire_peint.glb"; _orbite = true
		elif a.begins_with("--duree="): _duree = float(a.substr(8))
		elif a.begins_with("--houle="): houle = float(a.substr(8))
		elif a == "--lumiere=jour": ambiance = "jour"
		elif a == "--lumiere=nuit": ambiance = "nuit"
	# Ciel, soleil bas et chaud (bible § 3, « jour »).
	var env := WorldEnvironment.new(); var e := Environment.new()
	var ciel := Sky.new(); var mat_ciel := ProceduralSkyMaterial.new()
	mat_ciel.sky_top_color = Color("8FC3E0"); mat_ciel.sky_horizon_color = Color("E6F0F2")
	mat_ciel.ground_horizon_color = Color("E6F0F2"); mat_ciel.ground_bottom_color = Color("1D4E63")
	ciel.sky_material = mat_ciel
	e.background_mode = Environment.BG_SKY; e.sky = ciel
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e; add_child(env)
	var soleil := DirectionalLight3D.new(); soleil.light_color = Color("FFF1D6")
	soleil.rotation_degrees = Vector3(-28, -35, 0); soleil.shadow_enabled = true
	if "--lumiere=jour" in OS.get_cmdline_user_args():   # lumière de jour neutre, pour juger les couleurs
		soleil.light_color = Color(1, 1, 1); soleil.rotation_degrees = Vector3(-55, -35, 0); soleil.light_energy = 1.2
		mat_ciel.sky_top_color = Color("6FA3D8"); mat_ciel.sky_horizon_color = Color("DCE8F0")
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	add_child(soleil)
	mer = NavigxOcean.creer(self, 0.0, ambiance)
	# Au large, l'eau autour d'un objet qui flotte n'est pas un « rivage » : avec l'épaisseur mesurée le long du regard,
	# toute la partie immergée de la bouée devenait de l'écume blanche. L'eau du large la mesure à la verticale.
	var mo := mer.material_override as ShaderMaterial
	mo.shader = load("res://eau_large.gdshader")
	mo.set_shader_parameter("transparence_rivage", 0.3)
	mo.set_shader_parameter("clair_rivage", 0.35)   # la coque immergée se lit sombre et teintée, pas turquoise vif
	mo.set_shader_parameter("eclat_fond", 0.9)
	mo.set_shader_parameter("teinte_fond", Color(0.3, 0.45, 0.5))
	if houle > 0.0:
		mo.set_shader_parameter("hauteur_vagues", houle)
	mo.set_shader_parameter("rides_loin", 1.0 if ambiance == "nuit" else 0.0)
	# La bouée : un cube ocre (couleur d'accent), arêtes biseautées par la lumière peinte plus tard dans Blender.
	bouee = Node3D.new(); bouee.name = "Bouee"; add_child(bouee)
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3.ONE * COTE; mi.mesh = b
	var m := StandardMaterial3D.new(); m.albedo_color = Color("E2A23B"); m.roughness = 0.75; mi.material_override = m
	mi.position.y = COTE * 0.5 - ENFONCEMENT   # le nœud Bouee est à la ligne de flottaison
	bouee.add_child(mi)
	var h := COTE * 0.5
	_points = [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]
	bouee.position = Vector3(0, hauteur_eau(0, 0), 0)
	# Repères d'échelle : deux perches de 4 m à 6 m de la bouée (comme les amers de la passe).
	# La passe de l'Écueil : 16 m de large (règle d'espace).
	for x in ([] if (_orbite or not VOILIER.ends_with("blocage.glb")) else [-8.0, 8.0]):
		var p := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.08; c.bottom_radius = 0.1; c.height = 7.0
		p.mesh = c; p.position = Vector3(x, 2.5, -6.0)
		var pm := StandardMaterial3D.new(); pm.albedo_color = Color("8A6A4A"); p.material_override = pm
		add_child(p)
	# Le navire à 2 ponts (blocage exporté de Blender) à sa vraie ligne de flottaison : origine à la flottaison, quille
	# 3 m dans l'eau, bastingage 3,95 m dehors. Il flotte comme la bouée, plus lourd.
	if ResourceLoader.exists(VOILIER):
		voilier = Node3D.new(); voilier.name = "Voilier"; add_child(voilier)
		var modele := (load(VOILIER) as PackedScene).instantiate()
		voilier.add_child(modele)
		voilier.position = Vector3(-22.0, hauteur_eau(-22.0, -4.0), -4.0)
		voilier.rotation.y = deg_to_rad(-25.0)
		# Navire jouable : ses voiles (formes « vent_fort », « faseye ») et ses vergues (pivots) bougent.
		for nom in ["misaine", "grand", "tapecul"]:
			var v := modele.find_child("voile_" + nom, true, false) as MeshInstance3D
			if v: voiles.append(v)
			var p := modele.find_child("pivot_vergue_" + nom, true, false) as Node3D
			if p: vergues.append(p); _base_vergues.append(p.transform)
		if VOILIER.ends_with("navire_asset.glb") or VOILIER.ends_with("navire_peint.glb"):
			preload("res://navire/cordages.gd").installer(modele)
		if VOILIER.ends_with("navire_peint.glb"):
			preload("res://navire/peinture.gd").appliquer(modele)
		if _orbite:
			voilier.position = Vector3(0.0, hauteur_eau(0.0, 0.0), 0.0)
			voilier.rotation.y = deg_to_rad(20.0)
			bouee.position = Vector3(18.0, hauteur_eau(18.0, -12.0), -12.0)
			print("NAVIRE JOUABLE : %d voiles, %d vergues" % [voiles.size(), vergues.size()])
	cam = Camera3D.new(); cam.position = Vector3(16.0, 7.0, 30.0); cam.fov = 60.0
	add_child(cam); cam.look_at(Vector3(-8.0, 4.0, 0))


## Fait flotter un objet sur 4 points (avant-gauche, avant-droit, arrière-droit, arrière-gauche ; demi-longueur
## lz, demi-largeur lx) : hauteur moyenne et plan des 4 points, avec un retard (k_haut, k_incl par seconde).
func flotter(n: Node3D, lx: float, lz: float, delta: float, k_haut: float, k_incl: float) -> void:
	var pts := [Vector3(-lx, 0, -lz), Vector3(lx, 0, -lz), Vector3(lx, 0, lz), Vector3(-lx, 0, lz)]
	var hs: Array[float] = []
	var b := Basis(Vector3.UP, n.rotation.y)
	for q in pts:
		var mo: Vector3 = b * q + Vector3(n.global_position.x, 0, n.global_position.z)
		hs.append(hauteur_eau(mo.x, mo.z))
	var moyenne := (hs[0] + hs[1] + hs[2] + hs[3]) / 4.0 - float(n.get_meta("enfoncement", 0.0))   # eau embarquée (navire/degats.gd)
	var tangage := atan2(((hs[0] + hs[1]) - (hs[2] + hs[3])) * 0.5, 2.0 * lz)
	var roulis := atan2(((hs[1] + hs[2]) - (hs[0] + hs[3])) * 0.5, 2.0 * lx) + deg_to_rad(float(n.get_meta("gite", 0.0)))
	n.position.y = lerpf(n.position.y, moyenne, 1.0 - exp(-delta * k_haut))
	n.rotation.x = lerp_angle(n.rotation.x, tangage, 1.0 - exp(-delta * k_incl))
	n.rotation.z = lerp_angle(n.rotation.z, -roulis, 1.0 - exp(-delta * k_incl))


var _jour_fait := false


## Lumière de jour neutre (--lumiere=jour), posée après le style du projet (qui impose le soir) : pour juger les couleurs.
func _lumiere_jour() -> void:
	_jour_fait = true
	for n in find_children("*", "DirectionalLight3D", true, false):
		var l := n as DirectionalLight3D
		l.light_color = Color(1, 1, 1); l.light_energy = 1.25; l.rotation_degrees = Vector3(-52, 145, 0)
	for n in find_children("*", "WorldEnvironment", true, false):
		var e := (n as WorldEnvironment).environment
		var ciel := Sky.new(); var m := ProceduralSkyMaterial.new()
		m.sky_top_color = Color("5E97D2"); m.sky_horizon_color = Color("D5E4EE")
		m.ground_horizon_color = Color("D5E4EE"); m.ground_bottom_color = Color("2A5468")
		ciel.sky_material = m
		e.background_mode = Environment.BG_SKY; e.sky = ciel
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 1.0
		e.fog_enabled = false; e.volumetric_fog_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		e.adjustment_enabled = false
	print("LUMIÈRE : jour neutre")


## Nuit claire (--lumiere=nuit) : lune bleutée, ciel bleu nuit (bible § 3), pour vérifier la mer la nuit.
func _lumiere_nuit() -> void:
	_jour_fait = true
	for n in find_children("*", "DirectionalLight3D", true, false):
		var l := n as DirectionalLight3D
		l.light_color = Color("AFC4E8"); l.light_energy = 0.45; l.rotation_degrees = Vector3(-35, 200, 0)
	for n in find_children("*", "WorldEnvironment", true, false):
		var e := (n as WorldEnvironment).environment
		var ciel := Sky.new(); var m := ProceduralSkyMaterial.new()
		m.sky_top_color = Color("0E1A33"); m.sky_horizon_color = Color("253A5E")
		m.ground_horizon_color = Color("253A5E"); m.ground_bottom_color = Color("0B1F2E")
		m.sun_angle_max = 8.0
		ciel.sky_material = m
		e.background_mode = Environment.BG_SKY; e.sky = ciel
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.6
		e.fog_enabled = false; e.adjustment_enabled = false
	print("LUMIÈRE : nuit")


func _process(delta: float) -> void:
	_temps += delta
	if not _jour_fait and _temps > 0.7 and "--lumiere=jour" in OS.get_cmdline_user_args():
		_lumiere_jour()
	if not _jour_fait and _temps > 0.7 and "--lumiere=nuit" in OS.get_cmdline_user_args():
		_lumiere_nuit()
	if voilier != null:
		flotter(voilier, 3.0, 11.0, delta, 2.5, 1.2)
	# Vent qui forcit et mollit : les voiles se gonflent, faseyent par risées, les vergues jouent un peu sur leurs écoutes.
	for i in (voiles.size() if animer_voiles else 0):
		var v := voiles[i]
		var ph := float(i) * 1.7
		var vent := 0.55 + 0.35 * sin(_temps * 0.45 + ph)
		v.set_blend_shape_value(v.find_blend_shape_by_name("vent_fort"), vent)
		v.set_blend_shape_value(v.find_blend_shape_by_name("faseye"), 0.25 * maxf(0.0, sin(_temps * 2.3 + ph)) * (1.0 - vent))
	for i in (vergues.size() if animer_voiles else 0):
		var a := deg_to_rad(-12.0 + 5.0 * sin(_temps * 0.45 + float(i) * 1.7))
		vergues[i].transform = _base_vergues[i] * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
	if _orbite:   # caméra qui fait le tour du navire (un demi-tour en 30 s), à hauteur de pont puis plus haut
		var ang := 0.6 + _temps * PI / 30.0
		var r := 34.0
		cam.position = voilier.global_position + Vector3(cos(ang) * r, 7.0 + 4.0 * sin(_temps * 0.25), sin(ang) * r)
		cam.look_at(voilier.global_position + Vector3(0, 6.0, 0))
	if _duree > 0.0 and _temps >= _duree:
		get_tree().quit()
	# Hauteur de l'eau sous chaque point de flottaison : la bouée prend la hauteur moyenne et le plan des 4 points.
	var hs: Array[float] = []
	for p in _points:
		var monde := bouee.global_transform.basis * p + Vector3(bouee.global_position.x, 0, bouee.global_position.z)
		hs.append(hauteur_eau(monde.x, monde.z))
	var moyenne := (hs[0] + hs[1] + hs[2] + hs[3]) / 4.0
	var tangage := atan2(((hs[0] + hs[1]) - (hs[2] + hs[3])) * 0.5, COTE)   # avant (-z) plus haut → nez qui monte
	var roulis := atan2(((hs[1] + hs[2]) - (hs[0] + hs[3])) * 0.5, COTE)
	# Un peu d'inertie : la bouée suit l'eau avec retard (sinon elle colle au shader et paraît sans poids).
	# (La poussée d'Archimède est forte : la hauteur suit vite, l'inclinaison plus lentement.)
	var k := 1.0 - exp(-delta * 5.0)
	bouee.position.y = lerpf(bouee.position.y, moyenne, 1.0 - exp(-delta * 12.0))
	bouee.rotation.x = lerp_angle(bouee.rotation.x, tangage, k)
	bouee.rotation.z = lerp_angle(bouee.rotation.z, -roulis, k)
	bouee.rotation.y += delta * 0.05   # dérive lente
	# Mesure : l'écart entre la ligne de flottaison et l'eau sous le centre ne doit jamais dépasser 0,25 m.
	_t += delta
	if _t > 1.0:   # on laisse la bouée se poser une seconde
		var ecart := absf(bouee.position.y - hauteur_eau(bouee.global_position.x, bouee.global_position.z))
		_ecart_max = maxf(_ecart_max, ecart)
		_incl_max = maxf(_incl_max, rad_to_deg(maxf(absf(bouee.rotation.x), absf(bouee.rotation.z))))
		if int(_t) > _mesures:
			_mesures = int(_t)
			print("BASSIN t=%d s  écart max %.3f m  inclinaison max %.1f°  %s" % [_mesures, _ecart_max, _incl_max,
				"OK" if _ecart_max < 0.25 else "TROP D'ÉCART"])
