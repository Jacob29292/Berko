# Mesures d'espace du voilier, prises sur le modèle construit, comparées aux minimums de la règle d'espace
# (jeux/carte-dechiree/regle-espace.json). Écrit jeux/carte-dechiree/blender/voilier_mesures.json (lu par le test
# tests/carte-dechiree-espace.test.ts) et affiche VERIF_ESPACE OK ou la liste des fautes.
import json
import os

import coque as C

RACINE = os.path.join(os.path.dirname(__file__), "..", "..", "..", "jeux", "carte-dechiree")
RAYON_MAT = 0.11
EP_PAVOIS = 0.024 + 0.06       # bordé + membrures, à l'intérieur du pavois
ASSISE = 0.6                   # place d'une personne assise sur un banc


def ecrire(objets, tri, budget, poignee_barre, bout_bome, col_bome, sur_mat):
    s_mat = C.s_de(C.MAT_Y)
    y0, y1, dx = C.COCKPIT
    long_banc = (y1 - 0.25) - (y0 + 0.08)
    m = {
        "longueur_coque_m": round(C.LONGUEUR, 2),
        "longueur_hors_tout_m": round(C.LONGUEUR + 2.5, 2),
        "bau_m": round(2 * max(C.demi_largeur(k / 100) for k in range(101)), 2),
        "franc_bord_min_m": round(min(C.livet(k / 100) for k in range(101)), 2),
        "passavant_libre_au_mat_m": round(C.largeur_pont(s_mat) - EP_PAVOIS - RAYON_MAT, 2),
        "bome_au_dessus_du_pont_m": round(col_bome.z - C.pont_z(s_mat) - 0.035, 2),
        "bome_au_dessus_du_cockpit_m": round(bout_bome.z - C.SOLE_Z - 0.07, 2),
        "pavois_au_dessus_du_pont_m": round(C.HAUT_PAVOIS + 0.055 - 0.0, 2),
        "cockpit_longueur_m": round(y1 - y0, 2),
        "cockpit_largeur_m": round(2 * dx, 2),
        "cockpit_places_assises": int(long_banc // ASSISE) * 2,
        "barre_hauteur_au_dessus_du_plancher_m": round(poignee_barre.z - C.SOLE_Z, 2),
        "barre_distance_au_banc_m": round(abs(poignee_barre.x) + (dx - 0.47), 2),
        "barre_dans_le_cockpit": bool(y0 < poignee_barre.y < y1),
        "mat_au_dessus_du_pont_m": C.MAT_HAUT,
        "triangles": tri,
        "budget_triangles": budget,
    }
    with open(os.path.join(RACINE, "regle-espace.json"), encoding="utf-8") as f:
        regle = json.load(f)["voilier"]
    fautes = []
    for cle, mini in regle.get("min", {}).items():
        if m[cle] < mini:
            fautes.append("%s = %s < %s" % (cle, m[cle], mini))
    for cle, maxi in regle.get("max", {}).items():
        if m[cle] > maxi:
            fautes.append("%s = %s > %s" % (cle, m[cle], maxi))
    if not m["barre_dans_le_cockpit"]:
        fautes.append("la poignée de la barre n'est pas au-dessus du cockpit")
    m["verification"] = "OK" if not fautes else fautes
    with open(os.path.join(RACINE, "blender", "voilier_mesures.json"), "w", encoding="utf-8") as f:
        json.dump(m, f, ensure_ascii=False, indent=2)
    for k, v in m.items():
        if k not in ("triangles", "budget_triangles"):
            print("MESURE", k, v)
    print("VERIF_ESPACE", "OK" if not fautes else "FAUTES : " + " ; ".join(fautes))
    return m
