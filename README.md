# Navigx

Navigx aide un créateur qui ne sait pas programmer à faire un vrai jeu 3D vendu sur Steam, avec l'IA.

Ce premier prototype est **l'assistant de planification** : avant de construire quoi que ce soit, Navigx jase avec le créateur
et transforme son idée en plan de jeu, peu importe le genre. S'il n'a pas d'idée, Navigx l'aide à en trouver une.

## Ce que le créateur voit

Une page avec la jasette à gauche et la **fiche de son jeu** à droite, qui se remplit en direct. Navigx pose une
question à la fois, souvent avec des choix cliquables, en 5 étapes :

1. **L'idée** : le genre, le jeu en une phrase, solo ou multijoueur, l'ambiance (plateforme fixée : PC sur Steam).
2. **Le fun** : ce qu'on fait toutes les 30 secondes, toutes les 5 minutes, pendant une soirée.
3. **Les moments forts** : les surprises, les moments qu'on raconte après avoir joué, les interactions avec les autres et le monde.
4. **Le contenu** : tout ce qu'il faut construire, classé « essentiel », « plus tard » ou « coupé ».
5. **Le plan** : les étapes de production, chacune testable en jouant, pour sortir en 4 à 6 mois à 10 h/semaine.

À la fin, le créateur télécharge :
- `plan-navigx.md` : son plan, lisible ;
- `navigx-plan.json` : le même plan en données, que la future partie Unity de Navigx lira.

Navigx applique les leçons du journal de fabrication de SOFT 17 (taille réaliste, petit prototype en cubes d'abord,
multijoueur en ligne testé tôt sur deux PC, licences, rien de copié d'un jeu connu…).

## Lancer Navigx sur ton PC (Windows)

À faire une seule fois :
- [ ] Installer **Node.js** (version LTS) : https://nodejs.org
- [ ] Avoir une **clé API** sur https://console.anthropic.com (menu « API keys »). L'API se paie à part de ton
      forfait Claude : mets du crédit et une limite de dépense mensuelle.

Ensuite, à chaque fois :
- [ ] Double-clique sur **`Lancer-Navigx.bat`**. La première fois, il installe ce qu'il faut et te demande ta clé.
- [ ] La page s'ouvre toute seule sur http://localhost:5317. Pour arrêter, ferme la fenêtre noire.

Les parties sont gardées dans le dossier `parties/` : on peut fermer Navigx et reprendre plus tard.

## Combien ça coûte

Le bas de la fiche affiche le coût IA de la partie en cours. Estimation : environ **1 $ US par plan complet** avec
Claude Opus 5.5 (une vingtaine d'échanges). Pour comparer, change de modèle dans le fichier `.env` :

```
NAVIGX_MODELE=claude-sonnet-5-5
```

Modèles possibles : `claude-opus-5-5` (par défaut, le meilleur), `claude-sonnet-5-5` (environ 2 fois moins cher),
`claude-haiku-5-5` (environ 20 fois moins cher, à tester).

## Construire le jeu dans Unity (mode « Construire »)

Une fois le plan fait, l'onglet **Construire** fait bâtir le jeu par Navigx, une étape du plan à la fois :

1. Navigx crée le projet Unity dans `C:\Users\<toi>\navigx-jeux\<NomDuJeu>` (Unity 6000.5.10f1, modèle URP) et ouvre
   l'éditeur. La première ouverture prend plusieurs minutes.
2. Claude écrit les scripts C# dans `Assets/`, recompile, lance le mode jeu, lit la console et regarde une capture
   du jeu. Tu vois chaque action en direct dans la page.
3. Quand l'étape marche, Navigx te dit quoi essayer. Tu joues dans Unity, puis tu lui dis ce que tu as vu.

Garde-fous : un plafond de **5 $ US par étape** (Navigx demande avant d'aller plus loin), un bouton **Arrêter**, et
Navigx ne peut écrire que dans `Assets/` du projet. Il faut l'outil en ligne de commande de Unity (Unity CLI) et
l'éditeur 6000.5.10f1 installés.

### Jouer directement dans Navigx

Après chaque étape finie, Navigx demande à Unity de fabriquer une **version web** du jeu (dans
`<projet>\Builds\NavigxWeb`). Le bouton **▶ Jouer** l'ouvre dans la page : le créateur n'a jamais à toucher Unity.
Ça prend quelques minutes à chaque fois, ça ne coûte rien en IA, et il faut le module **Web Build Support** de
Unity 6000.5.10f1. La version vendue sur Steam reste une version Windows à part.

### Les vrais modèles 3D : la bibliothèque Navigx

Navigx ne télécharge rien d'Internet pendant la construction. Il pige seulement dans la **bibliothèque Navigx**
(`C:\Users\<toi>\navigx-bibliotheque`) : des packs gratuits (ex. Quaternius, licence CC0) rangés avec une fiche
de licence. Chaque fichier copié dans le jeu est noté dans `Assets/NavigxCredits.json` et `Assets/CREDITS.md`
(utile pour les crédits et la déclaration Steam). Pour ajouter un pack :

```
npm run ajouter-pack -- C:\Users\<toi>\Downloads\pack.zip --nom "Nom du pack" --auteur "Quaternius" --licence CC0 --source https://quaternius.com
```

Chaque nouvelle demande du créateur après une étape finie a son propre plafond de 5 $ US, et Navigx affiche son coût.

## Comment c'est bâti

- **`cerveau/`** : tout ce qui ne dépend d'aucun moteur de jeu. Les consignes de Navigx (`consignes.ts`), la forme de
  la fiche (`fiche.ts`), un échange avec Claude (`tour.ts`), le calcul du coût (`cout.ts`) et l'export du plan
  (`export.ts`). C'est ce morceau qui servira aussi pour Unity, puis Godot.
- **`mains/unity/`** : les « mains » pour Unity. Les outils de Claude (`outils.ts`), ses consignes de constructeur
  (`consignes.ts`), la boucle de construction (`chantier.ts`) et la création du projet (`projet.ts`).
- **`serveur/`** : un petit serveur local qui sert la page et branche le cerveau.
- **`public/`** : la page que le créateur voit.
- **`tests/`** : des vérifications automatiques, avec un faux Claude (elles ne coûtent rien).

Commandes utiles (dans un terminal, dans ce dossier) :

```
npm test          # lance les vérifications
npm run verifier  # vérifie qu'il n'y a pas d'erreur de type dans le code
npm start         # lance Navigx sans le .bat
```
