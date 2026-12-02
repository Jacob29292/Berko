# La carte déchirée — kit modulaire

Toutes les pièces sont modélisées dans Blender (piloté en Python), dépliées, peintes à la main, exportées en glTF
(.glb) vers Godot. Chaque pièce respecte la bible artistique (biseaux, croche avec logique, échelle 1,4-1,6x pour ce qu'on
parcourt).

## Règles communes

- **Unités :** 1 unité Blender = 1 m. Axe Z vers le haut dans Blender → Y vers le haut dans Godot (export glTF « +Y up »).
- **Origine :** au bas de la pièce, au coin « avant-gauche » de la case pour les pièces d'architecture (elles s'emboîtent
  sur la grille), au centre du pied pour les accessoires.
- **Grille de construction :** case de **1,5 m** au sol (≈ 1 m × 1,5 d'échelle), hauteur d'étage **3,75 m**
  (plafond 3,5 m + plancher 0,25 m). Les murs font 1 case (1,5 m) ou 2 cases (3 m) de long. Les angles se font par des
  pièces d'angle dédiées (pas de chevauchement de murs).
- **Collisions :** chaque pièce a une collision à sa vraie forme : un maillage simplifié « _col » exporté avec elle
  (convexe pour les accessoires, triangles pour l'architecture). Jamais une boîte rétrécie.
- **Niveaux de détail :** LOD0 (près) et LOD1 (≥ 25 m, ~40 % des triangles) pour les pièces de plus de 1 500 triangles.
- **Textures :** atlas peints à la main par famille, couleur de base + (option) carte de rugosité ; pas de carte de
  normales sauf pour le voilier. Densité : 512 px/m (voilier, accessoires), 256 px/m (architecture), 128 px/m (lointain).
- **Nommage :** `famille_piece_variante` (ex. `quai_planche_a`, `cabane_mur_porte`, `acc_tonneau_b`).

## 1. Voilier (une pièce articulée, voir voilier-fiche.md)

| Pièce | Dimensions (m) | Triangles (LOD0) | Texture |
|---|---|---|---|
| Coque + pont | 6,6 L × 2,3 l × 1,2 h | 9 000 | 2048² (coque, pont) |
| Mât + bôme + gréement | mât 7,5 h, bôme 3,2 | 2 500 | 1024² (bois, métal, cordages) |
| Grand-voile (déformable, 2 os par bande) | 5,5 h × 3,0 | 1 200 | 1024² (toile, ralingue, numéro peint) |
| Gouvernail + barre | 1,4 h, barre 1,3 | 800 | dans l'atlas « bois » |
| Ancre + chaîne + guindeau | ancre 0,9 | 900 | dans l'atlas « métal » |
| Accessoires de bord (caisson, lanterne, seau, défenses ×3, cordages lovés) | 0,3-0,8 | 2 500 en tout | atlas accessoires |

## 2. Quai

| Pièce | Dimensions (m) | Triangles | Texture |
|---|---|---|---|
| `quai_planche_a/b/c` (tronçon de 1 case) | 1,5 × 3,0 × 0,15 | 300 | atlas bois 2048² partagé |
| `quai_pieu_a/b` | Ø 0,35 × 4,0 | 250 | idem |
| `quai_bout` (extrémité avec bitte d'amarrage) | 3,0 × 3,0 | 900 | idem |
| `quai_echelle` (descente à l'eau, praticable) | 0,8 × 3,0 | 400 | idem |
| `quai_ponton_flottant` | 3,0 × 4,5 | 800 | idem |

## 3. Cabanes (de goémoniers, de pêcheurs)

| Pièce | Dimensions (m) | Triangles | Texture |
|---|---|---|---|
| `cabane_mur_plein` (pierre jusqu'à 1 m, bois au-dessus) | 1,5 × 3,75 × 0,6 | 600 | atlas pierre 2048² + atlas bois |
| `cabane_mur_porte` (porte 1,4 × 3,0) | 3,0 × 3,75 × 0,6 | 900 | idem |
| `cabane_mur_fenetre` | 1,5 × 3,75 × 0,6 | 800 | idem |
| `cabane_angle` | 0,6 × 3,75 × 0,6 | 300 | idem |
| `cabane_toit_pan` (ardoise ou chaume, débord 0,5) | 1,5 × 4,2 | 500 | atlas toits 2048² |
| `cabane_pignon` | 6,0 × 2,5 | 600 | atlas pierre |
| `cabane_plancher` / `cabane_poutre` | 1,5 × 1,5 / 0,25 × 0,3 × 6 | 100 / 200 | atlas bois |
| `cabane_cheminee` | 1,0 × 1,0 × 2,5 | 500 | atlas pierre |
| Mobilier : table, banc, lit clos, coffre, étagère, poêle | 0,5-2,0 | 400-1 200 chacun | atlas accessoires |

## 4. Ruines (chapelle, phare éteint, murets)

| Pièce | Dimensions (m) | Triangles | Texture |
|---|---|---|---|
| `ruine_mur_a/b/c` (hauteurs 1,5 / 3 / 4,5, bord cassé) | 3,0 × h × 0,9 | 700-1 200 | atlas pierre 2048² |
| `ruine_arche` (porte romane) | 3,0 × 4,5 × 0,9 | 1 500 | idem |
| `ruine_colonne_cassee` | Ø 0,6 × 1-3 | 400 | idem |
| `ruine_eboulis_a/b` (tas de pierres, praticable) | 2 × 2 × 0,8 | 800 | idem |
| `muret_pierre_seche` (1 case) | 1,5 × 1,0 × 0,6 | 400 | idem |
| `phare_tour` (modules empilables de 3,75 m, Ø 5) + `phare_lanterne` | Ø 5 × 3,75 / Ø 4 × 4 | 1 500 / 3 000 | atlas pierre + atlas métal 1024² |

## 5. Accessoires (atlas « accessoires » 2048², 512 px/m)

| Pièce | Dimensions (m) | Triangles |
|---|---|---|
| Tonneau (2 variantes) | Ø 0,7 × 1,0 | 600 |
| Caisse (3 tailles) | 0,5 / 0,7 / 0,9 | 150 |
| Casier à homards | 0,9 × 0,6 × 0,5 | 700 |
| Filet (suspendu, plié) | 2 × 1,5 / 0,8 | 500 |
| Bouée, défense, aussière lovée | 0,4-0,8 | 300-500 |
| Lanterne (main, murale) | 0,35 | 500 |
| Ancre de décor, chaîne | 1,2 | 700 |
| Barque échouée (décor) | 3,5 × 1,4 | 2 000 |
| Coffre de la carte (objet de quête, s'ouvre : couvercle séparé) | 0,9 × 0,6 × 0,6 | 1 000 |
| Morceau de carte (objet tenu, en 1re personne) | 0,3 × 0,4 | 200 (texture 1024² dédiée) |

## 6. Budget par île (à vérifier dans Godot, qualité Bas ≥ 270 i/s)

- Une petite île : ≤ 150 pièces visibles, ≤ 400 000 triangles affichés, ≤ 6 atlas 2048².
- Le voilier toujours visible : ≤ 17 000 triangles, 4 textures.
- Pièces répétées en MultiMesh (planches, pierres de muret, éboulis) dès 10 exemplaires.
