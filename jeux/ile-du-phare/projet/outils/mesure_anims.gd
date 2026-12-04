extends SceneTree
# Mesure les animations du gardien (outil de développement) : posture et pas.
#   godot --headless --path . -s res://outils/mesure_anims.gd
# Pour chaque animation : hauteur du bassin (en % de la hauteur debout), angle du dos (bassin → cou, depuis la verticale,
# + = penché en avant), pli du genou (180° = jambe droite), pied le plus haut, vitesse des pieds posés, lacet des pieds.
var m: Node3D
var ap: AnimationPlayer
var sk: Skeleton3D
var liste: Array = []
var i := -1
var n := 0
var bassin_debout := 0.0

func _initialize() -> void:
	m = load("res://modeles/gardien/rig.glb").instantiate()
	root.add_child(m)
	var fichiers := []
	for d in ["res://modeles/gardien", "res://modeles/gardien/essais", "res://modeles/gardien/uthana"]:
		for f in DirAccess.get_files_at(d):
			if f.begins_with("anim-") and f.ends_with(".glb"):
				fichiers.append(d.path_join(f))
	for f in fichiers:
		NavigxPerso.animations(m, f, f.get_file().get_basename())
	ap = NavigxPerso.lecteur(m)
	sk = NavigxPerso.squelette(m)
	bassin_debout = (sk.global_transform * sk.get_bone_global_rest(sk.find_bone("Hips"))).origin.y
	for a in ap.get_animation_list():
		if a.contains("/"):
			liste.append(a)
	liste.sort()
	print("DEBOUT bassin au repos (pose A) = %.2f m" % bassin_debout)

func p(nom: String) -> Vector3:
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(nom))).origin

func genou(h: String, g: String, c: String) -> float:
	var a := p(h) - p(g); var b := p(c) - p(g)
	return rad_to_deg(a.angle_to(b))

func _process(_d: float) -> bool:
	n += 1
	if n < 3:
		return false
	i += 1
	if i >= liste.size():
		return true
	var nom: String = liste[i]
	var a := ap.get_animation(nom)
	var k := 48
	var bassin := 0.0; var bassin_min := INF; var dos := 0.0; var gen := 0.0; var haut := 0.0
	var yl := []; var zl := []; var yr := []; var zr := []
	for s in k + 1:
		ap.play(nom); ap.seek(a.length * s / k, true)
		var h := p("Hips")
		bassin += h.y / (k + 1); bassin_min = minf(bassin_min, h.y)
		var c := p("Neck") - h
		dos += rad_to_deg(atan2(c.z, c.y)) / (k + 1)
		gen += (genou("LeftUpperLeg", "LeftLowerLeg", "LeftFoot") + genou("RightUpperLeg", "RightLowerLeg", "RightFoot")) / 2.0 / (k + 1)
		var fl := p("LeftFoot"); var fr := p("RightFoot")
		yl.append(fl.y); zl.append(fl.z); yr.append(fr.y); zr.append(fr.z)
	haut = maxf(yl.max() - yl.min(), yr.max() - yr.min())
	var dt := a.length / k
	var somme := 0.0; var nb := 0
	for pied in [[yl, zl], [yr, zr]]:
		var bas: float = (pied[0] as Array).min()
		for s in k:
			if pied[0][s] < bas + 0.025 and pied[0][s + 1] < bas + 0.025:
				somme += (pied[1][s] - pied[1][s + 1]) / dt; nb += 1
	print("ANIM %-32s %.2fs | bassin moy %3.0f %% (min %3.0f %%) | dos %+3.0f° | genou %3.0f° | pied monte %.2f m | pas %.2f m/s" % [nom.get_slice("/", 0) + "/" + nom.get_slice("|", 1), a.length, 100.0 * bassin / bassin_debout, 100.0 * bassin_min / bassin_debout, dos, gen, haut, somme / maxf(nb, 1)])
	return false
