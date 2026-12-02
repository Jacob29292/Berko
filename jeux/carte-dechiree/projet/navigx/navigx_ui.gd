# Ajouté par Navigx : le kit d'interface du jeu. Ne pas modifier : Navigx le remplace au besoin.
# Chargé tout seul au lancement (autoload « NavigxUI »). Utilisation depuis n'importe quel script :
#   NavigxUI.ecran_titre("Mon jeu", "Sous-titre", func(): lancer_partie())
#   NavigxUI.compteur("colis", "colis", "Colis", 3, 10)     # icône, libellé, valeur, maximum (-1 = aucun)
#   NavigxUI.chrono(secondes_restantes)                       # en haut à droite, rouge sous 10 s
#   NavigxUI.objectif("Livre les colis avant la nuit")
#   NavigxUI.barre("vie", "Énergie", 0.75)
#   NavigxUI.annonce("+1 colis !")                            # gros texte animé au centre
#   NavigxUI.notifier("Nouveau quartier débloqué", "etoile")
#   NavigxUI.aide("E", "Ramasser")                            # touche + action, en bas ; aide("", "") la cache
#   NavigxUI.ecran_fin("Bravo !", ["Colis : 10", "Temps : 1:42"], func(): rejouer())
#   NavigxUI.sur_recommencer(func(): remettre_a_zero())      # ajoute « Recommencer » au menu pause
# Pendant un menu, le jeu est en pause (get_tree().paused) : rien ne bouge, sans rien faire de plus.
# Icônes : etoile, coeur, piece, horloge, colis, eclair, cible, drapeau, personne, cle, maison.
extends CanvasLayer

var pause_active := true
var en_jeu: bool:
	get: return not (_pause or _titre or _fin or _reglages_ouverts())

# Thème
var fond: Color; var fond_clair: Color; var texte: Color; var texte_doux: Color
var accent: Color; var accent2: Color; var sur_accent: Color; var danger := Color(0.93, 0.27, 0.27); var encre: Color
var illustre := false
var police_titre: Font; var police_texte: Font
var echelle_titre := 1.0; var echelle_texte := 1.0

var _recommencer := Callable()
var _pause := false; var _titre := false; var _fin := false
var _action_titre := Callable()
var _hud: Control; var _gauche: VBoxContainer; var _droite: VBoxContainer; var _haut: VBoxContainer; var _ecrans: Control
var _compteurs := {}
var _barres := {}
var _chrono: Control; var _chrono_texte: Label; var _chrono_pastille: TextureRect; var _chrono_s := -1.0
var _objectif: Control; var _objectif_texte: Label
var _aide: Control; var _aide_touche: Label; var _aide_action: Label; var _aide_cle: Control
var _ecran_pause: Control
var _icones := {}
var _notifs: Array[Control] = []
var _reprise := false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_charger_theme()
	var racine := Control.new()
	racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(racine)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(_hud)
	_gauche = _colonne(Control.PRESET_TOP_LEFT, Vector2(40, 36), BoxContainer.ALIGNMENT_BEGIN)
	_droite = _colonne(Control.PRESET_TOP_RIGHT, Vector2(-40, 36), BoxContainer.ALIGNMENT_BEGIN)
	_haut = _colonne(Control.PRESET_CENTER_TOP, Vector2(0, 36), BoxContainer.ALIGNMENT_BEGIN)
	_ecrans = Control.new()
	_ecrans.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ecrans.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(_ecrans)


# ---------------------------------------------------------------- Le thème

func _charger_theme() -> void:
	var hex := ["#14213D", "#22335C", "#FCA311", "#4CC9F0", "#E5E5E5", "#FFFFFF"]
	if FileAccess.file_exists("res://navigx/style.json"):
		var s = JSON.parse_string(FileAccess.get_file_as_string("res://navigx/style.json"))
		if typeof(s) == TYPE_DICTIONARY:
			if s.get("palette", []).size() >= 3:
				hex = s.palette
			illustre = str(s.get("rendu", "")) in ["toon", "doux"]
	var couleurs: Array[Color] = []
	for h in hex:
		if str(h).is_valid_html_color():
			couleurs.append(Color.html(str(h)))
	couleurs.sort_custom(func(a, b): return a.get_luminance() < b.get_luminance())
	var fonce := couleurs[0]
	var clair := couleurs[couleurs.size() - 1]
	fond = fonce.lerp(Color.BLACK, 0.65 if fonce.get_luminance() > 0.3 else 0.3)
	fond.a = 1.0 if illustre else 0.9
	fond_clair = fond.lerp(clair, 0.14)
	fond_clair.a = 1.0
	texte = clair.lerp(Color.WHITE, 0.6) if clair.get_luminance() < 0.85 else clair
	texte_doux = texte.lerp(Color(fond, 1.0), 0.15)
	var candidats := couleurs.filter(func(c): return c.get_luminance() > 0.22 and c.get_luminance() < 0.9)
	if candidats.is_empty():
		candidats = couleurs
	candidats.sort_custom(func(a, b): return a.s * minf(1.0, a.v * 1.4) > b.s * minf(1.0, b.v * 1.4))
	accent = candidats[0]
	if accent.s < 0.25:
		accent = Color(1, 0.72, 0.2)
	accent2 = candidats[1] if candidats.size() > 1 else accent.lerp(Color.WHITE, 0.35)
	sur_accent = texte if illustre else (Color(fond, 1).lerp(Color.BLACK, 0.4) if accent.get_luminance() > 0.6 else Color.WHITE)
	encre = Color(fond, 1.0).lerp(Color.BLACK, 0.55)

	police_titre = _police("res://navigx/polices/titre.ttf")
	police_texte = _police("res://navigx/polices/texte.ttf")
	if FileAccess.file_exists("res://navigx/polices/polices.json"):
		var p = JSON.parse_string(FileAccess.get_file_as_string("res://navigx/polices/polices.json"))
		if typeof(p) == TYPE_DICTIONARY:
			echelle_titre = float(p.get("echelle_titre", 1.0))
			echelle_texte = float(p.get("echelle_texte", 1.0))


func _police(chemin: String) -> Font:
	if ResourceLoader.exists(chemin):
		var f = load(chemin)
		if f is Font:
			return f
	return ThemeDB.fallback_font


# ---------------------------------------------------------------- Petites briques

func _colonne(preset: int, decalage: Vector2, alignement: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.alignment = alignement
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(v)
	v.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_TOP_RIGHT else (Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_TOP else Control.GROW_DIRECTION_END)
	v.position += decalage
	return v


func _boite(couleur: Color, rayon: int, avec_bord := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = couleur
	s.set_corner_radius_all(rayon)
	s.corner_detail = 10
	s.anti_aliasing = true
	if illustre:
		s.set_border_width_all(4)
		s.border_color = encre
		s.shadow_color = Color(0, 0, 0, 0.4)
		s.shadow_size = 1
		s.shadow_offset = Vector2(6, 8)
	else:
		if avec_bord:
			s.set_border_width_all(2)
			s.border_color = Color(texte, 0.14)
		s.shadow_color = Color(0, 0, 0, 0.4)
		s.shadow_size = 14
		s.shadow_offset = Vector2(0, 6)
	return s


func _panneau(parent: Node, rayon: int, couleur: Color, marges := Vector4(14, 10, 28, 10)) -> PanelContainer:
	var p := PanelContainer.new()
	var b := _boite(couleur, rayon)
	b.content_margin_left = marges.x
	b.content_margin_top = marges.y
	b.content_margin_right = marges.z
	b.content_margin_bottom = marges.w
	p.add_theme_stylebox_override("panel", b)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	# Pour tourner et grossir autour du centre.
	p.resized.connect(func(): p.pivot_offset = p.size / 2.0)
	return p


func _texte(parent: Node, t: String, titre: bool, taille: int, couleur: Color, alignement := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	var s := LabelSettings.new()
	s.font = police_titre if titre else police_texte
	s.font_size = roundi(taille * (echelle_titre if titre else echelle_texte))
	s.font_color = couleur
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_offset = Vector2(0, 3)
	s.shadow_size = 1
	if titre and illustre:
		s.outline_size = maxi(6, roundi(taille / 7.0))
		s.outline_color = encre
		s.shadow_color = encre
		s.shadow_offset = Vector2(0, 5)
	l.label_settings = s
	l.horizontal_alignment = alignement
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _pastille(parent: Node, icone: String, taille: float, couleur: Color) -> TextureRect:
	var c := Control.new()
	c.custom_minimum_size = Vector2(taille, taille)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER # reste rond même à côté d'un texte sur plusieurs lignes
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	var disque := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = couleur
	s.set_corner_radius_all(int(taille))
	s.anti_aliasing = true
	if illustre:
		s.set_border_width_all(4)
		s.border_color = encre
	disque.add_theme_stylebox_override("panel", s)
	disque.set_anchors_preset(Control.PRESET_FULL_RECT)
	disque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(disque)
	var ic := TextureRect.new()
	ic.texture = icone_texture(icone)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	var marge := taille * 0.2
	ic.offset_left = marge; ic.offset_top = marge; ic.offset_right = -marge; ic.offset_bottom = -marge
	ic.modulate = sur_accent
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(ic)
	return ic


func _rangee(parent: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	return h


func _secousse(c: Control, force: float) -> void:
	if c == null or not is_instance_valid(c):
		return
	var t := create_tween()
	t.tween_property(c, "scale", Vector2.ONE * (1.0 + force), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _apparaitre(c: Control, penche: float) -> void:
	c.modulate.a = 0.0
	c.scale = Vector2.ONE * 0.7
	c.rotation = deg_to_rad(penche)
	var repos := deg_to_rad(randf_range(-1.4, 1.4)) if illustre else 0.0
	var t := create_tween().set_parallel()
	t.tween_property(c, "modulate:a", 1.0, 0.3)
	t.tween_property(c, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "rotation", repos, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- Le HUD

func compteur(id: String, icone: String, libelle: String, valeur: int, maximum: int = -1) -> void:
	if not _compteurs.has(id):
		var p := _panneau(_gauche, 40, fond)
		var r := _rangee(p)
		var pastille := _pastille(r, icone, 62, accent)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		r.add_child(col)
		_texte(col, libelle.to_upper(), false, 22, texte_doux)
		var v := _texte(col, str(valeur), true, 44, texte)
		_compteurs[id] = {"panneau": p, "valeur": v, "pastille": pastille.get_parent().get_child(0), "affiche": float(valeur), "cible": valeur, "max": maximum}
		_afficher_compteur(_compteurs[id])
		_apparaitre(p, 4.0)
		return
	var c: Dictionary = _compteurs[id]
	var monte: bool = valeur > int(c.cible)
	if valeur != int(c.cible) or maximum != int(c.max):
		c.cible = valeur
		c.max = maximum
		_secousse(c.panneau, 0.14 if monte else 0.08)
		var disque: Panel = c.pastille
		var depart := Color.WHITE if monte else danger
		var t := create_tween()
		t.tween_method(func(k: float): (disque.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = depart.lerp(accent, k), 0.0, 1.0, 0.5)


func _afficher_compteur(c: Dictionary) -> void:
	var n := roundi(float(c.affiche))
	c.valeur.text = (str(n) + " / " + str(c.max)) if int(c.max) >= 0 else str(n)


func chrono(secondes: float) -> void:
	if _chrono == null:
		_chrono = _panneau(_droite, 40, fond)
		var r := _rangee(_chrono)
		_chrono_pastille = _pastille(r, "horloge", 62, accent)
		_chrono_texte = _texte(r, "0:00", true, 48, texte)
		_apparaitre(_chrono, -4.0)
	var avant := _chrono_s
	_chrono_s = maxf(0.0, secondes)
	var s := ceili(_chrono_s)
	_chrono_texte.text = "%d:%02d" % [s / 60, s % 60]
	var urgent := _chrono_s <= 10.0
	_chrono_texte.label_settings.font_color = danger.lerp(Color.WHITE, 0.25) if urgent else texte
	var disque: Panel = _chrono_pastille.get_parent().get_child(0)
	(disque.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = danger if urgent else accent
	if urgent and ceili(avant) != s and s > 0:
		_secousse(_chrono, 0.12)


func objectif(t: String) -> void:
	if t == "":
		masquer("objectif")
		return
	if _objectif == null:
		_objectif = _panneau(_haut, 34, fond)
		var r := _rangee(_objectif)
		_pastille(r, "drapeau", 50, accent2)
		_objectif_texte = _texte(r, t, false, 30, texte)
		_limiter_objectif()
		_apparaitre(_objectif, 0.0)
		return
	if _objectif_texte.text != t:
		_objectif_texte.text = t
		_limiter_objectif()
		_secousse(_objectif, 0.1)


# L'objectif reste au milieu, assez étroit pour ne jamais cacher les compteurs ni le chrono : il passe à la ligne.
func _limiter_objectif() -> void:
	var largeur := get_viewport().get_visible_rect().size.x
	var police := _objectif_texte.label_settings.font if _objectif_texte.label_settings != null else null
	var taille := _objectif_texte.label_settings.font_size if _objectif_texte.label_settings != null else 30
	var voulue := police.get_string_size(_objectif_texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x if police != null else _objectif_texte.text.length() * taille * 0.55
	var maxi := largeur * 0.3
	if voulue > maxi:
		_objectif_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_objectif_texte.custom_minimum_size.x = maxi
	else:
		_objectif_texte.autowrap_mode = TextServer.AUTOWRAP_OFF
		_objectif_texte.custom_minimum_size.x = 0


func barre(id: String, libelle: String, fraction: float) -> void:
	if not _barres.has(id):
		var p := _panneau(_gauche, 26, fond, Vector4(22, 12, 22, 16))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		p.add_child(v)
		var l := _texte(v, libelle.to_upper(), false, 22, texte_doux)
		var piste := ProgressBar.new()
		piste.custom_minimum_size = Vector2(300, 22)
		piste.show_percentage = false
		piste.max_value = 1.0
		piste.step = 0.0
		var sf := StyleBoxFlat.new()
		sf.bg_color = Color(texte, 0.14)
		sf.set_corner_radius_all(11)
		var sr := StyleBoxFlat.new()
		sr.bg_color = accent
		sr.set_corner_radius_all(11)
		if illustre:
			sf.set_border_width_all(3); sf.border_color = encre
		piste.add_theme_stylebox_override("background", sf)
		piste.add_theme_stylebox_override("fill", sr)
		v.add_child(piste)
		_barres[id] = {"panneau": p, "texte": l, "piste": piste}
		_apparaitre(p, 4.0)
	var b: Dictionary = _barres[id]
	b.texte.text = libelle.to_upper()
	create_tween().tween_property(b.piste, "value", clampf(fraction, 0.0, 1.0), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func aide(touche: String, action: String) -> void:
	if action == "":
		if _aide != null:
			_aide.queue_free()
			_aide = null
		return
	if _aide == null:
		_aide = _panneau(_hud, 30, fond, Vector4(12, 10, 26, 10))
		_aide.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
		_aide.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_aide.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_aide.position.y -= 60
		var r := _rangee(_aide)
		_aide_cle = _panneau(r, 12, texte, Vector4(16, 4, 16, 4))
		_aide_cle.custom_minimum_size = Vector2(52, 52)
		_aide_touche = _texte(_aide_cle, "", true, 30, Color(fond, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
		_aide_touche.label_settings.outline_size = 0
		_aide_touche.label_settings.shadow_size = 0
		_aide_action = _texte(r, "", false, 28, texte)
		_apparaitre(_aide, 0.0)
	_aide_cle.visible = touche != ""
	_aide_touche.text = touche.to_upper()
	_aide_action.text = action


func masquer(id: String) -> void:
	if _compteurs.has(id):
		_compteurs[id].panneau.queue_free()
		_compteurs.erase(id)
	if _barres.has(id):
		_barres[id].panneau.queue_free()
		_barres.erase(id)
	if id == "chrono" and _chrono != null:
		_chrono.queue_free(); _chrono = null; _chrono_s = -1.0
	if id == "objectif" and _objectif != null:
		_objectif.queue_free(); _objectif = null
	if id == "aide":
		aide("", "")


func _process(delta: float) -> void:
	for c in _compteurs.values():
		if absf(float(c.affiche) - float(c.cible)) < 0.01:
			continue
		c.affiche = move_toward(float(c.affiche), float(c.cible), maxf(8.0, absf(float(c.cible) - float(c.affiche)) * 6.0) * delta)
		_afficher_compteur(c)
	if _chrono != null and _chrono_s >= 0.0 and _chrono_s <= 10.0:
		_chrono.scale = Vector2.ONE * (1.0 + 0.06 * absf(sin(Time.get_ticks_msec() / 1000.0 * 6.0)))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey).keycode
		if _titre and (k == KEY_ENTER or k == KEY_SPACE or k == KEY_KP_ENTER) and _action_titre.is_valid():
			_action_titre.call()
			get_viewport().set_input_as_handled()
		elif pause_active and not _titre and not _fin and (k == KEY_ESCAPE or k == KEY_P):
			pause(not _pause)
			get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed and (e as InputEventJoypadButton).button_index == JOY_BUTTON_START:
		if pause_active and not _titre and not _fin:
			pause(not _pause)


# ---------------------------------------------------------------- Les messages

func annonce(t: String, couleur_hex: String = "") -> void:
	var couleur := Color.html(couleur_hex) if couleur_hex.is_valid_html_color() else accent
	var l := _texte(_hud, t, true, 110, couleur, HORIZONTAL_ALIGNMENT_CENTER)
	if not illustre:
		l.label_settings.outline_size = 14
		l.label_settings.outline_color = Color(fond, 1).lerp(Color.BLACK, 0.5)
	_tenir_en_largeur(l, 0.9)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	l.position.y -= 120
	await get_tree().process_frame
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2.ONE * 0.3
	l.rotation = deg_to_rad(-8)
	var t1 := create_tween().set_parallel()
	t1.tween_property(l, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t1.tween_property(l, "rotation", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var t2 := create_tween().set_parallel()
	t2.tween_interval(1.2)
	t2.chain().tween_property(l, "modulate:a", 0.0, 0.45)
	t2.parallel().tween_property(l, "position:y", l.position.y - 70, 0.45).set_ease(Tween.EASE_OUT)
	t2.chain().tween_callback(l.queue_free)


func notifier(t: String, icone: String = "") -> void:
	# Jamais plus de 2 messages à la fois, et pas deux fois le même : sinon l'écran devient du bruit.
	_notifs = _notifs.filter(func(n): return is_instance_valid(n))
	for n in _notifs:
		if n.get_meta("texte", "") == t:
			return
	while _notifs.size() >= 2:
		var vieux: Control = _notifs.pop_front()
		vieux.queue_free()
	var p := _panneau(_droite, 30, fond_clair, Vector4(12, 8, 26, 8))
	p.set_meta("texte", t)
	_notifs.append(p)
	var r := _rangee(p)
	_pastille(r, icone if icone != "" else "etoile", 46, accent2)
	_texte(r, t, false, 26, texte)
	_apparaitre(p, -4.0)
	var tw := create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


## Rapetisse un texte d'une ligne pour qu'il tienne dans la fraction voulue de la largeur de l'écran.
func _tenir_en_largeur(l: Label, fraction: float) -> void:
	var s := l.label_settings
	if s == null or s.font == null:
		return
	var maxi := get_viewport().get_visible_rect().size.x * fraction
	var voulue := s.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x + s.outline_size * 2
	if voulue > maxi:
		var avant := s.font_size
		s.font_size = maxi(16, floori(s.font_size * maxi / voulue))
		s.outline_size = roundi(s.outline_size * float(s.font_size) / avant)


## Un texte qui passe à la ligne s'il est plus large que la fraction voulue de l'écran.
func _passer_a_la_ligne(l: Label, fraction: float) -> void:
	var s := l.label_settings
	if s == null or s.font == null:
		return
	var maxi := get_viewport().get_visible_rect().size.x * fraction
	if s.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x > maxi:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = maxi


## Attend que toutes les touches et la souris soient relâchées (au plus 0,6 s), puis 2 images de plus.
## Sinon le clic sur « Jouer » ou la touche Espace sert aussi d'action dans le jeu (ex. lancer le filet).
func _attendre_relache() -> void:
	var t0 := Time.get_ticks_msec()
	while Input.is_anything_pressed() and Time.get_ticks_msec() - t0 < 600:
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame


# ---------------------------------------------------------------- Les écrans (titre, pause, fin)

func _ouvrir_menu() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _fermer_menu() -> void:
	if not en_jeu:
		return
	get_tree().paused = false


func _ecran(opacite: float) -> Control:
	var e := ColorRect.new()
	e.color = Color(Color(fond, 1).lerp(Color.BLACK, 0.35), opacite)
	e.set_anchors_preset(Control.PRESET_FULL_RECT)
	e.mouse_filter = Control.MOUSE_FILTER_STOP
	_ecrans.add_child(e)
	e.modulate.a = 0.0
	create_tween().tween_property(e, "modulate:a", 1.0, 0.3)
	return e


func _pile(parent: Control) -> VBoxContainer:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	return v


func _bouton(parent: Node, t: String, principal: bool, clic: Callable, delai: float) -> Button:
	var b := Button.new()
	b.text = t.to_upper()
	b.custom_minimum_size = Vector2(420, 86)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	var couleur := accent if principal else fond_clair
	var normal := _boite(couleur, 22)
	var survol := _boite(couleur.lerp(Color.WHITE, 0.18), 22)
	var appui := _boite(couleur.lerp(Color.BLACK, 0.12), 22)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", appui)
	b.add_theme_stylebox_override("focus", survol)
	b.add_theme_font_override("font", police_titre)
	b.add_theme_font_size_override("font_size", roundi(40 * echelle_titre))
	var c := sur_accent if principal else texte
	for nom in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(nom, c)
	if illustre:
		b.add_theme_constant_override("outline_size", 8)
		b.add_theme_color_override("font_outline_color", encre)
	b.pressed.connect(clic)
	b.mouse_entered.connect(func(): _grossir(b, 1.07))
	b.mouse_exited.connect(func(): _grossir(b, 1.0))
	b.focus_entered.connect(func(): _grossir(b, 1.07))
	b.focus_exited.connect(func(): _grossir(b, 1.0))
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	parent.add_child(b)
	b.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(delai)
	tw.tween_property(b, "modulate:a", 1.0, 0.3)
	return b


func _grossir(b: Control, cible: float) -> void:
	create_tween().tween_property(b, "scale", Vector2.ONE * cible, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _peut_quitter() -> bool:
	return not OS.has_feature("web")


func ecran_titre(titre: String, sous_titre: String, jouer: Callable) -> void:
	_ouvrir_menu()
	_titre = true
	_hud.modulate.a = 0.0
	var e := _ecran(0.85)
	var pile := _pile(e)
	# Le titre rapetisse s'il est long, pour toujours tenir dans l'écran.
	var largeur := get_viewport().get_visible_rect().size.x
	var taille_titre := int(clampf(largeur * 0.88 / maxf(1.0, titre.length() * 0.62), 48.0, 150.0))
	var t := _texte(pile, titre, true, taille_titre, texte, HORIZONTAL_ALIGNMENT_CENTER)
	if not illustre:
		t.label_settings.outline_size = 16
		t.label_settings.outline_color = accent.lerp(Color.BLACK, 0.45)
	_tenir_en_largeur(t, 0.86)
	t.resized.connect(func(): t.pivot_offset = t.size / 2.0)
	t.scale = Vector2.ONE * 0.5
	create_tween().tween_property(t, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var flotte := create_tween().bind_node(t).set_loops()
	flotte.tween_property(t, "rotation", deg_to_rad(1.2), 1.2).set_trans(Tween.TRANS_SINE)
	flotte.tween_property(t, "rotation", deg_to_rad(-1.2), 1.2).set_trans(Tween.TRANS_SINE)
	if sous_titre != "":
		var s := _texte(pile, sous_titre, false, 36, texte_doux, HORIZONTAL_ALIGNMENT_CENTER)
		_passer_a_la_ligne(s, 0.8)
		s.modulate.a = 0.0
		create_tween().tween_property(s, "modulate:a", 1.0, 0.5).set_delay(0.3)
	var espace := Control.new()
	espace.custom_minimum_size = Vector2(0, 30)
	pile.add_child(espace)
	var lancer := func():
		if not _titre or _reprise:
			return
		_reprise = true
		_action_titre = Callable()
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := create_tween().set_parallel()
		tw.tween_property(e, "modulate:a", 0.0, 0.3)
		tw.tween_property(_hud, "modulate:a", 1.0, 0.3)
		tw.chain().tween_callback(e.queue_free)
		await _attendre_relache()
		flotte.kill()
		_reprise = false
		_titre = false
		_fermer_menu()
		if jouer.is_valid():
			jouer.call()
	_action_titre = lancer
	var b := _bouton(pile, "Jouer", true, lancer, 0.4)
	if _peut_quitter():
		_bouton(pile, "Quitter", false, func(): get_tree().quit(), 0.5)
	b.grab_focus.call_deferred()


func pause(ouverte: bool) -> void:
	if ouverte == _pause:
		return
	if ouverte:
		_ouvrir_menu()
		_pause = true
		var e := _ecran(0.65)
		_ecran_pause = e
		var c := CenterContainer.new()
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		e.add_child(c)
		var p := _panneau(c, 36, fond, Vector4(60, 46, 60, 56))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 22)
		p.add_child(v)
		_texte(v, "Pause", true, 84, texte, HORIZONTAL_ALIGNMENT_CENTER)
		var b := _bouton(v, "Reprendre", true, func(): pause(false), 0.05)
		if _recommencer.is_valid():
			_bouton(v, "Recommencer", false, func(): await pause(false); _recommencer.call(), 0.1)
		if _peut_quitter():
			_bouton(v, "Quitter", false, func(): get_tree().quit(), 0.15)
		p.scale = Vector2.ONE * 0.8
		create_tween().tween_property(p, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		b.grab_focus.call_deferred()
	else:
		if _reprise:
			return
		if _ecran_pause != null:
			_ecran_pause.queue_free()
			_ecran_pause = null
		_reprise = true
		await _attendre_relache()
		_reprise = false
		_pause = false
		_fermer_menu()


func sur_recommencer(c: Callable) -> void:
	_recommencer = c


func ecran_fin(titre: String, lignes: Array, rejouer: Callable = Callable(), voile := 0.75) -> void:
	if _pause:
		pause(false)
	_ouvrir_menu()
	_fin = true
	var e := _ecran(voile)   # voile léger : on garde la vue de fin derrière le titre
	var pile := _pile(e)
	var t := _texte(pile, titre, true, 130, accent, HORIZONTAL_ALIGNMENT_CENTER)
	if not illustre:
		t.label_settings.outline_size = 14
		t.label_settings.outline_color = Color(fond, 1).lerp(Color.BLACK, 0.5)
	_tenir_en_largeur(t, 0.86)
	t.resized.connect(func(): t.pivot_offset = t.size / 2.0)
	t.scale = Vector2.ONE * 0.3
	create_tween().tween_property(t, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not lignes.is_empty():
		var p := _panneau(pile, 30, fond, Vector4(60, 28, 60, 32))
		p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		p.add_child(v)
		for i in lignes.size():
			var l := _texte(v, str(lignes[i]), false, 38, texte, HORIZONTAL_ALIGNMENT_CENTER)
			l.modulate.a = 0.0
			create_tween().tween_property(l, "modulate:a", 1.0, 0.35).set_delay(0.5 + i * 0.25)
	var espace := Control.new()
	espace.custom_minimum_size = Vector2(0, 16)
	pile.add_child(espace)
	var action := rejouer if rejouer.is_valid() else _recommencer
	var delai := 0.6 + lignes.size() * 0.25
	var b: Button
	if action.is_valid():
		b = _bouton(pile, "Rejouer", true, func():
			if _reprise:
				return
			_reprise = true
			e.queue_free()
			await _attendre_relache()
			_reprise = false
			_fin = false
			_fermer_menu()
			action.call(), delai)
	if _peut_quitter():
		_bouton(pile, "Quitter", not action.is_valid(), func(): get_tree().quit(), delai + 0.1)
	if b != null:
		b.grab_focus.call_deferred()


# ---------------------------------------------------------------- Les icônes (dessinées par code, bords lisses)

func icone_texture(nom: String) -> Texture2D:
	nom = nom.to_lower() if nom != "" else "etoile"
	if _icones.has(nom):
		return _icones[nom]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var r := n / 2.0 - 4.0
	for y in n:
		for x in n:
			var p := Vector2((x + 0.5 - n / 2.0) / r, -(y + 0.5 - n / 2.0) / r)
			var a := clampf(0.5 - _forme(nom, p) * r, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var tex := ImageTexture.create_from_image(img)
	_icones[nom] = tex
	return tex


static func _round_box(p: Vector2, b: Vector2, r: float) -> float:
	var q := Vector2(absf(p.x) - b.x + r, absf(p.y) - b.y + r)
	return Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0.0) - r


static func _segment(p: Vector2, a: Vector2, b: Vector2, l: float) -> float:
	var pa := p - a
	var ba := b - a
	var h := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
	return (pa - ba * h).length() - l


static func _polygone(p: Vector2, v: PackedVector2Array) -> float:
	var d := (p - v[0]).length_squared()
	var s := 1.0
	var j := v.size() - 1
	for i in v.size():
		var e := v[j] - v[i]
		var w := p - v[i]
		var b := w - e * clampf(w.dot(e) / e.dot(e), 0.0, 1.0)
		d = minf(d, b.length_squared())
		var c1 := p.y >= v[i].y
		var c2 := p.y < v[j].y
		var c3 := e.x * w.y > e.y * w.x
		if (c1 and c2 and c3) or (not c1 and not c2 and not c3):
			s = -s
		j = i
	return s * sqrt(d)


static func _etoile(branches: int, r1: float, r2: float, dy: float) -> PackedVector2Array:
	var v := PackedVector2Array()
	for i in branches * 2:
		var a := PI / 2.0 + i * PI / branches
		var rr := r1 if i % 2 == 0 else r2
		v.append(Vector2(cos(a) * rr, sin(a) * rr + dy))
	return v


static var _coeur := PackedVector2Array()

static func _forme(nom: String, p: Vector2) -> float:
	var l := p.length()
	match nom:
		"etoile":
			return _polygone(p, _etoile(5, 0.95, 0.42, -0.06)) - 0.02
		"coeur":
			if _coeur.is_empty():
				for i in 72:
					var t := i / 72.0 * TAU
					_coeur.append(Vector2(16.0 * pow(sin(t), 3) / 18.0, (13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t)) / 18.0 + 0.08))
			return _polygone(p, _coeur)
		"piece":
			return maxf(l - 0.88, -(absf(l - 0.6) - 0.07))
		"horloge":
			return minf(absf(l - 0.74) - 0.13, minf(_segment(p, Vector2.ZERO, Vector2(0, 0.45), 0.09), _segment(p, Vector2.ZERO, Vector2(0.33, -0.12), 0.09)))
		"colis":
			var boite := _round_box(p - Vector2(0, -0.06), Vector2(0.8, 0.68), 0.1)
			var cadre := absf(boite + 0.08) - 0.08
			var rabat := _segment(p, Vector2(-0.72, 0.28), Vector2(0.72, 0.28), 0.07)
			var ruban := maxf(absf(p.x) - 0.13, maxf(p.y - 0.62, -(p.y - 0.28)))
			return minf(cadre, minf(rabat, ruban))
		"eclair":
			return _polygone(p, PackedVector2Array([Vector2(0.18, 0.98), Vector2(-0.62, -0.1), Vector2(-0.05, -0.1), Vector2(-0.22, -0.98), Vector2(0.62, 0.15), Vector2(0.05, 0.15)]))
		"cible":
			return minf(minf(absf(l - 0.8) - 0.1, absf(l - 0.45) - 0.1), l - 0.16)
		"drapeau":
			return minf(_segment(p, Vector2(-0.6, -0.95), Vector2(-0.6, 0.9), 0.09), _polygone(p, PackedVector2Array([Vector2(-0.55, 0.9), Vector2(0.75, 0.62), Vector2(-0.55, 0.15)])))
		"personne":
			return minf((p - Vector2(0, 0.45)).length() - 0.36, _round_box(p - Vector2(0, -0.55), Vector2(0.62, 0.38), 0.36))
		"cle":
			return minf(absf((p - Vector2(-0.45, 0.3)).length() - 0.3) - 0.12, minf(_segment(p, Vector2(-0.25, 0.1), Vector2(0.65, -0.8), 0.1), _segment(p, Vector2(0.35, -0.5), Vector2(0.55, -0.3), 0.09)))
		"maison":
			return minf(_polygone(p, PackedVector2Array([Vector2(0, 0.95), Vector2(-0.92, 0.1), Vector2(0.92, 0.1)])),
				maxf(_round_box(p - Vector2(0, -0.42), Vector2(0.65, 0.52), 0.06), -_round_box(p - Vector2(0, -0.62), Vector2(0.18, 0.32), 0.04)))
	return l - 0.7


func _reglages_ouverts() -> bool:
	var r := get_node_or_null("/root/NavigxReglages")
	return r != null and r.ouvert
