// Crée un jeu Godot NEUF comme le fait Navigx au début d'un chantier (sans l'API Claude : seulement la partie qui
// fabrique le projet), puis lance les tests du kit dessus. Sert à prouver qu'un jeu neuf a d'office tout ce qu'il faut :
// kit Navigx intact, joueur animé, terrain, tests caméra / placement / rives / images par seconde, préréglages d'export.
// Utilisation : npm run creer-jeu -- "<titre>" [--fps] [--fenetre="--screen 1 --position 0,0 --resolution 1280x720"]
import { existsSync } from "node:fs";
import path from "node:path";
import type { Style } from "../cerveau/fiche.js";
import { lanceurReel } from "../mains/unity/outils.js";
import { preparerProjetGodot, testerProjetGodot } from "../mains/godot/projet.js";

/** Le style par défaut d'un essai (un vrai chantier prend celui choisi pendant la planification). */
const STYLE_ESSAI = {
  direction: "Prairie en fin d'après-midi",
  description: "Jeu neuf créé par Navigx",
  rendu: "peint",
  palette: ["#1E2A3A", "#3D5A40", "#7A8B4F", "#D9B26F", "#E07A4F", "#8E4A5A", "#4A3B5C"],
  eclairage: "soir",
  contour: false,
  unifier: 0.35,
} as unknown as Style;

const args = process.argv.slice(2);
const titre = args.find((a) => !a.startsWith("--")) ?? "Jeu neuf";
const accueil = process.env.USERPROFILE || process.env.HOME || ".";
const executableGodot = process.env.NAVIGX_GODOT?.trim() || path.join(accueil, "godot", "Godot_v4.7.2-stable_win64_console.exe");
if (!existsSync(executableGodot)) throw new Error(`Godot introuvable : ${executableGodot}`);
const fenetre = args.find((a) => a.startsWith("--fenetre="))?.slice(10).split(" ").filter(Boolean) ?? [];

const racine = await preparerProjetGodot(
  {
    lanceur: lanceurReel,
    executableGodot,
    dossierJeux: process.env.NAVIGX_DOSSIER_JEUX?.trim() || path.join(accueil, "navigx-jeux"),
    noter: (t) => console.log(`· ${t}`),
    bibliotheque: process.env.NAVIGX_BIBLIOTHEQUE?.trim() || path.join(accueil, "navigx-bibliotheque"),
  },
  titre,
  STYLE_ESSAI,
);
console.log(`Projet prêt : ${racine}`);
const r = await testerProjetGodot(lanceurReel, executableGodot, racine, { mesurerFps: args.includes("--fps"), argsFenetre: fenetre });
for (const l of r.lignes) console.log(l);
console.log(r.ok ? "TESTS OK" : "TESTS EN ÉCHEC");
process.exitCode = r.ok ? 0 : 1;
