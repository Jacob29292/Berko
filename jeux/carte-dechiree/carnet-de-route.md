# Carnet de route — « La carte déchirée »

> **Consignes de nuit de Jacob (2 déc. 2026)** : « Mon PC s'éteindra pas. Si la limite est atteinte, tu repars quand
> elle se réinitialise. Si un truc coûte plus que 20 $, continue gratuitement à travailler dans Blender, à apprendre, à
> faire des tests et à recommencer, à l'infini. »
>
> Ce que j'en fais :
> - Je ne dépasse jamais le budget. Une étape qui coûte de l'argent est sautée et notée dans `decisions-a-revoir.md`.
> - Quand le carnet est fini ou bloqué : exercices gratuits dans Blender, en lien avec le jeu, notés dans
>   `journal-apprentissage.md`.

Le travail continue sans arrêt (demande de Jacob, 2 déc. 2026). Je coche chaque tâche quand elle est finie, regardée et
poussée. Les choix pris sans Jacob sont notés dans `decisions-a-revoir.md`.

## Règles de chaque tâche

- Pipeline de studio : blocage, puis formes, sculpture, bake, UV, textures, rig, export, essai dans le jeu.
- Pièces fonctionnelles. Faire plus grand plutôt que plus petit.
- Tailles tirées de jeux qui marchent (sources notées). Les principes de Sea of Thieves seulement, jamais une recréation.
- Avant chaque rendu, deux contrôles :
  - un contrôle strict automatique : 0 traversée et 0 bout libre, sans exception ;
  - un examen zoomé des images.
- Godot toujours sans fenêtre visible. Blender toujours en `--background`, avec la commande seule.
- 0 $ dépensé. Ne jamais toucher `C:\Users\berge\la-montee`.
- Commits réguliers avec le trailer habituel, push, `npm test`.

## A. Navire

- [x] 1. Corrections en cours :
  - contrôle strict, butée du tapecul, vergues affalées, toile uniforme ;
  - vidéos roue + safran et cabestan + ancre ;
  - trou de coque lisible.
- [x] 2. Navire dans le bassin Godot :
  - flottaison sur les 6 vagues, tangage et roulis ;
  - voiles qui réagissent au vent par leurs formes ;
  - cordes recalculées entre leurs points d'attache ;
  - vidéo de 30 s.
- [x] 3. Sculpture haute définition de l'usure et du goéland, puis bake des normales et de l'occlusion sur la basse
  résolution.
- [x] 4. Dépliage UV propre et textures peintes à la main :
  - aplats et coups de pinceau, sans photos ;
  - couleurs vives et joyeuses selon la bible ;
  - images avant/après.
- [x] 5. Commandes jouables seule dans Godot :
  - barre, voiles orientées et hissées ;
  - ancre levée au cabestan, canot descendu ;
  - vidéo.
- [x] 5 bis. Passe de finition du navire (demandée par le coordinateur, juste après A5) :
  - shader de la mer qui tienne en plein jour (bande blanc rosé qui grésille au loin) : couleur du large, reflets,
    brouillard ; vérifié de jour, au soir et la nuit ;
  - cabine arrière lisible : planches ou panneaux, poteaux d'angle, encadrements de fenêtres colorés, corniche ;
  - usure des arêtes plus franche, et plus de répétition visible de la tuile sur les voiles.
- [x] 6. Dégâts en jeu :
  - trous qui font embarquer l'eau ;
  - réparation avec des planches ;
  - mât cassé puis remplacé.

- [ ] 6 bis. Passe sur les dégâts (demandée par le coordinateur, plus tard) :
  - remplacer les billes d'écume par un vrai jet d'eau qui entre (particules étirées, gerbe qui suit la vague) et une
    tache d'écume peinte sur l'eau ;
  - zones de dégâts : moitié juste au-dessus de la flottaison (requins), moitié à la flottaison (écueils) ;
  - un plan intérieur de l'entrepont, pour voir l'eau monter.

## B. Îles (avec le kit modulaire)

- [x] 7. Enez Hir en blocage gris jouable à l'échelle :
  - ponton, sentiers, phare, chapelle et crypte ;
  - captures et vue de dessus.
- [ ] 8. Kit modulaire dans Blender :
  - murs épais, poutres, toits débordants, portes de 3 m, escaliers ;
  - formes un peu croches, avec une logique ;
  - portes qui s'ouvrent.
- [ ] 9. Phare et chapelle bâtis avec le kit :
  - intérieurs visitables ;
  - morceaux de carte 1 et 2 placés.
- [ ] 10. Terrain sculpté sans bruit : falaises, plages, végétation peinte. Puis trois îles, du blocage jusqu'au fini :
  - Karreg Ruz ;
  - Enez ar Vrumenn ;
  - l'Écueil sans nom.

## C. Créatures et personnage

- [ ] 11. Requin de 9 m :
  - modèle et rig fait main (colonne) ;
  - animations : nage, attaque, fuite ;
  - comportement : tourner autour, cogner la coque, être repoussé à la gaffe.
- [ ] 12. Maëlle :
  - modèle original et rig sur le squelette commun ;
  - animations : marche droite, grimper, barrer, tirer les cordes ;
  - vérification du glissement des pieds.

## D. Monde et jeu

- [ ] 13. Cycle du jour sur 45 min : lumière, ciel, eau, lanternes.
- [ ] 14. Interface intégrée au monde, sans texte plat : carte papier qui s'assemble, boussole sur le pont.
- [ ] 15. Boucle complète jouable :
  - 4 morceaux, puis le trésor ;
  - sauvegarde ;
  - sons provisoires CC0 seulement (demander à Jacob avant de télécharger un binaire ou une musique).
- [ ] 16. Export Windows, partie automatique de bout en bout, vidéo de 60 s.

## Journal

- 2 déc. 2026 : carnet créé. A1 en cours : audit strict des cordes, butée du tapecul ramenée de 87° à 78°, vergues
  affalées, toile translucide, nouveau trou de coque. Le navire flotte déjà dans le bassin, avec une vidéo de 25 s.
- 2 déc. 2026 :
  - A1 fini (commit 58d4af7) : audit strict, vidéos roue + safran et cabestan + ancre, trou de coque.
  - Passage aux voiles à corne (commit 419b805) : 87 états balayés, 0 traversée, 0 bout libre.
  - A2 fini : le navire flotte sur les 6 vagues, voiles et vergues bougent, 14 cordes recalculées, vidéo de 30 s (fenêtre
    Godot hors écran).
  - Suite : A3, sculpture et bake.
- 2 déc. 2026 :
  - Foc et trinquette (commit 10b69f1).
  - A3 : sculpture HD et cuisson des normales et de l'occlusion sur 5 pièces.
  - A4 : 10 tuiles peintes, couleurs cuites, `navire_peint.glb`, vidéo du bassin.
  - À reprendre : la carte de normales de la coque (taches non résolues, voir le journal) et la peinture des petites
    pièces, encore en aplats.
- 2 déc. 2026 : A4 refait en v2.
  - Tuiles à 512 px/m, teinte par planche, lumière peinte sur une 2e couche d'UV.
  - Goéland taillé, shader peint dans Godot.
  - Vidéos de jour et du soir. Suite : A5.
- 2 déc. 2026 : A5, première version.
  - `navire/navire_jouable.gd` : chaque commande agit sur les vraies pièces, dans leurs butées ; le navire avance selon
    le vent sur les voiles, l'ancre le retient, le safran le fait tourner.
  - `essai_navire.tscn` : postes au clavier, et une démo automatique de 60 s.
  - Limites : Maëlle est le mannequin du kit ; elle ne prend pas encore les vrais escaliers (montée simplifiée) ; la
    marche n'a pas de collisions.
- 2 déc. 2026 : 5 bis.
  - Mer : les rides, l'écume et les reflets s'effacent au loin le jour, avec une brume du large ; vérifiée de jour,
    au soir et la nuit.
  - Cabine : couvre-joints, poteaux d'angle, corniche, encadrements rouge brique.
  - Usure des arêtes plus franche ; voiles sans répétition visible de la tuile.
  - 105 états : 0 traversée.
- 2 déc. 2026 : A6, première version (`navire/degats.gd`).
  - Un trou fait embarquer l'eau : le navire s'enfonce et gîte, et un bouillon d'écume marque le trou.
  - On répare en clouant des planches (le panneau passe à « réparé »).
  - Le mât casse (le tronçon s'écarte, glisse et bascule ; voilure et haubans cachés), puis on le remplace.
  - Démo `--demo=degats`.
  - Limite : les zones de dégâts sont à la flottaison, donc le trou est souvent couvert par la vague. À revoir avec
    Jacob : les monter un peu, ou garder ce réalisme.
- 2 déc. 2026 : B7, Enez Hir en blocage gris dans Godot (`projet/iles/enez_hir.tscn`).
  - Relief lu sur la carte des plans, côte lissée, Menez à 34 m.
  - Chemins de 4 m d'après les plans ; quai de 70 × 4,5 m et ponton ; 4 cabanes autour d'une place de 25 m.
  - Phare (Ø 7 m, 22,5 m) ; chapelle (nef de 12 × 24 m, clocher de 18 m, entrée de la crypte) ; cale du Nord ; récif.
  - Navire amarré au quai. Captures et vue de dessus.
  - Limite : la crypte n'est qu'une entrée (son intérieur viendra en B9).
- 2 déc. 2026 : B7, deuxième passe.
  - Mer : plus de rayons ni de damier vue de haut (vagues et rivage éteints avec la distance).
  - Littoral redessiné (falaises côté large, anses, pointe), terrasses, Menez en silhouette.
  - Couleurs plates par fonction, arrêts sur les chemins, plan de level design dans `iles-plans.md`.
  - Captures avant / après.
- Corrections (2 déc.) : la mer vue de haut garde un damier pâle, à reprendre ; plus de fenêtre Godot sans l'accord de
  Jacob (voir `decisions-a-revoir.md`). B8 en cours.
- 2 déc. 2026 : B8, première partie (case non cochée). 17 pièces (`outils/blender/kit/kit_modulaire.py`), cabane d'essai,
  porte, `_col`, test Godot headless. Reste : quai, cheminée, lanterne, muret, éboulis, colonne, mobilier, LOD, UV et
  peinture, collision du phare, porte et fenêtres du phare, formes plus croches.
- 2 déc. 2026 : B8, deuxième partie (case non cochée) : 33 pièces, bâtiment croche par champ continu, phare complet, peinture.
  Reste : export de la cabane croche avec sa collision, shader du kit dans Godot, LOD, tuile « pierre » moins répétitive,
  battant du phare, contrôle de marche dans Godot.
- 2 déc. 2026 : B8, troisième partie (case non cochée) : pierre gris-beige, boiserie usée, plancher en longues planches,
  lambris, faîte fléchi de 38 cm, cheminée à foyer, phare avec porte et fenêtres, cabane croche exportée avec collision.
  Reste : shader du kit dans Godot, LOD, appareil du phare à joints croisés, marche dans Godot.
- 2 déc. 2026 : B8, quatrième partie (case non cochée) : foyer contre le pignon, couvre-joints, ardoises et vitres, joints croisés
  du phare, cabane à 35 607 triangles, shader du kit et collisions testés dans Godot headless. Reste : LOD, atlas (50
  matériaux, c'est trop), essai de marche, collision du toit à 16 cm en rive nord.
- 2 déc. 2026 : B8, cinquième partie : âtre en briques, atlas (50 → 13 matériaux), LOD1 (à partir de 45 m), angles et lattes
  corrigés, copies de tuiles nettoyées. Case laissée décochée : LOD et atlas du phare, essai de marche. B9 commence par le phare.
- 2 déc. 2026 : B9, première partie (case non cochée). Phare (26 469 triangles) et chapelle avec crypte (41 598) bâtis avec le
  kit, morceaux de carte 1 et 2 posés comme objets, tests Godot headless (corps de 1,80 m au sol de la galerie et de la crypte,
  porte et dalle fermées bloquantes). Cabane : murs chaulés, bois foncé, vitres claires. Reste : pose dans Enez Hir (B10, il faut
  un trou de terrain pour la crypte), code de bascule LOD, essai avec le vrai personnage, textures des morceaux de carte.
- 2 déc. 2026 : B9, deuxième partie (critique du directeur artistique) : phare à fruit, socle, consoles, courbe de 50 cm et lentille
  à échelons ; bancs ajourés ; ruines à brèches en V, pierres usées, mousse et pierres tombées ; crypte à voûtes d'arêtes.
- 2 déc. 2026 : B9/B10, bâtiments posés dans Enez Hir (`projet/kit/kit_batiment.gd`) : 4 cabanes, phare, chapelle ; assises plates, sol
  ouvert sous la nef, bascule LOD, porte et dalle à la touche E. `test_marche.gd` fait marcher le vrai personnage, sans fenêtre.
  Reste : ramasser les morceaux, images dans Godot (fenêtre interdite), falaises en dents de scie, le reste de B10.
- 2 déc. 2026 : premières vraies captures (rendus/jeu), puis corrections : fentes de maçonnerie, mer vue de haut, terrain peint au
  pixel, herbe, ajoncs, rochers, murets (`ile_nature.gd`), place pavée, brume du soir. Cases B8 à B10 toujours décochées.
- 2 déc. 2026 : deuxième passe du terrain (ruban de falaise, rochers et ajoncs doux, herbe dense, feu dans la cabane, chaussée du quai) ;
  `Jouer-Carte-dechiree.bat`, `test_chemins.gd`, `test_lancement.gd`. Au plus 0,86 M de triangles dans les vues (2,4 M avant).
- 2 déc. 2026 : navire habitable au quai (`navire/navire_amarre.gd`) : embarquement, collisions, cabine, entrepont, dunette, pont mobile,
  cabestan, barre, voiles, larguer et accoster. `test_navire_bord.gd` : tout le parcours par le vrai personnage, sans fenêtre.
- 2 déc. 2026 : carte papier (`outils/carte_papier.py`, `projet/carte/`) : 4 morceaux déchirés, ramassés par E, dépliés par M, sans point
  « vous êtes ici ». `test_carte.gd` : ramassage, chute à l'eau, navire contre la côte.
- 2 déc. 2026 : navire refait dans Blender (pont calé sur l'écoutille, barres du cabestan à 1,1 m), cuit, peint, exporté ; pente de
  raccord retirée du jeu. Le tambour du cabestan reste la seule collision du cabestan (les barres tournent).
- 2 déc. 2026 : port bâti dans Blender (quai de 70 m, chaussée, escalier d'embarquement, passerelle, marches de bord, bittes :
  35 718 triangles), posé dans l'île ; flammes peintes et bruyère (pas vues en image).
- **2 déc. 2026, consigne de Jacob : « avant de bâtir plus je veux que tu perfectionne ce qui existe déjà ».** Karreg Ruz, Enez ar Vrumenn
  et le requin sont en pause. Passe de perfectionnement sur Enez Hir, port, cabane, phare, chapelle, navire, carte.

- **2 déc. 2026** : P3 (31 objets, 110 posés) en pause. Passe « langage de formes » sur la maison longue : rendus/style/avant_apres.png.

- **2 déc. 2026, 16 h UTC** : premières captures du vrai jeu avec les maisons stylées (rendus/jeu). Passage de relais à un nouveau fil : voir polissage.md § 0.
