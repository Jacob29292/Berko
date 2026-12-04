extends SceneTree
# Vues fixes de près et de loin des bâtiments (outil de développement) : pour juger le volume, avant / après.
#   godot --path . --fixed-fps 30 -s res://outils/vues_volume.gd -- --dossier=C:/d/vues
# Écrit vue-01.png … vue-10.png (cabane : loin, coin, porte, débord du toit, fenêtre, dedans ;
# phare : loin, pied et porte, balcon vu d'en bas, dedans).
var n := 0
var jeu: Node3D
var dossier := "user://vues"
var cam: Camera3D
var vues: Array = []
var i_vue := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dossier="):
			dossier = a.substr(10)
	DirAccess.make_dir_recursive_absolute(dossier)
	jeu = load("res://main.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu


func _process(_d: float) -> bool:
	n += 1
	if n == 10:
		var ui = root.get_node_or_null("NavigxUI")
		if ui != null:
			if ui._action_titre.is_valid():
				ui._action_titre.call()
			ui.pause_active = false
	if n == 30:
		_preparer()
	if n < 40:
		return false
	# Une vue toutes les 8 images (le temps que les ombres se posent).
	if (n - 40) % 8 == 7:
		root.get_viewport().get_texture().get_image().save_png(dossier.path_join("vue-%02d.png" % (i_vue + 1)))
		i_vue += 1
		if i_vue >= vues.size():
			return true
	if (n - 40) % 8 == 0 and i_vue < vues.size():
		var v: Array = vues[i_vue]
		cam.global_position = v[0]
		cam.look_at(v[1], Vector3.UP)
	return false


func _preparer() -> void:
	# On écarte le gardien (il ne cache rien) et on prend une caméra libre.
	for c in root.find_children("*", "CharacterBody3D", true, false):
		if "camera" in c:
			c.global_position = Vector3(0, -200, 0)
			c.set_physics_process(false)
			c.set_process(false)
	if OS.get_cmdline_user_args().has("--phare-allume"):
		jeu.eclats = 3
		jeu.allumer_phare()
		var ui2 = root.get_node_or_null("NavigxUI")
		if ui2 != null and "pause_active" in ui2:
			ui2.pause_active = false
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.near = 0.05
	jeu.add_child(cam)
	cam.current = true
	var b: Node3D = null
	for e in jeu.get_children():
		if e.has_meta("taille") and e.get_meta("dispo_type", "") == "batiment":
			b = e
	var t := b.global_transform
	var w: float = b.get_meta("taille").x; var d: float = b.get_meta("taille").y
	var hm := KitBois.HAUTEUR
	vues.append([t * Vector3(-8.0, 6.0, -9.0), t * Vector3(w / 2.0, 2.5, d / 2.0)])   # loin, côté cheminée        # 1 loin
	vues.append([t * Vector3(w + 2.6, 1.9, d + 3.2), t * Vector3(w - 0.3, 2.2, d)])               # 2 coin
	vues.append([t * Vector3(5.6, 1.7, d + 4.0), t * Vector3(4.5, 1.6, d)])                       # 3 porte
	vues.append([t * Vector3(w + 1.4, 1.2, d + 2.2), t * Vector3(w - 0.5, hm + 0.6, d + 0.3)])    # 4 débord
	vues.append([t * Vector3(w + 3.0, 2.0, d - 4.0), t * Vector3(w, 2.0, d - 4.5)])               # 5 fenêtre (côté est)
	vues.append([t * Vector3(w - 1.2, 1.8, d - 1.2), t * Vector3(3.5, 1.5, 1.0)])                 # 6 dedans
	var c: Vector3 = jeu.phare.global_position
	var hs: float = jeu.phare.get_meta("hauteur_salle")
	vues.append([c + Vector3(20.0, 7.0, 30.0), c + Vector3(0, hs * 0.6, 0)])                      # 7 phare loin
	vues.append([c + Vector3(3.5, 1.7, 10.5), c + Vector3(0, 2.2, 5.2)])                          # 8 pied, porte
	vues.append([c + Vector3(3.0, hs - 3.5, 10.5), c + Vector3(0, hs + 0.5, 5.5)])                # 9 balcon d'en bas
	vues.append([c + Vector3(1.0, 2.0, 3.0), c + Vector3(-2.5, 3.5, -3.8)])                       # 10 dedans
	vues.append([c + Vector3(-5.5, 1.4, 6.5), c + Vector3(-3.0, 0.6, 4.6)])                       # 11 socle de près
	# Le décor du kit : quai, ruines, entrée de grotte, épave (de près, à hauteur de gardien + un peu).
	for nom in ["Quai", "Ruines", "EntreeGrotte", "Epave"]:
		var d2: Node3D = jeu.find_child(nom, false, false)
		if d2 == null:
			continue
		var ctr := d2.global_position
		if nom == "Quai":
			var q: Dictionary = jeu.plan["quai"]
			var qa := Vector3(q["depart"][0], 0, q["depart"][1]); var qb := Vector3(q["fin"][0], 0, q["fin"][1])
			ctr = qa.lerp(qb, 0.5); ctr.y = jeu.hauteur(qa.x, qa.z)
			var cq := Vector3(-(qb - qa).normalized().z, 0, (qb - qa).normalized().x)
			vues.append([ctr + cq * 9.0 + Vector3(0, 3.0, 0) - (qb - qa).normalized() * 3.0, ctr + Vector3(0, 0.3, 0)])
		elif nom == "EntreeGrotte":
			var av := d2.global_transform.basis.z
			vues.append([ctr + av * 7.0 + d2.global_transform.basis.x * 2.0 + Vector3(0, 2.2, 0), ctr + Vector3(0, 1.8, 0)])
		elif nom == "Ruines":
			vues.append([ctr + Vector3(-9.0, 3.0, 6.0), ctr + Vector3(0, 1.0, 0)])
		else:
			vues.append([ctr + Vector3(8.0, 3.5, 7.0), ctr + Vector3(0, 0.8, 0)])
	# Les falaises (semaine 2) : chaque ligne de falaise vue depuis la mer, à 16 m.
	for fa in jeu.plan["falaises"]:
		var pts: Array = fa["points"]
		var m := Vector3(pts[pts.size() / 2][0], 0, pts[pts.size() / 2][1])
		var a2 := Vector3(pts[0][0], 0, pts[0][1]); var b2 := Vector3(pts[pts.size() - 1][0], 0, pts[pts.size() - 1][1])
		var perp := Vector3(b2.z - a2.z, 0, -(b2.x - a2.x)).normalized()
		if jeu.hauteur(m.x + perp.x * 8.0, m.z + perp.z * 8.0) > jeu.hauteur(m.x - perp.x * 8.0, m.z - perp.z * 8.0):
			perp = -perp
		m.y = jeu.hauteur(m.x, m.z)
		vues.append([m + perp * 16.0 + Vector3(0, 3.0, 0), m + Vector3(0, 2.0, 0)])
	# La barque de près.
	var bq: Node3D = jeu.find_child("Barque", true, false)
	if bq != null:
		vues.append([bq.global_position + Vector3(3.5, 2.2, 3.5), bq.global_position + Vector3(0, 0.3, 0)])
	# La plage sud au bord de l'eau (mer) et la même de haut.
	var pl := Vector3(-4.0, 0, 19.0); pl.y = jeu.hauteur(pl.x, pl.z)
	vues.append([pl + Vector3(-6.0, 1.8, -5.0), pl + Vector3(3.0, 0.0, 6.0)])
	vues.append([pl + Vector3(0.0, 14.0, -8.0), pl + Vector3(0.0, 0.0, 6.0)])
	# L'île de haut (vue d'ensemble).
	vues.append([Vector3(-55, 32, 45), Vector3(0, 0, -5)])
	# La cabane à hauteur de joueur (2 m), avec ses palmiers ; et sous un palmier, vers la couronne.
	vues.append([t * Vector3(w / 2.0 + 2.0, 2.0, d + 15.0) + Vector3(0, 0, 0), t * Vector3(w / 2.0, 3.0, d / 2.0)])
	var pal: Node3D = null
	for e2 in jeu.get_children():
		if e2.has_meta("kit_vege"):
			pal = e2
			break
	if pal != null:
		var bp := pal.global_position
		vues.append([bp + Vector3(1.8, 1.6, 1.2), bp + Vector3(0.6, 9.0, 0.3)])
	# Intérieurs : la chambre de la cabane, la salle du gardien (vers les murs).
	vues.append([t * Vector3(9.0, 1.8, 7.5), t * Vector3(6.2, 1.6, 2.0)])
	vues.append([t * Vector3(1.5, 1.8, 7.5), t * Vector3(5.8, 1.8, 1.6)])
	vues.append([c + Vector3(-1.0, hs + 1.8, -1.2), c + Vector3(sin(2.3) * 4.5, hs + 1.6, cos(2.3) * 4.5)])
