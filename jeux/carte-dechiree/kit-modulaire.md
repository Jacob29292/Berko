# La carte déchirée — kit modulaire

Toutes les pièces sont modélisées dans Blender (piloté en Python), dépliées, peintes à la main, puis exportées en glTF
(.glb) vers Godot. Chaque pièce respecte la bible artistique : biseaux, formes « croches » qui ont une raison, et la
**règle d'espace** (bible § 2 bis) : *vaut mieux faire plus grand que plus petit*.

Les mesures d'espace de ce document sont aussi dans `mesures-plans.json`. Le test `tests/carte-dechiree-espace.test.ts`
les vérifie contre les minimums de `regle-espace.json` ; changer une mesure ici, c'est la changer là aussi.

## Règles communes

- **Unités :** 1 unité Blender = 1 m. L'axe Z de Blender (vers le haut) devient l'axe Y de Godot (export glTF « +Y up »).
- **Origine :**
  - pièces d'architecture : au bas de la pièce, au coin « avant-gauche » de la case, pour qu'elles s'emboîtent sur la
    grille ;
  - accessoires : au centre du pied.
- **Grille de construction** (agrandie le 2 déc. 2026) :
  - case de **2,0 m** au sol, au lieu de 1,5 m ;
  - hauteur d'étage **4,5 m**, au lieu de 3,75 m : plafond de 4,0 m et plancher de 0,5 m ;
  - murs de 1 case (2 m) ou de 2 cases (4 m) de long ;
  - les angles se font avec des pièces d'angle dédiées : jamais deux murs qui se chevauchent.
- **Espace (minimums, à côté du mannequin de 1,77 m) :**

  | Élément | Minimum | Dans le kit |
  |---|---|---|
  | Porte | 1,6 × 2,6 m | 1,8 × 3,0 m |
  | Plafond | 3,5 m | 4,0 m |
  | Couloir | 2,4 m de large | 3,0 m (une case et demie) |
  | Escalier | 1,8 m de large | 2,0 m de large ; marches de 0,17 m de haut et 0,35 m de profondeur ; palier tous les 2,2 m de montée |
  | Pièce, petit côté | 8 m | une cabane fait 8 × 10 m à l'intérieur |
  | Passage entre deux meubles | 2,0 m | — |

- **Collisions :** chaque pièce a une collision à sa vraie forme, un maillage simplifié « _col » exporté avec elle
  (convexe pour les accessoires, en triangles pour l'architecture). Jamais une boîte rétrécie.
- **Niveaux de détail :** pour les pièces de plus de 1 500 triangles, un LOD0 (de près) et un LOD1 (à partir de 25 m,
  environ 40 % des triangles).
- **Textures :**
  - atlas peints à la main, un par famille de pièces : couleur de base, plus une carte de rugosité si besoin ;
  - pas de carte de normales, sauf pour le navire ;
  - densité : 512 px/m (navire de près, accessoires), 256 px/m (architecture), 128 px/m (décor lointain).
- **Nommage :** `famille_piece_variante` (ex. `quai_planche_a`, `cabane_mur_porte`, `acc_tonneau_b`).

## 1. Navire (une pièce articulée, voir navire-fiche.md ; blocage en attente de validation)

Navire à 2 ponts de 26 m (33,5 m hors tout) × 7,0 m, tailles tirées de `references-echelle.md`. Budget à fixer aux
formes finales, environ 40 000 triangles en tout (contre 24 000 pour l'ancien voilier) : il est toujours à l'écran et
trois fois plus long.

| Pièce | Dimensions (m) | Triangles (LOD0, prévision) | Texture |
|---|---|---|---|
| Coque, pont principal, entrepont | 26 × 7,0 × 7 (de la quille au pavois) | 20 000 | 2 atlas 2048² (coque, ponts) |
| Cabine et dunette (plafond de 3,0 m) | 6,1 × 5,8 × 3,3 | 4 000 | atlas « bois » |
| 3 mâts, vergues, haubans | 21 / 19 / 12 m | 5 000 | 1024² (bois, métal, cordages) |
| 3 voiles au tiers (déformables) | ≈ 130 m² en tout | 3 000 | 2048² (toile, rapiéçages) |
| Barre, cabestan, guindeau, taquets | — | 2 500 | atlas « métal » |
| Figure de proue (le goéland) | 3,3 m de long | 2 500 | 1024² dédiée |
| Canot et bossoirs | 4,4 × 1,7 | 1 500 | atlas « bois » |
| Accessoires de bord | — | 2 500 | atlas « accessoires » |

## 2. Quai (4,5 m de large : deux personnages et un chariot s'y croisent)

| Pièce | Dimensions (m) | Triangles | Texture |
|---|---|---|---|
| `quai_planche_a/b/c` (tronçon d'une case) | 2,0 × 4,5 × 0,2 | 350 | atlas « bois » 2048², partagé |
| `quai_pieu_a/b` | Ø 0,45 × 5,0 | 250 | idem |
| `quai_bout` (extrémité avec bitte d'amarrage) | 4,5 × 4,5 | 900 | idem |
| `quai_echelle` (descente à l'eau, praticable) | 1,2 × 3,5 | 400 | idem |
| `quai_ponton_flottant` | 4,0 × 6,0 | 900 | idem |
| `ponton_long` (tronçon de 6 m, on en aligne 6 pour un ponton de 36 m où le navire accoste) | 4,5 × 6,0 | 700 | idem |

## 3. Cabanes (de goémoniers, de pêcheurs)

Une cabane fait 8 × 10 m à l'intérieur, sous un plafond de 4 m ; meubles espacés de 2 m au moins.

| Pièce | Dimensions (m) | Triangles | Texture |
|---|---|---|---|
| `cabane_mur_plein` (pierre jusqu'à 1,2 m, bois au-dessus) | 2,0 × 4,5 × 0,7 | 650 | atlas « pierre » 2048² + atlas « bois » |
| `cabane_mur_porte` (porte de 1,8 × 3,0) | 4,0 × 4,5 × 0,7 | 950 | idem |
| `cabane_mur_fenetre` (fenêtre de 1,2 × 1,4, appui à 1,1 m) | 2,0 × 4,5 × 0,7 | 850 | idem |
| `cabane_angle` | 0,7 × 4,5 × 0,7 | 300 | idem |
| `cabane_toit_pan` (ardoise ou chaume, débord de 0,6) | 2,0 × 5,2 | 500 | atlas « toits » 2048² |
| `cabane_pignon` | 8,0 × 3,2 | 650 | atlas « pierre » |
| `cabane_plancher` / `cabane_poutre` | 2,0 × 2,0 / 0,3 × 0,35 × 8 | 100 / 200 | atlas « bois » |
| `cabane_cheminee` | 1,2 × 1,2 × 3,0 | 500 | atlas « pierre » |
| `cabane_escalier` (2,0 m de large, marches de 0,17 m) | 2,0 × 6,0 × 4,5 | 900 | atlas « bois » |
| Mobilier : table, banc, lit clos, coffre, étagère, poêle | 0,5 à 2,2 (à l'échelle réelle : on les touche) | 400 à 1 200 chacun | atlas « accessoires » |

## 4. Ruines (chapelle, phare éteint, murets)

| Pièce | Dimensions (m) | Triangles | Texture |
|---|---|---|---|
| `ruine_mur_a/b/c` (hauteurs de 2, 4 et 6 m, bord cassé) | 4,0 × h × 1,0 | 700 à 1 200 | atlas « pierre » 2048² |
| `ruine_arche` (porte romane de 2,4 × 4,0) | 4,0 × 6,0 × 1,0 | 1 500 | idem |
| `ruine_colonne_cassee` | Ø 0,8 × 1,5 à 4 | 400 | idem |
| `ruine_eboulis_a/b` (tas de pierres, praticable) | 3 × 3 × 1,0 | 800 | idem |
| `muret_pierre_seche` (une case) | 2,0 × 1,1 × 0,7 | 400 | idem |
| `phare_tour` (modules empilables de 4,5 m, Ø 7, escalier intérieur de 1,8 m de large) + `phare_lanterne` | Ø 7 × 4,5 / Ø 5 × 5 | 1 600 / 3 000 | atlas « pierre » + atlas « métal » 1024² |

## 5. Accessoires (atlas « accessoires » 2048², 512 px/m ; à l'échelle réelle, puisqu'on les tient ou on les touche)

| Pièce | Dimensions (m) | Triangles |
|---|---|---|
| Tonneau (2 variantes) | Ø 0,7 × 1,0 | 600 |
| Caisse (3 tailles) | 0,5 / 0,7 / 0,9 | 150 |
| Casier à homards | 0,9 × 0,6 × 0,5 | 700 |
| Filet (suspendu, plié) | 2 × 1,5 / 0,8 | 500 |
| Bouée, défense, aussière lovée | 0,4 à 0,8 | 300 à 500 |
| Lanterne (à main, murale) | 0,35 | 500 |
| Ancre de décor, chaîne | 1,2 | 700 |
| Barque échouée (décor) | 4,5 × 1,8 | 2 000 |
| Coffre de la carte (objet de quête, s'ouvre : couvercle séparé) | 0,9 × 0,6 × 0,6 | 1 000 |
| Morceau de carte (objet tenu, vu à la 1re personne) | 0,3 × 0,4 | 200 (texture 1024² dédiée) |

## 6. Budget par île (à vérifier dans Godot : en qualité Bas, au moins 270 images par seconde)

- **Une petite île :** au plus 150 pièces visibles, 400 000 triangles affichés et 6 atlas 2048².
- **Le navire, toujours visible :** environ 40 000 triangles et 6 textures (à confirmer aux formes finales).
- **Pièces répétées** (planches, pierres de muret, éboulis) : en MultiMesh dès 10 exemplaires.
