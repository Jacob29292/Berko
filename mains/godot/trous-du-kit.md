# Les trous du kit Navigx (2e scène test, 1er décembre 2026)

Scène : « une clairière de forêt au crépuscule avec un moulin à eau en ruine et une rivière », faite seulement avec le
kit (aucun fichier de L'île du phare), tout en code. Projet : navigx-jeux/Clairiere ; sources et captures :
mains/godot/essai-foret/. Le but n'était pas un beau jeu mais de voir ce qui manque au kit pour un 2e jeu.

Tests sur la scène : caméra 1 faute sur 1037 images (joueur un instant trop petit ou tête hors du cadre), placement 0
(75 objets), images/s du jeu exporté 444 en Bas, 256 en Haut (RTX 4090 Laptop).

## Ce qui manquait et qui est réglé (dans le kit, avec une API simple)
Classé par importance pour un jeu d'aventure à la 3e personne.

| # | Trou | Réglé par |
|---|---|---|
| 1 | **Aucun joueur prêt** : chaque jeu réécrivait son personnage (capsule, caméra, marche/course, marches, indication). | `NavigxJoueur` (navigx_joueur.gd) : joueur 3e personne complet, silhouette par défaut ou ton modèle, touche E (`action`), `indiquer(texte, ou)`, trouvé par les tests du kit. |
| 2 | **Pas d'eau hors de la mer** : rien pour une rivière ou un ruisseau. | `NavigxRiviere` (+ navigx_riviere.gdshader) : `creuser(hauteur, lit, largeur, profondeur)` creuse le lit avec des berges douces, `creer(parent, lit, largeur)` pose l'eau qui coule, `distance` / `niveau` pour placer les objets. |
| 3 | **Pas d'arbres feuillus** (seulement des palmiers). | `NavigxForet` : `arbre(graine, hauteur)`, `buisson(graine)`, `peupler(parent, hauteur, centre, rayon_vide, rayon, nombre, interdit)` (une clairière au milieu, jamais sur la rivière ni le chemin), `branche(...)` : un vrai cône lisse (KitObjets.fuseau empile des boules : les troncs faisaient des « vis »). |
| 4 | **Le sol supposait la mer au niveau 0** (sable et sable mouillé partout en bas). | `NavigxIle.terrain(..., niveau_eau, largeur_plage)` et `navigx_sol.gdshader` (uniforme `niveau_eau`) : un sol de forêt ou de plaine, sans plage ou avec une petite grève de rivière. |
| 5 | **Pas de bâtiment abandonné** (le bâtisseur ne faisait que des maisons entières). | `NavigxBatisseur` : option de plan `"ruine": 0..1` (pas de toit, plafond en partie tombé, on voit le ciel, planches au sol). Plafond intact : 3,8 m (règle ≥ 3,5 m). |
| 6 | **Rien pour la campagne** (tout était marin). | `KitCampagne` : `roue_a_aubes(rayon, largeur, vitesse)` qui tourne seule, `souche(graine)`. |
| — | Ciel de crépuscule | Déjà là : NavigxStyle `"eclairage": "soir"` (ciel rose-orangé, brume chaude) — rien à ajouter. |

## 2e passe (même jour) : ce qui a été réglé en plus
| Trou | Réglé par |
|---|---|
| Le moulin était une cabane de bois plate | `NavigxBatisseur` : `"materiau": "pierre"` (murs de moellons, chaînes d'angle, linteaux, appuis, mortier en retrait : `KitPierre.mur_pierre`), `"etages": 2` (plancher avec trémie + escalier le long du mur ouest, chaque étage 3,8 m), pignons de pierre (`KitPierre.pignon_pierre`, `KitBois.toit(..., pignons_bois)`), toit à 43° avec `"hauteur_toit": 4.2`. La roue est fixée au mur est, côté rivière. |
| La rivière faisait une route mouillée (carrés, pas de courant) | navigx_riviere.gdshader : bruit à gradients, traînées longues qui suivent le lit (plus vite aux rapides), écume en bouillons au pied d'une chute (pente du lit) et autour des rochers (`creer(..., rochers)`), bords sombres, eau presque opaque. |
| La forêt était une plaine de sucettes | `NavigxForet.arbre(graine, haut, forme)` : rond, haut, penché, sapin, pin ; le tronc se divise en 2-3 branches + branches secondaires ; `fougere()` ; `peupler()` fait une lisière dense (arbres à 2,4 m, sous-bois serré) qui ferme la clairière, puis la forêt et du sous-bois au pied des arbres. |
| Le joueur glissait | `NavigxJoueur` utilise le mannequin animé de la Universal Animation Library (Quaternius, CC0) s'il est dans le projet (res://animations/quaternius/UAL1_Standard.glb) : repos / marche / trot selon la vraie vitesse, cadence adaptée. Sinon la silhouette. |

Mesures de la 2e passe : caméra 3 fautes sur 1037 images (1 vue cachée par l'escalier du moulin, 2 joueur trop
petit), placement 0 (117 objets), 482-483 images/s en Bas (jeu exporté).

## 3e passe (critique DA)
- Moellons de vieux moulin : chaque pierre sa taille, assises qui ondulent, grosses pierres, joints épais, mousse en bas et sous les appuis (KitPierre._moellons).
- Toit d'ardoises en relief pour les bâtiments de pierre (KitBois.toit(..., ardoise)).
- Joueur habillé (chemise, pantalon, bottes, cheveux) au shader peint : couleurs par zone sur le mannequin (NavigxJoueur.tenue).
- Mur de forêt à 25-40 m (troncs serrés, couronnes qui se touchent, hauts buissons devant : peupler(..., mur_a)) et sol forestier (herbes hautes, fleurs, feuilles mortes en MultiMesh : NavigxForet.sol_forestier).
- Rochers de rivière arrondis, moussus, posés sur le lit (KitCampagne.galet).
Reste : l'écume autour des rochers fait des taches, la surface de l'eau laisse voir ses triangles de près ; les joints de pierre sont un peu clairs de près.

## 4e passe (fin de la clairière)
- Murs : mortier sombre (en retrait de 4 cm), pierres serrées (joints de 1 à 3 cm), faces un peu de travers, petits chanfreins ; même chose dedans et sur les pignons. (Un enduit à la chaux par plaques a été essayé dedans : il faisait des pavés, retiré.)
- Écume : un liseré fin collé au rocher et un sillage de fines traînées vers l'aval (coordonnées du lit : NavigxRiviere passe la position de chaque rocher le long du lit au shader). La cause des « taches » : une erreur de parenthèses mettait 25 % d'écume tachetée sur tout le sillage.
- Eau : même vitesse de défilement partout (une vitesse par morceau du ruban décalait le motif à chaque jointure), pente lissée d'un sommet à l'autre, reflets moins nets.

## Ce qui reste (pas réglé dans ce lot)
1. **Bâtiments** : pierre et étage réglés ; il manque les colombages, les tours, les toits à 4 pans et une rampe
   autour de la trémie de l'étage (on peut tomber dans le trou). Le test caméra voit une fois l'escalier boucher la vue.
2. **L'eau de la rivière** : plus de carrés, courant et écume réglés ; pas de vraie cascade (une chute de 0,5 m
   seulement), la roue ne fait pas d'éclaboussures.
3. ~~Le test des rives ne voit que la mer~~ : réglé, il lit les rivières et lacs du kit (voir « Jeu neuf, 2e lot »).
4. **Le sable mouillé du sol suit un seul niveau d'eau** : une rivière qui descend a un niveau qui change ; la grève
   n'est juste qu'à un endroit.
5. **Arbres** : 5 formes réglées ; pas d'arbres morts ni de vent dans les feuillus (NavigxVent n'est pas branché).
6. **Pas d'animaux de forêt** (NavigxVie a des oiseaux de mer et des crabes ; pas de cerf, oiseaux des bois, poissons).
7. **La roue à aubes** se lit mal de face (on voit la tranche) et ne fait pas d'éclaboussures.
8. ~~Le mannequin n'est pas copié par la création de projet~~ : réglé, preparerProjetGodot le prend dans la
   bibliothèque Navigx (voir « Création de projet » plus bas).
9. **Le test caméra** a une faute (joueur un instant trop petit) : la caméra du kit n'est pas encore réglée pour des
   arbres serrés (houppiers qui arrêtent la caméra).

## Création de projet : un jeu NEUF a d'office le kit (déc. 2026)
`preparerProjetGodot` (mains/godot/projet.ts), appelée par le serveur au début d'un chantier Godot, fait maintenant :
- le kit Navigx complet dans navigx/, puis la **garde** : `verifierKitGodot` compare chaque fichier à EMPREINTES.json
  (un kit changé ou incomplet arrête la création) ;
- le **mannequin animé** (UAL1_Standard.glb, Quaternius, CC0, avec licence et fiche) pris dans la bibliothèque Navigx,
  là où NavigxJoueur le cherche ;
- une **scène de départ jouable** (`SCRIPT_DEPART`) : terrain doux peint, NavigxJoueur et sa caméra, 3 rochers marqués
  (placement), 4 points « navigx_visite » (caméra), l'option `-- --mesure-fps` ;
- les préréglages d'export Web et Windows, lecons.md, et les consignes du constructeur disent de faire grandir cette
  scène au lieu de repartir de zéro.
`testerProjetGodot` lance les tests du kit (placement, rives, caméra, images/s) et dit OK ou non.
Preuve : `npm run creer-jeu -- "Prairie neuve" --fps` (sans l'API Claude) → projet créé, importé, kit intact ; placement
0/0, rives 0 piège, caméra 0 faute sur 588 images, 518 i/s en Bas ; le joueur marche (animation Walk) sur le terrain
(jeu-neuf/jeu-neuf-marche.jpg). Test sans Godot : tests/projet-godot.test.ts.

## Ce qui manque encore pour qu'une IA bâtisse un jeu complet à partir de là
1. **Une boucle de jeu toute prête** (plus tard : décembre reste le mois du graphisme) : rien pour les objectifs, l'inventaire, les quêtes, les dialogues, la sauvegarde
   (NavigxUI affiche, mais chaque jeu réécrit ses règles). Il faudrait NavigxQuete / NavigxInventaire / NavigxDialogue.
2. **Ennemis et PNJ génériques** : NavigxCrabe est le seul ; pas de PNJ qui marche, parle, suit un horaire, ni
   d'ennemi humanoïde (le mannequin + les 120 animations UAL le permettraient).
3. **Une partie automatique générique** : `-- --partie-auto` existe seulement pour L'île du phare ; un jeu neuf n'a pas
   de test « on finit le jeu ». Il faudrait un format d'objectifs que le test sait parcourir.
4. ~~Le terrain de départ finit au bord~~ : réglé (NavigxLointain).
5. ~~Le test des rives ne voit que la mer~~ : réglé.
6. **Choisir et habiller les personnages** : NavigxJoueur prend un seul mannequin ; la tenue par zones marche, mais pas
   de visages, de coiffures ni de vêtements en volume ; les autres modèles de la bibliothèque (UniversalBaseCharacters)
   ne sont pas branchés.
7. **Sons et musique** : le kit n'a ni bruits de pas, ni ambiance, ni musique (en attente du choix de Jacob).
8. ~~Mesurer le jeu exporté~~ : réglé (testerProjetGodot exporte puis mesure ; dans l'éditeur seulement si l'export
   échoue, et il le dit).
9. **Autres genres** : le kit sait faire une île, une clairière, un bâtiment ; pas de ville, de donjon, d'intérieur à
   plusieurs pièces reliées, de véhicule ni de vue de dessus.

## Jeu neuf, 2e lot (déc. 2026) : les trous visuels
- **Lointain** (`NavigxLointain.creer(self, hauteur, taille)`) : de la bordure du terrain jusqu'à 2 km, des collines
  (même sol peint que le terrain, roche sur les pentes) et une forêt en silhouettes (sapins et feuillus en 2 MultiMesh,
  par bosquets, plus gros au loin), fondues dans la brume ; pas de collisions ni d'ombres. Dans la scène de départ et la
  clairière. Avant/après vu du sol : jeu-neuf/horizon-avant-apres.jpg ; de haut : jeu-neuf/lointain-de-haut.jpg.
- **Rives** : navigx_test_rives.gd lit chaque eau du kit (groupe « navigx_eaux » : NavigxRiviere, et le nouveau
  NavigxLac, un étang à berges douces) ; il compte à part les berges raides des rivières et lacs et les pièges.
  Vérifié avec un étang (0 berge raide) et un trou à bords droits (le test trouve le piège et ses berges raides).
- **i/s du jeu exporté** : testerProjetGodot fait l'export Windows (export/jeu.exe) puis mesure le jeu exporté en Bas.
- **Test caméra reproductible** : la cause des écarts d'un passage à l'autre était le hasard non fixé (crabes, vent,
  errances tirent avec randf sans graine). Le test fixe maintenant la graine : trois passages identiques. Il donnait alors
  3 vraies fautes sur l'île test (tête sous le bas de l'image pendant une chute d'une marche, caméra à 1,3 m) : la
  caméra du kit plafonne maintenant son retard vertical à 15 cm → 0 faute. Le test écrit le détail de chaque faute
  « joueur trop petit » (taille, position de la tête, distance de la caméra, point de visite).
- **Berges de rivière** : le nouveau test a trouvé 40 % de bords > 30° dans la clairière (la berge était fondue dans la colline). NavigxRiviere.creuser taille maintenant une berge à 19° dans le terrain : 1 % (seulement aux deux bouts du lit, au bord de la carte), 0 piège.
- **Coût** : clairière exportée 406 i/s en Bas avec le lointain (465-473 sans) ; jeu neuf exporté 447 i/s.
Reste : le bord de l'étang se voit comme un polygone de près (64 côtés), les arbres du lointain se ressemblent (2 formes),
le lointain ne suit pas une rivière qui sort du terrain (elle s'arrête au bord).

## Jeu neuf, 3e lot : l'horizon en couches
- **NavigxLointain réécrit en 3 couches** (critique DA : « un mur de sucettes aligné au bord, sans profondeur ») :
  1. proche (bord → ~300 m) : les 5 formes de NavigxForet simplifiées (MultiMesh), lisière irrégulière (18 à 45 m du
     bord), bosquets et trouées ; 2. milieu : collines (jusqu'à ~55 m) couvertes de forêt EN MASSE (surface de cimes
     bosselée, clairières, roche sur les pentes) ; 3. fond (1-3 km) : crêtes « ridged » jusqu'à ~340 m, de plus en plus
     pâles et bleutées. La ligne d'horizon monte et descend. `meta("relief")` donne la hauteur du lointain.
- **Coût** : le shader du sol (5 matières, au pixel) coûtait le plus (mesuré en enlevant une couche à la fois). Le sol
  peint ne dépasse plus le bord que de 20 m ; tout le reste prend un matériau à couleurs de sommets éclairé par sommet.
  Jeu neuf exporté, Bas : 448 i/s avec, 482 sans (2 mesures chacun) → −7 % (avant : −16 %).
- **Étang** : le bord vient du sol au pixel (profondeur d'eau lue dans le shader : l'eau s'efface sur 25 cm et fait une
  fine ligne d'écume), plus de polygone ; la rive est irrégulière (le rayon varie avec l'angle). Vaut aussi pour la rivière.
- **Rivière prolongée** : NavigxLointain.creer(..., [[lit, largeur, vitesse]]) creuse la partie du lit qui sort du
  terrain et la continue en serpentant dans une vallée jusqu'à ~2,4 km (ruban d'eau au même shader, même courant),
  vers l'aval et vers l'amont. Le lit de la clairière sort maintenant du terrain des deux côtés.
Reste : les arbres simplifiés gardent un air « sucette » de près (formes basses en polygones) ; la forêt en masse se
voit surtout d'en haut (de près du sol, la brume du style la fond) ; un léger changement de teinte là où le sol peint
s'arrête (20 m après le bord).

## Jeu neuf, 4e lot : l'horizon retouché (critique DA : « des champignons, des parasols », « on ne voit pas les collines »)
- **Forme des arbres simplifiés** : couronne haute (hauteur de couronne ≥ 1,1 × largeur), tronc visible ≤ 1/3, jamais
  plate (le « pin » à couronne plate est devenu une couronne ovale haute) ; troncs sombres. Posés en anneaux serrés
  (4,2 m + 4,5 % de la distance, couronnes qui se chevauchent), plus grands au loin ; la forêt en masse commence juste
  derrière (100-150 m du bord) : pas de ciel entre les arbres.
- **Brume par couche** : le lointain a son propre matériau (navigx_lointain.gdshader, sortie FOG) : près du terrain, la
  même brume que le style (pas de saut de teinte) ; plus loin, une courbe plus douce (≤ 76 % d'air) : les crêtes se lisent
  sur le ciel, pâles et chaudes/bleutées. L'air prend la couleur de l'horizon du style (relue toutes les 0,5 s).
  Un NaN (normale nulle) faisait des disques lumineux dans le halo : garde-fous dans le shader.
- **Test de l'horizon** (navigx_test_horizon.gd, aussi dans testerProjetGodot) : 4 vues du sol (nord, est, sud, ouest :
  face au soleil et dos au soleil) comparées au ciel seul. Jeu neuf : ciel sous les cimes 0 % (viser < 5), amplitude de
  la ligne 6 à 9 % de la hauteur (viser > 3), contraste au pire 69/255 (viser ≥ 10). La version d'avant donnait 0,3-0,7 %,
  6,5-9 % et 9/255 (crêtes effacées face au soleil).
- **Teinte au bout du sol peint** : herbe de la masse mesurée sur l'image (écart ~8/255 au lieu de ~35). Face au soleil,
  le sol peint brille (reflet) et les collines plus loin restent à contre-jour : c'est voulu.
Reste : la forêt en masse du milieu est surtout visible d'en haut ; les arbres simplifiés restent des formes basses.
Note (horizon accepté) : la ligne des cimes reste un peu uniforme (arbres de taille proche, crêtes régulières).

## Personnage vivant (L'île du phare, déc. 2026)
- **NavigxVivant.paupieres(squelette, maillage, yeux, rayon)** : des paupières pour des yeux PEINTS dans la texture (Meshy) :
  deux demi-coques à la couleur de la peau (lue dans la texture au-dessus de l'œil), attachées à l'os Head, qui
  ferment l'œil 0,12 s toutes les 3 à 6 s (parfois double ; plus lent blessé), même en courant. La place des yeux se
  mesure une fois (outils/yeux_gardien.gd --reperes de l'île : repères posés sur les pupilles d'une vue de face).
- **NavigxVivant.regard_groupes** : au calme, la tête suit l'objet proche (crabes, groupe « navigx_regard »), < 7 m, devant.
- **NavigxTissu.pan(...)** : une partie d'un maillage d'un seul morceau confiée à une chaîne d'os nouveaux +
  SpringBoneSimulator3D (+ capsules, + vent). Marche pour la barbe du gardien. Leçon : les poids doivent dépendre
  SEULEMENT de la place (lisses) ; choisir par couleur de texture ou par os dominant fait des poids voisins très
  différents → le maillage se déchire en pointes. Pour un pan de manteau Meshy (collé aux jambes), ça déchire : à faire
  avec un morceau séparé.
- **NavigxTissu.rabat(...)** : un pan rigide séparé, avec un ressort en code (jamais vers les jambes). Le ressort marche
  (0,5 rad à la course, rebond à l'arrêt) mais sur le gardien les pans rentrent dans le manteau évasé : désactivés
  (essai : -- --pans-manteau). Il faut soit la vraie forme du dos (rayons contre le maillage posé), soit un manteau
  séparé (Meshy, accessoire).

## Passe collisions (L'île du phare, déc. 2026 : « des objets qui passent à travers d'autres choses partout »)
- **navigx_test_collisions.gd** (statique) : les formes de collision des objets posés essayées contre le reste du monde
  (profondeur = écart des points de contact) + les objets visibles à portée sans collision. Les rochers fondus entre eux
  (falaises, éboulis) et les plantes sont comptés à part (voulu). Rapide (quelques secondes) ; dans testerProjetGodot.
  (Une 1re version par rayons contre les triangles de chaque objet était beaucoup trop lente : 287 objets → > 15 min.)
- **NavigxTestTraversees** (dynamique, pendant une partie) : sommets des objets rigides des personnages (chapeau, sabre,
  lanterne, carapace, pattes) et os d'extrémité, dans un objet solide ou sous le sol ; créatures l'une dans l'autre ;
  arme dans le corps de son porteur. Compte une faute par genre, par personnage et par image ; liste les pires paires.
- **NavigxReparer** : collisions_manquantes (triangles pour les grands, boîte pour les petits), decoincer (les petits
  objets mobiles coincés dans un autre sont décalés à plat au plus près).
- **Crabes** : la boule de collision suit la taille du crabe (les grosses carapaces entraient dans les rochers), ils ne
  peuvent plus se superposer (écartés tout de suite sous 1,1 m) ; NavigxCreaturePattes pose chaque pied sur le vrai sol
  (rayon : sol, rocher, quai) et incline le corps sur la pente.
- **Caméra 1re personne** (NavigxCamera.basculer_vue, touche V) : aux yeux (oeil = nœud sur l'os Head), un peu devant le
  visage (avance_oeil), masquer_premiere (chapeau, écharpe), jamais dans un mur (rayon poitrine → yeux), crabes collés
  au visage effacés en trame.
Reste : les mains, la lanterne et le sabre ne se voient en 1re personne qu'en baissant les yeux (pas de bras « de vue »
comme les jeux de studio) ; quelques objets restent coincés (coffre du quai dans une planche, ancre près du phare) ;
les pattes des crabes touchent encore le sol de quelques cm sur les pentes raides ; le testeur se bloque au point 39
(escalier du phare), aussi sans les changements de ce lot.

## Arrêt de L'île du phare (déc. 2026, changement de cap : « La carte déchirée »)
- État : l'export de l'île (adbf6e0) reste la version jouable. Après lui, dans le projet seulement (non exporté, non
  testé de bout en bout) : décoinceur refait (le sol n'est plus pris pour un obstacle ; rochers, palmiers, rames
  re-posés, 2 passes : 18 → 11 paires), bras « de vue » en 1re personne (NavigxCamera.bras_de_vue : lanterne à gauche,
  sabre à droite, balancement, coup au clic, recul si un mur est collé ; pas encore regardés à l'image).
- Reste noté : palmiers (méta kit_vege) dont les palmes entrent dans les falaises et entre eux, rocher ↔ pieu, ancre ↔
  battant de porte du phare, crabes qui frôlent les rochers (évitement à faire), pattes de 3-7 cm dans le sol en pente.
- Testeur bloqué au point 39 (escalier du phare) : le gardien reste sur une marche à y = 12,63 m, la cible suivante est
  0,37 m plus haut (marche trop haute pour le pas du gardien, ou un obstacle au-dessus : à vérifier).

## La mer et les objets qui flottent (bassin d'essai de « La carte déchirée », 2026-12-02)

- `NavigxOcean.hauteur_a()` ne prend que la 1re des 6 vagues et l'horloge murale (`Time.get_ticks_msec`), alors
  que le shader avance avec `TIME` (au rythme des images : décalé dès qu'on lance avec `--fixed-fps`). Écart mesuré
  jusqu'à 0,25 m. Le bassin a sa propre `hauteur_eau(x, z)` exacte : les 6 vagues de Gerstner, déplacement horizontal
  inversé en 4 itérations, temps accumulé image par image. À reporter dans le kit au moment du voilier.
- L'épaisseur d'eau du shader est mesurée **le long du regard** : sur la face immergée d'un objet qui flotte, elle
  reste petite et toute la partie sous l'eau devient de l'écume blanche. Le bassin utilise `eau_large.gdshader`
  (copie, épaisseur **verticale**, liseré d'écume de quelques cm). À reporter dans le kit après l'essai du voilier,
  en vérifiant que les rivages des îles restent identiques.
