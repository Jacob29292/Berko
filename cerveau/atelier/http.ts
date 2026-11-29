// Petits outils HTTP communs : appel JSON, et attente d'une tâche qui prend du temps.
import { masquer } from "./cles.js";
import { ErreurAtelier, type Fetch, attendre } from "./types.js";

export async function json(f: Fetch, url: string, init: RequestInit, service: string): Promise<any> {
  let rep: Response;
  try {
    rep = await f(url, init);
  } catch (e) {
    throw new ErreurAtelier(`${service} ne répond pas : ${masquer(String((e as Error).message ?? e))}`);
  }
  const texte = await rep.text();
  if (!rep.ok) {
    const court = masquer(texte).slice(0, 300);
    if (rep.status === 401 || rep.status === 403) throw new ErreurAtelier(`${service} refuse la clé (${rep.status}). Vérifie la clé dans .env.`, true);
    if (rep.status === 402) throw new ErreurAtelier(`${service} : plus de crédits sur le compte de Navigx (402).`, true);
    if (rep.status === 429) throw new ErreurAtelier(`${service} : trop de demandes ou limite atteinte (429). Réessaie dans un moment.`);
    // 400 = demande refusée telle quelle : la renvoyer pareille ne changera rien.
    throw new ErreurAtelier(`${service} a répondu ${rep.status} : ${court}`, rep.status === 400 || rep.status === 422);
  }
  try {
    return texte ? JSON.parse(texte) : {};
  } catch {
    throw new ErreurAtelier(`${service} a renvoyé une réponse illisible.`);
  }
}

export interface OptionsAttente {
  intervalle_ms?: number;
  max_ms?: number;
  dormir?: (ms: number) => Promise<void>;
}

/** Redemande l'état d'une tâche jusqu'à ce qu'elle soit finie (ou trop longue). */
export async function attendreTache<T>(
  verifier: () => Promise<{ fini: boolean; resultat?: T; erreur?: string }>,
  service: string,
  o: OptionsAttente = {},
): Promise<T> {
  const intervalle = o.intervalle_ms ?? 5000;
  const max = o.max_ms ?? 10 * 60_000;
  const dormir = o.dormir ?? attendre;
  for (let ecoule = 0; ecoule <= max; ecoule += intervalle) {
    const e = await verifier();
    if (e.erreur) throw new ErreurAtelier(`${service} a échoué : ${masquer(e.erreur)}`);
    if (e.fini && e.resultat !== undefined) return e.resultat;
    await dormir(intervalle);
  }
  throw new ErreurAtelier(`${service} prend trop de temps (plus de ${Math.round(max / 60000)} min).`);
}
