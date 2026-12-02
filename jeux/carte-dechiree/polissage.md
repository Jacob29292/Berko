# Polissage : la tranche verticale « le port au coucher du soleil »

Consigne de Jacob (2 déc. 2026) : perfectionner ce qui existe avant de bâtir plus. Barre : un grand studio de jeu stylisé
(principes seulement, jamais le design). Méthode : **un seul coin** poussé au niveau final, le port avec le navire amarré et le
village, au coucher du soleil. Le reste de l'île attend. Chaque rendu est jugé contre les principes ci-dessous, pas contre la
version d'avant.

## 0. Reprise (2 déc. 2026, 16 h UTC) : état et reste à faire

État : les quatre maisons sont au style jeu ; maison longue au 3e saut (bc431fb) ; 31 objets gonflés. Tous les tests sans fenêtre passaient à bc431fb. Scripts : outils/blender/kit/maison_stylee.py (HERO = longue), objets_port.py, decor_soir.py (--style --gros-plans), outils/blender/peindre_tuiles.py PUIS outils/blender/tuiles_relief.py (dans cet ordre, toujours les deux), verif_pose.py. « Avant » : blender/kit/maison_*_avant*.glb.

Consigne de Jacob : améliorer ce qui existe, ne rien ajouter. Avant / après au même cadrage, ensemble et gros plans.

Couleurs (Jacob, 2 déc. 2026, captures du village) : il préfère la palette de JOUR au coucher de soleil. Juger et montrer en lumière de jour.

Reste à faire, dans l'ordre :
Fait au 4e saut (2 déc.) : points 1 à 4, allègement partiel (41 886 dehors, cible 35 000 pas atteinte), jeu de jour par défaut (--lumiere=soir pour le soir). Contrôle en plus : verif_maison.py.

1. Murs : bombement et coins usés dans la géométrie, fissures en creux, motif non répété au pignon.
2. Cheminée : couronnement arrondi (aujourd'hui en marches), suie lisible.
3. Fenêtres : garder le reflet, remettre la lueur chaude du soir (mélange selon l'angle).
4. Défauts : filet qui traverse un volet, taches sombres entre planches des volets, eau du tonneau qui brille (matière « ciel » : changer de matière).
5. Alléger la maison longue : 64 446 dehors, 33 720 dedans, 20 945 plantes ; viser 35 000 dehors ou moins.
6. Puis même niveau pour trapue (18 804 dehors), en L (21 823), à étage (21 021), sans rien ajouter. (2e saut « ancrage » des trois : annulé par Jacob.)
7. Puis port : quai, chaussée, escalier.

Vu dans le vrai jeu (captures du 2 déc., rendus/jeu/ : jour_v* et soir_v*, bureau invisible, 0 fenêtre sur le bureau de Jacob) :
- Le nouvel ombrage, le relief et la fumée fonctionnent ; aucune erreur dans le journal ; 215 à 255 images/s en 1280 × 720 le soir.
- Soir : ombre trop rouge et trop dense, maisons presque illisibles à contre-jour (trapue, en L, à étage) ; image trop rose.
- Trous visibles le long de la rive de toit de la maison en L, vue de la place (soir et jour v8).
- Jour : façade de la maison longue presque noire à l'ombre (v4) ; la lanterne éclaire fort en plein jour.
- Flanc du navire au quai : grand panneau crème vide et nu, créneaux blancs (v10).
- Terre autour de la maison longue : plaques isolées qui sortent de l'herbe (v4) ; talus raide à l'est de la maison.
- Herbe très clairsemée, sol en aplats, touffes posées sur le pavage de la place ; plage nue ; ponton et quai raides.
- Pas vu : maison dedans la nuit, port la nuit, navire en mer.

## 1. Comment un studio le fait, et ce que ça impose ici

Sources lues par extraits de recherche, pas en entier : voir § 4. Ce qui est marqué (métier) est une pratique courante que je
n'ai pas sourcée.

| Élément | Le principe | Ce qu'on doit voir au port | Écart aujourd'hui |
|---|---|---|---|
| **Formes** | Environ 70 % de l'effort sur la silhouette, 20 % sur les formes moyennes, 10 % sur le détail [2]. Déformer les objets pour styliser [3] | Chaque maison se reconnaît en ombre ; toits, souches et murs ont leur propre penchement | 4 cabanes identiques : une seule silhouette répétée |
| **Peinture** | Dégradés peints qui renforcent le volume [4] ; arêtes ébréchées, isolées puis mélangées [5] ; trois échelles de variation (métier) | Bas des murs assombri et verdi, haut délavé ; traces de coulures ; arêtes claires cassées | Teinte par pierre et arête claire, mais aucun dégradé sur l'ensemble du bâtiment |
| **Lumière** | Peu de sources, chaudes contre froides ; ombres colorées, jamais noires (métier) | Soleil bas à l'ouest, côté ombre bleu-violet lisible, fenêtres allumées | Image entière rose : le chaud mange le froid |
| **Eau** | Houle calculée, puis techniques de style par-dessus ; l'écume dépend de l'état : mer calme = écume seulement contre les objets [1] | Vaguelettes contre le quai, les bittes, la coque ; liseré qui respire | Liseré par la profondeur seulement : il suit mal les murs droits, ce que la méthode a pour limite connue [6] |
| **Écume au quai** | Un masque de distance (maillage ou champ), pas la profondeur d'écran seule [6] | Bande irrégulière de 0,3 à 1,2 m qui avance et recule, éclaboussures aux angles | Absente |
| **Herbe** | Regroupée en touffes par un bruit qui change hauteur, couleur et direction ; rafales qui défilent, plus un balancement [7] | Plaques d'herbe haute contre les murs, vagues de vent lisibles | Touffes isolées, vent identique partout |
| **Cordages** | Traités comme un sujet à part entière [1] (le mot figure dans les mots-clés de la conférence) | Torons visibles, mou juste, nœuds aux attaches | Tubes lisses ; pas de nœud |
| **Nuages** | Formes dirigées par l'artiste [1] | Une masse claire derrière le Menez, du vide derrière le mât | Ciel du style par défaut |
| **Vie** | Toujours quelque chose qui bouge à trois distances (métier) | Goélands, fumée des souches, linge, pavillon, lanternes | Rien ne bouge sauf l'herbe et l'eau |
| **Habité** | Chaque objet raconte un usage (métier) | Casiers, filets, barriques, barque tirée au sec, bois empilé | Port vide |

## 1 bis. Langage de formes (2 déc. 2026, retour de Jacob : « des maquettes de prototype »)

Ce qui fait « jeu » et pas « maquette ». Principes seulement ; aucun dessin repris.

| Principe | Source | Règle chiffrée pour nos maisons |
|---|---|---|
| Décider le sentiment d'abord, puis la forme : rond = accueillant, pointu = hostile. Silhouette testée de loin | Mellott, 80.lv [8] | Maison de pêcheur : ronde, lourde, affaissée. Doit se reconnaître en noir à 60 m |
| Volumes trapus et angles cassés plutôt que bruit réaliste ; la maquette de formes doit se lire de près comme de loin | Fontaine, 80.lv [9] | Pierres de 0,55 à 1,15 m, pas de petite maçonnerie ; aucun côté parallèle à son vis-à-vis |
| Objets légèrement surdimensionnés, avec un humain pour repère | Stolyarova, 80.lv [10] | Cadres, linteaux, rives : épaisseur ×1,5 à 2 ; mannequin 1,77 m dans chaque image |
| Géométrie ajoutée seulement là où la silhouette change (base évasée des piliers) | McMeekin, 80.lv [11] | Murs évasés au pied (22 cm), cheminée évasée, chaume à gros étages |
| Sculpter les grandes formes ; le détail fin ne se voit pas à distance de jeu | Koepp, 80.lv [12] | Gros biseaux (4 à 9 cm) sur toute arête vue, normales pondérées ; pas de rainure sous 3 cm |
| Gros biseaux visibles de loin = arêtes douces et silhouette plus intéressante | Barrett (extrait de recherche, article non lu) | idem |
| Éléments resserrés vers le haut pour se lire selon la caméra | artiste 80.lv (extrait de recherche) | Fruit des murs, souche qui s'affine |
| Valeurs voulues : le clair attire, le foncé recule ; dégradé du bas foncé vers le haut clair | Mellott [8] ; guide Dota 2 de Valve (extrait de recherche, page non lisible) | Bas ×0,55 et violet, haut ×1,15 et chaud |
| Peindre dans l'ordre : occlusion et arêtes cuites, aplats, grands détails, variation de teinte, lumières | McMeekin [11] | Ordre suivi par la cuisson couleur |
| Lumières chaudes, ombres froides ; vérifier les valeurs en gris | Stolyarova [10] | Creux violet sombre, arêtes crème |
| Jamais noir pur ni blanc pur | guide VFX de Riot (extrait de recherche) | Peinture bornée entre 0,08 et 0,92 |
| Une teinte d'accent pour détacher l'architecture ; peu de couleurs | Koepp [12], McMeekin [11] | Bleu des boiseries contre chaume doré et chaux crème |
| Un soleil fort, un ciel bleu, pas de brume qui aplatit | Koepp [12] | Décor du soir : soleil bas chaud, ciel bleu-violet |

Pas trouvé : un guide public d'environnement de Riot ou de Blizzard. Rare 2018 [1] : parle d'eau, de nuages et de cordages, pas de maisons ; déjà lu plus haut.

## 2. Défauts connus, classés par ce qui se voit le plus en jouant au port

Vu = constaté sur une image. Non vu = écrit sans image.

1. **Port et village vides** (vu) : aucun objet, aucune vie.
2. **Village** : quatre plans, murs, toits et cheminées différents (maisons.py) ; remplace les cabanes a à d.
3. **Soir trop rose et uniforme** (vu) : pierre rose, côté ombre peu lisible.
4. **Eau contre le quai et la coque sans écume ni clapot** (vu de loin).
5. **Ponton : bloc gris** (vu dans la géométrie).
6. **Cordages lisses** (vu) ; nez de marche trop clairs (vu) ; amarres (non vu).
7. **Murs sans dégradé ni salissure** (vu).
8. **Herbe clairsemée, sol en aplats** (vu) ; raccord plage / herbe (non revu).
9. **Flammes et bruyère** (non vu).
10. **Navire** : raccord passerelle / pavois quand il tangue (non vu) ; voiles ferlées au quai (non vu) ; audit strict des cordages pas relancé depuis le 2 déc.
11. **Faces noires** : 0 (cause : îlots de lumière sous 6 texels et faces enfouies ; faces cachées retirées, îlots grossis, recuit).
12. **Falaises** : pointes d'herbe aux angles rentrants (vu).
13. **Caméra à la barre, personnage au poste** (non vu) ; le personnage ne pose pas les mains.
14. **Carte** : à plat à l'écran, pas tenue en main ; pas au niveau « objet de trésor ».
15. **Saut de LOD, nuit** (non vu).
16. **Phare** : 11 rayons sur 20 000 sortent, vers le sol ; 3 regardés. Pas de dallage au rez-de-chaussée.
17. **Cabane** : 1 rayon sur 40 000 sort.
18. **Marche** : 43 courses au hasard sur l'île, 0 endroit coincé ; 1 point à 61 cm sous la hauteur calculée, en (41, 120), au talus d'une cabane (le maillage est plus grossier que le calcul).

19. **Maisons stylées (longue, trapue)** : 30 326 et 34 736 triangles, meubles compris (cible 25 000 dépassée) ; les pierres du foyer tirent au violet ; pas vues dans le jeu ; maison en L et maison à étage encore à l'ancien style ; objets posés (P3) encore à l'ancien style.

## 3. Ordre de travail

Sans images du jeu, on avance d'abord sur ce que Blender permet de juger.

- [x] Méthodes et liste (ce fichier).
- [x] P1 Cordages en torons, ponton, nez de marche, faces noires (jugé dans Blender).
- [x] P2 Trois silhouettes de cabane en plus, dégradés et salissures sur les murs (jugé dans Blender).
- [ ] P3 Port habité : 31 objets faits, 110 posés (quai, plage, village, dedans) ; **en pause** le temps de la passe « langage de formes » (§ 1 bis).
- [ ] P4 Eau : masque de distance au quai et à la coque, clapot, éclaboussures (**captures**).
- [ ] P5 Lumière du soir : équilibre chaud / froid, ciel, fenêtres (**captures**).
- [ ] P6 Vie : goélands, fumée, pavillon, linge, vent en rafales (**captures**).
- [ ] P7 Herbe et sol du village (**captures**).
- [ ] P8 Carte « objet de trésor ».

## 4. Sources

1. Ang et al., « The Technical Art of Sea of Thieves », SIGGRAPH 2018 Talks : <https://history.siggraph.org/wp-content/uploads/2022/09/2018-Talks-Ang_The-Technical-Art-of-Sea-of-Thieves.pdf>
2. 80.lv, « Breakdown: Building Lived-In Stylized Viking Environment in 3D » et articles voisins (répartition 70-20-10 ; l'extrait de recherche ne dit pas lequel) : <https://80.lv/articles/breakdown-building-lived-in-stylized-viking-environment-in-3d>
3. 80.lv, « Stylized Look in Environment Design » (attribution non vérifiée) : <https://80.lv/articles/stylized-look-in-environment-design>
4. 80.lv, « Turning 2D Concept Art Into a Detailed, Painterly 3D World » (attribution non vérifiée) : <https://80.lv/articles/turning-2d-concept-art-into-a-detailed-painterly-3d-world>
5. 80.lv, « Stylized Tiling Texture Workflow » (attribution non vérifiée) : <https://80.lv/articles/stylized-tiling-texture-workflow>
6. Écume par profondeur d'écran et ses limites : <https://forums.unrealengine.com/t/stylised-shoreline-effect/57830/15> ; écume animée par carte de flux : <https://gamedev.net/shaderlab/53-foam-with-flow-mapping/>
7. « Procedural Grass in Ghost of Tsushima », GDC 2021, lu par un résumé : <https://threadreaderapp.com/scrolly/1688939411575119872> ; vent en deux couches : <https://blog.playstation.com/?p=345372>
8. Dylan Mellott, « Stylized 3D Art Philosophy » : <https://80.lv/articles/001agt-stylized-3d-art-philosophy-from-dylan-mellott>
9. Stéphane Fontaine, « Stylized Meshes and Textures for Games » : <https://80.lv/articles/stylized-meshes-and-textures-for-games>
10. Jane Stolyarova-DeSiena, « Herbalist's Cabin » : <https://80.lv/articles/herbalist-s-cabin-stylized-modeling-and-props-creation-tips>
11. Angus McMeekin, « Creating a Hand-Painted Dwarven Feast Hall » : <https://80.lv/articles/creating-a-hand-painted-dwarwen-feast-hall>
12. Tobias Koepp, « Simple Stylized Approach to Environments » : <https://80.lv/articles/simple-stylized-approach-to-environments/>
