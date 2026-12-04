// TRELLIS.2 (licence MIT) : image vers 3D, par défaut parce que c'est le moins cher.
// On le fait rouler chez fal.ai (file d'attente : https://docs.fal.ai/model-endpoints/queue).
import { cle } from "./cles.js";
import { attendreTache, json, type OptionsAttente } from "./http.js";
import { prix } from "./prix.js";
import { ErreurAtelier, type Fetch, type Service3D } from "./types.js";

export function trellis(f: Fetch = fetch, env: NodeJS.ProcessEnv = process.env, attente: OptionsAttente = {}): Service3D {
  const point = env.NAVIGX_FAL_TRELLIS?.trim() || "fal-ai/trellis-2";
  const entetes = () => ({ Authorization: `Key ${cle("fal", env)}`, "Content-Type": "application/json" });
  return {
    nom: "trellis",
    async modele3d(image) {
      const d = await json(
        f,
        `https://queue.fal.run/${point}`,
        { method: "POST", headers: entetes(), body: JSON.stringify({ image_url: image }) },
        "fal.ai (TRELLIS.2)",
      );
      if (!d.status_url || !d.response_url) throw new ErreurAtelier("fal.ai n'a pas mis la tâche en file.");
      await attendreTache(
        async () => {
          const s = await json(f, d.status_url, { headers: entetes() }, "fal.ai (TRELLIS.2)");
          if (s.status === "ERROR" || s.error) return { fini: true, erreur: String(s.error ?? "erreur") };
          return { fini: s.status === "COMPLETED", resultat: s.status === "COMPLETED" ? true : undefined };
        },
        "fal.ai (TRELLIS.2)",
        attente,
      );
      const r = await json(f, d.response_url, { headers: entetes() }, "fal.ai (TRELLIS.2)");
      const url = r.model_glb?.url ?? r.model_mesh?.url ?? r.glb?.url;
      if (!url) throw new ErreurAtelier("TRELLIS.2 n'a pas renvoyé de fichier .glb.");
      return { url, service: "trellis", modele: point, cout_usd: prix(env).trellis_usd, cout_estime: true, tache: d.request_id };
    },
  };
}
