# L'île du phare — bande-annonce (découpage)

Durée visée : **60 s**, 16:9, 1920×1080, 30 i/s, qualité **Ultra**. Tout est tourné dans le jeu (aucun plan truqué),
par `outils/tournage.gd` (caméra cinéma sur des rails, images enregistrées, montage par ffmpeg).
Musique : à choisir par Jacob (libre de droits) ; le montage est calé sur un tempo de 90 BPM (1 temps = 0,67 s).
Pas de voix. Textes à l'écran sobres, police du jeu (titres crème, contour brun).

| # | Durée | Plan | Ce qu'on voit | Texte |
|---|---|---|---|---|
| 1 | 0-6 s | Ouverture, très large, lent travelling avant au-dessus de la mer | L'île la nuit sous la lune, le phare ÉTEINT, la mer jusqu'à l'horizon, la voie lactée | — |
| 2 | 6-9 s | Rapproché, plan fixe | La lanterne du phare éteinte, le verre poussiéreux, la porte entrouverte | « Le phare s'est éteint. » |
| 3 | 9-14 s | 3e personne, derrière le gardien | Le gardien sort de la cabane, lanterne à la main, et part sur le sentier (marche) | — |
| 4 | 14-18 s | Large, latéral | Il court sur la plage, l'épave et le quai au loin, l'écume qui va et vient | « Trois éclats de lentille, cachés sur l'île. » |
| 5 | 18-24 s | Montage rapide, 1 plan par temps | La grotte et sa lanterne · les ruines sur la butte · la barque au quai · un coffre qui luit | — |
| 6 | 24-30 s | Combat | Un crabe géant se dresse, pince levée ; coup de sabre, éclats ; le crabe est retourné sur le dos | « Gardés par les crabes géants. » |
| 7 | 30-36 s | Ouverture d'un coffre | Le couvercle s'ouvre, lueur bleue, l'éclat brille dans la main | — |
| 8 | 36-44 s | Intérieurs | La cabane chaude (poêle, cartes) · la montée de l'escalier du phare, vue d'en bas vers le haut | — |
| 9 | 44-50 s | Sommet | La salle du gardien, la porte du balcon ; il pose l'éclat : la lampe s'allume | — |
| 10 | 50-56 s | Très large (même axe que le plan 1) | Le faisceau balaie la mer et l'île, la brume s'éclaire | « Rallume le phare. » |
| 11 | 56-60 s | Titre | Fondu au noir, titre du jeu, puis « Bientôt » | « L'île du phare » |

## Règles de tournage
- Caméra lente et posée (pas de secousse), toujours au-dessus des têtes dans les intérieurs (règle immersion).
- Chaque plan commence et finit en mouvement (raccords faciles).
- Tests verts avant tournage : caméra 0 image fautive, partie complète OK.
- Pas d'interface à l'écran (sauf les textes de la bande-annonce, ajoutés au montage).

## À faire
1. `outils/tournage.gd` : jouer les plans 1-11 (positions de caméra, actions du gardien, phare éteint/allumé), enregistrer
   les images en Ultra.
2. Montage ffmpeg : enchaînements en fondu court, textes, 60 s ; version 1080p (YouTube, Steam) et 720p légère.
3. Revue, critique, corrections, puis version finale quand Jacob aura choisi la musique.
