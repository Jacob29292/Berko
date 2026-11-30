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
  peint: "hand-painted stylized look, soft painterly color variations, slightly exaggerated chunky proportions",
};

/** Un objet rigide porté par le personnage (sac, chapeau, arme) : fait à part, puis collé à un os dans le jeu. */
export interface Accessoire {
  nom: string;
  description: string;
  /** L'os où le coller : tete, dos, hanches, main_droite, main_gauche… (voir NavigxPerso). */
  os: string;
}

export interface DemandeAsset {
  nom: string;
  description: string;
  categorie: "personnage" | "objet";
  /** Ce que le client ne veut PAS voir (case « Je veux PAS »). */
  pas_voulu?: string[];
  /** Les raisons des « J'aime pas » précédents, pour corriger le tir. */
  corrections?: string[];
  /** Personnage : les accessoires faits à part (le corps ne les porte pas). */
  accessoires?: Accessoire[];
}

/** La demande pour un accessoire : un objet seul, dans le style du personnage, à la bonne taille. */
export function demandeAccessoire(a: Accessoire, perso: DemandeAsset, hauteur_m = 1.7): DemandeAsset {
  return {
    nom: a.nom,
    description: `${a.description}. It is a separate accessory for the character "${perso.nom}" (${perso.description}), worn on the ${a.os.replace("_", " ")}, sized for a ${hauteur_m} m tall character. Only the object, nobody wearing it, no straps hanging loose.`,
    categorie: "objet",
    pas_voulu: perso.pas_voulu,
  };
}

export function demandeImage(d: DemandeAsset, style: Style): string {
  const morceaux = [
    `Concept art for a 3D video game ${d.categorie === "personnage" ? "character" : "prop"}: ${d.nom}. ${d.description}`,
    `Art direction: ${style.direction}. ${style.description}`,
    `Rendering: ${RENDUS[style.rendu]}${style.contour ? ", dark outline around shapes" : ""}.`,
    `Main colors: ${style.palette.join(", ")}.`,
    d.categorie === "personnage" && style.proportions ? `Character proportions for the whole game: ${style.proportions}.` : "",
    // La texture doit être la couleur seule : le shader du jeu ajoute les ombres (sinon elles sonnent faux quand la lumière change).
    "Flat even lighting on the subject, colors without baked shadows or highlights (albedo only).",
    d.categorie === "personnage"
      ? "Single character only, full body from head to feet, front view, standing in a neutral A-pose with arms slightly away from the body and legs slightly apart, both hands fully visible with open relaxed fingers with five fingers each, empty hands, feet flat on the ground, no weapon, no cape, no long skirt, no wide shoulder armor."
      : "Single object only, whole object visible, three-quarter view.",
    // Ce qui se déforme mal au rig ou en 3D (vidéos de la recherche) : pointes fines, pièces flottantes, cheveux en mèches.
    "Simple readable design with clear chunky shapes: no thin spikes, no floating or loose parts, no long thin hair strands, no tiny details; clothing close to the body.",
    `Game-ready for a real-time 3D game: about ${d.categorie === "personnage" ? "10,000" : "3,000"} triangles, so keep the silhouette simple.`,
    "Square image, subject centered and filling about 80% of the height. Plain light grey background, even studio lighting, no scenery, no text, no logo, no cast shadow, nothing cut off by the frame.",
    "Original design: do not copy any existing character, brand or game.",
  ];
  if (d.categorie === "personnage" && d.accessoires?.length) {
    morceaux.push(`The character does NOT wear or hold any of these (they are separate 3D pieces made later): ${d.accessoires.map((a) => a.nom).join(", ")}. Leave their place empty.`);
  }
  if (d.corrections?.length) morceaux.push(`Fix these problems from the last try: ${d.corrections.join("; ")}.`);
  if (d.pas_voulu?.length) morceaux.push(`Avoid: ${d.pas_voulu.join(", ")}.`);
  return morceaux.filter(Boolean).join("\n");
}
