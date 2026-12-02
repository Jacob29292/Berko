# La carte déchirée : on ramasse ses morceaux (E), on la déplie (M). Pas de point « vous êtes ici » (deroulement.md).
class_name CartePapier
extends CanvasLayer

signal trouve(numero: int)
var trouves := {}
var ouverte := false
var joueur: NavigxJoueur
var _feuille: Control
var _img := {}
var _fond: ColorRect
var _ecrit: Label
var _figeait := false


func _ready() -> void:
	layer = 3
	_fond = ColorRect.new(); _fond.color = Color(0.05, 0.035, 0.02, 0.62); _fond.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_fond)
	_feuille = Control.new(); add_child(_feuille)
	for k in range(1, 5):
		var t := TextureRect.new(); t.texture = load("res://carte/carte_morceau_%d.png" % k)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_SCALE
		t.visible = false; _feuille.add_child(t); _img[k] = t
	_ecrit = Label.new(); _ecrit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ecrit.add_theme_font_size_override("font_size", 24); _ecrit.add_theme_color_override("font_color", Color(0.93, 0.86, 0.7)); add_child(_ecrit)
	visible = false


func _placer() -> void:
	var v := get_viewport().get_visible_rect().size
	var h := v.y * 0.82; var s := Vector2(h * 4.0 / 3.0, h)
	if s.x > v.x * 0.92: s = Vector2(v.x * 0.92, v.x * 0.92 * 0.75)
	_feuille.position = (v - s) / 2.0 - Vector2(0, v.y * 0.03); _feuille.size = s
	for k in _img: _img[k].size = s
	_ecrit.position = Vector2(0, _feuille.position.y + s.y + 6); _ecrit.size = Vector2(v.x, 30)


func prendre(numero: int) -> void:
	if trouves.has(numero): return
	trouves[numero] = true
	trouve.emit(numero)
	ouvrir(true)
	var t: TextureRect = _img[numero]
	t.modulate.a = 0.0; t.position = Vector2(0, 46); t.rotation = 0.06
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "modulate:a", 1.0, 0.9); tw.tween_property(t, "position", Vector2.ZERO, 1.2); tw.tween_property(t, "rotation", 0.0, 1.2)


func ouvrir(o: bool) -> void:
	if trouves.is_empty(): o = false
	if o == ouverte: return
	ouverte = o; visible = o
	if o:
		_placer()
		for k in _img: _img[k].visible = trouves.has(k)
		_ecrit.text = "%d morceau%s sur 4     M replier" % [trouves.size(), "x" if trouves.size() > 1 else ""]
	if joueur != null and is_instance_valid(joueur):
		if o:
			_figeait = joueur.is_physics_processing()
			joueur.set_physics_process(false); joueur.velocity = Vector3.ZERO
		elif _figeait: joueur.set_physics_process(true)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_M:
		ouvrir(not ouverte); get_viewport().set_input_as_handled()


## Le morceau posé dans le monde : le papier déchiré lui-même.
static func habiller(mi: MeshInstance3D, numero: int) -> void:
	var tex := load("res://carte/carte_morceau_%d.png" % numero) as Texture2D
	var zone: Rect2 = [Rect2(546, 736, 845, 800), Rect2(1318, 0, 730, 1536), Rect2(0, 0, 674, 1536), Rect2(262, 0, 1716, 879)][numero - 1]
	var pl := PlaneMesh.new(); var h := 0.36 if zone.size.x < zone.size.y * 1.3 else 0.22
	pl.size = Vector2(h * zone.size.x / zone.size.y, h); pl.center_offset = Vector3(0, 0.013, 0)
	if pl.size.x > 0.4: pl.size *= 0.4 / pl.size.x
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode cull_disabled, specular_disabled; uniform sampler2D t : source_color, filter_linear_mipmap_anisotropic; uniform vec4 z; void fragment() { vec4 c = texture(t, z.xy + UV * z.zw); ALBEDO = c.rgb; ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.5; ROUGHNESS = 1.0; }"
	var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("t", tex)
	m.set_shader_parameter("z", Vector4(zone.position.x / 2048.0, zone.position.y / 1536.0, zone.size.x / 2048.0, zone.size.y / 1536.0))
	mi.mesh = pl; mi.material_override = m; mi.set_meta("navigx_garder", true)
