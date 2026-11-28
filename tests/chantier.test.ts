import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { REGLAGES_PAR_DEFAUT, ficheVide, nouvellePartie } from "../cerveau/index.js";
import { ajouterMessageAdo, augmenterPlafond, avancer, nouveauChantier } from "../mains/unity/chantier.js";
import { type Lanceur, cheminSur, executerOutil } from "../mains/unity/outils.js";

/** Un faux Claude pour le constructeur : renvoie des listes de blocs prévues, dans l'ordre. */
function fauxConstructeur(tours: any[][]) {
  const requetes: any[] = [];
  const client = {
    beta: {
      messages: {
        create: async (params: any) => {
          requetes.push(JSON.parse(JSON.stringify(params)));
          const content = tours.shift();
          if (!content) throw new Error("plus de réponses prévues");
          return {
            stop_reason: content.some((b) => b.type === "tool_use") ? "tool_use" : "end_turn",
            content,
            usage: { input_tokens: 1000, output_tokens: 500, cache_read_input_tokens: 0, cache_creation_input_tokens: 0 },
          };
        },
      },
    },
  } as any;
  return { client, requetes };
}

function fauxLanceur() {
  const appels: string[][] = [];
  const lanceur: Lanceur = {
    async lancer(_programme, args) {
      appels.push(args);
      return { code: 0, sortie: '{"success":true}' };
    },
  };
  return { lanceur, appels };
}

function partieAvecPlan() {
  const p = nouvellePartie("p1", "claude-opus-5-5");
  p.fiche = {
    ...ficheVide(),
    plan: [{ numero: 1, titre: "Prototype en cubes", objectif: "Bouger un cube", comment_tester: "Appuie sur WASD", semaines: 2 }],
  };
  return p;
}

test("un chantier écrit, vérifie dans Unity, puis attend l'ado", async () => {
  const racine = await mkdtemp(path.join(tmpdir(), "navigx-unity-"));
  try {
    const ch = nouveauChantier(partieAvecPlan(), 1, racine);
    const { client, requetes } = fauxConstructeur([
      [
        { type: "text", text: "Je crée le joueur." },
        { type: "tool_use", id: "t1", name: "ecrire_fichier", input: { chemin: "Assets/Jeu/Joueur.cs", contenu: "class Joueur {}" } },
        { type: "tool_use", id: "t2", name: "unity", input: { arguments: ["command", "editor.playmode.start"] } },
      ],
      [{ type: "tool_use", id: "t3", name: "etape_terminee", input: { resume: "Le cube bouge.", a_tester: "WASD" } }],
      [{ type: "text", text: "Je le rends plus vite." }],
    ]);
    const { lanceur, appels } = fauxLanceur();
    const ctx = { racine, executableUnity: "unity", lanceur };
    await avancer(client, ch, ctx, REGLAGES_PAR_DEFAUT, async () => {}, () => false);

    assert.equal(ch.statut, "attente_ado");
    assert.equal(ch.attente_outil_id, "t3");
    assert.deepEqual(ch.resultat, { resume: "Le cube bouge.", a_tester: "WASD" });
    assert.equal(await readFile(path.join(racine, "Assets/Jeu/Joueur.cs"), "utf8"), "class Joueur {}");
    assert.deepEqual(appels[0], ["command", "--project-path", racine, "--result-only", "editor.playmode.start"]);
    assert.ok(ch.usage.cout_usd > 0);
    assert.ok(ch.journal.some((l) => l.type === "fini"));
    // Le deuxième appel reçoit les résultats des deux outils.
    const resultats = requetes[1].messages.at(-1).content;
    assert.deepEqual(resultats.map((r: any) => r.tool_use_id), ["t1", "t2"]);
    assert.ok(requetes[0].fallbacks, "le repli de modèle est demandé pour Opus");

    // L'ado répond : sa réponse va à l'appel etape_terminee.
    ajouterMessageAdo(ch, "Le cube est trop lent");
    const dernier = ch.historique.at(-1) as any;
    assert.equal(dernier.content[0].tool_use_id, "t3");
    assert.match(dernier.content[0].content, /trop lent/);
    assert.equal(ch.statut, "en_cours");
    await avancer(client, ch, ctx, REGLAGES_PAR_DEFAUT, async () => {}, () => false);
    assert.equal(ch.statut, "attente_ado");
  } finally {
    await rm(racine, { recursive: true, force: true });
  }
});

test("le plafond arrête le chantier jusqu'à la permission de l'ado", async () => {
  const ch = nouveauChantier(partieAvecPlan(), 1, "/projet");
  ch.usage.cout_usd = 5;
  const { client, requetes } = fauxConstructeur([]);
  const { lanceur } = fauxLanceur();
  await avancer(client, ch, { racine: "/projet", executableUnity: "unity", lanceur }, REGLAGES_PAR_DEFAUT, async () => {}, () => false);
  assert.equal(ch.statut, "plafond");
  assert.equal(requetes.length, 0, "aucun appel payant après le plafond");
  augmenterPlafond(ch);
  assert.equal(ch.plafond_usd, 10);
  assert.equal(ch.statut, "en_cours");
});

test("arrêter coupe avant le prochain appel", async () => {
  const ch = nouveauChantier(partieAvecPlan(), 1, "/projet");
  const { client, requetes } = fauxConstructeur([]);
  const { lanceur } = fauxLanceur();
  await avancer(client, ch, { racine: "/projet", executableUnity: "unity", lanceur }, REGLAGES_PAR_DEFAUT, async () => {}, () => true);
  assert.equal(ch.statut, "arrete");
  assert.equal(requetes.length, 0);
});

test("les outils ne sortent jamais du projet", async () => {
  const racine = path.resolve("/projet");
  assert.throws(() => cheminSur(racine, "../autre/fichier.cs"));
  assert.throws(() => cheminSur(racine, "C:/Windows/x.txt"));
  assert.throws(() => cheminSur(racine, "ProjectSettings/x.asset", true), "écriture seulement dans Assets");
  assert.equal(cheminSur(racine, "Assets/Jeu/A.cs", true), path.join(racine, "Assets/Jeu/A.cs"));
  const { lanceur, appels } = fauxLanceur();
  await assert.rejects(executerOutil({ racine, executableUnity: "unity", lanceur }, "unity", { arguments: ["install", "6000.6"] }));
  await assert.rejects(executerOutil({ racine, executableUnity: "unity", lanceur }, "unity", { arguments: ["pipeline", "install"] }));
  assert.equal(appels.length, 0);
});
