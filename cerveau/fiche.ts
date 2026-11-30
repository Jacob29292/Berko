// La « fiche du jeu » : tout ce que Navigx sait du jeu du créateur.
// Ce fichier ne connaît ni Unity ni Godot : c'est le cerveau, pas les mains.
import { z } from "zod";

export const VERSION_FICHE = 1;

export const ETAPES = ["idee", "fun", "moments", "contenu", "plan", "fini"] as const;
export type Etape = (typeof ETAPES)[number];

export const Concept = z.object({
  titre: z.string().describe("Titre provisoire du jeu"),
  pitch: z.string().describe("Le jeu en une phrase, dans les mots du créateur"),
  joueurs: z.string().describe("Combien de joueurs, ex. « 2 à 4 en coop en ligne »"),
  plateforme: z.string().describe("Plateforme visée, ex. « PC, Steam »"),
  ambiance: z.string().describe("Le style visuel et le ton"),
  genres_inspirants: z.array(z.string()).describe("Jeux qui inspirent le GENRE seulement"),
  ce_qui_le_rend_unique: z.string().describe("Ce qu'aucun autre jeu ne fait exactement"),
});

export const Boucle = z.object({
  trente_secondes: z.string().describe("Ce que le joueur fait sans arrêt, seconde après seconde"),
  cinq_minutes: z.string().describe("Le petit objectif qu'on atteint en quelques minutes"),
  une_soiree: z.string().describe("Ce qui fait jouer une soirée complète"),
  pourquoi_on_rejoue: z.string().describe("Ce qui change d'une partie à l'autre"),
});

export const Moments = z.object({
  surprises: z.array(z.string()).describe("Ce qui surprend le joueur ou part en vrille"),
  moments_forts: z.array(z.string()).describe("Des moments qu'on raconte à ses amis après avoir joué"),
  interactions: z.array(z.string()).describe("Comment le joueur agit avec les autres joueurs, les personnages ou le monde"),
});

export const Style = z.object({
  direction: z.string().describe("Nom court de la direction artistique choisie par le créateur, ex. « Cartoon coloré », « Low poly à couleurs plates », « Sombre et réaliste »"),
  description: z.string().describe("À quoi le jeu ressemble, en 1 ou 2 phrases, avec des références de style (pas de jeux à copier)"),
  rendu: z.enum(["realiste", "doux", "toon", "plat", "retro", "peint"]).describe(
    "Façon de peindre les objets : realiste (garde les matériaux), doux (lumière douce), toon (ombres en aplats), plat (couleurs plates, presque sans ombre), retro (peu de couleurs, effet pixel), peint (peint à la main : ombres colorées douces, coups de pinceau, formes exagérées)",
  ),
  palette: z.array(z.string()).describe("5 à 8 couleurs principales du jeu, en hexadécimal #RRGGBB"),
  eclairage: z.enum(["matin", "jour", "soir", "nuit", "interieur"]).describe("Moment de la journée ou type de lumière"),
  contour: z.boolean().describe("Un contour foncé autour des objets (style BD)"),
  proportions: z
    .string()
    .nullable()
    .describe("Charte de proportions des personnages, ajoutée à chaque demande d'image, ex. « grosses mains et gros pieds, formes simples, peu de petits détails » (null si le créateur n'a pas de préférence)"),
  unifier: z.number().describe("0 à 1 : à quel point les couleurs des modèles sont ramenées vers la palette (0 = pas du tout, 0,5 = moyen)"),
});
export type Style = z.infer<typeof Style>;

export const ElementContenu = z.object({
  nom: z.string(),
  categorie: z.enum(["lieu", "personnage", "objet", "mecanique", "son", "interface", "autre"]),
  priorite: z.enum(["essentiel", "plus_tard", "coupe"]),
  note: z.string().describe("Pourquoi cette priorité, en une phrase"),
});

export const EtapeProduction = z.object({
  numero: z.number().int(),
  titre: z.string(),
  objectif: z.string().describe("Ce qui marche à la fin de cette étape"),
  comment_tester: z.string().describe("Comment le créateur vérifie, en jouant, que c'est réussi"),
  verifications: z
    .array(z.string())
    .describe("3 à 6 questions oui/non qu'on vérifie en jouant, précises et mesurables, ex. « La touche W fait-elle avancer le personnage ? », « Y a-t-il un écran de fin ? »"),
  semaines: z.number().describe("Durée estimée en semaines, à environ 10 h par semaine"),
});

export const Alerte = z.object({
  type: z.enum(["taille", "originalite", "licence", "technique", "contenu_sensible"]),
  texte: z.string(),
});

export const Fiche = z.object({
  concept: Concept.nullable(),
  boucle: Boucle.nullable(),
  moments: Moments.nullable(),
  style: Style.nullable(),
  contenu: z.array(ElementContenu).nullable(),
  plan: z.array(EtapeProduction).nullable(),
  alertes: z.array(Alerte).nullable(),
});
export type Fiche = z.infer<typeof Fiche>;

/** Ce que Claude renvoie à chaque tour. */
export const ReponseNavigx = z.object({
  message: z.string().describe("Ce que Navigx dit au créateur. Court, chaleureux, une seule question."),
  choix: z
    .array(z.string())
    .describe("0 à 4 réponses toutes faites que le créateur peut cliquer. Vide si la question est ouverte."),
  etape: z.enum(ETAPES).describe("L'étape où on est rendu APRÈS ce message"),
  langue: z.enum(["fr", "en"]).describe("La langue du créateur"),
  mise_a_jour: Fiche.describe(
    "Seulement les sections qui changent, au complet. Mettre null pour une section qui ne change pas.",
  ),
});
export type ReponseNavigx = z.infer<typeof ReponseNavigx>;

export function ficheVide(): Fiche {
  return { concept: null, boucle: null, moments: null, style: null, contenu: null, plan: null, alertes: null };
}

/** Applique une mise à jour : chaque section non nulle remplace l'ancienne au complet. */
export function fusionnerFiche(actuelle: Fiche, maj: Fiche): Fiche {
  const resultat: Fiche = { ...actuelle };
  for (const cle of Object.keys(maj) as (keyof Fiche)[]) {
    const valeur = maj[cle];
    if (valeur !== null && valeur !== undefined) {
      (resultat as Record<string, unknown>)[cle] = valeur;
    }
  }
  return resultat;
}
