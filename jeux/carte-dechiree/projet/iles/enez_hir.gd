# B7 — Enez Hir en blocage gris jouable, à l'échelle des plans (iles-plans.md § 1 : 600 × 410 m, le Menez à 34 m).
# Le relief vient de la carte ASCII des plans (même lecture que le document : on change l'un, on change l'autre).
# Blocage gris : quai, ponton, village (4 cabanes), place, chemins de 4 m, phare (Ø 7 m, 22,5 m), chapelle (nef 12 × 24,
# clocher cassé de 18 m, entrée de la crypte), cale du Nord, récif de l'Est ; le navire est amarré au quai.
#   godot --path . res://iles/enez_hir.tscn                               (jouable : ZQSD, E)
#   godot --path . res://iles/enez_hir.tscn -- --captures=C:/dossier      (vues de contrôle + vue de dessus, puis quitte)
extends Node3D

const CARTE := [
	"~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~~~~~~~~^^^^^^^^^~~~A~~~~~~~~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~^^^^^^^^........^^^#^^^^^^~~~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~^^^^^......................=......^^^^^~~~~~~~~~~~~",
	"~~~~~~^^^^............................=.........^^^^^~~~~~~~",
	"~~~~^^P=====...........V..............=.............^^^~~~~~",
	"~~~^^^^^^^...=========Menez===========..............R2^^~~~",
	"~~~^^^^^^......(28 m)....=.............=========R=====^^~~***",
	"~~~~~^^^^^.................=...........................^^~~***",
	"~~~~~~~^^^^................=.........................^^^~~~***",
	"~~~~~~~~~^^^^..............=......................^^^^~~~~~~",
	"~~~~~~~~~~~^^^^............=...................^^^^~~~~~~~~~",
	"~~~~~~~~~~~~~~^^^^.........=.C.C.............^^^~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~~~^^^^......=C..C..........^^^~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~~~~~~^^^....=====C......^^^~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~~~~~~~~~^^^^^^###^^^^^^^~~~~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~~~~~~~~~~~~~~~###A~~~~~~~~~~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~~~~~~~~~~~~~~~###~~~~~~~~~~~~~~~~~~~~~~~~~~~~",
]
const COL_ZERO := 30.0          # colonne de X = 0 (en-tête des plans)
const M_PAR_COL := 11.1         # 300 m sur 27 colonnes
const M_PAR_LIGNE := 24.1       # 410 m sur 17 lignes
const Z_HAUT := -205.0
const MENEZ := Vector2(-80, -70)
const PORT := Vector3(0, 1.8, 175)
const GRIS := Color(0.62, 0.62, 0.6)

var joueur: NavigxJoueur
var _terre := {}   # (ligne, colonne) → 1 terre, 0 mer ; "c" chemin, "#" cale


func _case(l: int, c: int) -> String:
	if l < 0 or l >= CARTE.size():
		return "~"
	var ligne: String = CARTE[l]
	return ligne[c] if c >= 0 and c < ligne.length() else "~"


func _echant(x: float, z: float, quoi: String) -> float:
	# Échantillonnage bilinéaire de la carte : terre (tout sauf mer et récif) ou chemin.
	var fc := x / M_PAR_COL + COL_ZERO
	var fl := (z - Z_HAUT) / M_PAR_LIGNE
	var c0 := int(floor(fc)); var l0 := int(floor(fl))
	var tx := fc - c0; var tl := fl - l0
	var v := [[0.0, 0.0], [0.0, 0.0]]
	for a in 2:
		for b in 2:
			var ch := _case(l0 + a, c0 + b)
			var val := 0.0
			if quoi == "terre":
				val = 0.0 if ch in ["~", "*", "A", "#"] else 1.0   # « # » : la cale et le quai, construits à part
			elif quoi == "chemin":
				val = 1.0 if ch == "=" else 0.0
			elif quoi == "cale":
				val = 1.0 if ch == "#" else 0.0
			v[a][b] = val
	return lerpf(lerpf(v[0][0], v[0][1], tx), lerpf(v[1][0], v[1][1], tx), tl)


## Le relief : mer à -6 m, falaises de 7 m le long de la côte, plateau de lande qui monte doucement, le Menez à 34 m,
## une descente douce vers le port (cale), chemins aplanis.
func _terre_lisse(x: float, z: float) -> float:
	# Moyenne de 9 échantillons à ±9 m : la côte ne suit plus les marches des cases de la carte.
	var t := 0.0
	for dx in [-9.0, 0.0, 9.0]:
		for dz in [-9.0, 0.0, 9.0]:
			t += _echant(x + dx, z + dz, "terre")
	return t / 9.0


func hauteur(x: float, z: float) -> float:
	var t := _terre_lisse(x, z)
	var falaise := smoothstep(0.42, 0.62, t)
	var dans := smoothstep(0.6, 1.0, t)
	var h := -6.0 + 6.0 * smoothstep(0.25, 0.45, t)            # estran
	h += 7.0 * falaise                                            # falaise
	h += 5.0 * dans                                               # plateau
	var r := Vector2(x, z).distance_to(MENEZ)
	h += 22.0 * exp(-r * r / (2.0 * 62.0 * 62.0)) * dans          # le Menez
	# Vers le port, la falaise s'efface : on descend en pente douce jusqu'au quai (1,8 m).
	var port := 1.0 - smoothstep(25.0, 95.0, Vector2(x, z - 150.0).length())
	h = lerpf(h, maxf(minf(h, 1.8 + (150.0 - z) * 0.1), -6.0), port * smoothstep(0.3, 0.6, t))
	# Chemins : un peu aplanis (on marche sans buter).
	h -= 0.2 * (1.0 - smoothstep(2.0, 3.0, _dist_chemin(x, z)))
	return h


# Les chemins des plans (4 m de large) : port → village → fourche ; fourche → phare (le long de la falaise ouest),
# → le Menez, → la chapelle par le plateau ; village → anse du Nord.
const CHEMINS := [
	[Vector2(0, 168), Vector2(10, 130), Vector2(27, 98)],
	[Vector2(27, 72), Vector2(20, 30), Vector2(-20, 0)],
	[Vector2(-20, 0), Vector2(-110, 10), Vector2(-190, -15), Vector2(-255, -48)],
	[Vector2(-20, 0), Vector2(-55, -40), Vector2(-80, -66)],
	[Vector2(20, 30), Vector2(110, 5), Vector2(190, -35), Vector2(232, -55)],
	[Vector2(20, 30), Vector2(45, -60), Vector2(40, -150), Vector2(40, -176)],
]


func _dist_chemin(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := 1e9
	for ch in CHEMINS:
		for i in ch.size() - 1:
			var a: Vector2 = ch[i]; var b: Vector2 = ch[i + 1]
			var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			d = minf(d, p.distance_to(a + (b - a) * t))
	return d


func chemin(x: float, z: float) -> float:
	return 1.0 - smoothstep(1.6, 2.6, _dist_chemin(x, z))   # 4 m de large, bords fondus


func _boite(nom: String, centre: Vector3, taille: Vector3, couleur := GRIS) -> StaticBody3D:
	var sb := StaticBody3D.new(); sb.name = nom
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = taille; mi.mesh = bm
	var m := StandardMaterial3D.new(); m.albedo_color = couleur; m.roughness = 0.9; mi.material_override = m
	sb.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = taille; cs.shape = sh
	sb.add_child(cs)
	add_child(sb)
	sb.position = centre
	sb.set_meta("navigx_solide", 1.0)
	return sb


func _cylindre(nom: String, centre: Vector3, rayon: float, haut: float, couleur := GRIS) -> StaticBody3D:
	var sb := StaticBody3D.new(); sb.name = nom
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = rayon; cm.bottom_radius = rayon * 1.08
	cm.height = haut; cm.radial_segments = 24; mi.mesh = cm
	var m := StandardMaterial3D.new(); m.albedo_color = couleur; m.roughness = 0.9; mi.material_override = m
	sb.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = rayon; sh.height = haut; cs.shape = sh
	sb.add_child(cs)
	add_child(sb)
	sb.position = centre
	return sb


func _sol(x: float, z: float) -> float:
	return hauteur(x, z)


func _batiments() -> void:
	# Le port : quai de 70 × 4,5 m, ponton flottant de 4 × 6 m pour le canot.
	_boite("Quai", Vector3(0, 1.8 - 1.5, 175), Vector3(70, 3.0, 4.5), Color(0.55, 0.55, 0.53))
	_boite("Ponton", Vector3(38, 0.35, 180), Vector3(6, 0.4, 4), Color(0.6, 0.5, 0.4))
	# Le village des goémoniers : 4 cabanes (intérieurs 8 × 10 m, plafond 4 m → murs de 0,8 m, 4,8 m de haut avec toit),
	# autour d'une place de 25 m.
	for c in [Vector2(10, 62), Vector2(42, 64), Vector2(8, 108), Vector2(46, 104)]:
		var y := _sol(c.x, c.y)
		var cab := Node3D.new(); cab.name = "Cabane"; add_child(cab)
		for mur in [[Vector3(0, 2.4, -5.4), Vector3(9.6, 4.8, 0.8)], [Vector3(-4.4, 2.4, 0), Vector3(0.8, 4.8, 10.0)],
				[Vector3(4.4, 2.4, 0), Vector3(0.8, 4.8, 10.0)], [Vector3(-3.0, 2.4, 5.4), Vector3(3.6, 4.8, 0.8)],
				[Vector3(3.0, 2.4, 5.4), Vector3(3.6, 4.8, 0.8)], [Vector3(0, 4.0, 5.4), Vector3(2.4, 1.6, 0.8)]]:
			_boite("Mur", Vector3(c.x, y, c.y) + mur[0], mur[1])   # porte de 2,4 × 3,2 m côté sud
		_boite("Toit", Vector3(c.x, y + 5.4, c.y), Vector3(11.0, 1.2, 12.4), Color(0.45, 0.42, 0.4))
	_boite("Place", Vector3(27, _sol(27, 85) - 0.25, 85), Vector3(25, 0.5, 25), Color(0.7, 0.68, 0.62))
	# Le phare éteint : tour de Ø 7 m, 22,5 m, lanterne au sommet, porte de 2 × 3 m (repère).
	var yp := _sol(-270, -55)
	_cylindre("Phare", Vector3(-270, yp + 11.25, -55), 3.5, 22.5, Color(0.85, 0.84, 0.8))
	_cylindre("Lanterne", Vector3(-270, yp + 24.0, -55), 2.2, 3.0, Color(0.3, 0.32, 0.35))
	_boite("PorteDuPhare", Vector3(-270, yp + 1.5, -55 + 3.6), Vector3(2.0, 3.0, 0.3), Color(0.25, 0.2, 0.15))
	# La chapelle en ruine : nef de 12 × 24 m sans toit (murs de 1 m, 7 m de haut), clocher cassé de 18 m à l'ouest,
	# entrée de la crypte (escalier de 2 m) devant l'autel.
	var yc := _sol(245, -55)
	for mur in [[Vector3(0, 3.5, -6), Vector3(24, 7, 1)], [Vector3(0, 3.5, 6), Vector3(24, 7, 1)],
			[Vector3(12, 3.5, 0), Vector3(1, 7, 12)], [Vector3(-12, 3.5, -3.75), Vector3(1, 7, 4.5)], [Vector3(-12, 3.5, 3.75), Vector3(1, 7, 4.5)]]:
		_boite("MurChapelle", Vector3(245, yc, -55) + mur[0], mur[1], Color(0.7, 0.68, 0.64))
	_boite("Clocher", Vector3(245 - 15, yc + 9, -55), Vector3(5, 18, 5), Color(0.7, 0.68, 0.64))
	_boite("EntreeCrypte", Vector3(245 + 7, yc + 0.6, -55), Vector3(3.0, 1.2, 2.6), Color(0.3, 0.28, 0.26))
	# L'anse du Nord : cale de 8 m de large.
	_boite("CaleNord", Vector3(40, -0.5, -185), Vector3(8, 1.0, 18), Color(0.55, 0.55, 0.53))
	# Le récif de l'Est : rochers à fleur d'eau.
	for k in 14:
		var p := Vector3(355 + randf() * 55, 0, -55 + randf() * 55)
		var ro := KitRoche.rocher("recif_%d" % k, 100 + k)
		add_child(ro)
		ro.global_position = Vector3(p.x, -0.6, p.z)
		ro.scale = Vector3.ONE * randf_range(1.5, 3.0)


func _ready() -> void:
	seed(7)
	NavigxIle.terrain(self, hauteur, 760.0, 2.5, [], 3.0, chemin, 0.0, 1.9)
	NavigxOcean.creer(self, 0.0, "jour")
	_batiments()
	# Le navire amarré le long du quai.
	if ResourceLoader.exists("res://modeles/navire_peint.glb"):
		var nav := (load("res://modeles/navire_peint.glb") as PackedScene).instantiate()
		add_child(nav)
		nav.position = Vector3(0, 0, 175 + 2.25 + 3.8)
		nav.rotation.y = deg_to_rad(90)
		preload("res://navire/peinture.gd").appliquer(nav)
	var jour := "--lumiere=jour" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captures="): jour = true
	if jour:
		get_tree().create_timer(0.7).timeout.connect(_lumiere_jour)
	joueur = NavigxJoueur.new()
	joueur.jeu = self
	add_child(joueur)
	joueur.global_position = Vector3(0, 2.0, 170)
	var cap := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captures="): cap = a.substr(11)
	if cap != "":
		_captures.call_deferred(cap)


## Lumière de jour neutre (le style du projet impose le soir) : pour juger le blocage.
func _lumiere_jour() -> void:
	for n in find_children("*", "DirectionalLight3D", true, false):
		var l := n as DirectionalLight3D
		if l.has_meta("navigx_pas_soleil"): continue
		l.light_color = Color(1, 1, 1); l.light_energy = 1.2; l.rotation_degrees = Vector3(-50, 145, 0)
	for n in find_children("*", "WorldEnvironment", true, false):
		var e := (n as WorldEnvironment).environment
		var ciel := Sky.new(); var m := ProceduralSkyMaterial.new()
		m.sky_top_color = Color("5E97D2"); m.sky_horizon_color = Color("D5E4EE")
		m.ground_horizon_color = Color("D5E4EE"); m.ground_bottom_color = Color("2A5468")
		ciel.sky_material = m
		e.background_mode = Environment.BG_SKY; e.sky = ciel
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 1.0
		e.fog_enabled = false; e.volumetric_fog_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR; e.adjustment_enabled = false


func _captures(dossier: String) -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	var cam := Camera3D.new(); add_child(cam); cam.make_current(); cam.far = 3000.0
	var vues := {
		"1_port": [Vector3(30, 14, 230), Vector3(0, 2, 160)],
		"2_village": [Vector3(70, 22, 140), Vector3(27, 3, 85)],
		"3_phare": [Vector3(-215, 25, -10), Vector3(-270, 15, -55)],
		"4_chapelle": [Vector3(205, 20, -10), Vector3(245, 6, -55)],
		"5_menez": [Vector3(-80, 40, -40), Vector3(150, 10, -60)],
		"6_ensemble": [Vector3(420, 180, 420), Vector3(0, 0, 0)],
	}
	await get_tree().create_timer(2.0).timeout
	for nom in vues:
		cam.global_position = vues[nom][0]; cam.look_at(vues[nom][1])
		for i in 6: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(dossier.path_join("enez_hir_%s.png" % nom))
		print("CAPTURE ", nom)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 720.0
	cam.global_position = Vector3(0, 400, 0); cam.rotation_degrees = Vector3(-90, 0, 0)
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(dossier.path_join("enez_hir_7_dessus.png"))
	print("CAPTURE dessus")
	get_tree().quit()
