# L'île du phare — Semaine 3 : les personnages (plan, rien n'est dépensé)

Objectif : des personnages au niveau des bâtiments et du décor. Silhouettes fortes et lisibles de loin (style peint
« SoT », sans copier personne), faits **en morceaux** (corps, vêtements, accessoires sur des os), animés proprement
(pieds qui ne glissent pas, prises en main justes). Toutes les règles de la bible s'appliquent (§2 formes, §3
proportions, §5 palette, §6 matières).

**Budget : il reste 30 $ US ce mois-ci. Aucune dépense avant la confirmation du coordinateur.** Chaque dépense sera
annoncée avant, notée dans `depenses.md`, et on s'arrête si une ligne dépasse son estimation de plus de 50 %.

---

## 1. Ce qu'on a aujourd'hui (constat honnête)

- **Gardien** : un seul modèle Meshy d'un bloc (corps + vêtements + chapeau fondus ensemble), riggé par Meshy,
  animé par Uthana (repos, marche, attaque, coup) et par Meshy (course, mort). La lanterne et le sabre sont des
  accessoires séparés, déjà tenus en main par des points de prise (`gardien_anim.gd` → `tenir()`, `prise_main()`).
  Défauts : vêtements « peints » sur le corps (aucun volume propre, rien ne bouge), mains en moufles, proportions
  trop réalistes pour le style, jaune très saturé la nuit, pieds encore un peu en canard selon les anims.
- **Crabes géants** : un modèle Meshy sans squelette ; l'animation est faite par le code (`crabe.gd` : rebond, charge,
  fuite). Pas de vraie marche latérale, pas d'attaque des pinces, pas de mort.
- **Outils de mesure déjà là** : `outils/mesure_glisse.gd` (glissement des pieds), `outils/mesure_anims.gd`,
  `outils/studio_gardien.gd` (studio de pose et de captures), tests de partie complète et de caméra.

## 2. Le gardien refait en morceaux

### Silhouette et proportions (style peint exagéré, lisible de loin)
| Partie | Règle |
|---|---|
| Hauteur | 1,85 m (règle ESPACE : portes de 3 m, il y passe à l'aise) |
| Tête | ≈ 1/6 de la hauteur (un peu grande), nez fort, barbe grise épaisse en masse simple |
| Épaules / mains / bottes | épaules larges, **mains grosses à doigts séparés** (pas de moufles), bottes lourdes |
| Silhouette | en ombre chinoise on reconnaît : chapeau à large bord (ciré de marin), manteau long qui s'évase, lanterne |
| Couleurs (nuit) | manteau ciré jaune ocre **désaturé** (#B8923A), pantalon bleu marine, bottes brun foncé, écharpe rouge brique |

### Les morceaux (chacun un maillage séparé, attaché à un os)
| Morceau | Os | Comment |
|---|---|---|
| Corps nu stylisé (A-pose) | squelette entier | Meshy image → 3D en A-pose, puis rig Meshy (os standard humanoïde) |
| Manteau long | torse + 2 os de pan ajoutés (devant/derrière) | maillage à part, peau sur le torse ; les pans suivent les jambes avec un petit ressort (code `SkeletonModifier3D`, comme `PiedsAuSol`) |
| Chapeau | tête | BoneAttachment3D, en code (kit, comme les objets) ou Meshy |
| Écharpe | cou | en code (tubes souples), deux bouts qui pendent |
| Lanterne | main gauche | déjà faite ; on garde `tenir()` |
| Sabre / gaffe de marin | main droite | déjà fait ; prise revue pour une poignée à pleine main |
| Ceinture + outils (clé, corne à poudre, petite gourde) | hanches | BoneAttachment3D, en code avec `kit_objets` |

Pourquoi en morceaux : on peut changer de manteau ou de chapeau sans tout refaire, les vêtements ont un vrai volume,
et les accessoires restent nets (pas fondus dans la texture).

### Animations (Uthana sur NOTRE squelette, recalées « sur place »)
repos (2 variantes), marche, course, saut + réception, attaque (2 coups enchaînés), coup reçu, mort, ouvrir un
coffre, allumer (lever la lanterne), monter un escalier. On garde la chaîne déjà écrite
(`cerveau/atelier/uthana.ts` → `TEXTES_UTHANA`).

### Qualité exigée (tests automatiques, comme pour la caméra)
- **Pieds parallèles** : angle entre les deux pieds < 12° à l'arrêt et < 18° en marche (mesure dans
  `mesure_anims.gd`, à ajouter).
- **Glissement des pieds < 5 %** : `mesure_glisse.gd` (déplacement du pied d'appui ÷ longueur du pas). Si une anim
  dépasse, on règle la vitesse de lecture sur la vitesse réelle (`vitesse_racine`, déjà en place) ou on active le
  verrouillage des pieds (`--gardien-verrou`).
- **Prises en main** : la poignée de la lanterne et du sabre au creux de la main dans toutes les anims (test image par
  image : distance poignée ↔ paume < 4 cm).
- Pas de pénétration manteau ↔ jambes visible dans la marche (vérif par captures du studio).

## 3. Les crabes géants animés

- **Squelette** : rig fait **en code** (pas de dépense) : un os de carapace, 2 os par patte × 8, 3 os par pince × 2.
  Le modèle Meshy actuel est découpé en morceaux par zones (carapace, pattes, pinces) ou refait en code avec le kit
  (formes simples, épaisses, très lisibles, rouge corail usé).
- **Marche latérale procédurale** : les pattes posent en alternance (4 et 4), pieds plantés au sol (IK simple sur
  chaque patte avec `TwoBoneIK3D`, déjà utilisé pour le gardien), la carapace tangue un peu. Vitesse réglée pour
  **0 % de glissement** (les pieds sont plantés par le code).
- **Attaque** : la pince se lève, s'ouvre, claque (animation par le code, avec anticipation et suivi, comme en
  animation de studio).
- **Mort** : retourné sur le dos, pattes qui gigotent puis se replient.
- **Fuite** (déjà dans le jeu) refaite avec la vraie marche latérale.

## 4. Un 2e personnage (optionnel, seulement s'il reste du budget)

Un vieux pêcheur (le précédent gardien ?) assis sur le quai, à côté de la barque : il donne un indice. Même
pipeline que le gardien, mais 3 anims seulement (assis, parler, montrer du doigt). Il rend l'île vivante et donne une
raison d'aller au quai en premier.

## 5. La chaîne de production (pipeline)

1. **Image de référence** en A-pose, face et profil, aux proportions de la bible (OpenAI image, ou dessin fourni
   par Jacob) ; corps seul, sans manteau ni chapeau.
2. **Meshy image → 3D** du corps (texture 2K), puis **remesh** si trop lourd, puis **rig** Meshy (hauteur 1,85 m).
3. **Vérif du rig** dans le studio (`studio_gardien.gd`) : A-pose, os bien placés, mains, pieds parallèles.
4. **Vêtements et accessoires** : manteau Meshy séparé (image → 3D) ou fait en code ; chapeau, écharpe, ceinture et
   outils en code (0 $).
5. **Uthana** : envoyer le corps riggé, générer les anims au texte, télécharger « sur place ».
6. **Godot** : `gardien_anim.gd` (déjà en place) assemble corps + morceaux + anims ; tests pieds / glissement / prises.
7. **Captures et vidéo** (tour, combat contre un crabe, ouverture de coffre), critique, corrections.

## 6. Coût estimé ligne par ligne

Prix Meshy vérifiés le 29 nov. 2026 (crédits par tâche) ; **le prix d'un crédit (≈ 0,02 $) est une estimation à
confirmer à l'achat**. Uthana : ≈ 0,10 $ par seconde d'animation générée (téléchargements gratuits). OpenAI image :
≈ 0,05 $ par image (estimation).

| Ligne | Détail | Estimation |
|---|---|---|
| Images de référence du gardien | 4 images (A-pose face/profil, 2 essais) | 0,20 $ |
| Meshy : corps du gardien | image → 3D texturé (30 cr) × 2 essais | 1,20 $ |
| Meshy : remesh + rig | (5 + 5 cr) × 2 | 0,40 $ |
| Meshy : manteau séparé | image → 3D texturé (30 cr) × 2 essais | 1,20 $ |
| Uthana : 11 anims du gardien | ≈ 4 s chacune × 11 × 1,5 (essais refaits) ≈ 66 s | 6,60 $ |
| Chapeau, écharpe, ceinture, outils | faits en code | 0,00 $ |
| Crabes : rig + marche + attaque + mort | faits en code (squelette et animation procédurale) | 0,00 $ |
| Crabes : nouveau modèle (si le découpage de l'actuel ne suffit pas) | Meshy image → 3D (30 cr) × 2 | 1,20 $ |
| **Sous-total gardien + crabes** | | **≈ 10,80 $** |
| 2e personnage (optionnel) | images 0,20 + Meshy 1,60 + Uthana 3 anims ≈ 18 s × 1,5 = 2,70 | ≈ 4,50 $ |
| **Total avec le 2e personnage** | | **≈ 15,30 $** |
| Marge pour imprévus (essais ratés) | | ≈ 5 $ |

Il resterait donc environ 10 à 15 $ pour la suite du mois. Rien n'est lancé avant ta confirmation.

## 7. Ordre de travail proposé

1. (0 $) Crabes en code : squelette, marche latérale, attaque, mort, tests de glissement — on peut le faire tout de
   suite sans rien dépenser.
2. (0 $) Chapeau, écharpe, ceinture et outils du gardien en code, posés sur le gardien actuel (gain visible immédiat).
3. (≈ 3 $, après confirmation) Corps du gardien en A-pose + rig, vérifié au studio.
4. (≈ 1,20 $, après confirmation) Manteau séparé, peau + pans à ressort.
5. (≈ 6,60 $, après confirmation) Anims Uthana, tests pieds parallèles / glissement / prises.
6. Vidéo de fin de semaine 3 (combat contre un crabe, coffre, phare rallumé), critique, corrections.
7. (optionnel, ≈ 4,50 $) Le 2e personnage.
