# Passe « lumière de nuit » — L'île du phare (1er décembre 2026)

12 vues de référence à hauteur de joueur (outils/capture_lumiere.gd), planche avant/après :
captures/lumiere-nuit/12-vues-avant-apres.jpg. Mesure « noir » = part des pixels sous 12/255.

| Vue | Ce qui manque côté lumière (avant) | Après |
|---|---|---|
| 01 plage | gardien et crabes fondus dans le sable bleu ; seule la flaque de sa lanterne | inchangé à l'œil (liseré essayé, retiré) |
| 02 quai | lanterne du bout sans flaque lisible ; reflets des lanternes faibles | petite flaque nette au bout du quai, faible de loin |
| 03 sentier | phare sans lumière, sentier plat et sombre, rien ne guide l'œil | légèrement plus lisible (ombres moins noires) |
| 04 ruines | lanterne des ruines sans flaque (lumière non trouvée par le kit : elle est emballée) | inchangé |
| 05 cabane dehors | belle flaque de la caisse, mais bord flou ; gardien à contre-jour | flaque un peu plus nette |
| 06 cabane dedans | correct (lumière chaude), coins sombres | inchangé |
| 07 bas du phare | correct ; porte bien éclairée | inchangé |
| 08 balcon | rambarde presque noire (20 % de noir) ; île en contrebas sans repères | 20 % → 20 % : pas réglé |
| 09-11 vues larges | peu de profondeur : la mer proche et lointaine ont la même valeur | brume un peu plus dense au loin (léger) |
| 12 tapis, lune seule | pièce très sombre (29 % de noir), tapis à peine lisible | 26 % : ombres toujours trop noires |

## Ce qui est fait (kit NavigxLumiere)
- NavigxLumiere.flaque / flaques_aux_lanternes : une 2e lumière courte posée bas sous chaque lanterne (bord net), la
  lumière douce de la lanterne fait la transition vers le bleu. (Un décalque a été essayé : en carré ou invisible.)
- NavigxLumiere.reglages_nuit, appelé par NavigxStyle pour « nuit » : brume de distance plus dense (30 → 800 m au lieu
  de 50 → 1500), brume basse au ras de l'eau (0,35 m), ombre ambiante bleu-violet un peu plus claire. (Une brume basse
  à 2,2 m délavait toute la plage et le gardien en rose : retirée.)
- NavigxLumiere.contour + navigx_contour.gdshader (liseré de lune, 2e passe) : écrit, mais sur le gardien il faisait
  des taches rose-blanc (col rouge + bleu ajouté) et une tache blanche sur un crabe : pas utilisé sur l'île.
  NavigxStyle garde désormais une 2e passe de matériau quand il convertit au shader peint.

## Pas fait / à reprendre
- Liseré de lune lisible (il faudrait une vraie lumière de contour : une DirectionalLight bleue de dos qui n'éclaire
  que les personnages, couche à part, au lieu d'une 2e passe).
- Reflets : la mer reflète déjà la lune et les lanternes proches (rien ajouté).
- Faisceau du phare sur les nuages et la mer : non fait (le phare n'est allumé qu'à la fin).
- « Rien de complètement noir » : la rambarde du balcon et la pièce sous la lune restent à 20-26 % de noir.

## 2e passe (même jour)
- **Correction** : la 1re passe avait écrasé par erreur navigx_contour.gdshader (le contour d'encre des modèles) avec
  l'essai de liseré : restauré à l'identique ; l'essai de 2e passe additive est retiré du kit.
- **Noirs** : la courbe en S de l'étalonnage écrasait les ombres en noir pur. Point noir relevé bleu-violet
  (style.json → etalonnage.point_noir, défaut #080813). Pixels presque noirs : balcon 20 % → 4 %, pièce sous la lune
  26 % → 4 %, ailleurs ≤ 0,2 % ; le contraste (écart-type) ne bouge presque pas, l'image est ~6/255 plus claire.
- **Faisceau du phare** (NavigxLumiere.faisceau, chaque image quand il tourne) : une bande de reflet sur la mer qui suit
  l'angle (accroche les vaguelettes) et le dessous des nuages bas éclairé quand il passe. Shader seulement.
- **Contour des personnages** (NavigxLumiere.contour_personnages) : lumière directionnelle bleu lune à contre-jour qui
  suit la caméra, couche « personnages » seulement, sans ombres ni brume. Pièges trouvés : NavigxStyle la prenait pour
  la lune (méta navigx_pas_soleil), et elle éclairait la brume volumétrique (tout délavé). Contraste bord/fond mesuré
  (outils/contraste_contour.py) : plage 32,7 → 34,1, quai 7,8 → 9,5, ruines 6,5 → 8,9. Visuellement, pas de vrai liseré :
  le foulard rouge vire au lilas. Le terme RIM des shaders peints (instance lisere_lune) donnait plus (41 / 19 / 16)
  mais blanchissait le chapeau et rosissait les pinces. **Désactivé sur l'île** (option -- --avec=contour).
  Prochaine piste : un vrai liseré en post-traitement (profondeur / normales autour de la silhouette du personnage).

## 3e passe (même jour)
- **Garde du kit** : tests/kit.test.ts compare chaque fichier de mains/godot/modele/navigx à son empreinte
  (EMPREINTES.json) ; tout fichier modifié, ajouté ou supprimé sans `npm run kit:empreintes` fait échouer `npm test`.
  Consigne ajoutée : « nouveau fichier = nouveau nom, vérifier qu'il n'existe pas ». (Le test a attrapé les changements
  de ce lot avant que je mette les empreintes à jour.)
- **Faisceau sur la mer** : plus d'aplat ; des paillettes fines blanc-jaune pâle sur les sommets des vaguelettes, dans une
  largeur de 0,6-2 m autour du rayon (en mètres, plus en angle), qui s'éteignent entre 50 et 150 m.
- **Bord peu profond** : la nuit, turquoise et écume de l'eau peu profonde réduits (clair_rivage 0,35), fond vu à travers
  l'eau plus sombre et plus bleu-vert, bande plus étroite (2,2 m) et moins transparente. L'écume du bord reste la ligne
  claire ; la poche peu profonde au centre de la plage du sud reste un peu plus claire que le large.
- **Liseré des personnages en post-traitement** (NavigxLumiere.lisere_personnages + navigx_lisere.gdshader) : un
  SubViewport rend seulement la couche « personnages » (sans éclairage, mi-résolution, une image sur trois) ; un
  shader d'écran trace un trait fin bleu pâle juste à l'extérieur de la silhouette, du côté de la lune. Les faces ne
  sont pas touchées. Un personnage caché en partie n'a pas de liseré (3 rayons caméra → tête, buste, pieds), sinon le
  trait passait sur les piliers. Contraste bord/fond (gardien seul) : plage 32,7 → 40,4, quai 7,8 → 13,9, ruines 6,5 → 8,4
  (gardien en partie caché : pas de liseré, voulu). Coût : environ 5 i/s en qualité Bas.
