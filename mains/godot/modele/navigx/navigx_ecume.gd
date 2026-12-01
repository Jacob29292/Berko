# Kit Navigx — l'écume animée (venue de « L'île du phare ») :
#   var e := NavigxEcume.new(); e.suivre = joueur; e.hauteur = func(x, z): return hauteur_du_sol(x, z)
#   e.rochers = [NavigxEcume.point_de_brisure(rocher, e.hauteur), ...]; add_child(e)   # (à côté de NavigxOcean)
# Les pilotis des quais du kit (KitDecor) ont leur écume tout seuls.
#   - des gerbes qui jaillissent quand une vague se brise sur un rocher du rivage (toutes les 3 à 7 s, au hasard) ;
#   - le sillage du gardien quand il marche dans l'eau peu profonde.
# Des petites taches blanches douces (pas de pastilles nettes), qui montent, retombent et s'effacent.
class_name NavigxEcume
extends Node3D

var suivre: Node3D               # celui qui laisse un sillage dans l'eau peu profonde (le joueur)
var hauteur: Callable             # func(x: float, z: float) -> float : la hauteur du sol (fond de l'eau)
var rochers: Array[Vector3] = []
var _minuteurs: Array[float] = []
var _gerbes: Array[CPUParticles3D] = []
var _nappes: Array[CPUParticles3D] = []
var _brumes: Array[CPUParticles3D] = []
var _sillage: CPUParticles3D
var _eclabousse: CPUParticles3D
var _mer: NavigxOcean
static var _mat: StandardMaterial3D


static func materiau() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mat.vertex_color_use_as_albedo = true
		# Dessinée APRÈS la mer (transparente elle aussi) : sinon la mer repasse par-dessus la nappe et l'efface.
		_mat.render_priority = 4
		# Une tache ronde et douce (dégradé radial) : pas de carré ni de bord net.
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 2.4))
		_mat.albedo_texture = ImageTexture.create_from_image(img)
		_mat.set_meta("navigx_garder", true)
	return _mat


func _gerbe(ou: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 90
	p.lifetime = 1.6
	p.explosiveness = 0.85
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.5
	p.gravity = Vector3(0, -7.0, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.9
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var courbe := Curve.new()
	courbe.add_point(Vector2(0, 0.5)); courbe.add_point(Vector2(0.3, 1.2)); courbe.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = courbe
	var fondu := Gradient.new()
	fondu.set_color(0, Color(0.82, 0.9, 0.92, 0.6)); fondu.set_color(1, Color(0.7, 0.82, 0.86, 0.0))
	p.color_ramp = fondu
	var q := QuadMesh.new(); q.size = Vector2(0.42, 0.42); q.material = materiau()
	p.mesh = q
	p.position = ou
	add_child(p)
	return p


func _nappe(ou: Vector3) -> CPUParticles3D:
	# Après la gerbe, une nappe d'écume s'étale sur l'eau au pied du rocher et s'efface lentement.
	var p := _gerbe(ou)
	p.amount = 70
	p.lifetime = 2.6
	p.explosiveness = 0.6
	p.direction = Vector3(1, 0, 0)
	p.spread = 180.0
	p.flatness = 1.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.0
	p.gravity = Vector3.ZERO
	p.damping_min = 0.6; p.damping_max = 1.0
	p.emission_sphere_radius = 0.8
	return p


func _brume(ou: Vector3) -> CPUParticles3D:
	# Le nuage d'embruns : quelques grosses taches très transparentes, qui donnent du volume (sinon on voit des points).
	var p := _gerbe(ou)
	p.amount = 16
	p.lifetime = 2.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -2.5, 0)
	p.damping_min = 0.5; p.damping_max = 1.0
	var q := QuadMesh.new(); q.size = Vector2(1.7, 1.7); q.material = materiau()
	p.mesh = q
	var fondu := Gradient.new()
	fondu.set_color(0, Color(0.8, 0.88, 0.9, 0.32)); fondu.set_color(1, Color(0.7, 0.8, 0.85, 0.0))
	p.color_ramp = fondu
	return p


func _ready() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 808
	for q in rochers:
		_gerbes.append(_gerbe(q))
		_nappes.append(_nappe(q + Vector3(0, -0.1, 0)))
		_brumes.append(_brume(q))
		_minuteurs.append(r.randf_range(0.5, 6.0))
	# L'écume qui s'accroche aux pilotis : un petit cercle de taches qui naît contre le bois, dérive et s'efface.
	for q in KitDecor.pilotis_dans_eau:
		var a := _gerbe(q)
		a.one_shot = false
		a.amount = 12
		a.lifetime = 2.8
		a.explosiveness = 0.0
		a.preprocess = 3.0
		a.direction = Vector3(1, 0, 0)
		a.spread = 180.0
		a.flatness = 1.0
		a.initial_velocity_min = 0.08
		a.initial_velocity_max = 0.3
		a.gravity = Vector3.ZERO
		a.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		a.emission_ring_axis = Vector3.UP
		a.emission_ring_radius = 0.26
		a.emission_ring_inner_radius = 0.2
		a.emission_ring_height = 0.0
		a.scale_amount_min = 0.5
		a.scale_amount_max = 0.9
		a.emitting = true
	# Le sillage : une nappe plate qui s'ouvre de chaque côté des jambes et reste sur l'eau,
	# et quelques éclaboussures fines aux pieds.
	_sillage = _gerbe(Vector3.ZERO)
	_sillage.one_shot = false
	_sillage.amount = 48
	_sillage.lifetime = 1.8
	_sillage.explosiveness = 0.0
	_sillage.direction = Vector3(1, 0, 0)
	_sillage.spread = 180.0
	_sillage.flatness = 1.0
	_sillage.initial_velocity_min = 0.3
	_sillage.initial_velocity_max = 0.8
	_sillage.gravity = Vector3.ZERO
	_sillage.damping_min = 0.3; _sillage.damping_max = 0.5
	_sillage.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_sillage.emission_ring_axis = Vector3.UP
	_sillage.emission_ring_radius = 0.38
	_sillage.emission_ring_inner_radius = 0.25
	_sillage.emission_ring_height = 0.0
	_sillage.scale_amount_min = 0.6
	_sillage.scale_amount_max = 1.1
	_sillage.lifetime = 2.6
	_sillage.amount = 110
	_sillage.local_coords = false    # la nappe reste derrière lui sur l'eau
	var f2 := Gradient.new()
	f2.set_color(0, Color(0.78, 0.86, 0.88, 0.42)); f2.add_point(0.25, Color(0.78, 0.86, 0.88, 0.35)); f2.set_color(f2.get_point_count() - 1, Color(0.65, 0.78, 0.82, 0.0))
	_sillage.color_ramp = f2
	var q2 := QuadMesh.new(); q2.size = Vector2(0.42, 0.42); q2.material = materiau()
	_sillage.mesh = q2
	_eclabousse = _gerbe(Vector3.ZERO)
	_eclabousse.one_shot = false
	_eclabousse.amount = 20
	_eclabousse.lifetime = 0.6
	_eclabousse.explosiveness = 0.0
	_eclabousse.spread = 40.0
	_eclabousse.initial_velocity_min = 1.0
	_eclabousse.initial_velocity_max = 2.0
	_eclabousse.gravity = Vector3(0, -8.0, 0)
	_eclabousse.emission_sphere_radius = 0.25
	var gouttes := QuadMesh.new(); gouttes.size = Vector2(0.16, 0.16); gouttes.material = materiau()
	_eclabousse.mesh = gouttes


func _process(delta: float) -> void:
	for i in _gerbes.size():
		_minuteurs[i] -= delta
		if _minuteurs[i] <= 0.0:
			_minuteurs[i] = randf_range(3.0, 7.0)
			_gerbes[i].restart()
			_gerbes[i].emitting = true
			_nappes[i].restart()
			_nappes[i].emitting = true
			_brumes[i].restart()
			_brumes[i].emitting = true
	# Le sillage : seulement si le gardien avance les pieds dans l'eau peu profonde.
	var j: Node3D = suivre
	if j != null:
		# Dans l'eau = le fond est sous le niveau de la mer à cet endroit (pas « assez bas » : sur le sable sec du quai,
		# l'ancien test faisait mousser le sillage).
		var fond: float = hauteur.call(j.global_position.x, j.global_position.z)
		var dans_eau: bool = fond < -0.08 and fond > -1.0
		var v := Vector2(j.velocity.x, j.velocity.z).length() if "velocity" in j else 0.0
		_sillage.emitting = dans_eau and v > 0.5
		_eclabousse.emitting = dans_eau and v > 0.5
		# Posé SUR l'eau (la vague monte et descend : sinon la nappe passe dessous et disparaît).
		if _mer == null:
			for c in get_parent().get_children():
				if c is NavigxOcean:
					_mer = c
		# (hauteur_a ne suit que la vague principale : on garde une marge pour rester au-dessus des petites vagues.)
		var y_eau: float = maxf(_mer.hauteur_a(j.global_position), 0.0) + 0.03 if _mer != null else 0.1
		_sillage.global_position = Vector3(j.global_position.x, y_eau + 0.1, j.global_position.z)
		_eclabousse.global_position = Vector3(j.global_position.x, y_eau + 0.1, j.global_position.z)


## Où une vague se brise sur ce rocher : la face tournée vers le large (là où le fond descend le plus), au ras de l'eau.
static func point_de_brisure(rocher: Node3D, hauteur_sol: Callable) -> Vector3:
	var q := rocher.global_position
	var vers := Vector3.ZERO; var bas := INF
	for k in 12:
		var a := k * TAU / 12.0
		var hh: float = hauteur_sol.call(q.x + cos(a) * 4.0, q.z + sin(a) * 4.0)
		if hh < bas:
			bas = hh; vers = Vector3(cos(a), 0, sin(a))
	var rayon := 1.2
	for mi in rocher.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		rayon = maxf(rayon, maxf(bb.size.x, bb.size.z) * 0.5)
	return Vector3(q.x, 0.15, q.z) + vers * (rayon * 0.9)
