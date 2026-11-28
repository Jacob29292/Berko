// Prépare le projet Unity du jeu : le crée s'il n'existe pas, ajoute le paquet Pipeline
// (qui permet de piloter l'éditeur), ouvre l'éditeur et attend qu'il réponde.
// Commandes vérifiées sur le PC de Jacob le 28 nov. 2026 (outil Unity 1.0.0-beta.13, Unity 6000.5.10f1).
import { existsSync } from "node:fs";
import path from "node:path";
import type { Lanceur } from "./outils.js";

export interface OptionsProjet {
  lanceur: Lanceur;
  executableUnity: string;
  dossierJeux: string;
  versionEditeur: string;
  noter: (texte: string) => Promise<void> | void;
  attendre?: (ms: number) => Promise<void>;
}

/** Un nom de dossier sûr à partir du titre du jeu. */
export function nomDeProjet(titre: string | null | undefined): string {
  const sansAccents = (titre ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "");
  const nom = sansAccents.replace(/[^A-Za-z0-9]+/g, " ").trim().split(/\s+/).filter(Boolean)
    .map((m) => m[0].toUpperCase() + m.slice(1)).join("");
  return nom.slice(0, 40) || "MonJeu";
}

const pause = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));

export async function editeurRepond(o: OptionsProjet, racine: string): Promise<boolean> {
  const { code, sortie } = await o.lanceur.lancer(
    o.executableUnity,
    ["command", "--project-path", racine, "eval", "return 1;", "--no-banner"],
    { cwd: racine, delaiMs: 30_000 },
  );
  return code === 0 && !/erreur|error/i.test(sortie.split("\n")[0] ?? "");
}

export async function preparerProjet(o: OptionsProjet, titre: string | null | undefined): Promise<string> {
  const attendre = o.attendre ?? pause;
  const nom = nomDeProjet(titre);
  const racine = path.join(o.dossierJeux, nom);

  if (!existsSync(path.join(racine, "ProjectSettings", "ProjectVersion.txt"))) {
    await o.noter(`Création du projet Unity ${nom} (environ 1 à 2 minutes)…`);
    const r = await o.lanceur.lancer(
      o.executableUnity,
      ["projects", "new", nom, "--path", o.dossierJeux, "--editor-version", o.versionEditeur,
        "--template", "com.unity.template.urp-blank", "--non-interactive", "--no-banner"],
      { cwd: o.dossierJeux, delaiMs: 15 * 60_000 },
    );
    if (r.code !== 0) throw new Error(`La création du projet a échoué :\n${r.sortie.slice(-2000)}`);
  }

  // Le paquet Pipeline permet à Navigx de piloter l'éditeur. L'ajouter deux fois ne fait rien.
  const p = await o.lanceur.lancer(
    o.executableUnity,
    ["pipeline", "install", "--project-path", racine, "--no-banner"],
    { cwd: racine, delaiMs: 120_000 },
  );
  if (p.code !== 0) throw new Error(`L'ajout du paquet Pipeline a échoué :\n${p.sortie.slice(-2000)}`);

  if (await editeurRepond(o, racine)) return racine;

  await o.noter("Ouverture de Unity. La première fois, il importe tout : ça peut prendre plusieurs minutes.");
  const ouvrir = await o.lanceur.lancer(
    o.executableUnity,
    ["open", racine, "--editor-version", o.versionEditeur, "--no-banner"],
    { cwd: racine, delaiMs: 120_000 },
  );
  if (ouvrir.code !== 0) throw new Error(`Unity n'a pas pu s'ouvrir :\n${ouvrir.sortie.slice(-2000)}`);

  // Note : `unity status --until-ready` ne fonctionne pas sur ce PC ; on essaie plutôt une commande.
  for (let essai = 0; essai < 90; essai++) {
    await attendre(10_000);
    if (await editeurRepond(o, racine)) {
      await o.noter("Unity est prêt.");
      return racine;
    }
    if (essai === 30) await o.noter("Unity importe encore… Si une fenêtre Unity attend un clic, clique dessus.");
  }
  throw new Error("Unity ne répond pas après 15 minutes. Regarde si une fenêtre Unity affiche une erreur ou un « mode sans échec ».");
}
