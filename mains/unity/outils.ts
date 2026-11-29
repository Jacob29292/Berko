// Les « mains » Unity : les outils que Claude peut utiliser pour construire le jeu.
// Tout se passe dans le dossier du projet Unity ; rien ne peut en sortir.
import { spawn } from "node:child_process";
import { mkdir, readFile, readdir, stat, writeFile } from "node:fs/promises";
import path from "node:path";
import { z } from "zod";
import type { BetaToolUnion } from "@anthropic-ai/sdk/resources/beta/messages/messages";
import { chercherModeles, importerModele } from "./bibliotheque.js";

/** Lance un programme. Séparé pour pouvoir le remplacer dans les tests. */
export interface Lanceur {
  lancer(programme: string, args: string[], options: { cwd: string; delaiMs: number }): Promise<{ code: number; sortie: string }>;
}

export const lanceurReel: Lanceur = {
  lancer(programme, args, { cwd, delaiMs }) {
    return new Promise((resoudre) => {
      // Pas de shell : les arguments ne peuvent pas lancer d'autres commandes.
      const p = spawn(programme, args, {
        cwd,
        windowsHide: true,
        env: { ...process.env, UNITY_NO_BANNER: "1", UNITY_NO_PAGER: "1", UNITY_NON_INTERACTIVE: "1" },
      });
      let sortie = "";
      const ajouter = (d: Buffer) => {
        sortie += d.toString("utf8");
        if (sortie.length > 200_000) sortie = sortie.slice(-200_000);
      };
      p.stdout.on("data", ajouter);
      p.stderr.on("data", ajouter);
      const minuterie = setTimeout(() => {
        p.kill();
        ajouter(Buffer.from(`\n[Navigx] Arrêté après ${Math.round(delaiMs / 1000)} s.`));
      }, delaiMs);
      p.on("error", (e) => {
        clearTimeout(minuterie);
        resoudre({ code: -1, sortie: `Impossible de lancer ${programme} : ${e.message}` });
      });
      p.on("close", (code) => {
        clearTimeout(minuterie);
        resoudre({ code: code ?? -1, sortie });
      });
    });
  },
};

// Les sous-commandes de l'outil Unity que Claude a le droit d'utiliser.
// (Pas d'installation, de désinstallation, de licence ni de nuage.)
export const COMMANDES_UNITY_PERMISES = new Set(["command", "cmd", "recompile", "test", "pipeline"]);

const DOSSIERS_IGNORES = new Set(["Library", "Temp", "Logs", "obj", "UserSettings", "Build", "Builds", ".git"]);
const MAX_SORTIE = 20_000;

function couper(texte: string): string {
  if (texte.length <= MAX_SORTIE) return texte;
  return `[… début coupé …]\n${texte.slice(-MAX_SORTIE)}`;
}

export const Entrees = {
  lister_fichiers: z.object({ dossier: z.string() }),
  lire_fichier: z.object({ chemin: z.string() }),
  ecrire_fichier: z.object({ chemin: z.string(), contenu: z.string() }),
  unity: z.object({ arguments: z.array(z.string()).min(1) }),
  chercher_commandes: z.object({ mot: z.string() }),
  chercher_modeles: z.object({ mot: z.string() }),
  importer_modele: z.object({ source: z.string(), destination: z.string() }),
  voir_le_jeu: z.object({}),
  attendre: z.object({ secondes: z.number() }),
  etape_terminee: z.object({ resume: z.string(), a_tester: z.string() }),
};
export type NomOutil = keyof typeof Entrees;

export const OUTILS: BetaToolUnion[] = [
  {
    name: "lister_fichiers",
    description: "Liste les fichiers et dossiers d'un dossier du projet Unity (chemin relatif, ex. « Assets » ou « Assets/Scripts »). Les dossiers Library, Temp et Logs sont cachés.",
    input_schema: { type: "object", properties: { dossier: { type: "string" } }, required: ["dossier"], additionalProperties: false },
    strict: true,
  },
  {
    name: "lire_fichier",
    description: "Lit un fichier texte du projet Unity (chemin relatif, ex. « Assets/Scripts/Joueur.cs »).",
    input_schema: { type: "object", properties: { chemin: { type: "string" } }, required: ["chemin"], additionalProperties: false },
    strict: true,
  },
  {
    name: "ecrire_fichier",
    description:
      "Crée ou remplace un fichier texte dans le dossier Assets du projet (scripts C#, fichiers de données). Donne le contenu COMPLET du fichier. Garde chaque fichier sous 400 lignes ; découpe en plusieurs scripts si besoin.",
    input_schema: {
      type: "object",
      properties: { chemin: { type: "string", description: "Chemin relatif qui commence par Assets/" }, contenu: { type: "string" } },
      required: ["chemin", "contenu"],
      additionalProperties: false,
    },
    strict: true,
  },
  {
    name: "unity",
    description:
      "Lance l'outil officiel de Unity (unity.exe) sur l'éditeur ouvert du projet et renvoie sa sortie. Donne les arguments un par un, sans le mot « unity ». " +
      "Le chemin du projet est ajouté tout seul. Sous-commandes permises : command (commandes de l'éditeur), recompile, test, pipeline (seulement « pipeline list »). " +
      "Exemples : [\"recompile\"] ; [\"command\", \"script.recompile_status\"] ; [\"command\", \"console.get\", \"--level\", \"error\", \"--tail\", \"20\"] ; " +
      "[\"command\", \"editor.playmode.start\"] ; [\"command\", \"runtime.status\"] ; [\"command\", \"editor.playmode.stop\"] ; [\"command\", \"eval\", \"return GameObject.Find(\\\"Joueur\\\").transform.position.ToString();\"].",
    input_schema: {
      type: "object",
      properties: { arguments: { type: "array", items: { type: "string" } } },
      required: ["arguments"],
      additionalProperties: false,
    },
    strict: true,
  },
  {
    name: "chercher_commandes",
    description:
      "Cherche parmi les ~180 commandes de l'éditeur Unity celles dont le nom ou la description contient un mot (ex. « playmode », « capture », « component »), avec leurs paramètres. Utilise-le avant une commande dont tu n'es pas sûr du nom : un mauvais nom écrit une erreur dans la console de Unity.",
    input_schema: { type: "object", properties: { mot: { type: "string" } }, required: ["mot"], additionalProperties: false },
    strict: true,
  },
  {
    name: "chercher_modeles",
    description:
      "Cherche dans la bibliothèque Navigx (modèles 3D, animations, textures et sons gratuits à licence connue, déjà sur l'ordinateur). " +
      "Donne « * » pour voir les packs et leur licence, ou des mots anglais (ex. « character », « walk », « house », « box »). Renvoie des chemins à donner à importer_modele. " +
      "C'est la SEULE source d'assets permise : rien d'Internet.",
    input_schema: { type: "object", properties: { mot: { type: "string" } }, required: ["mot"], additionalProperties: false },
    strict: true,
  },
  {
    name: "importer_modele",
    description:
      "Copie un fichier (ou un dossier entier) de la bibliothèque Navigx dans le projet, avec ses textures, et note sa licence dans Assets/NavigxCredits.json et Assets/CREDITS.md. " +
      "N'importe que ce que le jeu utilise. Pour charger un modèle par code au lancement du jeu, mets-le dans un dossier Resources (ex. Assets/<NomDuJeu>/Resources/Modeles).",
    input_schema: {
      type: "object",
      properties: {
        source: { type: "string", description: "Chemin dans la bibliothèque, tel que chercher_modeles le montre" },
        destination: { type: "string", description: "Dossier du projet qui commence par Assets/" },
      },
      required: ["source", "destination"],
      additionalProperties: false,
    },
    strict: true,
  },
  {
    name: "voir_le_jeu",
    description:
      "Prend une capture de la vue du jeu (Game view) et te la montre. Marche en mode jeu et hors mode jeu. L'ado voit aussi la capture. Utilise-la pour vérifier ce que le joueur voit vraiment.",
    input_schema: { type: "object", properties: {}, additionalProperties: false },
    strict: true,
  },
  {
    name: "attendre",
    description: "Attend quelques secondes (1 à 10), par exemple 3 secondes après editor.playmode.start, le temps que Unity recharge.",
    input_schema: { type: "object", properties: { secondes: { type: "number" } }, required: ["secondes"], additionalProperties: false },
    strict: true,
  },
  {
    name: "etape_terminee",
    description:
      "À appeler quand l'étape est construite, que le projet compile sans erreur et que tu as vérifié en mode jeu que ça marche. Explique à l'ado, simplement, ce qui a été fait et quoi tester en jouant.",
    input_schema: {
      type: "object",
      properties: {
        resume: { type: "string", description: "Ce qui a été construit, en 2 à 4 phrases simples" },
        a_tester: { type: "string", description: "Ce que l'ado doit essayer en jouant, et les touches" },
      },
      required: ["resume", "a_tester"],
      additionalProperties: false,
    },
    strict: true,
  },
];

export class ErreurOutil extends Error {}

/** Transforme un chemin donné par Claude en chemin sûr, dans le projet. */
export function cheminSur(racine: string, relatif: string, exigerAssets = false): string {
  const normal = relatif.replace(/\\/g, "/").replace(/^\.\//, "");
  if (path.isAbsolute(normal) || /^[a-zA-Z]:/.test(normal)) throw new ErreurOutil("Donne un chemin relatif au projet.");
  const complet = path.resolve(racine, normal);
  const base = path.resolve(racine);
  if (complet !== base && !complet.startsWith(base + path.sep)) throw new ErreurOutil("Ce chemin sort du projet.");
  if (exigerAssets) {
    const assets = path.join(base, "Assets");
    if (!complet.startsWith(assets + path.sep)) throw new ErreurOutil("On écrit seulement dans le dossier Assets.");
  }
  return complet;
}

export interface Contexte {
  racine: string;
  executableUnity: string;
  lanceur: Lanceur;
  /** Dossier de la bibliothèque Navigx (assets gratuits). */
  bibliotheque?: string;
}

export interface ResultatOutil {
  texte: string;
  /** Image PNG (capture du jeu), à montrer à Claude et à l'ado. */
  imagePng?: Buffer;
}

let catalogue: { racine: string; outils: { name: string; description?: string; group?: string; parameters?: unknown[] }[] } | null = null;

/** Exécute un outil et renvoie le texte à donner à Claude. */
export async function executerOutil(ctx: Contexte, nom: Exclude<NomOutil, "etape_terminee">, entree: unknown): Promise<ResultatOutil> {
  const texte = await executerOutilTexte(ctx, nom, entree);
  return typeof texte === "string" ? { texte } : texte;
}

async function executerOutilTexte(ctx: Contexte, nom: Exclude<NomOutil, "etape_terminee">, entree: unknown): Promise<string | ResultatOutil> {
  switch (nom) {
    case "lister_fichiers": {
      const { dossier } = Entrees.lister_fichiers.parse(entree);
      const complet = cheminSur(ctx.racine, dossier || ".");
      const noms = await readdir(complet, { withFileTypes: true }).catch(() => {
        throw new ErreurOutil(`Dossier introuvable : ${dossier}`);
      });
      const lignes = noms
        .filter((n) => !DOSSIERS_IGNORES.has(n.name) && !n.name.endsWith(".meta"))
        .map((n) => (n.isDirectory() ? `${n.name}/` : n.name))
        .sort();
      return lignes.length ? lignes.join("\n") : "(vide)";
    }
    case "lire_fichier": {
      const { chemin } = Entrees.lire_fichier.parse(entree);
      const complet = cheminSur(ctx.racine, chemin);
      const info = await stat(complet).catch(() => {
        throw new ErreurOutil(`Fichier introuvable : ${chemin}`);
      });
      if (info.size > 300_000) throw new ErreurOutil("Fichier trop gros pour être lu.");
      return couper(await readFile(complet, "utf8"));
    }
    case "ecrire_fichier": {
      const { chemin, contenu } = Entrees.ecrire_fichier.parse(entree);
      const complet = cheminSur(ctx.racine, chemin, true);
      await mkdir(path.dirname(complet), { recursive: true });
      await writeFile(complet, contenu, "utf8");
      return `Écrit : ${chemin} (${contenu.split("\n").length} lignes). Unity doit recompiler : utilise l'outil unity avec ["recompile"] puis vérifie les erreurs.`;
    }
    case "unity": {
      const { arguments: args } = Entrees.unity.parse(entree);
      const a = args[0] === "unity" ? args.slice(1) : [...args];
      const sous = a[0];
      if (!sous || !COMMANDES_UNITY_PERMISES.has(sous)) {
        throw new ErreurOutil(`Sous-commande non permise : ${sous}. Permises : ${[...COMMANDES_UNITY_PERMISES].join(", ")}.`);
      }
      if (sous === "pipeline" && a[1] !== "list") throw new ErreurOutil("Seulement « pipeline list » est permis.");
      const sansProjet = a.filter((x, i) => x !== "--project-path" && a[i - 1] !== "--project-path");
      let finaux: string[];
      if (sous === "command" || sous === "cmd") {
        finaux = ["command", "--project-path", ctx.racine, "--result-only", ...sansProjet.slice(1).filter((x) => x !== "--result-only")];
      } else if (sous === "recompile") {
        finaux = ["recompile", "--project-path", ctx.racine, "--json", ...sansProjet.slice(1).filter((x) => x !== "--json")];
      } else if (sous === "test") {
        finaux = ["test", ctx.racine, ...sansProjet.slice(1)];
      } else {
        finaux = sansProjet;
      }
      const { code, sortie } = await ctx.lanceur.lancer(ctx.executableUnity, finaux, { cwd: ctx.racine, delaiMs: 180_000 });
      return `code de sortie : ${code}\n${couper(sortie.trim()) || "(aucune sortie)"}`;
    }
    case "chercher_commandes": {
      const { mot } = Entrees.chercher_commandes.parse(entree);
      if (!catalogue || catalogue.racine !== ctx.racine) {
        const { code, sortie } = await ctx.lanceur.lancer(ctx.executableUnity, ["list", "--project-path", ctx.racine, "--json"], { cwd: ctx.racine, delaiMs: 60_000 });
        if (code !== 0) throw new ErreurOutil(`Impossible de lire la liste des commandes :\n${couper(sortie)}`);
        try {
          const doc = JSON.parse(sortie);
          const outils = doc?.data?.tools ?? doc?.tools ?? [];
          catalogue = { racine: ctx.racine, outils };
        } catch {
          throw new ErreurOutil(`Réponse inattendue de « unity list » :\n${couper(sortie)}`);
        }
      }
      const m = mot.toLowerCase();
      const trouves = catalogue.outils.filter((o) =>
        `${o.group ?? ""}.${o.name} ${o.description ?? ""}`.toLowerCase().includes(m),
      );
      if (!trouves.length) return `Aucune commande ne contient « ${mot} ».`;
      return couper(trouves.slice(0, 25).map((o) =>
        `${o.group ? `${o.group}.` : ""}${o.name} : ${o.description ?? ""}\n  paramètres : ${JSON.stringify(o.parameters ?? [])}`,
      ).join("\n"));
    }
    case "chercher_modeles": {
      const { mot } = Entrees.chercher_modeles.parse(entree);
      if (!ctx.bibliotheque) throw new ErreurOutil("Pas de bibliothèque Navigx sur cet ordinateur.");
      return couper(await chercherModeles(ctx.bibliotheque, mot));
    }
    case "importer_modele": {
      const { source, destination } = Entrees.importer_modele.parse(entree);
      if (!ctx.bibliotheque) throw new ErreurOutil("Pas de bibliothèque Navigx sur cet ordinateur.");
      return importerModele(ctx.racine, ctx.bibliotheque, source, destination);
    }
    case "voir_le_jeu": {
      const fichier = path.join(ctx.racine, "Temp", "navigx-capture.png");
      await mkdir(path.dirname(fichier), { recursive: true });
      const { code, sortie } = await ctx.lanceur.lancer(
        ctx.executableUnity,
        ["command", "--project-path", ctx.racine, "--result-only", "capture.game_view", "--output-path", fichier, "--width", "960", "--height", "540"],
        { cwd: ctx.racine, delaiMs: 60_000 },
      );
      if (code !== 0 || /"success"\s*:\s*false/.test(sortie)) throw new ErreurOutil(`La capture a échoué :\n${couper(sortie)}`);
      const image = await readFile(fichier).catch(() => {
        throw new ErreurOutil(`La capture n'a pas créé d'image :\n${couper(sortie)}`);
      });
      return { texte: "Voici la vue du jeu en ce moment.", imagePng: image };
    }
    case "attendre": {
      const { secondes } = Entrees.attendre.parse(entree);
      const s2 = Math.min(10, Math.max(1, secondes));
      await new Promise((r) => setTimeout(r, s2 * 1000));
      return `Attendu ${s2} s.`;
    }
  }
}
