// Empreintes des fichiers du kit Navigx (mains/godot/modele/navigx) : une modification ou un remplacement de fichier
// du kit doit être VOULU. Le test tests/kit.test.ts compare les fichiers à mains/godot/modele/navigx/EMPREINTES.json.
// Après un changement voulu du kit :   npm run kit:empreintes
// (Né d'un accident : un nouveau shader avait pris le nom d'un shader existant et l'avait écrasé.)
import { createHash } from "node:crypto";
import { readdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";

export const DOSSIER_KIT = path.join("mains", "godot", "modele", "navigx");
export const FICHIER_EMPREINTES = "EMPREINTES.json";

export async function empreintes(dossier = DOSSIER_KIT): Promise<Record<string, string>> {
  const res: Record<string, string> = {};
  for (const f of (await readdir(dossier)).sort()) {
    if (f === FICHIER_EMPREINTES) continue;
    // Fins de ligne normalisées : Git peut les changer (CRLF/LF) sans que le contenu change.
    const texte = (await readFile(path.join(dossier, f))).toString("utf8").replace(/\r\n/g, "\n");
    res[f] = createHash("sha256").update(texte).digest("hex").slice(0, 16);
  }
  return res;
}

if (process.argv[1] && process.argv[1].endsWith("empreintes-kit.ts")) {
  const e = await empreintes();
  await writeFile(path.join(DOSSIER_KIT, FICHIER_EMPREINTES), JSON.stringify(e, null, 2) + "\n");
  console.log(`${Object.keys(e).length} fichiers du kit enregistrés dans ${FICHIER_EMPREINTES}`);
}
