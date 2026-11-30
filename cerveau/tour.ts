// Un « tour » : le créateur écrit, Navigx répond et met la fiche à jour.
import type Anthropic from "@anthropic-ai/sdk";
import type { BetaContentBlockParam, BetaMessageParam } from "@anthropic-ai/sdk/resources/beta/messages/messages";
import { betaZodOutputFormat } from "@anthropic-ai/sdk/helpers/beta/zod";
import { CONSIGNES } from "./consignes.js";
import { type Etape, type Fiche, ReponseNavigx, VERSION_FICHE, ficheVide, fusionnerFiche } from "./fiche.js";
import { type Usage, ajouterUsage, usageVide } from "./cout.js";
import type { ImageCible } from "./image-cible.js";

export const MESSAGE_DEBUT = "[début]";

export interface LigneAffichee {
  de: "ado" | "navigx";
  texte: string;
  choix?: string[];
}

export interface Partie {
  version: number;
  id: string;
  cree_le: string;
  modele: string;
  etape: Etape;
  langue: "fr" | "en";
  fiche: Fiche;
  /** L'historique exact envoyé à l'API. On ne fait qu'y ajouter, jamais modifier. */
  historique: BetaMessageParam[];
  /** Ce que le créateur voit dans la jasette. */
  affichage: LigneAffichee[];
  usage: Usage;
  /** Les fausses captures générées (image cible) et celle que le créateur a choisie. */
  images_cibles?: ImageCible[];
  image_cible?: number | null;
}

export interface Reglages {
  modele: string;
  effort: "low" | "medium" | "high" | "xhigh" | "max";
  /** Le 2e vérificateur (un autre Claude, moins cher) qui relit chaque étape « finie ». null = pas de relecture. */
  relecteur?: string | null;
}

export const REGLAGES_PAR_DEFAUT: Reglages = { modele: "claude-opus-5-5", effort: "medium", relecteur: "claude-sonnet-5-5" };

export function nouvellePartie(id: string, modele: string): Partie {
  return {
    version: VERSION_FICHE,
    id,
    cree_le: new Date().toISOString(),
    modele,
    etape: "idee",
    langue: "fr",
    fiche: ficheVide(),
    historique: [],
    affichage: [],
    usage: usageVide(),
  };
}

const AVEC_REPLI = new Set(["claude-opus-5-5", "claude-sonnet-5-5", "claude-fable-5-2"]);

export class ErreurNavigx extends Error {}

/** Le strict minimum dont on a besoin du client Anthropic (pratique pour les tests). */
export type ClientClaude = Pick<Anthropic, "beta">;

/**
 * Envoie le message du créateur à Claude et applique la réponse à la partie.
 * La partie n'est modifiée que si tout a marché.
 */
export async function jouerTour(
  client: ClientClaude,
  partie: Partie,
  texteAdo: string,
  reglages: Reglages = REGLAGES_PAR_DEFAUT,
): Promise<ReponseNavigx> {
  const texte = texteAdo.trim();
  if (!texte) throw new ErreurNavigx("Le message est vide.");

  const messageAdo: BetaMessageParam = { role: "user", content: texte };
  const historique = [...partie.historique, messageAdo];

  // Si un filtre de sécurité refuse par erreur, l'API réessaie toute seule avec un autre modèle.
  // (Haiku n'offre pas ce repli.)
  const repli = AVEC_REPLI.has(reglages.modele)
    ? { betas: ["server-side-fallback-2026-07-01"], fallbacks: "default" as const }
    : {};

  const reponse = await client.beta.messages.parse({
    model: reglages.modele,
    max_tokens: 16000,
    ...repli,
    // Met en cache tout l'historique d'un tour à l'autre : beaucoup moins cher.
    cache_control: { type: "ephemeral" },
    system: [{ type: "text", text: CONSIGNES, cache_control: { type: "ephemeral" } }],
    output_config: { effort: reglages.effort, format: betaZodOutputFormat(ReponseNavigx) },
    messages: historique,
  });

  if (reponse.stop_reason === "refusal") {
    throw new ErreurNavigx("Navigx ne peut pas répondre à ça. Essaie de reformuler ton idée autrement.");
  }
  if (reponse.stop_reason === "max_tokens") {
    throw new ErreurNavigx("La réponse de Navigx était trop longue et a été coupée. Réessaie.");
  }
  const sortie = reponse.parsed_output;
  if (!sortie) {
    throw new ErreurNavigx("Navigx a mal formé sa réponse. Réessaie.");
  }

  // On garde les blocs de la réponse tels quels (y compris la réflexion de Claude) :
  // l'API exige qu'on les renvoie sans les modifier aux tours suivants.
  const blocs = reponse.content.map((bloc) =>
    bloc.type === "text" ? ({ type: "text", text: bloc.text } as const) : bloc,
  ) as BetaContentBlockParam[];

  partie.historique = [...historique, { role: "assistant", content: blocs }];
  partie.fiche = fusionnerFiche(partie.fiche, sortie.mise_a_jour);
  partie.etape = sortie.etape;
  partie.langue = sortie.langue;
  if (texte !== MESSAGE_DEBUT) partie.affichage.push({ de: "ado", texte });
  partie.affichage.push({ de: "navigx", texte: sortie.message, choix: sortie.choix.slice(0, 4) });
  partie.usage = ajouterUsage(partie.usage, reglages.modele, reponse.usage);
  return sortie;
}
