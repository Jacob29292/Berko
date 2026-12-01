// Crée le projet Godot de la 2e scène test du kit : une clairière de forêt au crépuscule, un moulin à eau en ruine et
// une rivière. Seulement le kit Navigx (aucun fichier de « L'île du phare »). Le but : trouver les trous du kit.
// Utilisation : npx tsx mains/godot/essai-foret/creer-foret.ts <dossier>   puis y copier main.gd et main.tscn.
import { copyFile, mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import { deposerKitGodot, presetsExport, projectGodot } from "../projet.js";

const racine = process.argv[2] ?? "C:/Users/berge/navigx-jeux/Clairiere";
await writeFile(path.join(racine, "project.godot"), projectGodot("Clairière du moulin (essai du kit)"), "utf8");
await writeFile(path.join(racine, "export_presets.cfg"), presetsExport(), "utf8");
await deposerKitGodot(racine, {
  direction: "Crépuscule en forêt",
  description: "Essai du kit hors de l'île",
  rendu: "peint",
  palette: ["#1E2A3A", "#3D5A40", "#7A8B4F", "#D9B26F", "#E07A4F", "#8E4A5A", "#4A3B5C"],
  eclairage: "soir",
  contour: false,
  unifier: 0.35,
} as unknown as Parameters<typeof deposerKitGodot>[1]);
// Le joueur animé du kit (NavigxJoueur) : le mannequin de la Universal Animation Library (Quaternius, CC0).
const ual = "C:/Users/berge/navigx-jeux/Ile-du-phare/animations/quaternius";
await mkdir(path.join(racine, "animations", "quaternius"), { recursive: true });
for (const f of ["UAL1_Standard.glb", "License.txt", "README.txt", "navigx-pack.json"]) {
  await copyFile(path.join(ual, f), path.join(racine, "animations", "quaternius", f)).catch(() => console.log("absent :", f));
}
console.log("Projet de la clairière prêt :", racine);
