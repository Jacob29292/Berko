# L'assembleur de bâtiments : lit un plan JSON (res://plan/batiments/*.json) et pose les pièces du kit (kit_bois.gd)
# case par case, sur la grille de 2 m. Un bâtiment = un rectangle de cases, des murs par côté (plein, porte, fenêtre),
# un plancher sur pilotis, un toit, des meubles et des lumières à l'intérieur. On peut y entrer.
#
# Plan (exemple : plan/batiments/cabane.json) :
#   "cases": [3, 2]                    largeur (X) x profondeur (Z), en cases de 2 m
#   "murs": { "sud": ["plein", "porte", "fenetre"], "nord": [...], "ouest": [...], "est": [...] }
#       sud = côté +Z (le devant), nord = -Z, ouest = -X, est = +X ; une entrée par case, dans l'ordre des X ou des Z
#   "hauteur_toit": 1.6, "rehausse": 0.35     (plancher au-dessus du sol le plus haut sous la cabane)
#   "meubles": [ { "type": "table", "ou": [2.2, 2.6], "tourne": 0 }, ... ]   positions en m dans le bâtiment
#   "lumieres": [ { "ou": [3, 2.2, 2], "couleur": "ffbb77", "energie": 1.6, "portee": 7 } ]
class_name Batisseur
extends RefCounted

const KIT := preload("res://scripts/kit_bois.gd")


static func construire(jeu: Node3D, plan: Dictionary, ou: Vector3, tourne: float) -> Node3D:
	var b := Node3D.new()
	b.name = str(plan.get("nom", "Batiment"))
	jeu.add_child(b)
	var cases: Array = plan["cases"]
	var w: float = cases[0] * KIT.GRILLE
	var d: float = cases[1] * KIT.GRILLE
	# Le bâtiment est centré sur « ou » ; on cherche le sol le plus haut sous lui pour poser le plancher.
	var base := Basis(Vector3.UP, tourne)
	var haut := -INF
	for i in 5:
		for k in 5:
			var p := ou + base * Vector3(-w / 2.0 + w * i / 4.0, 0, -d / 2.0 + d * k / 4.0)
			haut = maxf(haut, float(jeu.hauteur(p.x, p.z)))
	var plancher_y := haut + float(plan.get("rehausse", 0.35))
	b.global_transform = Transform3D(base, Vector3(ou.x, plancher_y, ou.z) + base * Vector3(-w / 2.0, 0, -d / 2.0))
	var graine := 1
	# Plancher, case par case.
	for i in cases[0]:
		for k in cases[1]:
			var pl := KIT.plancher(graine); graine += 1
			pl.position = Vector3(i * KIT.GRILLE, 0, k * KIT.GRILLE)
			b.add_child(pl)
	# Pilotis jusqu'au sol (le plancher ne flotte pas sur la pente).
	for i in cases[0] + 1:
		for k in cases[1] + 1:
			var local := Vector3(i * KIT.GRILLE, 0, k * KIT.GRILLE)
			var monde := b.global_transform * local
			var bas: float = jeu.hauteur(monde.x, monde.z) - 0.3
			var h: float = plancher_y - bas
			var poteau := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.22, h, 0.22)
			poteau.mesh = bm; poteau.material_override = KIT._mat(KIT.BOIS_FONCE)
			poteau.position = local + Vector3(0, -h / 2.0, 0)
			b.add_child(poteau)
	# Murs.
	var sortes := {"plein": KIT.PLEIN, "porte": KIT.PORTE, "fenetre": KIT.FENETRE}
	var murs: Dictionary = plan["murs"]
	for cote in murs:
		var liste: Array = murs[cote]
		for i in liste.size():
			var m := KIT.mur(sortes.get(liste[i], KIT.PLEIN), graine); graine += 1
			match cote:
				"sud": m.position = Vector3(i * KIT.GRILLE, 0, d)
				"nord": m.position = Vector3(i * KIT.GRILLE, 0, 0)
				"ouest":
					m.position = Vector3(0, 0, i * KIT.GRILLE)
					m.rotation.y = -PI / 2.0
				"est":
					m.position = Vector3(w, 0, i * KIT.GRILLE)
					m.rotation.y = -PI / 2.0
			b.add_child(m)
	# Toit.
	var t := KIT.toit(w, d, float(plan.get("hauteur_toit", 1.6)), graine)
	t.position = Vector3(0, KIT.HAUTEUR, 0)
	b.add_child(t)
	# Marches devant chaque porte (du sol au plancher).
	for cote in murs:
		var liste: Array = murs[cote]
		for i in liste.size():
			if liste[i] != "porte":
				continue
			var e := KIT.escalier(1.1, float(plan.get("rehausse", 0.35)) + 0.3, graine)
			var centre := 0.0
			match cote:
				"sud":
					e.position = Vector3(i * KIT.GRILLE + 0.45, -float(plan.get("rehausse", 0.35)) - 0.3, d + 0.12 + 0.6)
					e.rotation.y = PI
					e.position.x += 1.1
				"nord":
					e.position = Vector3(i * KIT.GRILLE + 0.45, -float(plan.get("rehausse", 0.35)) - 0.3, -0.12 - 0.6)
			b.add_child(e)
	# Meubles et objets.
	for mb in plan.get("meubles", []):
		var n: Node3D = null
		match str(mb["type"]):
			"table": n = KIT.table(graine)
			"lit": n = KIT.lit(graine)
			"tabouret": n = KIT.tabouret(graine)
			"etagere": n = KIT.etagere(graine)
			_:
				# Un modèle du jeu (coffre, tonneau, chaudron…) trouvé par son nom.
				var chemin: String = jeu.trouver([str(mb["type"])])
				if chemin != "":
					n = (load(chemin) as PackedScene).instantiate()
					b.add_child(n)
					jeu.mettre_a_la_taille(n, float(mb.get("hauteur", 0.8)))
					var bas: float = jeu.boite(n).position.y * n.scale.y
					n.position = Vector3(mb["ou"][0], -bas, mb["ou"][1])
					n.rotation.y = float(mb.get("tourne", 0.0))
					n.set_meta("meuble", str(mb["type"]))
					continue
		graine += 1
		if n == null:
			continue
		b.add_child(n)
		n.position = Vector3(mb["ou"][0], 0, mb["ou"][1])
		n.rotation.y = float(mb.get("tourne", 0.0))
		n.set_meta("meuble", str(mb["type"]))
	# Lumières (lanterne au plafond…).
	for l in plan.get("lumieres", []):
		var o := OmniLight3D.new()
		o.light_color = Color(str(l.get("couleur", "ffbb77")))
		o.light_energy = float(l.get("energie", 1.5))
		o.omni_range = float(l.get("portee", 6.0))
		o.omni_attenuation = 1.4
		o.shadow_enabled = false
		o.position = Vector3(l["ou"][0], l["ou"][1], l["ou"][2])
		b.add_child(o)
		var chemin: String = jeu.trouver(["gardien", "lanterne"])
		if chemin != "" and l.get("lanterne", true):
			var lan := (load(chemin) as PackedScene).instantiate() as Node3D
			b.add_child(lan)
			jeu.mettre_a_la_taille(lan, 0.4)
			lan.position = o.position + Vector3(0, -0.15, 0)
			# La corde qui la tient au plafond.
			var corde := MeshInstance3D.new(); var cm := BoxMesh.new(); cm.size = Vector3(0.02, KIT.HAUTEUR - o.position.y, 0.02)
			corde.mesh = cm; corde.material_override = KIT._mat(Color(0.3, 0.25, 0.18))
			corde.position = Vector3(o.position.x, (KIT.HAUTEUR + o.position.y) / 2.0 + 0.1, o.position.z)
			b.add_child(corde)
	return b
