import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, mkdir, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { ecrireCarte, ressourcesDuProjet, verifierCarte } from "../mains/unity/carte.js";

function carte(objets: unknown[] = [], lignes: unknown[] = []) {
  return {
    case_m: 4,
    largeur: 6,
    hauteur: 5,
    sol: ["......", "......", "RRRRRR", "......", "~~...."],
    types_sol: [
      { symbole: ".", nom: "herbe", couleur: "#5DA34A" },
      { symbole: "R", nom: "rue", couleur: "#B9A27A" },
      { symbole: "~", nom: "eau", couleur: "#3A7BD5", bloque: true },
    ],
    modeles: [
      { id: "maison", ressource: "Modeles/House_1", devant: "+Z" },
      { id: "cloture", ressource: "Modeles/Fence", devant: "+Z" },
    ],
    objets,
    lignes,
  };
}
const existe = (r: string) => ["Modeles/House_1", "Modeles/Fence"].includes(r);

test("une bonne carte : la porte se tourne vers la rue, et l'aperçu montre tout", () => {
  const r = verifierCarte(carte([{ modele: "maison", x: 1, y: 0, l: 2, h: 2, face: "rue" }, { modele: "maison", x: 2, y: 3, face: "rue" }], [{ modele: "cloture", x1: 5, y1: 0, x2: 5, y2: 1 }]), existe);
  assert.deepEqual(r.erreurs, []);
  assert.equal(r.carte?.objets?.[0].face, "S", "la maison au nord de la rue regarde vers le sud");
  assert.equal(r.carte?.objets?.[1].face, "N", "la maison au sud de la rue regarde vers le nord");
  assert.match(r.apercu, /\.AA..‖/);
  assert.match(r.apercu, /A = maison \(2×2 cases, regarde ↓ S\)/);
});

test("une carte avec des problèmes est refusée avec des explications", () => {
  const r = verifierCarte(
    carte(
      [
        { modele: "maison", x: 0, y: 0, l: 2, h: 2, face: "N" },
        { modele: "maison", x: 1, y: 1, face: "S" }, // chevauche la première
        { modele: "maison", x: 3, y: 2, face: "N" }, // sur la rue
        { modele: "maison", x: 0, y: 4, face: "N" }, // dans l'eau
        { modele: "maison", x: 4, y: 0, face: "rue" }, // aucune rue autour
        { modele: "fantome", x: 5, y: 4, face: "N" },
      ],
      [{ modele: "cloture", x1: 0, y1: 3, x2: 2, y2: 4 }],
    ),
    existe,
  );
  const tout = r.erreurs.join("\n");
  assert.equal(r.carte, null);
  assert.match(tout, /chevauche/);
  assert.match(tout, /sur la rue/);
  assert.match(tout, /eau \(bloqué\)/);
  assert.match(tout, /aucune case « rue »/);
  assert.match(tout, /fantome.*modèle inconnu/);
  assert.match(tout, /ligne doit être droite/);
});

test("le sol doit avoir la bonne taille et des symboles connus", () => {
  const c = carte();
  c.sol[1] = "...";
  c.sol[3] = "..?...";
  const r = verifierCarte(c, existe);
  assert.match(r.erreurs.join("\n"), /ligne 1 : 3 cases/);
  assert.match(r.erreurs.join("\n"), /« \? »/);
});

test("ecrire_carte : vérifie les modèles du projet, écrit la carte et le code de placement", async () => {
  const racine = await mkdtemp(path.join(tmpdir(), "navigx-carte-"));
  try {
    await mkdir(path.join(racine, "Assets/Jeu/Resources/Modeles"), { recursive: true });
    await writeFile(path.join(racine, "Assets/Jeu/Resources/Modeles/House_1.fbx"), "fbx");
    await writeFile(path.join(racine, "Assets/Jeu/Resources/Modeles/House_1.fbx.meta"), "meta");
    assert.deepEqual([...(await ressourcesDuProjet(racine))], ["Modeles/House_1"]);

    await assert.rejects(ecrireCarte(racine, "village", JSON.stringify(carte())), /Modeles\/Fence.*introuvable/);
    await assert.rejects(ecrireCarte(racine, "../x", "{}"), /Nom de carte/);
    await assert.rejects(ecrireCarte(racine, "village", "{pas du json"), /JSON/);

    await writeFile(path.join(racine, "Assets/Jeu/Resources/Modeles/Fence.fbx"), "fbx");
    const texte = await ecrireCarte(racine, "village", JSON.stringify(carte([{ modele: "maison", x: 1, y: 1, face: "rue" }])));
    assert.match(texte, /recompile/);
    const ecrite = JSON.parse(await readFile(path.join(racine, "Assets/Navigx/Resources/Cartes/village.json"), "utf8"));
    assert.equal(ecrite.objets[0].face, "S");
    assert.match(await readFile(path.join(racine, "Assets/Navigx/Runtime/NavigxCarte.cs"), "utf8"), /class NavigxCarte/);
  } finally {
    await rm(racine, { recursive: true, force: true });
  }
});

test("deux clôtures peuvent se toucher dans un coin", () => {
  const r = verifierCarte(carte([], [
    { modele: "cloture", x1: 0, y1: 0, x2: 5, y2: 0 },
    { modele: "cloture", x1: 5, y1: 0, x2: 5, y2: 1 },
    { modele: "cloture", x1: 0, y1: 0, x2: 0, y2: 1 },
  ]), existe);
  assert.deepEqual(r.erreurs, []);
  const croise = verifierCarte(carte([], [
    { modele: "cloture", x1: 0, y1: 1, x2: 5, y2: 1 },
    { modele: "cloture", x1: 2, y1: 0, x2: 2, y2: 3 },
  ]), existe);
  assert.match(croise.erreurs.join("\n"), /déjà prise/);
});
