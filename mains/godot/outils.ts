// Les « mains » Godot : les outils que Claude peut utiliser pour construire le jeu dans Godot 4.7.
// Tout se passe dans le dossier du projet ; rien ne peut en sortir. Godot est lancé sans shell,
// avec des arguments fixes : Claude ne peut pas choisir d'autres commandes.
import { existsSync } from "node:fs";
import { mkdir, readFile, readdir, rm, stat, writeFile } from "node:fs/promises";
import path from "node:path";
import { z } from "zod";
import type { BetaToolUnion } from "@anthropic-ai/sdk/resources/beta/messages/messages";
import { chercherModeles, importerModele } from "../unity/bibliotheque.js";
import { verifierCarte } from "../unity/carte.js";
import { ErreurOutil, type Lanceur, Verification, cheminSur } from "../unity/outils.js";
import { verifierStyle } from "../unity/style.js";
import { deposerKitGodot, importer } from "./projet.js";

/** Où s'ouvrent les fenêtres de test (NAVIGX_GODOT_POSITION ou NAVIGX_GODOT_ECRAN), pour ne pas déranger la personne. */
function ecranDesTests(): string[] {
  // NAVIGX_GODOT_POSITION=X,Y (coin de la fenêtre sur l'autre écran) passe avant NAVIGX_GODOT_ECRAN : plus sûr sous Windows.
  const p = process.env.NAVIGX_GODOT_POSITION?.trim();
  if (p && /^-?\d+,-?\d+$/.test(p)) return ["--position", p];
  const e = process.env.NAVIGX_GODOT_ECRAN?.trim();
  return e && /^\d+$/.test(e) ? ["--screen", e] : [];
}

export interface ContexteGodot {
  racine: string;
  executableGodot: string;
  lanceur: Lanceur;
  bibliotheque?: string;
}

export interface ResultatOutil {
  texte: string;
  imagePng?: Buffer;
}

const MAX_SORTIE = 20_000;
const DOSSIERS_IGNORES = new Set([".godot", "web", ".git"]);
const EXTENSIONS_ECRITES = new Set([".gd", ".tscn", ".tres", ".json", ".gdshader", ".txt", ".md", ".cfg"]);
const EXTENSIONS_MODELES = new Set([".fbx", ".glb", ".gltf", ".obj", ".tscn", ".scn"]);

function couper(texte: string): string {
  if (texte.length <= MAX_SORTIE) return texte;
  return `[… début coupé …]\n${texte.slice(-MAX_SORTIE)}`;
}

/** Enlève les couleurs du terminal et les lignes sans intérêt (son, synchro écran, repli de la carte graphique). */
export function nettoyerSortie(sortie: string): string {
  const bruit = /ALSA|audio driver|dummy driver|V-Sync|vsync|init_output_device|Condition "status < 0"|Vulkan|switching to OpenGL|Screen-space AA is only available/i;
  const lignes = sortie.replace(/\x1b\[[0-9;]*m/g, "").split(/\r?\n/);
  const gardees: string[] = [];
  let apresBruit = false;
  for (const l of lignes) {
    if (!l.trim() || /^\[\s*\d+%\s*\]/.test(l)) continue; // vides et barres de progression de l'import
    if (bruit.test(l)) {
      apresBruit = true;
      continue;
    }
    // Les lignes « at: … » et l'erreur générique qui suivent un message sans intérêt.
    if (apresBruit && (/^\s+at: /.test(l) || /Condition "err != OK" is true/.test(l))) continue;
    apresBruit = false;
    gardees.push(l);
  }
  return gardees.join("\n");
}

/** Vrai si la sortie de Godot contient une erreur de script ou du moteur. */
export function aDesErreurs(sortie: string): boolean {
  return /SCRIPT ERROR|^ERROR:|USER ERROR|NAVIGX: script en erreur|Parse Error|Failed to load script|Invalid call|Invalid access|Invalid get index|Invalid set index/m.test(nettoyerSortie(sortie));
}

export const Entrees = {
  lister_fichiers: z.object({ dossier: z.string() }),
  lire_fichier: z.object({ chemin: z.string() }),
  ecrire_fichier: z.object({ chemin: z.string(), contenu: z.string() }),
  verifier: z.object({}),
  jouer: z.object({ secondes: z.number(), touches: z.string() }),
  vue_de_haut: z.object({}),
  voir_modele: z.object({ ressource: z.string() }),
  chercher_modeles: z.object({ mot: z.string() }),
  importer_modele: z.object({ source: z.string(), destination: z.string() }),
  ecrire_carte: z.object({ nom: z.string(), carte_json: z.string() }),
  ecrire_style: z.object({ style_json: z.string() }),
  etape_terminee: z.object({ resume: z.string(), a_tester: z.string(), verifications: z.array(Verification).default([]) }),
};
export type NomOutilGodot = keyof typeof Entrees;

const sansParam = { type: "object" as const, properties: {}, additionalProperties: false };

export const OUTILS: BetaToolUnion[] = [
  {
    name: "lister_fichiers",
    description: "Liste les fichiers et dossiers d'un dossier du projet Godot (chemin relatif, ex. « . », « scripts » ou « modeles »). Les dossiers .godot et web sont cachés.",
    input_schema: { type: "object", properties: { dossier: { type: "string" } }, required: ["dossier"], additionalProperties: false },
    strict: true,
  },
  {
    name: "lire_fichier",
    description: "Lit un fichier texte du projet (ex. « main.gd », « scenes/joueur.tscn », « navigx/navigx_ui.gd » pour voir l'API du kit).",
    input_schema: { type: "object", properties: { chemin: { type: "string" } }, required: ["chemin"], additionalProperties: false },
    strict: true,
  },
  {
    name: "ecrire_fichier",
    description:
      "Crée ou remplace un fichier texte du jeu (.gd, .tscn, .tres, .json, .gdshader). Donne le contenu COMPLET. Garde chaque script sous 400 lignes. " +
      "Interdit : project.godot, export_presets.cfg, le dossier navigx/ (kit Navigx) et .godot/. La scène de départ est main.tscn (script main.gd) : garde ce nom.",
    input_schema: {
      type: "object",
      properties: { chemin: { type: "string", description: "Chemin relatif au projet, ex. « scripts/joueur.gd »" }, contenu: { type: "string" } },
      required: ["chemin", "contenu"],
      additionalProperties: false,
    },
    strict: true,
  },
  {
    name: "verifier",
    description:
      "Fait importer les fichiers par Godot (modèles, scripts), vérifie tous les scripts modifiés, puis lance le jeu sans fenêtre pendant 2 secondes. " +
      "Renvoie les erreurs (fichier et ligne) ou « Aucune erreur ». À lancer après chaque série de fichiers écrits.",
    input_schema: sansParam,
    strict: true,
  },
  {
    name: "jouer",
    description:
      "Lance le vrai jeu dans une fenêtre, appuie sur les touches demandées, et prend une capture après `secondes` (1 à 30). Renvoie la capture, ce que le jeu a affiché avec print(), et les erreurs. " +
      "Le créateur voit aussi la capture. touches : JSON, par ex. [{\"t\": 0.5, \"clic\": true}, {\"t\": 1, \"touche\": \"W\", \"duree\": 2}, {\"t\": 3.5, \"touche\": \"Space\"}] (t = moment en secondes ; noms de touches Godot : W, A, S, D, Space, Shift, E, Escape, Up…), ou [] pour aucune. " +
      "La touche Enter (ou Space) passe l'écran titre du kit, comme le bouton Jouer.",
    input_schema: {
      type: "object",
      properties: { secondes: { type: "number" }, touches: { type: "string", description: "Liste JSON des touches à appuyer, ou []" } },
      required: ["secondes", "touches"],
      additionalProperties: false,
    },
    strict: true,
  },
  {
    name: "vue_de_haut",
    description: "Photo de toute la carte vue du ciel, le Nord en haut (le jeu doit appeler NavigxCarte.construire au démarrage). Compare-la avec l'aperçu de ecrire_carte.",
    input_schema: sansParam,
    strict: true,
  },
  {
    name: "voir_modele",
    description:
      "Montre un modèle de tous les côtés (4 vues : depuis +Z, +X, -Z, -X, de gauche à droite) et donne sa vraie taille, pour savoir où est son devant (porte, visage) avant de le mettre dans une carte.",
    input_schema: {
      type: "object",
      properties: { ressource: { type: "string", description: "Chemin du fichier dans le projet, ex. « modeles/village/House_1.fbx »" } },
      required: ["ressource"],
      additionalProperties: false,
    },
    strict: true,
  },
  {
    name: "chercher_modeles",
    description:
      "Cherche dans la bibliothèque Navigx (modèles 3D, animations, textures et sons gratuits à licence connue, déjà sur l'ordinateur). " +
      "Donne « * » pour voir les packs et leur licence, ou des mots anglais (ex. « character », « house », « tree »). C'est la SEULE source d'assets permise : rien d'Internet.",
    input_schema: { type: "object", properties: { mot: { type: "string" } }, required: ["mot"], additionalProperties: false },
    strict: true,
  },
  {
    name: "importer_modele",
    description:
      "Copie un fichier (ou un dossier) de la bibliothèque dans le projet, avec ses textures, et note sa licence dans NavigxCredits.json et CREDITS.md. " +
      "N'importe que ce que le jeu utilise. Destination : un dossier du jeu, ex. « modeles/village ». Lance verifier ensuite pour que Godot l'importe.",
    input_schema: {
      type: "object",
      properties: { source: { type: "string" }, destination: { type: "string" } },
      required: ["source", "destination"],
      additionalProperties: false,
    },
    strict: true,
  },
  {
    name: "ecrire_carte",
    description:
      "Écrit la carte d'un niveau en grille (JSON) ; Navigx la vérifie et renvoie un aperçu ou les erreurs. Le kit NavigxCarte la pose ensuite dans le jeu : " +
      "`NavigxCarte.construire(self, \"nom\")` dans _ready(). Même format que d'habitude (case_m, largeur, hauteur, sol, types_sol, modeles, objets, lignes, relief, zones, decor, le_long, autour, vivant), " +
      "SAUF : la ressource d'un modèle est le chemin du fichier dans le projet AVEC son extension, ex. « modeles/village/House_1.fbx ».",
    input_schema: {
      type: "object",
      properties: { nom: { type: "string" }, carte_json: { type: "string" } },
      required: ["nom", "carte_json"],
      additionalProperties: false,
    },
    strict: true,
  },
  {
    name: "ecrire_style",
    description:
      "Change le style visuel (la DA) de tout le jeu, seulement si le créateur le demande. Format : {\"direction\", \"description\", \"rendu\": \"realiste|doux|toon|plat|retro|peint\", \"palette\": [\"#RRGGBB\", …], " +
      "\"eclairage\": \"matin|jour|soir|nuit|interieur\", \"contour\": true|false, \"unifier\": 0 à 1}.",
    input_schema: { type: "object", properties: { style_json: { type: "string" } }, required: ["style_json"], additionalProperties: false },
    strict: true,
  },
  {
    name: "etape_terminee",
    description:
      "À appeler quand l'étape est construite, que verifier ne montre aucune erreur et que tu as vérifié avec jouer que ça marche. Explique au créateur, simplement, ce qui a été fait et quoi tester.",
    input_schema: {
      type: "object",
      properties: { resume: { type: "string" }, a_tester: { type: "string" },
        verifications: {
          type: "array",
          description: "Chaque vérification oui/non de l'étape, testée avec tes outils (jouer, captures, print)",
          items: {
            type: "object",
            properties: {
              question: { type: "string" },
              reponse: { type: "string", enum: ["oui", "non"] },
              preuve: { type: "string", description: "Ce que tu as vu qui le prouve (print, capture), en une phrase" },
            },
            required: ["question", "reponse", "preuve"],
            additionalProperties: false,
          },
        },
      },
      required: ["resume", "a_tester", "verifications"],
      additionalProperties: false,
    },
    strict: true,
  },
];

/** Un chemin où Claude a le droit d'écrire : dans le projet, hors des fichiers réservés. */
export function cheminEcriture(racine: string, relatif: string): string {
  const complet = cheminSur(racine, relatif);
  const rel = path.relative(racine, complet).split(path.sep).join("/");
  if (!rel || rel === "project.godot" || rel === "export_presets.cfg" || rel.startsWith(".godot") || rel === "navigx" || rel.startsWith("navigx/") || rel.startsWith("web/")) {
    throw new ErreurOutil("Ce fichier est réservé à Navigx. Écris tes fichiers ailleurs (ex. scripts/, scenes/, main.gd).");
  }
  if (!EXTENSIONS_ECRITES.has(path.extname(rel).toLowerCase())) {
    throw new ErreurOutil(`Type de fichier non permis : ${path.extname(rel) || "(sans extension)"}.`);
  }
  return complet;
}

async function fichiersDuProjet(racine: string, filtre: (n: string) => boolean): Promise<string[]> {
  const sortie: string[] = [];
  async function parcourir(dossier: string) {
    for (const n of await readdir(dossier, { withFileTypes: true }).catch(() => [])) {
      if (n.isDirectory()) {
        if (!DOSSIERS_IGNORES.has(n.name)) await parcourir(path.join(dossier, n.name));
      } else if (filtre(n.name)) {
        sortie.push(path.relative(racine, path.join(dossier, n.name)).split(path.sep).join("/"));
      }
    }
  }
  await parcourir(racine);
  return sortie;
}

/** Les modèles du projet utilisables dans une carte (chemins avec extension). */
export async function modelesDuProjet(racine: string): Promise<Set<string>> {
  return new Set(await fichiersDuProjet(racine, (n) => EXTENSIONS_MODELES.has(path.extname(n).toLowerCase())));
}

async function lancerGodot(ctx: ContexteGodot, args: string[], delaiMs: number) {
  return ctx.lanceur.lancer(ctx.executableGodot, args, { cwd: ctx.racine, delaiMs });
}

/** Lance le jeu en fenêtre avec la capture Navigx, et renvoie l'image et la sortie. */
async function capturer(ctx: ContexteGodot, extra: string[], legende: string, delaiMs = 90_000): Promise<ResultatOutil> {
  const fichier = path.join(ctx.racine, ".godot", "navigx-capture.png");
  await mkdir(path.dirname(fichier), { recursive: true });
  await rm(fichier, { force: true });
  const { sortie } = await lancerGodot(
    ctx,
    ["--path", ctx.racine, "--resolution", "1280x720", ...ecranDesTests(), "--", `--navigx-capture=${fichier.replace(/\\/g, "/")}`, ...extra],
    delaiMs,
  );
  const propre = nettoyerSortie(sortie).split("\n").filter((l) => !/^Godot Engine v|^(Vulkan|OpenGL|D3D12) /.test(l)).join("\n");
  const image = await readFile(fichier).catch(() => null);
  const erreurs = aDesErreurs(sortie) ? "\n⚠ Il y a des erreurs ci-dessus : corrige-les." : "";
  if (!image) throw new ErreurOutil(`Pas de capture : le jeu s'est peut-être fermé avant.\n${couper(propre)}`);
  return { texte: `${legende}\n${couper(propre)}${erreurs}`, imagePng: image };
}

export async function executerOutil(ctx: ContexteGodot, nom: Exclude<NomOutilGodot, "etape_terminee">, entree: unknown): Promise<ResultatOutil> {
  const r = await executerOutilTexte(ctx, nom, entree);
  return typeof r === "string" ? { texte: r } : r;
}

async function executerOutilTexte(ctx: ContexteGodot, nom: Exclude<NomOutilGodot, "etape_terminee">, entree: unknown): Promise<string | ResultatOutil> {
  switch (nom) {
    case "lister_fichiers": {
      const { dossier } = Entrees.lister_fichiers.parse(entree);
      const complet = cheminSur(ctx.racine, dossier || ".");
      const noms = await readdir(complet, { withFileTypes: true }).catch(() => {
        throw new ErreurOutil(`Dossier introuvable : ${dossier}`);
      });
      const lignes = noms
        .filter((n) => !DOSSIERS_IGNORES.has(n.name) && !n.name.endsWith(".import") && !n.name.endsWith(".uid"))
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
      const complet = cheminEcriture(ctx.racine, chemin);
      await mkdir(path.dirname(complet), { recursive: true });
      await writeFile(complet, contenu, "utf8");
      return `Écrit : ${chemin} (${contenu.split("\n").length} lignes). Lance verifier quand tes fichiers sont prêts.`;
    }
    case "verifier": {
      Entrees.verifier.parse(entree);
      await deposerKitGodot(ctx.racine, null);
      const imp = await importer(ctx.lanceur, ctx.executableGodot, ctx.racine);
      const morceaux: string[] = [];
      if (aDesErreurs(imp.sortie)) morceaux.push(`Import :\n${couper(nettoyerSortie(imp.sortie))}`);
      // Chaque script du jeu est chargé dans le vrai projet (avec les autoloads Navigx) : erreurs de syntaxe et de types.
      const scripts = (await fichiersDuProjet(ctx.racine, (n) => n.endsWith(".gd"))).filter((s) => !s.startsWith("navigx/"));
      const charge = await lancerGodot(ctx, ["--headless", "--path", ctx.racine, "--", "--navigx-verifier"], 120_000);
      if (aDesErreurs(charge.sortie)) morceaux.push(`Scripts :\n${couper(nettoyerSortie(charge.sortie))}`);
      // Le jeu tourne-t-il ? (sans fenêtre, ~2 s)
      const run = await lancerGodot(ctx, ["--headless", "--path", ctx.racine, "--quit-after", "120"], 90_000);
      if (aDesErreurs(run.sortie)) morceaux.push(`En lançant le jeu :\n${couper(nettoyerSortie(run.sortie))}`);
      return morceaux.length ? `Erreurs à corriger :\n\n${morceaux.join("\n\n")}` : `Aucune erreur (${scripts.length} script(s), le jeu démarre).`;
    }
    case "jouer": {
      const { secondes, touches } = Entrees.jouer.parse(entree);
      let liste: unknown = [];
      try {
        liste = JSON.parse(touches || "[]");
      } catch {
        throw new ErreurOutil("touches n'est pas du JSON valide.");
      }
      if (!Array.isArray(liste)) throw new ErreurOutil("touches doit être une liste JSON.");
      const s = Math.min(30, Math.max(1, secondes));
      return capturer(ctx, [`--navigx-apres=${s}`, `--navigx-touches=${JSON.stringify(liste)}`], `Capture après ${s} s de jeu. Ce que le jeu a affiché :`, (s + 60) * 1000);
    }
    case "vue_de_haut": {
      Entrees.vue_de_haut.parse(entree);
      return capturer(ctx, ["--navigx-apres=4", "--navigx-vue=haut"], "Vue du ciel, Nord en haut, Est à droite.");
    }
    case "voir_modele": {
      const { ressource } = Entrees.voir_modele.parse(entree);
      const rel = ressource.replace(/^res:\/\//, "");
      if (!/^[A-Za-z0-9_\-/ .]+$/.test(rel) || !existsSync(cheminSur(ctx.racine, rel))) throw new ErreurOutil(`Fichier introuvable : ${ressource}. Importe-le, puis lance verifier.`);
      return capturer(ctx, [`--navigx-modele=res://${rel}`],
        "Vues de gauche à droite : depuis +Z, depuis +X, depuis -Z, depuis -X. La vue où tu vois la face avant (porte, visage) donne le « devant ».");
    }
    case "chercher_modeles": {
      const { mot } = Entrees.chercher_modeles.parse(entree);
      if (!ctx.bibliotheque) throw new ErreurOutil("Pas de bibliothèque Navigx sur cet ordinateur.");
      return couper(await chercherModeles(ctx.bibliotheque, mot));
    }
    case "importer_modele": {
      const { source, destination } = Entrees.importer_modele.parse(entree);
      if (!ctx.bibliotheque) throw new ErreurOutil("Pas de bibliothèque Navigx sur cet ordinateur.");
      return importerModele(ctx.racine, ctx.bibliotheque, source, destination, "godot");
    }
    case "ecrire_carte": {
      const { nom, carte_json } = Entrees.ecrire_carte.parse(entree);
      if (!/^[A-Za-z0-9_-]{1,40}$/.test(nom)) throw new ErreurOutil("Nom de carte : lettres, chiffres, - et _ seulement.");
      let brut: unknown;
      try {
        brut = JSON.parse(carte_json);
      } catch (e) {
        throw new ErreurOutil(`La carte n'est pas du JSON valide : ${(e as Error).message}`);
      }
      const modeles = await modelesDuProjet(ctx.racine);
      const r = verifierCarte(brut, (x) => modeles.has(x.replace(/^res:\/\//, "")), "dans le projet (donne le chemin du fichier avec son extension, ex. modeles/village/House_1.fbx)");
      if (!r.carte) throw new ErreurOutil(`Carte refusée, rien n'a été écrit. À corriger :\n- ${r.erreurs.join("\n- ")}${r.apercu ? `\n\n${r.apercu}` : ""}`);
      const dossier = path.join(ctx.racine, "navigx", "cartes");
      await mkdir(dossier, { recursive: true });
      await writeFile(path.join(dossier, `${nom}.json`), JSON.stringify(r.carte, null, 2), "utf8");
      return `Carte « ${nom} » écrite dans navigx/cartes/${nom}.json.\n${r.apercu}\n\nDans le jeu : NavigxCarte.construire(self, "${nom}") dans _ready(), puis regarde avec vue_de_haut.`;
    }
    case "ecrire_style": {
      const { style_json } = Entrees.ecrire_style.parse(entree);
      let brut: unknown;
      try {
        brut = JSON.parse(style_json);
      } catch {
        throw new ErreurOutil("style_json n'est pas du JSON valide.");
      }
      const style = verifierStyle(brut);
      await deposerKitGodot(ctx.racine, style);
      return `Style « ${style.direction} » enregistré (${style.rendu}, ${style.eclairage}, ${style.palette.length} couleurs). Il s'applique au prochain lancement du jeu.`;
    }
  }
}
