extends SceneTree
func _initialize() -> void:
	var s = load("res://iles/enez_hir.gd").new()
	var maxi_h := 0.0
	for x in range(-140, -20, 2):
		for z in range(-130, -10, 2):
			maxi_h = maxf(maxi_h, s.hauteur(x, z))
	print("MENEZ sommet %.1f m (plan : 34)" % maxi_h)
	var oeil := Vector3(0, 3.6, 172)
	for r in [["phare", Vector3(-270, s.hauteur(-270, -55) + 22.0, -55)], ["clocher", Vector3(230, s.hauteur(245, -55) + 17.5, -55)], ["menez", Vector3(-80, s.hauteur(-80, -70) + 1.0, -70)]]:
		var bloque := 0.0
		for i in range(2, 200):
			var p: Vector3 = oeil.lerp(r[1], i / 200.0)
			bloque = maxf(bloque, s.hauteur(p.x, p.z) - p.y)
		print("VUE quai -> %s : %s (relief au-dessus de la ligne : %.1f m ; bâtiments non comptés)" % [r[0], "cachée" if bloque > 0 else "libre", bloque])
	quit()
