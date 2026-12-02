# Vérifie un .glb exporté par Blender avant de l'importer dans Godot : UV, texture embarquée, échelle en mètres,
# Y vers le haut (bornes), origine en bas. Usage : python -I outils/blender/verifier_glb.py fichier.glb [hauteur_attendue]
import json
import struct
import sys

chemin = sys.argv[1]
hauteur_attendue = float(sys.argv[2]) if len(sys.argv) > 2 else None
data = open(chemin, "rb").read()
magie, version, _ = struct.unpack_from("<4sII", data, 0)
assert magie == b"glTF" and version == 2, "pas un glb 2.0"
lg, typ = struct.unpack_from("<II", data, 12)
gltf = json.loads(data[20:20 + lg])
fautes = []
mini = [1e9] * 3
maxi = [-1e9] * 3
uv = 0
for m in gltf.get("meshes", []):
    for p in m["primitives"]:
        a = p["attributes"]
        if "TEXCOORD_0" in a:
            uv += 1
        acc = gltf["accessors"][a["POSITION"]]
        for i in range(3):
            mini[i] = min(mini[i], acc["min"][i])
            maxi[i] = max(maxi[i], acc["max"][i])
# Les nœuds : on applique échelle et translation du premier niveau (cas simple : pas de hiérarchie profonde).
for n in gltf.get("nodes", []):
    s = n.get("scale", [1, 1, 1])
    if any(abs(v - 1) > 1e-4 for v in s):
        fautes.append("échelle de nœud non appliquée : %s %s" % (n.get("name"), s))
    if "rotation" in n and any(abs(v) > 1e-4 for v in n["rotation"][:3]):
        fautes.append("rotation de nœud non appliquée : %s" % n.get("name"))
images = gltf.get("images", [])
emb = [im for im in images if "bufferView" in im]
if not uv:
    fautes.append("pas d'UV (TEXCOORD_0)")
if not images:
    fautes.append("pas de texture")
elif len(emb) != len(images):
    fautes.append("texture non embarquée (uri externe)")
taille = [maxi[i] - mini[i] for i in range(3)]
if abs(mini[1]) > 0.01:
    fautes.append("origine pas en bas : y min = %.3f" % mini[1])
if hauteur_attendue is not None and abs(taille[1] - hauteur_attendue) > 0.02 * max(1.0, hauteur_attendue):
    fautes.append("hauteur %.3f m au lieu de %.3f (Y vers le haut ? mètres ?)" % (taille[1], hauteur_attendue))
print("GLB", chemin)
print("  maillages avec UV :", uv, "| images :", len(images), "dont embarquées :", len(emb),
      [im.get("mimeType") for im in images])
print("  bornes min", [round(v, 3) for v in mini], "max", [round(v, 3) for v in maxi],
      "taille (m)", [round(v, 3) for v in taille])
print("VERIF_GLB", "OK" if not fautes else "FAUTES : " + " ; ".join(fautes))
sys.exit(1 if fautes else 0)
