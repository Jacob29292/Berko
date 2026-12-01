extends Node
# Kit Navigx — mesure des images/seconde, aussi dans le jeu EXPORTÉ (où -s ne lance pas les outils) : main.gd l'ajoute
# quand on lance le jeu avec  -- --mesure-fps [--qualite=bas|haut]. Le joueur = le CharacterBody3D qui a « camera » (NavigxCamera).
# V-Sync coupée, l'écran-titre passé, le gardien court tout droit 10 s puis tourne en rond ; la caméra suit.
# Une mesure par seconde pendant 24 s ; on affiche la moyenne, le minimum et le 5e centile.
var t := 0.0
var mesures: Array[float] = []
var prochaine := 4.0
var j
var _photo := false
var gpu: Array[float] = []
var cpu := {"scripts": [], "physique": [], "rendu_cpu": [], "appels": [], "objets": []}


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Engine.max_fps = 0


func _touche(k: Key, bas: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.keycode = k; e.pressed = bas
	Input.parse_input_event(e)


func _process(delta: float) -> void:
	t += delta
	if t > 1.0 and j == null:
		var ui = get_tree().root.get_node_or_null("NavigxUI")
		if ui != null and ui._action_titre.is_valid():
			ui._action_titre.call()
			ui.pause_active = false
		for c in get_tree().root.find_children("*", "CharacterBody3D", true, false):
			if "camera" in c:
				j = c
		if j != null:
			j.camera.sensibilite = 0.0
	if j != null and t > 3.0:
		_touche(KEY_W, true)
		if t > 13.0:
			j.camera.lacet += delta * 0.6
	if t >= 12.0 and not _photo:
		_photo = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--capture="):
				get_viewport().get_texture().get_image().save_png(a.substr(10))
	if t >= prochaine:
		prochaine += 1.0
		mesures.append(Engine.get_frames_per_second())
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
		# Côté processeur (profilage) : temps des scripts (_process), de la physique, de la préparation du rendu.
		cpu["scripts"].append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		cpu["physique"].append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		cpu["rendu_cpu"].append(RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()))
		cpu["appels"].append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		cpu["objets"].append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	if t > 28.0:
		var tri := mesures.duplicate(); tri.sort()
		var somme := 0.0
		for m in mesures: somme += m
		print("FPS mesures : ", mesures)
		print("FPS moyenne %.0f, minimum %.0f, 5e centile %.0f (%d s, %s)" % [somme / mesures.size(), tri[0], tri[int(tri.size() * 0.05)], mesures.size(), RenderingServer.get_video_adapter_name()])
		var sg := 0.0
		for g in gpu: sg += g
		print("GPU temps de rendu moyen %.2f ms par image (sans plafond : %.0f i/s si la carte seule limitait)" % [sg / gpu.size(), 1000.0 / maxf(sg / gpu.size(), 0.01)])
		var moy := func(a: Array) -> float:
			var s := 0.0
			for v in a: s += float(v)
			return s / maxf(1.0, a.size())
		print("CPU scripts %.2f ms, physique %.2f ms, rendu (processeur) %.2f ms, appels de dessin %.0f, objets dessinés %.0f" % [moy.call(cpu["scripts"]), moy.call(cpu["physique"]), moy.call(cpu["rendu_cpu"]), moy.call(cpu["appels"]), moy.call(cpu["objets"])])
		get_tree().quit()
