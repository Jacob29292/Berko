# Revue « directeur artistique » n° 3 — L'île du phare (1er décembre 2026)

Méthode : une vraie partie jouée par le testeur (outils/testeur.gd, caméra du jeu à hauteur de joueur, crabes actifs,
318 images : plage, quai, épave, ruines, grotte, cabane dehors et dedans, sentier, phare bas, rallumage, aube) et le
tour libre (outils/video_tour.gd, 350 images : grotte, phare de l'extérieur, rez-de-chaussée, escalier, salle du
gardien, balcon, 5 vues larges). J'ai regardé les planches des 668 images puis ~50 images en grand.
Planches : captures/revue-da-3/.

Classement : ce qui casse le plus l'illusion en premier.

## 1. Une grande annonce jaune plein écran (« La lentille est complète. Va au phare. »)
Vu : testeur 100-102, au 3e coffre. Un texte d'interface géant par-dessus le monde, alors que tout le reste du jeu
parle dans le monde (indication peinte, éclats sur la ceinture, carte en papier). C'est la seule chose qui sort le
joueur de l'île.
Comme un studio : un signal « diégétique ». Le gardien lève les yeux vers le phare, la lampe du phare palpite une fois
dans la nuit, et une courte indication peinte au-dessus de lui (« Au phare ! ») ; rien d'écrit en plein écran.
→ **Corrigé** (voir plus bas).

## 2. La caméra s'écrase contre le décor pendant les combats près de la cabane
Vu : testeur 118-137, 153-173 (≈ 20 s cumulées). Le gardien se bat dos à la cabane ou contre les caisses : la caméra
recule dans le mur, le chapeau (en trame) et la lanterne de la caisse remplissent la moitié de l'écran.
Comme un studio : quand il n'y a pas la place derrière, la caméra ne rentre pas « dans » le personnage : elle monte et
regarde plus vers le bas (au-dessus de l'épaule, par-dessus la tête), et les objets entre la caméra et le personnage
s'effacent en entier (pas seulement le chapeau).
→ **Corrigé**.

## 3. Les crabes sont des clones identiques, en paquets
Vu : testeur 150, 156, 199, 214, 222. Cinq ou six crabes rouges de même taille, même teinte, même pose, collés.
L'œil voit la copie tout de suite.
Comme un studio : variation par individu (taille ± 20 %, teinte de carapace du rouge brique à l'orange brûlé, une
patine plus claire sur le dos des vieux), un léger décalage d'animation, et jamais deux crabes exactement l'un sur l'autre.
→ **Corrigé**.

## 4. Les « pierres du sentier » ressemblent à des cubes de test
Vu : testeur 62, 79, 186, 199, 288. Petites boîtes gris-beige aux arêtes nettes, toutes de la même forme, posées sur
l'herbe le long du chemin : on dirait des repères de développeur.
Comme un studio : des galets aplatis et irréguliers, à moitié enfoncés, de la couleur de la roche de l'île, en petits
groupes (2-4) avec de la mousse ou de l'herbe qui les mange, plus nombreux là où le chemin s'use.
→ **Corrigé**.

## 5. La peinture écaillée du phare fait des trous noirs partout
Vu : tour 116, 145 ; testeur 288, 293, 296. Les écailles sont des taches sombres semées uniformément sur les bandes
blanches et rouges : de loin, la tour paraît criblée de trous ou sale « au hasard ».
Comme un studio : l'usure raconte une histoire. Elle se concentre en bas (embruns), autour de la porte et des fenêtres,
sur le côté face à la mer ; les écailles montrent la pierre claire en dessous (pas du noir), avec quelques coulures de
rouille sous les ferrures.
→ **Corrigé**.

## 6. Le sentier est un ruban brun uni aux bords nets
Vu : testeur 282, 288. Une bande de terre sans relief ni variation qui monte au phare, comme peinte au pochoir.
Comme un studio : bords mangés par l'herbe (irréguliers), deux ornières plus sombres, un peu d'herbe au milieu, des
cailloux dans les creux, la terre plus claire sur les bosses.
Coût : 0 $ (shader du sol). À faire au prochain lot.

## 7. Intérieurs vides et monochromes
Vu : testeur 226-245 (cabane), tour 262 et 291 (salle du gardien). Murs, sol et meubles du même brun ; la salle ronde
du gardien a un lit et une table au milieu d'un grand sol nu ; une marmite d'un bleu vif hors palette.
Comme un studio : « set dressing » par couches : un tapis, des filets et des cordages pendus, des caisses et livres,
des choses posées sur la table, une lumière chaude localisée (bougie) et un coin plus sombre ; couleurs de la palette
(bleu passé, ocre, rouge sombre) en petites touches. Coût : 0 $ (kit).

## 8. Les pierres du cadre de la porte du phare sont devenues des « saucisses »
Vu : testeur 296-301. Après la dernière retouche (pierres inégales), les arêtes sont trop cassées : chaque pierre
paraît ronde et bombée, comme des boudins empilés.
Comme un studio : garder l'irrégularité (longueurs, retraits, teintes) mais des faces planes avec seulement des éclats
aux coins. Coût : 0 $ (KitPierre : casse 1,2-1,6 au lieu de 1,8-2,8).

## 9. Les coquillages blancs se lisent comme des déchets en plastique
Vu : testeur 22, 28. Cônes blancs purs posés sur le sable : on pense gobelets ou bouteilles.
Comme un studio : plus petits, crème et rose pâle, à moitié enfoncés, souvent cassés, groupés à la laisse de mer.
Coût : 0 $ (KitObjets.coquillages, sans changer les tirages au hasard).

## 10. La colline du phare : grandes surfaces vertes et vides
Vu : testeur 282-289. Le chemin du phare traverse une pente d'herbe uniforme avec quelques touffes ; à droite, le haut
de la falaise est un plan gris pâle presque sans détail.
Comme un studio : rythme « grand / moyen / petit » : 2-3 affleurements de roche, des buissons bas couchés par le vent,
des massifs de fleurs, une vieille clôture ou un banc qui raconte qu'on montait ici ; le dessus de falaise avec de
l'herbe rase et des fissures. Coût : 0 $ (kit). Un modèle Meshy de buisson couché par le vent aiderait : ~0,30 $
(non dépensé).

## Aussi noté (moins grave)
- Ruines : le même motif de fissure en spirale sur chaque bloc (tour 104) → décaler le motif par bloc.
- Salle du gardien : le bleu de la caisse posée dans l'escalier ressort trop (tour 204).
- Le pied des pilotis de la cabane : blocs gris identiques (testeur 15, 57).

## Corrections faites, avant/après regardés (0 $)
Images : captures/revue-da-3/N-…-avant-apres.jpg (à gauche avant, à droite après).

1. **Annonce plein écran → dans le monde.** main.gd : plus de NavigxUI.annonce au 3e éclat. Le gardien reçoit une
   indication peinte « Au phare ! » au-dessus de lui pendant 4 s (joueur.message_monde, même texte peint que
   « E ouvrir »), et la lampe du phare palpite deux fois. Vérifié : plus aucun texte plein écran. La palpitation de
   la lampe n'apparaît pas dans le cadrage de la capture : elle n'est pas encore vérifiée à l'image.
   Reste une annonce plein écran : « Tu t'es évanoui… » (quand on perd), à revoir avec le même principe.
2. **Caméra contre la cabane : PAS corrigé.** Deux essais dans NavigxCamera : (a) la caméra monte et regarde par-dessus
   la tête quand le bras est comprimé, (b) des « moustaches » qui la tournent vers le côté libre. Regardés à l'image
   (2-camera-essai-refuse.jpg) : dos à un mur, la caméra finit au-dessus du chapeau et c'est pire. Les deux sont
   retirés ; la caméra du kit est identique à avant. Pour le prochain lot : faire comme les jeux à la 3e personne,
   déplacer le personnage à gauche ou à droite dans l'image (changer d'épaule selon le côté libre) et effacer en
   entier le personnage et les objets à moins de 1 m de la caméra, puis le vérifier sur les images 118-173 du testeur.
3. **Crabes clones → individus.** NavigxCrabe : taille de 0,75 à 1,22 ; NavigxCreaturePattes : teinte de la carapace
   tirée par crabe (de brique sombre à orange brûlé). Les tailles se voient bien ; la teinte, peu, sous la lune.
4. **Cubes de test → galets.** main.gd `_pierres_du_sentier` : groupes de 2 à 4 galets à facettes, aplatis, à moitié
   enfoncés, couleur de la roche de l'île avec un peu de mousse dessus, un seul maillage pour tous (coût nul).
   (Piège noté : KitObjets.ellipsoide est à l'envers pour le lot peint ; on le retourne par un miroir.)
5. **Peinture du phare.** navigx_phare_mur.gdshader : plus d'éclats semés partout ; l'usure est en bas, autour des
   ouvertures et dans quelques grandes zones battues par le vent ; sous l'enduit on voit la pierre claire, le liseré
   est plus doux.
6. **(à la place du 2) Le sentier.** ile_sol.gdshader : bords mangés par l'herbe à deux échelles, deux ornières plus
   sombres, des plaques d'herbe au milieu (un chemin à deux traces), terre plus claire sur les bosses. Calculé
   seulement là où il y a le sentier (le sol couvre tout l'écran).

Tests : placement 0, rives 0 piège, partie complète TOUT OK (projet et exe), tournée caméra 0/1622, essai 0/801 et
placement 0, npm test 59/59. Images par seconde (jeu exporté, qualité Bas, RTX 4090 Laptop) sur 5 mesures : 259,
252, 259, 260, 252. La carte graphique n'est pas la limite (2,1 ms par image, elle tiendrait environ 470 i/s) :
c'est le processeur. Depuis ce matin la moyenne est passée d'environ 272 à environ 255. À faire au prochain lot :
une passe de profilage du processeur (crabes, vie de nuit, test des obstacles de la caméra).

## Caméra : état arrêté pour décembre (lot du 1er décembre, 986e985)
Testeur (même partie à chaque lancer, seed fixe) : obstacle > 25 % de l'image : 2 images sur 1469 (une contre la
toiture de la cabane quand la caméra plonge au-dessus du gardien, une contre les piliers de l'arche des ruines) ;
caméra à moins de 1,5 m de la tête dehors : 27 images, toutes en plongée de 3/4 (le gardien et son chapeau visibles,
jamais la tête nue). Gardien effacé : 0. Rendement trop faible pour continuer ce mois-ci.
