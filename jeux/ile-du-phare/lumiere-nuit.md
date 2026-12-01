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
