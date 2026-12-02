# La carte déchirée — fiche du voilier : le *Penn-Ar-Bed*

Fiche de concept : ce qu'est le bateau, comment il se lit, comment on le mène, et les étapes pour le fabriquer dans
Blender jusqu'à l'essai dans l'eau de Godot.

## 1. Concept

Petit voilier de travail breton à une seule personne, robuste et vieux : coque en bois peinte (vert bouteille, liston
blanc cassé, fond rouge antifouling qui sort quand il gîte), un mât, une grand-voile à corne ocre rapiécée, un pont
dégagé où Maëlle se tient à la barre. Il doit avoir l'air d'un outil qu'on entretient soi-même : clous, rapiéçages,
cordages lovés, peinture refaite par endroits.

**Silhouette à lire de loin :** coque basse et ronde, mât un peu en avant du milieu, grande voile trapézoïdale ocre,
long bout-dehors en avant. Reconnaissable en ombre chinoise à 100 m.

## 2. Dimensions (échelle 1,1 — un bateau doit rester crédible à l'eau ; pont dégagé pour la caméra)

| Élément | Valeur |
|---|---|
| Longueur de coque | 6,6 m (bout-dehors : + 1,8 m) |
| Largeur (bau) | 2,3 m |
| Franc-bord (hauteur au-dessus de l'eau) | 0,7 m au milieu, 1,0 m à l'étrave |
| Tirant d'eau | 0,9 m (quille) |
| Mât | 7,5 m au-dessus du pont, à 2,6 m de l'étrave |
| Grand-voile à corne | 4,6 m de guindant, 3,4 m de bordure, corne de 3,1 m à 40°, ≈ 17 m² (corrigé au blocage : la voile haute et étroite de 5,5 × 3,0 se lisait comme une voile au tiers) |
| Bôme | 3,6 m, à 1,9 m au-dessus du pont (on passe dessous sans se baisser) |
| Gouvernail | safran 1,4 m de haut, barre franche de 1,3 m |
| Pont | 4,5 m × 1,8 m praticable ; hiloire (rebord) de 0,25 m ; cockpit arrière de 1,8 × 1,4 m |

## 3. Où se tient le joueur, ce qu'on voit

- **Poste de barre :** dans le cockpit arrière, assise sur le banc tribord, la barre dans la main droite. La caméra
  (3e personne) se place derrière et au-dessus, côté au vent, et ne passe jamais dans la voile ni sous le pont.
- **Se déplacer à bord :** du cockpit à l'étrave par le passavant (0,5 m de large de chaque côté) ; à l'étrave pour
  mouiller l'ancre ; au pied du mât pour la voile. Les bords du pont sont praticables avec une rambarde basse.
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
   taquets, biseaux partout ; voile avec ourlets, laizes, ralingue ; budget de triangles (≤ 17 000 en tout).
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
