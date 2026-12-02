# La carte déchirée — plans des îles

Les plans vus de haut : où sont les 4 morceaux de carte, les chemins, les points de vue, les lieux visitables et les
endroits où l'on accoste. Vue d'ensemble dessinée en SVG : `iles-plans.svg`.

**Conventions**
- Le nord est en haut. Coordonnées en mètres : X vers l'est, Z vers le sud ; l'origine est au centre de la grande
  île. Dans Godot, c'est le même repère (Y vers le haut).
- **Règle d'espace** (grand et spacieux) : chemins de 3 m de large au minimum, quais de 3 m, portes de 1,4 × 3 m,
  plafonds de 3,5 m au moins. Aucun passage praticable n'a moins de 2,5 m de large.
- Légende ASCII : `~` mer, `.` lande ou herbe, `^` rochers ou falaise, `=` chemin (3 m), `#` quai ou ponton,
  `C` cabane, `P` phare, `R` ruine, `V` point de vue, `A` accostage, `1`…`4` morceaux de carte, `*` danger (récifs).

## Vue d'ensemble de l'archipel (≈ 2 000 × 1 400 m)

| Île | Centre (X, Z) | Taille | Point haut | Rôle |
|---|---|---|---|---|
| **Enez Hir** (la grande île) | (0, 0) | 440 × 300 m | 28 m (le Menez) | départ, tutoriel, morceaux 1 et 2 |
| **Karreg Ruz** (le rocher rouge) | (+700, −250) | 160 × 110 m | 22 m (l'Arche) | morceau 3 |
| **Enez ar Vrumenn** (l'île de la brume) | (−650, −350) | 180 × 120 m | 9 m (le Guetteur) | morceau 4 |
| **L'Écueil sans nom** (l'île du trésor) | (+50, −900) | 100 × 80 m | 30 m (la Dent) | coffre de la carte, fin |

**Traversées** (le voilier va à 6 m/s par bon vent, 3 m/s au près) :

| Trajet | Distance | Durée à bon vent | Danger |
|---|---|---|---|
| Enez Hir → Karreg Ruz | ≈ 700 m | ≈ 2 min | récif de l'Est (rochers à fleur d'eau) ; 1er aileron au loin |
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

## 1. Enez Hir — la grande île (440 × 300 m)

Une case ASCII = 10 m.

```
      X: -220                         0                          +220
 Z:-150 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~~~~~~~~~~~~~~^^^^^^^^^~~~A~~~~~~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~~~~~~^^^^^^^^........^^^#^^^^^^~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~^^^^^......................=......^^^^^~~~~~~~~~~~~
        ~~~~~~^^^^............................=.........^^^^^~~~~~~~
        ~~~~^^P=====...........V..............=.............^^^~~~~~
  Z:-50 ~~~^^^^^^^...=========Menez===========..............R2^^~~~
        ~~~^^^^^^......(28 m)....=.............=========R=====^^~~***
        ~~~~~^^^^^.................=...........................^^~~***
        ~~~~~~~^^^^................=.........................^^^~~~***
   Z:0  ~~~~~~~~~^^^^..............=......................^^^^~~~~~~
        ~~~~~~~~~~~^^^^............=...................^^^^~~~~~~~~~
        ~~~~~~~~~~~~~~^^^^.........=.C.C.............^^^~~~~~~~~~~~~
        ~~~~~~~~~~~~~~~~~^^^^......=C..C..........^^^~~~~~~~~~~~~~~~
  Z:+90 ~~~~~~~~~~~~~~~~~~~~^^^....=====C......^^^~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~~~~~~~~~~~~~~~^^^^^^###^^^^^^^~~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~###A~~~~~~~~~~~~~~~~~~~~~~~~~~~
 Z:+150 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~###~~~~~~~~~~~~~~~~~~~~~~~~~~~~
```

| Lieu | Position | Taille | Ce qu'on y fait |
|---|---|---|---|
| **Le port** (accostage principal, A) | (0, +130) | quai de 45 × 3 m + ponton flottant de 3 × 4,5 m, échelle | départ ; le *Penn-Ar-Bed* est amarré ; retour pour réparer la coque |
| **Le village des goémoniers** | (0 à +40, +40 à +90) | 4 cabanes (intérieurs de 6 × 9 m, plafond 3,5 m), placette de 15 m | cabane de Maëlle (la carte au mur, la lettre), voisins absents, filets, casiers |
| **Le chemin du phare** | du village vers l'ouest | 230 m, 3 m de large, le long de la falaise | découverte, vue sur la mer à gauche, premières vagues sur les rochers |
| **Le phare éteint** (P) | (−200, −40) | tour de Ø 5 m sur 5 modules (19 m) + lanterne ; escalier intérieur de 1,6 m de large | **morceau 1** dans la lanterne, en haut ; on rallume le feu (sert la nuit) ; point de vue |
| **Le Menez** (V) | (−60, −50) | sommet de lande de 28 m, plateau de 20 m | **point de vue** : on voit toutes les îles (sauf l'Écueil, dans la brume) |
| **La chapelle en ruine** (R) | (+180, −40) | nef de 9 × 18 m sans toit, clocher cassé de 14 m (repère de loin), crypte de 6 × 6 m | **morceau 2** dans la crypte, sous la dalle de l'autel (on la pousse) |
| **L'anse du Nord** (accostage secondaire, A) | (+30, −140) | petite cale de 6 m de large | permet de repartir vers le nord sans faire le tour |
| **Le récif de l'Est** (*) | (+260 à +300, −40 à 0) | rochers à fleur d'eau, écume | danger : la coque touche si on coupe trop près |

Chemins : le port → le village → fourche (vers le phare à l'ouest, vers le Menez au nord, vers la chapelle à l'est par
le plateau). Boucle complète ≈ 900 m, soit ≈ 6 min à pied sans courir.

## 2. Karreg Ruz — le rocher rouge (160 × 110 m)

Une case ASCII = 5 m.

```
      X: +620                  +700                   +780
 Z:-305 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~~^^^^^^^^^^^^^^~~~~~~~~~~
        ~~~~~~^^^^^^^^^^^^^^^^^^^^^~~~~~~~
        ~~~~^^^^^^^^[Arche]^^^^^^^^^^~~~~~
        ~~~^^^^^^^^^^^3V^^^^^^^^^^^^^^~~~~
        ~~~^^^^^^^^^^==^^^^^^^^^^^^^^^^~~~
  Z:-250 ~~^^^^.....==....R....^^^^^^^^~~~~
        ~~~^^......==..........^^^^^~~~~~~
        ~~~~^^..====...........^^^^~~~~~~~
        ~~~~~~A###.............^^^~~~~~~~~
        ~~~~~~~~~~~^^^^^^^^^^^^^~~~~~~~~~~
 Z:-195 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
```

| Lieu | Position | Taille | Ce qu'on y fait |
|---|---|---|---|
| **La crique** (accostage, A) | (+640, −205) | ponton de bois de 3 × 12 m, plage de galets | on amarre ; à marée basse, un passage vers une mare |
| **La cabane du gardien de feu** (R) | (+705, −250) | ruine de 6 × 7 m, toit effondré | indice : un carnet (la déchirure de la carte racontée) |
| **Le sentier de l'Arche** | de la crique au sommet | 120 m, 3 m de large, en lacets dans les blocs | escalade douce, éboulis praticables (pentes ≤ 35°) |
| **L'Arche rouge** | (+695, −285) | arche de granit rose de 12 m de haut, 8 m d'ouverture | repère vu de toute la mer ; **morceau 3** dans une niche sous la voûte ; **point de vue** vers l'ouest (fumée d'Enez ar Vrumenn le soir) |

## 3. Enez ar Vrumenn — l'île de la brume (180 × 120 m)

Une case ASCII = 5 m. L'île est basse ; une brume épaisse (visibilité ≈ 25 m) la couvre jusqu'à ce qu'on approche du
feu.

```
      X: -740                  -650                   -560
 Z:-410 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
        ~~~~~~~~~^^^^^^^^^^^^^^^^^^~~~~~~~~~~~
        ~~~~~~^^^.........V.........^^^~~~~~~~
        ~~~~^^....o..o..o..=....C4....^^~~~~~~
        ~~~^^.............=...........^^~~~~~~
  Z:-350 ~~^^.....o.....o..=......F.....^^~~~~~
        ~~~^^............=..............^^~~~~
        ~~~~^^....o..o..=.............^^~~~~~~
        ~~~~~~^^^^......=..........^^^^~~~~~~~
        ~~~~~~~~~~^^^^^A###^^^^^^^^~~~~~~~~~~~
 Z:-290 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
                           o = menhir    F = feu de brume
```

| Lieu | Position | Taille | Ce qu'on y fait |
|---|---|---|---|
| **La cale** (accostage, A) | (−650, −295) | cale de pierre de 6 × 15 m | on remonte la cale dans la brume |
| **L'alignement** | (−700 à −660, −380 à −320) | 9 menhirs de 2,5 à 4 m, alignés vers le feu | dans la brume, on suit les pierres (le chemin s'efface) |
| **Le feu de brume** (F) | (−610, −350) | bûcher de 3 m dans un cercle de pierres de 8 m | Maëlle l'allume : sa fumée et sa lueur se voient de toute la mer le soir ; la brume se lève autour |
| **La maison du passeur** (C) | (−615, −385) | maison de pierre de 9 × 12 m, 2 pièces, cheminée | **morceau 4** dans un coffre, sous le lit clos ; le dernier morceau complète la carte |
| **Le Guetteur** (V) | (−660, −395) | rocher plat de 9 m | **point de vue** vers le nord-est : par temps clair, la Dent de l'Écueil |

## 4. L'Écueil sans nom — l'île du trésor (100 × 80 m)

Une case ASCII = 5 m. Une aiguille de roche (la Dent, 30 m), un anneau de récifs, une seule passe au sud marquée par deux
perches (des amers : on s'aligne dessus pour entrer).

```
      X: 0                     +50                    +100
 Z:-950 ~~~~~~~~**~~~~**~~~~~~~**~~~~~~**~~~~
        ~~~**~~~~~~~~~^^^^^^^~~~~~~~~~~~**~~~
        ~~~~~~~~~~^^^^^Dent^^^^^~~~~~~~~~~~~~
        ~**~~~~~^^^^^^^^^^^^^^^^^^^~~~~~~**~~
        ~~~~~~^^^^^^[grotte]^^^^^^^^~~~~~~~~~
  Z:-900 ~~~~~^^^.........G.........^^^~~~**~
        ~**~~~^^.........=...........^^~~~~~~
        ~~~~~~~^^^......=.........^^^~~~~~~~~
        ~~~**~~~~~^^^..=......^^^^~~~~~~~**~~
        ~~~~~~~~~~~~~A..~~~~~~~~~~~~~~~~~~~~~
 Z:-850 ~~~**~~~~~~~~|~|~~~~~~~~~~~~**~~~~~~~
                    perches de la passe (8 m de large)
```

| Lieu | Position | Taille | Ce qu'on y fait |
|---|---|---|---|
| **La passe** | (+45, −850) | 8 m de large entre les récifs, 2 perches à 12 m l'une de l'autre | on s'aligne sur les perches ; hors de la passe, la coque touche |
| **La plage de galets** (accostage, A) | (+45, −860) | 20 m de plage | on échoue le bateau, on marche |
| **Le sentier de la grotte** | de la plage à la grotte | 60 m, 3 m de large | montée courte dans les rochers |
| **La grotte marine** (G) | (+50, −910) | entrée de 4 × 4 m, salle de 10 × 14 m, plafond de 5 m, l'eau au fond | le coffre de la carte (fin) ; reflets de l'eau au plafond, lanterne de Maëlle |
| **La Dent** | (+50, −935) | aiguille de 30 m | repère, seulement de loin (pas d'escalade) |

## 5. Où sont les 4 morceaux (résumé)

| Morceau | Île | Lieu | Ce qu'il révèle sur la carte papier |
|---|---|---|---|
| 1 | Enez Hir | lanterne du phare (en haut, 19 m) | le contour d'Enez Hir et la chapelle |
| 2 | Enez Hir | crypte de la chapelle | Karreg Ruz et son arche, le récif de l'Est |
| 3 | Karreg Ruz | niche sous l'Arche | Enez ar Vrumenn, l'alignement, « le feu » |
| 4 | Enez ar Vrumenn | coffre de la maison du passeur | l'Écueil, la passe et ses perches, « là où le phare ne passe pas » |
