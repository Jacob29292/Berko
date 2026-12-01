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

## Généralisé avec une API (2e lot, 1er décembre 2026)
| API du kit | Avant (île) | Utilisation |
|---|---|---|
| NavigxCamera.vue_lieu(delta, dedans, reglage) + portes, fondus_pres, groupes_effaces | joueur.gd `_camera_interieur` | dedans : par-dessus l'épaule (0,8 m, tête 1,55 m, -7°, recul 3 m) ; recul ≥ 2,7 m aux portes ; un objet de fondus_pres s'efface en trame tout près ; les membres de groupes_effaces s'effacent à < 1,8 m |
| NavigxCamera.arreter_sur_objets_construits(racine, exclus, groupes_exclus) | main.gd `_obstacles_camera` | objets du kit > 1,2 m : arrêtent la caméra (couche 2), pas le joueur |
| NavigxMonde.indication / montrer / envoler / cristal | joueur.gd | texte peint ≤ 6 % de l'écran, en fondu ; objet qui vole en arc vers le personnage |
| NavigxVivant (SkeletonModifier3D) | gardien_anim.gd `Vivant` | respiration, regard, poids ; blessure 0-1 (dos voûté, souffle court) ; regarder(dir, durée) |
| NavigxCartePapier (hauteur, cadre, titre, chemins, lieux, groupe_marques) | carte_papier.gd | carte tenue à deux mains, côte à la main, dessins « phare/maison/grotte/ruines/ligne », marques barrées |
| NavigxStyle.aube(durée) | main.gd `aube()` | nuit → aube : soleil bas rasant, ciel rose, mer réchauffée, brume au loin |
| NavigxEcume (suivre, hauteur, rochers) + point_de_brisure(rocher, hauteur) | ecume.gd | gerbes sur les rochers, sillage, écume des pilotis du quai |
| NavigxCrabe (cible, centre_fuite, zone_interdite, rayon_poursuite 8 m, attaquants_max 2, peau) + NavigxCreaturePattes | crabe.gd, crabe_corps.gd | crabe à pattes IK, 2 attaquants, les autres tournent en menaçant |
| NavigxBatisseur.construire(jeu, plan, centre, angle) | batisseur.gd | bâtiment de KitBois depuis un plan (cases de 3 m, plafond 3,8 m) ; méta « portes » pour la caméra |
| presetsExport(exclure) (mains/godot/projet.ts) | export_presets.cfg de l'île | Web + Windows, *.json et *.bin inclus |
| navigx_test_camera.gd, navigx_test_placement.gd (+ test_rives, test_fps) | outils de l'île | tests génériques : points de visite (groupe navigx_visite), métas navigx_pose / navigx_solide |

Preuve : mains/godot/essai-kit/ — une île neuve faite seulement avec le kit (relief, mer, quai, cabane, caisse, crabe,
rochers, palmiers, carte, aube, interface dans le monde). Tests : caméra 0 faute sur 800 images (joueur visible, texte
≤ 8 %), placement 0, sortie de l'eau 0 piège, 609 i/s en Bas et 356 en Haut (RTX 4090 Laptop). L'île du phare branchée
sur ces API : gros plans identiques (écart 0 ; gardien 2-3/255, son hasard), tous ses tests verts.

## Le bon look par défaut (3e lot, 1er décembre 2026)
| Ajout du kit | Ce que ça garantit |
|---|---|
| NavigxIle.terrain(parent, hauteur, taille, pas, rochers) + NavigxIle.plage(hauteur) + navigx_sol.gdshader | le bord de l'île entre dans l'eau en pente douce (sable mouillé calculé au pixel, fond, écume de NavigxOcean), jamais une marche nette ; sol peint comme celui de l'île (taches de deux verts, coups de pinceau, bosses sèches, creux sombres, herbe sombre au pied des rochers) |
| navigx_test_rives.gd : « bord de l'eau » | compte les cases du rivage plus raides que 30° (essai : 0 % ; île du phare : 27 %, ses falaises voulues) |
| navigx_test_camera.gd : « textes plats » | tout Label3D visible qui n'est pas une indication NavigxMonde (ni la carte papier) est une faute ; consigne ajoutée dans consignes.ts |
| navigx_camera.gd | plus de saut d'une image : tête recadrée tout de suite si elle sort du cadre, et dernier filet anti-mur (la caméra ne finit jamais dans un objet) |
| navigx_ocean (nuit) | eau peu profonde teintée dans la palette nuit (plus de bleu clair dans les anses) |
| KitPierre / KitDecor | cadre de porte du phare en pierres inégales et usées ; dalles des ruines en roche chaude |

## La vie de la nuit (4e lot, 1er décembre 2026)
| API du kit | Ce que ça fait |
|---|---|
| NavigxVie (cible, hauteur, vent) | un seul nœud pour toute la petite vie ; oiseaux et crabes calculés seulement à moins de 45 m |
| .lucioles(ou) / .lucioles_aux_lanternes(racine, exclus) + navigx_lucioles.gdshader | lucioles qui s'allument et s'éteignent, papillons de nuit autour de la flamme ; tout bouge dans le shader (0 calcul par image) |
| .oiseaux(places) | oiseaux de mer endormis (tête sous l'aile, ils respirent) ; ils s'envolent si on approche à 4,5 m, reviennent quand on est loin |
| .petits_crabes(centre, rayon, nombre) | minuscules crabes du sable ; ils fuient de côté vers l'eau et s'y enfouissent, réapparaissent ailleurs |
| .drapeau(ou, hauteur_mat, couleur, longueur, motif) + navigx_tissu.gdshader | fanion de marin inventé (en pointe, ocre délavé, étoile cousue, bord effiloché ; jamais le drapeau d'un pays) qui bat au vent, mât qui arrête la caméra |
| .fumee(ou) | fumée légère qui monte et part avec le vent (méta « cheminee » d'un NavigxBatisseur) |

Coût mesuré sur l'île du phare exportée, qualité Bas (RTX 4090 Laptop) : 269-270 i/s contre 272 avant.

## Profilage et finitions (5e lot, 1er décembre 2026)
| Changement du kit | Effet |
|---|---|
| navigx_test_fps.gd | affiche aussi le temps des scripts, de la physique, du rendu (processeur), les appels de dessin |
| NavigxCrabe (niveau de détail, propriété hauteur) + NavigxCreaturePattes (pas d'IK immobile) | île du phare en qualité Bas : 258 → ~281 i/s (la physique des 11 crabes faisait 80 % du temps de physique) |
| NavigxCamera : change d'épaule vers le côté libre, efface en trame les petits objets à moins de 1 m | combat dos à la cabane : le gardien reste visible ; tournées caméra 0 faute |
| KitBois : marmite, couverture, tapis, pots, livres ; meubles en noyer et en bois de miel | intérieurs moins vides et moins uniformes |
| KitObjets.coquillages, KitPierre (porte du phare) | coquillages mats et enfoncés ; pierres de porte inégales à faces planes |

## Caméra de combat et finitions (6e lot, 1er décembre 2026)
| Changement du kit | Effet |
|---|---|
| NavigxCamera.groupe_combat / recul_combat / combat | caméra de combat : recule à 4,5 m, monte de 0,6 m, se tourne vers l'ennemi s'il sort du cadre |
| NavigxCamera : joueur jamais effacé ; gros obstacles (> 15 % de l'image, à < 1,6 m) effacés en trame tout de suite, le morceau touché seulement | plus de gardien « fantôme », plus de poteau qui bouche l'image |
| NavigxCamera.part_obstacle / joueur_efface + navigx_test_camera.gd | deux mesures de plus au test caméra (il en faut 0) |
| NavigxCrabe.ecart_min (2,8 m) | les crabes ne s'entassent plus |
| KitBois « tapis » | tapis ovale tressé (catalogne) au shader peint |
| KitPierre (porte du phare) | pierres de taille : faces plates, arêtes vives, un coin éclaté sur quatre, joints de mortier |

## Lumière de nuit (7e lot, 1er décembre 2026)
| API du kit | Effet |
|---|---|
| NavigxLumiere.flaque / flaques_aux_lanternes | flaque de lumière chaude nette au sol sous chaque lanterne (lumière courte, chute plate) |
| NavigxLumiere.reglages_nuit (appelé par NavigxStyle « nuit ») | brume plus dense au loin, brume basse au ras de l'eau, ombres bleu-violet |
| NavigxLumiere.faisceau(racine, ou, direction) | faisceau d'un phare : reflet sur la mer + nuages bas éclairés (shaders navigx_ocean / navigx_ciel) |
| étalonnage « point_noir » (NavigxStyle) | les ombres ne tombent plus au noir pur (bleu-violet très foncé) |
| NavigxLumiere.lisere_personnages + navigx_lisere.gdshader | liseré fin bleu pâle autour des personnages visibles, côté lune (post-traitement, ~5 i/s) |
| NavigxLumiere.contour_personnages (+ instance lisere_lune) | essai de lumière à contre-jour : teinte les tissus rouges en lilas, pas utilisé |
| tests/kit.test.ts + EMPREINTES.json | garde : aucun fichier du kit ne change sans `npm run kit:empreintes` |

## Hors de l'île (2e scène test, 1er décembre 2026)
NavigxJoueur, NavigxRiviere, NavigxForet, KitCampagne, option « ruine » du bâtisseur, sol sans mer : voir mains/godot/trous-du-kit.md (ce qui manquait, ce qui est réglé, ce qui reste).

## Reste propre à l'île (ou à faire plus tard)
- Les outils de l'île qui connaissent ses lieux (testeur, film d'une partie, tournage, partie automatique) : à refaire
  sur navigx_test_camera (points de visite) le jour où un 2e jeu en a besoin.
- La lanterne-vie, les godets de ceinture, la tenue du gardien : costume du jeu (les API sont dans NavigxMonde / NavigxVivant).

## Propre au jeu
main.gd (le niveau), plan/ (plan-ile.json, ile.bin), ile_sol / ile_roche / grotte_teinte (sol et roche de cette île),
gardien_anim.gd (réglages des animations du gardien), batisseur.gd + plan des bâtiments, la partie (coffres, éclats, phare).
