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

## Ce qui reste (pas réglé dans ce lot)
1. **Bâtiments** : pierre et étage réglés ; il manque les colombages, les tours, les toits à 4 pans et une rampe
   autour de la trémie de l'étage (on peut tomber dans le trou). Le test caméra voit une fois l'escalier boucher la vue.
2. **L'eau de la rivière** : plus de carrés, courant et écume réglés ; pas de vraie cascade (une chute de 0,5 m
   seulement), la roue ne fait pas d'éclaboussures.
3. **Les tests du kit sont faits pour une île** : navigx_test_rives.gd suppose la mer au niveau 0 (il ne voit pas la
   rivière). Il faut un test « on peut sortir de toute eau » qui lit les niveaux d'eau du jeu.
4. **Le sable mouillé du sol suit un seul niveau d'eau** : une rivière qui descend a un niveau qui change ; la grève
   n'est juste qu'à un endroit.
5. **Arbres** : 5 formes réglées ; pas d'arbres morts ni de vent dans les feuillus (NavigxVent n'est pas branché).
6. **Pas d'animaux de forêt** (NavigxVie a des oiseaux de mer et des crabes ; pas de cerf, oiseaux des bois, poissons).
7. **La roue à aubes** se lit mal de face (on voit la tranche) et ne fait pas d'éclaboussures.
8. **Le joueur par défaut** marche et trotte (mannequin Quaternius) ; il reste un mannequin sans habits, et le projet
   doit contenir le fichier d'animations (7,6 Mo, copié par creer-foret.ts ; pas encore par la création de projet de
   Navigx).
9. **Le test caméra** a une faute (joueur un instant trop petit) : la caméra du kit n'est pas encore réglée pour des
   arbres serrés (houppiers qui arrêtent la caméra).
