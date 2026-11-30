// Image de concept avec l'API d'images d'OpenAI (le modèle derrière ChatGPT).
// Doc : https://developers.openai.com/api/docs/guides/image-generation
import { cle } from "./cles.js";
import { json } from "./http.js";
import { prix } from "./prix.js";
import type { Fetch, ServiceImage } from "./types.js";

export function openaiImage(f: Fetch = fetch, env: NodeJS.ProcessEnv = process.env): ServiceImage {
  const modele = env.NAVIGX_MODELE_IMAGE?.trim() || "gpt-image-1.5";
  const qualite = env.NAVIGX_QUALITE_IMAGE?.trim() || "medium";
  async function lire(r: any, format: "png" | "jpeg") {
    const b64 = r?.data?.[0]?.b64_json;
    const url = b64 ? `data:image/${format};base64,${b64}` : r?.data?.[0]?.url;
    if (!url) throw new Error("OpenAI n'a pas renvoyé d'image.");
    const p = prix(env);
    const u = r.usage;
    const parJetons = u && p.openai_usd_par_million_sortie > 0;
    const cout = parJetons
      ? ((u.output_tokens ?? 0) * p.openai_usd_par_million_sortie + (u.input_tokens ?? 0) * p.openai_usd_par_million_entree) / 1_000_000
      : p.openai_usd_par_image;
    return { url, service: "openai", modele, cout_usd: cout, cout_estime: !parJetons };
  }
  return {
    nom: "openai",
    async image(demande, taille = "1024x1024", format: "png" | "jpeg" = "png") {
      const r = await json(
        f,
        "https://api.openai.com/v1/images/generations",
        {
          method: "POST",
          headers: { Authorization: `Bearer ${cle("openai", env)}`, "Content-Type": "application/json" },
          body: JSON.stringify({ model: modele, prompt: demande, size: taille, quality: qualite, n: 1, ...(format === "jpeg" ? { output_format: "jpeg", output_compression: 85 } : {}) }),
        },
        "OpenAI",
      );
      return lire(r, format);
    },
    async retoucher(depart, typeDepart, demande, taille = "1024x1024", format: "png" | "jpeg" = "png") {
      const corps = new FormData();
      corps.append("model", modele);
      corps.append("prompt", demande);
      corps.append("size", taille);
      corps.append("quality", qualite);
      corps.append("n", "1");
      if (format === "jpeg") {
        corps.append("output_format", "jpeg");
        corps.append("output_compression", "85");
      }
      corps.append("image[]", new Blob([new Uint8Array(depart)], { type: typeDepart }), typeDepart === "image/png" ? "depart.png" : "depart.jpg");
      const r = await json(
        f,
        "https://api.openai.com/v1/images/edits",
        { method: "POST", headers: { Authorization: `Bearer ${cle("openai", env)}` }, body: corps },
        "OpenAI",
      );
      return lire(r, format);
    },
  };
}
