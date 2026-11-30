// Essai Godot : fait bâtir un jeu déjà planifié dans Navigx, de zéro, dans Godot 4.7,
// étape par étape, sans le créateur (les questions reçoivent une réponse automatique), et mesure
// le temps, le coût et les erreurs pour comparer avec Unity.
// Utilisation : npm run essai-godot -- <id de la partie> [première étape] [dernière étape]
import { existsSync } from "node:fs";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import Anthropic from "@anthropic-ai/sdk";
import { type Partie, REGLAGES_PAR_DEFAUT, type Reglages, lireImageChoisie } from "../cerveau/index.js";
import { type Chantier, type Moteur, ajouterMessageAdo, avancer, nouveauChantier } from "../mains/unity/chantier.js";
import { type Contexte, lanceurReel } from "../mains/unity/outils.js";
import { CONSIGNES_GODOT } from "../mains/godot/consignes.js";
import { type ContexteGodot, Entrees, OUTILS, executerOutil, type NomOutilGodot } from "../mains/godot/outils.js";
import { preparerProjetGodot } from "../mains/godot/projet.js";

const RACINE = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const PLAFOND_ETAPE_USD = 8;
/** Plafond de tout l'essai (NAVIGX_ESSAI_MAX_USD pour le changer). */
const PLAFOND_TOTAL_USD = Number(process.env.NAVIGX_ESSAI_MAX_USD) || 15;
const REPONSE_AUTO =
  "Le créateur n'est pas disponible pendant cet essai. Choisis l'option la plus simple et la plus fidèle au plan, dis-la en une phrase, et continue sans attendre.";

function moteurGodot(ctx: ContexteGodot): Moteur {
  return {
    nom: "Godot",
    consignes: CONSIGNES_GODOT,
    outils: OUTILS,
    connait: (nom) => nom in Entrees && nom !== "etape_terminee",
    executer: (nom, entree) => executerOutil(ctx, nom as Exclude<NomOutilGodot, "etape_terminee">, entree),
  };
}

/** Compte les outils qui ont échoué et les vérifications avec erreurs dans l'historique. */
function compterErreurs(ch: Chantier) {
  let outilsEchoues = 0;
  let verificationsAvecErreurs = 0;
  for (const m of ch.historique) {
    if (m.role !== "user" || !Array.isArray(m.content)) continue;
    for (const b of m.content as { type: string; is_error?: boolean; content?: unknown }[]) {
      if (b.type !== "tool_result") continue;
      if (b.is_error) outilsEchoues++;
      const texte = typeof b.content === "string" ? b.content : JSON.stringify(b.content ?? "");
      if (/Erreurs à corriger|Il y a des erreurs/.test(texte)) verificationsAvecErreurs++;
    }
  }
  return { outilsEchoues, verificationsAvecErreurs };
}

async function main() {
  try {
    process.loadEnvFile(path.join(RACINE, ".env"));
  } catch {
    // Pas de .env : variables déjà définies.
  }
  const [id, debutTxt, finTxt] = process.argv.slice(2);
  if (!id) throw new Error("Donne l'identifiant de la partie : npm run essai-godot -- <id> [première étape] [dernière étape]");
  const cle = process.env.ANTHROPIC_API_KEY?.trim();
  if (!cle) throw new Error("Il manque ANTHROPIC_API_KEY dans .env.");
  const client = new Anthropic({ apiKey: cle });
  const reglages: Reglages = {
    modele: process.env.NAVIGX_MODELE?.trim() || REGLAGES_PAR_DEFAUT.modele,
    effort: (process.env.NAVIGX_EFFORT?.trim() as Reglages["effort"]) || REGLAGES_PAR_DEFAUT.effort,
  };
  const accueil = process.env.USERPROFILE || process.env.HOME || RACINE;
  const executableGodot = process.env.NAVIGX_GODOT?.trim() || path.join(accueil, "godot", "Godot_v4.7.2-stable_win64_console.exe");
  if (!existsSync(executableGodot)) throw new Error(`Godot introuvable : ${executableGodot}`);
  const dossierParties = path.join(RACINE, "parties");
  const partie = JSON.parse(await readFile(path.join(dossierParties, `${id}.json`), "utf8")) as Partie;
  const plan = partie.fiche.plan ?? [];
  if (!plan.length) throw new Error("Cette partie n'a pas encore de plan.");
  const debut = Number(debutTxt) || plan[0].numero;
  const fin = Number(finTxt) || plan[plan.length - 1].numero;

  const t0 = Date.now();
  const racine = await preparerProjetGodot(
    { lanceur: lanceurReel, executableGodot, dossierJeux: process.env.NAVIGX_DOSSIER_JEUX?.trim() || path.join(accueil, "navigx-jeux"), noter: (t) => console.log(`· ${t}`), suffixe: "-Godot" },
    partie.fiche.concept?.titre,
    partie.fiche.style ?? null,
  );
  const ctx: ContexteGodot = { racine, executableGodot, lanceur: lanceurReel, bibliotheque: process.env.NAVIGX_BIBLIOTHEQUE?.trim() || path.join(accueil, "navigx-bibliotheque") };
  const dossierCaptures = path.join(dossierParties, "captures", `${id}-godot`);
  await mkdir(dossierCaptures, { recursive: true });
  let nCapture = 0;

  const rapport: { etape: number; titre: string; statut: string; cout_usd: number; minutes: number; outils_echoues: number; verifications_avec_erreurs: number; questions: number; resume: string }[] = [];
  for (const e of plan.filter((x) => x.numero >= debut && x.numero <= fin)) {
    const deja = rapport.reduce((s, r) => s + r.cout_usd, 0);
    if (deja >= PLAFOND_TOTAL_USD - 0.5) {
      console.log(`Arrêt : le plafond de l'essai (${PLAFOND_TOTAL_USD} $ US) est atteint.`);
      break;
    }
    const te = Date.now();
    const ch = nouveauChantier(partie, e.numero, racine, "godot", await lireImageChoisie(dossierParties, partie));
    ch.plafond_usd = Math.min(PLAFOND_ETAPE_USD, PLAFOND_TOTAL_USD - deja);
    const fichier = path.join(dossierParties, `${id}.godot-${e.numero}.chantier.json`);
    let vu = 0;
    const sauver = async () => {
      for (const l of ch.journal.slice(vu)) console.log(`[${l.type}] ${l.texte}`);
      vu = ch.journal.length;
      await writeFile(fichier, JSON.stringify(ch), "utf8");
    };
    console.log(`\n=== Étape ${e.numero} : ${e.titre} ===`);
    let questions = 0;
    for (;;) {
      await avancer(client, ch, {} as Contexte, reglages, sauver, () => false, async (png) => {
        nCapture++;
        const f = path.join(dossierCaptures, `${nCapture}.png`);
        await writeFile(f, png);
        return f;
      }, moteurGodot(ctx));
      if (ch.statut === "attente_ado" && !ch.resultat && questions < 4) {
        questions++;
        ajouterMessageAdo(ch, REPONSE_AUTO);
        continue;
      }
      break;
    }
    const err = compterErreurs(ch);
    rapport.push({
      etape: e.numero,
      titre: e.titre,
      statut: ch.resultat ? "terminée" : ch.statut,
      cout_usd: Number(ch.usage.cout_usd.toFixed(2)),
      minutes: Number(((Date.now() - te) / 60000).toFixed(1)),
      outils_echoues: err.outilsEchoues,
      verifications_avec_erreurs: err.verificationsAvecErreurs,
      questions,
      resume: ch.resultat?.resume ?? "",
    });
    await writeFile(path.join(dossierParties, `essai-godot-${id}.json`), JSON.stringify({ racine, modele: reglages.modele, rapport }, null, 2), "utf8");
    if (!ch.resultat) {
      console.log(`Arrêt : l'étape ${e.numero} n'est pas finie (${ch.statut}).`);
      break;
    }
  }
  const total = rapport.reduce((s, r) => s + r.cout_usd, 0);
  console.log(`\n=== Fini en ${((Date.now() - t0) / 60000).toFixed(1)} min, ${total.toFixed(2)} $ US ===`);
  console.table(rapport.map(({ resume: _r, ...x }) => x));
  console.log(`Projet : ${racine}\nCaptures : ${dossierCaptures}`);
}

main().catch((e) => {
  console.error(e instanceof Error ? e.message : e);
  process.exit(1);
});
