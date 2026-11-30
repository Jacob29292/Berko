import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { REGLAGES_PAR_DEFAUT, ficheVide, nouvellePartie } from "../cerveau/index.js";
import { ajouterMessageAdo, augmenterPlafond, avancer, nouveauChantier } from "../mains/unity/chantier.js";
import { type Lanceur, cheminSur, executerOutil } from "../mains/unity/outils.js";

const SANS_RELECTURE = { ...REGLAGES_PAR_DEFAUT, relecteur: null };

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
    plan: [{ numero: 1, titre: "Prototype en cubes", objectif: "Bouger un cube", comment_tester: "Appuie sur WASD", verifications: [], semaines: 2 }],
  };
  return p;
}

test("un chantier écrit, vérifie dans Unity, puis attend le créateur", async () => {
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
    await avancer(client, ch, ctx, SANS_RELECTURE, async () => {}, () => false);

    assert.equal(ch.statut, "attente_ado");
    assert.equal(ch.attente_outil_id, "t3");
    assert.deepEqual(ch.resultat, { resume: "Le cube bouge.", a_tester: "WASD", verifications: [] });
    assert.equal(await readFile(path.join(racine, "Assets/Jeu/Joueur.cs"), "utf8"), "class Joueur {}");
    assert.deepEqual(appels[0], ["command", "--project-path", racine, "--result-only", "editor.playmode.start"]);
    assert.ok(ch.usage.cout_usd > 0);
    assert.ok(ch.journal.some((l) => l.type === "fini"));
    // Le deuxième appel reçoit les résultats des deux outils.
    const resultats = requetes[1].messages.at(-1).content;
    assert.deepEqual(resultats.map((r: any) => r.tool_use_id), ["t1", "t2"]);
    assert.ok(requetes[0].fallbacks, "le repli de modèle est demandé pour Opus");

    // Le créateur répond : sa réponse va à l'appel etape_terminee.
    ajouterMessageAdo(ch, "Le cube est trop lent");
    const dernier = ch.historique.at(-1) as any;
    assert.equal(dernier.content[0].tool_use_id, "t3");
    assert.match(dernier.content[0].content, /trop lent/);
    assert.equal(ch.statut, "en_cours");
    await avancer(client, ch, ctx, SANS_RELECTURE, async () => {}, () => false);
    assert.equal(ch.statut, "attente_ado");
  } finally {
    await rm(racine, { recursive: true, force: true });
  }
});

test("Navigx refuse de dire « fini » quand une vérification oui/non répond non", async () => {
  const racine = await mkdtemp(path.join(tmpdir(), "navigx-unity-"));
  try {
    const ch = nouveauChantier(partieAvecPlan(), 1, racine);
    const non = { question: "W fait-il avancer ?", reponse: "non", preuve: "la position ne change pas" };
    const oui = { ...non, reponse: "oui", preuve: "x passe de 0 à 3" };
    const { client, requetes } = fauxConstructeur([
      [{ type: "tool_use", id: "t1", name: "etape_terminee", input: { resume: "Fini.", a_tester: "WASD", verifications: [non] } }],
      [{ type: "tool_use", id: "t2", name: "etape_terminee", input: { resume: "Fini.", a_tester: "WASD", verifications: [oui] } }],
    ]);
    const { lanceur } = fauxLanceur();
    await avancer(client, ch, { racine, executableUnity: "unity", lanceur }, SANS_RELECTURE, async () => {}, () => false);
    const refus = requetes[1].messages.at(-1).content[0];
    assert.equal(refus.is_error, true);
    assert.match(refus.content, /W fait-il avancer/);
    assert.equal(ch.attente_outil_id, "t2");
    assert.ok(ch.journal.some((l) => l.type === "fini" && /✓ W fait-il avancer/.test(l.texte)));
  } finally {
    await rm(racine, { recursive: true, force: true });
  }
});

test("le plafond arrête le chantier jusqu'à la permission du créateur", async () => {
  const ch = nouveauChantier(partieAvecPlan(), 1, "/projet");
  ch.usage.cout_usd = 5;
  const { client, requetes } = fauxConstructeur([]);
  const { lanceur } = fauxLanceur();
  await avancer(client, ch, { racine: "/projet", executableUnity: "unity", lanceur }, SANS_RELECTURE, async () => {}, () => false);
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
  await avancer(client, ch, { racine: "/projet", executableUnity: "unity", lanceur }, SANS_RELECTURE, async () => {}, () => true);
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

test("la bibliothèque : chercher, importer, noter la licence", async () => {
  const { mkdir, writeFile } = await import("node:fs/promises");
  const { chercherModeles, importerModele, indexer } = await import("../mains/unity/bibliotheque.js");
  const base = await mkdtemp(path.join(tmpdir(), "navigx-biblio-"));
  try {
    const biblio = path.join(base, "biblio");
    const racine = path.join(base, "projet");
    await mkdir(path.join(biblio, "Persos", "FBX"), { recursive: true });
    await mkdir(path.join(biblio, "Douteux"), { recursive: true });
    await writeFile(path.join(biblio, "Persos", "navigx-pack.json"), JSON.stringify({ nom: "Persos de base", auteur: "Quaternius", licence: "CC0", source: "https://exemple.org" }));
    await writeFile(path.join(biblio, "Persos", "FBX", "Teen_Male.fbx"), "fbx");
    await writeFile(path.join(biblio, "Persos", "FBX", "Palette.png"), "png");
    await writeFile(path.join(biblio, "Douteux", "Mario.fbx"), "fbx");
    await indexer(biblio, true);

    assert.match(await chercherModeles(biblio, "*"), /Douteux\/ .*SANS FICHE/);
    assert.match(await chercherModeles(biblio, "teen"), /Persos\/FBX\/Teen_Male\.fbx/);

    const r = await importerModele(racine, biblio, "Persos/FBX/Teen_Male.fbx", "Assets/Jeu/Resources/Modeles");
    assert.match(r, /2 fichier/);
    assert.equal(await readFile(path.join(racine, "Assets/Jeu/Resources/Modeles/Palette.png"), "utf8"), "png");
    const registre = JSON.parse(await readFile(path.join(racine, "Assets/NavigxCredits.json"), "utf8"));
    assert.equal(registre.length, 2);
    assert.equal(registre[0].licence, "CC0");
    assert.match(await readFile(path.join(racine, "Assets/CREDITS.md"), "utf8"), /Persos de base.*Quaternius/);

    await assert.rejects(importerModele(racine, biblio, "Douteux/Mario.fbx", "Assets/Jeu"), /fiche de licence/);
    await assert.rejects(importerModele(racine, biblio, "../secret.fbx", "Assets/Jeu"), /sort de la biblioth/);
    await assert.rejects(importerModele(racine, biblio, "Persos/FBX/Teen_Male.fbx", "ProjectSettings"), /Assets/);
  } finally {
    await rm(base, { recursive: true, force: true });
  }
});

test("une nouvelle demande après une étape finie a son propre budget", () => {
  const ch = nouveauChantier(partieAvecPlan(), 1, "/projet");
  ch.usage.cout_usd = 1.34;
  ch.statut = "attente_ado";
  ch.resultat = { resume: "ok", a_tester: "ok" };
  ajouterMessageAdo(ch, "Remplace les cubes par de vrais modèles");
  assert.equal(ch.debut_demande_usd, 1.34);
  assert.equal(ch.plafond_usd, 6.34);
});

test("la version web : demande, état et fichiers servis sans sortir du dossier", async () => {
  const { mkdir, writeFile } = await import("node:fs/promises");
  const { demanderVersionWeb, etatVersionWeb, fichierJeu, SCRIPT_EDITEUR } = await import("../mains/unity/web.js");
  const racine = await mkdtemp(path.join(tmpdir(), "navigx-web-"));
  try {
    assert.equal((await etatVersionWeb(racine)).etat, "aucune");
    assert.equal(await demanderVersionWeb(racine), true, "le script d'éditeur est déposé la première fois");
    assert.equal(await readFile(path.join(racine, "Assets/Navigx/Editor/NavigxWeb.cs"), "utf8"), SCRIPT_EDITEUR);
    assert.equal(await demanderVersionWeb(racine), false, "pas de nouvelle recompilation si rien n'a changé");
    assert.equal((await etatVersionWeb(racine)).etat, "demandee");

    // Unity a fini : il écrit l'état et les fichiers du jeu.
    await mkdir(path.join(racine, "Builds/NavigxWeb/Build"), { recursive: true });
    await writeFile(path.join(racine, "Builds/NavigxWeb/index.html"), "<html>jeu</html>");
    await writeFile(path.join(racine, "Builds/NavigxWeb/Build/jeu.wasm"), "wasm");
    await writeFile(path.join(racine, "Temp/navigx-web-etat.json"), JSON.stringify({ etat: "pret", message: "ok", quand: "x" }));
    const etat = await etatVersionWeb(racine);
    assert.equal(etat.etat, "pret");
    assert.equal(etat.jouable, true);

    assert.equal((await fichierJeu(racine, ""))?.type, "text/html; charset=utf-8");
    assert.equal((await fichierJeu(racine, "Build/jeu.wasm"))?.type, "application/wasm");
    assert.equal(await fichierJeu(racine, "../../Assets/Navigx/Editor/NavigxWeb.cs"), null);
    assert.equal(await fichierJeu(racine, "..%2F..%2FTemp%2Fnavigx-web-etat.json"), null);
  } finally {
    await rm(racine, { recursive: true, force: true });
  }
});

test("une capture annotée par le créateur est montrée à Claude avec son message", () => {
  const ch = nouveauChantier(partieAvecPlan(), 1, "/projet");
  ch.statut = "attente_ado";
  ch.historique.push({ role: "assistant", content: [{ type: "tool_use", id: "fin", name: "etape_terminee", input: {} }] } as any);
  ch.attente_outil_id = "fin";
  ajouterMessageAdo(ch, "Ce coffre est trop gros", { media_type: "image/jpeg", data: "AAAA" });
  const bloc = (ch.historique.at(-1) as any).content[0];
  assert.equal(bloc.tool_use_id, "fin");
  assert.match(bloc.content[0].text, /trop gros/);
  assert.equal(bloc.content[1].type, "image");
});

test("le 2e vérificateur renvoie l'étape quand il trouve un problème, avec les captures", async () => {
  const racine = await mkdtemp(path.join(tmpdir(), "navigx-relecture-"));
  try {
    const ch = nouveauChantier(partieAvecPlan(), 1, racine);
    ch.historique.push({ role: "assistant", content: [{ type: "tool_use", id: "j", name: "jouer", input: {} }] } as any);
    ch.historique.push({ role: "user", content: [{ type: "tool_result", tool_use_id: "j", content: [{ type: "text", text: "ok" }, { type: "image", source: { type: "base64", media_type: "image/png", data: "QUJD" } }] }] } as any);
    const oui = { question: "WASD bouge ?", reponse: "oui", preuve: "capture" };
    const { client, requetes } = fauxConstructeur([
      [{ type: "tool_use", id: "f1", name: "etape_terminee", input: { resume: "Fini.", a_tester: "WASD", verifications: [oui] } }],
      [{ type: "text", text: '{"fini": false, "problemes": ["Le joueur reste dans le sol sur la capture."]}' }],
      [{ type: "tool_use", id: "f2", name: "etape_terminee", input: { resume: "Corrigé.", a_tester: "WASD", verifications: [oui] } }],
      [{ type: "text", text: '{"fini": true, "problemes": []}' }],
    ]);
    const { lanceur } = fauxLanceur();
    await avancer(client, ch, { racine, executableUnity: "unity", lanceur }, REGLAGES_PAR_DEFAUT, async () => {}, () => false);
    assert.equal(requetes.length, 4);
    assert.equal(requetes[1].model, "claude-sonnet-5-5");
    const images = requetes[1].messages[0].content.filter((b: any) => b.type === "image");
    assert.equal(images.length, 1);
    const renvoi = requetes[2].messages.at(-1).content[0];
    assert.equal(renvoi.is_error, true);
    assert.match(renvoi.content, /dans le sol/);
    assert.equal(ch.statut, "attente_ado");
    assert.equal(ch.resultat?.resume, "Corrigé.");
    assert.equal(ch.refus_relecture, 0);
  } finally {
    await rm(racine, { recursive: true, force: true });
  }
});
