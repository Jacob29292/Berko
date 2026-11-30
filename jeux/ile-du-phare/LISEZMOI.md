# L'île du phare (jeu-test Navigx)

La nuit, le gardien doit retrouver 3 éclats de lentille cachés dans des coffres gardés par des crabes géants, puis rallumer le phare.

- `projet/main.gd` : l'île (relief, plage, végétation), les coffres, les crabes, le phare.
- `projet/scripts/joueur.gd` : le gardien. Sa lanterne est sa vie (pas de barre à l'écran).
- `projet/scripts/crabe.gd` : les crabes géants (animation faite par le code).
- `style.json` : le style (peint, nuit) à copier dans `navigx/style.json`.

Les modèles sont cherchés dans `res://modeles` par mots du chemin (ex. « gardien » + « rig », « crabe », « phare »).
S'il en manque un, une forme simple le remplace : le jeu marche toujours.

Touches : W A S D bouger, Maj courir, Espace sauter, clic gauche ou F frapper, E ouvrir / rallumer, souris caméra, F1 réglages, F2 mode photo.

Captures de test : `godot --path . -- --navigx-capture=cap.png --navigx-apres=5 --ile-vue=1` (1 = plage, 2 = coffre et crabes, 3 = phare rallumé).
