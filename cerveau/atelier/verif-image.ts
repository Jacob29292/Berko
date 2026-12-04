// Vérification oui/non de l'image de concept AVANT de payer la 3D (recherche n° 2) :
// une image ratée (pas en A-pose, mains cachées, coupée, décor) donne un modèle 3D raté, payé pour rien.
// Un Claude (vision) répond à quelques questions fixes. Coût : environ 1 cent par image.
import { cle } from "./cles.js";
import type { Fetch } from "./types.js";
import type { DemandeAsset } from "./demande.js";

export const MODELE_VERIF_IMAGE = "claude-sonnet-5-5";

export function questionsImage(d: DemandeAsset): string[] {
  const communes = [
    "Is there exactly ONE subject, fully visible (nothing cut off by the frame)?",
    "Is the background plain and empty (no scenery, no text, no logo)?",
  ];
  if (d.categorie !== "personnage") return communes;
  return [
    ...communes,
    "Is the character seen from the front, standing, full body from head to feet?",
    "Are the arms held slightly away from the body (A-pose), not touching the torso?",
    "Are both hands visible, open and empty?",
    "Are the legs slightly apart and the feet flat?",
    ...(d.accessoires?.length ? [`Is the character free of these items: ${d.accessoires.map((a) => a.nom).join(", ")}?`] : []),
  ];
}

/** Renvoie les problèmes trouvés (vide = l'image est bonne). En cas de panne, ne bloque pas. */
export function verifImageClaude(f: Fetch, env: NodeJS.ProcessEnv = process.env) {
  return async (png: Buffer, d: DemandeAsset): Promise<{ problemes: string[]; cout_usd: number }> => {
    const questions = questionsImage(d);
    const texte =
      `Check this concept image before it is turned into a 3D model. Answer each question with yes or no.\n` +
      questions.map((q, i) => `${i + 1}. ${q}`).join("\n") +
      `\nReply ONLY with JSON: {"answers": [{"n": 1, "yes": true, "why": "short reason if no"}, ...]}`;
    try {
      const r = await f("https://api.anthropic.com/v1/messages", {
        method: "POST",
        headers: { "content-type": "application/json", "x-api-key": cle("anthropic", env), "anthropic-version": "2023-06-01" },
        body: JSON.stringify({
          model: MODELE_VERIF_IMAGE,
          max_tokens: 600,
          messages: [{ role: "user", content: [
            { type: "image", source: { type: "base64", media_type: "image/png", data: png.toString("base64") } },
            { type: "text", text: texte },
          ] }],
        }),
      });
      if (!r.ok) return { problemes: [], cout_usd: 0 };
      const j = (await r.json()) as { content?: { type: string; text?: string }[]; usage?: { input_tokens?: number; output_tokens?: number } };
      const cout_usd = ((j.usage?.input_tokens ?? 0) * 2 + (j.usage?.output_tokens ?? 0) * 10) / 1_000_000;
      const brut = (j.content ?? []).map((b) => b.text ?? "").join("").match(/\{[\s\S]*\}/);
      if (!brut) return { problemes: [], cout_usd };
      const reps = (JSON.parse(brut[0]).answers ?? []) as { n: number; yes: boolean; why?: string }[];
      const problemes = reps.filter((x) => x.yes === false && questions[x.n - 1])
        .map((x) => `${questions[x.n - 1].replace(/\?$/, "")}: no${x.why ? ` (${x.why})` : ""}`);
      return { problemes, cout_usd };
    } catch {
      return { problemes: [], cout_usd: 0 };
    }
  };
}
