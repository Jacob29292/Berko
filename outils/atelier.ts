// Essai de l'atelier d'assets : fabrique UN personnage (image → 3D → rig → animations)
// avec les vrais services, et mesure le coût et la qualité.
// Usage : npm run atelier -- --nom "Livreur" --description "Un livreur pressé en scooter" [--style style.json] [--animations marcher,courir] [--hauteur 1.7] [--dossier C:\Users\berge\navigx-atelier] [--image concept.png] [--oui]
// --accessoires "sac à dos:dos:Un gros sac de livraison carré|casquette:tete:Une casquette rouge" : faits à part,
//   le corps ne les porte pas ; morceaux.json dit à quel os les coller dans Godot (NavigxPerso.attacher).
// --reference image-cible.jpg : l'image cible du jeu sert de référence de style pour chaque image (même DA partout).
// --categorie objet : un objet ou un décor (pas de squelette ni d'animation).
// --image : réutilise une image de concept déjà faite (on ne la repaie pas).
// --oui : garde chaque résultat sans poser de question (revue après).
// Les clés viennent du fichier .env (OPENAI_API_KEY, FAL_KEY, MESHY_API_KEY). Elles ne sont jamais affichées.
import { readFile } from "node:fs/promises";
import { homedir } from "node:os";
import path from "node:path";
import { createInterface } from "node:readline/promises";
import { fabriquerPersonnage, resume, resumeVerif, servicesReels } from "../cerveau/atelier/index.js";
import type { Style } from "../cerveau/index.js";

const RACINE = path.resolve(import.meta.dirname, "..");
try {
  process.loadEnvFile(path.join(RACINE, ".env"));
} catch {
  // pas de .env : les clés manquantes seront signalées plus bas
}

function option(nom: string): string | undefined {
  const i = process.argv.indexOf(`--${nom}`);
  return i >= 0 ? process.argv[i + 1] : undefined;
}

// Style par défaut pour l'essai : celui de Deleverything (cartoon, couleurs chaudes).
const STYLE_DELEVERYTHING: Style = {
  direction: "Cartoon chaud",
  description: "Formes rondes et exagérées, couleurs chaudes et saturées, ambiance de fin d'après-midi.",
  rendu: "toon",
  palette: ["#F4A261", "#E76F51", "#E9C46A", "#2A9D8F", "#264653", "#FFF3E0"],
  eclairage: "soir",
  contour: true,
  proportions: null,
  unifier: 0.5,
};

const nom = option("nom");
const description = option("description");
if (!nom || !description) {
  console.log('Usage : npm run atelier -- --nom "Livreur" --description "Un livreur pressé" [--style style.json] [--animations marcher,courir]');
  process.exit(1);
}
const style: Style = option("style") ? JSON.parse(await readFile(option("style")!, "utf8")) : STYLE_DELEVERYTHING;
// --service tripo : 3D, rig et animations chez Tripo (TRIPO_API_KEY), pour comparer avec Meshy.
if (option("service")) process.env.NAVIGX_3D = option("service");
const svc = servicesReels();
if (!svc.modeles3d.length) {
  console.log("Pas de clé 3D (FAL_KEY, MESHY_API_KEY ou TRIPO_API_KEY) dans .env : on teste seulement l'image de concept.");
}

const imageExistante = option("image")
  ? `data:image/png;base64,${(await readFile(option("image")!)).toString("base64")}`
  : undefined;
const toutGarder = process.argv.includes("--oui");

const rl = createInterface({ input: process.stdin, output: process.stdout });
const rapport = await fabriquerPersonnage({
  demande: {
    nom,
    description,
    categorie: option("categorie") === "objet" ? "objet" : "personnage",
    accessoires: (option("accessoires") ?? "").split("|").map((x) => x.split(":").map((y) => y.trim())).filter((x) => x.length >= 3 && x[0])
      .map(([n, os, ...d]) => ({ nom: n, os, description: d.join(":") })),
  },
  style,
  dossier: option("dossier") ?? path.join(homedir(), "navigx-atelier"),
  ...svc,
  animations: (option("animations") ?? "marcher,courir").split(",").map((s) => s.trim()).filter(Boolean),
  hauteur_m: Number(option("hauteur") ?? 1.7),
  image_existante: imageExistante,
  reference: option("reference")
    ? { octets: await readFile(option("reference")!), type: /\.jpe?g$/i.test(option("reference")!) ? "image/jpeg" : "image/png" }
    : undefined,
  valider: async (etape, r, fichier, essai, verif) => {
    console.log(`\n[${etape}, essai ${essai}] ${r.service} (${r.modele}), ${r.cout_usd.toFixed(2)} $${r.cout_estime ? " (estimé)" : ""}`);
    console.log(`Ouvre ce fichier pour le regarder : ${fichier}`);
    if (verif) console.log(`Vérifications automatiques : ${resumeVerif(verif)}`);
    if (toutGarder) return { aime: true };
    const rep = (await rl.question("Tu l'aimes ? (o = J'aime / n = J'aime pas) ")).trim().toLowerCase();
    if (rep.startsWith("o") || rep.startsWith("y")) return { aime: true };
    const raison = (await rl.question("Qu'est-ce qui marche pas ? (Entrée pour passer) ")).trim();
    return { aime: false, raison: raison || undefined };
  },
});
rl.close();
console.log("\n" + resume(rapport));
if (rapport.accessoires?.length) {
  console.log("\nAccessoires à coller dans Godot :");
  for (const a of rapport.accessoires) console.log(`  NavigxPerso.attacher(perso, preload("res://modeles/${a.fichier}").instantiate(), "${a.os}")`);
}
console.log(`\nFichiers, rapport, registre des licences et déclaration Steam : ${rapport.dossier}`);
