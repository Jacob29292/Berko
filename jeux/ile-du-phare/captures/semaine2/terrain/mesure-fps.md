# Images par seconde selon la qualité (PC de Jacob, 1280x720, sans vsync, même parcours de 20 s : tour de l'île)

| Qualité | Moyenne | 1 % le plus lent | Réglages |
|---|---|---|---|
| Bas (web par défaut) | 490 img/s | 360 img/s | ombres 2048, 2 cascades, 40 m, sans SSAO, sans MSAA |
| Moyen | 434 img/s | 330 img/s | ombres 4096, 2 cascades, 55 m, SSAO bas demi-résolution |
| Haut (PC par défaut) | 338 img/s | 265 img/s | ombres 4096, 4 cascades, 70 m, SSAO moyen demi-résolution, MSAA x2 |
| Ultra (captures, vidéos) | 278 img/s | 220 img/s | ombres 8192, 4 cascades, 90 m, SSAO ultra pleine résolution, MSAA x2 |

Ultra coûte environ 18 % par rapport à Haut sur ce PC. Le PC de Jacob est puissant : sur un PC modeste, on peut
compter grossièrement 5 à 8 fois moins, donc Haut reste au-dessus de 40 img/s et Bas largement au-dessus de 60.
Réglage : style.json → "qualite": "auto" | "bas" | "moyen" | "haut" | "ultra" ; option --qualite=ultra.
