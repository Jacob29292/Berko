// Ajoute un pack d'assets gratuits à la bibliothèque Navigx.
// Usage : npm run ajouter-pack -- <fichier.zip ou dossier> --nom "Nom" --auteur "Auteur" --licence CC0 --source https://...
// Le pack est décompressé dans la bibliothèque (par défaut C:\Users\<toi>\navigx-bibliotheque\<dossier>)
// avec sa fiche de licence navigx-pack.json. Sans fiche, Navigx refuse d'utiliser un pack.
import { cp, mkdir, stat, writeFile } from "node:fs/promises";
import { spawnSync } from "node:child_process";
import path from "node:path";
import { LICENCES_PERMISES, type FichePack } from "../mains/unity/bibliotheque.js";
import { nomDeProjet } from "../mains/unity/projet.js";

function option(nom: string): string | undefined {
  const i = process.argv.indexOf(`--${nom}`);
  return i > 0 ? process.argv[i + 1] : undefined;
}

async function principal() {
  const source = process.argv[2];
  const nom = option("nom");
  const auteur = option("auteur");
  const licence = option("licence");
  const url = option("source");
  if (!source || source.startsWith("--") || !nom || !auteur || !licence || !url) {
    console.log('Usage : npm run ajouter-pack -- <fichier.zip ou dossier> --nom "Nom du pack" --auteur "Auteur" --licence CC0 --source https://...');
    process.exit(1);
  }
  if (!LICENCES_PERMISES.has(licence.toUpperCase())) {
    console.log(`Licence refusée : ${licence}. Permises : ${[...LICENCES_PERMISES].join(", ")}.`);
    process.exit(1);
  }
  const accueil = process.env.USERPROFILE || process.env.HOME || ".";
  const bibliotheque = process.env.NAVIGX_BIBLIOTHEQUE?.trim() || path.join(accueil, "navigx-bibliotheque");
  const dossier = path.join(bibliotheque, option("dossier") ?? nomDeProjet(nom));
  await mkdir(dossier, { recursive: true });

  const info = await stat(source);
  if (info.isDirectory()) {
    await cp(source, dossier, { recursive: true });
  } else if (source.toLowerCase().endsWith(".zip")) {
    // tar sait ouvrir les .zip sous Windows 10 et plus, et sous Linux/macOS.
    // Sous Windows, on prend le tar de Windows : celui de Git Bash croit que « C: » est un serveur.
    const tar = process.platform === "win32" ? path.join(process.env.SystemRoot || "C:\\Windows", "System32", "tar.exe") : "tar";
    const r = spawnSync(tar, ["-xf", source, "-C", dossier], { stdio: "inherit" });
    if (r.status !== 0) throw new Error("Impossible de décompresser le .zip.");
  } else {
    throw new Error("Donne un dossier ou un fichier .zip.");
  }
  const fiche: FichePack = { nom, auteur, licence: licence.toUpperCase(), source: url, credit_obligatoire: licence.toUpperCase().startsWith("CC-BY") };
  await writeFile(path.join(dossier, "navigx-pack.json"), JSON.stringify(fiche, null, 2), "utf8");
  console.log(`Pack ajouté : ${dossier}`);
}

principal().catch((e) => {
  console.error(e instanceof Error ? e.message : e);
  process.exit(1);
});
