# Ajouté par Navigx : le panneau de réglages. Le créateur règle son jeu en jouant, avec des curseurs,
# au lieu de décrire « je veux que ça soit plus nerveux ». Ne pas modifier : Navigx le remplace au besoin.
#
# Utilisation (dans n'importe quel script) : TOUTE valeur de gameplay passe par ici.
#   var vitesse: float = NavigxReglages.valeur("Joueur/Vitesse", 7.5, 1.0, 20.0)
#   # Pour suivre les changements en direct, relire la valeur dans _process / _physics_process :
#   velocity.x = dir.x * NavigxReglages.valeur("Joueur/Vitesse", 7.5, 1.0, 20.0)
# F1 ouvre ou ferme le panneau (pendant le jeu). Les valeurs sont gardées dans res://reglages.json
# (le fichier du projet, que Navigx relit) quand on joue depuis le projet, sinon dans user://reglages.json.
extends CanvasLayer

const FICHIER_PROJET := "res://reglages.json"
const FICHIER_JOUEUR := "user://reglages.json"

var ouvert := false
var _valeurs := {}      # nom → valeur
var _bornes := {}       # nom → [min, max, défaut]
var _panneau: PanelContainer
var _liste: VBoxContainer
var _a_sauver := false
var _attente := 0.0


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	for f in [FICHIER_PROJET, FICHIER_JOUEUR]:
		if FileAccess.file_exists(f):
			var d = JSON.parse_string(FileAccess.get_file_as_string(f))
			if d is Dictionary:
				for k in d:
					if d[k] is float or d[k] is int:
						_valeurs[k] = float(d[k])
	if not InputMap.has_action("navigx_reglages"):
		InputMap.add_action("navigx_reglages")
		var k := InputEventKey.new()
		k.physical_keycode = KEY_F1
		InputMap.action_add_event("navigx_reglages", k)


## La valeur réglée (ou la valeur par défaut la première fois). Ajoute un curseur au panneau.
func valeur(nom: String, defaut: float, minimum: float, maximum: float) -> float:
	if not _bornes.has(nom):
		_bornes[nom] = [minimum, maximum, defaut]
		if ouvert:
			_construire()
	return clampf(float(_valeurs.get(nom, defaut)), minimum, maximum)


## Change une valeur depuis le code (ex. un test) ; elle est sauvegardée.
func regler(nom: String, v: float) -> void:
	_valeurs[nom] = v
	_a_sauver = true
	_attente = 0.5


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("navigx_reglages"):
		get_viewport().set_input_as_handled()
		basculer()


func basculer() -> void:
	ouvert = not ouvert
	if ouvert:
		_construire()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif _panneau != null:
		_panneau.queue_free()
		_panneau = null


func _process(delta: float) -> void:
	if _a_sauver:
		_attente -= delta
		if _attente <= 0.0:
			_a_sauver = false
			_sauver()


func _sauver() -> void:
	var texte := JSON.stringify(_valeurs, "\t", true)
	# Depuis le projet (pas un jeu exporté), on écrit dans le projet : Navigx relit ce fichier et garde les valeurs.
	var f := FileAccess.open(FICHIER_PROJET, FileAccess.WRITE) if not OS.has_feature("template") else null
	if f == null:
		f = FileAccess.open(FICHIER_JOUEUR, FileAccess.WRITE)
	if f != null:
		f.store_string(texte)
		f.close()


func _ui() -> Node:
	return get_node_or_null("/root/NavigxUI")


func _construire() -> void:
	if _panneau != null:
		_panneau.queue_free()
	var ui := _ui()
	var fond: Color = ui.fond if ui != null else Color(0.1, 0.1, 0.12)
	var texte: Color = ui.texte if ui != null else Color.WHITE
	var accent: Color = ui.accent if ui != null else Color(0.95, 0.7, 0.3)
	_panneau = PanelContainer.new()
	_panneau.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_panneau.offset_left = -380
	var boite := StyleBoxFlat.new()
	boite.bg_color = Color(fond, 0.92)
	boite.set_content_margin_all(18)
	_panneau.add_theme_stylebox_override("panel", boite)
	add_child(_panneau)
	var defile := ScrollContainer.new()
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panneau.add_child(defile)
	_liste = VBoxContainer.new()
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_liste.add_theme_constant_override("separation", 10)
	defile.add_child(_liste)
	var titre := Label.new()
	titre.text = "Réglages (F1 pour fermer)"
	titre.add_theme_color_override("font_color", accent)
	titre.add_theme_font_size_override("font_size", 24)
	if ui != null and ui.police_titre != null:
		titre.add_theme_font_override("font", ui.police_titre)
	_liste.add_child(titre)
	if _bornes.is_empty():
		var vide := Label.new()
		vide.text = "Aucun réglage pour l'instant."
		vide.add_theme_color_override("font_color", texte)
		_liste.add_child(vide)
	var noms := _bornes.keys()
	noms.sort()
	for nom in noms:
		_ligne(nom, texte, accent)


func _ligne(nom: String, texte: Color, accent: Color) -> void:
	var b: Array = _bornes[nom]
	var etiquette := Label.new()
	etiquette.add_theme_color_override("font_color", texte)
	etiquette.add_theme_font_size_override("font_size", 17)
	_liste.add_child(etiquette)
	var rangee := HBoxContainer.new()
	_liste.add_child(rangee)
	var curseur := HSlider.new()
	curseur.min_value = b[0]
	curseur.max_value = b[1]
	curseur.step = 0.0 if absf(b[1] - b[0]) < 100.0 else 1.0
	curseur.custom_minimum_size.x = 250
	curseur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	curseur.value = valeur(nom, b[2], b[0], b[1])
	rangee.add_child(curseur)
	var defaut := Button.new()
	defaut.text = "↺"
	defaut.tooltip_text = "Revenir à la valeur de départ"
	rangee.add_child(defaut)
	var afficher := func(v: float): etiquette.text = "%s : %s" % [nom.replace("/", " · "), String.num(v, 2)]
	afficher.call(curseur.value)
	curseur.value_changed.connect(func(v: float):
		afficher.call(v)
		regler(nom, v))
	defaut.pressed.connect(func(): curseur.value = b[2])
