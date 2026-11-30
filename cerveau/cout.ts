// Calcule ce que coûte une partie, pour savoir combien Navigx coûte par créateur.
// Prix en dollars US par million de tokens, vérifiés le 28 novembre 2026
// sur https://platform.claude.com/docs/en/about-claude/pricing
// (cache_ecriture = écriture en cache de 5 minutes, 1,25 fois le prix d'entrée).

interface Prix {
  entree: number;
  sortie: number;
  cache_lecture: number;
  cache_ecriture: number;
}

export const PRIX: Record<string, Prix> = {
  "claude-opus-5-5": { entree: 4, sortie: 20, cache_lecture: 0.2, cache_ecriture: 5 },
  "claude-sonnet-5-5": { entree: 2, sortie: 10, cache_lecture: 0.1, cache_ecriture: 2.5 },
  "claude-haiku-5-5": { entree: 0.1, sortie: 0.5, cache_lecture: 0.01, cache_ecriture: 0.125 },
};

export interface Usage {
  tours: number;
  entree: number;
  sortie: number;
  cache_lecture: number;
  cache_ecriture: number;
  cout_usd: number;
}

export function usageVide(): Usage {
  return { tours: 0, entree: 0, sortie: 0, cache_lecture: 0, cache_ecriture: 0, cout_usd: 0 };
}

interface UsageApi {
  input_tokens: number;
  output_tokens: number;
  cache_read_input_tokens?: number | null;
  cache_creation_input_tokens?: number | null;
}

export function ajouterUsage(total: Usage, modele: string, u: UsageApi): Usage {
  const prix = PRIX[modele] ?? PRIX["claude-opus-5-5"];
  const lecture = u.cache_read_input_tokens ?? 0;
  const ecriture = u.cache_creation_input_tokens ?? 0;
  const cout =
    (u.input_tokens * prix.entree +
      u.output_tokens * prix.sortie +
      lecture * prix.cache_lecture +
      ecriture * prix.cache_ecriture) /
    1_000_000;
  return {
    tours: total.tours + 1,
    entree: total.entree + u.input_tokens,
    sortie: total.sortie + u.output_tokens,
    cache_lecture: total.cache_lecture + lecture,
    cache_ecriture: total.cache_ecriture + ecriture,
    cout_usd: total.cout_usd + cout,
  };
}
