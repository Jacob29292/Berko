# Ajouté par Navigx : aide pour les personnages en morceaux. Ne pas modifier : Navigx le remplace au besoin.
# Un objet rigide (chapeau, sac, épée, bouclier) se colle à UN os : il suit le corps sans se déformer.
#
# Utilisation :
#   NavigxPerso.attacher(perso, preload("res://modeles/livreur/sac.glb").instantiate(), "dos")
#   NavigxPerso.attacher(perso, chapeau, "tete", Vector3(0, 0.12, 0))
# Os connus (n'importe quel squelette : Meshy, Mixamo, Quaternius…) : tete, cou, dos, hanches,
# main_droite, main_gauche, pied_droit, pied_gauche. On peut aussi donner le vrai nom d'un os.
class_name NavigxPerso
extends RefCounted

const SYNONYMES := {
	"tete": ["head"],
	"cou": ["neck"],
	"dos": ["spine2", "spine_02", "chest", "upperchest", "spine1", "spine_01", "spine"],
	"hanches": ["hips", "pelvis", "root"],
	"main_droite": ["righthand", "hand_r", "hand.r", "r_hand", "handr", "wrist_r", "rightwrist"],
	"main_gauche": ["lefthand", "hand_l", "hand.l", "l_hand", "handl", "wrist_l", "leftwrist"],
	"pied_droit": ["rightfoot", "foot_r", "foot.r", "r_foot", "footr"],
	"pied_gauche": ["leftfoot", "foot_l", "foot.l", "l_foot", "footl"],
}


## Le squelette du personnage (le premier trouvé).
static func squelette(perso: Node) -> Skeleton3D:
	if perso is Skeleton3D:
		return perso
	var t := perso.find_children("*", "Skeleton3D", true, false)
	return t[0] if not t.is_empty() else null


static func _simple(nom: String) -> String:
	var n := nom.to_lower()
	for prefixe in ["mixamorig:", "mixamorig_", "armature_", "bip01_", "def-"]:
		if n.begins_with(prefixe):
			n = n.substr(prefixe.length())
	return n.replace(" ", "").replace("-", "_")


## L'index de l'os voulu (nom Navigx comme « dos », ou vrai nom), ou -1.
static func os(sq: Skeleton3D, voulu: String) -> int:
	var exact := sq.find_bone(voulu)
	if exact >= 0:
		return exact
	var candidats: Array = SYNONYMES.get(voulu, [voulu.to_lower()])
	for c in candidats:
		for i in sq.get_bone_count():
			if _simple(sq.get_bone_name(i)) == c:
				return i
	# Dernier essai : un os qui contient le mot (ex. « Spine02_Bone »).
	for c in candidats:
		for i in sq.get_bone_count():
			if _simple(sq.get_bone_name(i)).contains(c):
				return i
	return -1


## Colle un objet rigide à un os du personnage. Renvoie le BoneAttachment3D (null si l'os n'existe pas).
static func attacher(perso: Node, objet: Node3D, os_voulu: String, decalage := Vector3.ZERO, rotation_deg := Vector3.ZERO) -> BoneAttachment3D:
	var sq := squelette(perso)
	if sq == null:
		push_warning("NavigxPerso : pas de squelette dans %s" % perso.name)
		return null
	var i := os(sq, os_voulu)
	if i < 0:
		push_warning("NavigxPerso : os « %s » introuvable. Os disponibles : %s" % [os_voulu, ", ".join(Array(range(sq.get_bone_count())).map(func(k): return sq.get_bone_name(k)))])
		return null
	var b := BoneAttachment3D.new()
	b.name = "Sur_" + sq.get_bone_name(i).replace(":", "_")
	b.bone_name = sq.get_bone_name(i)
	sq.add_child(b)
	# Le squelette peut être à l'échelle 0,01 (modèle en cm) : on garde la vraie taille de l'objet.
	var echelle := Vector3.ONE
	if sq.is_inside_tree():
		echelle = sq.global_transform.basis.get_scale()
	else:
		var n: Node = sq
		while n is Node3D:
			echelle *= (n as Node3D).scale
			n = n.get_parent()
	b.add_child(objet)
	objet.position = decalage / echelle
	objet.rotation_degrees = rotation_deg
	objet.scale = objet.scale / echelle
	return b
