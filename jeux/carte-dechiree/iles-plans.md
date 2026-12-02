# La carte déchirée — plans des îles

Les plans vus de haut : où sont les 4 morceaux de carte, les chemins, les points de vue, les lieux visitables et les
endroits où l'on accoste. Vue d'ensemble dessinée en SVG : `iles-plans.svg`.

**Conventions**
- Le nord est en haut. Coordonnées en mètres : X vers l'est, Z vers le sud ; l'origine est au centre de la grande
  île. Dans Godot, c'est le même repère (Y vers le haut).
- **Règle d'espace** (bible § 2 bis : *vaut mieux faire plus grand que plus petit*) : chemins de 4 m de large
  (minimum 3 m), quais de 4,5 m, pontons de 36 m de long (le navire de 26 m, voir references-echelle.md), places de 25 m, portes de 1,8 × 3 m, plafonds de 4 m. Aucun passage praticable n'a
  moins de 3 m de large. Les îles ont été agrandies d'environ 35 % le 2 déc. 2026 (le voilier passe de 6,6 à 9,4 m) ;
  les mesures clés sont dans `mesures-plans.json`, vérifiées par le test `tests/carte-dechiree-espace.test.ts`.
- Légende ASCII : `~` mer, `.` lande ou herbe, `^` rochers ou falaise, `=` chemin (4 m), `#` quai ou ponton,
  `C` cabane, `P` phare, `R` ruine, `V` point de vue, `A` accostage, `1`…`4` morceaux de carte, `*` danger (récifs).

## Vue d'ensemble de l'archipel (≈ 2 000 × 1 400 m)

| Île | Centre (X, Z) | Taille | Point haut | Rôle |
|---|---|---|---|---|
| **Enez Hir** (la grande île) | (0, 0) | 600 × 410 m | 34 m (le Menez) | départ, tutoriel, morceaux 1 et 2 |
| **Karreg Ruz** (le rocher rouge) | (+700, −250) | 220 × 150 m | 28 m (l'Arche) | morceau 3 |
| **Enez ar Vrumenn** (l'île de la brume) | (−650, −350) | 240 × 170 m | 11 m (le Guetteur) | morceau 4 |
| **L'Écueil sans nom** (l'île du trésor) | (+50, −900) | 140 × 110 m | 40 m (la Dent) | coffre de la carte, fin |

**Traversées** (le voilier va à 6 m/s par bon vent, 3 m/s au près) :

| Trajet | Distance | Durée à bon vent | Danger |
|---|---|---|---|
| Enez Hir → Karreg Ruz | ≈ 650 m (de quai à ponton) | ≈ 2 min | récif de l'Est (rochers à fleur d'eau) ; 1er aileron au loin |
| Karreg Ruz → Enez ar Vrumenn | ≈ 1 350 m, par le nord d'Enez Hir | ≈ 3 min 30 | 1re attaque de requin ; le soir tombe |
| Enez ar Vrumenn → l'Écueil | ≈ 900 m | ≈ 2 min 30 | nuit, 2 requins, courant qui porte vers l'est |

```
                         N
     Z = -900            ^        L'Écueil sans nom (la Dent, 30 m)
                                     (+50, -900)   ** récifs en anneau, une passe au sud
     Z = -350  Enez ar Vrumenn
               (-650, -350)                          Karreg Ruz (+700, -250)
               brume, menhirs                         l'Arche rouge
     Z = 0                    Enez Hir (0, 0)    ***  <- récif de l'Est
                              phare à l'ouest, chapelle à l'est
     Z = +150                 le port (départ)
            X = -650          X = 0                  X = +700
```

Vu de partout, il y a toujours un repère : le phare d'Enez Hir (la nuit, son feu une fois rallumé), l'Arche de Karreg
Ruz, la fumée du feu de brume d'Enez ar Vrumenn le soir, la Dent de l'Écueil (visible seulement par temps clair). La
nuit, le phare rallumé balaie toute la mer sauf un secteur sombre : l'Écueil est dans ce secteur.

## 1. Enez Hir — la grande île (600 × 410 m)

Une case ASCII ≈ 13,6 m.

```
      X: −300                         0                          +300
 Z:−205 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~~~~~~~~~~~~~~^^^^^^^^^~~~A~~~~~~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~~~~~~^^^^^^^^........^^^#^^^^^^~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~^^^^^......................=......^^^^^~~~~~~~~~~~~
        ~~~~~~^^^^............................=.........^^^^^~~~~~~~
        ~~~~^^P=====...........V..............=.............^^^~~~~~
  Z:−70 ~~~^^^^^^^...=========Menez===========..............R2^^~~~
        ~~~^^^^^^......(28 m)....=.............=========R=====^^~~***
        ~~~~~^^^^^.................=...........................^^~~***
        ~~~~~~~^^^^................=.........................^^^~~~***
   Z:0  ~~~~~~~~~^^^^..............=......................^^^^~~~~~~
        ~~~~~~~~~~~^^^^............=...................^^^^~~~~~~~~~
        ~~~~~~~~~~~~~~^^^^.........=.C.C.............^^^~~~~~~~~~~~~
        ~~~~~~~~~~~~~~~~~^^^^......=C..C..........^^^~~~~~~~~~~~~~~~
  Z:+120 ~~~~~~~~~~~~~~~~~~~~^^^....=====C......^^^~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~~~~~~~~~~~~~~~^^^^^^###^^^^^^^~~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~###A~~~~~~~~~~~~~~~~~~~~~~~~~~~
 Z:+205 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~###~~~~~~~~~~~~~~~~~~~~~~~~~~~~
```

| Lieu | Position | Taille | Ce qu'on y fait |
|---|---|---|---|
| **Le port** (accostage principal, A) | (0, +175) | quai de 70 × 4,5 m (le navire de 26 m s'y amarre le long) + ponton flottant de 4 × 6 m pour le canot, échelle de 1,2 m | départ ; le *Penn-Ar-Bed* est amarré ; retour pour réparer la coque |
| **Le village des goémoniers** | (0 à +55, +55 à +120) | 4 cabanes (intérieurs de 8 × 10 m, plafond de 4 m), placette de 25 m | cabane de Maëlle (la carte au mur, la lettre), voisins absents, filets, casiers |
| **Le chemin du phare** | du village vers l'ouest | 310 m, 4 m de large, le long de la falaise | découverte, vue sur la mer à gauche, premières vagues sur les rochers |
| **Le phare éteint** (P) | (−270, −55) | tour de Ø 7 m sur 5 modules (22,5 m) + lanterne ; escalier intérieur de 1,8 m de large | **morceau 1** dans la lanterne, en haut ; on rallume le feu (sert la nuit) ; point de vue |
| **Le Menez** (V) | (−80, −70) | sommet de lande de 34 m, plateau de 30 m | **point de vue** : on voit toutes les îles (sauf l'Écueil, dans la brume) |
| **La chapelle en ruine** (R) | (+245, −55) | nef de 12 × 24 m sans toit, clocher cassé de 18 m (repère de loin), crypte de 8 × 8 m (escalier de 2 m de large) | **morceau 2** dans la crypte, sous la dalle de l'autel (on la pousse) |
| **L'anse du Nord** (accostage secondaire, A) | (+40, −190) | cale de 8 m de large | permet de repartir vers le nord sans faire le tour |
| **Le récif de l'Est** (*) | (+355 à +410, −55 à 0) | rochers à fleur d'eau, écume | danger : la coque touche si on coupe trop près |

Chemins : le port → le village → fourche (vers le phare à l'ouest, vers le Menez au nord, vers la chapelle à l'est par
le plateau). Chemins de 4 m de large. Boucle complète ≈ 1 200 m, soit ≈ 8 min à pied sans courir.

### 1 bis. Plan de level design d'Enez Hir (blocage du 2 déc. 2026, `projet/iles/enez_hir.tscn`)

**Littoral, avec une logique.**
- Côté large (ouest et nord) : falaises de 10 à 13 m, découpées, avec des rochers à leur pied.
- Côté est : falaises plus basses (7 m), puis une pointe rocheuse qui file vers le récif de l'Est.
- Au sud, côté abri : l'anse du port, avec une plage de sable, le quai et le ponton.
- Au nord : l'anse du Nord et sa cale.
- Le plateau monte en deux terrasses aux ruptures nettes (+3 m à 40 m du bord, +3,5 m à 110 m). Le Menez fait un cône
  franc, avec un plateau sommital en ressaut.

**Repères (lignes de vue).**
- Depuis le quai, on voit le phare (à l'ouest, 22,5 m plus la lanterne, sur la falaise) et le Menez. Les cabanes du
  village tiennent le premier plan. Capture : `rendus/iles/enez_hir/apres/enez_hir_8_quai_lignes_de_vue.png`.
- Le clocher de la chapelle (18 m) se découvre depuis la fourche, puis tout le long du chemin de l'est.
- Depuis le sommet du Menez, on voit les trois repères à la fois : phare, chapelle, port.

**Chemins critiques et temps de marche** (à 2,2 m/s, la marche du kit) :

| Trajet | Longueur | À pied | Arrêt en route |
|---|---|---|---|
| Port → village | 68 m | 31 s | croix du village |
| Village → fourche | 89 m | 40 s | panneau de la fourche |
| Fourche → phare (morceau 1) | 259 m | 2 min | rocher du belvédère, puis muret de la falaise |
| Fourche → Menez (point de vue) | 87 m | 40 s | rocher |
| Fourche → chapelle (morceau 2) | 227 m | 1 min 45 | croix du plateau, puis muret |
| Fourche → anse du Nord | 184 m | 1 min 25 | panneau |

**Tenue dans les 45 minutes du déroulement.**
- La boucle du chapitre 1 fait environ 1 200 m : port, phare, retour à la fourche, chapelle, retour au port. Cela
  fait environ 9 minutes de marche.
- On y ajoute la montée au phare, la crypte et les temps d'arrêt, soit environ 15 minutes pour Enez Hir. Les trois autres
  îles et les traversées se partagent les 30 minutes restantes.

**Couleurs du blocage** (aplats, sans bruit) : herbe vert pâle, roche grise, sable, chemin ocre, bâti gris clair,
fond de mer sombre.

## 2. Karreg Ruz — le rocher rouge (220 × 150 m)

Une case ASCII ≈ 6,9 m.

```
      X: +590                  +700                   +810
 Z:−325 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~~^^^^^^^^^^^^^^~~~~~~~~~~
        ~~~~~~^^^^^^^^^^^^^^^^^^^^^~~~~~~~
        ~~~~^^^^^^^^[Arche]^^^^^^^^^^~~~~~
        ~~~^^^^^^^^^^^3V^^^^^^^^^^^^^^~~~~
        ~~~^^^^^^^^^^==^^^^^^^^^^^^^^^^~~~
  Z:−250 ~~^^^^.....==....R....^^^^^^^^~~~~
        ~~~^^......==..........^^^^^~~~~~~
        ~~~~^^..====...........^^^^~~~~~~~
        ~~~~~~A###.............^^^~~~~~~~~
        ~~~~~~~~~~~^^^^^^^^^^^^^~~~~~~~~~~
 Z:−175 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
```

| Lieu | Position | Taille | Ce qu'on y fait |
|---|---|---|---|
| **La crique** (accostage, A) | (+620, −190) | ponton de bois de 4,5 × 36 m (le navire de 26 m s'y amarre de toute sa longueur), plage de galets | on amarre ; à marée basse, un passage vers une mare |
| **La cabane du gardien de feu** (R) | (+705, −250) | ruine de 8 × 10 m, toit effondré | indice : un carnet (la déchirure de la carte racontée) |
| **Le sentier de l'Arche** | de la crique au sommet | 165 m, 4 m de large, en lacets dans les blocs | escalade douce, éboulis praticables (pentes ≤ 35°) |
| **L'Arche rouge** | (+695, −300) | arche de granit rose de 16 m de haut, 11 m d'ouverture | repère vu de toute la mer ; **morceau 3** dans une niche sous la voûte ; **point de vue** vers l'ouest (fumée d'Enez ar Vrumenn le soir) |

## 3. Enez ar Vrumenn — l'île de la brume (240 × 170 m)

Une case ASCII ≈ 6,7 m. L'île est basse ; une brume épaisse (visibilité ≈ 25 m) la couvre jusqu'à ce qu'on approche du
feu.

```
      X: −770                  −650                   −530
 Z:−430 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~^^^^^^^^^^^^^^^^^^~~~~~~~~~~~
        ~~~~~~^^^.........V.........^^^~~~~~~~
        ~~~~^^....o..o..o..=....C4....^^~~~~~~
        ~~~^^.............=...........^^~~~~~~
  Z:−350 ~~^^.....o.....o..=......F.....^^~~~~~
        ~~~^^............=..............^^~~~~
        ~~~~^^....o..o..=.............^^~~~~~~
        ~~~~~~^^^^......=..........^^^^~~~~~~~
        ~~~~~~~~~~^^^^^A###^^^^^^^^~~~~~~~~~~~
 Z:−270 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
                           o = menhir    F = feu de brume
```

| Lieu | Position | Taille | Ce qu'on y fait |
|---|---|---|---|
| **La cale** (accostage, A) | (−650, −275) | cale de pierre de 8 × 20 m (pour le canot ; le navire mouille à 60 m) | on y arrive en canot, dans la brume |
| **L'alignement** | (−715 à −665, −390 à −310) | 9 menhirs de 3 à 5 m, alignés vers le feu, à 6 m les uns des autres | dans la brume, on suit les pierres (le chemin s'efface) |
| **Le feu de brume** (F) | (−595, −350) | bûcher de 3 m dans un cercle de pierres de 12 m | Maëlle l'allume : sa fumée et sa lueur se voient de toute la mer le soir ; la brume se lève autour |
| **La maison du passeur** (C) | (−605, −395) | maison de pierre de 12 × 16 m, 2 pièces de 8 m de petit côté, cheminée | **morceau 4** dans un coffre, sous le lit clos ; le dernier morceau complète la carte |
| **Le Guetteur** (V) | (−665, −410) | rocher plat de 11 m | **point de vue** vers le nord-est : par temps clair, la Dent de l'Écueil |

## 4. L'Écueil sans nom — l'île du trésor (140 × 110 m)

Une case ASCII = 7 m. Une aiguille de roche (la Dent, 40 m), un anneau de récifs, une seule passe au sud marquée par deux
perches (des amers : on s'aligne dessus pour entrer).

```
      X: −20                     +50                    +120
 Z:−970 ~~~~~~~~**~~~~**~~~~~~~**~~~~~~**~~~~
        ~~~**~~~~~~~~~^^^^^^^~~~~~~~~~~~**~~~
        ~~~~~~~~~~^^^^^Dent^^^^^~~~~~~~~~~~~~
        ~**~~~~~^^^^^^^^^^^^^^^^^^^~~~~~~**~~
        ~~~~~~^^^^^^[grotte]^^^^^^^^~~~~~~~~~
  Z:−900 ~~~~~^^^.........G.........^^^~~~**~
        ~**~~~^^.........=...........^^~~~~~~
        ~~~~~~~^^^......=.........^^^~~~~~~~~
        ~~~**~~~~~^^^..=......^^^^~~~~~~~**~~
        ~~~~~~~~~~~~~A..~~~~~~~~~~~~~~~~~~~~~
 Z:−830 ~~~**~~~~~~~~|~|~~~~~~~~~~~~**~~~~~~~
                    perches de la passe (30 m de large)
```

| Lieu | Position | Taille | Ce qu'on y fait |
|---|---|---|---|
| **La passe** | (+45, −830) | 30 m de large entre les récifs (plus de 4 fois la largeur du navire), 2 perches à 30 m l'une de l'autre ; le navire mouille dans l'anse au bout de la passe et l'on gagne la plage en canot | on s'aligne sur les perches ; hors de la passe, la coque touche |
| **La plage de galets** (accostage, A) | (+45, −845) | 30 m de plage | on échoue le bateau, on marche |
| **Le sentier de la grotte** | de la plage à la grotte | 85 m, 4 m de large | montée courte dans les rochers |
| **La grotte marine** (G) | (+50, −915) | entrée de 5 × 6 m, salle de 14 × 20 m, plafond de 7 m, l'eau au fond | le coffre de la carte (fin) ; reflets de l'eau au plafond, lanterne de Maëlle |
| **La Dent** | (+50, −950) | aiguille de 40 m | repère, seulement de loin (pas d'escalade) |

## 5. Où sont les 4 morceaux (résumé)

| Morceau | Île | Lieu | Ce qu'il révèle sur la carte papier |
|---|---|---|---|
| 1 | Enez Hir | lanterne du phare (en haut, 22,5 m) | le contour d'Enez Hir et la chapelle |
| 2 | Enez Hir | crypte de la chapelle | Karreg Ruz et son arche, le récif de l'Est |
| 3 | Karreg Ruz | niche sous l'Arche | Enez ar Vrumenn, l'alignement, « le feu » |
| 4 | Enez ar Vrumenn | coffre de la maison du passeur | l'Écueil, la passe et ses perches, « là où le phare ne passe pas » |
