// La chaîne complète pour un personnage : image → 3D → squelette → animations.
// À chaque étape, le client dit J'aime / J'aime pas (avec une raison s'il veut).
// Environ 1 modèle IA sur 2 ou 3 est à refaire : c'est prévu ici, et tout est compté.
import { mkdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import type { Style } from "../fiche.js";
import { masquer } from "./cles.js";
import { demandeAccessoire, demandeImage, type DemandeAsset } from "./demande.js";
import { verifierGlb, type Verif3D } from "./verif3d.js";
import { declarationSteam, ligneIA, type LigneRegistre } from "./registre.js";
import { ErreurAtelier, type Fetch, type Resultat, type Service3D, type ServiceAnimation, type ServiceImage, type ServiceRig } from "./types.js";

export type Etape = "image" | "modele3d" | "rig" | "animation";

export interface Avis {
  aime: boolean;
  /** Pourquoi le client n'aime pas, en ses mots (sert à corriger l'essai suivant). */
  raison?: string;
}

export interface Essai {
  etape: Etape;
  detail?: string;
  numero: number;
  service: string;
  modele: string;
  cout_usd: number;
  cout_estime: boolean;
  secondes: number;
  aime: boolean | null;
  raison?: string;
  erreur?: string;
  fichier?: string;
  /** Vérifications automatiques du modèle 3D (triangles, échelle, sens, matériaux). */
  verif?: Verif3D;
}

export interface Rapport {
  nom: string;
  dossier: string;
  essais: Essai[];
  cout_total_usd: number;
  cout_garde_usd: number;
  refaits: number;
  fichiers: string[];
  registre: LigneRegistre[];
  termine: boolean;
  arret?: string;
  /** Les accessoires faits à part, et l'os où les coller (aussi écrits dans morceaux.json). */
  accessoires?: { nom: string; fichier: string; os: string }[];
}

export interface OptionsChaine {
  demande: DemandeAsset;
  style: Style;
  dossier: string;
  image: ServiceImage;
  /** Service 3D par défaut (TRELLIS.2), puis le secours (Meshy) quand le client n'aime pas. */
  modeles3d: Service3D[];
  rig?: ServiceRig;
  animation?: ServiceAnimation;
  animations?: string[];
  hauteur_m?: number;
  /** verif : les vérifications automatiques du modèle 3D (absent pour une image). */
  valider: (etape: Etape, r: Resultat, fichier: string, essai: number, verif?: Verif3D) => Promise<Avis>;
  max_essais?: number;
  /** L'image cible du jeu (ou une image d'ambiance) : sert de référence de style pour chaque image de concept. */
  reference?: { octets: Buffer; type: "image/png" | "image/jpeg" };
  /** Vérif oui/non de l'image de concept avant de payer la 3D (problèmes trouvés ; vide = OK). */
  verifierImage?: (png: Buffer, d: DemandeAsset) => Promise<{ problemes: string[]; cout_usd: number }>;
  /** Une image de concept déjà faite (data: URL) : on saute l'étape image, sans la repayer. */
  image_existante?: string;
  fetch?: Fetch;
  maintenant?: () => number;
}

function slug(s: string): string {
  return (
    s
      .normalize("NFD")
      .replace(/[̀-ͯ]/g, "")
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, "-")
      .replace(/^-|-$/g, "")
      .slice(0, 40) || "asset"
  );
}

async function telecharger(f: Fetch, url: string, vers: string): Promise<void> {
  let octets: Buffer;
  if (url.startsWith("data:")) {
    octets = Buffer.from(url.slice(url.indexOf(",") + 1), "base64");
  } else {
    const r = await f(url);
    if (!r.ok) throw new ErreurAtelier(`Téléchargement impossible (${r.status}).`);
    octets = Buffer.from(await r.arrayBuffer());
  }
  await mkdir(path.dirname(vers), { recursive: true });
  await writeFile(vers, octets);
}

export async function fabriquerPersonnage(o: OptionsChaine): Promise<Rapport> {
  const f = o.fetch ?? fetch;
  const horloge = o.maintenant ?? Date.now;
  const max = o.max_essais ?? 3;
  const dossier = path.join(o.dossier, slug(o.demande.nom));
  const rapport: Rapport = {
    nom: o.demande.nom,
    dossier,
    essais: [],
    cout_total_usd: 0,
    cout_garde_usd: 0,
    refaits: 0,
    fichiers: [],
    registre: [],
    termine: false,
  };

  /** Fait une étape jusqu'à ce que le client aime, ou jusqu'au maximum d'essais. */
  async function etape(
    nom: Etape,
    fichierBase: string,
    faire: (essai: number, corrections: string[]) => Promise<Resultat>,
    detail?: string,
    serviceDe?: (essai: number) => string,
    categorie: "personnage" | "objet" = o.demande.categorie,
    demandeVerif: DemandeAsset = o.demande,
  ) {
    const corrections: string[] = [];
    for (let n = 1; n <= max; n++) {
      const debut = horloge();
      const essai: Essai = { etape: nom, detail, numero: n, service: "?", modele: "?", cout_usd: 0, cout_estime: false, secondes: 0, aime: null };
      rapport.essais.push(essai);
      let r: Resultat;
      try {
        r = await faire(n, corrections);
      } catch (e) {
        essai.erreur = masquer(String((e as Error).message ?? e));
        essai.secondes = (horloge() - debut) / 1000;
        if (n === max) throw e;
        // Clé refusée ou plus de crédits : on réessaie seulement si l'essai suivant change de service.
        if (e instanceof ErreurAtelier && e.fatale && (!serviceDe || serviceDe(n + 1) === serviceDe(n))) throw e;
        continue;
      }
      Object.assign(essai, { service: r.service, modele: r.modele, cout_usd: r.cout_usd, cout_estime: r.cout_estime });
      rapport.cout_total_usd += r.cout_usd;
      const ext = nom === "image" ? ".png" : ".glb";
      const fichier = path.join(dossier, `${fichierBase}${n > 1 ? `-essai${n}` : ""}${ext}`);
      await telecharger(f, r.url, fichier);
      essai.fichier = path.relative(o.dossier, fichier).split(path.sep).join("/");
      essai.secondes = (horloge() - debut) / 1000;
      if (ext === ".glb") {
        essai.verif = await verifierGlb(fichier, {
          categorie,
          hauteur_m: nom === "modele3d" || categorie === "objet" ? undefined : o.hauteur_m ?? 1.7,
          squelette: nom === "rig" || nom === "animation",
          animations: nom === "animation",
        }).catch(
          (e) => ({ triangles: 0, taille_m: [0, 0, 0] as [number, number, number], bas_m: 0, textures: 0, problemes: [`Fichier illisible : ${(e as Error).message}`] }),
        );
      }
      if (ext === ".png" && o.verifierImage && n < max) {
        // Image ratée = 3D ratée : on la refait tout de suite, sans payer la 3D ni déranger le client.
        const vi = await o.verifierImage(await readFile(fichier), demandeVerif);
        rapport.cout_total_usd += vi.cout_usd;
        if (vi.problemes.length) {
          essai.aime = false;
          essai.raison = `Vérif auto de l'image : ${vi.problemes.join("; ")}`;
          rapport.refaits++;
          corrections.push(...vi.problemes);
          continue;
        }
      }
      const avis = await o.valider(nom, r, fichier, n, essai.verif);
      essai.aime = avis.aime;
      essai.raison = avis.raison;
      if (avis.aime) {
        rapport.cout_garde_usd += r.cout_usd;
        rapport.fichiers.push(essai.fichier);
        rapport.registre.push(ligneIA(essai.fichier, o.demande.nom, r.service, r.modele));
        return r;
      }
      rapport.refaits++;
      if (avis.raison) corrections.push(avis.raison);
    }
    throw new ErreurAtelier(`${nom} : pas réussi en ${max} essais. On arrête pour ne pas gaspiller.`);
  }

  const REF = "The attached image is ONLY an art style reference for this game (colors, brushwork, shading, proportions, level of detail). " +
    "Do NOT copy its scene, framing, camera or characters: make a brand new image as described below.\n";
  const faireImage = (demande: string) =>
    o.reference && o.image.retoucher ? o.image.retoucher(o.reference.octets, o.reference.type, REF + demande) : o.image.image(demande);
  try {
    const image: Resultat = o.image_existante
      ? { url: o.image_existante, service: "openai", modele: "image existante", cout_usd: 0, cout_estime: false }
      : await etape("image", "concept", (_n, corr) =>
      faireImage(demandeImage({ ...o.demande, corrections: [...(o.demande.corrections ?? []), ...corr] }, o.style)),
    );
    if (!o.modeles3d.length) {
      // Pas encore de service 3D (clé manquante) : on s'arrête à l'image, c'est déjà un test utile.
      rapport.termine = true;
      rapport.arret = "Image seulement : aucun service 3D configuré.";
      throw null;
    }
    // Essai 1 : le service par défaut (le moins cher). Ensuite : le secours.
    const service3d = (n: number) => o.modeles3d[Math.min(n - 1, o.modeles3d.length - 1)];
    const modele = await etape("modele3d", "modele", (n) => service3d(n).modele3d(image.url, o.demande.categorie === "objet" ? 3000 : undefined), undefined, (n) => service3d(n).nom);
    if (o.demande.categorie === "personnage" && o.rig) {
      const rig = await etape("rig", "rig", () => o.rig!.rig(modele, o.hauteur_m ?? 1.7));
      for (const a of o.animations ?? []) {
        if (!o.animation) break;
        await etape("animation", `anim-${slug(a)}`, () => o.animation!.animer(rig, a), a);
      }
    }
    // Les accessoires (sac, chapeau, arme) : chacun fait à part, sans rig, pour être collé à un os dans le jeu.
    for (const acc of o.demande.categorie === "personnage" ? o.demande.accessoires ?? [] : []) {
      const d = demandeAccessoire(acc, o.demande, o.hauteur_m ?? 1.7);
      const base = `accessoire-${slug(acc.nom)}`;
      const img = await etape("image", `${base}-concept`, (_n, corr) => faireImage(demandeImage({ ...d, corrections: corr }, o.style)), acc.nom, undefined, "objet", d);
      await etape("modele3d", base, (n) => service3d(n).modele3d(img.url, 3000), acc.nom, (n) => service3d(n).nom, "objet");
      const garde = rapport.fichiers.at(-1)!;
      (rapport.accessoires ??= []).push({ nom: acc.nom, fichier: garde, os: acc.os });
    }
    rapport.termine = true;
  } catch (e) {
    if (e !== null) rapport.arret = masquer(String((e as Error).message ?? e));
  }

  await mkdir(dossier, { recursive: true });
  await writeFile(path.join(dossier, "rapport.json"), JSON.stringify(rapport, null, 2), "utf8");
  if (rapport.accessoires?.length) {
    await writeFile(path.join(dossier, "morceaux.json"), JSON.stringify({ personnage: o.demande.nom, accessoires: rapport.accessoires }, null, 2), "utf8");
  }
  await writeFile(path.join(dossier, "registre-licences.json"), JSON.stringify(rapport.registre, null, 2), "utf8");
  await writeFile(path.join(dossier, "DECLARATION-IA-STEAM.md"), declarationSteam(rapport.registre) + "\n", "utf8");
  return rapport;
}

/** Résumé lisible du coût et de la qualité, pour mesurer. */
export function resume(r: Rapport): string {
  const parEtape = new Map<string, { essais: number; aimes: number; cout: number; sec: number }>();
  for (const e of r.essais) {
    const k = e.etape + (e.detail ? ` (${e.detail})` : "");
    const s = parEtape.get(k) ?? { essais: 0, aimes: 0, cout: 0, sec: 0 };
    s.essais++;
    if (e.aime) s.aimes++;
    s.cout += e.cout_usd;
    s.sec += e.secondes;
    parEtape.set(k, s);
  }
  const estime = r.essais.some((e) => e.cout_estime) ? " (en partie estimé)" : "";
  return [
    `${r.nom} : ${r.termine ? `terminé${r.arret ? ` (${r.arret})` : ""}` : `arrêté (${r.arret})`}`,
    ...[...parEtape].map(([k, s]) => `- ${k} : ${s.essais} essai(s), ${s.aimes} gardé(s), ${s.cout.toFixed(2)} $, ${Math.round(s.sec)} s`),
    `Coût total : ${r.cout_total_usd.toFixed(2)} $ US${estime}, dont ${(r.cout_total_usd - r.cout_garde_usd).toFixed(2)} $ en essais refaits (${r.refaits}).`,
  ].join("\n");
}
