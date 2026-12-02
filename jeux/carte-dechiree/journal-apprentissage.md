# Journal d'apprentissage

Ce que j'apprends en travaillant sur le jeu : techniques de studio, erreurs et corrections. Une entrée par leçon.

## 2 déc. 2026 — un contrôle qui excuse trop ne contrôle rien

- **Ce qui s'est passé :** le balayage disait « 0 traversée », mais Jacob voyait des enfléchures passer à travers la
  voile du tapecul.
- **La cause :**
  - le contrôle excusait les triangles d'une corde à moins de 60 cm de ses points d'attache ;
  - les enfléchures s'attachent aux haubans tous les 42 cm ;
  - les haubans entiers échappaient donc au contrôle.
- **La leçon :**
  - une exception doit viser la pièce exacte (le bout d'une écoute, à son point d'écoute), pas une zone autour d'une
    pièce ;
  - garder deux contrôles indépendants : le balayage et un audit strict sans exception (`audit_cordes.py`) ;
  - et regarder soi-même les images, en gros plan.

## 2 déc. 2026 — une voile opaque paraît sale à contre-jour

- **Ce qui s'est passé :** une voile vue du côté de l'ombre devenait gris foncé et plate.
- **La correction :** une vraie toile laisse passer la lumière. J'ai ajouté une composante translucide (Translucent
  BSDF, ajoutée au BSDF principal et non mélangée avec lui). Les deux faces restent claires, avec leurs laizes.
- **La leçon :** sur une matière fine (toile, feuille, papier), il faut de la translucidité. Sinon, l'éclairage dépend
  trop de l'angle.

## 2 déc. 2026 — cuisson : isoler la carte fautive

- **Ce qui s'est passé :** après la cuisson, la coque avait de grandes taches claires et sombres.
- **Comment je l'ai trouvé :** j'ai rendu la pièce deux fois, avec l'occlusion seule puis avec les normales seules.
  Les taches venaient des normales.
- **Première piste, fausse :** les « coups » sculptés utilisaient un bruit cellulaire, qui fait des plateaux à bords
  francs. Je l'ai remplacé par un bruit de Perlin lissé (smoothstep). C'est mieux, mais les taches n'ont pas bougé.
- **La vraie cause :** la basse résolution n'était pas triangulée. La coque courbe a des quadrilatères non plans.
  Blender (pour cuire) et EEVEE (pour afficher) les coupaient en triangles dans des sens différents. La carte de
  normales corrigeait une forme qui n'était pas celle affichée, d'où les taches.
- **La règle de studio :** trianguler la basse résolution avant de cuire, et exporter ces mêmes triangles. **Correction :**
  les taches n'ont pas disparu ; la cause n'est pas trouvée, et la carte est désactivée sur la coque et les ponts.
- **Autres leçons :**
  - la cage de cuisson doit rester plus fine que la pièce. Sur le canot, une cage de 2,5 cm pour des planches de 2 cm
    cuisait du noir ;
  - l'occlusion doit avoir une portée courte (35 cm). Avec la portée par défaut, la coque s'assombrissait par grandes
    zones.

## 2 déc. 2026 — voiles d'avant : penser au trajet de chaque corde

- **Ce qui s'est passé :** le contrôle strict a trouvé trois fautes de suite. Les écoutes du foc traversaient le
  beaupré, puis la trinquette. L'écoute au vent ne peut pas aller tout droit d'un bord à l'autre.
- **La correction :** comme à bord, l'écoute au vent est larguée et lovée en glène sur le pont. Les écoutes du foc
  passent par des poulies plus en arrière, dehors de la trinquette.
- **La leçon :** pour chaque corde, se demander par où elle passe vraiment dans chaque position, pas seulement entre
  ses deux bouts.

## 2 déc. 2026 — cordes de Rare dans Godot

- **Ce qui marche :**
  - le .glb n'exporte que les points d'attache (vides `corde_*`) et la liste des cordes, dans les extras ;
  - le jeu redessine à chaque image une chaînette entre ces points (`projet/navire/cordages.gd`) ;
  - les cordes suivent les vergues et le roulis sans aucune animation précalculée.

## 2 déc. 2026 — peinture de studio : tuiles, deux couches d'UV, couleurs de sommets

- **Ce qui n'allait pas :** une texture cuite par pièce donne 40 px/m sur une coque de 26 m. Tout était flou et boueux.
- **Ce qui marche :**
  - les grandes surfaces prennent des tuiles peintes qui se répètent (1 m = 512 px), sur des UV en mètres projetés
    face par face : le fil du bois suit la longueur du navire ;
  - la variation vient d'ailleurs : une teinte par planche (couleurs de sommets) et une 2e couche d'UV pour la lumière
    peinte (occlusion, arêtes, dessus), à basse résolution, car elle varie lentement ;
  - les zones de couleur se choisissent par planche entière (hauteur moyenne de l'îlot) et non par face : les bords
    restent nets.
- **Pour évaluer :** juger sous une lumière neutre. Le coucher de soleil rose du style cachait les couleurs.
- **Goéland :** un motif en cosinus répété fait une balle de golf. Le bois taillé, c'est une dent de scie par rangée de
  plumes, avec des bords nets, un corps lisse et quelques entailles de ciseau. Aucun bruit.
- **Valeurs d'un intérieur :** mur haut clair, charpente et sol foncés, meubles moyens plus roux, vitres claires. La silhouette du
  personnage ressort aussitôt. Une vitre sombre lit « nuit ».
- **LOD d'un bâtiment :** retirer d'abord ce qui ne se voit pas du dehors. Le phare tombe de 26 469 à 11 488 triangles, sans écart.
- **Ruine :** un sommet calculé au hasard pierre par pierre laisse des pierres en l'air. Règle : 60 % de la pierre doit porter sur le
  rang du dessous.
- **Escalier :** 2,0 m sous plafond ne suffisent pas au vrai personnage, qui monte de 25 à 50 cm pour enjamber. Viser 2,3 m.
- **Faces à l'envers :** `recalc_face_normals` retourne des faces quand des volumes soudés partagent une face. Invisible dans Blender
  (deux côtés dessinés), troué dans Godot. Volumes fermés séparés, et contrôle par rayons qui traversent les dos de face.
- **Terrain :** zones calculées au pixel (chemins en segments, strates, sable), jamais par sommet de grille.
- **Cordage :** sculpter les torons dans le maillage donne une corde hérissée de près et lourde. Peau ronde, torons peints dans une tuile
  déroulée le long (UV en mètres), nœuds en volume aux attaches.
- **Faces noires après cuisson :** ce n'était ni les normales ni un chevauchement, mais des îlots d'UV sous 6 texels, que la cuisson ne
  touche pas. Retirer ce qui ne se voit jamais, grossir les petits îlots, puis ranger ; et un atlas à cases de tailles différentes au
  lieu de tout réduire à 1024.

- **2 déc. 2026, pourquoi ça faisait maquette** : boîtes à arêtes vives, tout parallèle, une lumière cuite grise. Ce qui change tout, pour le même nombre de triangles : chanfrein sur chaque bloc + normales pondérées par l'aire, peinture cuite en couleur (dégradé, creux violets, arêtes crème), et un décor pour juger.

- **2 déc. 2026** : une nappe ouverte se fait retourner par le recalcul des normales (murs gris au lieu de crème) : toujours la fermer par un dos. L'écart de 83 cm de la version lointaine était un sommet isolé, sans face : le mesurer seulement sur les sommets qui portent une face.
