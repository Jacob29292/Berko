import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import type { AddressInfo } from "node:net";
import { creerServeur } from "../serveur/serveur.js";
import { REGLAGES_PAR_DEFAUT, ficheVide } from "../cerveau/index.js";
import { fauxClient, reponse } from "./aides.js";

async function demarrer(client: any) {
  const dossier = await mkdtemp(path.join(tmpdir(), "navigx-"));
  const serveur = creerServeur({ client, reglages: REGLAGES_PAR_DEFAUT, dossierParties: dossier });
  await new Promise<void>((ok) => serveur.listen(0, "127.0.0.1", ok));
  const base = `http://127.0.0.1:${(serveur.address() as AddressInfo).port}`;
  return {
    base,
    async fermer() {
      await new Promise((ok) => serveur.close(ok));
      await rm(dossier, { recursive: true, force: true });
    },
  };
}

test("une partie complète passe par le serveur", async () => {
  const { client } = fauxClient([
    reponse(),
    reponse({ message: "Wow.", etape: "fun", mise_a_jour: { ...ficheVide(), concept: null } }),
  ]);
  const s = await demarrer(client);
  try {
    const page = await fetch(`${s.base}/`);
    assert.equal(page.status, 200);
    assert.match(await page.text(), /Navigx/);

    const etat = await (await fetch(`${s.base}/api/etat`)).json();
    assert.equal(etat.cle_ok, true);

    const partie = await (await fetch(`${s.base}/api/parties`, { method: "POST" })).json();
    assert.equal(partie.affichage.length, 1);
    assert.equal(partie.historique, undefined, "l'historique brut n'est pas envoyé à la page");

    const r = await fetch(`${s.base}/api/parties/${partie.id}/message`, {
      method: "POST",
      body: JSON.stringify({ texte: "Un jeu de pêche" }),
    });
    const apres = await r.json();
    assert.equal(apres.etape, "fun");
    assert.equal(apres.affichage.length, 3);

    const liste = await (await fetch(`${s.base}/api/parties`)).json();
    assert.equal(liste.length, 1);

    const plan = await fetch(`${s.base}/api/parties/${partie.id}/plan.md`);
    assert.match(plan.headers.get("content-disposition") ?? "", /plan-navigx\.md/);
    const json = await (await fetch(`${s.base}/api/parties/${partie.id}/plan.json`)).json();
    assert.equal(json.format, "navigx-plan");

    const vide = await fetch(`${s.base}/api/parties/${partie.id}/message`, { method: "POST", body: "{}" });
    assert.equal(vide.status, 400);
  } finally {
    await s.fermer();
  }
});

test("sans clé API, Navigx le dit clairement", async () => {
  const s = await demarrer(null);
  try {
    const r = await fetch(`${s.base}/api/parties`, { method: "POST" });
    assert.equal(r.status, 400);
    assert.match((await r.json()).erreur, /clé API/);
  } finally {
    await s.fermer();
  }
});

test("on ne peut pas lire de fichiers hors du dossier public", async () => {
  const s = await demarrer(null);
  try {
    const r1 = await fetch(`${s.base}/..%2F.env`);
    assert.equal(r1.status, 404);
    const r2 = await fetch(`${s.base}/api/parties/..%2F..%2Fpackage`);
    assert.equal(r2.status, 404);
  } finally {
    await s.fermer();
  }
});
