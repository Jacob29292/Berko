// Écrit la demande d'image à partir de la fiche de style choisie par le client.
// Jamais de style imposé : tout vient de la fiche. On ajoute seulement ce qui aide
// l'étape suivante (modèle 3D) : un seul personnage, en entier, de face, fond uni.
import type { Style } from "../fiche.js";

const RENDUS: Record<Style["rendu"], string> = {
  realiste: "realistic materials and proportions",
  doux: "soft lighting, gentle painted shading",
  toon: "toon shading with flat shadow bands",
  plat: "flat colors, almost no shading",
  retro: "limited color palette, retro low-detail look",
};

export interface DemandeAsset {
  nom: string;
  description: string;
  categorie: "personnage" | "objet";
  /** Ce que le client ne veut PAS voir (case « Je veux PAS »). */
  pas_voulu?: string[];
  /** Les raisons des « J'aime pas » précédents, pour corriger le tir. */
  corrections?: string[];
}

export function demandeImage(d: DemandeAsset, style: Style): string {
  const morceaux = [
    `Concept art for a 3D video game ${d.categorie === "personnage" ? "character" : "prop"}: ${d.nom}. ${d.description}`,
    `Art direction: ${style.direction}. ${style.description}`,
    `Rendering: ${RENDUS[style.rendu]}${style.contour ? ", dark outline around shapes" : ""}.`,
    `Main colors: ${style.palette.join(", ")}.`,
    d.categorie === "personnage"
      ? "Single character only, full body from head to feet, front view, standing in a neutral A-pose with arms slightly away from the body, empty hands."
      : "Single object only, whole object visible, three-quarter view.",
    "Plain light grey background, no scenery, no text, no logo, no cast shadow, nothing cut off by the frame.",
    "Original design: do not copy any existing character, brand or game.",
  ];
  if (d.corrections?.length) morceaux.push(`Fix these problems from the last try: ${d.corrections.join("; ")}.`);
  if (d.pas_voulu?.length) morceaux.push(`Avoid: ${d.pas_voulu.join(", ")}.`);
  return morceaux.join("\n");
}
