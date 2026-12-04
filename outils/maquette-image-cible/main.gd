extends Node3D
# Maquette grise générique d'une scène de jeu 3D (3e personne), pour guider l'IA d'images.
var rng := RandomNumberGenerator.new()

func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9; return m

func boite(pos: Vector3, taille: Vector3, c: Color, rot := 0.0) -> void:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = taille; mi.mesh = b
	mi.material_override = mat(c); mi.position = pos + Vector3.UP * taille.y / 2; mi.rotation.y = rot; add_child(mi)

func maison(pos: Vector3, rot: float) -> void:
	var w := rng.randf_range(4, 6); var d := rng.randf_range(4, 6); var h := rng.randf_range(3, 5)
	var n := Node3D.new(); n.position = pos; n.rotation.y = rot; add_child(n)
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(w, h, d); mi.mesh = b; mi.position.y = h/2; mi.material_override = mat(Color(0.62,0.61,0.6)); n.add_child(mi)
	var t := MeshInstance3D.new(); var p := PrismMesh.new(); p.size = Vector3(w+0.6, 2.2, d+0.6); t.mesh = p; t.position.y = h + 1.1; t.material_override = mat(Color(0.55,0.55,0.57)); n.add_child(t)
	var porte := MeshInstance3D.new(); var pb := BoxMesh.new(); pb.size = Vector3(1, 2, 0.1); porte.mesh = pb; porte.position = Vector3(0, 1, d/2 + 0.05); porte.material_override = mat(Color(0.4,0.4,0.42)); n.add_child(porte)
	for fx in [-w/3, w/3]:
		var f := MeshInstance3D.new(); var fb := BoxMesh.new(); fb.size = Vector3(0.9, 0.9, 0.1); f.mesh = fb; f.position = Vector3(fx, h*0.6, d/2 + 0.05); f.material_override = mat(Color(0.3,0.32,0.36)); n.add_child(f)

func arbre(pos: Vector3) -> void:
	var s := rng.randf_range(0.8, 1.4)
	var tr := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.15*s; c.bottom_radius = 0.22*s; c.height = 2.2*s; tr.mesh = c; tr.position = pos + Vector3.UP*1.1*s; tr.material_override = mat(Color(0.5,0.48,0.46)); add_child(tr)
	var f := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 1.4*s; sp.height = 2.6*s; f.mesh = sp; f.position = pos + Vector3.UP*3.2*s; f.material_override = mat(Color(0.45,0.48,0.45)); add_child(f)

func perso(pos: Vector3, rot: float, h := 1.75) -> void:
	var n := Node3D.new(); n.position = pos; n.rotation.y = rot; add_child(n)
	var corps := MeshInstance3D.new(); var cap := CapsuleMesh.new(); cap.radius = 0.3*h/1.75; cap.height = 1.3*h/1.75; corps.mesh = cap; corps.position.y = 0.75*h/1.75; corps.material_override = mat(Color(0.9,0.9,0.9)); n.add_child(corps)
	var tete := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.2*h/1.75; sp.height = 0.4*h/1.75; tete.mesh = sp; tete.position.y = 1.55*h/1.75; tete.material_override = mat(Color(0.9,0.9,0.9)); n.add_child(tete)

func _ready() -> void:
	rng.seed = 7
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_SKY; var sky := Sky.new(); var ps := ProceduralSkyMaterial.new(); sky.sky_material = ps; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.ambient_light_energy = 0.45; e.tonemap_exposure = 0.8
	e.ssao_enabled = true; e.fog_enabled = true; e.fog_density = 0.008; e.fog_light_color = Color(0.75,0.8,0.85)
	env.environment = e; add_child(env)
	var sol := DirectionalLight3D.new(); sol.rotation_degrees = Vector3(-40, -35, 0); sol.shadow_enabled = true; sol.light_energy = 0.9; add_child(sol)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); g.mesh = pm; g.material_override = mat(Color(0.42,0.44,0.42)); add_child(g)
	# chemin
	boite(Vector3(0, 0, -20), Vector3(5, 0.03, 60), Color(0.55,0.54,0.52))
	boite(Vector3(0, 0, -30), Vector3(40, 0.03, 5), Color(0.55,0.54,0.52))
	# maisons des deux côtés
	for i in 6:
		maison(Vector3(-8.5 - rng.randf()*1.5, 0, 2 - i*9), PI/2 + rng.randf_range(-0.15, 0.15))
		maison(Vector3(8.5 + rng.randf()*1.5, 0, -2 - i*9), -PI/2 + rng.randf_range(-0.15, 0.15))
	for i in 5:
		maison(Vector3(-20 + i*9, 0, -40), rng.randf_range(-0.1, 0.1))
	for i in 60:
		var a := Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-90, 20))
		if abs(a.x) > 13 or a.z < -46: arbre(a)
	# objets (caisses, barils) le long du chemin
	for i in 14:
		var x := rng.randf_range(-3.6, 3.6); if abs(x) < 2.6: x = sign(x + 0.01) * 3.2
		boite(Vector3(x, 0, rng.randf_range(-40, 4)), Vector3.ONE * rng.randf_range(0.5, 0.9), Color(0.7,0.7,0.7), rng.randf())
	# petits objets « vivants » qui s'enfuient (placeholders) et un PNJ
	for p in [Vector3(1.2, 0, -5), Vector3(-0.8, 0, -8), Vector3(2.0, 0, -11)]:
		boite(p, Vector3(0.6, 0.6, 0.6), Color(0.95,0.95,0.95), 0.6)
	perso(Vector3(-2.5, 0, -14), 0.4)
	perso(Vector3(0, 0, 0), PI)  # le joueur, vu de dos
	var cams := [
		[Vector3(0.9, 2.6, 4.2), Vector3(0.3, 1.2, -6)],
		[Vector3(3.5, 8.5, 9.5), Vector3(0, 0, -10)],
		[Vector3(-3.2, 1.9, 2.8), Vector3(1.0, 1.0, -7)],
	]
	var cam := Camera3D.new(); cam.fov = 62; add_child(cam); cam.current = true
	for i in cams.size():
		cam.position = cams[i][0]; cam.look_at(cams[i][1])
		for f in 8: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://maquette-%d.png" % (i + 1))
	get_tree().quit()
