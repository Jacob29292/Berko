# La carte déchirée — fiche du requin

Fiche de concept du requin et étapes de fabrication, du modèle Blender à l'essai dans l'eau de Godot. Le requin est un
danger de mer, pas un monstre : c'est un animal qui défend son territoire, qui teste le bateau et qui fuit quand on
lui tient tête.

## 1. Concept

Un requin des eaux froides, massif, gris ardoise sur le dos, ventre blanc cassé, une limite nette entre les deux. Le
vieux mâle a l'aileron dorsal **entaillé** (une encoche en V au bord arrière) : on le reconnaît au premier coup d'œil
et on le retrouve d'une rencontre à l'autre. Le second requin, la nuit, a un aileron intact et plus pointu.

**Silhouette à lire de loin :** l'aileron dorsal haut et triangulaire qui coupe l'eau (c'est souvent tout ce qu'on
voit), la queue en croissant qui balaie l'eau quand il accélère, et une ombre en fuseau sous la surface.

## 2. Dimensions et budget

| Élément | Valeur |
|---|---|
| Longueur | 9 m (≈ un tiers du navire de 26 m, voir references-echelle.md : plus grand que nature, comme les créatures marines des jeux de navires qui marchent, mais pas un monstre) |
| Hauteur du corps | 1,8 m |
| Aileron dorsal | 1,2 m de haut, dépasse de l'eau de 0,9 m (lisible depuis un pont à 3 m au-dessus de l'eau et à 150 m) |
| Nageoires pectorales | 1,8 m d'envergure chacune |
| Queue | 2,3 m de haut (lobe supérieur plus grand) |
| Triangles | ≤ 6 000 (LOD0), ≤ 2 000 (LOD1, au-delà de 40 m) |
| Texture | 1024² peinte à la main (dos, ventre, cicatrices), rugosité dans l'alpha |

## 3. Comportement

**Les signes avant l'attaque, toujours dans le même ordre :**
1. **L'aileron qui tourne :** il apparaît à 60-80 m et fait des cercles autour du bateau, de plus en plus serrés
   (2 tours le soir, 1 seul la nuit).
2. **L'aileron qui plonge :** il disparaît. C'est le signal : 3 à 4 s avant le choc.
3. **L'ombre sous l'eau :** une forme sombre qui grossit en venant vers la coque. Le jour, par contraste ; la nuit,
   par le sillage phosphorescent.
4. **Le choc :** il cogne la coque par le flanc, sous la ligne de flottaison. Le navire tremble et gîte un peu, de
   l'eau entre par un sabord ouvert, la caméra secoue. La coque est abîmée d'un niveau.
5. **Il remonte le long du bord** une seconde, la gueule à la surface : c'est le moment de le repousser.

**Comment on le repousse :**
- **La longue gaffe, par un sabord de l'entrepont** (le pont principal est à 3 m au-dessus de l'eau) : on descend,
  on ouvre le sabord le plus proche et on frappe le museau quand il remonte le long du bordé (fenêtre de 1,2 s).
  Touché : il fuit et ne revient pas avant au moins 60 s. Raté : il replonge et recommence plus vite. Pendant ce
  temps, personne n'est à la barre : c'est le choix du joueur seul.
- **L'eau claire :** dans moins de 4 m d'eau (turquoise), il fait demi-tour. Fuir vers une côte est toujours une
  solution.
- **La lumière** (la nuit) : la lanterne accrochée au beaupré l'empêche d'attaquer par l'avant. Il vient alors par
  le côté, ce qui laisse plus de temps.
- **La vitesse :** au-dessus de 5 m/s, il ne peut que suivre, il n'attaque pas. La bonne allure au vent est donc
  aussi une défense.

**La fuite :** touché, il fait un virage serré en se cabrant à moitié hors de l'eau, donne un grand coup de queue qui
éclabousse, puis plonge et s'en va. Son aileron s'éloigne en ligne droite.

Le requin s'en prend aussi au **canot**, quand Maëlle rame vers une petite île : c'est le moment le plus
dangereux, car le canot est tout près de l'eau.

## 4. Étapes du pipeline studio

Chaque étape correspond à un script Python lancé dans Blender, suivi d'une capture que je regarde. Les vérifications
automatiques sont celles de `outils/blender/verifier_glb.py`.

1. **Blocage gris** (`requin_blocage.py`) : corps en fuseau à partir de 8 sections elliptiques (de la tête à la
   queue), nageoires en plaques épaisses, aux vraies dimensions. Captures de profil, de dessus et de face ; test de
   la silhouette en noir sur blanc. L'aileron entaillé doit se lire.
2. **Formes finales** (`requin_modele.py`) : surface lissée (subdivision contrôlée), fentes des ouïes, bord net des
   nageoires (biseau fin), œil enfoncé, mâchoire dans un maillage à part qui s'ouvre (dents en petites cartes).
   Budget : ≤ 6 000 triangles.
3. **Sculpture** (sur une copie haute définition) : cicatrices, plis derrière les ouïes, encoche de l'aileron, puis
   cuisson de l'occlusion et de la courbure pour guider la peinture.
4. **UV** : un seul îlot pour le corps (couture sous le ventre, invisible), nageoires à part. 1024², densité régulière.
5. **Texture peinte à la main** : aplat gris ardoise / blanc cassé avec une limite franche → valeurs plus claires sur
   le dessus des formes, plus sombres dans les creux → cicatrices claires et griffures → un peu de vert d'algue sur
   l'aileron. Vérification de près (touches visibles) et à 20 m (presque uni).
6. **Rig fait main** (`requin_rig.py`) :
   - **Colonne souple** : 9 os en chaîne de la tête à la queue, poids lissés sur 2 os voisins (pas de cassure). Une
     contrainte d'IK le long d'une courbe (Spline IK) permet de poser la nage en tordant une seule courbe.
   - **Mâchoire** : 1 os, rotation limitée à 35°.
   - **Nageoires** : 2 pectorales (2 os chacune), dorsale (1 os qui plie au bout), queue (2 lobes, 1 os chacun).
   - **Yeux** : 1 os chacun (le regard suit la cible).
   - Contrôleurs nommés `CTRL_…` et poids vérifiés en tordant le requin dans tous les sens : aucune déformation qui
     déchire ou qui écrase.
7. **Animations posées à la main**, clé par clé, chacune dans une action glTF séparée :

   | Animation | Durée | Notes |
   |---|---|---|
   | `nage` | cycle de 1,6 s | ondulation d'amplitude croissante vers la queue (la tête bouge à peine), pectorales qui ajustent |
   | `nage_rapide` | cycle de 0,9 s | même chose, plus ample ; aileron couché un peu en arrière |
   | `virage_g` / `virage_d` | 1,2 s | le corps s'enroule, la queue fouette |
   | `cercle` | cycle de 2,4 s | penché vers l'intérieur, aileron hors de l'eau |
   | `plongee` | 1,0 s | tête vers le bas, coup de queue, l'aileron disparaît |
   | `attaque` | 1,4 s | accélération, gueule ouverte au dernier tiers, choc, recul |
   | `remontee_bord` | 1,2 s | tête hors de l'eau le long du flanc (fenêtre de la gaffe), mâchoire qui claque |
   | `touche_fuite` | 1,6 s | cabré, grand coup de queue, plongée et départ |

   Les courbes sont travaillées à la main : anticipation avant l'attaque, retombée après le choc, rien de linéaire.
8. **Export glTF (.glb)** : +Y vers le haut, mètres, texture embarquée, origine au centre du corps, toutes les actions
   exportées. Vérification automatique avant l'import : UV, texture, échelle, actions présentes.
9. **Dans Godot** : un `AnimationTree` mélange nage, cercle, attaque et fuite. Une couche procédurale **s'ajoute** aux
   clés posées à la main : la colonne suit la courbure de la trajectoire, et la tête vise la cible. Le requin suit
   un chemin sur l'eau : cercle autour du bateau, plongée, charge. Il produit une gerbe à la surface, une écume
   d'aileron et un sillage phosphorescent la nuit, et ne traverse jamais le bateau (collision de la coque).
   Captures regardées (de jour, au soir, la nuit), et nombre d'images par seconde mesuré en qualité Bas avec deux
   requins.
