# Ajouté par Navigx : un seul squelette pour tous les personnages. Ne pas modifier.
# Pour chaque personnage 3D du projet (Meshy, Mixamo, Quaternius…), on relie ses os au squelette
# humanoïde de Godot (BoneMap). Après l'import, tous les os ont les mêmes noms (Hips, Head, LeftHand…)
# et le squelette s'appelle %GeneralSkeleton : une animation faite pour un perso marche sur tous les autres.
#
# Lancé par Navigx : godot --headless --path <jeu> --script res://navigx/navigx_os_communs.gd
# puis un 2e import. Écrit navigx/os/rapport.json (ce qui a été relié ou pas).
extends SceneTree

const SYNONYMES := {
	"Hips": ["hips", "pelvis", "hip"],
	"Spine": ["spine", "spine_01", "spine01", "spine1_"],
	"Chest": ["spine1", "spine_02", "spine02", "chest"],
	"UpperChest": ["spine2", "spine_03", "spine03", "upperchest"],
	"Neck": ["neck", "neck_01", "neck01"],
	"Head": ["head"],
	"LeftShoulder": ["leftshoulder", "clavicle_l", "shoulder_l", "l_clavicle", "shoulder.l"],
	"LeftUpperArm": ["leftarm", "upperarm_l", "leftupperarm", "l_upperarm", "upper_arm.l", "arm_l"],
	"LeftLowerArm": ["leftforearm", "lowerarm_l", "leftlowerarm", "l_forearm", "forearm.l", "forearm_l"],
	"LeftHand": ["lefthand", "hand_l", "l_hand", "hand.l"],
	"RightShoulder": ["rightshoulder", "clavicle_r", "shoulder_r", "r_clavicle", "shoulder.r"],
	"RightUpperArm": ["rightarm", "upperarm_r", "rightupperarm", "r_upperarm", "upper_arm.r", "arm_r"],
	"RightLowerArm": ["rightforearm", "lowerarm_r", "rightlowerarm", "r_forearm", "forearm.r", "forearm_r"],
	"RightHand": ["righthand", "hand_r", "r_hand", "hand.r"],
	"LeftUpperLeg": ["leftupleg", "thigh_l", "leftupperleg", "l_thigh", "thigh.l", "upperleg_l"],
	"LeftLowerLeg": ["leftleg", "calf_l", "leftlowerleg", "l_calf", "shin.l", "lowerleg_l", "shin_l"],
	"LeftFoot": ["leftfoot", "foot_l", "l_foot", "foot.l"],
	"LeftToes": ["lefttoebase", "ball_l", "lefttoes", "toe_l", "toes_l", "toe.l"],
	"RightUpperLeg": ["rightupleg", "thigh_r", "rightupperleg", "r_thigh", "thigh.r", "upperleg_r"],
	"RightLowerLeg": ["rightleg", "calf_r", "rightlowerleg", "r_calf", "shin.r", "lowerleg_r", "shin_r"],
	"RightFoot": ["rightfoot", "foot_r", "r_foot", "foot.r"],
	"RightToes": ["righttoebase", "ball_r", "righttoes", "toe_r", "toes_r", "toe.r"],
}
const ESSENTIELS := ["Hips", "Head", "LeftUpperArm", "LeftHand", "RightUpperArm", "RightHand", "LeftUpperLeg", "LeftFoot", "RightUpperLeg", "RightFoot"]
const IGNORES := [".godot", "web", "navigx", "addons", "captures-test", "captures-steam"]


func _simple(nom: String) -> String:
	var n := nom.to_lower()
	for prefixe in ["mixamorig:", "mixamorig_", "mixamorig", "armature_", "bip01_", "bip01 ", "def-", "def_"]:
		if n.begins_with(prefixe):
			n = n.substr(prefixe.length())
	return n.replace(" ", "").replace("-", "_")


func _fichiers(dossier: String, liste: Array) -> void:
	var d := DirAccess.open(dossier)
	if d == null:
		return
	for f in d.get_files():
		if f.get_extension().to_lower() in ["glb", "gltf", "fbx"]:
			liste.append(dossier.path_join(f))
	for s in d.get_directories():
		if not (s in IGNORES) and not s.begins_with("."):
			_fichiers(dossier.path_join(s), liste)


func _relier(sq: Skeleton3D) -> Dictionary:
	var lien := {}
	var pris := {}
	for profil in SYNONYMES:
		for c in SYNONYMES[profil]:
			for i in sq.get_bone_count():
				var vrai := sq.get_bone_name(i)
				if not pris.has(vrai) and _simple(vrai) == c:
					lien[profil] = vrai
					pris[vrai] = true
					break
			if lien.has(profil):
				break
	return lien


func _initialize() -> void:
	var rapport := {"relies": [], "pas_humain": [], "deja": [], "vus": {}}
	# On ne relit pas les fichiers déjà vus et pas modifiés depuis (un projet peut avoir des centaines de décors).
	var avant: Dictionary = {}
	if FileAccess.file_exists("res://navigx/os/rapport.json"):
		var vieux = JSON.parse_string(FileAccess.get_file_as_string("res://navigx/os/rapport.json"))
		if vieux is Dictionary and vieux.get("vus") is Dictionary:
			avant = vieux.vus
	var liste: Array = []
	_fichiers("res://", liste)
	DirAccess.make_dir_recursive_absolute("res://navigx/os")
	for f in liste:
		var quand := str(FileAccess.get_modified_time(f))
		rapport.vus[f] = quand
		if avant.get(f, "") == quand:
			continue
		var imp := ConfigFile.new()
		if imp.load(f + ".import") != OK:
			continue
		var sous: Dictionary = imp.get_value("params", "_subresources", {})
		var noeuds: Dictionary = sous.get("nodes", {})
		var deja := false
		for cle in noeuds:
			if (noeuds[cle] as Dictionary).has("retarget/bone_map"):
				deja = true
		if deja:
			rapport.deja.append(f)
			continue
		var scene := load(f) as PackedScene
		if scene == null:
			continue
		var racine := scene.instantiate()
		var sqs := racine.find_children("*", "Skeleton3D", true, false)
		if sqs.is_empty():
			racine.free()
			continue
		var sq := sqs[0] as Skeleton3D
		var lien := _relier(sq)
		var manque := ESSENTIELS.filter(func(e): return not lien.has(e))
		if not manque.is_empty():
			rapport.pas_humain.append({"fichier": f, "os_manquants": manque})
			racine.free()
			continue
		var carte := BoneMap.new()
		carte.profile = SkeletonProfileHumanoid.new()
		for profil in lien:
			carte.set_skeleton_bone_name(profil, lien[profil])
		var nom_carte := "res://navigx/os/%s.tres" % f.trim_prefix("res://").replace("/", "_").get_basename()
		ResourceSaver.save(carte, nom_carte)
		var chemin := "PATH:" + str(racine.get_path_to(sq))
		var reglage: Dictionary = noeuds.get(chemin, {})
		reglage["retarget/bone_map"] = load(nom_carte)
		noeuds[chemin] = reglage
		sous["nodes"] = noeuds
		imp.set_value("params", "_subresources", sous)
		imp.save(f + ".import")
		rapport.relies.append({"fichier": f, "os_relies": lien.size()})
		racine.free()
	var r := FileAccess.open("res://navigx/os/rapport.json", FileAccess.WRITE)
	r.store_string(JSON.stringify(rapport, "  "))
	r.close()
	print("NAVIGX_OS: ", JSON.stringify({"relies": rapport.relies, "pas_humain": rapport.pas_humain}))
	quit()
