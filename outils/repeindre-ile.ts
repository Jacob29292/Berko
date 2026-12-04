// Image cible de « L'île du phare » : repeint les 3 maquettes grises (outils/maquette-ile-phare/) avec l'IA d'images.
// Usage : npx tsx outils/repeindre-ile.ts [dossier de sortie]  (clé OPENAI_API_KEY dans .env, jamais affichée)
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { homedir } from "node:os";
import path from "node:path";
import { openaiImage } from "../cerveau/atelier/index.js";

const RACINE = path.resolve(import.meta.dirname, "..");
try {
  process.loadEnvFile(path.join(RACINE, ".env"));
} catch {
  // pas de .env
}
const sortie = process.argv[2] ?? path.join(homedir(), "navigx-atelier", "ile-du-phare", "image-cible");
await mkdir(sortie, { recursive: true });

const DA =
  "Art direction: stylized hand-painted realism for a 3D adventure game. Painterly textures with visible soft brush strokes, " +
  "slightly exaggerated chunky proportions (big hands and boots, thick shapes, wonky organic silhouettes, nothing perfectly straight), " +
  "rich saturated but natural colors, strong readable silhouettes. Night scene: big bright moon, deep blue and teal night sky with painted clouds and stars, " +
  "luminous turquoise-to-deep-blue ocean with glowing foam lines and gentle waves around the island, soft volumetric moonlight and light fog, " +
  "warm orange lantern light on the hero as a strong contrast to the cool blue night. The lighthouse is dark (not lit yet) except a faint glow. " +
  "Minimal UI: no HUD, no health bar, no text on screen.";

const SCENES = [
  "Third-person gameplay screenshot from behind the hero (a lighthouse keeper with a lantern in the left hand and a short sword in the right) walking up a sandy beach toward the lighthouse on the hill. Two giant crabs ahead on the path. A small glowing blue chest hidden near the palm trees.",
  "Third-person gameplay screenshot, camera at the hero's right shoulder, the hero facing two giant crabs on the beach, palm trees, wooden plank path up the hill to the dark lighthouse.",
  "High third-person gameplay view of the whole small island at night: sandy beach, rocks, palm trees, wooden path, keeper's hut and the tall dark lighthouse on the hill, the tiny hero with his warm lantern on the beach, crabs nearby, ocean all around.",
];

const svc = openaiImage(fetch, process.env);
let total = 0;
for (const [i, scene] of SCENES.entries()) {
  const depart = await readFile(path.join(RACINE, "outils", "maquette-ile-phare", `maquette-${i + 1}.jpg`));
  const demande =
    `Repaint this grey 3D blockout into a finished, beautiful video game screenshot. Keep the exact camera, layout and composition of the blockout ` +
    `(the island, lighthouse, hut, palm trees, rocks, crabs, hero and path stay where they are), replace the grey shapes with detailed painted 3D game art. ` +
    `It must look like a real-time 3D game frame (visible volume, real 3D lighting and shadows), not a flat illustration and not a children's book.\n` +
    `${scene}\n${DA}\nOriginal design: do not copy any existing game, character, logo or brand.`;
  const r = await svc.retoucher!(depart, "image/jpeg", demande, "1536x1024", "jpeg");
  const octets = r.url.startsWith("data:") ? Buffer.from(r.url.slice(r.url.indexOf(",") + 1), "base64") : Buffer.from(await (await fetch(r.url)).arrayBuffer());
  const f = path.join(sortie, `ile-du-phare-${i + 1}.jpg`);
  await writeFile(f, octets);
  total += r.cout_usd;
  console.log(`Image ${i + 1} : ${f} (${r.cout_usd.toFixed(2)} $${r.cout_estime ? " estimé" : ""})`);
}
console.log(`Total : ${total.toFixed(2)} $ US`);
