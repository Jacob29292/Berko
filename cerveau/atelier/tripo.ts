// Tripo : image vers 3D (série P, faite pour les jeux), squelette (rig) et animations, pour comparer avec Meshy.
// Doc : https://developers.tripo3d.ai/fr/docs/quick-start — prix : https://developers.tripo3d.ai/fr/pricing
// 1 crédit = 0,01 $ US. Les adresses des fichiers expirent après 5 minutes : la chaîne les télécharge tout de suite.
import { cle } from "./cles.js";
import { attendreTache, json, type OptionsAttente } from "./http.js";
import { ErreurAtelier, type Fetch, type Resultat, type Service3D, type ServiceAnimation, type ServiceRig } from "./types.js";

const BASE = "https://openapi.tripo3d.ai/v3";
/** Crédits par opération, mesurés sur le compte (GET /v3/account/usage, 30 nov. 2026) :
 *  image vers 3D série P (P2-20260801, texture, ~10 000 faces) = 110, et non 30 comme la page des prix générale. */
export const CREDITS_TRIPO = { image_vers_3d_texture: 110, verif_rig: 0, rig: 25, animation: 10 };
const ANIMS: Record<string, string> = { marcher: "preset:walk", courir: "preset:run", sauter: "preset:jump", repos: "preset:idle" };

export function tripo(f: Fetch = fetch, env: NodeJS.ProcessEnv = process.env, attente: OptionsAttente = {}) {
  const modele = env.NAVIGX_TRIPO_MODELE?.trim() || "P2-20260801";
  const polygones = Math.min(12_000, Math.max(5_000, Number(env.NAVIGX_POLYGONES) || 10_000));
  const usd = (credits: number) => credits * 0.01;
  const auth = () => ({ Authorization: `Bearer ${cle("tripo", env)}` });

  async function lancer(chemin: string, corps: object): Promise<string> {
    const r = await json(f, `${BASE}/${chemin}`, { method: "POST", headers: { ...auth(), "Content-Type": "application/json" }, body: JSON.stringify(corps) }, "Tripo");
    const id = r?.data?.task_id;
    if (r?.code !== 0 || typeof id !== "string") throw new ErreurAtelier(`Tripo n'a pas donné de numéro de tâche (code ${r?.code}).`);
    return id;
  }

  function suivre(id: string): Promise<any> {
    return attendreTache(
      async () => {
        const t = (await json(f, `${BASE}/tasks/${id}`, { headers: auth() }, "Tripo"))?.data ?? {};
        if (["failed", "cancelled", "banned", "expired"].includes(t.status)) return { fini: true, erreur: `tâche ${t.status}` };
        return { fini: t.status === "success", resultat: t.status === "success" ? t : undefined };
      },
      "Tripo",
      { intervalle_ms: 3000, ...attente },
    );
  }

  /** Une image en data: URL est d'abord envoyée chez Tripo (file_token) ; une adresse web passe telle quelle. */
  async function entreeImage(image: string): Promise<string> {
    if (!image.startsWith("data:")) return image;
    const type = image.slice(5, image.indexOf(";")) || "image/png";
    const form = new FormData();
    form.append("file", new Blob([Buffer.from(image.slice(image.indexOf(",") + 1), "base64")], { type }), type === "image/jpeg" ? "concept.jpg" : "concept.png");
    const r = await json(f, `${BASE}/files`, { method: "POST", headers: auth(), body: form }, "Tripo");
    const jeton = r?.data?.file_token;
    if (typeof jeton !== "string") throw new ErreurAtelier("Tripo n'a pas accepté l'image.");
    return jeton;
  }

  const service3d: Service3D = {
    nom: "tripo",
    async modele3d(image, budget) {
      const id = await lancer("generation/image-to-model", {
        input: await entreeImage(image),
        model: modele,
        face_limit: budget ? Math.min(budget, polygones) : polygones,
        texture: true,
        pbr: false,
        delight: true,
      });
      const t = await suivre(id);
      const url = t.output?.model_url ?? t.output?.pbr_model_url;
      if (!url) throw new ErreurAtelier("Tripo n'a pas renvoyé de modèle.");
      return { url, service: "tripo", modele, cout_usd: usd(CREDITS_TRIPO.image_vers_3d_texture), cout_estime: true, tache: id };
    },
  };

  const rig: ServiceRig = {
    nom: "tripo",
    async rig(m) {
      if (m.service !== "tripo" || !m.tache) throw new ErreurAtelier("Le rig Tripo a besoin d'un modèle fait par Tripo.", true);
      const verif = (await suivre(await lancer("animations/rig-check", { input: m.tache }))).output ?? {};
      if (!verif.riggable) throw new ErreurAtelier("Tripo dit que ce modèle ne peut pas recevoir de squelette (pose trop compliquée ?).", true);
      if (verif.rig_type !== "biped") throw new ErreurAtelier(`Tripo voit un squelette « ${verif.rig_type} », pas un humain.`, true);
      const id = await lancer("animations/rig", { input: m.tache, model: "v3.0-20260909", rig_type: "biped", spec: "mixamo" });
      const t = await suivre(id);
      const url = t.output?.model_url;
      if (!url) throw new ErreurAtelier("Tripo n'a pas renvoyé le personnage riggé.");
      return { url, service: "tripo", modele: "tripo-rig-v3.0", cout_usd: usd(CREDITS_TRIPO.rig), cout_estime: true, tache: id };
    },
  };

  const animation: ServiceAnimation = {
    nom: "tripo",
    async animer(r, action) {
      if (r.service !== "tripo" || !r.tache) throw new ErreurAtelier("Il faut un rig fait par Tripo pour ajouter une animation.", true);
      const anim = ANIMS[action] ?? (action.startsWith("preset:") ? action : `preset:${action}`);
      const id = await lancer("animations/retarget", { input: r.tache, animation: anim });
      const t = await suivre(id);
      const url = t.output?.model_url;
      if (!url) throw new ErreurAtelier("Tripo n'a pas renvoyé l'animation.");
      return { url, service: "tripo", modele: anim, cout_usd: usd(CREDITS_TRIPO.animation), cout_estime: true, tache: id };
    },
  };

  return { service3d, rig, animation };
}
