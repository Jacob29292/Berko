# La carte déchirée — fiche du voilier : le *Penn-Ar-Bed*

Fiche de concept : ce qu'est le bateau, comment il se lit, comment on le mène, et les étapes pour le fabriquer dans
Blender jusqu'à l'essai dans l'eau de Godot.

## 1. Concept

Petit voilier de travail breton à une seule personne, robuste et vieux : coque en bois peinte (vert bouteille, liston
blanc cassé, fond rouge antifouling qui sort quand il gîte), un mât, une grand-voile à corne ocre rapiécée, un pont
dégagé où Maëlle se tient à la barre. Il doit avoir l'air d'un outil qu'on entretient soi-même : clous, rapiéçages,
cordages lovés, peinture refaite par endroits.

**Silhouette à lire de loin :** coque ronde à forte tonture, mât un peu en avant du milieu, grande voile trapézoïdale ocre,
long bout-dehors en avant. Reconnaissable en ombre chinoise à 150 m.

## 2. Dimensions (agrandies le 2 déc. 2026 : « vaut mieux faire plus grand que plus petit »)

Le premier voilier (6,6 × 2,3 m) était trop serré à côté du mannequin de 1,77 m : on se cognait à la bôme, on ne
pouvait pas se croiser sur le pont, le pavois arrivait aux genoux. Il est agrandi sans mise à l'échelle uniforme : les
épaisseurs (planches, cordages, membrures) restent réelles, les virures (13 par bord) et les lattes (13) sont
recalculées. Toutes les mesures d'espace sont **mesurées sur le modèle** par `outils/blender/voilier/mesures.py`
(`blender/voilier_mesures.json`) et vérifiées contre `regle-espace.json` par le test `tests/carte-dechiree-espace.test.ts`.

| Élément | Ancien | **Nouveau** |
|---|---|---|
| Longueur de coque | 6,6 m (+ 1,8 m de bout-dehors) | **9,4 m** (+ 2,5 m de bout-dehors, 11,9 m hors tout) |
| Largeur (bau) | 2,3 m | **3,4 m** |
| Franc-bord (hauteur du bord au-dessus de l'eau) | 0,7 m au milieu, 1,05 m à l'étrave | **1,3 m** au milieu, 1,5 m à l'arrière, 1,85 m à l'étrave |
| Pavois + plat-bord au-dessus du pont | 0,27 m (aux genoux) | **0,91 m** (à la hanche : on ne se sent jamais tomber à l'eau) |
| Passavant libre de chaque côté du mât | ≈ 0,7 m | **1,14 m** (deux personnages s'y croisent à l'aise) |
| Tirant d'eau (quille) | 0,9 m | **1,25 m** |
| Mât | 7,5 m au-dessus du pont, à 2,6 m de l'étrave | **10,5 m**, à 3,7 m de l'étrave (un peu de travers : 3° vers l'arrière, 1,2° vers bâbord) |
| Bôme | 3,6 m, à 1,9 m au-dessus du pont (on se baissait) | **5,0 m, à 2,5 m au-dessus du pont** (2,95 m au-dessus du cockpit : on ne pense jamais à se pencher) |
| Grand-voile à corne | 4,6 m de guindant, corne de 3,1 m, ≈ 17 m² | **6,2 m de guindant, bordure de 4,8 m, corne de 4,3 m à 40°, ≈ 34 m²** |
| Cockpit | 1,65 × 1,24 m | **2,5 × 1,7 m**, bancs de 0,46 m de profondeur : 6 places assises (3 personnages y tiennent debout) |
| Barre franche | 1,3 m, poignée à 0,72 m du plancher | **1,9 m**, poignée à 0,86 m du plancher, à 0,38 m du bord du banc (atteignable assis ou debout) |
| Safran | 1,4 m de haut | **2,5 m de haut** (corde de 0,62 m) |
| Triangles (LOD0) | 10 538 / 17 000 | **15 246 / 24 000** (coque + pont + cockpit 12 566 / 15 000 ; gréement 1 304 / 3 000 ; voile 1 184 / 1 500 ; gouvernail 192 / 800). Budget relevé : le bateau est plus grand et toujours à l'écran, il garde des planches de largeur réelle. |

## 3. Où se tient le joueur, ce qu'on voit

- **Poste de barre :** dans le cockpit arrière, assise sur le banc tribord, la barre dans la main droite. La caméra
  (3e personne) se place derrière et au-dessus, côté au vent, et ne passe jamais dans la voile ni sous le pont.
- **Se déplacer à bord :** du cockpit à l'étrave par le passavant (1,1 m de large de chaque côté du mât) ; à l'étrave pour
  mouiller l'ancre ; au pied du mât pour la voile. Le pavois arrive à la hanche (0,9 m) : on longe le bord sans crainte.
- **De près (à soigner) :** la barre polie par les mains, le banc du cockpit, le guindeau et sa chaîne, le pied de mât
  et les drisses tournées sur les taquets, les rapiéçages de la voile, le nom peint à l'arrière, l'usure de la peinture
  au bord du pont, l'eau qui ruisselle et l'écume à l'étrave.

## 4. Contrôles (simples, lisibles, l'interface reste dans le monde)

- **Voile :** hisser / affaler (touche, le temps que la voile monte), border / choquer (molette ou deux touches) :
  la voile se gonfle ou faseye ; la vitesse dépend de l'angle au vent (lu sur la voile et la girouette en tête de mât).
- **Gouvernail :** gauche / droite (la barre bouge réellement dans la main de Maëlle, le bateau tourne avec inertie).
- **Ancre :** mouiller / relever (à l'étrave ; la chaîne se déroule, le bateau s'arrête et tourne au vent).
- **Quitter la barre :** se lever et marcher sur le pont (le bateau continue sur sa lancée, ralentit, dérive).
- **Pas d'indicateur à l'écran :** le vent se voit (voile, girouette, risées sur l'eau), la vitesse se sent (écume,
  sillage, son de l'étrave), la profondeur se lit dans la couleur de l'eau.

## 5. Comportement sur l'eau (Godot)

- Flottaison par 4 à 6 points (étrave, poupe, flancs) échantillonnés sur la houle de l'océan : le bateau tangue et roule.
- Gîte selon la force du vent dans la voile ; la voile, la bôme et les cordages ont leurs propres ressorts.
- Écume à l'étrave et sillage qui s'élargit ; gouttes au contact des vagues.
- Collisions : coque à sa vraie forme (convexe simplifiée), jamais dans les rochers ni le quai (0 traversée).

## 6. Étapes dans Blender (piloté en Python, chaque étape = un script + une capture regardée)

1. **Blocage gris** : formes primaires (coque en courbes de niveau, mât, bôme, voile plane, gouvernail) aux vraies
   dimensions ; capture de profil, de face, de 3/4 ; vérification de la silhouette en noir sur blanc.
2. **Formes finales** : coque lissée (subdivision contrôlée), bordages, liston, hiloire, cockpit, banc, guindeau,
   taquets, biseaux partout ; voile avec ourlets, laizes, ralingue ; budget de triangles (≤ 24 000 en tout).
3. **Sculpture de l'usure** (sur une copie haute définition) : bords du pont arrondis par l'usage, coups dans la coque,
   bois fendu au bout des planches, rapiéçages en relief sur la voile → cuisson en occlusion et courbure pour guider la
   peinture.
4. **UV** : dépliage propre, îlots orientés selon le fil du bois, densité 512 px/m, atlas coque/pont 2048², gréement
   1024², voile 1024².
5. **Textures peintes à la main** : aplats par matière (bois, peinture, métal, toile, cordage) → valeurs claires et
   sombres → usure là où les mains et l'eau touchent → rapiéçages, nom peint, numéro sur la voile. Contrôle de près
   (coups de pinceau visibles) et de loin (presque uni).
6. **Rig et préparation** : os de la voile (bandes déformables), pivot de la bôme, du gouvernail et de la barre, point
   d'attache de la chaîne ; maillages de collision « _col ».
7. **Export glTF (.glb)** : +Y vers le haut, mètres, textures embarquées, origine au niveau de la flottaison au centre ;
   vérification automatique (UV, textures, échelle, axes) avant import.
8. **Essai dans l'eau de Godot** : le bateau sur la houle (tangage, roulis, gîte), la voile au vent, la caméra du kit
   autour, le joueur à la barre ; captures regardées (calme, vent fort, nuit) et i/s en qualité Bas.
