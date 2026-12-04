# Vérifie sans fenêtre le kit exporté de Blender (blender/kit/*.glb) : chaque pièce se charge, a une collision « _col »
# dont on fait une forme physique, et la porte a son origine sur la charnière.
#   godot --headless --path . --script res://outils/test_kit.gd -- --dossier=C:/…/blender/kit
extends SceneTree

func _initialize() -> void:
	var dossier := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dossier="): dossier = a.substr(10)
	var erreurs := 0; var n := 0; var sans := []
	for f in DirAccess.get_files_at(dossier):
		if not f.ends_with(".glb"): continue
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(dossier.path_join(f), st) != OK:
			print("ECHEC lecture ", f); erreurs += 1; continue
		var sc := doc.generate_scene(st); var nom := f.get_basename(); n += 1
		var p := sc.find_child(nom, true, false) as MeshInstance3D
		var c := sc.find_child(nom + "_col", true, false) as MeshInstance3D
		if p == null: print("ECHEC pièce ", nom); erreurs += 1; continue
		if c == null: sans.append(nom)
		elif c.mesh.create_trimesh_shape().get_faces().is_empty(): print("ECHEC collision ", nom); erreurs += 1
		if nom == "cabane_porte":
			var b := p.mesh.get_aabb()
			if b.position.x < 0.0 or b.position.x > 0.05: print("ECHEC charnière ", b); erreurs += 1
			else: print("OK charnière : battant de x=%.3f à %.3f" % [b.position.x, b.end.x])
	print("KIT : %d pièces, sans _col : %s, RESULTAT %s (%d erreurs)" % [n, sans, "OK" if erreurs == 0 and n > 0 else "ECHEC", erreurs])
	quit(0 if erreurs == 0 and n > 0 else 1)
