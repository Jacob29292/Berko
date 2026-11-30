import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, readFile, rm, writeFile, mkdir } from "node:fs/promises";
import { existsSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { lanceurReel } from "../mains/unity/outils.js";
import { listeSauvegardes, revenir, sauvegarder } from "../mains/unity/sauvegarde.js";

test("sauvegarde avant chaque demande, puis retour en arrière sans rien perdre", async () => {
  const racine = await mkdtemp(path.join(tmpdir(), "navigx-sauv-"));
  try {
    await writeFile(path.join(racine, "main.gd"), "v1");
    await mkdir(path.join(racine, ".godot"));
    await writeFile(path.join(racine, ".godot", "cache"), "gros");
    const a = await sauvegarder(lanceurReel, racine, "Avant l'étape 1");
    assert.ok(a);
    assert.equal(await sauvegarder(lanceurReel, racine, "rien de neuf"), null, "pas de sauvegarde vide");

    await writeFile(path.join(racine, "main.gd"), "v2");
    await writeFile(path.join(racine, "nouveau.gd"), "ajouté par Navigx");
    await sauvegarder(lanceurReel, racine, "Étape 1 : fini");

    await revenir(lanceurReel, racine, a!);
    assert.equal(await readFile(path.join(racine, "main.gd"), "utf8"), "v1");
    assert.equal(existsSync(path.join(racine, "nouveau.gd")), false, "les fichiers ajoutés après partent");
    assert.equal(existsSync(path.join(racine, ".godot", "cache")), true, "le cache du moteur n'est pas touché");

    const liste = await listeSauvegardes(lanceurReel, racine);
    assert.deepEqual(liste.map((s) => s.message).slice(0, 2), ["Retour à : Avant l'étape 1", "Étape 1 : fini"]);
    // On peut revenir au retour : la version 2 est toujours là.
    await revenir(lanceurReel, racine, liste.find((s) => s.message === "Étape 1 : fini")!.id);
    assert.equal(await readFile(path.join(racine, "main.gd"), "utf8"), "v2");
    await assert.rejects(revenir(lanceurReel, racine, "0".repeat(40)), /inconnue/);
  } finally {
    await rm(racine, { recursive: true, force: true });
  }
});
