// Essai de l'image cible sans passer par la page : npx tsx outils/essai-image-cible.ts <id-partie> <dossier-sortie>
// Coûte environ 0,05 à 0,07 $ US par image (3 images). Écrit aussi les demandes envoyées (demandes.txt).
import { mkdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import type { Partie } from "../cerveau/index.js";
import { directionImageCible, fichierMaquette, promptRetoucheImageCible, sauverImageCible } from "../cerveau/index.js";
import { openaiImage } from "../cerveau/atelier/openai.js";

const RACINE = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
process.loadEnvFile(path.join(RACINE, ".env"));
const [id, sortie] = process.argv.slice(2);
if (!id || !sortie) throw new Error("Usage : npx tsx outils/essai-image-cible.ts <id-partie> <dossier-sortie>");
const partie = JSON.parse(await readFile(path.join(RACINE, "parties", `${id}.json`), "utf8")) as Partie;
await mkdir(sortie, { recursive: true });
const service = openaiImage();
let total = 0;
const demandes: string[] = [];
await Promise.all(
  [0, 1, 2].map(async (i) => {
    const demande = promptRetoucheImageCible(partie.fiche, i);
    demandes[i] = `--- ${i + 1} (${directionImageCible(partie.fiche, i).nom})\n${demande}\n`;
    const r = await service.retoucher!(await readFile(fichierMaquette(i)), "image/jpeg", demande, "1536x1024", "jpeg");
    total += r.cout_usd;
    console.log(`Image ${i + 1} : ${await sauverImageCible(sortie, `essai-${i + 1}`, r.url)} (${r.cout_usd.toFixed(3)} $)`);
  }),
);
await writeFile(path.join(sortie, "demandes.txt"), demandes.join("\n"), "utf8");
console.log(`Total : ${total.toFixed(3)} $ US`);
