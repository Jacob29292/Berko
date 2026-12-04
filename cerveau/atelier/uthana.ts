// Uthana : animations sur mesure à partir d'un texte (« une marche lourde et assurée… »), sur NOTRE personnage.
// Doc : https://uthana.com/docs/api/ — API GraphQL https://uthana.com/graphql, clé en HTTP Basic (nom = clé, mot de passe vide).
// Prix : payé à la seconde d'animation générée (environ 0,10 $ / s) ; les téléchargements sont gratuits.
// Étapes : 1) envoyer le personnage riggé (.glb) → character_id ; 2) un texte → motion_id ;
//          3) télécharger le .glb déjà recalé sur notre personnage (option « sur place » : pas de déplacement de la racine).
import { cle } from "./cles.js";
import { json } from "./http.js";
import { ErreurAtelier, type Fetch, type Resultat, type ServiceAnimation } from "./types.js";

const GRAPHQL = "https://uthana.com/graphql";
const BASE = "https://uthana.com";

/** Les actions connues de l'atelier → un texte pour Uthana (personnage lourd et costaud par défaut). */
export const TEXTES_UTHANA: Record<string, string> = {
  repos: "a stocky old man standing still, breathing slowly, shifting his weight from one leg to the other, relaxed arms",
  marcher: "a stocky heavy man walking forward with confident heavy steps, straight back, feet planted firmly, shoulders swaying",
  courir: "a stocky heavy man running forward, heavy powerful strides, upright torso",
  attaque: "a man swings a short sword with his right hand in a quick slash, his left hand stays low holding a lantern",
  coup: "a man gets hit in the chest and staggers back one step, then recovers",
  sauter: "a man does a short jump in place and lands heavily",
};

export interface OptionsMouvement {
  /** Durée en secondes (0,25 à 10). Court = moins cher. */
  longueur?: number;
  /** Pieds recalés sur le sol par Uthana. */
  pieds_ik?: boolean;
  modele?: string;
  graine?: number;
}

export function uthana(f: Fetch = fetch, env: NodeJS.ProcessEnv = process.env) {
  const usdParSeconde = Number(env.NAVIGX_UTHANA_USD_PAR_SECONDE) || 0.1;
  const auth = () => ({ Authorization: "Basic " + Buffer.from(cle("uthana", env) + ":").toString("base64") });

  async function requete(query: string, variables: object = {}): Promise<any> {
    const r = await json(f, GRAPHQL, { method: "POST", headers: { ...auth(), "Content-Type": "application/json" }, body: JSON.stringify({ query, variables }) }, "Uthana");
    if (r?.errors?.length) throw new ErreurAtelier(`Uthana : ${String(r.errors[0]?.message ?? "erreur").slice(0, 200)}`, true);
    return r?.data ?? {};
  }

  /** Appel gratuit : la clé marche-t-elle, et combien reste-t-il (dollars) ? */
  async function solde(): Promise<number> {
    const d = await requete("{ org { payg_enabled payg_total_usd } }");
    return Number(d?.org?.payg_total_usd ?? 0);
  }

  /** Envoie un personnage riggé (.glb ou .fbx). Uthana garde notre squelette s'il le reconnaît ; sinon il le rigge lui-même. */
  async function envoyerPersonnage(fichier: Uint8Array, nom: string, nomFichier = "personnage.glb", autoRig = false): Promise<{ id: string; confiance?: number }> {
    const ops = {
      query: "mutation ($file: Upload!, $name: String!, $auto_rig: Boolean, $auto_rig_feet_on_floor: Boolean) { create_character(file: $file, name: $name, auto_rig: $auto_rig, auto_rig_feet_on_floor: $auto_rig_feet_on_floor) { character { id name } auto_rig_confidence } }",
      variables: { file: null, name: nom, auto_rig: autoRig, auto_rig_feet_on_floor: true },
    };
    const corps = new FormData();
    corps.append("operations", JSON.stringify(ops));
    corps.append("map", JSON.stringify({ "0": ["variables.file"] }));
    corps.append("0", new Blob([fichier as Uint8Array<ArrayBuffer>]), nomFichier);
    const r = await json(f, GRAPHQL, { method: "POST", headers: auth(), body: corps }, "Uthana");
    if (r?.errors?.length) throw new ErreurAtelier(`Uthana refuse le personnage : ${String(r.errors[0]?.message ?? "").slice(0, 200)}`, true);
    const c = r?.data?.create_character;
    if (!c?.character?.id) throw new ErreurAtelier("Uthana n'a pas renvoyé de personnage.");
    return { id: c.character.id, confiance: c.auto_rig_confidence ?? undefined };
  }

  /** Un mouvement à partir d'un texte, pour ce personnage. Renvoie l'id du mouvement et son coût. */
  async function mouvement(texte: string, personnage: string, o: OptionsMouvement = {}): Promise<{ id: string; cout_usd: number }> {
    const longueur = Math.min(10, Math.max(0.25, o.longueur ?? 2));
    const d = await requete(
      "mutation ($prompt: String!, $character_id: String, $length: Float, $foot_ik: Boolean, $model: String, $seed: Int) { create_text_to_motion(prompt: $prompt, character_id: $character_id, length: $length, foot_ik: $foot_ik, model: $model, seed: $seed) { motion { id name } } }",
      { prompt: texte, character_id: personnage, length: longueur, foot_ik: o.pieds_ik ?? true, model: o.modele ?? env.NAVIGX_UTHANA_MODELE ?? "text-to-motion-bucmd", seed: o.graine ?? null },
    );
    const id = d?.create_text_to_motion?.motion?.id;
    if (!id) throw new ErreurAtelier("Uthana n'a pas renvoyé de mouvement.");
    return { id, cout_usd: longueur * usdParSeconde };
  }

  /** Adresse du .glb recalé sur le personnage (sur place = sans déplacement de la racine, pour un jeu). */
  function adresse(personnage: string, mouvementId: string, o: { format?: "glb" | "fbx"; fps?: 24 | 30 | 60; sur_place?: boolean; sans_maillage?: boolean } = {}): string {
    const format = o.format ?? "glb";
    const q = new URLSearchParams({ fps: String(o.fps ?? 30), in_place: String(o.sur_place ?? true), no_mesh: String(o.sans_maillage ?? false) });
    return `${BASE}/motion/file/motion_viewer/${personnage}/${mouvementId}/${format}/mouvement.${format}?${q}`;
  }

  async function telecharger(url: string): Promise<Uint8Array> {
    let rep: Response;
    try {
      rep = await f(url, { headers: auth() });
    } catch (e) {
      throw new ErreurAtelier(`Uthana ne répond pas : ${String((e as Error).message ?? e)}`);
    }
    if (!rep.ok) throw new ErreurAtelier(`Uthana : téléchargement refusé (${rep.status}).`, rep.status === 403);
    return new Uint8Array(await rep.arrayBuffer());
  }

  /** Pour la chaîne de l'atelier : rig.tache = id du personnage chez Uthana ; action = clé connue ou texte libre. */
  const animation: ServiceAnimation = {
    nom: "uthana",
    async animer(rig: Resultat, action: string): Promise<Resultat> {
      if (!rig.tache) throw new ErreurAtelier("Uthana : il faut d'abord envoyer le personnage (id manquant).");
      const texte = TEXTES_UTHANA[action] ?? action;
      const boucle = ["repos", "marcher", "courir"].includes(action);
      const m = await mouvement(texte, rig.tache, { longueur: boucle ? 2 : 1.5 });
      return { url: adresse(rig.tache, m.id), service: "uthana", modele: "text-to-motion", cout_usd: m.cout_usd, cout_estime: true, tache: m.id };
    },
  };

  return { solde, envoyerPersonnage, mouvement, adresse, telecharger, animation };
}
