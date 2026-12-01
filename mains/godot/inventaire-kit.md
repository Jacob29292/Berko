# Ce que « L'île du phare » apprend au kit Navigx (inventaire du 1er décembre 2026)

Classement : **déplacé tel quel** (fait ce jour, copié dans chaque nouveau projet Godot) · **à généraliser** (marche
sur l'île, mais lié à son plan, à son joueur ou à ses lieux : il faut une API avant de le mettre dans le kit) ·
**propre au jeu** (reste dans le jeu).

## Déplacé tel quel (mains/godot/modele/navigx/)
| Fichier du kit | Avant (île) | Rôle |
|---|---|---|
| navigx_peint.gdshader | scripts/peint.gdshader | shader « peint » : arêtes usées, creux sombres, pinceau, veinage/nœuds/cernes, fissures de pierre, mousse au pied, éclats d'arête, **fondu tramé** (instance uniform `fondu`) |
| navigx_kit_bois.gd (KitBois) | scripts/kit_bois.gd | planches, murs à poteaux, planchers, toits, escaliers, meubles, boîtes à fil du bois |
| navigx_kit_objets.gd (KitObjets) | scripts/kit_objets.gd | tonneau, caisse, bouée, ancre, rame, lanternes (dont **lanterne tenue en main** lisible de dos), casier, filet, barque, ciré pendu… |
| navigx_kit_decor.gd (KitDecor) | scripts/kit_decor.gd | quai sur pilotis (**échelle praticable**), ruines, épave, entrée de grotte ; convention `jeu.hauteur(x, z)` |
| navigx_kit_pierre.gd (KitPierre) | scripts/kit_pierre.gd | blocs aux arêtes cassées, murs, planchers ronds, tour de phare complète |
| navigx_kit_roche.gd (KitRoche) | scripts/kit_roche.gd | rochers et pans de falaise |
| navigx_kit_vege.gd (KitVege) + navigx_feuille.gdshader | scripts/kit_vege.gd, feuille.gdshader | palmiers au vent (collision caméra du tronc) |
| navigx_phare_mur/sol.gdshader | scripts/phare_*.gdshader | maçonnerie et dallage du phare |
| navigx_flotte.gd | scripts/flotte.gd | objet qui flotte sur la houle |
| navigx_test_fps.gd | outils/mesure_fps_auto.gd | i/s et temps GPU, **aussi dans le jeu exporté** (`-- --mesure-fps`) |
| navigx_test_rives.gd | outils/verif_rives.gd | aucun bassin d'eau sans berge où remonter |
| navigx_camera.gd (mis à jour) | — | collisions caméra sur la couche 2 (troncs, poteaux, mâts), tête toujours dans le cadre |

Vérifié : mêmes images avant/après pour les gros plans bois, pierre, quai, épave, ruines (écart 0) ; gros plan du gardien
écart 2-3/255 (sa respiration et sa lanterne ont une part de hasard, déjà 0,35 entre deux lancers avant). Tests de l'île
verts : placement, rives, partie complète, caméra.

## À généraliser (prochain lot, avec une API)
- **Caméra épaule d'intérieur + fondu tramé du chapeau + anticipation des portes** (joueur.gd `_camera_interieur`) → un
  mode « intérieur » dans NavigxCamera (détection des bâtiments par méta, réglages de recul/hauteur).
- **Collisions caméra des objets construits** (main.gd `_obstacles_camera`) → fonction du kit appelée après la
  construction de la carte.
- **Interface dans le monde** : indications peintes (Label3D taille max à l'écran), éclats sur la ceinture qui volent
  depuis le coffre, santé lue sur le corps, lanterne-vie → NavigxUI « monde » (aide_monde(objet, texte), etc.).
- **Carte papier** (carte_papier.gd + shader) → NavigxCartePapier lisant les lieux de la carte Navigx au lieu de plan-ile.json.
- **L'aube** (main.gd `aube()`) → NavigxStyle.transition("nuit", "aube", durée).
- **Écume animée** (ecume.gd : gerbes, sillage, pilotis) → avec NavigxOcean.
- **Crabe à pattes IK** (crabe.gd, crabe_corps.gd : 2 attaquants, encerclement, menace) → créature à pattes paramétrable.
- **Gardien vivant** (respiration, regard, blessure) et pieds au sol → NavigxPerso.
- **Outils de test** : test caméra (gardien visible, texte max, chapeau), testeur à hauteur de joueur, film d'une partie,
  tournage, partie automatique intégrée (`--partie-auto`), mesure des pieds : ils connaissent les lieux de l'île
  (cabane, phare, coffres) → leur donner une liste de « points de visite » lue dans la carte.
- **Export** : préréglage Windows + exclusion de ce qui n'est pas chargé (liste par `--verbose`).

## Propre au jeu
main.gd (le niveau), plan/ (plan-ile.json, ile.bin), ile_sol / ile_roche / grotte_teinte (sol et roche de cette île),
gardien_anim.gd (réglages des animations du gardien), batisseur.gd + plan des bâtiments, la partie (coffres, éclats, phare).
