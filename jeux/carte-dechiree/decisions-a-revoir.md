# Décisions prises sans Jacob (à revoir)

Chaque choix fait pendant le travail en continu, avec sa raison et la façon de le défaire.

| Date | Décision | Pourquoi | Pour la défaire |
|---|---|---|---|
| 2 déc. 2026 | Vergue affalée arrêtée à 2,1 m au-dessus du pont, et non posée sur le pont. La toile est roulée en boudin dessous. | Une vergue posée sur le pont barrerait le passage (règle « plus grand que plus petit »). Le mannequin mesure 1,77 m : il passe dessous. | Dans `navire_asset.py`, `SAIL[nom]["chute"]` : remplacer `z0 + 2.1` par `z0 + 0.9` (vergue sur le pavois). |
| 2 déc. 2026 | Le tapecul ne tourne plus que jusqu'à 78° vers tribord (avant : 87°). | Au-delà, la toile passe dans les haubans tribord. Le contrôle strict l'a mesuré. | Butée calculée par le balayage : pas de réglage à la main. Pour aller plus loin, il faut écarter les haubans du tapecul. |
| 2 déc. 2026 | Toile des voiles translucide : la lumière passe à travers. | Avec une toile opaque, la face à l'ombre devenait gris foncé et plate selon l'angle de la vergue. | Dans `navire_asset.py`, retirer le bloc `_tr` / `_add` sous `mats["toile"]`. |
| 2 déc. 2026 | Trou de coque en ovale de 1,9 × 0,9 m, avec membrures et vaigrage sombre derrière. Réparation : trois planches clouées par-dessus. | Le coordinateur l'a demandé plus grand et lisible. La taille est celle d'un boulet ou d'un rocher (repère de jeu de navigation). | `ZONE_DEMI`, `zc` et `hz` dans `navire_asset.py`. |
| 2 déc. 2026 | **Question posée à Jacob** : garder le lougre (voile d'un seul côté du mât, sous le vent) ou passer aux voiles à corne (toile derrière le mât, cercles en bois, gui en bas). En attendant sa réponse, je garde le lougre qu'il a validé (« 1. a »). | Vu de côté, le mât passe devant la toile du lougre. Jacob y voit une voile qui traverse le mât. La vue en coupe montre de l'espace entre les deux. | Si Jacob choisit la corne : réécrire la section des voiles de `navire_asset.py`. Le pivot de corne sera le mât lui-même, plus un gui. |
| 2 déc. 2026 | Vidéos encodées en MP4 par le séquenceur de Blender (`outils/blender/encoder_mp4.py`). | ffmpeg n'est pas installé. Installer un binaire demande l'accord de Jacob. | Installer ffmpeg et encoder directement. |
| 2 déc. 2026 | Vidéo Godot faite avec le Movie Maker, dans une fenêtre placée sur l'autre écran (`--screen 1 --position 6440,1130`), comme les captures Navigx. | Le mode `--headless` de Godot ne dessine rien : on ne peut pas en tirer d'images. | Si une fenêtre sur l'autre écran gêne, il faut un rendu hors écran (pas disponible dans Godot 4.7 sous Windows). |
