import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import {
  cle,
  declarationSteam,
  ErreurAtelier,
  demandeImage,
  fabriquerPersonnage,
  ligneIA,
  masquer,
  meshy,
  openaiImage,
  resume,
  trellis,
  type Fetch,
  type Resultat,
} from "../cerveau/atelier/index.js";
import type { Style } from "../cerveau/index.js";
import { tripo } from "../cerveau/atelier/tripo.js";
import { uthana } from "../cerveau/atelier/uthana.js";

const style: Style = {
  direction: "Cartoon chaud",
  description: "Formes rondes, couleurs chaudes.",
  rendu: "toon",
  palette: ["#F4A261", "#E76F51", "#2A9D8F"],
  eclairage: "soir",
  contour: true,
  proportions: null,
  unifier: 0.5,
};
const env = { OPENAI_API_KEY: "sk-test-1234567890", MESHY_API_KEY: "msy_test_1234567890", FAL_KEY: "fal-secret-123456" };
const vite = { intervalle_ms: 1, dormir: async () => {} };

/** Un faux Internet : chaque route renvoie la réponse prévue, et on note les appels. */
function fauxFetch(routes: Record<string, (init?: RequestInit) => any>) {
  const appels: { url: string; init?: RequestInit }[] = [];
  const f: Fetch = async (url, init) => {
    appels.push({ url, init });
    const cle = Object.keys(routes).find((k) => url.includes(k));
    if (!cle) return new Response("introuvable", { status: 404 });
    const r = routes[cle](init);
    if (r instanceof Response) return r;
    if (r instanceof Uint8Array) return new Response(new Blob([r as Uint8Array<ArrayBuffer>]));
    return new Response(JSON.stringify(r), { status: 200 });
  };
  return { f, appels };
}

test("la demande d'image suit la fiche de style du client, sans style imposé", () => {
  const d = demandeImage({ nom: "Livreur", description: "Un livreur pressé.", categorie: "personnage", pas_voulu: ["casquette"] }, style);
  assert.match(d, /Cartoon chaud/);
  assert.match(d, /#F4A261, #E76F51, #2A9D8F/);
  assert.match(d, /toon shading/);
  assert.match(d, /outline/);
  assert.match(d, /full body/);
  assert.match(d, /Avoid: casquette/);
  const plat = demandeImage({ nom: "Caisse", description: "Une caisse.", categorie: "objet" }, { ...style, rendu: "plat", contour: false });
  assert.doesNotMatch(plat, /outline|toon shading/);
});

test("les clés viennent du .env et ne sont jamais affichées", () => {
  assert.throws(() => cle("openai", {}), /OPENAI_API_KEY/);
  assert.throws(() => cle("openai", { OPENAI_API_KEY: "sk-..." }), /OPENAI_API_KEY/);
  assert.equal(cle("meshy", env), env.MESHY_API_KEY);
  const t = masquer(`erreur avec ${env.FAL_KEY} et sk-autrecle12345678`, env);
  assert.doesNotMatch(t, /fal-secret|autrecle/);
});

test("OpenAI : image décodée, clé dans l'en-tête, coût estimé si pas de prix au jeton", async () => {
  const { f, appels } = fauxFetch({ "images/generations": () => ({ data: [{ b64_json: "aGVsbG8=" }], usage: { input_tokens: 50, output_tokens: 4000 } }) });
  const r = await openaiImage(f, env).image("un chat");
  assert.equal(r.url, "data:image/png;base64,aGVsbG8=");
  assert.equal((appels[0].init!.headers as any).Authorization, `Bearer ${env.OPENAI_API_KEY}`);
  assert.equal(r.cout_estime, true);
  const r2 = await openaiImage(f, { ...env, NAVIGX_OPENAI_USD_MILLION_SORTIE: "10" }).image("un chat");
  assert.equal(r2.cout_estime, false);
  assert.ok(Math.abs(r2.cout_usd - 0.04) < 1e-9);
});

test("une clé refusée donne un message clair, sans la clé", async () => {
  const { f } = fauxFetch({ "images/generations": () => new Response(`bad key ${env.OPENAI_API_KEY}`, { status: 401 }) });
  await assert.rejects(openaiImage(f, env).image("x"), (e: Error) => /refuse la clé/.test(e.message) && !e.message.includes("sk-test"));
});

test("TRELLIS.2 sur fal.ai : file d'attente, puis le .glb", async () => {
  let tours = 0;
  const { f } = fauxFetch({
    "/status": () => ({ status: ++tours < 3 ? "IN_PROGRESS" : "COMPLETED" }),
    "/resultat": () => ({ model_glb: { url: "https://fal/modele.glb" } }),
    "queue.fal.run/fal-ai/trellis-2": () => ({ request_id: "r1", status_url: "https://q/status", response_url: "https://q/resultat" }),
  });
  const r = await trellis(f, env, vite).modele3d("data:image/png;base64,aGVsbG8=");
  assert.equal(r.url, "https://fal/modele.glb");
  assert.equal(r.cout_usd, 0.12);
  assert.equal(tours, 3);
});

test("Meshy : on demande un modèle léger, et on allège un modèle TRELLIS avant le rig", async () => {
  const { f, appels } = fauxFetch({
    "image-to-3d/t1": () => ({ status: "SUCCEEDED", model_urls: { glb: "https://m/modele.glb" } }),
    "/image-to-3d": () => ({ result: "t1" }),
    "remesh/rm1": () => ({ status: "SUCCEEDED", model_urls: { glb: "https://m/leger.glb" } }),
    "/remesh": () => ({ result: "rm1" }),
    "rigging/rig1": () => ({ status: "SUCCEEDED", result: { rigged_character_glb_url: "https://m/rig.glb" } }),
    "/rigging": () => ({ result: "rig1" }),
  });
  const m = meshy(f, env, vite);
  await m.service3d.modele3d("data:x");
  const corps = JSON.parse(String(appels[0].init!.body));
  assert.equal(corps.should_remesh, true);
  assert.equal(corps.target_polycount, 10000);
  const gros = meshy(f, { ...env, NAVIGX_POLYGONES: "50000" }, vite);
  await gros.service3d.modele3d("data:x");
  assert.equal(JSON.parse(String(appels.at(-2)!.init!.body)).target_polycount, 12000);
  const rig = await m.rig.rig({ url: "https://fal/lourd.glb", service: "trellis", modele: "t", cout_usd: 0.12, cout_estime: true }, 1.7);
  const remesh = appels.find((a) => a.url.endsWith("/remesh"))!;
  assert.equal(JSON.parse(String(remesh.init!.body)).model_url, "https://fal/lourd.glb");
  const rigging = appels.find((a) => a.url.endsWith("/rigging"))!;
  assert.equal(JSON.parse(String(rigging.init!.body)).model_url, "https://m/leger.glb");
  assert.ok(Math.abs(rig.cout_usd - 0.2) < 1e-9);
});

test("une image déjà faite est réutilisée sans être repayée", async () => {
  const dossier = await mkdtemp(path.join(tmpdir(), "atelier-"));
  try {
    let images = 0;
    const rapport = await fabriquerPersonnage({
      demande: { nom: "Livreur", description: "Un livreur.", categorie: "personnage" },
      style,
      dossier,
      image_existante: "data:image/png;base64,aGVsbG8=",
      image: { nom: "openai", image: async () => (images++, { url: "", service: "openai", modele: "g", cout_usd: 0.05, cout_estime: true }) },
      modeles3d: [],
      valider: async () => ({ aime: true }),
    });
    assert.equal(images, 0);
    assert.equal(rapport.cout_total_usd, 0);
  } finally {
    await rm(dossier, { recursive: true, force: true });
  }
});

test("Meshy : rig avec animations de base gratuites, et animation payante par numéro", async () => {
  const { f, appels } = fauxFetch({
    "rigging/rig1": () => ({ status: "SUCCEEDED", result: { rigged_character_glb_url: "https://m/rig.glb", basic_animations: { walking_glb_url: "https://m/walk.glb" } } }),
    "/rigging": () => ({ result: "rig1" }),
    "remesh/rm1": () => ({ status: "SUCCEEDED", model_urls: { glb: "https://m/leger.glb" } }),
    "/remesh": () => ({ result: "rm1" }),
    "animations/an1": () => ({ status: "SUCCEEDED", result: { animation_glb_url: "https://m/saut.glb" } }),
    "/animations": () => ({ result: "an1" }),
  });
  const m = meshy(f, env, vite);
  const modele: Resultat = { url: "https://m/modele.glb", service: "meshy", modele: "meshy-7.1", cout_usd: 0.6, cout_estime: true, tache: "t1" };
  const rig = await m.rig.rig(modele, 1.6);
  assert.equal(JSON.parse(String(appels[0].init!.body)).input_task_id, "t1");
  assert.ok(Math.abs(rig.cout_usd - 0.1) < 1e-9);
  const marche = await m.animation.animer(rig, "marcher");
  assert.equal(marche.cout_usd, 0);
  assert.equal(marche.url, "https://m/walk.glb");
  const saut = await m.animation.animer(rig, "92");
  assert.equal(saut.url, "https://m/saut.glb");
  assert.equal(JSON.parse(String(appels.at(-2)!.init!.body)).rig_task_id, "rig1");
  await assert.rejects(m.animation.animer(rig, "danser"), /numéro/);
});

test("Meshy : une tâche échouée s'arrête avec la raison", async () => {
  const { f } = fauxFetch({ "image-to-3d/t1": () => ({ status: "FAILED", task_error: { message: "image floue" } }), "/image-to-3d": () => ({ result: "t1" }) });
  await assert.rejects(meshy(f, env, vite).service3d.modele3d("data:x"), /image floue/);
});

test("la chaîne complète : J'aime pas → on refait avec la raison, puis secours 3D, et tout est noté", async () => {
  const dossier = await mkdtemp(path.join(tmpdir(), "atelier-"));
  try {
    const demandes: string[] = [];
    const svc = (nom: string, cout: number) => ({
      nom,
      modele3d: async (): Promise<Resultat> => ({ url: `https://x/${nom}.glb`, service: nom, modele: `${nom}-v1`, cout_usd: cout, cout_estime: true }),
    });
    const { f } = fauxFetch({ "https://x/": () => new Uint8Array([1, 2, 3]) });
    const avis = [false, true, false, true, true, true, true];
    const rapport = await fabriquerPersonnage({
      demande: { nom: "Livreur Pressé", description: "Un livreur.", categorie: "personnage" },
      style,
      dossier,
      fetch: f,
      image: { nom: "openai", image: async (d) => (demandes.push(d), { url: "data:image/png;base64,aGVsbG8=", service: "openai", modele: "gpt-image", cout_usd: 0.05, cout_estime: true }) },
      modeles3d: [svc("trellis", 0.12), svc("meshy", 0.6)],
      rig: { nom: "meshy", rig: async () => ({ url: "https://x/rig.glb", service: "meshy", modele: "meshy-rigging", cout_usd: 0.1, cout_estime: true, tache: "r" }) },
      animation: { nom: "meshy", animer: async (_r, a) => ({ url: `https://x/${a}.glb`, service: "meshy", modele: "anim", cout_usd: a === "marcher" ? 0 : 0.06, cout_estime: true }) },
      animations: ["marcher", "92"],
      valider: async () => ({ aime: avis.shift()!, raison: "trop sombre" }),
    });
    assert.equal(rapport.termine, true);
    assert.equal(rapport.refaits, 2);
    assert.match(demandes[1], /trop sombre/);
    const m3d = rapport.essais.filter((e) => e.etape === "modele3d");
    assert.deepEqual(m3d.map((e) => e.service), ["trellis", "meshy"]);
    assert.ok(Math.abs(rapport.cout_total_usd - (0.05 * 2 + 0.12 + 0.6 + 0.1 + 0 + 0.06)) < 1e-9);
    assert.deepEqual(rapport.fichiers, [
      "livreur-presse/concept-essai2.png",
      "livreur-presse/modele-essai2.glb",
      "livreur-presse/rig.glb",
      "livreur-presse/anim-marcher.glb",
      "livreur-presse/anim-92.glb",
    ]);
    assert.ok(rapport.registre.every((l) => l.ia));
    const steam = await readFile(path.join(dossier, "livreur-presse", "DECLARATION-IA-STEAM.md"), "utf8");
    assert.match(steam, /pré-généré/);
    assert.match(steam, /Assets concernés \(5\)/);
    assert.match(resume(rapport), /Coût total : 0\.98 \$ US \(en partie estimé\), dont 0\.17 \$ en essais refaits \(2\)/);
  } finally {
    await rm(dossier, { recursive: true, force: true });
  }
});

test("après 3 J'aime pas, on arrête au lieu de gaspiller", async () => {
  const dossier = await mkdtemp(path.join(tmpdir(), "atelier-"));
  try {
    const rapport = await fabriquerPersonnage({
      demande: { nom: "Caisse", description: "Une caisse.", categorie: "objet" },
      style,
      dossier,
      image: { nom: "openai", image: async () => ({ url: "data:image/png;base64,aGVsbG8=", service: "openai", modele: "g", cout_usd: 0.05, cout_estime: true }) },
      modeles3d: [],
      valider: async () => ({ aime: false }),
    });
    assert.equal(rapport.termine, false);
    assert.match(rapport.arret!, /3 essais/);
    assert.equal(rapport.essais.length, 3);
  } finally {
    await rm(dossier, { recursive: true, force: true });
  }
});

test("sans service 3D, on s'arrête proprement après l'image", async () => {
  const dossier = await mkdtemp(path.join(tmpdir(), "atelier-"));
  try {
    const rapport = await fabriquerPersonnage({
      demande: { nom: "Livreur", description: "Un livreur.", categorie: "personnage" },
      style,
      dossier,
      image: { nom: "openai", image: async () => ({ url: "data:image/png;base64,aGVsbG8=", service: "openai", modele: "g", cout_usd: 0.05, cout_estime: true }) },
      modeles3d: [],
      valider: async () => ({ aime: true }),
    });
    assert.equal(rapport.termine, true);
    assert.deepEqual(rapport.fichiers, ["livreur/concept.png"]);
    assert.match(resume(rapport), /Image seulement/);
  } finally {
    await rm(dossier, { recursive: true, force: true });
  }
});

test("clé refusée : on n'insiste pas avec le même service, mais on passe au secours", async () => {
  const dossier = await mkdtemp(path.join(tmpdir(), "atelier-"));
  try {
    let appelsMeshy = 0;
    const refuse = (nom: string) => ({
      nom,
      modele3d: async (): Promise<Resultat> => {
        if (nom === "meshy") appelsMeshy++;
        throw new ErreurAtelier(`${nom} refuse la clé (401).`, true);
      },
    });
    const rapport = await fabriquerPersonnage({
      demande: { nom: "Livreur", description: "Un livreur.", categorie: "personnage" },
      style,
      dossier,
      image: { nom: "openai", image: async () => ({ url: "data:image/png;base64,aGVsbG8=", service: "openai", modele: "g", cout_usd: 0.05, cout_estime: true }) },
      modeles3d: [refuse("trellis"), refuse("meshy")],
      valider: async () => ({ aime: true }),
    });
    assert.equal(rapport.termine, false);
    assert.match(rapport.arret!, /meshy refuse la clé/);
    assert.equal(appelsMeshy, 1);
    assert.equal(rapport.essais.filter((e) => e.etape === "modele3d").length, 2);
  } finally {
    await rm(dossier, { recursive: true, force: true });
  }
});

test("déclaration Steam : rien à déclarer s'il n'y a pas d'IA", () => {
  assert.match(declarationSteam([]), /Aucun contenu/);
  assert.match(declarationSteam([ligneIA("a.glb", "A", "trellis", "fal-ai/trellis-2")]), /trellis, fal-ai\/trellis-2/);
});

test("personnage en morceaux : le corps sans le sac, puis le sac fait à part avec son os", async () => {
  const dossier = await mkdtemp(path.join(tmpdir(), "atelier-"));
  try {
    const demandes: string[] = [];
    const rapport = await fabriquerPersonnage({
      demande: {
        nom: "Livreur",
        description: "Un livreur pressé.",
        categorie: "personnage",
        accessoires: [{ nom: "sac à dos", description: "Un gros sac de livraison carré", os: "dos" }],
      },
      style,
      dossier,
      image: { nom: "openai", image: async (d: string) => (demandes.push(d), { url: "data:image/png;base64,aGVsbG8=", service: "openai", modele: "g", cout_usd: 0.05, cout_estime: true }) },
      modeles3d: [{ nom: "meshy", modele3d: async () => ({ url: "data:model/gltf-binary;base64,aGVsbG8=", service: "meshy", modele: "m", cout_usd: 0.3, cout_estime: true }) }],
      valider: async () => ({ aime: true }),
    });
    assert.equal(rapport.termine, true, rapport.arret);
    assert.equal(demandes.length, 2);
    assert.match(demandes[0], /does NOT wear or hold any of these.*sac à dos/);
    assert.match(demandes[1], /prop: sac à dos/);
    assert.match(demandes[1], /separate accessory for the character "Livreur"/);
    assert.deepEqual(rapport.accessoires?.map((a) => a.os), ["dos"]);
    const morceaux = JSON.parse(await readFile(path.join(rapport.dossier, "morceaux.json"), "utf8"));
    assert.equal(morceaux.accessoires[0].fichier, "livreur/accessoire-sac-a-dos.glb");
  } finally {
    await rm(dossier, { recursive: true, force: true });
  }
});

test("vérif de l'image avant la 3D : une image ratée est refaite sans payer la 3D", async () => {
  const dossier = await mkdtemp(path.join(tmpdir(), "atelier-"));
  try {
    const demandes: string[] = [];
    let modeles = 0;
    let verifs = 0;
    const rapport = await fabriquerPersonnage({
      demande: { nom: "Livreur", description: "Un livreur.", categorie: "personnage" },
      style,
      dossier,
      image: { nom: "openai", image: async (d: string) => (demandes.push(d), { url: "data:image/png;base64,aGVsbG8=", service: "openai", modele: "g", cout_usd: 0.05, cout_estime: true }) },
      modeles3d: [{ nom: "meshy", modele3d: async () => (modeles++, { url: "data:x;base64,aGVsbG8=", service: "meshy", modele: "m", cout_usd: 0.3, cout_estime: true }) }],
      verifierImage: async () => (verifs++ === 0 ? { problemes: ["Are both hands visible, open and empty: no (hands behind back)"], cout_usd: 0.01 } : { problemes: [], cout_usd: 0.01 }),
      valider: async () => ({ aime: true }),
    });
    assert.equal(demandes.length, 2);
    assert.match(demandes[1], /hands behind back/);
    assert.equal(modeles, 1);
    assert.equal(rapport.essais[0].aime, false);
    assert.ok(Math.abs(rapport.cout_total_usd - (0.05 * 2 + 0.02 + 0.3)) < 1e-9);
  } finally {
    await rm(dossier, { recursive: true, force: true });
  }
});

test("vérif de l'image par Claude : lit les réponses non", async () => {
  const { verifImageClaude, questionsImage } = await import("../cerveau/atelier/index.js");
  const d = { nom: "L", description: "x", categorie: "personnage" as const, accessoires: [{ nom: "sac", description: "s", os: "dos" }] };
  assert.equal(questionsImage(d).length, 7);
  let corps: any;
  const f = async (_url: string, init?: RequestInit) => {
    corps = JSON.parse(String(init!.body));
    return new Response(JSON.stringify({ content: [{ type: "text", text: '{"answers":[{"n":1,"yes":true},{"n":5,"yes":false,"why":"fists"}]}' }], usage: { input_tokens: 1000, output_tokens: 100 } }));
  };
  const r = await verifImageClaude(f, { ANTHROPIC_API_KEY: "k" })(Buffer.from("png"), d);
  assert.equal(corps.messages[0].content[0].type, "image");
  assert.deepEqual(r.problemes, ["Are both hands visible, open and empty: no (fists)"]);
  assert.ok(Math.abs(r.cout_usd - 0.003) < 1e-9);
});

test("l'image cible sert de référence de style pour les images de l'atelier", async () => {
  const dossier = await mkdtemp(path.join(tmpdir(), "atelier-"));
  try {
    const refs: string[] = [];
    await fabriquerPersonnage({
      demande: { nom: "Livreur", description: "Un livreur.", categorie: "personnage" },
      style,
      dossier,
      reference: { octets: Buffer.from("cible"), type: "image/jpeg" },
      image: {
        nom: "openai",
        image: async () => assert.fail("doit passer par retoucher"),
        retoucher: async (depart: Buffer, _t: string, d: string) => (refs.push(depart.toString() + "|" + d), { url: "data:image/png;base64,aGVsbG8=", service: "openai", modele: "g", cout_usd: 0.05, cout_estime: true }),
      },
      modeles3d: [],
      valider: async () => ({ aime: true }),
    });
    assert.equal(refs.length, 1);
    assert.match(refs[0], /^cible\|The attached image is ONLY an art style reference/);
  } finally {
    await rm(dossier, { recursive: true, force: true });
  }
});

test("Tripo : image envoyée en fichier, modèle série P, vérif du rig, rig mixamo, animation marcher", async () => {
  const { f, appels } = fauxFetch({
    "/v3/files": () => ({ code: 0, data: { file_token: "file_1" } }),
    "tasks/g1": () => ({ code: 0, data: { status: "success", output: { model_url: "https://t/modele.glb" } } }),
    "tasks/c1": () => ({ code: 0, data: { status: "success", output: { riggable: true, rig_type: "biped" } } }),
    "tasks/r1": () => ({ code: 0, data: { status: "success", output: { model_url: "https://t/rig.glb" } } }),
    "tasks/a1": () => ({ code: 0, data: { status: "success", output: { model_url: "https://t/walk.glb" } } }),
    "image-to-model": () => ({ code: 0, data: { task_id: "g1" } }),
    "rig-check": () => ({ code: 0, data: { task_id: "c1" } }),
    "animations/rig": () => ({ code: 0, data: { task_id: "r1" } }),
    "retarget": () => ({ code: 0, data: { task_id: "a1" } }),
  });
  const t = tripo(f, { TRIPO_API_KEY: "tsk_test_123456" }, vite);
  const m = await t.service3d.modele3d("data:image/png;base64,aGVsbG8=", 3000);
  assert.equal(m.url, "https://t/modele.glb");
  const gen = JSON.parse(String(appels.find((a) => a.url.endsWith("image-to-model"))!.init!.body));
  assert.equal(gen.input, "file_1");
  assert.equal(gen.model, "P2-20260801");
  assert.equal(gen.face_limit, 3000);
  const rig = await t.rig.rig(m, 1.7);
  assert.equal(rig.url, "https://t/rig.glb");
  assert.equal(JSON.parse(String(appels.find((a) => a.url.endsWith("animations/rig"))!.init!.body)).spec, "mixamo");
  const marche = await t.animation.animer(rig, "marcher");
  assert.equal(JSON.parse(String(appels.find((a) => a.url.endsWith("retarget"))!.init!.body)).animation, "preset:walk");
  assert.ok(Math.abs(m.cout_usd + rig.cout_usd + marche.cout_usd - 1.45) < 1e-9);
  assert.equal(String((appels[0].init!.headers as any).Authorization), "Bearer tsk_test_123456");
});

test("Uthana : clé en HTTP Basic, personnage envoyé en multipart, mouvement court sur place, coût à la seconde", async () => {
  const { f, appels } = fauxFetch({
    "/graphql": (init) => {
      if (init?.body instanceof FormData) return { data: { create_character: { character: { id: "c1", name: "Gardien" }, auto_rig_confidence: null } } };
      const q = JSON.parse(String(init!.body));
      if (q.query.includes("payg_total_usd")) return { data: { org: { payg_enabled: true, payg_total_usd: "15.0000" } } };
      if (q.query.includes("create_text_to_motion")) return { data: { create_text_to_motion: { motion: { id: "m1", name: "marche" } } } };
      return { errors: [{ message: "inconnu" }] };
    },
    "/motion/file/": () => new Uint8Array([1, 2, 3]),
  });
  const u = uthana(f, { UTHANA_API_KEY: "uth_test_123456" });
  assert.equal(await u.solde(), 15);
  const auth = String((appels[0].init!.headers as any).Authorization);
  assert.equal(auth, "Basic " + Buffer.from("uth_test_123456:").toString("base64"));
  const p = await u.envoyerPersonnage(new Uint8Array([9]), "Gardien");
  assert.equal(p.id, "c1");
  const anim = await u.animation.animer({ url: "", service: "uthana", modele: "", cout_usd: 0, cout_estime: true, tache: "c1" }, "marcher");
  const demande = JSON.parse(String(appels.find((a) => typeof a.init?.body === "string" && String(a.init.body).includes("create_text_to_motion"))!.init!.body));
  assert.equal(demande.variables.character_id, "c1");
  assert.equal(demande.variables.length, 2);
  assert.match(demande.variables.prompt, /heavy/);
  assert.match(anim.url, /motion_viewer\/c1\/m1\/glb\/.*in_place=true/);
  assert.ok(Math.abs(anim.cout_usd - 0.2) < 1e-9);
  assert.deepEqual([...(await u.telecharger(anim.url))], [1, 2, 3]);
  assert.ok(!JSON.stringify(appels.map((a) => a.url)).includes("uth_test_123456"));
});
