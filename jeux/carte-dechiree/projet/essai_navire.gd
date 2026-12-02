# Essai A5 : Maëlle mène seule le navire. Elle marche sur le pont (elle bouge avec lui), prend les postes et agit sur les
# vraies pièces : cabestan (lever l'ancre), drisses (hisser), écoutes (border), barre (virer), bossoirs (canot).
#   godot --path . res://essai_navire.tscn                                  (au clavier : ZQSD/flèches, E = prendre/lâcher le poste,
#                                                                            A/D ou ←/→ = agir au poste, W/S = hisser/amener)
#   godot --path . res://essai_navire.tscn --write-movie … -- --demo        (démonstration automatique, pour la vidéo)
extends "res://bassin.gd"

const PONT_Y := 2.95
# Postes, en coordonnées du navire (Godot : x = tribord, z = arrière) : où se tenir, et ce que fait le poste.
const POSTES := {
	"cabestan": {"ou": Vector3(-0.2, PONT_Y, 2.6), "texte": "E  virer au cabestan"},
	"drisses": {"ou": Vector3(-0.9, PONT_Y, -0.2), "texte": "E  hisser les voiles"},
	"barre": {"ou": Vector3(-1.4, PONT_Y, 4.6), "texte": "E  prendre la barre"},
	"canot": {"ou": Vector3(0.0, PONT_Y + 3.3, 11.5), "texte": "E  amener le canot"},
}
var jeu_navire: NavireJouable
var maelle: Node3D
var _anim: AnimationPlayer
var _poste := ""
var _demo := false
var _td := 0.0
var _chemin: Array = []     # points à suivre (démonstration)
var _vitesse_marche := 1.8
var cam_jeu: Camera3D


func _ready() -> void:
	VOILIER = "res://modeles/navire_peint.glb"
	animer_voiles = false
	_demo = "--demo" in OS.get_cmdline_user_args()
	super._ready()
	voilier.position = Vector3(0.0, voilier.position.y, 0.0)
	voilier.rotation.y = deg_to_rad(20.0)
	bouee.position = Vector3(30.0, bouee.position.y, -40.0)
	jeu_navire = NavireJouable.new()
	add_child(jeu_navire)
	jeu_navire.installer(voilier, voilier.get_child(0))
	# Maëlle (provisoire : le mannequin du kit, en attendant son modèle, étape C12)
	maelle = Node3D.new(); maelle.name = "Maelle"
	voilier.add_child(maelle)
	var chemin_modele := "res://animations/quaternius/UAL1_Standard.glb"
	if ResourceLoader.exists(chemin_modele):
		var m := (load(chemin_modele) as PackedScene).instantiate()
		maelle.add_child(m)
		_anim = m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	maelle.position = Vector3(0.6, PONT_Y, -3.0)
	cam_jeu = Camera3D.new(); cam_jeu.fov = 55.0; add_child(cam_jeu); cam_jeu.make_current()
	if _demo:
		_preparer_demo()


func _jouer(nom: String) -> void:
	if _anim == null:
		return
	for n in _anim.get_animation_list():
		if n.ends_with(nom) or n == nom:
			if _anim.current_animation != n:
				_anim.play(n, 0.25)
			return


# --- démonstration : une suite d'étapes (attendre, marcher vers un poste, agir pendant un temps)
var _etapes: Array = []
var _etape_t := 0.0


func _preparer_demo() -> void:
	_etapes = [
		["regarder", 3.0],
		["marcher", "cabestan"], ["agir", "cabestan", 8.5],
		["marcher", "drisses"], ["agir", "drisses", 4.5],
		["marcher", "barre"], ["border", 6.0], ["agir", "barre", 7.0], ["regarder", 6.0],
		["marcher_canot"], ["agir", "canot", 7.0], ["regarder", 4.0],
	]


func _marcher_vers(cible: Vector3, delta: float) -> bool:
	var d := cible - maelle.position
	d.y = 0.0
	if d.length() < 0.08:
		_jouer("Idle")
		return true
	var pas := minf(d.length(), _vitesse_marche * delta)
	maelle.position += d.normalized() * pas
	maelle.rotation.y = atan2(d.x, d.z)
	_jouer("Walk")
	return false


func _process(delta: float) -> void:
	super._process(delta)
	if jeu_navire == null:
		return
	_td += delta
	if _demo:
		_demo_pas(delta)
	else:
		_clavier(delta)
	_camera(delta)


func _demo_pas(delta: float) -> void:
	if _etapes.is_empty():
		return
	var e: Array = _etapes[0]
	_etape_t += delta
	var fini := false
	match e[0]:
		"regarder":
			_jouer("Idle"); fini = _etape_t > e[1]
		"marcher":
			fini = _marcher_vers(POSTES[e[1]]["ou"], delta)
			_poste = ""
		"marcher_canot":
			# l'escalier de dunette, puis le bossoir du canot (marche simplifiée : on monte en suivant la rampe)
			var p_haut := Vector3(1.9, PONT_Y + 3.3, 7.0)
			if maelle.position.y < PONT_Y + 3.2:
				var p_bas := Vector3(1.9, PONT_Y, 3.0)
				if maelle.position.distance_to(p_bas) > 0.1 and maelle.position.z < 3.05:
					fini = false; _marcher_vers(p_bas, delta)
				else:
					maelle.position = maelle.position.move_toward(p_haut, _vitesse_marche * 0.8 * delta)
					_jouer("Walk")
			else:
				fini = _marcher_vers(POSTES["canot"]["ou"], delta)
		"agir":
			_poste = e[1]
			_agir(e[1], 1.0, delta)
			fini = _etape_t > e[2]
		"border":
			_poste = "barre"
			jeu_navire.border(1.0, delta)
			fini = _etape_t > e[1]
	if fini:
		_etapes.pop_front(); _etape_t = 0.0
		print("DÉMO t=%.1f s  étape suivante : %s  vitesse %.1f m/s  cabestan %.0f°" % [_td, str(_etapes[0]) if not _etapes.is_empty() else "fin",
			jeu_navire.vitesse, jeu_navire.cabestan])


func _agir(poste: String, sens: float, delta: float) -> void:
	match poste:
		"cabestan":
			jeu_navire.virer_cabestan(sens, delta); _jouer("Push")
		"drisses":
			for v in jeu_navire.hisse:
				jeu_navire.hisser(v, sens, delta)
			_jouer("Interact")
		"barre":
			jeu_navire.barre_vers(sens, delta); _jouer("Idle")
		"canot":
			jeu_navire.amener_canot(sens, delta); _jouer("Interact")


func _clavier(delta: float) -> void:
	var dir := Vector3.ZERO
	if _poste == "":
		dir.x = Input.get_axis("ui_left", "ui_right"); dir.z = Input.get_axis("ui_up", "ui_down")
		if dir.length() > 0.0:
			maelle.position += dir.normalized() * _vitesse_marche * delta
			maelle.position.x = clampf(maelle.position.x, -2.6, 2.6); maelle.position.z = clampf(maelle.position.z, -11.0, 6.0)
			maelle.rotation.y = atan2(dir.x, dir.z); _jouer("Walk")
		else:
			_jouer("Idle")
	else:
		_agir(_poste, Input.get_axis("ui_left", "ui_right"), delta)
		if _poste == "barre":
			jeu_navire.border(Input.get_axis("ui_down", "ui_up"), delta)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_E:
		if _poste != "":
			_poste = ""
		else:
			for nom in POSTES:
				if maelle.position.distance_to(POSTES[nom]["ou"]) < 1.2:
					_poste = nom


func _camera(delta: float) -> void:
	# Plan large qui suit le navire ; au poste, plan plongeant au-dessus de l'épaule, assez haut pour passer
	# au-dessus des rambardes et des bastingages.
	var b := voilier.global_transform.basis
	var cible := maelle.global_position + Vector3(0, 1.1, 0)
	var voulu: Vector3
	if _demo and not _etapes.is_empty() and _etapes[0][0] == "regarder":
		cible = voilier.global_position + Vector3(0, 6.0, 0)
		voulu = cible + b * Vector3(20.0, 12.0, 24.0)
	elif _poste != "":
		voulu = cible + b * Vector3(4.5, 6.5, 6.5)
	else:
		voulu = cible + b * Vector3(7.0, 8.5, 11.0)
	cam_jeu.global_position = cam_jeu.global_position.lerp(voulu, 1.0 - exp(-delta * 1.2)) if _td > 0.1 else voulu
	cam_jeu.look_at(cible)
