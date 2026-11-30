import { test } from "node:test";
import assert from "node:assert/strict";
import { verifierGltf } from "../cerveau/atelier/verif3d.js";

/** Un faux glTF : un mesh dont la boîte va de min à max, sous un nœud avec échelle. */
function faux(min: number[], max: number[], triangles: number, o: { echelle?: number; rotation?: number[]; noir?: boolean } = {}) {
  return {
    scene: 0,
    scenes: [{ nodes: [0] }],
    nodes: [{ scale: [o.echelle ?? 1, o.echelle ?? 1, o.echelle ?? 1], rotation: o.rotation, children: [1] }, { mesh: 0 }],
    meshes: [{ primitives: [{ attributes: { POSITION: 0 }, indices: 1, material: 0 }] }],
    accessors: [{ count: 100, min, max }, { count: triangles * 3 }],
    materials: [{ name: "corps", pbrMetallicRoughness: o.noir ? { baseColorFactor: [0, 0, 0, 1] } : { baseColorTexture: { index: 0 } } }],
    textures: o.noir ? [] : [{ source: 0 }],
  };
}

test("un bon personnage passe toutes les vérifications", () => {
  const v = verifierGltf(faux([-0.3, 0, -0.2], [0.3, 1.7, 0.2], 8000), { categorie: "personnage", hauteur_m: 1.7 });
  assert.deepEqual(v.problemes, []);
  assert.equal(v.triangles, 8000);
  assert.ok(Math.abs(v.taille_m[1] - 1.7) < 1e-6);
});

test("les vérifications trouvent les problèmes de la recherche", () => {
  const lourd = verifierGltf(faux([-0.3, 0, -0.2], [0.3, 1.7, 0.2], 25000), { categorie: "personnage" });
  assert.match(lourd.problemes.join(" "), /Trop lourd/);

  const cm = verifierGltf(faux([-30, 0, -20], [30, 170, 20], 8000), { categorie: "personnage" });
  assert.match(cm.problemes.join(" "), /Mauvaise échelle/);
  const cmCorrige = verifierGltf(faux([-30, 0, -20], [30, 170, 20], 8000, { echelle: 0.01 }), { categorie: "personnage" });
  assert.deepEqual(cmCorrige.problemes, [], "l'échelle 0,01 du nœud est prise en compte");

  // Rotation de 90° autour de X : le perso est couché.
  const s = Math.SQRT1_2;
  const couche = verifierGltf(faux([-0.3, 0, -0.2], [0.3, 1.7, 0.2], 8000, { rotation: [s, 0, 0, s] }), { categorie: "personnage" });
  assert.match(couche.problemes.join(" "), /couché/);

  const noir = verifierGltf(faux([-0.3, 0, -0.2], [0.3, 1.7, 0.2], 8000, { noir: true }), { categorie: "personnage" });
  assert.match(noir.problemes.join(" "), /noir/);

  const flotte = verifierGltf(faux([-0.3, 0.8, -0.2], [0.3, 2.5, 0.2], 8000), { categorie: "personnage" });
  assert.match(flotte.problemes.join(" "), /pieds/);
});

test("un personnage riggé et animé : os humains trouvés, animations lues", async () => {
  const { readFile } = await import("node:fs/promises");
  const { jsonDuGlb } = await import("../cerveau/atelier/verif3d.js");
  const g = jsonDuGlb(await readFile(new URL("./fixtures/perso-rig.glb", import.meta.url)));
  const v = verifierGltf(g, { categorie: "objet", squelette: true, animations: true });
  assert.equal(v.os?.nombre, 22);
  assert.deepEqual(v.os?.manquants, []);
  assert.deepEqual(v.animations, ["Saluer"]);
  assert.ok(!v.problemes.some((p) => /os|squelette|animation|peau/i.test(p)), v.problemes.join(" "));

  const sansOs = verifierGltf({ ...g, skins: [] }, { categorie: "objet", squelette: true });
  assert.match(sansOs.problemes.join(" "), /Pas de squelette/);

  const renomme = JSON.parse(JSON.stringify(g));
  for (const n of renomme.nodes) if (/Hand/.test(n.name ?? "")) n.name = "Bone_" + Math.random();
  const mains = verifierGltf(renomme, { categorie: "objet", squelette: true, animations: true });
  assert.match(mains.problemes.join(" "), /main gauche, main droite/);

  const sansAnim = verifierGltf({ ...g, animations: [] }, { categorie: "objet", animations: true });
  assert.match(sansAnim.problemes.join(" "), /Aucune animation/);
});
