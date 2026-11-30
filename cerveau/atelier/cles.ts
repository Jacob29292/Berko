// Les clés des services viennent SEULEMENT du fichier .env (ou de l'environnement).
// Jamais écrites dans le code, jamais affichées, jamais envoyées au client.
import { ErreurAtelier } from "./types.js";

export const CLES = {
  openai: "OPENAI_API_KEY",
  meshy: "MESHY_API_KEY",
  fal: "FAL_KEY",
  anthropic: "ANTHROPIC_API_KEY",
  tripo: "TRIPO_API_KEY",
  uthana: "UTHANA_API_KEY",
} as const;
export type Service = keyof typeof CLES;

export function cle(service: Service, env: NodeJS.ProcessEnv = process.env): string {
  const v = env[CLES[service]]?.trim();
  if (!v || v.endsWith("...")) {
    throw new ErreurAtelier(`Il manque la clé ${CLES[service]} dans le fichier .env (compte ${service} de Navigx).`);
  }
  return v;
}

export function aLaCle(service: Service, env: NodeJS.ProcessEnv = process.env): boolean {
  try {
    cle(service, env);
    return true;
  } catch {
    return false;
  }
}

/** Retire toute clé d'un texte (message d'erreur d'un service, journal…). */
export function masquer(texte: string, env: NodeJS.ProcessEnv = process.env): string {
  let t = texte;
  for (const nom of Object.values(CLES)) {
    const v = env[nom]?.trim();
    if (v && v.length >= 8) t = t.split(v).join("[clé cachée]");
  }
  return t.replace(/\b(sk-[A-Za-z0-9_-]{8,}|msy_[A-Za-z0-9_-]{8,})/g, "[clé cachée]");
}
