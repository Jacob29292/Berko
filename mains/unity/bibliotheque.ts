// La bibliothèque Navigx : des modèles 3D, animations, textures et sons gratuits (licence connue)
// rangés sur le disque. Claude peut seulement y chercher et copier des fichiers dans le projet :
// jamais rien télécharger d'Internet. Chaque fichier copié est noté dans un registre des licences,
// pour les crédits du jeu et la déclaration Steam.
import { copyFile, mkdir, readFile, readdir, stat, writeFile } from "node:fs/promises";
import path from "node:path";
import { ErreurOutil, cheminSur } from "./outils.js";

/** Un chemin sûr dans un projet Godot, hors des dossiers réservés (.godot, navigx). */
function cheminSurGodot(racine: string, relatif: string): string {
  const complet = cheminSur(racine, relatif);
  const rel = path.relative(racine, complet).split(path.sep).join("/");
  if (!rel || rel.startsWith(".godot") || rel === "navigx" || rel.startsWith("navigx/")) {
    throw new ErreurOutil("Choisis un dossier du jeu, par exemple « modeles/village » (pas .godot ni navigx).");
  }
  return complet;
}

/** La fiche d'un pack, dans <bibliotheque>/<pack>/navigx-pack.json. */
export interface FichePack {
  nom: string;
  auteur: string;
  licence: string;
  source: string;
  /** Faut-il créditer l'auteur ? (non pour CC0, oui pour CC BY) */
  credit_obligatoire?: boolean;
  /** Fait avec l'IA ? À déclarer sur Steam si oui. */
  ia?: boolean;
}

/** Licences qu'on accepte dans un jeu vendu sans demander à personne. */
export const LICENCES_PERMISES = new Set(["CC0", "CC0-1.0", "CC-BY-4.0", "CC-BY-3.0", "MIT"]);

const EXTENSIONS = new Set([".fbx", ".glb", ".gltf", ".bin", ".obj", ".mtl", ".png", ".jpg", ".jpeg", ".tga", ".wav", ".ogg", ".mp3"]);
const MAX_FICHIERS_DOSSIER = 300;
const MAX_OCTETS_IMPORT = 300 * 1024 * 1024;

interface Entree {
  pack: string;
  relatif: string; // chemin relatif à la bibliothèque, avec des /
  octets: number;
}

let index: { racine: string; packs: Map<string, FichePack | null>; fichiers: Entree[] } | null = null;

async function parcourir(dossier: string, base: string, sortie: Entree[], pack: string) {
  for (const n of await readdir(dossier, { withFileTypes: true })) {
    const complet = path.join(dossier, n.name);
    if (n.isDirectory()) await parcourir(complet, base, sortie, pack);
    else if (EXTENSIONS.has(path.extname(n.name).toLowerCase())) {
      const s = await stat(complet);
      sortie.push({ pack, relatif: path.relative(base, complet).split(path.sep).join("/"), octets: s.size });
    }
  }
}

export async function indexer(bibliotheque: string, forcer = false) {
  if (index && index.racine === bibliotheque && !forcer) return index;
  const packs = new Map<string, FichePack | null>();
  const fichiers: Entree[] = [];
  const dossiers = await readdir(bibliotheque, { withFileTypes: true }).catch(() => {
    throw new ErreurOutil(`La bibliothèque Navigx est introuvable (${bibliotheque}). Dis au créateur qu'il faut d'abord y ajouter des packs.`);
  });
  for (const d of dossiers) {
    if (!d.isDirectory()) continue;
    let fiche: FichePack | null = null;
    try {
      fiche = JSON.parse(await readFile(path.join(bibliotheque, d.name, "navigx-pack.json"), "utf8")) as FichePack;
    } catch {
      fiche = null;
    }
    packs.set(d.name, fiche);
    await parcourir(path.join(bibliotheque, d.name), bibliotheque, fichiers, d.name);
  }
  index = { racine: bibliotheque, packs, fichiers };
  return index;
}

const taille = (o: number) => (o > 1024 * 1024 ? `${(o / 1024 / 1024).toFixed(1)} Mo` : `${Math.ceil(o / 1024)} Ko`);

/** Cherche dans la bibliothèque. Sans mot (ou « * »), liste les packs. */
export async function chercherModeles(bibliotheque: string, mot: string): Promise<string> {
  const idx = await indexer(bibliotheque);
  const m = mot.trim().toLowerCase();
  if (!m || m === "*") {
    if (!idx.packs.size) return "La bibliothèque est vide.";
    return [...idx.packs].map(([nom, f]) => {
      const n = idx.fichiers.filter((x) => x.pack === nom).length;
      return `${nom}/ : ${n} fichiers · ${f ? `${f.nom}, par ${f.auteur}, licence ${f.licence}` : "SANS FICHE DE LICENCE (ne pas utiliser)"}`;
    }).join("\n");
  }
  const mots = m.split(/\s+/);
  const trouves = idx.fichiers.filter((x) => mots.every((w) => x.relatif.toLowerCase().includes(w)));
  if (!trouves.length) return `Rien ne contient « ${mot} ». Essaie un mot anglais (les fichiers sont nommés en anglais) ou « * » pour voir les packs.`;
  const lignes = trouves.slice(0, 60).map((x) => `${x.relatif} (${taille(x.octets)})`);
  if (trouves.length > 60) lignes.push(`… et ${trouves.length - 60} autres : précise ta recherche.`);
  return lignes.join("\n");
}

/** Le chemin dans la bibliothèque, sans pouvoir en sortir. */
function cheminBibliotheque(bibliotheque: string, relatif: string): { complet: string; pack: string } {
  const normal = relatif.replace(/\\/g, "/").replace(/^\.\//, "").replace(/\/+$/, "");
  if (!normal || path.isAbsolute(normal) || /^[a-zA-Z]:/.test(normal)) throw new ErreurOutil("Donne un chemin relatif à la bibliothèque, comme le montre chercher_modeles.");
  const base = path.resolve(bibliotheque);
  const complet = path.resolve(base, normal);
  if (!complet.startsWith(base + path.sep)) throw new ErreurOutil("Ce chemin sort de la bibliothèque.");
  return { complet, pack: normal.split("/")[0] };
}

export interface LigneRegistre {
  fichier: string;
  pack: string;
  auteur: string;
  licence: string;
  source: string;
  ia: boolean;
  ajoute_le: string;
}

/**
 * Copie un fichier (ou un dossier entier) de la bibliothèque dans le projet, et note sa licence.
 * Pour un modèle, les textures et .bin du même dossier viennent avec.
 */
export async function importerModele(
  racine: string,
  bibliotheque: string,
  source: string,
  destination: string,
  moteur: "unity" | "godot" = "unity",
): Promise<string> {
  const idx = await indexer(bibliotheque);
  const { complet, pack } = cheminBibliotheque(bibliotheque, source);
  const fiche = idx.packs.get(pack);
  if (fiche === undefined) throw new ErreurOutil(`Pack inconnu : ${pack}. Utilise chercher_modeles avec « * » pour voir les packs.`);
  if (!fiche) throw new ErreurOutil(`Le pack ${pack} n'a pas de fiche de licence : on ne peut pas l'utiliser dans un jeu vendu.`);
  if (!LICENCES_PERMISES.has(fiche.licence.toUpperCase().replace(/\s+/g, "-"))) {
    throw new ErreurOutil(`La licence du pack ${pack} (${fiche.licence}) n'est pas sûre pour un jeu vendu.`);
  }
  const dest = moteur === "unity" ? cheminSur(racine, destination, true) : cheminSurGodot(racine, destination);

  const info = await stat(complet).catch(() => {
    throw new ErreurOutil(`Introuvable dans la bibliothèque : ${source}`);
  });
  const aCopier: { de: string; vers: string }[] = [];
  if (info.isDirectory()) {
    const prefixe = path.relative(bibliotheque, complet).split(path.sep).join("/") + "/";
    for (const f of idx.fichiers.filter((x) => x.relatif.startsWith(prefixe))) {
      aCopier.push({ de: path.join(bibliotheque, f.relatif), vers: path.join(dest, f.relatif.slice(prefixe.length)) });
    }
  } else {
    aCopier.push({ de: complet, vers: path.join(dest, path.basename(complet)) });
    const ext = path.extname(complet).toLowerCase();
    if ([".fbx", ".obj", ".gltf", ".glb"].includes(ext)) {
      // Les textures et données à côté du modèle (souvent une seule palette de couleurs).
      const dossier = path.dirname(complet);
      for (const n of await readdir(dossier)) {
        const e = path.extname(n).toLowerCase();
        if ([".png", ".jpg", ".jpeg", ".tga", ".bin", ".mtl"].includes(e)) aCopier.push({ de: path.join(dossier, n), vers: path.join(dest, n) });
      }
    }
  }
  if (!aCopier.length) throw new ErreurOutil("Rien à copier (aucun modèle, texture ou son reconnu).");
  if (aCopier.length > MAX_FICHIERS_DOSSIER) throw new ErreurOutil(`Trop de fichiers (${aCopier.length}) : choisis un sous-dossier ou des fichiers précis.`);
  let octets = 0;
  for (const c of aCopier) octets += (await stat(c.de)).size;
  if (octets > MAX_OCTETS_IMPORT) throw new ErreurOutil(`Trop lourd (${taille(octets)}) : choisis seulement ce dont le jeu a besoin.`);

  for (const c of aCopier) {
    await mkdir(path.dirname(c.vers), { recursive: true });
    await copyFile(c.de, c.vers);
  }

  // Registre des licences : Assets/NavigxCredits.json + un CREDITS.md lisible.
  const dossierCredits = moteur === "unity" ? path.join(racine, "Assets") : racine;
  const fichierRegistre = path.join(dossierCredits, "NavigxCredits.json");
  let registre: LigneRegistre[] = [];
  try {
    registre = JSON.parse(await readFile(fichierRegistre, "utf8"));
  } catch {
    registre = [];
  }
  const maintenant = new Date().toISOString();
  for (const c of aCopier) {
    const fichier = path.relative(racine, c.vers).split(path.sep).join("/");
    registre = registre.filter((r) => r.fichier !== fichier);
    registre.push({ fichier, pack: fiche.nom, auteur: fiche.auteur, licence: fiche.licence, source: fiche.source, ia: !!fiche.ia, ajoute_le: maintenant });
  }
  await writeFile(fichierRegistre, JSON.stringify(registre, null, 2), "utf8");
  await writeFile(path.join(dossierCredits, "CREDITS.md"), creditsMarkdown(registre), "utf8");

  const premiers = aCopier.slice(0, 15).map((c) => path.relative(racine, c.vers).split(path.sep).join("/"));
  return (
    `Copié ${aCopier.length} fichier(s), ${taille(octets)}, du pack « ${fiche.nom} » (${fiche.licence}) :\n${premiers.join("\n")}` +
    (aCopier.length > 15 ? `\n… et ${aCopier.length - 15} autres.` : "") +
    (moteur === "unity"
      ? `\nUnity doit importer ces fichiers : lance ["recompile"], puis vérifie les réglages d'import (échelle, squelette) avant de t'en servir.`
      : `\nGodot doit importer ces fichiers : lance verifier, puis regarde le modèle avec voir_modele avant de t'en servir.`)
  );
}

export function creditsMarkdown(registre: LigneRegistre[]): string {
  const packs = new Map<string, LigneRegistre>();
  for (const r of registre) packs.set(r.pack, r);
  const lignes = ["# Crédits des assets", "", "Fait par Navigx. Liste de chaque pack utilisé dans le jeu, avec sa licence.", ""];
  for (const r of packs.values()) {
    const n = registre.filter((x) => x.pack === r.pack).length;
    lignes.push(`- **${r.pack}** par ${r.auteur} · licence ${r.licence} · ${r.source} · ${n} fichier(s)${r.ia ? " · fait avec l'IA (à déclarer sur Steam)" : ""}`);
  }
  lignes.push("");
  return lignes.join("\n");
}
