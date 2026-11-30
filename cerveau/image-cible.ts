// L'« image cible » : avant de coder, Navigx génère 3 fausses captures du jeu fini.
// Le créateur choisit celle qui ressemble à SON jeu ; elle guide ensuite le style et la construction.
// Ce fichier ne connaît ni Unity ni Godot (cerveau), ni le service d'images (on reçoit une fonction).
import { readFile, mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import type { Fiche } from "./fiche.js";

export interface ImageCible {
  fichier: string;
  cout_usd: number;
}

/** Nombre d'images par série, et de séries permises par partie (pour garder le coût bas). */
export const IMAGES_PAR_SERIE = 3;
export const SERIES_MAX = 3;

const ANGLES = [
  "Third-person gameplay view from behind and slightly above the main character, who is mid-action in the main place of the game.",
  "Wide establishing gameplay view of the main place of the game, showing the layout, props and atmosphere, a small player character visible.",
  "Dynamic gameplay moment from the game's most memorable situation, camera close to the action, lots going on.",
];

const ECLAIRAGES: Record<string, string> = {
  matin: "soft early-morning light, long gentle shadows",
  jour: "bright daylight, clear sky",
  soir: "warm golden sunset light, long shadows",
  nuit: "night time, moonlight and warm artificial lights",
  interieur: "indoor lighting from lamps and windows",
};

const RENDUS: Record<string, string> = {
  realiste: "realistic materials and lighting",
  doux: "soft stylized shading, gentle gradients",
  toon: "cel-shaded toon rendering with flat shadow bands",
  plat: "flat colors, almost no shading, clean low-poly shapes",
  retro: "retro look with a limited color palette and slight pixelation",
};

/** Le texte envoyé au générateur d'images pour la capture numéro i (0, 1 ou 2). En anglais : les modèles d'images le comprennent mieux. */
export function promptImageCible(fiche: Fiche, i: number): string {
  const c = fiche.concept;
  const s = fiche.style;
  const moment = fiche.moments?.moments_forts?.[i % Math.max(1, fiche.moments?.moments_forts?.length ?? 1)] ?? fiche.moments?.surprises?.[0];
  const morceaux = [
    "A screenshot of an original 3D video game for PC, in-game footage, 16:9 framing.",
    ANGLES[i % ANGLES.length],
    c ? `Game: "${c.titre}". ${c.pitch}. Mood: ${c.ambiance}.` : "",
    moment && i === 2 ? `The moment shown: ${moment}.` : "",
    s ? `Art direction: ${s.direction}. ${s.description}` : "",
    s ? `${RENDUS[s.rendu] ?? ""}; ${ECLAIRAGES[s.eclairage] ?? ""}.` : "",
    s?.palette?.length ? `Main colors: ${s.palette.join(", ")}.` : "",
    s?.contour ? "Thin dark ink outlines around objects." : "",
    "Looks like a real indie game made in a modern 3D engine, readable shapes, believable scale.",
    "No text, no UI, no HUD, no logos, no watermark. Original design, not resembling any existing game, character or brand.",
  ];
  return morceaux.filter(Boolean).join(" ");
}

export function dossierImagesCibles(dossierParties: string, id: string): string {
  return path.join(dossierParties, "images-cibles", id);
}

/** Enregistre une image reçue en data:image/…;base64,… et renvoie le nom du fichier (avec la bonne extension). */
export async function sauverImageCible(dossier: string, base: string, url: string): Promise<string> {
  const m = /^data:image\/(png|jpeg);base64,(.+)$/.exec(url);
  if (!m) throw new Error("L'image reçue n'est pas un PNG ni un JPEG.");
  const nom = `${base}.${m[1] === "jpeg" ? "jpg" : "png"}`;
  await mkdir(dossier, { recursive: true });
  await writeFile(path.join(dossier, nom), Buffer.from(m[2], "base64"));
  return nom;
}

export const NOM_IMAGE_CIBLE = /^[\w-]+\.(png|jpg)$/;

export interface ImageEnBase64 {
  media_type: "image/png" | "image/jpeg";
  data: string;
}

/** L'image choisie, en base64 (pour la montrer à Claude pendant la construction), ou null. */
export async function lireImageChoisie(dossierParties: string, partie: { id: string; images_cibles?: ImageCible[]; image_cible?: number | null }): Promise<ImageEnBase64 | null> {
  const n = partie.image_cible;
  const img = n != null ? partie.images_cibles?.[n] : undefined;
  if (!img || !NOM_IMAGE_CIBLE.test(img.fichier)) return null;
  try {
    const data = (await readFile(path.join(dossierImagesCibles(dossierParties, partie.id), img.fichier))).toString("base64");
    return { media_type: img.fichier.endsWith(".jpg") ? "image/jpeg" : "image/png", data };
  } catch {
    return null;
  }
}
