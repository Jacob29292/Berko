// Outils partagés par les tests : un faux Claude qui ne coûte rien.
import { type ClientClaude, type ReponseNavigx, ficheVide } from "../cerveau/index.js";

export function reponse(partielle: Partial<ReponseNavigx> = {}): ReponseNavigx {
  return {
    message: "Salut ! Raconte-moi ton idée.",
    choix: ["J'ai déjà mon idée"],
    etape: "idee",
    langue: "fr",
    mise_a_jour: ficheVide(),
    ...partielle,
  };
}

/** Un faux Claude : renvoie les réponses prévues, dans l'ordre, et note les requêtes. */
export function fauxClient(reponses: ReponseNavigx[], stop: string = "end_turn") {
  const requetes: any[] = [];
  const client = {
    beta: {
      messages: {
        parse: async (params: any) => {
          requetes.push(JSON.parse(JSON.stringify(params)));
          const r = reponses.shift();
          if (!r) throw new Error("plus de réponses prévues");
          return {
            stop_reason: stop,
            parsed_output: stop === "refusal" ? null : r,
            content: [
              { type: "thinking", thinking: "", signature: "sig" },
              { type: "text", text: JSON.stringify(r), parsed_output: r, citations: null },
            ],
            usage: { input_tokens: 1000, output_tokens: 500, cache_read_input_tokens: 2000, cache_creation_input_tokens: 0 },
          };
        },
      },
    },
  } as unknown as ClientClaude;
  return { client, requetes };
}
