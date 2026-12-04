// Prix des services d'assets, en dollars US.
// Meshy : crédits par tâche vérifiés le 29 novembre 2026 sur https://docs.meshy.ai/en/api/pricing
//   (image vers 3D meshy-7.1 avec texture 2K = 30, sans texture = 20 ; rig = 5 ; remesh = 5 ; animation = 3 par action).
//   Le prix d'un crédit n'est PAS sur cette page : 0,02 $ est une estimation à confirmer à l'achat
//   (changer avec NAVIGX_MESHY_USD_PAR_CREDIT).
// OpenAI : les modèles d'image sont facturés au « jeton » (https://developers.openai.com/api/docs/pricing).
//   Si la réponse donne l'usage, on calcule ; sinon on estime par image (NAVIGX_OPENAI_USD_PAR_IMAGE).
// TRELLIS.2 (sur fal.ai) : environ 0,12 $ par modèle, estimation à confirmer (NAVIGX_TRELLIS_USD).

export const CREDITS_MESHY = {
  image_vers_3d_texture: 30,
  image_vers_3d_sans_texture: 20,
  rig: 5,
  remesh: 5,
  animation: 3,
} as const;

function nombre(env: NodeJS.ProcessEnv, nom: string, defaut: number): number {
  const v = Number(env[nom]);
  return Number.isFinite(v) && v >= 0 && env[nom] !== undefined && env[nom] !== "" ? v : defaut;
}

export function prix(env: NodeJS.ProcessEnv = process.env) {
  return {
    meshy_usd_par_credit: nombre(env, "NAVIGX_MESHY_USD_PAR_CREDIT", 0.02),
    openai_usd_par_image: nombre(env, "NAVIGX_OPENAI_USD_PAR_IMAGE", 0.05),
    // Prix par million de jetons de sortie image (à confirmer sur la page des prix d'OpenAI).
    openai_usd_par_million_sortie: nombre(env, "NAVIGX_OPENAI_USD_MILLION_SORTIE", 0),
    openai_usd_par_million_entree: nombre(env, "NAVIGX_OPENAI_USD_MILLION_ENTREE", 0),
    trellis_usd: nombre(env, "NAVIGX_TRELLIS_USD", 0.12),
  };
}
