# La carte déchirée — bible artistique

Document de référence pour tout ce qui se voit dans le jeu. Chaque modèle, texture, lumière et écran se vérifie
contre cette page avant d'entrer dans le jeu. En cas de doute : plus simple, plus lisible, plus chaud.

## 1. Le jeu en une phrase

Une navigatrice solitaire reconstitue une carte marine déchirée en quatre morceaux, en naviguant de petite île en petite
île sur un navire à 2 ponts qu'elle mène seule. Chaque morceau trouvé révèle sur la carte la prochaine île — et un peu de
l'histoire de celui qui l'a déchirée.

**Jeu original.** Nos noms, nos lieux, nos personnages, notre look. On s'inspire de principes de métier (comment on peint
l'eau, comment un bateau tangue, comment une interface vit dans le monde), jamais d'un jeu existant : aucun nom, aucune
silhouette, aucun écran, aucun personnage, aucune musique repris d'un autre jeu.

- **Héroïne :** Maëlle Kervran, cartographe, la cinquantaine, solide, cheveux gris noués, ciré vert bouteille rapiécé,
  sacoche à cartes en cuir en bandoulière. Pas une aventurière : une artisane têtue.
- **Le navire :** le *Penn-Ar-Bed*, lougre breton à 3 mâts et 2 ponts, mené par une seule personne, figure de proue
  goéland (voir navire-fiche.md). Il a remplacé le petit voilier le 2 déc. 2026.
- **L'archipel :** les Sept Écueils — îles basses de granit rose et de lande, phares éteints, cabanes de goémoniers,
  chapelles en ruine, épaves. Climat atlantique froid et lumineux, pas tropical.
- **L'antagoniste discret :** le temps — brume, courants, nuit — et les requins (des animaux, pas des monstres :
  voir requin-fiche.md). Plans des îles : iles-plans.md ; déroulement d'une partie : deroulement.md.

## 2. Principes retenus (le « pourquoi » de notre look)

1. **L'eau est le personnage principal.** Elle occupe la moitié de l'écran la plupart du temps. Elle doit avoir de la
   profondeur (couleur qui change avec le fond), du mouvement à trois échelles (houle lente, vagues moyennes, ridules),
   de l'écume là où elle rencontre quelque chose (étrave, rochers, quai), et capter la lumière (reflets du soleil,
   lueur de la lune). Jamais un plan bleu uni ; jamais une eau qui « coupe » net contre la terre.
2. **La lumière raconte l'heure et l'humeur.** Trois moments forts (jour, soir, nuit) avec chacun sa palette (§ 3).
   La lumière est chaude et rasante le plus souvent ; les ombres ne sont jamais noires (bleu-violet la nuit, bleu-vert le
   jour). La brume est un outil de mise en scène : elle cache, puis révèle.
3. **Le navire vit.** Il tangue et roule avec la houle, gîte sous le vent, la voile se gonfle et faseye, les cordages
   bougent, l'étrave fait de l'écume, le sillage reste un moment. Le joueur sent la mer par la caméra et le bateau,
   pas par des chiffres.
4. **L'interface vit dans le monde.** Pas de minicarte ni de boussole à l'écran : la carte déchirée est un objet que
   Maëlle déplie (vue en 1re personne sur ses mains), la direction du vent se lit sur la girouette et la voile, la
   profondeur sur la couleur de l'eau et la sonde lestée qu'elle peut jeter. Le texte à l'écran est rare, court, peint.
5. **Grand et spacieux** (règle permanente de Jacob, détaillée au § 2 bis) : *vaut mieux faire plus grand que plus
   petit*. Tout ce qu'on parcourt est 1,4 à 1,6 fois le réel, et la caméra n'entre jamais dans un mur.

## 2 bis. La règle d'espace : vaut mieux faire plus grand que plus petit

> « L'IA fait toujours tout trop petit et trop serré ; mieux vaut un peu trop grand que trop petit. » — Jacob

Le 2 déc. 2026, le premier voilier (6,6 m) a été refait à 9,4 m, puis remplacé par un navire à 2 ponts de 26 m :
**les tailles se tirent désormais de jeux publiés qui fonctionnent** (`references-echelle.md`, proportions seulement,
jamais leur design). Avec le premier voilier, on se cognait à la bôme et on ne
pouvait pas se croiser sur le pont. Depuis, **tout se mesure à côté du mannequin de 1,77 m**, et en cas de doute on
agrandit. Les épaisseurs (planches, cordages, murs) restent réelles : on agrandit les espaces, pas l'épaisseur des
choses. Les objets qu'on tient en main (lanterne, carte, gaffe) restent à l'échelle réelle.

**Minimums chiffrés** (ils sont aussi dans `regle-espace.json` ; le test `tests/carte-dechiree-espace.test.ts` les
vérifie sur les mesures du navire, prises dans Blender, et sur celles des plans, dans `mesures-plans.json`) :

| Où | Mesure | Minimum | Ce qu'on a |
|---|---|---|---|
| Navire | Longueur de coque / hors tout | 14 h / 18 h (références : navire moyen à 2 ponts) | 26 m (14,7 h) / 33,5 m (18,9 h) |
| Navire | Passage libre de chaque côté du grand mât | 1,5 m | 2,8 m |
| Navire | Bas des voiles au-dessus du pont | 2,4 m (on ne pense jamais à se pencher) | 3,0 m |
| Navire | Pavois au-dessus du pont | 0,9 m (à la hanche : on ne se sent pas tomber) | 1,0 m |
| Navire | Entrepont et cabine : hauteur sous plafond | 3,0 m | 3,0 m |
| Navire | Escaliers entre les ponts | 2,0 m de large | 2,2 m |
| Bâtiments | Porte | 1,6 m de large × 2,6 m de haut | 1,8 × 3,0 m |
| Bâtiments | Plafond | 3,5 m | 4,0 m (étage de 4,5 m) |
| Bâtiments | Couloir | 2,4 m de large | 3,0 m |
| Bâtiments | Escalier | 1,8 m de large (marches ≤ 0,18 m de haut) | 2,0 m, marches de 0,17 m |
| Bâtiments | Pièce (petit côté) | 8 m | cabane de 8 × 10 m |
| Bâtiments | Passage entre deux meubles | 2,0 m | — |
| Dehors | Chemin, sentier | 3,0 m de large | 4 m |
| Dehors | Quai | 4,0 m de large | 4,5 m |
| Dehors | Ponton | 3,0 m de large | 4 m |
| Dehors | Place, placette | 15 m de petit côté | 25 m |
| Dehors | Passe entre les récifs | 28 m (4 fois la largeur du navire) | 30 m |
| Dehors | Ponton où le navire accoste | 32 m de long (1,2 fois la coque) | 36 m |
| Caméra | — | ne passe jamais dans un mur ; 1re personne à 1,65 m des yeux ; la tête du joueur reste visible | — |

**Comment l'appliquer.**
- Le **blocage** de toute pièce se fait à côté du mannequin, avec une vue à la 1re personne à 1,65 m des yeux.
- Une mesure sous le minimum est une faute qu'on corrige avant d'aller plus loin, pas un détail.
- Si une forme « fait petit » à l'image alors que les mesures passent, on agrandit quand même.

## 3. Palettes par moment du jour

Valeurs indicatives (sRGB). Chaque moment a une couleur dominante, une couleur d'accent et une couleur d'ombre.

| Moment | Ciel | Eau (profonde → claire) | Lumière (soleil/lune) | Ombres | Accent |
|---|---|---|---|---|---|
| **Jour** (matin clair) | #8FC3E0 → #E6F0F2 à l'horizon | #1D4E63 → #3E8C8A → #8CC9B8 (bas-fond) | #FFF1D6, assez haut | #4E6F86 (bleu-gris) | #E2A23B (ocre des cirés, bouées) |
| **Soir** (heure dorée) | #F2B272 → #E9837A → #6E5C8E en haut | #24405C → #6B6F86, reflets #FFC98A | #FFB36B, très rasante | #5B4A7A (violet) | #E05A3A (rouge brique des toits) |
| **Nuit** (pleine lune) | #0E1A33 → #253A5E à l'horizon | #0B1F2E → #1C3D4F, reflets lune #C9D8F0 | #AFC4E8 (lune), lanternes #FFB55E | #1A2340 (jamais noir) | #FFB55E (lanternes, phare) |

- La terre : granit rose #C99A8A / #8E6C66, lande #6E7F4A / #A39A5A, sable clair #E3D3B0, goémon #4A4A2A.
- Le bois : chêne usé #8A6A4A, bois flotté gris #A49E94, peinture de coque écaillée (vert #2F5D4A, blanc cassé #E8E2D2).
- Saturation : modérée (le monde est usé, salé) ; on garde la saturation forte pour les accents (≤ 10 % de l'image).

## 4. Règles de formes

1. **Croche, mais avec une logique.** Rien n'est parfaitement droit, mais chaque déformation a une raison : un toit
   s'affaisse au milieu (poids), une planche se gondole (eau), un mât penche sous le vent, une pierre s'use sur ses arêtes
   exposées. Pas de bruit aléatoire « pour faire vieux ».
2. **Silhouettes lisibles d'abord.** Chaque objet se reconnaît en ombre chinoise à 30 m. On exagère les formes
   caractéristiques (le bec d'une aussière, la panse d'un tonneau, le pignon d'une cabane). Test : rendu en noir sur
   blanc, il doit rester lisible.
3. **Formes primaires grosses, détails rares et groupés.** 70 % de grandes masses calmes, 20 % de formes moyennes,
   10 % de petits détails, regroupés là où le regard doit aller (porte, poste de barre, quai).
4. **Biseaux partout.** Aucune arête vive à 90° : un biseau qui attrape la lumière (2-5 cm sur le mobilier, 5-15 cm sur
   l'architecture). C'est ce qui donne le côté « fait main ».
5. **Échelle 1,4-1,6x** pour l'architecture et les espaces parcourus (minimums du § 2 bis) ; l'échelle réelle pour
   ce qu'on tient en main.
6. **Épaisseur visible.** Murs de pierre 70-100 cm, cloisons de bois 25-35 cm, planches de 5-8 cm, voile avec ourlets.
   Jamais de « papier ».

## 5. Règles de textures peintes à la main

1. **Aplats d'abord.** Chaque matière = une couleur de base en aplat + 2 ou 3 valeurs (clair, sombre) posées à la main.
   Pas de photo, pas de texture « scannée ».
2. **Peu de bruit.** Pas de grain fin partout : à 5 m, une texture doit sembler presque unie. Le détail se lit de près.
3. **Coups de pinceau visibles de près.** Des touches de 2 à 6 cm à l'échelle du monde, orientées selon la forme (le fil
   du bois, l'assise des pierres, le pli de la voile).
4. **La lumière est en partie peinte.** Haut des formes un peu plus clair, bas et creux plus sombres (occlusion peinte),
   arêtes biseautées éclaircies (usure). L'éclairage du jeu s'ajoute par-dessus, sans le contredire.
5. **L'usure raconte.** Là où les mains touchent (poignées, barre, bord des marches, rambarde) : plus clair, plus lisse,
   la peinture partie. Là où l'eau touche (bas des coques, pieds de pieux, bas des murs) : traces de niveau, sel blanc,
   algues vertes et noires, rouille qui coule sous le métal. Jamais d'usure uniforme.
6. **Taille de pixel régulière à l'écran (« texel density ») :** 512 px par mètre pour ce qu'on voit de près (voilier,
   accessoires), 256 px/m pour l'architecture, 128 px/m pour le décor lointain. Atlas partagés par famille de pièces.
7. **Une palette par famille de matières** (bois, pierre, métal, tissu, végétal) tirée du § 3 ; un nuancier commun
   à tout le kit pour que les pièces s'accordent entre elles.

## 6. Ce qui est interdit

- Toute reprise d'un jeu existant (noms, lieux, personnages, silhouettes, interface, musique).
- Les textures photo, le bruit numérique fin, les arêtes vives, les couleurs saturées en grand aplat.
- Le texte à l'écran pour expliquer ce que le monde peut montrer.
- Les objets qui se traversent (passe collisions : 0 objet dans un autre, 0 traversée visible).
