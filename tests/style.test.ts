import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { deposerStyle, verifierStyle } from "../mains/unity/style.js";

const base = {
  direction: "Pastel du dimanche",
  description: "Couleurs douces, ombres en aplats.",
  rendu: "toon",
  palette: ["#2B2D42", "#8D99AE", "#EDF2F4", "#EF233C", "#FFD166"],
  eclairage: "matin",
  contour: true,
  unifier: 0.5,
};

test("un style valide passe tel quel", () => {
  const s = verifierStyle(base);
  assert.equal(s.rendu, "toon");
  assert.equal(s.palette.length, 5);
});

test("les couleurs invalides sont retirées, et il en faut au moins 3", () => {
  const s = verifierStyle({ ...base, palette: ["#112233", "rouge", "#445566", "#778899"] });
  assert.deepEqual(s.palette, ["#112233", "#445566", "#778899"]);
  assert.throws(() => verifierStyle({ ...base, palette: ["#112233", "bleu"] }), /au moins 3/);
});

test("un rendu inconnu est refusé", () => {
  assert.throws(() => verifierStyle({ ...base, rendu: "aquarelle" }), /Style invalide/);
});

test("la palette est coupée à 8 couleurs", () => {
  const palette = Array.from({ length: 10 }, (_, i) => `#0000${String(i).padStart(2, "0")}`);
  assert.equal(verifierStyle({ ...base, palette }).palette.length, 8);
});

test("deposerStyle écrit les 3 fichiers et dit quand le code change", async () => {
  const racine = await mkdtemp(path.join(tmpdir(), "navigx-style-"));
  try {
    const s = verifierStyle(base);
    assert.equal(await deposerStyle(racine, s), true);
    const json = JSON.parse(await readFile(path.join(racine, "Assets/Navigx/Resources/NavigxStyle.json"), "utf8"));
    assert.equal(json.direction, "Pastel du dimanche");
    assert.match(await readFile(path.join(racine, "Assets/Navigx/Shaders/NavigxStylise.shader"), "utf8"), /Shader "Navigx\/Stylise"/);
    assert.match(await readFile(path.join(racine, "Assets/Navigx/Runtime/NavigxStyle.cs"), "utf8"), /class NavigxStyle/);
    // Changer seulement le style ne demande pas de recompiler.
    assert.equal(await deposerStyle(racine, { ...s, rendu: "plat" }), false);
  } finally {
    await rm(racine, { recursive: true, force: true });
  }
});
