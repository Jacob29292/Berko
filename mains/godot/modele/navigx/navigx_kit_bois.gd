# Kit Navigx — le bois construit en code (planches, murs à poteaux, planchers, toits, escaliers, meubles) dans un
# SurfaceTool, avec le shader peint (navigx_peint.gdshader : arêtes usées, creux sombres, veinage, nœuds, cernes).
# Venu de « L'île du phare » (déc. 2026). Utilisé par les autres navigx_kit_*.
# Le kit de construction en bois de l'île : des pièces sur une grille de 3 m, comme un kit modulaire de studio.
# Tout est en VOLUME (règle de Jacob : « jamais de bâtiments en papier ») :
#   - murs à double paroi de 40 cm (planches dehors ET dedans), embrasures profondes aux portes et fenêtres ;
#   - poteaux de 30 cm, sablières et lisses qui dépassent, contreventements, cadres épais avec linteau et appui, volets ;
#   - toit avec 80 cm de débord, rive épaisse, bardeaux en rangées qui se chevauchent, chevrons apparents, faîtage ;
#   - rien de droit : planches de largeurs et d'épaisseurs différentes, un peu penchées, arêtes biseautées, et chaque
#     planche plus sombre vers le bas (ombre peinte aux jonctions, comme une occlusion ambiante).
# Les pièces d'un même élément sont fusionnées en un seul maillage (couleurs par sommet) : beaucoup de détail, peu
# d'objets à dessiner.
#
#   add_child(KitBois.mur(KitBois.PORTE, graine, 1.0))   # un pan de 3 m avec une porte, posé sur X ; dehors vers +Z
#   add_child(KitBois.plancher())                        # 3 x 3 m
#   add_child(KitBois.toit(12.0, 9.0, 2.6))              # un toit à deux pans sur 12 x 9 m
#   add_child(KitBois.escalier(2.2, 1.0))                # un escalier droit
class_name KitBois
extends RefCounted

# Échelle « 3e personne » (studio) : environ 1,5 fois le vrai : la caméra a de la place derrière le gardien.
const GRILLE := 3.0          # m : la taille d'une case
const HAUTEUR := 3.8         # m : hauteur d'un mur (plafond)
const PORTE_H := 3.0         # m : hauteur d'une porte (2 m de large)
const EPAISSEUR := 0.4       # m : un mur à double paroi
const DEBORD := 0.8          # m : le débord du toit
const PLEIN := 0
const PORTE := 1
const FENETRE := 2

const BOIS := [Color(0.46, 0.34, 0.24), Color(0.4, 0.3, 0.22), Color(0.5, 0.38, 0.28), Color(0.36, 0.27, 0.2)]   # dedans : moins saturé (sous les lanternes, sinon tout vire à l'orange)
const BOIS_FONCE := Color(0.22, 0.13, 0.07)   # la structure (poteaux, cadres, poutres) : nettement plus foncée que le remplissage
# Le bois du dehors, délavé par le sel et le soleil : plus clair, un peu gris.
const BOIS_DEHORS := [Color(0.6, 0.43, 0.28), Color(0.53, 0.38, 0.25), Color(0.66, 0.5, 0.33), Color(0.57, 0.43, 0.3), Color(0.58, 0.4, 0.26)]
# Quelques planches remplacées, plus claires et plus jaunes (1 sur 9 environ).
const BOIS_NEUF := Color(0.8, 0.62, 0.38)
# Les meubles d'une autre essence que les murs (revue DA 3 : tout était du même brun) : noyer sombre, bois de miel.
const BOIS_NOYER := [Color(0.3, 0.19, 0.13), Color(0.27, 0.17, 0.12), Color(0.33, 0.21, 0.14), Color(0.29, 0.18, 0.12)]
const BOIS_MIEL := [Color(0.62, 0.45, 0.25), Color(0.58, 0.41, 0.22), Color(0.66, 0.48, 0.27), Color(0.6, 0.43, 0.24)]

static var _mats := {}
static var _mat_lot: ShaderMaterial
static var _boites := {}


static func _mat(c: Color) -> StandardMaterial3D:
	var cle := c.to_html()
	if not _mats.has(cle):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.95
		_mats[cle] = m
	return _mats[cle]


## Le matériau des maillages fusionnés : la couleur vient des sommets.
static func mat_lot() -> ShaderMaterial:
	if _mat_lot == null:
		_mat_lot = mat_peint(Color.WHITE, 1.0, 0.0)
	return _mat_lot


## Le matériau « peint » commun (navigx/navigx_peint.gdshader) : bords éclaircis, creux assombris, pinceau, veinage, mousse.
static var _peints := {}
static func mat_peint(c: Color, veinage := 1.0, mousse := 0.0) -> ShaderMaterial:
	var cle := "%s_%.1f_%.1f" % [c.to_html(), veinage, mousse]
	if not _peints.has(cle):
		var m := ShaderMaterial.new()
		m.shader = load("res://navigx/navigx_peint.gdshader")
		m.set_shader_parameter("couleur", c)
		m.set_shader_parameter("veinage", veinage)
		m.set_shader_parameter("mousse", mousse)
		_peints[cle] = m
	return _peints[cle]


## Ajoute une boîte aux arêtes biseautées (chanfrein en m) à un SurfaceTool, avec sa couleur par sommet.
## La couleur s'assombrit vers le bas de la boîte (ombre peinte aux jonctions avec le sol et les autres pièces).
static func boite(st: SurfaceTool, xf: Transform3D, taille: Vector3, c: Color, chanfrein := 0.02, ombre := 0.22) -> void:
	var h := taille / 2.0
	var ch := minf(chanfrein, minf(h.x, minf(h.y, h.z)) * 0.6)
	var pt := func(s: Vector3, plein: int) -> Vector3:
		return Vector3(s.x * (h.x if plein == 0 else h.x - ch), s.y * (h.y if plein == 1 else h.y - ch), s.z * (h.z if plein == 2 else h.z - ch))
	var ar := [0.0]          # 1 sur les arêtes biseautées (le shader peint les éclaircit : usure)
	# Le fil du bois (2e passe, détail de près) : UV = (le long de la pièce, en travers), UV2 = (graine de la pièce, sorte)
	# sorte 1 = face en long (veinage, nœuds), 2 = bout de la pièce (cernes). Le shader peint s'en sert.
	var long_ax := 0
	if taille.y > taille[long_ax]: long_ax = 1
	if taille.z > taille[long_ax]: long_ax = 2
	var graine := fposmod(sin(xf.origin.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453, 1.0)
	# Une pièce trapue (bloc, cube) n'a ni nœud ni cernes : seulement un fil discret (sorte 3).
	var autres := maxf(taille[(long_ax + 1) % 3], taille[(long_ax + 2) % 3])
	var trapue := taille[long_ax] < autres * 2.2
	var tri := func(a: Vector3, b: Vector3, d: Vector3) -> void:
		var nrm := (b - a).cross(d - a)
		if nrm.length_squared() < 1e-12:
			return
		nrm = nrm.normalized()
		if nrm.dot((a + b + d) / 3.0) < 0.0:
			var t := b; b = d; d = t
			nrm = -nrm
		var nm := (xf.basis * nrm).normalized()
		var an := nrm.abs()
		var n_ax := 0 if (an.x >= an.y and an.x >= an.z) else (1 if an.y >= an.z else 2)
		var o1 := (long_ax + 1) % 3; var o2 := (long_ax + 2) % 3
		for v in [a, d, b]:   # sens horaire vu de dehors (face avant pour Godot)
			if trapue:
				st.set_uv(Vector2(v[long_ax], v[o2] if n_ax != o2 else v[o1])); st.set_uv2(Vector2(graine, 3.0))
			elif n_ax == long_ax:
				st.set_uv(Vector2(v[o1], v[o2])); st.set_uv2(Vector2(graine, 2.0))
			else:
				st.set_uv(Vector2(v[long_ax], v[o2] if n_ax == o1 else v[o1])); st.set_uv2(Vector2(graine, 1.0))
			var bas := 1.0 - clampf((v.y + h.y) / maxf(taille.y, 0.001), 0.0, 1.0)
			var f := 1.0 - ombre * bas
			# En bas, l'ombre tire vers le brun (terre et humidité au pied des pièces).
			st.set_color(Color(c.r * f, c.g * f * (1.0 - 0.08 * bas * ombre * 3.0), c.b * f * (1.0 - 0.15 * bas * ombre * 3.0), ar[0]))
			st.set_normal(nm)
			st.add_vertex(xf * v)
	var quad := func(a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
		tri.call(a, b, d); tri.call(a, d, e)
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var q := []
			for u in [-1.0, 1.0]:
				for v in [-1.0, 1.0]:
					var s3 := Vector3.ZERO; s3[ax] = sg
					s3[(ax + 1) % 3] = u; s3[(ax + 2) % 3] = v
					q.append(pt.call(s3, ax))
			quad.call(q[0], q[1], q[3], q[2])
	if ch <= 0.0005:
		return
	ar[0] = 1.0
	for ax in 3:
		var o1 := (ax + 1) % 3; var o2 := (ax + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var q := []
				for sl in [-1.0, 1.0]:
					var a3 := Vector3.ZERO; a3[ax] = sl; a3[o1] = s1; a3[o2] = s2
					q.append(pt.call(a3, o1))
					q.append(pt.call(a3, o2))
				quad.call(q[0], q[1], q[3], q[2])
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				tri.call(pt.call(s, 0), pt.call(s, 1), pt.call(s, 2))


static func _xf(ou: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), ou)


static func _lot() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO)   # le format porte le fil du bois (voir boite)
	return st


static func _fermer(parent: Node3D, st: SurfaceTool, nom := "Lot") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = st.commit()
	mi.material_override = mat_lot()
	parent.add_child(mi)
	return mi


## Une planche seule (meubles, objets) : une boîte biseautée avec son matériau.
static func _planche(parent: Node3D, taille: Vector3, ou: Vector3, couleur: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var cle := "%d_%d_%d" % [roundi(taille.x * 200.0), roundi(taille.y * 200.0), roundi(taille.z * 200.0)]
	if not _boites.has(cle):
		var st := _lot()
		boite(st, Transform3D.IDENTITY, taille, Color.WHITE, 0.015, 0.18)
		var m := st.commit()
		_boites[cle] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _boites[cle]
	mi.material_override = mat_peint(couleur, 1.0, 0.0)
	mi.position = ou
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _collision(parent: Node3D, taille: Vector3, ou: Vector3) -> void:
	var c := StaticBody3D.new()
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = taille
	f.shape = b
	c.position = ou
	c.add_child(f)
	parent.add_child(c)


static func _hasard(graine: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = graine
	return r


## Une rangée de planches verticales de x0 à x1, de y0 à y1, sur une face (z = centre de la planche, sens = côté).
static func _planches(st: SurfaceTool, r: RandomNumberGenerator, x0: float, x1: float, y0: float, y1: float, z: float, sens: float, teintes: Array) -> void:
	var x := x0
	while x < x1 - 0.04:
		var l := minf(r.randf_range(0.17, 0.32), x1 - x)
		if x1 - (x + l) < 0.1:
			l = x1 - x
		var t := r.randf_range(0.045, 0.07)
		var c: Color = teintes[r.randi() % teintes.size()]
		c = c.darkened(r.randf_range(-0.03, 0.07))
		if teintes == BOIS_DEHORS and r.randf() < 0.11:
			c = c.lerp(BOIS_NEUF, 0.5)
		var bas := y0 + r.randf_range(-0.03, 0.02); var haut := y1 + r.randf_range(-0.03, 0.03)
		boite(st, _xf(Vector3(x + l / 2.0, (bas + haut) / 2.0, z + sens * (r.randf_range(0.0, 0.018) - t / 2.0)), Vector3(r.randf_range(-0.01, 0.01), 0, r.randf_range(-0.012, 0.012))),
			Vector3(l - 0.018, haut - bas, t), c, 0.018, 0.42 if teintes == BOIS_DEHORS else 0.3)
		x += l


## Un pan de mur de GRILLE m le long de X (de 0 à GRILLE), à double paroi, centré sur z = 0.
## sorte : PLEIN, PORTE (2 m x 3 m) ou FENETRE (1,4 x 1,2 m). dehors : +1 si le dehors est vers +Z, -1 vers -Z,
## 0 pour une cloison (deux faces intérieures, sans volets).
static func mur(sorte := PLEIN, graine := 0, dehors := 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = ["Mur", "MurPorte", "MurFenetre"][sorte]
	var r := _hasard(graine * 7919 + sorte)
	var st := _lot()
	var e := EPAISSEUR
	var porte := Vector2(0.5, 2.5)
	var fen_x := Vector2(0.8, 2.2); var fen_y := Vector2(1.3, 2.5)
	# Les deux parois.
	for f in [1.0, -1.0]:
		var ext: bool = dehors != 0.0 and f == dehors
		var teintes: Array = BOIS_DEHORS if ext else BOIS
		var z: float = f * e / 2.0
		match sorte:
			PORTE:
				_planches(st, r, 0.0, porte.x, 0.0, HAUTEUR, z, f, teintes)
				_planches(st, r, porte.y, GRILLE, 0.0, HAUTEUR, z, f, teintes)
				_planches(st, r, porte.x, porte.y, PORTE_H, HAUTEUR, z, f, teintes)
			FENETRE:
				_planches(st, r, 0.0, fen_x.x, 0.0, HAUTEUR, z, f, teintes)
				_planches(st, r, fen_x.y, GRILLE, 0.0, HAUTEUR, z, f, teintes)
				_planches(st, r, fen_x.x, fen_x.y, 0.0, fen_y.x, z, f, teintes)
				_planches(st, r, fen_x.x, fen_x.y, fen_y.y, HAUTEUR, z, f, teintes)
			_:
				_planches(st, r, 0.0, GRILLE, 0.0, HAUTEUR, z, f, teintes)
		# Lisse basse épaisse en bas de chaque face (plinthe dedans).
		boite(st, _xf(Vector3(GRILLE / 2.0, 0.16 if ext else 0.1, f * (e / 2.0 + 0.04)), Vector3(0, 0, r.randf_range(-0.006, 0.006))),
			Vector3(GRILLE + 0.02, 0.32 if ext else 0.2, 0.09), BOIS_FONCE.lightened(0.05), 0.025, 0.3)
	# Sablière : la grosse poutre du haut, plus large que le mur (elle dépasse des deux côtés).
	boite(st, _xf(Vector3(GRILLE / 2.0, HAUTEUR - 0.1, 0), Vector3(0, 0, r.randf_range(-0.005, 0.005))), Vector3(GRILLE + 0.02, 0.3, e + 0.16), BOIS_FONCE, 0.035, 0.25)
	# Poteau d'angle / de jonction, 30 cm, qui dépasse des deux faces.
	boite(st, _xf(Vector3(0.0, (HAUTEUR + 0.15) / 2.0, 0), Vector3(r.randf_range(-0.008, 0.008), 0, r.randf_range(-0.008, 0.008))), Vector3(0.32, HAUTEUR + 0.15, e + 0.14), BOIS_FONCE.lightened(0.04), 0.04, 0.3)
	match sorte:
		PORTE:
			# Embrasure : l'épaisseur du mur habillée de planches.
			for x in [porte.x + 0.03, porte.y - 0.03]:
				boite(st, _xf(Vector3(x, PORTE_H / 2.0, 0)), Vector3(0.06, PORTE_H, e + 0.02), BOIS[1], 0.01, 0.25)
			boite(st, _xf(Vector3(GRILLE / 2.0, PORTE_H - 0.03, 0)), Vector3(porte.y - porte.x, 0.06, e + 0.02), BOIS[3], 0.01, 0.0)
			# Cadre en relief sur les deux faces ; linteau épais dehors.
			for f in [1.0, -1.0]:
				var ext: bool = dehors != 0.0 and f == dehors
				var saillie := 0.16 if ext else 0.1
				for x in [porte.x - 0.09, porte.y + 0.09]:
					boite(st, _xf(Vector3(x, (PORTE_H + 0.1) / 2.0, f * (e / 2.0 + saillie / 2.0)), Vector3(0, 0, r.randf_range(-0.008, 0.008))), Vector3(0.2, PORTE_H + 0.1, saillie), BOIS_FONCE.lightened(0.08), 0.03, 0.3)
				var lh := 0.34 if ext else 0.2
				boite(st, _xf(Vector3(GRILLE / 2.0, PORTE_H + lh / 2.0 + 0.02, f * (e / 2.0 + (saillie + 0.04) / 2.0)), Vector3(0, 0, r.randf_range(-0.01, 0.01))), Vector3(porte.y - porte.x + 0.75, lh, saillie + 0.04), BOIS_FONCE, 0.04, 0.3)
			_collision(n, Vector3(porte.x, HAUTEUR, e), Vector3(porte.x / 2.0, HAUTEUR / 2.0, 0))
			_collision(n, Vector3(GRILLE - porte.y, HAUTEUR, e), Vector3((GRILLE + porte.y) / 2.0, HAUTEUR / 2.0, 0))
			_collision(n, Vector3(porte.y - porte.x, HAUTEUR - PORTE_H, e), Vector3(GRILLE / 2.0, PORTE_H + (HAUTEUR - PORTE_H) / 2.0, 0))
		FENETRE:
			var fl := fen_x.y - fen_x.x; var fh := fen_y.y - fen_y.x; var fc := (fen_y.x + fen_y.y) / 2.0
			for x in [fen_x.x + 0.03, fen_x.y - 0.03]:
				boite(st, _xf(Vector3(x, fc, 0)), Vector3(0.06, fh, e + 0.02), BOIS[1], 0.01, 0.0)
			boite(st, _xf(Vector3(GRILLE / 2.0, fen_y.x + 0.03, 0)), Vector3(fl, 0.06, e + 0.02), BOIS[2], 0.01, 0.0)
			boite(st, _xf(Vector3(GRILLE / 2.0, fen_y.y - 0.03, 0)), Vector3(fl, 0.06, e + 0.02), BOIS[3], 0.01, 0.0)
			# Meneau et traverse au milieu de l'épaisseur.
			boite(st, _xf(Vector3(GRILLE / 2.0, fc, 0)), Vector3(0.08, fh, 0.08), BOIS_FONCE, 0.015, 0.0)
			boite(st, _xf(Vector3(GRILLE / 2.0, fc, 0)), Vector3(fl, 0.08, 0.08), BOIS_FONCE, 0.015, 0.0)
			for f in [1.0, -1.0]:
				var ext: bool = dehors != 0.0 and f == dehors
				var saillie := 0.14 if ext else 0.08
				for x in [fen_x.x - 0.08, fen_x.y + 0.08]:
					boite(st, _xf(Vector3(x, fc, f * (e / 2.0 + saillie / 2.0))), Vector3(0.17, fh + 0.2, saillie), BOIS_FONCE.lightened(0.08), 0.025, 0.25)
				boite(st, _xf(Vector3(GRILLE / 2.0, fen_y.y + 0.14, f * (e / 2.0 + saillie / 2.0 + 0.01)), Vector3(0, 0, r.randf_range(-0.012, 0.012))), Vector3(fl + 0.55, 0.26 if ext else 0.16, saillie + 0.02), BOIS_FONCE, 0.035, 0.3)
				# Appui : dehors il avance de 25 cm et penche un peu (l'eau s'écoule).
				var av := 0.28 if ext else 0.16
				boite(st, _xf(Vector3(GRILLE / 2.0, fen_y.x - 0.05, f * (e / 2.0 + av / 2.0 - 0.02)), Vector3(f * (0.08 if ext else 0.0), 0, 0)), Vector3(fl + 0.45, 0.1, av), BOIS[0].darkened(0.1), 0.03, 0.2)
				if ext:
					# Deux volets ouverts contre le mur, en planches avec traverses et écharpe.
					for s in [-1.0, 1.0]:
						var vx: float = (fen_x.x - 0.47) if s < 0.0 else (fen_x.y + 0.47)
						var zv: float = f * (e / 2.0 + 0.2)
						var rot := Vector3(0, s * f * 0.18, r.randf_range(-0.015, 0.015))
						var base := _xf(Vector3(vx, fc, zv), rot)
						for k in 3:
							boite(st, base * _xf(Vector3(-0.235 + k * 0.235, 0, 0)), Vector3(0.22, fh + 0.05 + r.randf_range(-0.03, 0.03), 0.05), BOIS_DEHORS[r.randi() % 4].darkened(0.15), 0.015, 0.2)
						for y in [-fh * 0.33, fh * 0.33]:
							boite(st, base * _xf(Vector3(0, y, -f * 0.045)), Vector3(0.68, 0.1, 0.04), BOIS_FONCE, 0.012, 0.0)
						boite(st, base * _xf(Vector3(0, 0, -f * 0.045), Vector3(0, 0, s * 0.9)), Vector3(0.09, fh * 0.75, 0.035), BOIS_FONCE, 0.01, 0.0)
			# La vitre (un peu bleutée, elle reflète le ciel).
			var vitre := MeshInstance3D.new()
			var vm := BoxMesh.new(); vm.size = Vector3(fl - 0.02, fh - 0.02, 0.015)
			vitre.mesh = vm
			var mv := StandardMaterial3D.new(); mv.albedo_color = Color(0.35, 0.5, 0.6, 0.3)
			mv.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mv.roughness = 0.08; mv.metallic_specular = 0.9
			vitre.material_override = mv
			vitre.position = Vector3(GRILLE / 2.0, fc, 0.05)
			n.add_child(vitre)
			_collision(n, Vector3(GRILLE, HAUTEUR, e), Vector3(GRILLE / 2.0, HAUTEUR / 2.0, 0))
		_:
			# Contreventement en écharpe sur la face du dehors.
			if dehors != 0.0:
				var sens := 1.0 if r.randf() < 0.5 else -1.0
				var dx := GRILLE - 0.6; var dy := HAUTEUR - 0.9
				var long := sqrt(dx * dx + dy * dy)
				boite(st, _xf(Vector3(GRILLE / 2.0, HAUTEUR / 2.0 + 0.05, dehors * (e / 2.0 + 0.05)), Vector3(0, 0, sens * atan2(dy, dx))), Vector3(long, 0.17, 0.07), BOIS_FONCE.lightened(0.1), 0.02, 0.0)
			_collision(n, Vector3(GRILLE, HAUTEUR, e), Vector3(GRILLE / 2.0, HAUTEUR / 2.0, 0))
	_fermer(n, st, "Bois")
	return n


## Un plancher de GRILLE x GRILLE m (de 0 à GRILLE sur X et Z) : lames épaisses de largeurs variées sur des solives.
static func plancher(graine := 0) -> Node3D:
	var n := Node3D.new()
	n.name = "Plancher"
	var r := _hasard(graine * 104729 + 3)
	var st := _lot()
	var x := 0.0
	while x < GRILLE - 0.05:
		var l := minf(r.randf_range(0.18, 0.3), GRILLE - x)
		var c: Color = BOIS[r.randi() % BOIS.size()].darkened(r.randf_range(0.0, 0.12))
		boite(st, _xf(Vector3(x + l / 2.0, -0.04 + r.randf_range(-0.006, 0.006), GRILLE / 2.0), Vector3(0, r.randf_range(-0.004, 0.004), 0)), Vector3(l - 0.014, 0.08, GRILLE - 0.01), c, 0.012, 0.0)
		x += l
	for z in [0.2, GRILLE / 2.0, GRILLE - 0.2]:
		boite(st, _xf(Vector3(GRILLE / 2.0, -0.2, z)), Vector3(GRILLE, 0.24, 0.16), BOIS_FONCE, 0.02, 0.2)
	_fermer(n, st, "Lames")
	_collision(n, Vector3(GRILLE, 0.1, GRILLE), Vector3(GRILLE / 2.0, -0.05, GRILLE / 2.0))
	return n


## Un toit à deux pans qui couvre largeur (X) x profondeur (Z), faîtage le long de X : débord de 80 cm,
## voligeage épais, bardeaux en rangées qui se chevauchent, rives et chevrons apparents, faîtière, pignons doubles.
static func toit(largeur: float, profondeur: float, hauteur: float, graine := 0, pignons_bois := true, ardoise := false) -> Node3D:
	var n := Node3D.new()
	n.name = "Toit"
	var r := _hasard(graine * 15485863 + 11)
	var st := _lot()
	var leve := 0.32                                         # le toit repose SUR la sablière
	var pente := atan2(hauteur, profondeur / 2.0)
	var run := profondeur / 2.0 + DEBORD
	var long_pan := run / cos(pente) + 0.12
	var lx := largeur + 2.0 * 0.6                            # débord sur les pignons
	for cote in [-1.0, 1.0]:
		var pan := Transform3D(Basis(Vector3.RIGHT, cote * pente), Vector3(largeur / 2.0, hauteur + leve, profondeur / 2.0))
		# Voligeage (l'épaisseur du toit) et rive du bas.
		boite(st, pan * _xf(Vector3(0, -0.07, cote * long_pan / 2.0)), Vector3(lx, 0.14, long_pan), BOIS_FONCE.darkened(0.1), 0.02, 0.0)
		boite(st, pan * _xf(Vector3(0, -0.06, cote * (long_pan - 0.04))), Vector3(lx + 0.16, 0.3, 0.09), BOIS_FONCE.lightened(0.05), 0.025, 0.2)
		# Rives sur les pignons (planches épaisses le long de la pente).
		for sx in [-1.0, 1.0]:
			boite(st, pan * _xf(Vector3(sx * (lx / 2.0 + 0.04), -0.05, cote * long_pan / 2.0)), Vector3(0.09, 0.32, long_pan + 0.06), BOIS_FONCE.lightened(0.05), 0.025, 0.2)
		# Chevrons apparents sous le voligeage, tous les 60 cm.
		var nb_c := int(lx / 0.6)
		for k in nb_c + 1:
			var x := -lx / 2.0 + 0.1 + k * (lx - 0.2) / nb_c
			boite(st, pan * _xf(Vector3(x, -0.24, cote * (long_pan / 2.0 + 0.02))), Vector3(0.13, 0.2, long_pan - 0.05), BOIS_FONCE, 0.02, 0.15)
		# Bardeaux : rangées de 0,3 m, bardeaux de 0,55 m (ils se chevauchent), décalés d'une rangée à l'autre,
		# un peu soulevés du bas (le bord fait relief), de travers, de teintes variées (quelques-uns moussus).
		var rangs := int((long_pan - 0.1) / 0.3)
		for k in rangs:
			var zr: float = 0.1 + k * 0.3 + 0.27
			var x := -lx / 2.0 - r.randf_range(0.0, 0.3)
			while x < lx / 2.0:
				var l := r.randf_range(0.28, 0.5)
				var x0 := maxf(x, -lx / 2.0); var x1 := minf(x + l, lx / 2.0)
				if x1 - x0 > 0.08 and ardoise:
					# Ardoises (critique DA : « une plaque lisse ») : gris-bleu sombre, épaisses, chaque rang bien en relief.
					var ca := Color(0.27, 0.29, 0.33).lerp(Color(0.36, 0.35, 0.36), r.randf()).darkened(r.randf_range(0.0, 0.2))
					if r.randf() < 0.1:
						ca = ca.lerp(Color(0.3, 0.36, 0.24), 0.4)
					boite(st, pan * _xf(Vector3((x0 + x1) / 2.0, 0.06 + 0.012 * (rangs - k), cote * zr), Vector3(cote * -0.11, r.randf_range(-0.05, 0.05), 0)),
						Vector3(x1 - x0 - 0.035, 0.07, 0.42), ca, 0.015, 0.45)
				elif x1 - x0 > 0.08:
					var c: Color = BOIS[r.randi() % BOIS.size()].darkened(r.randf_range(0.12, 0.32))
					if r.randf() < 0.12:
						c = c.lerp(Color(0.3, 0.36, 0.22), 0.45)
					elif r.randf() < 0.15:
						c = c.lerp(Color(0.45, 0.43, 0.4), 0.35)
					boite(st, pan * _xf(Vector3((x0 + x1) / 2.0, 0.035 + 0.004 * (rangs - k), cote * zr), Vector3(cote * -0.07, r.randf_range(-0.04, 0.04), 0)),
						Vector3(x1 - x0 - 0.02, 0.05, 0.56), c, 0.012, 0.35)
				x += l
	# Faîtage : une grosse poutre posée en losange, qui dépasse des pignons, et deux planches faîtières.
	var y_f := hauteur + leve + 0.04
	boite(st, _xf(Vector3(largeur / 2.0, y_f - 0.05, profondeur / 2.0), Vector3(PI / 4.0, 0, 0)), Vector3(lx + 0.5, 0.3, 0.3), BOIS_FONCE, 0.03, 0.0)
	for cote in [-1.0, 1.0]:
		boite(st, _xf(Vector3(largeur / 2.0, y_f + 0.1, profondeur / 2.0 + cote * 0.12), Vector3(cote * pente, 0, 0)), Vector3(lx + 0.3, 0.06, 0.32), BOIS_FONCE.lightened(0.06), 0.015, 0.0)
	# Pignons à double paroi (planches verticales dehors et dedans).
	for x in ([0.0, largeur] if pignons_bois else []):   # (pignons_bois = false : le bâtisseur les fait en pierre)
		var sens := -1.0 if x == 0.0 else 1.0
		for f in [sens, -sens]:
			var teintes: Array = BOIS_DEHORS if f == sens else BOIS
			var z := 0.0
			while z < profondeur - 0.05:
				var l := minf(r.randf_range(0.18, 0.3), profondeur - z)
				var zm := z + l / 2.0
				var h := (hauteur + leve) * (1.0 - absf(zm - profondeur / 2.0) / (profondeur / 2.0)) + leve * 0.5
				if h > 0.1:
					var c: Color = teintes[r.randi() % teintes.size()]
					boite(st, _xf(Vector3(x + f * EPAISSEUR / 2.0, h / 2.0, zm), Vector3(r.randf_range(-0.01, 0.01), 0, 0)), Vector3(0.055, h, l - 0.018), c.darkened(r.randf_range(-0.05, 0.1)), 0.015, 0.25)
				z += l
	_fermer(n, st, "Toiture")
	return n


## Un escalier droit, marches épaisses, qui monte de hauteur m vers +Z.
static func escalier(largeur: float, hauteur: float, graine := 0) -> Node3D:
	var n := Node3D.new()
	n.name = "Escalier"
	var r := _hasard(graine + 77)
	var st := _lot()
	var marches := maxi(1, int(hauteur / 0.2))
	var giron := 0.28
	for k in marches:
		boite(st, _xf(Vector3(largeur / 2.0, (k + 1) * hauteur / marches - 0.06, (k + 0.5) * giron), Vector3(0, r.randf_range(-0.02, 0.02), r.randf_range(-0.01, 0.01))),
			Vector3(largeur + r.randf_range(-0.04, 0.04), 0.12, giron + 0.05), BOIS[r.randi() % BOIS.size()], 0.025, 0.2)
	var long := sqrt(pow(marches * giron, 2) + hauteur * hauteur)
	for x in [0.06, largeur - 0.06]:
		boite(st, _xf(Vector3(x, hauteur / 2.0 - 0.12, marches * giron / 2.0), Vector3(-atan2(hauteur, marches * giron), 0, 0)), Vector3(0.12, 0.34, long + 0.1), BOIS_FONCE, 0.03, 0.2)
	_fermer(n, st, "Marches")
	# Une rampe invisible pour marcher dessus.
	var c := StaticBody3D.new(); var f := CollisionShape3D.new(); var b := BoxShape3D.new()
	b.size = Vector3(largeur, 0.1, long)
	f.shape = b; c.add_child(f)
	c.position = Vector3(largeur / 2.0, hauteur / 2.0, marches * giron / 2.0)
	c.rotation.x = -atan2(hauteur, marches * giron)
	n.add_child(c)
	return n


# ---------------------------------------------------------------- Meubles (simples, en planches)

static func table(graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = "Table"
	n.scale = Vector3.ONE * 1.2   # les meubles un peu plus grands que nature, comme la pièce
	var r := _hasard(graine + 5)
	for i in 5:
		_planche(n, Vector3(1.4, 0.05, 0.16), Vector3(0, 0.78, -0.32 + i * 0.16), BOIS_NOYER[r.randi() % BOIS_NOYER.size()], Vector3(0, r.randf_range(-0.02, 0.02), 0))
	for p in [Vector2(-0.6, -0.3), Vector2(0.6, -0.3), Vector2(-0.6, 0.3), Vector2(0.6, 0.3)]:
		_planche(n, Vector3(0.08, 0.76, 0.08), Vector3(p.x, 0.38, p.y), BOIS_FONCE, Vector3(r.randf_range(-0.03, 0.03), 0, r.randf_range(-0.03, 0.03)))
	_collision(n, Vector3(1.4, 0.8, 0.8), Vector3(0, 0.4, 0))
	return n


static func lit(graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = "Lit"
	n.scale = Vector3.ONE * 1.2
	var r := _hasard(graine + 9)
	_planche(n, Vector3(0.95, 0.3, 2.0), Vector3(0, 0.2, 0), BOIS_FONCE)
	# Matelas et couverture (tissu : on garde des teintes chaudes et passées).
	_planche(n, Vector3(0.85, 0.16, 1.9), Vector3(0, 0.42, 0), Color(0.78, 0.72, 0.6))
	_planche(n, Vector3(0.88, 0.08, 1.2), Vector3(0, 0.52, 0.32), Color(0.55, 0.22, 0.18), Vector3(r.randf_range(-0.03, 0.03), 0, 0.02))
	_planche(n, Vector3(0.6, 0.12, 0.35), Vector3(0, 0.56, -0.72), Color(0.86, 0.82, 0.72))
	_planche(n, Vector3(0.95, 0.7, 0.08), Vector3(0, 0.45, -1.0), BOIS[1])
	_collision(n, Vector3(0.95, 0.6, 2.0), Vector3(0, 0.3, 0))
	return n


static func tabouret(graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = "Tabouret"
	_planche(n, Vector3(0.38, 0.05, 0.38), Vector3(0, 0.45, 0), BOIS_MIEL[graine % BOIS_MIEL.size()])
	for p in [Vector2(-0.14, -0.14), Vector2(0.14, -0.14), Vector2(-0.14, 0.14), Vector2(0.14, 0.14)]:
		_planche(n, Vector3(0.05, 0.44, 0.05), Vector3(p.x, 0.22, p.y), BOIS_FONCE)
	return n


static func etagere(graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = "Etagere"
	n.scale = Vector3.ONE * 1.25
	var r := _hasard(graine + 13)
	for y in [0.0, 0.6, 1.2, 1.8]:
		_planche(n, Vector3(1.2, 0.04, 0.32), Vector3(0, y + 0.02, 0), BOIS_MIEL[r.randi() % BOIS_MIEL.size()])
	for x in [-0.58, 0.58]:
		_planche(n, Vector3(0.05, 1.86, 0.32), Vector3(x, 0.93, 0), BOIS_FONCE)
	# Quelques bocaux et livres (petites boîtes de couleur).
	for k in 7:
		var c: Color = [Color(0.5, 0.4, 0.3), Color(0.3, 0.42, 0.45), Color(0.6, 0.5, 0.3), Color(0.45, 0.25, 0.2)][k % 4]
		_planche(n, Vector3(0.1, r.randf_range(0.15, 0.3), 0.18), Vector3(-0.45 + k * 0.14, 0.62 + 0.6 * (k % 2) + 0.1, 0), c)
	_collision(n, Vector3(1.2, 1.9, 0.34), Vector3(0, 0.95, 0))
	return n


# ---------------------------------------------------------------- Petits objets (la vie d'une pièce)

static func _cyl(parent: Node3D, r_haut: float, r_bas: float, h: float, ou: Vector3, c: Color, segments := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_haut; cm.bottom_radius = r_bas; cm.height = h; cm.radial_segments = segments; cm.rings = 1
	mi.mesh = cm
	mi.material_override = _mat(c)
	mi.position = ou
	parent.add_child(mi)
	return mi


## Un objet par son nom : assiette, chope, carte, bougie, cordage, caisse_petrole, outils, filet, ciré, livre, bouteille.
static func objet(nom: String, graine := 0) -> Node3D:
	var n := Node3D.new(); n.name = nom
	var r := _hasard(graine + nom.hash())
	match nom:
		"assiette":
			_cyl(n, 0.12, 0.09, 0.025, Vector3(0, 0.012, 0), Color(0.82, 0.8, 0.74), 16)
			_cyl(n, 0.07, 0.07, 0.01, Vector3(0, 0.026, 0), Color(0.55, 0.38, 0.2), 10)   # un reste de pain
		"chope":
			_cyl(n, 0.055, 0.06, 0.14, Vector3(0, 0.07, 0), Color(0.5, 0.36, 0.22))
			_planche(n, Vector3(0.02, 0.09, 0.05), Vector3(0.075, 0.075, 0), BOIS_FONCE)
		"carte_murale":
			# Une grande carte marine clouée au mur (1,4 x 1 m) : cadre de bois, parchemin, l'île et des routes.
			_planche(n, Vector3(1.5, 1.1, 0.05), Vector3(0, 0, 0.0), BOIS_FONCE)
			_planche(n, Vector3(1.38, 0.98, 0.02), Vector3(0, 0, 0.035), Color(0.84, 0.74, 0.52))
			_planche(n, Vector3(0.42, 0.3, 0.01), Vector3(-0.15, 0.05, 0.05), Color(0.38, 0.52, 0.42))
			_planche(n, Vector3(0.12, 0.09, 0.01), Vector3(0.35, -0.22, 0.05), Color(0.38, 0.52, 0.42))
			for k in 4:
				_planche(n, Vector3(0.26, 0.012, 0.008), Vector3(0.1 + k * 0.05, 0.18 - k * 0.11, 0.05), Color(0.55, 0.18, 0.12), Vector3(0, 0, 0.5 - k * 0.3))
			_cyl(n, 0.03, 0.03, 0.02, Vector3(0.45, 0.32, 0.05), Color(0.6, 0.2, 0.12), 10).rotation.x = PI / 2.0   # la rose des vents
		"bouee":
			n.add_child(KitObjets.bouee(r))
		"tonneau":
			n.add_child(KitObjets.tonneau(r, 1.05))
		"rame":
			var rm := KitObjets.rame(r)
			n.add_child(rm)
		"carte":
			_planche(n, Vector3(0.5, 0.005, 0.36), Vector3(0, 0.003, 0), Color(0.84, 0.76, 0.56), Vector3(0, r.randf_range(-0.3, 0.3), 0))
			_planche(n, Vector3(0.18, 0.006, 0.12), Vector3(0.05, 0.006, 0.03), Color(0.36, 0.5, 0.45))   # une île dessinée
			_cyl(n, 0.012, 0.012, 0.18, Vector3(-0.2, 0.012, -0.1), Color(0.3, 0.2, 0.12), 6).rotation.z = PI / 2.0
		"bougie":
			_cyl(n, 0.05, 0.06, 0.02, Vector3(0, 0.01, 0), Color(0.45, 0.4, 0.3))
			_cyl(n, 0.022, 0.024, 0.12, Vector3(0, 0.08, 0), Color(0.92, 0.88, 0.75))
			var flamme := _cyl(n, 0.0, 0.012, 0.035, Vector3(0, 0.16, 0), Color(1, 0.75, 0.35), 6)
			var fm := StandardMaterial3D.new(); fm.albedo_color = Color(1, 0.75, 0.35); fm.emission_enabled = true
			fm.emission = Color(1, 0.65, 0.3); fm.emission_energy_multiplier = 4.0; fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flamme.material_override = fm
			flamme.set_meta("navigx_garder", true)
			var l := OmniLight3D.new(); l.light_color = Color(1, 0.68, 0.38); l.light_energy = 0.7; l.omni_range = 2.5
			l.omni_attenuation = 1.5; l.position = Vector3(0, 0.22, 0)
			n.add_child(l)
		"cordage":
			for k in 4:
				var mi := MeshInstance3D.new(); var tm := TorusMesh.new()
				tm.inner_radius = 0.16 - k * 0.012; tm.outer_radius = 0.22 - k * 0.012; tm.rings = 12; tm.ring_segments = 6
				mi.mesh = tm; mi.material_override = _mat(Color(0.62, 0.52, 0.34).darkened(k * 0.04))
				mi.position = Vector3(r.randf_range(-0.02, 0.02), 0.03 + k * 0.05, r.randf_range(-0.02, 0.02))
				n.add_child(mi)
		"caisse_petrole":
			_planche(n, Vector3(0.5, 0.36, 0.34), Vector3(0, 0.18, 0), BOIS[r.randi() % BOIS.size()])
			for x in [-0.23, 0.23]:
				_planche(n, Vector3(0.04, 0.37, 0.35), Vector3(x, 0.18, 0), BOIS_FONCE)
			_planche(n, Vector3(0.26, 0.12, 0.005), Vector3(0, 0.2, 0.172), Color(0.75, 0.62, 0.3))   # l'étiquette
			_cyl(n, 0.06, 0.06, 0.06, Vector3(0.12, 0.39, 0.05), Color(0.35, 0.36, 0.38))           # un bidon dessus
		"outils":
			# Une pelle et une gaffe appuyées au mur.
			var pelle := Node3D.new(); n.add_child(pelle); pelle.rotation.z = -0.25
			_cyl(pelle, 0.02, 0.02, 1.1, Vector3(0, 0.65, 0), Color(0.5, 0.36, 0.22), 6)
			_planche(pelle, Vector3(0.2, 0.26, 0.02), Vector3(0, 0.1, 0), Color(0.4, 0.4, 0.42))
			var gaffe := Node3D.new(); n.add_child(gaffe); gaffe.position.x = 0.35; gaffe.rotation.z = -0.18
			_cyl(gaffe, 0.018, 0.018, 1.6, Vector3(0, 0.8, 0), Color(0.45, 0.32, 0.2), 6)
			_planche(gaffe, Vector3(0.1, 0.03, 0.02), Vector3(0.04, 1.58, 0), Color(0.35, 0.35, 0.37))
		"filet":
			# Un filet de pêche suspendu : une grille de fils un peu affaissée.
			for i in 7:
				var y := 0.0 - i * 0.14
				_planche(n, Vector3(0.9, 0.012, 0.012), Vector3(0, y - sin(i * 0.5) * 0.02, 0), Color(0.55, 0.5, 0.38))
			for i in 8:
				_planche(n, Vector3(0.012, 0.9, 0.012), Vector3(-0.42 + i * 0.12, -0.42, 0), Color(0.55, 0.5, 0.38))
			for i in 3:
				_cyl(n, 0.035, 0.035, 0.03, Vector3(-0.3 + i * 0.3, -0.86, 0.02), Color(0.75, 0.45, 0.2), 8)   # flotteurs
		"cire":
			# Un vieux ciré jaune pendu à un crochet : un vrai volume de tissu plissé (KitObjets.cire_pendu).
			n.add_child(KitObjets.cire_pendu(r))
		"livre":
			_planche(n, Vector3(0.22, 0.05, 0.16), Vector3(0, 0.025, 0), Color(0.42, 0.22, 0.16), Vector3(0, r.randf_range(-0.4, 0.4), 0))
		"bouteille":
			_cyl(n, 0.035, 0.04, 0.2, Vector3(0, 0.1, 0), Color(0.22, 0.38, 0.3))
			_cyl(n, 0.012, 0.03, 0.08, Vector3(0, 0.24, 0), Color(0.22, 0.38, 0.3))
		"poele":
			# Un petit poêle en fonte : sa porte rougeoie et réchauffe la pièce.
			_cyl(n, 0.32, 0.36, 0.75, Vector3(0, 0.45, 0), Color(0.16, 0.15, 0.15), 14)
			for p4 in [Vector2(-0.22, -0.22), Vector2(0.22, -0.22), Vector2(-0.22, 0.22), Vector2(0.22, 0.22)]:
				_planche(n, Vector3(0.06, 0.1, 0.06), Vector3(p4.x, 0.05, p4.y), Color(0.12, 0.12, 0.12))
			_cyl(n, 0.08, 0.08, 2.4, Vector3(0, 2.0, 0), Color(0.18, 0.17, 0.17), 10)
			var porte := _planche(n, Vector3(0.3, 0.22, 0.04), Vector3(0, 0.42, 0.34), Color(1, 0.5, 0.2))
			var pm := StandardMaterial3D.new(); pm.albedo_color = Color(1, 0.5, 0.2); pm.emission_enabled = true
			pm.emission = Color(1, 0.42, 0.12); pm.emission_energy_multiplier = 3.0
			porte.material_override = pm
			porte.set_meta("navigx_garder", true)
			var l := OmniLight3D.new(); l.light_color = Color(1, 0.5, 0.22); l.light_energy = 2.2; l.omni_range = 7.0
			l.omni_attenuation = 1.3; l.position = Vector3(0, 0.6, 0.7)
			n.add_child(l)
			_collision(n, Vector3(0.75, 0.9, 0.75), Vector3(0, 0.45, 0))
		"chaise":
			_planche(n, Vector3(0.42, 0.05, 0.42), Vector3(0, 0.45, 0), BOIS[1])
			for p in [Vector2(-0.17, -0.17), Vector2(0.17, -0.17), Vector2(-0.17, 0.17), Vector2(0.17, 0.17)]:
				_planche(n, Vector3(0.05, 0.45, 0.05), Vector3(p.x, 0.22, p.y), BOIS_FONCE)
			_planche(n, Vector3(0.42, 0.5, 0.05), Vector3(0, 0.72, -0.19), BOIS[2])
		# --- Objets de vie (revue DA 3 : intérieurs vides et tout du même brun).
		"marmite":
			# Une marmite en fonte noire sur trois pieds, anse de fer, un couvercle un peu de travers.
			_cyl(n, 0.2, 0.24, 0.26, Vector3(0, 0.22, 0), Color(0.11, 0.1, 0.1), 14)
			_cyl(n, 0.22, 0.2, 0.04, Vector3(0, 0.37, 0), Color(0.14, 0.13, 0.12), 14).rotation.z = 0.08
			for a3 in 3:
				var an := a3 * TAU / 3.0
				_planche(n, Vector3(0.04, 0.12, 0.04), Vector3(sin(an) * 0.15, 0.06, cos(an) * 0.15), Color(0.1, 0.09, 0.09))
			var anse := MeshInstance3D.new(); var ta := TorusMesh.new(); ta.inner_radius = 0.21; ta.outer_radius = 0.23
			anse.mesh = ta; anse.material_override = _mat(Color(0.13, 0.12, 0.12)); anse.rotation.x = PI / 2.0; anse.position.y = 0.38
			n.add_child(anse)
		"couverture":
			# Une couverture de laine pliée au pied du lit : rouge passé, une bande crème, en deux épaisseurs.
			_planche(n, Vector3(0.85, 0.06, 0.5), Vector3(0, 0.03, 0), Color(0.5, 0.2, 0.16), Vector3(0, r.randf_range(-0.08, 0.08), 0))
			_planche(n, Vector3(0.85, 0.061, 0.08), Vector3(0, 0.031, 0.12), Color(0.78, 0.7, 0.55))
			_planche(n, Vector3(0.8, 0.05, 0.45), Vector3(0.02, 0.085, -0.01), Color(0.46, 0.19, 0.15), Vector3(0, r.randf_range(-0.1, 0.1), 0))
		"tapis":
			# Un tapis tressé ovale (genre « catalogne »), à plat sur le plancher (on marche dessus). Revue DA 3 : des anneaux
			# lisses et contrastés faisaient une cible. Ici chaque anneau est une tresse : des brins courts penchés tour à
			# tour d'un côté et de l'autre (les torsades), en tons chauds voisins (brique, brun, ocre, un peu de crème),
			# et le bord extérieur est un peu irrégulier. Un seul maillage, au shader peint.
			var st := _lot()
			var tons := [Color(0.55, 0.27, 0.19), Color(0.48, 0.3, 0.2), Color(0.6, 0.4, 0.24), Color(0.52, 0.23, 0.17), Color(0.62, 0.5, 0.36)]
			var nb := 12
			for k in nb:
				var ry := 0.05 + 0.6 * float(k) / (nb - 1)
				var rx := ry * 1.5 + 0.12
				var tk: Color = tons[4] if k == 7 else tons[(k * 2 + k / 4) % 4]
				var tour := TAU * sqrt((rx * rx + ry * ry) / 2.0)
				var nseg := maxi(8, int(tour / 0.065))
				for j in nseg:
					var th := TAU * (j + 0.5 * (k % 2)) / nseg
					var bord := (r.randf_range(-0.025, 0.02) if k == nb - 1 else 0.0)
					var pos := Vector3(cos(th) * (rx + bord), 0.008, sin(th) * (ry + bord * 0.7))
					var tang := Vector3(-sin(th) * rx, 0, cos(th) * ry).normalized()
					var b := Basis.looking_at(tang, Vector3.UP) * Basis(Vector3.UP, (0.5 if j % 2 == 0 else -0.5))   # brins en chevrons : la tresse
					var c := tk.lightened(0.035) if j % 2 == 0 else tk.darkened(0.045)   # contraste faible entre brins voisins
					boite(st, Transform3D(b, pos), Vector3(0.05, 0.016, 0.075), c.darkened(r.randf_range(0.0, 0.05)), 0.006, 0.0)
			var tapis := _fermer(n, st, "Tresse")
			tapis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"pots":
			# Des pots de terre (sel, farine, graisse) : trois tailles, terre cuite et grès.
			for k in 3:
				var h := 0.3 - k * 0.07
				var c: Color = [Color(0.62, 0.36, 0.22), Color(0.55, 0.5, 0.42), Color(0.58, 0.33, 0.2)][k]
				var px := Vector3(-0.22 + k * 0.22, 0, r.randf_range(-0.05, 0.05))
				_cyl(n, 0.1 - k * 0.012, 0.12 - k * 0.015, h, px + Vector3(0, h / 2.0, 0), c, 12).material_override = mat_peint(c, 0.0, 0.0)
				_cyl(n, 0.07 - k * 0.01, 0.09 - k * 0.012, 0.04, px + Vector3(0, h + 0.02, 0), c.darkened(0.25), 12).material_override = mat_peint(c.darkened(0.25), 0.0, 0.0)
		"livres":
			# Les livres de bord du gardien : une pile de registres de couleurs différentes, un peu de travers.
			for k in 4:
				var c2: Color = [Color(0.38, 0.2, 0.14), Color(0.22, 0.28, 0.24), Color(0.45, 0.32, 0.18), Color(0.25, 0.22, 0.3)][k]
				_planche(n, Vector3(0.26 - k * 0.01, 0.05, 0.19), Vector3(0, 0.025 + k * 0.05, 0), c2, Vector3(0, r.randf_range(-0.25, 0.25), 0))
	return n
