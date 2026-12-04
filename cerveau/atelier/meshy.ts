// Meshy : image vers 3D (secours), squelette automatique (rig) et animations.
// Doc : https://docs.meshy.ai — prix en crédits : https://docs.meshy.ai/en/api/pricing
import { cle } from "./cles.js";
import { attendreTache, json, type OptionsAttente } from "./http.js";
import { CREDITS_MESHY, prix } from "./prix.js";
import { ErreurAtelier, type Fetch, type Resultat, type Service3D, type ServiceAnimation, type ServiceRig } from "./types.js";

const BASE = "https://api.meshy.ai/openapi/v1";

/** Les 2 animations de base que Meshy donne avec le rig, sans frais de plus. */
export const ANIMATIONS_DE_BASE: Record<string, string> = { marcher: "walking_glb_url", courir: "running_glb_url" };

export function meshy(f: Fetch = fetch, env: NodeJS.ProcessEnv = process.env, attente: OptionsAttente = {}) {
  const modele = env.NAVIGX_MESHY_MODELE?.trim() || "meshy-7.1";
  // Taille du modèle en triangles : 5 000 à 12 000 (choix de Jacob, 29 nov. 2026), 10 000 par défaut.
  // (Meshy refuse le rig au-dessus de 380 000.)
  const polygones = Math.min(12_000, Math.max(5_000, Number(env.NAVIGX_POLYGONES) || 10_000));
  const usd = (credits: number) => credits * prix(env).meshy_usd_par_credit;
  const entetes = () => ({ Authorization: `Bearer ${cle("meshy", env)}`, "Content-Type": "application/json" });

  async function lancer(chemin: string, corps: object): Promise<string> {
    const r = await json(f, `${BASE}/${chemin}`, { method: "POST", headers: entetes(), body: JSON.stringify(corps) }, "Meshy");
    if (typeof r?.result !== "string") throw new ErreurAtelier("Meshy n'a pas donné de numéro de tâche.");
    return r.result;
  }

  function suivre(chemin: string, id: string): Promise<any> {
    return attendreTache(
      async () => {
        const t = await json(f, `${BASE}/${chemin}/${id}`, { headers: entetes() }, "Meshy");
        if (t.status === "FAILED" || t.status === "CANCELED") return { fini: true, erreur: t.task_error?.message || t.status };
        return { fini: t.status === "SUCCEEDED", resultat: t.status === "SUCCEEDED" ? t : undefined };
      },
      "Meshy",
      attente,
    );
  }

  const service3d: Service3D = {
    nom: "meshy",
    async modele3d(image, budget) {
      const id = await lancer("image-to-3d", {
        image_url: image,
        ai_model: modele,
        should_texture: true,
        enable_pbr: false,
        should_remesh: true,
        topology: "triangle",
        target_polycount: budget ? Math.min(budget, polygones) : polygones,
      });
      const t = await suivre("image-to-3d", id);
      const url = t.model_urls?.glb;
      if (!url) throw new ErreurAtelier("Meshy n'a pas renvoyé de fichier .glb.");
      return { url, service: "meshy", modele, cout_usd: usd(CREDITS_MESHY.image_vers_3d_texture), cout_estime: true, tache: id };
    },
  };

  const rig: ServiceRig = {
    nom: "meshy",
    async rig(m, hauteur_m) {
      // Si le modèle vient de Meshy, on donne sa tâche ; sinon on donne l'URL du fichier.
      // Un modèle d'un autre service (TRELLIS.2) est souvent trop lourd : on l'allège d'abord (remesh, 5 crédits).
      let source: object;
      let credits = CREDITS_MESHY.rig;
      if (m.service === "meshy" && m.tache) {
        source = { input_task_id: m.tache };
      } else {
        const rid = await lancer("remesh", { model_url: m.url, target_polycount: polygones, topology: "triangle", target_formats: ["glb"] });
        const r = await suivre("remesh", rid);
        const leger = r.model_urls?.glb;
        if (!leger) throw new ErreurAtelier("Meshy n'a pas renvoyé le modèle allégé.");
        source = { model_url: leger };
        credits += CREDITS_MESHY.remesh;
      }
      const id = await lancer("rigging", { ...source, height_meters: hauteur_m });
      const t = await suivre("rigging", id);
      const url = t.result?.rigged_character_glb_url;
      if (!url) throw new ErreurAtelier("Meshy n'a pas renvoyé le personnage riggé.");
      const base: Record<string, string> = {};
      for (const [nom, champ] of Object.entries(ANIMATIONS_DE_BASE)) {
        const u = t.result?.basic_animations?.[champ];
        if (u) base[nom] = u;
      }
      return Object.assign(
        { url, service: "meshy", modele: "meshy-rigging", cout_usd: usd(credits), cout_estime: true, tache: id },
        { animations_de_base: base },
      );
    },
  };

  const animation: ServiceAnimation = {
    nom: "meshy",
    async animer(r, action) {
      const gratuite = (r as Resultat & { animations_de_base?: Record<string, string> }).animations_de_base?.[action];
      if (gratuite) return { url: gratuite, service: "meshy", modele: "meshy-rigging", cout_usd: 0, cout_estime: false, tache: r.tache };
      const action_id = Number(action);
      if (!Number.isInteger(action_id)) {
        throw new ErreurAtelier(`Animation « ${action} » : donne le numéro de l'action de la bibliothèque Meshy (ex. « 92 »).`);
      }
      if (!r.tache) throw new ErreurAtelier("Il faut un rig fait par Meshy pour ajouter une animation.");
      const id = await lancer("animations", { rig_task_id: r.tache, action_id });
      const t = await suivre("animations", id);
      const url = t.result?.animation_glb_url;
      if (!url) throw new ErreurAtelier("Meshy n'a pas renvoyé l'animation.");
      return { url, service: "meshy", modele: "meshy-animation", cout_usd: usd(CREDITS_MESHY.animation), cout_estime: true, tache: id };
    },
  };

  return { service3d, rig, animation };
}
