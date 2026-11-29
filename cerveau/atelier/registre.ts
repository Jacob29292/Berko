// Registre des licences + déclaration IA pour Steam, pour chaque asset fait par l'atelier.
// Même forme de ligne que le registre de la bibliothèque (mains/unity/bibliotheque.ts),
// pour que les mains d'un moteur puissent tout fusionner dans CREDITS.md.

export interface LigneRegistre {
  fichier: string;
  pack: string;
  auteur: string;
  licence: string;
  source: string;
  ia: boolean;
  ajoute_le: string;
}

const SOURCES: Record<string, string> = {
  openai: "https://openai.com/policies/terms-of-use",
  meshy: "https://www.meshy.ai/terms-of-use",
  trellis: "https://github.com/microsoft/TRELLIS.2 (licence MIT du modèle), roulé sur fal.ai",
};

export function ligneIA(fichier: string, nom: string, service: string, modele: string, quand = new Date()): LigneRegistre {
  return {
    fichier,
    pack: `Atelier Navigx : ${nom}`,
    auteur: `Généré par IA (${service}, ${modele}) avec le compte payant de Navigx`,
    licence: service === "trellis" ? "Sortie IA (modèle sous licence MIT)" : "Sortie IA (compte payant, usage commercial permis)",
    source: SOURCES[service] ?? service,
    ia: true,
    ajoute_le: quand.toISOString(),
  };
}

/** Texte prêt à copier dans la section « Divulgation de contenu IA » de Steamworks. */
export function declarationSteam(lignes: LigneRegistre[]): string {
  const ia = lignes.filter((l) => l.ia);
  if (!ia.length) return "Aucun contenu généré par IA dans ce jeu.";
  const outils = [...new Set(ia.map((l) => l.auteur.replace(/^Généré par IA \((.*)\).*$/, "$1")))];
  return [
    "# Déclaration de contenu IA (Steam)",
    "",
    "Type : contenu pré-généré (fait pendant le développement, pas pendant la partie).",
    "",
    "Texte proposé :",
    "",
    `> Some 3D models, textures and animations in this game were created with the help of AI tools (${outils.join("; ")}) and then reviewed and selected by the developer. No AI content is generated while you play.`,
    "",
    `Assets concernés (${ia.length}) :`,
    ...ia.map((l) => `- ${l.fichier} · ${l.auteur}`),
  ].join("\n");
}
