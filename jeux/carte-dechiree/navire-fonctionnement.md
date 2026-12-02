# La carte déchirée — comment le navire fonctionne (recherche, 2 déc. 2026)

Le *Penn-Ar-Bed* devient un **asset de jeu fonctionnel**, plus une sculpture figée. Ce document réunit ce qu'on a
appris :
- sur la façon dont un studio construit des navires jouables ;
- sur le fonctionnement d'un vrai gréement de lougre.

Le cahier des charges qui en découle est dans `navire-fiche.md` (§ 7). On reprend **des principes, jamais un
design**.

## 1. Ce que dit Rare (Sea of Thieves) — sources lues

**« The Technical Art of Sea of Thieves », SIGGRAPH 2018 (N. Ang, A. Catling, F. Cifariello Ciardi, V. Kozin, Rare).**
Le PDF est lu en entier. Ce qui touche le navire :
- **Des cordages analytiques, pas simulés.** Les navires portent beaucoup de cordages animés. Ils réagissent au
  mouvement du navire et aux joueurs qui manœuvrent les voiles, et ils tiennent le gros plan à la 1re personne.
  Faute de pouvoir simuler tant de segments, l'artiste définit un système de cordage par :
  - un point de départ et un point d'arrivée ;
  - des points d'attache avec poulies entre les deux ;
  - une tolérance de mou.
  Le moteur calcule la longueur voulue de chaque tronçon, résout l'équation de la **chaînette** sur le processeur et
  passe les paramètres au vertex shader, qui courbe un tube générique. Les décalages sont suivis d'un tronçon à
  l'autre pour donner l'illusion d'un seul cordage.
  - **Principe retenu :** dans l'asset, les cordages courants (écoutes, drisses, drosses, chaîne d'ancre, palans du
    canot) ne sont **pas** des maillages figés. Ce sont des **points d'attache nommés** (sockets) posés sur les
    pièces mobiles. Le jeu trace une chaînette entre eux, donc un cordage ne peut ni flotter, ni casser, ni traverser
    une pièce quand elle bouge.
- **Animations précalculées dans des textures.** Les tentacules du kraken qui s'enroulent sur un navire sont simulés
  dans Houdini, puis cuits dans des textures d'animation de sommets, avec des petits automates d'états dans le
  shader. **Principe retenu :** ce qui est coûteux à simuler (voile qui faseye, mât qui tombe) se précalcule en
  formes (morph targets) ou en animation, et le jeu mélange des états.
- **Eau et écume.** L'écume naît autour des objets qui coupent la surface (comparaison de profondeur), avec une
  simulation d'eau de surface pour l'eau sur le pont. C'est utile plus tard pour l'eau qui entre par un trou de
  coque.

**« GDC18: Visual Adventures on Sea of Thieves » (80.lv).** La page n'est qu'une annonce de la conférence de Ryan
Stevenson sur la direction visuelle (« quelques règles simples » pour tout le visuel). Elle ne contient rien sur la
construction des navires.

**« All Hands On Deck » (GDC).** La conférence n'est pas accessible sans compte GDC Vault : **non lue**. Je ne lui
attribue rien.

**Ce que montre le wiki officiel du jeu** (comportements observables, pas la technique) :
- le mât du plus petit navire peut être abattu (deux boulets ramés ou trois boulets), il est endommagé par étapes et
  se répare morceau par morceau ;
- les trous sous la flottaison prennent l'eau et se bouchent avec des planches ;
- les voiles se hissent, s'affalent et s'orientent ;
- chaque poste (barre, cabestan, voile) est une interaction séparée.

On en tire le principe central : **un navire de jeu est un assemblage de pièces séparées, chacune avec son pivot,
ses limites et ses états**, plus des cordages tracés à la volée entre des points d'attache.

## 2. Comment marche un vrai lougre (gréement au tiers)

- **La voile au tiers** est une voile à quatre côtés, enverguée sur une **vergue** inclinée.
  - **Suspension :** la vergue est suspendue au mât par sa **drisse**, frappée au tiers de sa longueur (d'où le nom).
    Un **racage** (anneau ou collier lâche) la tient contre le mât en la laissant glisser et pivoter.
  - **Hisser et affaler :** on **hisse** en halant la drisse, puis on **affale** en la choquant. La vergue descend
    le long du mât et la toile se plisse en accordéon au-dessus de la bordure.
  - **Orienter :** l'**écoute**, au coin arrière bas, borde ou choque la voile. La vergue **pivote autour du mât** ;
    le **point d'amure**, au coin avant bas, reste près du pied du mât.
  - **Le bon et le mauvais bord :** la vergue est toujours **d'un seul côté du mât**. Sur une amure, la voile porte
    sans toucher le mât. Sur l'autre amure, elle s'appuie contre lui (le « mauvais bord »). Pour une voile **à
    bourcet** (au tiers « trempée »), on fait **passer la vergue de l'autre côté du mât** à chaque virement :
    on affale à moitié, on passe l'avant de la vergue derrière le mât, puis on rehisse.
- **Les haubans d'un lougre** sont peu nombreux et souvent **volants** : sur chaque bord, ils se raidissent ou se
  larguent. On raidit ceux **du vent** pour tenir le mât, et on largue ceux **sous le vent**, du côté de la voile,
  pour qu'ils ne gênent ni la vergue ni la toile. Ils sont capelés en tête de mât et ridés sur des **caps de
  mouton**. Ceux-ci sont posés sur des **porte-haubans** (planches épaisses boulonnées à l'extérieur, au niveau du
  pont), et des **cadènes** en fer les relient au bordé. Les **enfléchures** (cordages horizontaux noués sur les
  haubans) servent d'échelle.
- **La barre à roue :** la roue enroule ses **drosses** sur un tambour. Ces cordages passent dans des poulies et
  vont aux deux bouts d'un **secteur** ou d'une barre fixée en tête du **safran**. Un tour de roue fait tourner le
  safran de quelques degrés, au plus ±35°.
- **Le cabestan :** on le vire avec des **barres** amovibles ; un **linguet** l'empêche de revenir. Il hale le
  **câble** (ou la chaîne) de l'ancre, qui sort par l'**écubier**. Une fois remontée, l'ancre est **capponée**
  (suspendue) sous le **bossoir d'ancre**, une poutre qui dépasse de l'avant.
- **Prendre un ris :** on affale un peu, puis on serre la bande basse de la voile sur la **bande de ris** avec les
  **garcettes** (petits bouts qui pendent de chaque côté de la toile, libres par nature). La voile devient plus
  petite par le bas.
- **Le canot :** il est suspendu à deux **bossoirs** et descendu par des **palans**.

Sources :
- vvanat.fr, « Le Dériveur à Voile au Tiers » (gréement au tiers : mât, drisse, écoute, vergue) :
  https://vvanat.fr/blog/deriveur-voile-au-tiers/
- Office québécois de la langue française, fiche « chasse-marée » :
  https://vitrinelinguistique.oqlf.gouv.qc.ca/fiche-gdt/fiche/17576051/chasse-maree
- Projet Gutenberg, « Nouveau manuel complet de marine, première partie : gréement » (haubans, caps de mouton,
  porte-haubans, cadènes, drosses, cabestan) : https://www.gutenberg.org/ebooks/41038
- Rare, SIGGRAPH 2018 :
  https://history.siggraph.org/wp-content/uploads/2022/09/2018-Talks-Ang_The-Technical-Art-of-Sea-of-Thieves.pdf
- Wiki officiel de Sea of Thieves, le sloop : https://seaofthieves.wiki.gg/wiki/Sloops

## 3. Les choix pour le *Penn-Ar-Bed*

1. **Voiles au tiers avec haubans volants.** Au repos, les voiles sont **bordées à bâbord**, sous le vent du mât, et
   leur vergue pivote autour du mât sans jamais le toucher (elle est décalée de 0,6 m par son racage). Les haubans
   **raidis** sont ceux de **tribord**, au vent ; ceux de bâbord sont **largués et lovés** sur leur porte-hauban.
   **Changer de bord** retourne la voile de l'autre côté du mât et échange les haubans raidis et largués : c'est
   l'état « bord » de chaque voile.
2. **Les butées d'orientation** de chaque vergue sont **mesurées par balayage** : la vergue tourne de degré en degré
   et la vérification s'arrête au premier contact, avec une marge. Elles ne sont pas devinées.
3. **Tout ce qui bouge est une pièce séparée**, avec son origine au pivot et son axe (voir la fiche, § 7). Les voiles
   ont des **formes** (morph targets) pour l'affalage, les ris, le vent fort et le faseyement.
4. **Cordages :**
   - les **cordages dormants** (haubans, ridoirs, enfléchures, sous-barbe) sont des maillages ;
   - les **cordages courants** sont des points d'attache tracés en chaînette par le jeu, selon le principe de Rare.
5. **Dégâts :**
   - **mâts préfracturés** : un tronçon qui reste, une partie haute qui tombe, des éclats ; un mât de rechange est à
     bord ;
   - **panneaux de bordé** remplaçables en trois états : intact, troué, réparé.
6. **Une vérification automatique** (BVH) prouve, état par état, qu'aucune pièce n'en traverse une autre et qu'aucun
   cordage n'a de bout libre.
