# L'île du phare — bible artistique

Tout ce qui entre dans le jeu (modèles, bâtiments en code, shaders, éclairage, placement) suit ce document.
En cas de doute : **plus grand, plus épais, plus penché, plus usé aux bons endroits**.
Captures : `captures/bible/`.

---

## 1. Les trois règles de Jacob (non négociables)

1. **ESPACE** : tout est à l'échelle « 3e personne », environ 1,5 fois le vrai. Plafonds de 3,8 m, portes de 2 × 3 m, passages ≥ 2 m entre les meubles, escaliers de 1,8 m, pièces ≥ 8 × 8 m. Dehors aussi, on espace. « Vaut mieux un peu trop grand que trop petit. »
2. **IMMERSION** : dedans, la même caméra 3e personne qu'au dehors. Elle ne traverse jamais un mur, pas de vue en coupe, le toit ne disparaît pas. On le vérifie à chaque changement avec `outils/video_visite.gd --verifier` : il faut **0 image fautive**.
3. **VOLUME** : jamais de bâtiments « en papier ». Chaque mur a une épaisseur qu'on voit (aux portes, aux fenêtres, aux angles). Toute structure dépasse (poteaux, poutres, cadres, toits). Voir §4.

| À éviter (avant) | Bon (après) |
|---|---|
| ![](captures/bible/a-eviter-papier.jpg) | ![](captures/bible/cabane-coin.jpg) |

---

## 2. Les formes

- **Exagération lisible** : les formes importantes sont épaisses et faciles à lire de loin (silhouette avant détail). Un poteau fait 30 cm, pas 12. Un linteau fait 30 cm de haut et dépasse de 35 cm de chaque côté de la porte.
- **Rien de droit** : chaque planche penche de 0,5 à 1° et a sa propre largeur (17 à 32 cm) et sa propre épaisseur (4,5 à 7 cm). Les poutres sont légèrement de travers. Les bardeaux sont décalés d'une rangée à l'autre. Aucun bord n'est parfaitement aligné.
- **Tout est biseauté** : aucune arête vive. Biseau de 1,5 à 4 cm selon la taille (planche 1,5 cm, poutre 3-4 cm, pierre 12 % de sa taille).
- **Silhouettes fortes** : un toit déborde (80 cm), une cheminée dépasse du faîtage (≥ 1 m), le phare a un socle qui déborde, un balcon sur consoles et une lanterne. Chaque bâtiment doit se reconnaître à sa seule silhouette, en ombre chinoise.
- **Grosses masses, petits détails** : 70 % de grandes surfaces calmes, 20 % de structure (poteaux, cadres, bandeaux), 10 % de petits détails (clous, cordages, outils). Ne jamais couvrir uniformément.

## 3. Les proportions

| Élément | Taille |
|---|---|
| Gardien | ≈ 1,8 m ; tête un peu grande, mains et bottes grosses, épaules larges |
| Porte | 2 m de large × 3 m de haut, embrasure de 40 cm (bois) ou 1 m (phare) |
| Fenêtre | 1,4 × 1,2 m, appui à 1,3 m, volets ouverts |
| Plafond | 3,8 m (cabane), 4 m (salle du gardien) |
| Marche | 20 cm de haut, 28 à 38 cm de profondeur, 12 cm d'épaisseur |
| Table | 0,95 m de haut ; chaise 0,55 m d'assise ; lit 2,4 × 1,4 m |
| Coffre | 0,9 m de haut |
| Mur en bois | 40 cm (double paroi) ; mur du phare 1 m |

Les meubles sont 1,2 à 1,25 fois le vrai, comme les bâtiments.

## 4. Le volume, élément par élément

**Bois (cabane, quai, épave…)**
- Mur à double paroi : planches dehors ET dedans, poteau de 30 cm à chaque jonction, sablière de 30 cm qui dépasse des deux faces, lisse basse de 32 cm.
- Ouvertures : embrasure habillée de planches. Cadre en relief de 10 à 16 cm, linteau épais, appui qui avance de 28 cm et penche (l'eau s'écoule). Volets ouverts avec traverses et écharpe. Meneau et traverse dans les fenêtres.
- Contreventement en écharpe sur les pans pleins (côté dehors).
- Solives qui traversent le mur et sortent de 40 cm (bouts visibles sous le débord).
- Toit : débord de 80 cm (60 cm sur les pignons), voligeage de 14 cm, rive de 30 cm, bardeaux de 55 cm en rangées de 30 cm qui se chevauchent, bas soulevé. Chevrons apparents tous les 60 cm, faîtage, pignons à double paroi.
- Dessous : gros pilotis de 34 cm sur des socles de pierre de 60 à 80 cm, lisses de 36 cm autour du plancher.

**Pierre (phare, ruines, grotte…)**
- Le mur du phare fait 1 m : on voit son épaisseur dans la porte, les meurtrières (tableaux, appui qui déborde dehors, linteau) et le seuil.
- Socle débordant en deux assises (la première avance de 60 cm), bandeaux en relief (à mi-hauteur et sous le balcon), consoles doubles sous le balcon, garde-corps épais (poteaux de 12 cm, main courante, bordure de pierre).
- Dedans : grosses pierres brutes de taille très variable, joints creux, quelques pierres qui dépassent de 15 cm.

**Escaliers (règle ajoutée le 1er déc.)** : jamais de marches qui flottent. De vraies marches épaisses (12 cm) portées par un **limon** (une poutre de 30 cm qui suit la pente), ancré dans le mur par des **consoles**, une **rampe continue** et des poteaux réguliers. Pas de montants en T isolés.

## 5. La palette

**Nuit (le jeu se passe la nuit)**
- Ciel bleu nuit clair `#0E2A47` → horizon `#1F6F78`, grosse lune blanc-bleu.
- Mer turquoise `#3FB8AF` qui reste lisible.
- Lumière chaude des lanternes `#F2A541` / `#C8813F` : chaque source chaude fait une flaque orange qui contraste avec le bleu.
- **La lune garde la couleur** : la nuit, le bois reste brun et chaud, la pierre reste beige-gris, l'herbe reste verte. Seules les ombres bleuissent. Rien ne doit virer au gris-mauve « sans vie ».
- Sable `#E8D3A2`, toile et cuir `#7A3B2E`.

**Jour (pour les vues de présentation)** : mêmes teintes de matière, ciel `#7CC4E4`, soleil chaud, ombres bleu-mauve douces (jamais noires).

## 6. Les matières et leurs règles de peinture

Règle commune (shader « peint ») : **bords éclaircis** (usure, la lumière accroche les arêtes), **creux assombris** (jonctions, bas des pièces, joints : occlusion par sommet + SSAO), **variation de teinte par pièce** (chaque planche ou pierre a la sienne), **coups de pinceau légers** (variations douces à grande échelle, jamais de bruit fin façon photo).

| Matière | Couleurs | Usure peinte |
|---|---|---|
| **Bois** | bruns chauds et ocres ; structure (poteaux, cadres, poutres) **plus foncée** que le remplissage (planches) ; quelques planches plus claires (remplacées) | arêtes éclaircies, bas des planches plus foncé, veinage doux dans le sens de la planche, un peu de gris sur les bois exposés au sel |
| **Pierre** | beiges, gris chauds, quelques ocres et presque noires | joints creux et sombres, pierres bombées, mousse **par plaques** en bas et sur les dessus, traînées d'humidité sous les ouvertures |
| **Enduit chaulé** (phare) | blanc cassé `#E0DCCF`, bandes rouges `#9A2A22` franches | **écaillures aux bords nets et irréguliers**, surtout sur les arêtes, en bas, sous les fenêtres et autour de la porte ; peu de surface (≈ 15 %) ; coulures verticales sous les ouvertures. **Jamais** de taches floues « camouflage ». |
| **Tissu** | rouges et ocres passés, lin | plis épais, bords plus clairs, creux foncés |
| **Métal** | fer noirci, cuivre vert-de-gris (toit du phare) | arêtes polies plus claires, rouille orange dans les creux |

## 7. L'éclairage

- La nuit est **bleue et claire**, jamais noire : on voit les formes partout.
- Dedans, des **lanternes chaudes** (orange), un **poêle** qui rougeoie, des **bougies**, un **fond chaud** très doux, et un peu de **lune bleutée** aux fenêtres. Le contraste chaud/froid reste fort.
- Dehors, les fenêtres éclairées font une lueur chaude qui sort.
- Le phare rallumé est la lumière la plus forte du jeu (faisceau qui tourne).
- Occlusion ambiante (SSAO) partout : le relief ressort.

## 8. La densité de détails, de près et de loin

- **De loin (≥ 30 m)** : seule la silhouette compte (toit, cheminée, socle, balcon, lanterne). Pas de détail qui scintille.
- **À mi-distance (8-30 m)** : la structure se lit (poteaux, cadres, bandeaux, volets, bardeaux).
- **De près (≤ 8 m)** : les planches, les biseaux, l'usure, les clous, les cordages. C'est là qu'on met les petits objets « qui racontent ».
- Les petits objets vont **en groupes posés avec intention** (un filet qui sèche sur le quai, des caisses près de la porte, une rame contre le mur), jamais semés au hasard.
- **Pas de végétation dans les bâtiments** (`outils/verif_placement.gd` le vérifie).

## 9. Exemples (captures du jeu)

| | |
|---|---|
| Cabane de loin : silhouette, cheminée, débord ![](captures/bible/cabane-loin.jpg) | Porte : embrasure, cadre, linteau, volets ![](captures/bible/cabane-porte.jpg) |
| Fenêtre : appui, volets, contreventement ![](captures/bible/cabane-fenetre.jpg) | Dedans : murs épais, solives, lumière chaude ![](captures/bible/cabane-dedans.jpg) |
| Phare de loin : silhouette ![](captures/bible/phare-loin.jpg) | Balcon : consoles, garde-corps ![](captures/bible/phare-balcon.jpg) |
| Dedans du phare : pierre brute, meurtrière ![](captures/bible/phare-dedans.jpg) | Gardien dans l'île ![](captures/bible/gardien-dehors.jpg) |

Corrigé le 1er déc. : écaillures nettes du phare, bois chaud la nuit, vrai escalier (limon, consoles, rampe), socle dégagé. Attention (Godot) : les faces avant tournent dans le sens horaire vu de dehors ; un maillage émis à l'envers paraît creux (on voit le mur derrière).

## 10. Les tests à garder verts

- `outils/video_visite.gd --verifier` : 0 image caméra fautive.
- `outils/partie_complete.gd` : TOUT OK (3 coffres, crabes, phare rallumé).
- `outils/verif_placement.gd` : 0 problème.
- `outils/vues_volume.gd` : vues fixes de près et de loin pour comparer avant/après.
