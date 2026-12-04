// L'« image cible » : avant de coder, Navigx génère 3 fausses captures du jeu fini.
// Le créateur choisit celle qui ressemble à SON jeu ; elle guide ensuite le style et la construction.
// Ce fichier ne connaît ni Unity ni Godot (cerveau), ni le service d'images (on reçoit une fonction).
import { readFile, mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import type { Fiche } from "./fiche.js";

export interface ImageCible {
  fichier: string;
  cout_usd: number;
  /** Le nom de la direction artistique de l'image (ex. « Low poly »). */
  direction?: string;
}

/** Nombre d'images par série, et de séries permises par partie (pour garder le coût bas). */
export const IMAGES_PAR_SERIE = 3;
export const SERIES_MAX = 3;

const ANGLES = [
  "Third-person over-the-shoulder game camera about 4 meters behind and slightly above the player character (seen from behind), in the main place of the game.",
  "Third-person game camera pulled back and higher, the player character small in the lower third, showing the layout of the main place, props and paths to explore.",
  "Third-person game camera low and to the side of the player character, objects of the game close to the camera.",
];

/** 3 directions artistiques vraiment différentes, pour que le créateur compare de vrais choix (pas 3 variantes). */
export const DIRECTIONS = [
  { nom: "Toon 3D", texte: "stylized 3D toon look rendered in 3D (visible volume, soft global illumination, not flat 2D): chunky hand-sculpted 3D shapes, cel-shaded lighting with soft color bands, thin outlines, rich but not neon colors, like a modern stylized action game for young adults" },
  { nom: "Low poly", texte: "low-poly 3D: simple faceted models with flat-shaded faces and almost no textures, a limited harmonious color palette, crisp real-time shadows, clean and readable" },
  { nom: "Semi-réaliste", texte: "semi-realistic stylized 3D: PBR materials with detailed textures (wood grain, stone, cobblestones, fabric), slightly exaggerated proportions, cinematic lighting, volumetric light and depth of field" },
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
  peint: "hand-painted stylized 3D, painterly textures with visible soft brush strokes, colored shadows, exaggerated chunky shapes",
};

/** La direction artistique de l'image numéro i : la 1re suit le style de la fiche (s'il existe), les 2 autres proposent autre chose. */
export function directionImageCible(fiche: Fiche, i: number): { nom: string; texte: string } {
  const s = fiche.style;
  if (i % 3 === 0 && s) {
    const texte = [
      `${s.direction}: ${s.description}`,
      RENDUS[s.rendu] ?? "",
      s.palette?.length ? `main colors ${s.palette.join(", ")}` : "",
      s.contour ? "thin dark outlines around 3D objects (outline shader)" : "",
    ].filter(Boolean).join("; ");
    return { nom: s.direction, texte };
  }
  return DIRECTIONS[i % 3];
}

const JEU_3D =
  "It must look like real-time 3D game graphics rendered by a modern game engine (polygonal models, shaders, real-time shadows, ambient occlusion, fog in the distance), " +
  "like a screenshot from an indie game on Steam made for young adults. NOT a drawing, NOT a painting, NOT concept art, NOT a children's book illustration, NOT a comic, NOT 2D. " +
  "Calm, readable composition with clear empty ground to walk on (not cluttered).";
const FIN =
  "A minimal game HUD: two or three small icons in the corners (no readable words). No logos, no watermark. " +
  "Original designs only: no famous characters, mascots or brands, and nothing resembling an existing game.";

function leJeu(fiche: Fiche): string {
  const c = fiche.concept;
  // L'ambiance donne le ton (drôle, sombre…), pas le style visuel : sinon « cartoon » donne un dessin pour enfants.
  return c ? `The game: "${c.titre}". ${c.pitch}. Tone of the game (not the visual style): ${c.ambiance}.` : "";
}

/** Demande sans image de départ (si le service ne sait pas retoucher une image). En anglais : les modèles d'images le comprennent mieux. */
export function promptImageCible(fiche: Fiche, i: number): string {
  const s = fiche.style;
  return [
    "In-game screenshot of a 3D video game running on PC, 16:9, as seen by the player while playing.",
    ANGLES[i % ANGLES.length],
    leJeu(fiche),
    `Visual style: ${directionImageCible(fiche, i).texte}.`,
    s ? `Lighting: ${ECLAIRAGES[s.eclairage] ?? ""}.` : "",
    JEU_3D,
    FIN,
  ].filter(Boolean).join(" ");
}

/** Demande pour repeindre une « maquette grise » (vraie scène 3D de jeu, caméra à la 3e personne) : le cadrage reste celui d'un vrai jeu. */
export function promptRetoucheImageCible(fiche: Fiche, i: number): string {
  const s = fiche.style;
  return [
    "This image is a grey placeholder scene (greybox) captured from a 3D game engine, with a third-person game camera.",
    "Turn it into a finished in-game screenshot of the PC game described below.",
    "Keep exactly the same camera position, angle, lens, horizon line and overall layout.",
    "Replace every grey shape with finished game art that fits this game: the white capsule in the foreground is the player character seen from behind; the grey buildings, the cubes and the round trees become this game's world, props and characters (change them freely if the game's world is not a village).",
    leJeu(fiche),
    `Visual style: ${directionImageCible(fiche, i).texte}.`,
    s ? `Lighting: ${ECLAIRAGES[s.eclairage] ?? ""}.` : "Lighting: pleasant late-afternoon sun with soft shadows.",
    JEU_3D,
    FIN,
  ].filter(Boolean).join(" ");
}

/** Les maquettes grises livrées avec Navigx (rendues avec Godot : outils/maquette-image-cible). */
export function fichierMaquette(i: number): string {
  return path.join(path.dirname(fileURLToPath(import.meta.url)), "image-cible", `maquette-${(i % 3) + 1}.jpg`);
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
