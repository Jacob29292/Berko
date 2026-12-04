// Une animation Uthana pour un personnage déjà riggé (outil de développement).
// Usage : npx tsx outils/uthana-anim.ts --perso rig.glb --texte "..." --secondes 4 --sortie anim.glb [--graine 7] [--avec-deplacement]
// Coût : environ 0,10 $ par seconde générée (les téléchargements sont gratuits). La clé vient de .env (jamais affichée).
import { readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { uthana } from "../cerveau/atelier/uthana.js";

const RACINE = path.resolve(import.meta.dirname, "..");
try {
  process.loadEnvFile(path.join(RACINE, ".env"));
} catch {
  // pas de .env : l'erreur de clé arrivera plus bas
}
const option = (nom: string) => {
  const i = process.argv.indexOf(`--${nom}`);
  return i >= 0 ? process.argv[i + 1] : undefined;
};
const perso = option("perso"), texte = option("texte"), sortie = option("sortie");
if (!perso || !texte || !sortie) {
  console.log("Usage : npx tsx outils/uthana-anim.ts --perso rig.glb --texte \"...\" --secondes 4 --sortie anim.glb");
  process.exit(1);
}
const u = uthana();
const avant = await u.solde().catch(() => NaN);
const p = await u.envoyerPersonnage(new Uint8Array(await readFile(perso)), "gardien-v2", path.basename(perso));
console.log(`Personnage envoyé : ${p.id}`);
const m = await u.mouvement(texte, p.id, { longueur: Number(option("secondes") ?? 4), graine: option("graine") ? Number(option("graine")) : undefined });
console.log(`Mouvement : ${m.id}, coût estimé ${m.cout_usd.toFixed(2)} $`);
const sur_place = !process.argv.includes("--avec-deplacement");
// Le mouvement peut prendre quelques secondes à être prêt : on réessaie le téléchargement.
let octets: Uint8Array | null = null;
for (let k = 0; k < 20 && !octets; k++) {
  try {
    octets = await u.telecharger(u.adresse(p.id, m.id, { sur_place }));
  } catch (e) {
    await new Promise((r) => setTimeout(r, 4000));
  }
}
if (!octets) throw new Error("Téléchargement impossible.");
await writeFile(sortie, octets);
const apres = await u.solde().catch(() => NaN);
console.log(`Écrit : ${sortie} (${octets.length} octets). Solde Uthana : ${avant} → ${apres} $`);
