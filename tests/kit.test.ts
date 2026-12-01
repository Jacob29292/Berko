import { test } from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { DOSSIER_KIT, FICHIER_EMPREINTES, empreintes } from "../outils/empreintes-kit.js";

// Garde du kit Navigx : aucun fichier du kit n'est modifié, remplacé, ajouté ou supprimé sans le vouloir.
// Changement voulu → npm run kit:empreintes (et le dire dans le message du dépôt).
test("les fichiers du kit Navigx correspondent à leurs empreintes", async () => {
  const attendu = JSON.parse(await readFile(path.join(DOSSIER_KIT, FICHIER_EMPREINTES), "utf8")) as Record<string, string>;
  const reel = await empreintes();
  const manquants = Object.keys(attendu).filter((f) => !(f in reel));
  const nouveaux = Object.keys(reel).filter((f) => !(f in attendu));
  const changes = Object.keys(attendu).filter((f) => f in reel && reel[f] !== attendu[f]);
  assert.deepEqual({ manquants, nouveaux, changes }, { manquants: [], nouveaux: [], changes: [] },
    "Kit modifié sans mise à jour des empreintes (npm run kit:empreintes si c'est voulu). Un NOUVEAU fichier doit avoir un NOUVEAU nom.");
});

test("les shaders de base du kit existent toujours", async () => {
  const reel = await empreintes();
  for (const f of ["navigx_contour.gdshader", "navigx_stylise.gdshader", "navigx_peint.gdshader", "navigx_ocean.gdshader", "navigx_ciel.gdshader", "navigx_etalonnage.gdshader"]) {
    assert.ok(f in reel, `shader de base manquant : ${f}`);
  }
});
