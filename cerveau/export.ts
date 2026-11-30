// Transforme la fiche en documents : un plan lisible (Markdown) et un fichier
// de données (JSON) que la future partie Unity (ou Godot) de Navigx lira.
// Aucun appel à l'IA ici : c'est gratuit.
import type { Partie } from "./tour.js";

const TEXTES = {
  fr: {
    plan_de: "Plan de jeu",
    fait_avec: "Fait avec Navigx le",
    concept: "Le concept",
    pitch: "En une phrase",
    joueurs: "Joueurs",
    plateforme: "Plateforme",
    ambiance: "Ambiance",
    genres: "Jeux qui inspirent le genre",
    unique: "Ce qui le rend unique",
    boucle: "La boucle de jeu",
    s30: "Toutes les 30 secondes",
    m5: "Toutes les 5 minutes",
    soiree: "Pendant une soirée",
    rejoue: "Pourquoi on rejoue",
    moments: "Les moments forts",
    surprises: "Ce qui surprend",
    forts: "Les moments qu'on raconte",
    interactions: "Avec les autres et le monde",
    style: "Le style visuel",
    rendus: { realiste: "réaliste", doux: "doux", toon: "toon (ombres en aplats)", plat: "couleurs plates", retro: "rétro", peint: "peint à la main" } as Record<string, string>,
    eclairages: { matin: "matin", jour: "plein jour", soir: "soir", nuit: "nuit", interieur: "intérieur" } as Record<string, string>,
    s_rendu: "Rendu", s_eclairage: "Éclairage", s_palette: "Palette", s_contour: "Contour", oui: "oui", non: "non",
    contenu: "Le contenu",
    essentiel: "Essentiel",
    plus_tard: "Plus tard",
    coupe: "Coupé (pour l'instant)",
    plan: "Le plan de production",
    objectif: "Objectif",
    tester: "Comment tester",
    semaines: "semaine(s)",
    total: "Total estimé",
    alertes: "À surveiller",
    vide: "Pas encore décidé.",
    sans_titre: "Jeu sans titre",
  },
  en: {
    plan_de: "Game plan",
    fait_avec: "Made with Navigx on",
    concept: "The concept",
    pitch: "In one sentence",
    joueurs: "Players",
    plateforme: "Platform",
    ambiance: "Mood",
    genres: "Games that inspire the genre",
    unique: "What makes it unique",
    boucle: "The game loop",
    s30: "Every 30 seconds",
    m5: "Every 5 minutes",
    soiree: "Over an evening",
    rejoue: "Why people replay",
    moments: "Highlights",
    surprises: "Surprises",
    forts: "Moments people retell",
    interactions: "With others and the world",
    style: "Visual style",
    rendus: { realiste: "realistic", doux: "soft", toon: "toon (flat shadows)", plat: "flat colors", retro: "retro", peint: "hand-painted" } as Record<string, string>,
    eclairages: { matin: "morning", jour: "daylight", soir: "evening", nuit: "night", interieur: "indoor" } as Record<string, string>,
    s_rendu: "Rendering", s_eclairage: "Lighting", s_palette: "Palette", s_contour: "Outline", oui: "yes", non: "no",
    contenu: "Content",
    essentiel: "Essential",
    plus_tard: "Later",
    coupe: "Cut (for now)",
    plan: "Production plan",
    objectif: "Goal",
    tester: "How to test",
    semaines: "week(s)",
    total: "Estimated total",
    alertes: "Watch out",
    vide: "Not decided yet.",
    sans_titre: "Untitled game",
  },
} as const;

const liste = (items: readonly string[]) => items.map((i) => `- ${i}`).join("\n");

export function ficheEnMarkdown(partie: Partie): string {
  const t = TEXTES[partie.langue] ?? TEXTES.fr;
  const f = partie.fiche;
  const l: string[] = [];
  const date = partie.cree_le.slice(0, 10);

  l.push(`# ${t.plan_de} : ${f.concept?.titre || t.sans_titre}`, "", `_${t.fait_avec} ${date}_`, "");

  l.push(`## ${t.concept}`, "");
  if (f.concept) {
    const c = f.concept;
    l.push(`**${t.pitch}** : ${c.pitch}`, "");
    l.push(`- **${t.joueurs}** : ${c.joueurs}`, `- **${t.plateforme}** : ${c.plateforme}`, `- **${t.ambiance}** : ${c.ambiance}`);
    if (c.genres_inspirants.length) l.push(`- **${t.genres}** : ${c.genres_inspirants.join(", ")}`);
    l.push(`- **${t.unique}** : ${c.ce_qui_le_rend_unique}`, "");
  } else l.push(t.vide, "");

  l.push(`## ${t.boucle}`, "");
  if (f.boucle) {
    const b = f.boucle;
    l.push(`- **${t.s30}** : ${b.trente_secondes}`, `- **${t.m5}** : ${b.cinq_minutes}`, `- **${t.soiree}** : ${b.une_soiree}`, `- **${t.rejoue}** : ${b.pourquoi_on_rejoue}`, "");
  } else l.push(t.vide, "");

  l.push(`## ${t.moments}`, "");
  if (f.moments) {
    const m = f.moments;
    if (m.surprises.length) l.push(`**${t.surprises}**`, liste(m.surprises), "");
    if (m.moments_forts.length) l.push(`**${t.forts}**`, liste(m.moments_forts), "");
    if (m.interactions.length) l.push(`**${t.interactions}**`, liste(m.interactions), "");
  } else l.push(t.vide, "");

  l.push(`## ${t.style}`, "");
  if (f.style) {
    const s = f.style;
    l.push(
      `**${s.direction}** : ${s.description}`, "",
      `- **${t.s_rendu}** : ${t.rendus[s.rendu] ?? s.rendu}`,
      `- **${t.s_eclairage}** : ${t.eclairages[s.eclairage] ?? s.eclairage}`,
      `- **${t.s_palette}** : ${s.palette.join(", ")}`,
      `- **${t.s_contour}** : ${s.contour ? t.oui : t.non}`, "",
    );
  } else l.push(t.vide, "");

  l.push(`## ${t.contenu}`, "");
  if (f.contenu?.length) {
    for (const prio of ["essentiel", "plus_tard", "coupe"] as const) {
      const items = f.contenu.filter((e) => e.priorite === prio);
      if (!items.length) continue;
      l.push(`### ${t[prio]}`, "");
      l.push(liste(items.map((e) => `**${e.nom}** (${e.categorie}) : ${e.note}`)), "");
    }
  } else l.push(t.vide, "");

  l.push(`## ${t.plan}`, "");
  if (f.plan?.length) {
    const etapes = [...f.plan].sort((a, b) => a.numero - b.numero);
    for (const e of etapes) {
      l.push(`### ${e.numero}. ${e.titre} (${e.semaines} ${t.semaines})`, "");
      l.push(`- **${t.objectif}** : ${e.objectif}`, `- **${t.tester}** : ${e.comment_tester}`);
      for (const v of e.verifications ?? []) l.push(`  - [ ] ${v}`);
      l.push("");
    }
    const total = etapes.reduce((s, e) => s + e.semaines, 0);
    l.push(`**${t.total}** : ${total} ${t.semaines}`, "");
  } else l.push(t.vide, "");

  if (f.alertes?.length) {
    l.push(`## ${t.alertes}`, "", liste(f.alertes.map((a) => `**${a.type}** : ${a.texte}`)), "");
  }
  return l.join("\n");
}

/** Le fichier que les « mains » (Unity, plus tard Godot) liront. */
export function ficheEnJson(partie: Partie): string {
  return JSON.stringify(
    {
      format: "navigx-plan",
      version: partie.version,
      cree_le: partie.cree_le,
      langue: partie.langue,
      etape: partie.etape,
      fiche: partie.fiche,
    },
    null,
    2,
  );
}
