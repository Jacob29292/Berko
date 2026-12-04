extends Node3D
# Maquette grise de « L'île du phare » (nuit, 3e personne), à repeindre par l'IA d'images pour l'image cible.
var rng := RandomNumberGenerator.new()

func mat(c: Color, emis := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9
	if emis != Color.BLACK: m.emission_enabled = true; m.emission = emis; m.emission_energy_multiplier = 3.0
	return m

func forme(mesh: Mesh, pos: Vector3, c: Color, rot := Vector3.ZERO, emis := Color.BLACK) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.position = pos; mi.rotation = rot; mi.material_override = mat(c, emis); add_child(mi); return mi

func rocher(pos: Vector3, s: float) -> void:
	var sp := SphereMesh.new(); sp.radius = s; sp.height = s * 1.3; sp.radial_segments = 7; sp.rings = 4
	forme(sp, pos, Color(0.5, 0.5, 0.52), Vector3(rng.randf(), rng.randf() * 6, rng.randf()))

func palmier(pos: Vector3) -> void:
	var h := rng.randf_range(3.5, 5.0); var pen := rng.randf_range(-0.35, 0.35)
	var c := CylinderMesh.new(); c.top_radius = 0.12; c.bottom_radius = 0.2; c.height = h
	forme(c, pos + Vector3(pen * h / 2, h / 2, 0), Color(0.55, 0.53, 0.5), Vector3(0, 0, -pen))
	for k in 6:
		var b := BoxMesh.new(); b.size = Vector3(2.2, 0.05, 0.5)
		var a := k * TAU / 6
		forme(b, pos + Vector3(pen * h + cos(a) * 1.0, h - 0.2, sin(a) * 1.0), Color(0.46, 0.5, 0.46), Vector3(0, -a, -0.35))

func crabe(pos: Vector3, rot: float, s := 1.0) -> void:
	var n := Node3D.new(); n.position = pos; n.rotation.y = rot; n.scale = Vector3.ONE * s; add_child(n)
	var corps := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.7; sp.height = 0.6; corps.mesh = sp; corps.position.y = 0.6; corps.material_override = mat(Color(0.75, 0.72, 0.7)); n.add_child(corps)
	for cote in [-1, 1]:
		var p := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.45, 0.35, 0.6); p.mesh = bm; p.position = Vector3(cote * 0.75, 0.75, 0.6); p.material_override = mat(Color(0.75, 0.72, 0.7)); n.add_child(p)
		for j in 3:
			var l := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.05; cy.bottom_radius = 0.05; cy.height = 0.8; l.mesh = cy
			l.position = Vector3(cote * 0.75, 0.35, -0.3 + j * 0.3); l.rotation.z = cote * 0.9; l.material_override = mat(Color(0.7, 0.68, 0.66)); n.add_child(l)

func gardien(pos: Vector3, rot: float) -> void:
	var n := Node3D.new(); n.position = pos; n.rotation.y = rot; add_child(n)
	var corps := MeshInstance3D.new(); var cap := CapsuleMesh.new(); cap.radius = 0.3; cap.height = 1.3; corps.mesh = cap; corps.position.y = 0.75; corps.material_override = mat(Color(0.9, 0.9, 0.9)); n.add_child(corps)
	var tete := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.2; sp.height = 0.4; tete.mesh = sp; tete.position.y = 1.55; tete.material_override = mat(Color(0.9, 0.9, 0.9)); n.add_child(tete)
	# lanterne dans la main gauche (allumée), sabre dans la main droite
	var lan := MeshInstance3D.new(); var lb := BoxMesh.new(); lb.size = Vector3(0.18, 0.25, 0.18); lan.mesh = lb; lan.position = Vector3(-0.45, 0.8, 0.1); lan.material_override = mat(Color(1, 0.8, 0.4), Color(1, 0.7, 0.3)); n.add_child(lan)
	var lum := OmniLight3D.new(); lum.light_color = Color(1, 0.7, 0.35); lum.light_energy = 2.5; lum.omni_range = 7; lum.position = lan.position; n.add_child(lum)
	var sab := MeshInstance3D.new(); var sb := BoxMesh.new(); sb.size = Vector3(0.05, 0.9, 0.08); sab.mesh = sb; sab.position = Vector3(0.45, 0.9, 0.25); sab.rotation.x = -0.6; sab.material_override = mat(Color(0.8, 0.8, 0.82)); n.add_child(sab)

func _ready() -> void:
	rng.seed = 11
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_SKY; var sky := Sky.new(); var ps := ProceduralSkyMaterial.new()
	ps.sky_top_color = Color(0.08, 0.1, 0.2); ps.sky_horizon_color = Color(0.25, 0.3, 0.45); ps.ground_horizon_color = Color(0.2, 0.25, 0.35); ps.ground_bottom_color = Color(0.05, 0.06, 0.1)
	sky.sky_material = ps; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.6; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_exposure = 1.1
	e.fog_enabled = true; e.fog_density = 0.006; e.fog_light_color = Color(0.3, 0.35, 0.5)
	env.environment = e; add_child(env)
	var lune := DirectionalLight3D.new(); lune.rotation_degrees = Vector3(-30, 150, 0); lune.light_color = Color(0.7, 0.8, 1.0); lune.light_energy = 0.7; lune.shadow_enabled = true; add_child(lune)
	var disque := SphereMesh.new(); disque.radius = 6; disque.height = 12
	forme(disque, Vector3(-60, 45, -160), Color(1, 1, 1), Vector3.ZERO, Color(0.9, 0.95, 1.0))
	# océan
	var mer := PlaneMesh.new(); mer.size = Vector2(800, 800)
	forme(mer, Vector3(0, -0.4, 0), Color(0.35, 0.4, 0.45))
	# l'île : un dôme aplati, une plage, une colline au phare
	var ile := SphereMesh.new(); ile.radius = 28; ile.height = 6; forme(ile, Vector3(0, -1.6, -18), Color(0.7, 0.68, 0.62))
	var colline := SphereMesh.new(); colline.radius = 12; colline.height = 10; forme(colline, Vector3(4, -0.5, -30), Color(0.55, 0.56, 0.53))
	# le phare (éteint, une lueur faible en haut) et une petite maison
	var tour := CylinderMesh.new(); tour.top_radius = 1.4; tour.bottom_radius = 2.0; tour.height = 14
	forme(tour, Vector3(4, 11, -30), Color(0.85, 0.85, 0.85))
	var lanterne := CylinderMesh.new(); lanterne.top_radius = 1.3; lanterne.bottom_radius = 1.3; lanterne.height = 1.8
	forme(lanterne, Vector3(4, 18.9, -30), Color(0.4, 0.42, 0.45))
	var toit := CylinderMesh.new(); toit.top_radius = 0.1; toit.bottom_radius = 1.7; toit.height = 1.5
	forme(toit, Vector3(4, 20.5, -30), Color(0.5, 0.5, 0.52))
	var cabane := BoxMesh.new(); cabane.size = Vector3(4, 3, 4); forme(cabane, Vector3(-2, 5.6, -28), Color(0.6, 0.6, 0.6), Vector3(0, 0.3, 0))
	# chemin de planches vers le phare
	for i in 8:
		var pl := BoxMesh.new(); pl.size = Vector3(1.6, 0.08, 0.5); forme(pl, Vector3(0.6 + i * 0.25, 1.4 + i * 0.35, -6 - i * 1.6), Color(0.62, 0.6, 0.56), Vector3(0, 0.15, 0))
	for i in 40:
		var a := rng.randf() * TAU; var r := rng.randf_range(18, 30)
		rocher(Vector3(cos(a) * r, rng.randf_range(-0.6, 0.6), -18 + sin(a) * r), rng.randf_range(0.6, 2.2))
	for i in 9:
		palmier(Vector3(rng.randf_range(-18, -6), 1.6, rng.randf_range(-26, -4)))
	for i in 4:
		palmier(Vector3(rng.randf_range(10, 18), 1.4, rng.randf_range(-14, -2)))
	# coffre/pièce cachée (lueur)
	var coffre := BoxMesh.new(); coffre.size = Vector3(0.9, 0.6, 0.6); forme(coffre, Vector3(-7, 2.0, -11), Color(0.7, 0.66, 0.6), Vector3(0, 0.5, 0), Color(0.3, 0.6, 1.0))
	crabe(Vector3(2.5, 1.5, -6), PI + 0.4, 1.3)
	crabe(Vector3(-3.5, 1.7, -9), PI - 0.6, 1.0)
	gardien(Vector3(0, 1.45, 0), PI)
	var cams := [
		[Vector3(0.9, 3.2, 4.8), Vector3(0.8, 3.0, -20)],
		[Vector3(6, 2.6, 5.5), Vector3(-1, 4.0, -18)],
		[Vector3(-14, 9, 18), Vector3(2, 6, -20)],
	]
	var cam := Camera3D.new(); cam.fov = 62; add_child(cam); cam.current = true
	for i in cams.size():
		cam.position = cams[i][0]; cam.look_at(cams[i][1])
		for f in 8: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://maquette-%d.png" % (i + 1))
	get_tree().quit()
