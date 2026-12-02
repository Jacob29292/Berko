# Polissage : la tranche verticale « le port au coucher du soleil »

Consigne de Jacob (2 déc. 2026) : perfectionner ce qui existe avant de bâtir plus. Barre : un grand studio de jeu stylisé
(principes seulement, jamais le design). Méthode : **un seul coin** poussé au niveau final, le port avec le navire amarré et le
village, au coucher du soleil. Le reste de l'île attend. Chaque rendu est jugé contre les principes ci-dessous, pas contre la
version d'avant.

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

## 2. Défauts connus, classés par ce qui se voit le plus en jouant au port

Vu = constaté sur une image. Non vu = écrit sans image.

1. **Port et village vides** (vu) : aucun objet, aucune vie.
2. **Cabanes identiques** : quatre silhouettes faites (toits, faux aplombs, appentis, porches, volets) ; murs dessous encore du même plan de 8 × 10 m.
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

## 3. Ordre de travail

Sans images du jeu, on avance d'abord sur ce que Blender permet de juger.

- [x] Méthodes et liste (ce fichier).
- [x] P1 Cordages en torons, ponton, nez de marche, faces noires (jugé dans Blender).
- [x] P2 Trois silhouettes de cabane en plus, dégradés et salissures sur les murs (jugé dans Blender).
- [ ] P3 Port habité : casiers, filets, barriques, barque, bois, lanternes (jugé dans Blender).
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
