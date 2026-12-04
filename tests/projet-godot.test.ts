import { test } from "node:test";
import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { mkdir, mkdtemp, rm, writeFile } from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { MANNEQUIN, SCRIPT_DEPART, deposerKitGodot, deposerMannequin, presetsExport, verifierKitGodot } from "../mains/godot/projet.js";

// Un jeu NEUF créé par Navigx doit avoir d'office : le kit intact, le joueur animé, un terrain, les crochets des tests.
test("la scène de départ d'un jeu neuf est jouable avec le kit et prête pour les tests", () => {
  for (const attendu of ["func hauteur(x: float, z: float) -> float", "NavigxIle.terrain(", "NavigxLointain.creer(", "NavigxJoueur.new()", "navigx_visite", "navigx_pose", "navigx_solide", "--mesure-fps", "navigx_test_fps.gd", "arreter_sur_objets_construits"]) {
    assert.ok(SCRIPT_DEPART.includes(attendu), `scène de départ sans « ${attendu} »`);
  }
  assert.ok(!/^ {2,}\S/m.test(SCRIPT_DEPART), "GDScript : indentation par tabulations seulement");
});

test("les préréglages d'export ont Web et Windows", () => {
  const p = presetsExport();
  assert.match(p, /name="Web"/);
  assert.match(p, /name="Windows"/);
});

test("le kit déposé dans un projet neuf est intact, et la garde voit un fichier changé", async () => {
  const racine = await mkdtemp(path.join(os.tmpdir(), "navigx-projet-"));
  try {
    await deposerKitGodot(racine, null);
    for (const f of ["navigx_joueur.gd", "navigx_test_camera.gd", "navigx_test_placement.gd", "navigx_test_rives.gd", "navigx_test_fps.gd"]) {
      assert.ok(existsSync(path.join(racine, "navigx", f)), `kit sans ${f}`);
    }
    assert.deepEqual(await verifierKitGodot(racine), { changes: [], manquants: [] });
    await writeFile(path.join(racine, "navigx", "navigx_joueur.gd"), "extends Node\n");
    assert.deepEqual((await verifierKitGodot(racine)).changes, ["navigx_joueur.gd"]);
  } finally {
    await rm(racine, { recursive: true, force: true });
  }
});

test("le mannequin animé est copié depuis la bibliothèque là où NavigxJoueur le cherche", async () => {
  const racine = await mkdtemp(path.join(os.tmpdir(), "navigx-projet-"));
  const biblio = await mkdtemp(path.join(os.tmpdir(), "navigx-biblio-"));
  try {
    assert.equal(await deposerMannequin(racine, biblio), false);
    const src = path.join(biblio, MANNEQUIN.dossier);
    await mkdir(path.join(src, path.dirname(MANNEQUIN.glb)), { recursive: true });
    await writeFile(path.join(src, MANNEQUIN.glb), "glb");
    await writeFile(path.join(src, "License.txt"), "CC0");
    assert.equal(await deposerMannequin(racine, biblio), true);
    assert.ok(existsSync(path.join(racine, "animations", "quaternius", "UAL1_Standard.glb")));
    assert.ok(existsSync(path.join(racine, "animations", "quaternius", "License.txt")));
  } finally {
    await rm(racine, { recursive: true, force: true });
    await rm(biblio, { recursive: true, force: true });
  }
});
