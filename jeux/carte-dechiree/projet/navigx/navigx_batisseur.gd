# Kit Navigx — l'assembleur de bâtiments : lit un plan (Dictionary, souvent un .json) et pose les pièces de KitBois
# case par case, sur la grille de 2 m. Un bâtiment = un rectangle de cases, des murs par côté (plein, porte, fenêtre),
# un plancher sur pilotis, un toit, des meubles et des lumières à l'intérieur. On peut y entrer.
#
# Plan (exemple : plan/batiments/cabane.json) :
#   "cases": [3, 2]                    largeur (X) x profondeur (Z), en cases de 2 m
#   "murs": { "sud": ["plein", "porte", "fenetre"], "nord": [...], "ouest": [...], "est": [...] }
#       sud = côté +Z (le devant), nord = -Z, ouest = -X, est = +X ; une entrée par case, dans l'ordre des X ou des Z
#   "hauteur_toit": 1.6, "rehausse": 0.35     (plancher au-dessus du sol le plus haut sous la cabane)
#   "ruine": 0.6                               (abandonné : pas de toit, plafond en partie tombé, planches au sol)
#   "materiau": "pierre", "etages": 2           (murs de moellons et pignons de pierre ; un étage avec escalier)
#   "meubles": [ { "type": "table", "ou": [2.2, 2.6], "tourne": 0 }, ... ]   positions en m dans le bâtiment
#   "lumieres": [ { "ou": [3, 2.2, 2], "couleur": "ffbb77", "energie": 1.6, "portee": 7 } ]
# Convention : « jeu » a hauteur(x, z) ; s'il a aussi trouver(mots), mettre_a_la_taille(n, h) et boite(n), les
# meubles d'un type inconnu du kit et les lanternes sont pris parmi ses modèles.
#   var b := NavigxBatisseur.construire(self, plan, centre, angle)   # b.get_meta("portes") : pour NavigxCamera.portes
class_name NavigxBatisseur
extends RefCounted

const KIT := preload("res://navigx/navigx_kit_bois.gd")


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
	# Le dessous : un socle de grosses pierres sous chaque poteau (60-80 cm), de gros poteaux de 34 cm jusqu'au
	# plancher, et des lisses épaisses tout autour (le plancher ne flotte pas sur la pente).
	var rs := RandomNumberGenerator.new(); rs.seed = 4242
	var st := KIT._lot()
	for i in cases[0] + 1:
		for k in cases[1] + 1:
			var local := Vector3(i * KIT.GRILLE, 0, k * KIT.GRILLE)
			var monde := b.global_transform * local
			var sol: float = jeu.hauteur(monde.x, monde.z) - plancher_y
			var y := sol - 0.25
			var haut_pierres := minf(rs.randf_range(0.6, 0.8), -sol - 0.35)
			while y < sol + haut_pierres:
				var hp := rs.randf_range(0.22, 0.34)
				var lp := rs.randf_range(0.6, 0.85) * (1.0 - (y - sol) * 0.25)
				KitPierre._bloc(b, Vector3(lp, hp, lp * rs.randf_range(0.85, 1.1)), local + Vector3(rs.randf_range(-0.04, 0.04), y + hp / 2.0, rs.randf_range(-0.04, 0.04)), rs.randf() * TAU, KitPierre.PIERRE.darkened(rs.randf_range(0.0, 0.25)))
				y += hp - 0.02
			var h := -0.3 - y
			if h > 0.05:
				KIT.boite(st, KIT._xf(local + Vector3(0, y + h / 2.0, 0), Vector3(rs.randf_range(-0.015, 0.015), 0, rs.randf_range(-0.015, 0.015))), Vector3(0.34, h, 0.34), KIT.BOIS_FONCE, 0.04, 0.35)
	for z in [0.0, d]:
		KIT.boite(st, KIT._xf(Vector3(w / 2.0, -0.3, z)), Vector3(w + 0.5, 0.36, 0.42), KIT.BOIS_FONCE.lightened(0.04), 0.04, 0.3)
	for x in [0.0, w]:
		KIT.boite(st, KIT._xf(Vector3(x, -0.31, d / 2.0)), Vector3(0.42, 0.34, d + 0.3), KIT.BOIS_FONCE.lightened(0.02), 0.04, 0.3)
	# Le poteau du dernier coin (les autres viennent avec les murs).
	KIT.boite(st, KIT._xf(Vector3(w, (KIT.HAUTEUR + 0.15) / 2.0, d)), Vector3(0.32 + KIT.EPAISSEUR - 0.18, KIT.HAUTEUR + 0.15, KIT.EPAISSEUR + 0.14), KIT.BOIS_FONCE.lightened(0.04), 0.04, 0.3)
	KIT._fermer(b, st, "Charpente")
	# Murs.
	var sortes := {"plein": KIT.PLEIN, "porte": KIT.PORTE, "fenetre": KIT.FENETRE}
	var murs: Dictionary = plan["murs"]
	# « materiau » : "pierre" = murs de moellons (KitPierre.mur_pierre) ; « etages » : 2 = un étage (même plan de murs,
	# les portes deviennent des fenêtres), un plancher avec une trémie et un escalier le long du mur ouest.
	var pierre := str(plan.get("materiau", "bois")) == "pierre"
	var niveaux := maxi(1, int(plan.get("etages", 1)))
	var haut_total := KIT.HAUTEUR * niveaux
	for etage in niveaux:
		for cote in murs:
			var liste: Array = murs[cote]
			for i in liste.size():
				var genre := str(liste[i])
				if etage > 0 and genre == "porte":
					genre = "fenetre"
				var dehors_m: float = {"sud": 1.0, "nord": -1.0, "ouest": 1.0, "est": -1.0}[cote]
				var m: Node3D = KitPierre.mur_pierre(sortes.get(genre, KIT.PLEIN), graine, dehors_m) if pierre else KIT.mur(sortes.get(genre, KIT.PLEIN), graine, dehors_m)
				graine += 1
				match cote:
					"sud": m.position = Vector3(i * KIT.GRILLE, 0, d)
					"nord": m.position = Vector3(i * KIT.GRILLE, 0, 0)
					"ouest":
						m.position = Vector3(0, 0, i * KIT.GRILLE)
						m.rotation.y = -PI / 2.0
					"est":
						m.position = Vector3(w, 0, i * KIT.GRILLE)
						m.rotation.y = -PI / 2.0
				m.position.y += etage * KIT.HAUTEUR
				b.add_child(m)
	for etage in range(1, niveaux):
		# Le plancher de l'étage (sauf la trémie : la case ouest du milieu) et l'escalier qui y monte.
		for i in cases[0]:
			for k in cases[1]:
				if i == 0 and k == 1:
					continue
				var pe := KIT.plancher(graine); graine += 1
				pe.position = Vector3(i * KIT.GRILLE, etage * KIT.HAUTEUR, k * KIT.GRILLE)
				b.add_child(pe)
		var esc := KIT.escalier(1.4, KIT.HAUTEUR, graine)
		esc.position = Vector3(0.4, (etage - 1) * KIT.HAUTEUR, 0.75)
		b.add_child(esc)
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
			var m := KIT.mur(KIT.PORTE if k in c.get("portes", []) else KIT.PLEIN, graine, 0.0); graine += 1
			m.position = Vector3(float(c["x"]) * KIT.GRILLE, 0, k * KIT.GRILLE)
			m.rotation.y = -PI / 2.0
			b.add_child(m)
	# Le plafond : de vraies planches sous les solives, et une collision (la caméra ne monte pas dans le toit).
	var plafond := Node3D.new(); plafond.name = "Plafond"; b.add_child(plafond)
	var rp := RandomNumberGenerator.new(); rp.seed = graine
	var nb_l := int(w / 0.25)
	# « ruine » (0..1) : bâtiment abandonné, une partie du plafond est tombée (on voit le ciel), pas de toit, des
	# planches au sol. (Trou trouvé par la 2e scène test du kit : un moulin en ruine.)
	var ruine := float(plan.get("ruine", 0.0))
	var trou_c := rp.randf_range(0.3, 0.7) * w
	for i in nb_l:
		var xi := (i + 0.5) * w / nb_l
		if ruine > 0.0 and absf(xi - trou_c) < w * 0.45 * ruine:
			continue
		KIT._planche(plafond, Vector3(0.24, 0.04, d), Vector3(xi, haut_total - 0.02, d / 2.0), KIT.BOIS[rp.randi() % KIT.BOIS.size()].darkened(0.2))
	if ruine > 0.0:
		for k in int(6 * ruine) + 2:
			var pl := KIT._planche(plafond, Vector3(0.24, 0.04, rp.randf_range(1.2, d * 0.7)), Vector3(trou_c + rp.randf_range(-1.5, 1.5), 0.1 + k * 0.05, rp.randf_range(1.0, d - 1.0)), KIT.BOIS[rp.randi() % KIT.BOIS.size()].darkened(0.3))
			pl.rotation = Vector3(rp.randf_range(-0.2, 0.2), rp.randf() * TAU, rp.randf_range(-0.1, 0.1))
	var stp := KIT._lot()
	for j in int(d / KIT.GRILLE) + 1:
		# Les solives traversent les murs et sortent de 40 cm dehors (bouts visibles sous le débord du toit).
		KIT.boite(stp, KIT._xf(Vector3(w / 2.0, haut_total - 0.2, clampf(j * KIT.GRILLE, 0.3, d - 0.3)), Vector3(0, 0, rp.randf_range(-0.004, 0.004))), Vector3(w + 1.2, 0.3, 0.24), KIT.BOIS_FONCE, 0.035, 0.2)
	KIT._fermer(plafond, stp, "Solives")
	if ruine <= 0.0:
		KIT._collision(plafond, Vector3(w, 0.3, d), Vector3(w / 2.0, haut_total + 0.1, d / 2.0))
		# Toit.
		var t := KIT.toit(w, d, float(plan.get("hauteur_toit", 1.6)), graine, not pierre, pierre)   # pierre : toit d'ardoises
		t.position = Vector3(0, haut_total, 0)
		b.add_child(t)
		if pierre:
			for xg in [0.0, w]:
				var pg := KitPierre.pignon_pierre(d, float(plan.get("hauteur_toit", 1.6)) + 0.3, graine)
				pg.position = Vector3(xg, haut_total, 0)
				b.add_child(pg)
	# La cheminée de pierre, dehors contre un mur, qui monte au-dessus du faîtage.
	if plan.has("cheminee"):
		var ch: Array = plan["cheminee"]["ou"]
		var pied := b.global_transform * Vector3(ch[0], 0, ch[1])
		var y0: float = float(jeu.hauteur(pied.x, pied.z)) - plancher_y - 0.2
		var y1: float = KIT.HAUTEUR + float(plan.get("hauteur_toit", 1.6)) + 1.3
		var rc := RandomNumberGenerator.new(); rc.seed = 99
		var y := y0
		var rang := 0
		while y < y1:
			var tc := lerpf(1.15, 0.85, clampf((y - y0) / (y1 - y0), 0.0, 1.0))
			var hp := rc.randf_range(0.24, 0.36)
			for cote in 4:
				var a := cote * PI / 2.0 + (PI / 4.0 if rang % 2 == 1 else 0.0) * 0.0
				var dir := Vector3(sin(a), 0, cos(a))
				var lat := Vector3(dir.z, 0, -dir.x)
				var dec := 0.2 if (rang + cote) % 2 == 0 else -0.2
				KitPierre._bloc(b, Vector3(tc * 0.75 + rc.randf_range(-0.05, 0.08), hp, 0.34), Vector3(ch[0], y + hp / 2.0, ch[1]) + dir * (tc / 2.0 - 0.15) + lat * dec * tc * 0.3, a + rc.randf_range(-0.05, 0.05), KitPierre.PIERRE.darkened(rc.randf_range(0.0, 0.3)))
			y += hp - 0.01
			rang += 1
		# Le couronnement et le conduit.
		KitPierre._bloc(b, Vector3(1.05, 0.2, 1.05), Vector3(ch[0], y1 + 0.1, ch[1]), 0.0, KitPierre.PIERRE.darkened(0.15))
		KitPierre._bloc(b, Vector3(0.45, 0.4, 0.45), Vector3(ch[0], y1 + 0.35, ch[1]), 0.0, Color(0.12, 0.1, 0.09))
		KIT._collision(b, Vector3(1.1, y1 - y0, 1.1), Vector3(ch[0], (y0 + y1) / 2.0, ch[1]))
		b.set_meta("cheminee", Vector3(ch[0], y1 + 0.5, ch[1]))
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
				e.position = Vector3(centre + 1.1, -monte, bord + long + KIT.EPAISSEUR / 2.0 + 0.02)
			else:
				e.position = Vector3(centre - 1.1, -monte, bord - long - KIT.EPAISSEUR / 2.0 - 0.02)
			b.add_child(e)
	# Meubles et objets.
	for mb in plan.get("meubles", []):
		var n: Node3D = null
		match str(mb["type"]):
			"table": n = KIT.table(graine)
			"lit": n = KIT.lit(graine)
			"tabouret": n = KIT.tabouret(graine)
			"etagere": n = KIT.etagere(graine)
			"assiette", "chope", "carte", "bougie", "cordage", "caisse_petrole", "outils", "filet", "cire", "livre", "bouteille", "chaise", "poele", "carte_murale", "bouee", "rame", "tonneau", "marmite", "couverture", "tapis", "pots", "livres":
				n = KIT.objet(str(mb["type"]), graine)
			_:
				# Un modèle du jeu (coffre, tonneau, chaudron…) trouvé par son nom.
				var chemin: String = jeu.trouver([str(mb["type"])]) if jeu.has_method("trouver") else ""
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
		var chemin: String = jeu.trouver(["gardien", "lanterne"]) if jeu.has_method("trouver") else ""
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
