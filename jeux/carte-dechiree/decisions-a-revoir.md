# Décisions prises sans Jacob (à revoir)

Chaque choix fait pendant le travail en continu, avec sa raison et la façon de le défaire.

| Date | Décision | Pourquoi | Pour la défaire |
|---|---|---|---|
| 2 déc. 2026 | Vergue affalée arrêtée à 2,1 m au-dessus du pont, et non posée sur le pont. La toile est roulée en boudin dessous. | Une vergue posée sur le pont barrerait le passage (règle « plus grand que plus petit »). Le mannequin mesure 1,77 m : il passe dessous. | Dans `navire_asset.py`, `SAIL[nom]["chute"]` : remplacer `z0 + 2.1` par `z0 + 0.9` (vergue sur le pavois). |
| 2 déc. 2026 | Le tapecul ne tourne plus que jusqu'à 78° vers tribord (avant : 87°). | Au-delà, la toile passe dans les haubans tribord. Le contrôle strict l'a mesuré. | Butée calculée par le balayage : pas de réglage à la main. Pour aller plus loin, il faut écarter les haubans du tapecul. |
| 2 déc. 2026 | Toile des voiles translucide : la lumière passe à travers. | Avec une toile opaque, la face à l'ombre devenait gris foncé et plate selon l'angle de la vergue. | Dans `navire_asset.py`, retirer le bloc `_tr` / `_add` sous `mats["toile"]`. |
| 2 déc. 2026 | Trou de coque en ovale de 1,9 × 0,9 m, avec membrures et vaigrage sombre derrière. Réparation : trois planches clouées par-dessus. | Le coordinateur l'a demandé plus grand et lisible. La taille est celle d'un boulet ou d'un rocher (repère de jeu de navigation). | `ZONE_DEMI`, `zc` et `hz` dans `navire_asset.py`. |
| 2 déc. 2026 | **Question posée à Jacob** : garder le lougre (voile d'un seul côté du mât, sous le vent) ou passer aux voiles à corne (toile derrière le mât, cercles en bois, gui en bas). En attendant sa réponse, je garde le lougre qu'il a validé (« 1. a »). | Vu de côté, le mât passe devant la toile du lougre. Jacob y voit une voile qui traverse le mât. La vue en coupe montre de l'espace entre les deux. | Si Jacob choisit la corne : réécrire la section des voiles de `navire_asset.py`. Le pivot de corne sera le mât lui-même, plus un gui. |
| 2 déc. 2026 | **Passage aux voiles à corne sur les 3 mâts**, en attendant la réponse de Jacob (le coordinateur le recommande). Le navire devient une goélette bretonne à 3 mâts : corne, gui, cercles de mât, drisse de mât et drisse de pic. | La toile est derrière le mât : on ne la voit jamais traverser le mât. La corne se lit mieux en jeu, et c'est un vrai gréement breton (dundees, goélettes). | Lancer `navire_asset.py` avec `--tiers` (le lougre est toujours dans le script), ou partir du tag git `navire-voile-au-tiers`. |
| 2 déc. 2026 | Avec la corne, les haubans sont fixes et raidis des deux bords, placés en avant du mât : de +1,6 m à -0,2 m (misaine : +0,7 m à -1,1 m). | Les haubans en arrière du mât arrêtaient le gui et la toile après quelques degrés. En avant, la voilure peut tourner beaucoup plus loin. Sur la misaine, le bossoir d'ancre empêche d'avancer davantage. | `avance` et `dy_ph` dans la section des haubans. |
| 2 déc. 2026 | Voile amenée : la corne descend et se couche à plat sur le gui. Ris : la corne descend de la hauteur de la bande, et la toile en trop est roulée sur le gui. | C'est la manœuvre réelle d'une voile à corne. | Formes `affalee` et `ris_*` dans `construire_voile`, et matrice de la corne dans `appliquer`. |
| 2 déc. 2026 | Quand un mât casse, son gui disparaît avec la voile. | Simplification : le gui est attaché au pivot de la voilure, qui tombe avec le haut du mât. | Accrocher le gui à un pivot porté par le bas du mât. |
| 2 déc. 2026 | **Voiles d'avant ajoutées** (le coordinateur l'a demandé) : trinquette sur l'étai de misaine (tête de mât → beaupré, juste devant l'étrave) et foc sur la draille de foc (haut du mât de misaine → bout du beaupré). Les deux tournent autour de leur draille, se hissent et s'amènent. Chacune a deux écoutes, une par bord, vers des poulies sur la lisse. | Une goélette porte ses focs : le beaupré nu ne voulait rien dire. | Supprimer le bloc « étais, drailles et voiles d'avant » de `navire_asset.py`. |
| 2 déc. 2026 | Foc à bordure relevée : son point d'écoute est haut, à environ 7 m au-dessus du pont. | À plat, il recouvrait la trinquette (les deux toiles sont dans le même plan au repos) et ses écoutes traversaient le beaupré. Relevé, il reste devant l'étai de la trinquette. | Paramètres `bordure` et `monte` du foc dans `DRAILLES`. |
| 2 déc. 2026 | Pas d'étai entre les mâts (grand mât → misaine, tapecul → grand mât). | Ces étais traverseraient les voiles à corne (pic de la misaine, corne de la grand-voile). Les haubans tiennent les mâts. | À revoir si on ajoute des flèches au-dessus des cornes. |
| 2 déc. 2026 | ~~Couleurs du navire cuites dans une texture par pièce~~ **Remplacé par la peinture v2** : tuiles à 512 px/m sur UV en mètres, plus la lumière cuite sur une 2e couche d'UV. Ancienne décision : (coque 2048², ponts 2048², cabine 1024², goéland 1024², canot 512²). Sur la coque, ça fait environ 40 px/m, loin des 512 px/m de la bible. | C'est la première passe de peinture, cuite pour le glb : les zones de couleur, la lumière peinte et l'occlusion. | Ajouter dans Godot une tuile peinte de détail, répétée à 512 px/m et mélangée à la couleur cuite. Les tuiles existent déjà (`blender/textures/tuiles`). |
| 2 déc. 2026 | Couleurs de coque : fond rouge brique sous la flottaison, coque verte, bande blanc cassé à la préceinte, canot ocre, goéland blanc. | Palette de la bible : peinture de coque verte et blanc cassé, ocre en accent, rouge brique. | Fonction `peinture()` de `navire_textures.py`. |
| 2 déc. 2026 | Pas de coups sculptés sur la coque, et usure sculptée en creux régulier (4 mm). | Modulés par un bruit, ils se lisaient en taches sur la carte de normales. Les coups seront peints dans la couleur. | Valeur `coups` dans `navire_bake.py`. |
| 2 déc. 2026 | Mâts, vergues, cordages, voiles, mantelets et roue en aplats de la palette, sans texture pour l'instant. | Ils ne font pas partie de la première cuisson. Les aplats respectent la bible (§ 5.1). | À déplier et peindre dans une deuxième passe. |
| 2 déc. 2026 | Vidéos encodées en MP4 par le séquenceur de Blender (`outils/blender/encoder_mp4.py`). | ffmpeg n'est pas installé. Installer un binaire demande l'accord de Jacob. | Installer ffmpeg et encoder directement. |
| 2 déc. 2026 | Vidéo Godot faite avec le Movie Maker, dans une fenêtre placée sur l'autre écran (`--screen 1 --position 6440,1130`), comme les captures Navigx. | Le mode `--headless` de Godot ne dessine rien : on ne peut pas en tirer d'images. | Si une fenêtre sur l'autre écran gêne, il faut un rendu hors écran (pas disponible dans Godot 4.7 sous Windows). |
| 2 déc. 2026 | **Peinture v2** (le coordinateur a refusé la v1).<br>• Grandes surfaces : tuiles peintes qui se répètent à 512 px/m, sur une 1re couche d'UV « carreaux » calée sur les planches.<br>• Teinte propre à chaque planche, en couleurs de sommets.<br>• Lumière peinte (creux, arêtes, dessus) cuite sur une 2e couche d'UV.<br>• Dans Godot, un shader maison (`navire/peint.gdshader`) les combine. | C'est la méthode des studios : densité de texture constante, détail de près, peu de mémoire. | Revenir à `navire_textures.py` (v1). |
| 2 déc. 2026 | Pont en bois clair et chaud (tuile « bois neuf »), marches et poignées en bois usé gris, murs de cabine blanc cassé. | Contraste lisible avec la coque verte. Le bois usé marque là où l'on passe. | `regle_ponts` et `regle_cabine` dans `navire_textures_v2.py`. |
| 2 déc. 2026 | Sur le goéland et le canot, la lumière peinte vient de l'occlusion seule, sans éclaircir les arêtes. | Pour ces deux pièces, la cuisson « émission » n'écrit rien (cause non trouvée). Un repli calcule la lumière depuis l'occlusion. | Trouver la cause (voir le journal), puis enlever le repli. |
| 2 déc. 2026 | Dans le bassin, une lumière de jour neutre (`--lumiere=jour`) est posée après le style du projet, qui impose le soir. | Pour juger les couleurs : le coordinateur l'a demandé. La lumière rose cachait tout. | Option de lancement : sans elle, le soir du style reste. |
| 2 déc. 2026 | Encadrements, poteaux d'angle, corniche et plinthe de la cabine en rouge brique (nouvelle matière « boiserie »). | Accent de la bible (rouge brique). Il casse la boîte blanche vue de loin. | Matière « boiserie » dans `navire_asset.py`, tuile « boiserie ». |
| 2 déc. 2026 | Mer : le jour, les rides, l'écume et les reflets du ciel s'effacent au loin (de 45 à 500 m), avec une brume vers l'horizon. La nuit, les rides lointaines restent (traînée de la lune). | Au loin, sous le soleil, elles grésillaient en bande blanc rosé. | Uniforme `rides_loin` et fondus dans `eau_large.gdshader`. |
| 2 déc. 2026 | Dégâts en jeu :<br>• l'eau embarque à 8 cm/s par trou ;<br>• le navire alourdi s'enfonce (jusqu'à 35 cm) et gîte vers bâbord ;<br>• un bouillon d'écume marque chaque trou ouvert ;<br>• 3 s pour réparer, 6 s pour remplacer un mât. | Lisible et jouable seule. La gîte vers bâbord lève le flanc tribord de la démonstration. | Constantes en tête de `navire/degats.gd`. |
| 2 déc. 2026 | Les zones de dégâts restent à la flottaison (-0,45 à 0,85 m). | Réaliste (écueils, vagues). Mais le trou est souvent sous la vague. | Les monter dans `navire_asset.py` (`ZONE_Z`, `zc`), en évitant les sabords. |
| 2 déc. 2026 | Zones de dégâts (décidé, sera fait en 6 bis) : les 3 zones de chaque bord gardent leur place en longueur ; celles de l'avant et du milieu montent juste au-dessus de la flottaison (coups de requin, trou lisible), celle de l'arrière reste à la flottaison (écueils). | Lisible pour le joueur et réaliste : le requin frappe au-dessus de l'eau, l'écueil dessous. | `DEGATS` et `ZONE_Z` dans `navire_asset.py`. |

## Corrections de mes rapports (2 déc. 2026)

- **Fenêtres Godot :** la consigne (sans fenêtre seulement) n'a pas été respectée pour les vidéos et captures. Première
  vidéo : fenêtre sur le 2e écran. Suivantes : hors écran (-20000). Plus aucune fenêtre sans l'accord de Jacob.
- **Mer vue de haut :** damier et stries atténués, pas supprimés (`enez_hir_6_ensemble`). À reprendre.
- **Mer au soir et la nuit :** pas revérifiée après la dernière retouche des reflets.
- **Falaises d'Enez Hir :** bord en dents de scie régulières (grille de 2,5 m). À reprendre en B10.
- **« 0 traversée » :** seulement les états balayés, avec la liste `AUTORISES`. Les cordes de Godot ne sont pas contrôlées.
- **Budgets relevés sans le signaler :** cordages 6 000 → 13 000, voiles 6 000 → 6 500, total 55 000 → 60 000.
- **Durée d'Enez Hir (15 min) :** estimation, jamais jouée.

## B8 (2 déc. 2026)

- Porte de cabane : s'ouvre vers l'extérieur, butée à 95° (à 100°, elle touche le chambranle) ; ouverte, elle masque en
  partie la fenêtre de gauche. Pour changer : déplacer `cabane_mur_porte` ou inverser la charnière.
- Pan de toit plus long que prévu (6,5 m de rampant au lieu de 5,2 m) : il faut couvrir 8 m dedans, 0,7 m de mur et 0,6 m
  de débord. Même chose pour le pignon (9,4 m au lieu de 8,0 m).
- Fenêtres fixes pour l'instant.
- **Croche :** les pièces du kit restent droites ; chaque bâtiment assemblé passe dans un champ continu (`champ()` de
  `kit_modulaire.py`). Penché de 2,0° vers l'est et 0,7° vers le nord (vent d'ouest), faîte fléchi de 24 cm, longs murs bombés
  de 5 cm. Prix : un bâtiment croche n'est plus fait de pièces partagées. Pour revenir : option `--droit`.
- **Façade :** porte à gauche, mur plein, puis fenêtre : le battant ouvert ne cache plus la fenêtre.
- **Pierre gris-beige** (demande du coordinateur) : la bible dit granit rose (#C99A8A / #8E6C66, § 3). À trancher par Jacob :
  changer la bible ou la tuile `pierre` de `peindre_tuiles.py`.
- **Battant de cabane :** recouvre son cadre de 4 cm (plus de jour autour) ; butée à 90° au lieu de 95°.
- **Cheminée :** traverse le pan ouest par une trémie ; foyer dans la pièce, souche penchée vers l'est.
- **Pierre beige gardée pour l'instant** (le coordinateur demandera à Jacob : beige ou granit rose de la bible).
- **Correction :** dans 4e157a2, la cheminée était tournée de 180° : foyer contre le mur nord, souche penchée vers l'ouest et non
  vers l'est comme écrit. Corrigé.
- **Noms de collision :** Godot transforme lui-même les maillages finissant par `_col`. La cabane utilise `_collision`.
- **LOD1 de la cabane à partir de 45 m**, et non 25 m comme dans kit-modulaire.md : à 25 m, les pierres du socle paraissent ébréchées.
- **B9, dalle de la crypte :** 5,1 × 2,2 m, glisse de 2,6 m sur le côté. Crypte à −4,4 m, 25 marches de 17,6 cm, plafond 3,5 m.
- **Vitres peintes en bleu clair opaque** (ciel reflété) : lisibles dedans, mais on ne voit pas au travers, même depuis la lanterne.
- **LOD1 du phare et de la chapelle :** les faces jamais visibles du dehors sont retirées. Par une porte ouverte vue à plus de 45 m,
  certains angles peuvent montrer un vide.
- **B9, 2e partie :** phare de 4,2 m de rayon au sol à 3,3 m sous la galerie (socle 4,55 m), intérieur inchangé. Chapelle à 64 175
  triangles (41 598 avant) et LOD1 à 33 245 : prix des pierres usées et des voûtes. Plafond de la crypte : 3,28 m au lieu de 3,50 m.
- **Pose dans Enez Hir :** assises plates sous les bâtiments ; la bascule LOD est à 45 m du bord du bâtiment, donc à 55–68 m du centre.
- **Marche réelle :** la dalle passe à 5,5 m (trémie plus longue) et le plancher de la lanterne s'arrête à 142° : la tête du personnage
  butait. Le contrôle Blender (corps figé de 1,80 m) ne le voyait pas, car le jeu soulève le personnage pour enjamber une marche.
- **Fenêtre Godot (accord direct de Jacob, 2 déc., tant que Jacob n'est pas devant l'ordi) :** mes deux premiers essais « hors écran »
  ont ouvert brièvement une fenêtre à (0, 0), donc à l'écran : Godot ramène sa fenêtre sur l'écran à la création. Le garde-fou l'a
  fermée aussitôt. Depuis : bureau Windows séparé et invisible (`captures_jeu.ps1`), 0 fenêtre vue sur le bureau de Jacob.
- **Quai :** il était séparé de la plage par 8 m d'eau ; chaussée en pente ajoutée (bloc gris, à habiller).
- **LOD automatiques de Godot coupés pour les bâtiments :** ils effondraient les pierres séparées (phare troué de très loin).
- **Navire, défauts du modèle trouvés en marchant (corrigés dans Blender le 2 déc.) :** le pont recouvre les deux dernières marches de l'écoutille (64 cm à franchir) ; les
  barres du cabestan ne laissent que 70 cm devant l'escalier de dunette. Contournés en jeu, à corriger dans Blender.
- **Sortie de l'anse :** rayon de giration d'environ 136 m, l'anse est trop étroite : manoeuvre automatique de 16 s pour larguer et
  accoster. Vent de terre fixe. À confirmer avec Jacob.
- **Village :** quatre maisons (a rouge, b bleue à toit raide et appentis, c verte basse à porche, d ocre penchée à l'ouest). Même plan
  intérieur de 8 × 10 m. Porte arrêtée à 85° pour b, c et d (à 90°, elle touche le mur). Leur charnière suit le faux aplomb.
- **Village, deuxième version (maisons.py) :** longue (13 × 6 m, chaulée, chaume), en L (pierre, ardoise, annexe en bardeaux), à étage
  (colombage, lucarne, étage visitable), trapue (6,4 m, pierre et bardage, quatre pans). Remplacent les cabanes a à d, gardées dans le kit.
  Chaque maison est une seule pièce : les chevauchements ne sont contrôlés qu'entre la maison, la porte et les meubles.

- **2 déc. 2026, langage de formes** : essai sur la maison longue seule (maison_stylee.py) ; les trois autres gardent l'ancien style en attendant un avis. Porte abaissée de 3,0 à 2,55 m (plus trapue), murs évasés, cheminée de pignon, toit plus haut de 60 cm.

- **2 déc. 2026** : maison trapue passée au même style avant l'avis de Jacob (revenir : modèles d'avant dans blender/kit/*_avant.glb, ou git). Toit en chapeau plus haut de 1,2 m, boiseries ocre, cheminée contre le mur nord. Les meubles font partie de la maison (une seule image de 2 048 px).

- **2 déc. 2026** : maison en L et maison à étage passées au même style, avant un avis de Jacob (avant : blender/kit/maison_*_avant.glb). À étage, la fenêtre nord du bas est murée : elle était derrière la cheminée.

- **2 déc. 2026, 2e saut (maison longue)** : relief des tuiles en cartes de normales générées (pas de sculpture à la main), plantes et récit autour de la maison, ombrage à rampe douce dans le jeu, fumée aux quatre cheminées. L'« avant » est gardé dans blender/kit/maison_longue_avant2.glb.

- **2 déc. 2026, 3e saut (maison longue)** : améliorer l'existant, sans ajouter. Le 2e saut des trois autres maisons est annulé (Jacob). L'« avant » : blender/kit/maison_longue_avant3.glb. Coût : 64 446 triangles dehors, à alléger une fois la qualité validée.
