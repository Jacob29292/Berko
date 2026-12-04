// Un « chantier » : Claude construit une étape du plan dans Unity, avec ses outils,
// jusqu'à ce que l'étape marche, que le plafond de dépense soit atteint, ou que le créateur arrête.
import type {
  BetaContentBlockParam,
  BetaMessageParam,
  BetaToolResultBlockParam,
} from "@anthropic-ai/sdk/resources/beta/messages/messages";
import type { ClientClaude, ImageEnBase64, Partie, Reglages } from "../../cerveau/index.js";
import { type Usage, ajouterUsage, usageVide } from "../../cerveau/cout.js";
import type { Style } from "../../cerveau/fiche.js";
import { CONSIGNES_CONSTRUCTEUR } from "./consignes.js";
import type { BetaToolUnion } from "@anthropic-ai/sdk/resources/beta/messages/messages";
import { type Contexte, Entrees, ErreurOutil, type NomOutil, OUTILS, type Verification, executerOutil } from "./outils.js";

/** Ce qui change d'un moteur de jeu à l'autre : les consignes et les outils. */
export interface Moteur {
  nom: string;
  consignes: string;
  outils: BetaToolUnion[];
  /** Les noms d'outils connus (sauf etape_terminee). */
  connait(nom: string): boolean;
  executer(nom: string, entree: Record<string, unknown>): Promise<{ texte: string; imagePng?: Buffer }>;
}

export function moteurUnity(ctx: Contexte): Moteur {
  return {
    nom: "Unity",
    consignes: CONSIGNES_CONSTRUCTEUR,
    outils: OUTILS,
    connait: (nom) => nom in Entrees && nom !== "etape_terminee",
    executer: (nom, entree) => executerOutil(ctx, nom as Exclude<NomOutil, "etape_terminee">, entree),
  };
}

export const PLAFOND_PAR_DEFAUT_USD = 5;
const MAX_APPELS_PAR_ELAN = 120;

export type Statut = "en_cours" | "plafond" | "attente_ado" | "erreur" | "arrete";

export interface LigneJournal {
  quand: string;
  type: "info" | "claude" | "outil" | "erreur" | "fini" | "image";
  texte: string;
}

export interface Chantier {
  version: 1;
  partie_id: string;
  /** Le moteur du jeu (absent = Unity, pour les vieux chantiers). */
  moteur?: "unity" | "godot";
  etape: number;
  racine: string;
  statut: Statut;
  plafond_usd: number;
  usage: Usage;
  journal: LigneJournal[];
  /** Historique exact envoyé à l'API : on ne fait qu'y ajouter. */
  historique: BetaMessageParam[];
  /** Si Claude a appelé etape_terminee, la réponse du créateur ira à cet appel. */
  attente_outil_id: string | null;
  resultat: { resume: string; a_tester: string; verifications?: Verification[] } | null;
  /** Combien de fois on a refusé « fini » parce qu'une vérification répondait non (on refuse 2 fois au plus). */
  refus_verifs?: number;
  /** Combien de fois le 2e vérificateur a renvoyé l'étape (2 fois au plus par étape). */
  refus_relecture?: number;
  /** Coût total au début de la demande en cours : chaque demande a son propre plafond. */
  debut_demande_usd?: number;
  /** Style de la fiche (la DA choisie par le créateur), et la dernière version déposée dans le projet. */
  style?: Style | null;
  style_depose?: string | null;
}

/** image : l'image cible choisie par le créateur (base64), montrée à Claude au début de chaque étape. */
export function nouveauChantier(
  partie: Partie,
  etape: number,
  racine: string,
  moteur: "unity" | "godot" = "unity",
  image: ImageEnBase64 | null = null,
): Chantier {
  const plan = partie.fiche.plan ?? [];
  const cible = plan.find((e) => e.numero === etape);
  if (!cible) throw new ErreurOutil(`L'étape ${etape} n'existe pas dans le plan.`);
  const depart =
    `Voici le plan du jeu (format Navigx), puis l'étape à construire maintenant.\n\n` +
    `<plan>\n${JSON.stringify(partie.fiche, null, 2)}\n</plan>\n\n` +
    `Étape à construire : ${cible.numero}. ${cible.titre}\nObjectif : ${cible.objectif}\nComment le créateur testera : ${cible.comment_tester}\n` +
    (cible.verifications?.length
      ? `Vérifications oui/non à réussir avant etape_terminee (teste-les toi-même avec tes outils) :\n${cible.verifications.map((v) => `- ${v}`).join("\n")}\n\n`
      : `Écris toi-même 3 à 5 vérifications oui/non précises pour cette étape (une touche, un chiffre, un écran) et teste-les avant etape_terminee.\n\n`) +
    (moteur === "godot"
      ? `Le projet Godot 4.7 est ici : ${racine}\nIl contient déjà main.tscn, main.gd, le kit Navigx (navigx/) et lecons.md (lis-le d'abord). Commence.`
      : `Le projet Unity est ici : ${racine}\nL'éditeur Unity 6 est ouvert sur ce projet. Commence.`);
  return {
    version: 1,
    partie_id: partie.id,
    moteur,
    etape,
    racine,
    statut: "en_cours",
    plafond_usd: PLAFOND_PAR_DEFAUT_USD,
    usage: usageVide(),
    journal: [{ quand: new Date().toISOString(), type: "info", texte: `Début de l'étape ${cible.numero} : ${cible.titre}` }],
    historique: [
      {
        role: "user",
        content: image
          ? [
              { type: "image", source: { type: "base64", media_type: image.media_type, data: image.data } },
              {
                type: "text",
                text:
                  depart +
                  "\n\nL'image ci-dessus est l'IMAGE CIBLE choisie par le créateur : c'est le look visé pour le jeu. " +
                  "Vise ce look (couleurs, lumière, densité du décor, taille des objets, ambiance), compare tes captures à elle et corrige les écarts. " +
                  "Ce qui compte, c'est le gameplay du plan : l'image guide l'apparence, pas les règles du jeu.",
              },
            ]
          : depart,
      },
    ],
    attente_outil_id: null,
    resultat: null,
    debut_demande_usd: 0,
    style: partie.fiche.style ?? null,
    style_depose: null,
  };
}

function noter(ch: Chantier, type: LigneJournal["type"], texte: string) {
  ch.journal.push({ quand: new Date().toISOString(), type, texte });
}

function resumeOutil(nom: string, entree: Record<string, unknown>): string {
  switch (nom) {
    case "ecrire_fichier": return `Écrit ${String(entree.chemin)}`;
    case "lire_fichier": return `Lit ${String(entree.chemin)}`;
    case "lister_fichiers": return `Regarde le dossier ${String(entree.dossier)}`;
    case "unity": return `Unity : ${(entree.arguments as string[] | undefined)?.join(" ").slice(0, 120) ?? ""}`;
    case "chercher_commandes": return `Cherche les commandes Unity « ${String(entree.mot)} »`;
    case "chercher_modeles": return `Cherche dans la bibliothèque « ${String(entree.mot)} »`;
    case "importer_modele": return `Ajoute ${String(entree.source)}`;
    case "ecrire_carte": return `Dessine la carte « ${String(entree.nom)} »`;
    case "ecrire_style": return "Change le style visuel du jeu";
    case "voir_modele": return `Regarde le modèle ${String(entree.ressource)} de tous les côtés`;
    case "vue_de_haut": return "Regarde la carte vue du ciel";
    case "voir_le_jeu": return "Regarde le jeu";
    case "verifier": return "Vérifie le code avec Godot";
    case "jouer": return `Joue ${String(entree.secondes)} s pour tester`;
    case "attendre": return `Attend ${String(entree.secondes)} s`;
    default: return nom;
  }
}

/** Le créateur répond : après une étape terminée, une question de Claude ou un arrêt. */
/** image : une capture annotée par le créateur (flèches, cercles), montrée à Claude avec le message. */
export function ajouterMessageAdo(ch: Chantier, texte: string, image: ImageEnBase64 | null = null) {
  const message = texte.trim();
  if (!message) throw new ErreurOutil("Le message est vide.");
  if (ch.statut === "en_cours") throw new ErreurOutil("Navigx construit encore. Attends qu'il ait fini ou arrête-le.");
  const contenu: BetaContentBlockParam[] = [];
  // Chaque appel d'outil resté sans réponse doit en recevoir une avant de continuer.
  const dernierAssistant = ch.historique.at(-1);
  const enAttente =
    dernierAssistant?.role === "assistant" && Array.isArray(dernierAssistant.content)
      ? (dernierAssistant.content as BetaContentBlockParam[]).filter((b) => b.type === "tool_use").map((b) => (b as { id: string }).id)
      : [];
  for (const id of enAttente) {
    if (id === ch.attente_outil_id) {
      const retour = `Retour du créateur après avoir joué : ${message}${image ? "\n(Il a joint une capture annotée : ses dessins montrent ce dont il parle.)" : ""}`;
      contenu.push({
        type: "tool_result",
        tool_use_id: id,
        content: image ? [{ type: "text", text: retour }, { type: "image", source: { type: "base64", media_type: image.media_type, data: image.data } }] : retour,
      });
    } else {
      contenu.push({ type: "tool_result", tool_use_id: id, is_error: true, content: "Interrompu avant d'être exécuté." });
    }
  }
  if (!enAttente.includes(ch.attente_outil_id ?? "")) {
    if (image) contenu.push({ type: "image", source: { type: "base64", media_type: image.media_type, data: image.data } });
    contenu.push({ type: "text", text: image ? `${message}\n(Capture annotée ci-dessus : ses dessins montrent ce dont il parle.)` : message });
  }
  ch.attente_outil_id = null;
  // Chaque nouvelle demande du créateur reçoit son propre budget (après une étape finie, une erreur ou un arrêt).
  if (ch.resultat || ch.statut === "erreur" || ch.statut === "arrete") {
    ch.debut_demande_usd = ch.usage.cout_usd;
    ch.plafond_usd = Math.max(ch.plafond_usd, ch.usage.cout_usd + PLAFOND_PAR_DEFAUT_USD);
  }
  // Si le dernier message est déjà de l'utilisateur (ex. chantier arrêté pendant des outils), on y ajoute.
  const dernier = ch.historique.at(-1);
  if (dernier?.role === "user" && Array.isArray(dernier.content)) {
    (dernier.content as BetaContentBlockParam[]).push(...contenu);
  } else {
    ch.historique.push({ role: "user", content: contenu });
  }
  ch.resultat = null;
  ch.statut = "en_cours";
  noter(ch, "info", `Toi : ${message}`);
}

export function augmenterPlafond(ch: Chantier, montant = PLAFOND_PAR_DEFAUT_USD) {
  if (ch.statut !== "plafond") throw new ErreurOutil("Le plafond n'est pas atteint.");
  ch.plafond_usd = ch.usage.cout_usd + montant;
  ch.statut = "en_cours";
  noter(ch, "info", `Plafond monté à ${ch.plafond_usd.toFixed(2)} $ US.`);
}

const AVEC_REPLI = new Set(["claude-opus-5-5", "claude-sonnet-5-5", "claude-fable-5-2"]);
export const RELECTEUR_PAR_DEFAUT = "claude-sonnet-5-5";

function texteDe(m: BetaMessageParam | undefined): string {
  if (!m) return "";
  if (typeof m.content === "string") return m.content;
  return (m.content ?? []).map((b) => (b.type === "text" ? b.text : "")).join("\n");
}

/** Les dernières captures que le constructeur a vues (dans les résultats d'outils). */
function dernieresCaptures(ch: Chantier, combien: number): { type: "image"; source: { type: "base64"; media_type: "image/png"; data: string } }[] {
  const images: any[] = [];
  for (let i = ch.historique.length - 1; i >= 0 && images.length < combien; i--) {
    const m = ch.historique[i];
    if (m.role !== "user" || typeof m.content === "string") continue;
    for (const b of [...m.content].reverse()) {
      if (b.type !== "tool_result" || !Array.isArray(b.content)) continue;
      for (const c of [...b.content].reverse()) {
        if (c.type === "image" && c.source.type === "base64" && images.length < combien) images.push({ type: "image", source: c.source });
      }
    }
  }
  return images.reverse();
}

/**
 * Le 2e vérificateur : un autre Claude (moins cher) relit l'étape avant qu'elle soit déclarée finie,
 * avec l'objectif, les vérifications, le résumé et les dernières captures. Il ne voit pas le raisonnement du constructeur.
 * Renvoie les problèmes trouvés (vide = OK). En cas de panne, on ne bloque pas.
 */
export async function relire(
  client: ClientClaude,
  ch: Chantier,
  modele: string,
  fin: { resume: string; a_tester: string; verifications: Verification[] },
): Promise<string[]> {
  const objectif = texteDe(ch.historique[0]).slice(0, 4000);
  const captures = dernieresCaptures(ch, 2);
  const premier = ch.historique[0];
  const cible = premier && Array.isArray(premier.content) ? premier.content.find((b) => b.type === "image") : undefined;
  const demande =
    `Tu es le 2e vérificateur de Navigx. Un autre Claude dit avoir fini une étape d'un jeu vidéo 3D. Sois sévère mais juste : ` +
    `cherche seulement ce qui est clairement faux, manquant ou cassé par rapport à l'objectif. Ne demande pas d'améliorations en plus.\n\n` +
    `OBJECTIF DE L'ÉTAPE :\n${objectif}\n\n` +
    `CE QU'IL DIT AVOIR FAIT :\n${fin.resume}\n\nÀ ESSAYER PAR LE CRÉATEUR : ${fin.a_tester}\n\n` +
    `SES VÉRIFICATIONS :\n${fin.verifications.map((v) => `- ${v.question} → ${v.reponse} (preuve : ${v.preuve})`).join("\n") || "(aucune)"}\n\n` +
    (cible ? `La 1re image jointe est l'IMAGE CIBLE (le look visé par le créateur).\n` : "") +
    (captures.length ? `Les ${captures.length} dernières captures du jeu sont jointes.\n\n` : `Aucune capture du jeu n'a été prise : c'est un problème si l'étape touche ce qu'on voit.\n\n`) +
    `Réponds SEULEMENT avec ce JSON : {"fini": true ou false, "problemes": ["phrase courte", ...]}. ` +
    `Mets fini à false seulement si un problème est sûr (preuve manquante ou fausse, capture qui contredit, morceau de l'objectif oublié).`;
  try {
    const r = await client.beta.messages.create({
      model: modele,
      max_tokens: 1500,
      messages: [{ role: "user", content: [...(cible ? [cible as any] : []), ...captures, { type: "text", text: demande }] }],
    });
    ch.usage = ajouterUsage(ch.usage, modele, r.usage);
    const texte = r.content.map((b: any) => (b.type === "text" ? b.text : "")).join("");
    const json = texte.match(/\{[\s\S]*\}/);
    if (!json) return [];
    const avis = JSON.parse(json[0]) as { fini?: boolean; problemes?: unknown };
    if (avis.fini !== false) return [];
    const problemes = Array.isArray(avis.problemes) ? avis.problemes.map(String).filter((p) => p.trim()) : [];
    return problemes.length ? problemes.slice(0, 5) : ["Le 2e vérificateur n'est pas convaincu que l'étape est finie."];
  } catch {
    return [];
  }
}

/**
 * Fait travailler Claude jusqu'à ce qu'il ait besoin du créateur, atteigne le plafond, ou soit arrêté.
 * `sauver` est appelé après chaque action, pour que la page voie le progrès en direct.
 */
export async function avancer(
  client: ClientClaude,
  ch: Chantier,
  ctx: Contexte,
  reglages: Reglages,
  sauver: () => Promise<void>,
  doitArreter: () => boolean,
  /** Garde une capture pour que le créateur la voie ; renvoie son adresse dans la page. */
  garderImage?: (png: Buffer) => Promise<string>,
  /** Le moteur (Unity par défaut). Avec un autre moteur, ctx n'est pas utilisé. */
  moteur: Moteur = moteurUnity(ctx),
): Promise<void> {
  const repli = AVEC_REPLI.has(reglages.modele)
    ? { betas: ["server-side-fallback-2026-07-01"], fallbacks: "default" as const }
    : {};

  for (let appels = 0; appels < MAX_APPELS_PAR_ELAN; appels++) {
    if (doitArreter()) {
      ch.statut = "arrete";
      noter(ch, "info", "Arrêté à ta demande. Écris un message pour repartir.");
      return sauver();
    }
    if (ch.usage.cout_usd >= ch.plafond_usd) {
      ch.statut = "plafond";
      noter(ch, "info", `Plafond de ${ch.plafond_usd.toFixed(2)} $ US atteint. Navigx attend ta permission pour continuer.`);
      return sauver();
    }

    const reponse = await client.beta.messages.create({
      model: reglages.modele,
      max_tokens: 16000,
      ...repli,
      cache_control: { type: "ephemeral" },
      system: [{ type: "text", text: moteur.consignes, cache_control: { type: "ephemeral" } }],
      tools: moteur.outils,
      output_config: { effort: reglages.effort },
      messages: ch.historique,
    });
    ch.usage = ajouterUsage(ch.usage, reglages.modele, reponse.usage);
    ch.historique.push({ role: "assistant", content: reponse.content as BetaContentBlockParam[] });

    for (const bloc of reponse.content) {
      if (bloc.type === "text" && bloc.text.trim()) noter(ch, "claude", bloc.text.trim());
    }

    if (reponse.stop_reason === "refusal") {
      ch.statut = "erreur";
      noter(ch, "erreur", "Claude a refusé de continuer. Reformule ta demande.");
      return sauver();
    }

    const appelsOutils = reponse.content.filter((b) => b.type === "tool_use");
    if (appelsOutils.length === 0) {
      // Claude parle au créateur (question ou explication) : on attend sa réponse.
      ch.statut = "attente_ado";
      return sauver();
    }

    const resultats: BetaToolResultBlockParam[] = [];
    let termine: { id: string; resume: string; a_tester: string; verifications: Verification[] } | null = null;
    for (const appel of appelsOutils) {
      const nom = appel.name;
      const entree = (appel.input ?? {}) as Record<string, unknown>;
      if (reponse.stop_reason === "max_tokens") {
        resultats.push({ type: "tool_result", tool_use_id: appel.id, is_error: true, content: "Ta réponse a été coupée (trop longue). Écris des fichiers plus courts et recommence." });
        continue;
      }
      if (nom === "etape_terminee") {
        const ok = Entrees.etape_terminee.safeParse(entree);
        if (ok.success) {
          termine = { id: appel.id, ...ok.data };
          continue;
        }
      }
      if (!moteur.connait(nom)) {
        resultats.push({ type: "tool_result", tool_use_id: appel.id, is_error: true, content: `Outil inconnu ou mal rempli : ${nom}` });
        continue;
      }
      noter(ch, "outil", resumeOutil(nom, entree));
      try {
        const r = await moteur.executer(nom, entree);
        if (r.imagePng) {
          resultats.push({
            type: "tool_result",
            tool_use_id: appel.id,
            content: [
              { type: "text", text: r.texte },
              { type: "image", source: { type: "base64", media_type: "image/png", data: r.imagePng.toString("base64") } },
            ],
          });
          if (garderImage) noter(ch, "image", await garderImage(r.imagePng));
        } else {
          resultats.push({ type: "tool_result", tool_use_id: appel.id, content: r.texte });
        }
      } catch (e) {
        const message = e instanceof Error ? e.message : String(e);
        resultats.push({ type: "tool_result", tool_use_id: appel.id, is_error: true, content: message });
      }
      await sauver();
    }

    if (termine && resultats.length === 0) {
      const non = termine.verifications.filter((v) => v.reponse === "non");
      if (non.length && (ch.refus_verifs ?? 0) < 2) {
        ch.refus_verifs = (ch.refus_verifs ?? 0) + 1;
        noter(ch, "info", `Navigx corrige d'abord : ${non.map((v) => v.question).join(" ; ")}`);
        resultats.push({
          type: "tool_result",
          tool_use_id: termine.id,
          is_error: true,
          content: `Ces vérifications répondent non : ${non.map((v) => `« ${v.question} »`).join(", ")}. Corrige-les, revérifie avec jouer, puis rappelle etape_terminee. Si c'est vraiment impossible, explique pourquoi au créateur dans a_tester.`,
        });
        termine = null;
      }
    }
    const relecteur = reglages.relecteur === undefined ? RELECTEUR_PAR_DEFAUT : reglages.relecteur;
    if (termine && resultats.length === 0 && relecteur && (ch.refus_relecture ?? 0) < 2) {
      const problemes = await relire(client, ch, relecteur, termine);
      if (problemes.length) {
        ch.refus_relecture = (ch.refus_relecture ?? 0) + 1;
        noter(ch, "info", `Le 2e vérificateur a trouvé : ${problemes.join(" ; ")}`);
        resultats.push({
          type: "tool_result",
          tool_use_id: termine.id,
          is_error: true,
          content: `Un 2e vérificateur a relu ton étape et a trouvé ces problèmes :\n${problemes.map((p) => `- ${p}`).join("\n")}\nRegarde s'ils sont vrais (avec jouer et une capture), corrige ce qui l'est, puis rappelle etape_terminee. S'il se trompe, explique pourquoi dans les preuves.`,
        });
        termine = null;
      }
    }
    if (termine) {
      if (resultats.length === 0) {
        // Étape finie : on attend que le créateur joue. Sa réponse ira à cet appel.
        ch.attente_outil_id = termine.id;
        ch.resultat = { resume: termine.resume, a_tester: termine.a_tester, verifications: termine.verifications };
        ch.refus_verifs = 0;
        ch.refus_relecture = 0;
        ch.statut = "attente_ado";
        const liste = termine.verifications.map((v) => `${v.reponse === "oui" ? "✓" : "✗"} ${v.question}`).join("\n");
        noter(ch, "fini", `${termine.resume}${liste ? `\n\nVérifié par Navigx :\n${liste}` : ""}\n\nÀ essayer : ${termine.a_tester}`);
        noter(ch, "info", `Coût de cette demande : ${(ch.usage.cout_usd - (ch.debut_demande_usd ?? 0)).toFixed(2)} $ US.`);
        return sauver();
      }
      // Claude a déclaré fini en même temps que d'autres actions : on lui demande de revérifier.
      resultats.push({ type: "tool_result", tool_use_id: termine.id, is_error: true, content: "Vérifie d'abord le résultat de tes autres actions, puis rappelle etape_terminee." });
    }
    ch.historique.push({ role: "user", content: resultats });
    await sauver();
  }
  ch.statut = "attente_ado";
  noter(ch, "info", "Navigx a fait beaucoup d'actions d'affilée et prend une pause. Écris « continue » pour repartir.");
  return sauver();
}
