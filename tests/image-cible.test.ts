import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, rm, writeFile, mkdir } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import type { AddressInfo } from "node:net";
import { creerServeur } from "../serveur/serveur.js";
import { existsSync } from "node:fs";
import { REGLAGES_PAR_DEFAUT, ficheVide, nouvellePartie, promptImageCible, promptRetoucheImageCible, directionImageCible, fichierMaquette, lireImageChoisie } from "../cerveau/index.js";
import { nouveauChantier } from "../mains/unity/chantier.js";

const STYLE = {
  direction: "Cartoon chaud", description: "Un village coloré au coucher du soleil.", rendu: "toon" as const,
  palette: ["#ff8844", "#335577"], eclairage: "soir" as const, contour: true, proportions: null, unifier: 0.4,
};
const PIXEL = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFAAH/q842iQAAAABJRU5ErkJggg==", "base64");

function ficheAvecStyle() {
  return {
    ...ficheVide(),
    concept: { titre: "Deleverything", pitch: "Un facteur qui livre tout", joueurs: "1", plateforme: "PC", ambiance: "drôle", genres_inspirants: [], ce_qui_le_rend_unique: "x" },
    moments: { surprises: ["un chien vole le colis"], moments_forts: ["livrer un piano", "le pont casse", "la course finale"], interactions: [] },
    style: STYLE,
    plan: [{ numero: 1, titre: "Bouger", objectif: "On bouge", comment_tester: "WASD", verifications: [], semaines: 1 }],
  };
}

test("le prompt de l'image cible reprend le concept et le style, sans texte ni jeu existant", () => {
  const p = promptImageCible(ficheAvecStyle(), 0);
  assert.match(p, /Deleverything/);
  assert.match(p, /Cartoon chaud/);
  assert.match(p, /#ff8844/);
  assert.match(p, /outline shader/);
  assert.match(p, /NOT a children's book/);
  assert.notEqual(promptImageCible(ficheAvecStyle(), 0), promptImageCible(ficheAvecStyle(), 1));
});

test("les 3 images proposent 3 directions artistiques différentes et repeignent une maquette grise", () => {
  const sansStyle = { ...ficheAvecStyle(), style: null };
  const noms = [0, 1, 2].map((i) => directionImageCible(sansStyle, i).nom);
  assert.equal(new Set(noms).size, 3);
  assert.equal(directionImageCible(ficheAvecStyle(), 0).nom, "Cartoon chaud", "la 1re suit le style choisi");
  const r = promptRetoucheImageCible(sansStyle, 1);
  assert.match(r, /greybox/);
  assert.match(r, /Low poly|low-poly/);
  assert.match(r, /Tone of the game \(not the visual style\)/);
  for (const i of [0, 1, 2]) assert.ok(existsSync(fichierMaquette(i)), `maquette ${i + 1} livrée`);
});

test("le serveur dessine 3 images, les sert, et garde le choix", async () => {
  const dossier = await mkdtemp(path.join(tmpdir(), "navigx-"));
  const demandes: string[] = [];
  const images = {
    nom: "faux",
    async image(demande: string, taille?: string, format?: string) {
      demandes.push(`${taille} ${format}`);
      return { url: `data:image/png;base64,${PIXEL.toString("base64")}`, service: "faux", modele: "x", cout_usd: 0.05, cout_estime: true };
    },
  };
  const p = nouvellePartie("11111111-2222-3333-4444-555555555555", "m");
  await writeFile(path.join(dossier, `${p.id}.json`), JSON.stringify(p));
  const serveur = creerServeur({ client: null, reglages: REGLAGES_PAR_DEFAUT, dossierParties: dossier, images });
  await new Promise<void>((ok) => serveur.listen(0, "127.0.0.1", ok));
  const base = `http://127.0.0.1:${(serveur.address() as AddressInfo).port}/api/parties/${p.id}`;
  try {
    const sansStyle = await fetch(`${base}/images-cibles`, { method: "POST" });
    assert.equal(sansStyle.status, 400, "il faut au moins un concept avant de dessiner");

    await writeFile(path.join(dossier, `${p.id}.json`), JSON.stringify({ ...p, fiche: ficheAvecStyle() }));
    const vue = await (await fetch(`${base}/images-cibles`, { method: "POST" })).json();
    assert.deepEqual(vue.images_cibles, ["1-1.png", "1-2.png", "1-3.png"]);
    assert.deepEqual(demandes, ["1536x1024 jpeg", "1536x1024 jpeg", "1536x1024 jpeg"]);
    assert.ok(Math.abs(vue.usage.cout_usd - 0.15) < 1e-9);

    const img = await fetch(`${base}/images-cibles/1-2.png`);
    assert.equal(img.status, 200);
    assert.equal(img.headers.get("content-type"), "image/png");
    assert.equal((await fetch(`${base}/images-cibles/..%2F${p.id}.json`)).status, 404);

    const mauvais = await fetch(`${base}/image-cible`, { method: "POST", body: JSON.stringify({ numero: 7 }) });
    assert.equal(mauvais.status, 400);
    const choisi = await (await fetch(`${base}/image-cible`, { method: "POST", body: JSON.stringify({ numero: 1 }) })).json();
    assert.equal(choisi.image_cible, 1);
  } finally {
    await new Promise((ok) => serveur.close(ok));
    await rm(dossier, { recursive: true, force: true });
  }
});

test("la construction montre l'image cible choisie à Claude", async () => {
  const dossier = await mkdtemp(path.join(tmpdir(), "navigx-"));
  try {
    const p = { ...nouvellePartie("11111111-2222-3333-4444-555555555555", "m"), fiche: ficheAvecStyle() };
    assert.equal(await lireImageChoisie(dossier, p), null);
    const sansImage = nouveauChantier(p, 1, "/jeu", "godot", null);
    assert.equal(typeof sansImage.historique[0].content, "string");

    await mkdir(path.join(dossier, "images-cibles", p.id), { recursive: true });
    await writeFile(path.join(dossier, "images-cibles", p.id, "1-1.jpg"), PIXEL);
    const avec = { ...p, images_cibles: [{ fichier: "1-1.jpg", cout_usd: 0.05 }], image_cible: 0 };
    const image = await lireImageChoisie(dossier, avec);
    assert.equal(image?.media_type, "image/jpeg");
    const ch = nouveauChantier(avec, 1, "/jeu", "godot", image);
    const contenu = ch.historique[0].content as any[];
    assert.equal(contenu[0].type, "image");
    assert.match(contenu[1].text, /IMAGE CIBLE/);
  } finally {
    await rm(dossier, { recursive: true, force: true });
  }
});
