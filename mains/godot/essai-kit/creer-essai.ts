// Crée le projet Godot de l'essai du kit (le kit Navigx et le style ; main.gd, joueur_essai.gd, main.tscn sont à côté).
// Utilisation : npx tsx mains/godot/essai-kit/creer-essai.ts <dossier>   puis y copier main.gd, joueur_essai.gd, main.tscn.
import { writeFile } from "node:fs/promises";
import path from "node:path";
import { deposerKitGodot, presetsExport, projectGodot } from "../projet.js";

const racine = process.argv[2] ?? "C:/Users/berge/navigx-jeux/Essai-kit";
await writeFile(path.join(racine, "project.godot"), projectGodot("Essai du kit Navigx"), "utf8");
await writeFile(path.join(racine, "export_presets.cfg"), presetsExport(), "utf8");
await deposerKitGodot(racine, {
  direction: "Essai de nuit",
  description: "Essai du kit",
  rendu: "peint",
  palette: ["#0E2A47", "#1F6F78", "#3FB8AF", "#E8D3A2", "#C8813F", "#F2A541", "#7A3B2E"],
  eclairage: "nuit",
  contour: false,
  unifier: 0.35,
} as unknown as Parameters<typeof deposerKitGodot>[1]);
console.log("Projet de l'essai prêt :", racine);
