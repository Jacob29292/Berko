# La carte déchirée — fiche du navire : le *Penn-Ar-Bed* (2 ponts)

> **2 déc. 2026 : le petit voilier est remplacé par un navire à 2 ponts.** Jacob a jugé le voilier trop petit, à
> 6,6 m puis à 9,4 m (« plus gros encore, fie-toi aux jeux qui fonctionnent »). Le navire suit la règle de travail
> suivante : tailles et proportions tirées de jeux publiés (voir `references-echelle.md`), **design entièrement
> original**. On ne reprend aucun nom, aucune silhouette, aucune couleur, aucune disposition ni aucune figure de proue
> d'un autre jeu ou d'une autre œuvre.
>
> **État : blocage validé par Jacob le 2 déc. 2026** (« 1. a ; 2. le navire de 26 m est bien ») : idée A (lougre à 3 mâts,
> goéland) et taille de 26 m retenues. Formes finales faites (§ 5 bis) ; prochaine étape : sculpture de l'usure.

## 1. Concept

Le *Penn-Ar-Bed* est un **lougre breton à trois mâts**, inspiré des chasse-marée : de grandes voiles au tiers sur des
vergues inclinées, une coque ronde et haute, un long beaupré. C'est un navire d'aventure **joyeux et coloré**. Il a
deux ponts :
- le **pont principal**, accueillant et dégagé ;
- l'**entrepont**, habitable : couchettes, cartes, réserves.

Une **cabine** à l'arrière porte la **dunette** sur son toit. Maëlle le mène **seule**.

**Figure de proue : le goéland de l'Écueil** (idée A retenue parmi trois croquis). C'est un goéland aux ailes à demi
ouvertes, couchées le long de l'étrave, la tête tendue sous le beaupré, comme s'il menait le navire. C'est l'oiseau
des îles bretonnes : il annonce la terre.

**Couleurs (à peindre plus tard, dans la palette de la bible) :**
- coque à bandes vives : vert bouteille, ocre et rouge brique ;
- voiles ocre et crème, avec un rapiéçage turquoise ;
- goéland blanc et gris perle, bec jaune.

Interdits respectés : aucune tête d'animal-mascotte ni pelouse sur le pont, aucune silhouette ni disposition reprises.

## 2. Les trois croquis (rendus gris, `rendus/navire/planche_croquis.png`)

| Idée | Silhouette | Figure de proue | Avis |
|---|---|---|---|
| **A** (retenue) | Lougre à 3 mâts, voiles au tiers | Goéland, ailes couchées le long de l'étrave | La plus bretonne et la plus reconnaissable de loin. Trois voiles qui se règlent chacune depuis le pont, c'est un jeu en soi |
| B | Ketch à 2 mâts, voiles à corne, haute dunette | Fée des vagues, manteau en crête de vague | Élégante, mais la silhouette ressemble à un voilier classique |
| C | Cotre géant à 1 mât | Sirène à haute coiffe de dentelle bretonne | Très originale à la proue, mais un seul mât immense écrase la coque |

## 3. Dimensions (blocage, mesurées sur le modèle → `blender/navire_mesures.json`)

h = hauteur de personnage (1,77 m). Les cibles viennent de `references-echelle.md` (navire moyen à 2 ponts d'un jeu
de navires publié, proportions seulement).

| Mesure | Cible | Navire |
|---|---|---|
| Longueur de coque | 14 à 18 h | **26,0 m (14,7 h)** |
| Longueur hors tout (beaupré de 7,5 m) | 18 à 23 h | **33,5 m (18,9 h)** |
| Largeur | 3,5 à 5 h | **7,0 m (4,0 h)** |
| Bastingage au-dessus de l'eau | 1,75 à 2,35 h | **3,95 m (2,2 h)** ; pont principal à 2,9 m |
| Pavois au-dessus du pont | ≥ 0,9 m | **1,0 m** (à la hanche) |
| Passage libre de chaque côté du grand mât | ≥ 1,5 m | **2,8 m** |
| Entrepont : hauteur sous plafond | ≥ 3,0 m | **3,0 m** (plancher à 0,4 m sous la flottaison, sabords au-dessus) |
| Cabine | plafond ≥ 3,0 m | **6,1 × 5,8 m**, plafond de **3,0 m**, porte de 1,8 × 2,6 m |
| Escaliers entre les ponts | ≥ 2,0 m de large | **2,2 m** : pont ↔ entrepont, pont ↔ dunette |
| Grand mât au-dessus du pont | 11 à 14 h | **21 m (11,9 h)** ; misaine de 19 m, tapecul de 12 m sur la dunette |
| Bas des voiles au-dessus du pont | ≥ 2,4 m | **3,0 m** (on ne se baisse jamais) |
| Tirant d'eau | — | 3,0 m (quille) |
| Triangles (blocage) | — | 10 915 |

## 4. Jouable seul : comment Maëlle le mène

- **La barre** (une roue de Ø 1,5 m) est sur le pont principal, devant la cabine. Le **cabestan** est juste devant
  (2 m) et sert à l'ancre comme aux drisses. Les **taquets des écoutes** des trois voiles sont sur le pavois bâbord, à
  portée de main.
- **Voiles :**
  - on les hisse au cabestan et on les borde au taquet ;
  - chaque voile se règle depuis le pont, sans monter dans le gréement ;
  - en solo, on règle d'abord la grand-voile, puis la misaine, puis le tapecul, qui aide à virer.
- **Ancre :** un seul poste, le guindeau à l'avant. Le cabestan la relève depuis la barre.
- **Circulation :**
  - deux escaliers de 2,2 m de large (pont ↔ entrepont, pont ↔ dunette) ;
  - pont dégagé de bout en bout ;
  - le canot pend à l'arrière, sur ses bossoirs.
- **Le canot :** les petites îles n'ont ni quai ni ponton assez grand. On mouille au large et on gagne la plage en
  canot (4,4 m, à rames).

## 5. Comportement sur l'eau (Godot)

- **Flottaison :** sur 4 à 6 points échantillonnés sur la houle (méthode du bassin d'essai). Le navire, lourd, tangue
  lentement et gîte sous le vent.
- **Voiles :** elles se gonflent ou faseyent selon l'angle au vent.
- **Écume et sillage :** écume à l'étrave, sillage large. Les sabords de l'entrepont laissent voir la mer de près.
- **Collisions :** coque à sa vraie forme, jamais dans les rochers ni le quai (0 traversée).

## 5 bis. Formes finales en basse résolution (faites le 2 déc. 2026, `outils/blender/voilier/navire_formes.py`)

Planches avant (blocage) / après (formes) : `rendus/navire/avant_apres_<vue>.png`, une par vue. Les vues sont : profil,
trois-quarts avant et arrière, dessus, proue, et les 4 vues à la 1re personne.

- **Coque :**
  - bordé à franc-bord de 22 virures par bord, joints en creux, épaisseur de 7 cm ;
  - deux préceintes, quille, étrave, tableau en planches ;
  - plat-bord, usé près des enfléchures ; jambettes tous les 0,9 m ;
  - 5 sabords encadrés par bord, mantelets relevés ;
  - une planche de bordé neuve et clouée, à tribord, au-dessus de la flottaison.
- **Ponts :**
  - lattes de 0,24 m qui se resserrent vers les bouts, usées sur les chemins (barre ↔ cabestan, grand mât, escalier de
    la dunette) ; une latte neuve à l'avant ;
  - dans l'entrepont : membrures tous les 0,6 m, barrots tous les 0,9 m, épontilles, pieds des mâts jusqu'à
    l'emplanture ;
  - hiloire et garde-corps autour de l'escalier.
- **Cabine :**
  - murs de 0,25 m, porte et fenêtres encadrées (avec meneau), fenêtres de poupe, barrots apparents ;
  - table à cartes, couchette, coffre ;
  - dunette à balustres.
- **Escaliers :** 2,2 m de large, marches de 0,19 m avec giron et contremarche, limons et rampes polies.
- **Manœuvre :**
  - barre à roue à 8 rayons et poignées polies : une barre franche ne passerait pas la cabine ;
  - cabestan à flasques et barres, guindeau et bittes ;
  - beaupré avec sous-barbe.
- **Gréement :**
  - mâts effilés, cerclés de fer, avec étambrai et pomme ;
  - 3 haubans par bord (2 au tapecul) sur caps de mouton et cadènes, écartés de 1,05 m en bas et réunis en haut ;
  - enfléchures en cordes nouées sur les haubans tous les 0,38 m, qui fléchissent entre deux haubans : un filet
    triangulaire, pas une échelle ;
  - vergues, poulies, drisses ;
  - écoutes ramenées à des taquets du pavois bâbord, à portée de la barre.
- **Voiles au tiers :** du creux, 8 laizes cousues qui se gonflent chacune, deux bandes de ris avec garcettes, un
  rapiéçage sur la grand-voile.
- **Figure de proue :** le goéland, refait le 2 déc. comme une vraie figure de proue :
  - une seule masse continue, adossée à l'étrave sous le beaupré et portée par une console sculptée à petite volute ;
  - corps et cou en courbe douce, tête fière tournée vers l'avant, arcades, bec épais et crochu ;
  - ailes repliées collées au corps, qui épousent les joues de l'avant, avec 3 grandes masses de plumes ;
  - arrondi par une subdivision douce ; les plumes fines viendront de la sculpture haute définition.
- **Canot :** à virures, avec bancs, avirons, bossoirs et palans ; une virure neuve.
- **Budget : 48 540 triangles pour 50 000** (coque 20 332, ponts 7 912, cabine et escaliers 3 676, gréement 8 796,
  voiles 4 668, figure 2 608, canot 548).
  - Justification : un navire de héros, toujours à l'écran, dans un jeu indépendant en 3D stylisée.
  - Ordre de grandeur courant : 40 000 à 60 000 triangles, avec un LOD1 à 40 % au-delà de 60 m.
- **Contrôle :** 0 traversée des 8 mannequins.

## 6. Étapes suivantes

Ce sont les étapes du pipeline, reprises pour le navire :

1. Formes finales en basse résolution :
   - bordé et lisses, sabords, cabine habillée ;
   - gréement complet ;
   - goéland sculpté ;
   - budget de triangles à fixer : environ 40 000 pour un navire toujours à l'écran.
2. Sculpture de l'usure, sur une copie haute définition (le script de l'ancien voilier, `voilier_sculpture.py`, est
   prêt à être adapté).
3. UV et cuisson (normales, occlusion, courbure).
4. Textures peintes à la main, couleurs vives.
5. ~~Rig : voiles, vergues, barre, cabestan, canot.~~ Fait : voir §7.
6. ~~Export glTF et essai dans Godot.~~ Fait : test sans fenêtre (§7). Il reste l'essai dans le bassin.

## 7. Cahier des charges fonctionnel (asset jouable, 1er déc. 2026 ; voiles à corne le 2 déc.)

> **Gréement à corne depuis le 2 déc. 2026** (décision à revoir avec Jacob) : le navire est maintenant une goélette
> bretonne à 3 mâts.
> - La toile est derrière le mât, tenue par des cercles en bois, entre une corne et un gui.
> - Elle se hisse par deux drisses : la drisse de mât et la drisse de pic.
> - L'ancien lougre (voiles au tiers) reste disponible : option `--tiers` du script, ou tag git `navire-voile-au-tiers`.
> - Haubans fixes, raidis des deux bords et placés en avant du mât, pour laisser le gui tourner.
> - Gui de grand-voile à 3 m du pont : il passe au-dessus de la rampe de l'escalier de dunette (et des têtes).

- Script : `outils/blender/voilier/navire_asset.py`.
- Export : `blender/navire_asset.glb`, copié dans `projet/modeles/`.
- Recherches et choix : `navire-fonctionnement.md`.

Chaque pièce mobile est un objet séparé, nommé. Elle est l'enfant d'un vide `pivot_*` placé sur son axe. En Godot, l'axe
Z local du pivot dans Blender devient l'axe Y local.

Les limites viennent du balayage. Il passe par 87 états, avec une vérification BVH à chaque état : 0 traversée et 0 bout
de corde libre. Ces limites sont écrites dans les « extras » glTF des pivots, et le jeu les lit.

| Pièce | Parent | Pivot / axe | Limites | États | Animation |
|---|---|---|---|---|---|
| `vergue_X` (la corne), `gui_X` et `voile_X` (avec ses cercles de mât), pour misaine, grand et tapecul | `bord_X` < `pivot_vergue_X` < `mat_X_haut` | axe du mât : corne et gui ont des mâchoires autour du mât | misaine ±51°, grand ±69°, tapecul ±66° (butée : la toile ou la corne touche les haubans, que la voile soit hissée, à mi-hauteur ou amenée) | bordée, choquée, largue | rotation |
| Creux de la toile | `bord_X` | miroir en x (échelle −1) | suit le côté du gui | creux toujours sous le vent | automatique, selon le signe de l'angle |
| Hisser / amener | `voile_X`, `vergue_X` | forme `affalee` ; la corne descend le long du mât (`hisse_course_m`) et se couche à plat sur le gui | 0 → 1 | hissée, à mi-hauteur, amenée | forme, translation et rotation de la corne |
| Ris | `voile_X`, `vergue_X` | formes `ris_1`, `ris_2` ; la corne descend de la hauteur de la bande, la toile en trop est roulée sur le gui | 0, 1, 2 | | formes et translation |
| Voile gonflée / faseyante | `voile_X` | formes `vent_fort`, `faseye` | 0 → 1 | | formes, pilotées par le vent |
| `roue` | `pivot_roue` | axe de l'arbre (Y du navire) | ±540° (1,5 tour de chaque bord) | | rotation |
| `safran` | `pivot_safran` | mèche, le long de l'étambot | ±35° (roue ±540° → safran ±35°) | | rotation, relié à la roue par les drosses |
| Drosses | sockets `drosse_±1_*` | tambour → réa du pont → sous le pont → tableau → secteur | | | caténaires redessinées à chaque image |
| `cabestan` | `pivot_cabestan` | axe vertical | 0 → 720° (2 tours = ancre au fond) | | rotation |
| `ancre` | `pivot_ancre` | translation −Z, sous le bossoir | 0 → 9 m | à poste, à mi-course, mouillée | translation, chaîne en sockets `chaine_*` |
| `mat_X_haut` (mâts cassables) | `pivot_mat_X_haut` < `mat_X_bas` | cassure à 42 % de la hauteur | chute misaine −75°, grand −85°, tapecul −90° | entier, cassé (avec `eclats_X`) | glisse sur le chicot puis bascule vers bâbord ; voile, vergue et haubans du mât sont cachés |
| `degat_k_*` (6 zones de bordé) | racine | sans pivot | | intact, troué, réparé | échange d'objets |
| `canot` | `pivot_canot` | translation −Z sous les bossoirs | 0 → à l'eau | hissé, à l'eau | translation, palans en sockets `palan_±1_*` |
| `porte_cabine` | `pivot_porte_cabine` | charnière verticale | 0 → 95° | fermée, ouverte | rotation |
| `mantelet_0..9` (sabords) | `pivot_mantelet_k` | charnière le long du bordé, au-dessus du sabord | 0 → 60° (signe propre à chaque mantelet) | fermé, ouvert | rotation |
| Lanternes | `lumiere_*` (vides) | point de lumière | | allumée, éteinte | lumière Godot posée sur le vide |

### Haubans et côté de la voile

La voile au tiers pend sous le vent du mât : à bâbord au repos, avec la vergue tenue par un racage. Les haubans
fonctionnent par paires de haubans volants :
- ceux du bord au vent sont raidis (`haubans_X_tribord_raidis`) ;
- ceux de l'autre bord sont largués et lovés (`*_largues`).

Au changement de bord, la voile passe de l'autre côté (miroir), et les deux jeux de haubans s'échangent. Grâce à ça, un
hauban ne coupe jamais la voile, quelle que soit l'orientation de la vergue. Le balayage le vérifie de 3° en 3°.

Avant cette refonte, l'ancien modèle avait 238 triangles de voile qui traversaient le gréement
(`blender/traversees_avant.json`). Il y en a maintenant 0.

### Preuves

- Planches : `rendus/navire/amplitude_1_vergues_dessus.png`, `amplitude_1_vergues_34.png`,
  `amplitude_2_hisser_affaler_ris.png`, `amplitude_3_roue_safran.png`, `amplitude_4_cabestan_ancre.png` et
  `amplitude_5_6_degats_canot.png`. Les rendus séparés sont dans `rendus/navire/amplitude/`.
- Godot sans fenêtre : `projet/outils/test_navire_asset.gd` → `blender/godot_test_navire_asset.txt`.
  - 22 pivots et 67 maillages.
  - Chaque pivot fait bouger ses pièces, et seulement elles.
  - Les 5 formes de chaque voile se règlent.
  - Les limites des pivots se lisent dans les extras.
- Triangles : 55 888 sur un budget de 60 000.

## Archive : le petit voilier (6,6 m puis 9,4 m)

Ses scripts (`outils/blender/voilier/voilier_*.py`), ses rendus (`rendus/voilier/`) et ses mesures
(`blender/voilier_mesures.json`) sont gardés pour mémoire. Sa règle d'espace n'est plus testée.
