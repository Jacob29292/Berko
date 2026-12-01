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

## Ce qui reste (pas réglé dans ce lot)
1. **Un moulin ne ressemble pas à un moulin** : le bâtisseur ne fait que des cabanes de bois à toit à deux pans
   (pas de murs de pierre, pas d'étage, pas de pignon haut). Pour un 2e jeu il faudra des « styles » de bâtiment
   (pierre, colombages, étage, tour). C'est le plus gros trou pour un jeu d'aventure (les lieux à visiter).
2. **L'eau de la rivière** : elle se lit comme de l'eau mais les traînées d'écume font des carrés à certaines
   distances (bruit de valeur), et rien ne la fait couler visiblement autour des obstacles (roue, rochers). Pas de
   cascade ni de rapides.
3. **Les tests du kit sont faits pour une île** : navigx_test_rives.gd suppose la mer au niveau 0 (il ne voit pas la
   rivière). Il faut un test « on peut sortir de toute eau » qui lit les niveaux d'eau du jeu.
4. **Le sable mouillé du sol suit un seul niveau d'eau** : une rivière qui descend a un niveau qui change ; la grève
   n'est juste qu'à un endroit.
5. **Arbres** : un seul modèle de feuillu (variantes de taille et de couleur), pas de conifères, pas de souches
   d'arbres morts, pas de vent dans les feuillus (NavigxVent existe mais n'est pas branché sur NavigxForet). De loin,
   la forêt fait « sucettes » toutes pareilles.
6. **Pas d'animaux de forêt** (NavigxVie a des oiseaux de mer et des crabes ; pas de cerf, oiseaux des bois, poissons).
7. **La roue à aubes** se lit mal de face (on voit la tranche) et ne fait pas d'éclaboussures.
8. **Le joueur par défaut** est une silhouette sans animation (marche « glissée ») : il faut brancher NavigxPerso et
   une animation de marche par défaut pour qu'un 2e jeu ait un vrai personnage sans travail.
9. **Le test caméra** a une faute (joueur un instant trop petit) : la caméra du kit n'est pas encore réglée pour des
   arbres serrés (houppiers qui arrêtent la caméra).
