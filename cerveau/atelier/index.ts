// L'atelier d'assets par IA (indépendant du moteur).
export * from "./types.js";
export * from "./cles.js";
export * from "./prix.js";
export * from "./demande.js";
export * from "./registre.js";
export * from "./chaine.js";
export * from "./verif3d.js";
export * from "./verif-image.js";
export { openaiImage } from "./openai.js";
export { meshy, ANIMATIONS_DE_BASE } from "./meshy.js";
export { trellis } from "./trellis.js";

import { aLaCle } from "./cles.js";
import { meshy } from "./meshy.js";
import { openaiImage } from "./openai.js";
import { trellis } from "./trellis.js";
import { verifImageClaude } from "./verif-image.js";
import type { Service3D } from "./types.js";

/** Les vrais services, selon les clés présentes dans .env. */
export function servicesReels(env: NodeJS.ProcessEnv = process.env) {
  const m = meshy(fetch, env);
  const modeles3d: Service3D[] = [];
  if (aLaCle("fal", env)) modeles3d.push(trellis(fetch, env));
  if (aLaCle("meshy", env)) modeles3d.push(m.service3d);
  return {
    image: openaiImage(fetch, env),
    modeles3d,
    rig: aLaCle("meshy", env) ? m.rig : undefined,
    animation: aLaCle("meshy", env) ? m.animation : undefined,
    verifierImage: aLaCle("anthropic", env) && env.NAVIGX_VERIF_IMAGE !== "non" ? verifImageClaude(fetch, env) : undefined,
  };
}
