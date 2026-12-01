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
	b.set_meta("taille", Vector2(w, d))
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
	# Par chaque fenêtre : un peu de clair de lune bleuté qui entre (dedans) et une lueur chaude qui sort (dehors).
	for cote in murs:
		var liste: Array = murs[cote]
		for i in liste.size():
			if liste[i] != "fenetre":
				continue
			var centre := Vector3.ZERO; var dehors := Vector3.ZERO
			match cote:
				"sud": centre = Vector3(i * KIT.GRILLE + 1.0, 1.4, d); dehors = Vector3(0, 0, 1)
				"nord": centre = Vector3(i * KIT.GRILLE + 1.0, 1.4, 0); dehors = Vector3(0, 0, -1)
				"ouest": centre = Vector3(0, 1.4, i * KIT.GRILLE + 1.0); dehors = Vector3(-1, 0, 0)
				"est": centre = Vector3(w, 1.4, i * KIT.GRILLE + 1.0); dehors = Vector3(1, 0, 0)
			var lune := OmniLight3D.new()
			lune.light_color = Color(0.55, 0.68, 1.0); lune.light_energy = 1.3; lune.omni_range = 4.5; lune.shadow_enabled = false
			lune.position = centre - dehors * 0.6
			b.add_child(lune)
			var lueur := OmniLight3D.new()
			lueur.light_color = Color(1.0, 0.7, 0.4); lueur.light_energy = 0.9; lueur.omni_range = 3.5; lueur.omni_attenuation = 1.6
			lueur.position = centre + dehors * 0.7
			b.add_child(lueur)
	# Cloisons intérieures (deux pièces) : un mur le long de Z à x = cloison.x cases, avec une porte.
	for c in plan.get("cloisons", []):
		for k in cases[1]:
			var m := KIT.mur(KIT.PORTE if k in c.get("portes", []) else KIT.PLEIN, graine); graine += 1
			m.position = Vector3(float(c["x"]) * KIT.GRILLE, 0, k * KIT.GRILLE)
			m.rotation.y = -PI / 2.0
			b.add_child(m)
	# Le plafond : de vraies planches sous les solives, et une collision (la caméra ne monte pas dans le toit).
	var plafond := Node3D.new(); plafond.name = "Plafond"; b.add_child(plafond)
	var rp := RandomNumberGenerator.new(); rp.seed = graine
	var nb_l := int(w / 0.25)
	for i in nb_l:
		KIT._planche(plafond, Vector3(0.24, 0.04, d), Vector3((i + 0.5) * w / nb_l, KIT.HAUTEUR - 0.02, d / 2.0), KIT.BOIS[rp.randi() % KIT.BOIS.size()].darkened(0.2))
	for j in int(d / KIT.GRILLE) + 1:
		KIT._planche(plafond, Vector3(w, 0.22, 0.18), Vector3(w / 2.0, KIT.HAUTEUR - 0.15, j * KIT.GRILLE), KIT.BOIS_FONCE)
	KIT._collision(plafond, Vector3(w, 0.3, d), Vector3(w / 2.0, KIT.HAUTEUR + 0.1, d / 2.0))
	# Toit.
	var t := KIT.toit(w, d, float(plan.get("hauteur_toit", 1.6)), graine)
	t.position = Vector3(0, KIT.HAUTEUR, 0)
	b.add_child(t)
	# Marches devant chaque porte (2,2 m de large) : elles descendent jusqu'au vrai sol au pied de la porte.
	for cote in murs:
		var liste: Array = murs[cote]
		for i in liste.size():
			if liste[i] != "porte" or (cote != "sud" and cote != "nord"):
				continue
			var sens := 1.0 if cote == "sud" else -1.0
			var bord := d if cote == "sud" else 0.0
			var centre := i * KIT.GRILLE + KIT.GRILLE / 2.0
			var pied := b.global_transform * Vector3(centre, 0, bord + sens * 1.6)
			var monte := maxf(0.25, plancher_y - float(jeu.hauteur(pied.x, pied.z)) + 0.05)
			var e := KIT.escalier(2.2, monte, graine)
			var long := int(monte / 0.2) * 0.28
			if cote == "sud":
				e.rotation.y = PI
				e.position = Vector3(centre + 1.1, -monte, bord + long + 0.05)
			else:
				e.position = Vector3(centre - 1.1, -monte, bord - long - 0.05)
			b.add_child(e)
	# Meubles et objets.
	for mb in plan.get("meubles", []):
		var n: Node3D = null
		match str(mb["type"]):
			"table": n = KIT.table(graine)
			"lit": n = KIT.lit(graine)
			"tabouret": n = KIT.tabouret(graine)
			"etagere": n = KIT.etagere(graine)
			"assiette", "chope", "carte", "bougie", "cordage", "caisse_petrole", "outils", "filet", "cire", "livre", "bouteille", "chaise", "poele":
				n = KIT.objet(str(mb["type"]), graine)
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
		# « y » : posé sur un meuble (table : 0,8 m) ou accroché au mur.
		n.position = Vector3(mb["ou"][0], float(mb.get("y", 0.0)), mb["ou"][1])
		n.rotation.y = float(mb.get("tourne", 0.0))
		n.set_meta("meuble", str(mb["type"]))
	# Une lumière d'ambiance douce et chaude au plafond (on voit la pièce sans perdre le contraste des lanternes).
	var amb := OmniLight3D.new()
	amb.light_color = Color(1.0, 0.78, 0.55); amb.light_energy = 1.4; amb.omni_range = maxf(w, d) * 0.8
	amb.omni_attenuation = 0.6; amb.shadow_enabled = false
	amb.position = Vector3(w / 2.0, KIT.HAUTEUR - 0.6, d / 2.0)
	b.add_child(amb)
	# Les portes (pour la caméra : elle se rapproche en douceur quand le gardien en approche).
	var portes := []
	for cote in murs:
		var liste2: Array = murs[cote]
		for i in liste2.size():
			if liste2[i] == "porte":
				match cote:
					"sud": portes.append(b.global_transform * Vector3(i * KIT.GRILLE + KIT.GRILLE / 2.0, 0, d))
					"nord": portes.append(b.global_transform * Vector3(i * KIT.GRILLE + KIT.GRILLE / 2.0, 0, 0))
	for c in plan.get("cloisons", []):
		for k in c.get("portes", []):
			portes.append(b.global_transform * Vector3(float(c["x"]) * KIT.GRILLE, 0, k * KIT.GRILLE + KIT.GRILLE / 2.0))
	b.set_meta("portes", portes)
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
