// Règle d'espace de « La carte déchirée » (« vaut mieux faire plus grand que plus petit ») : les mesures du navire
// (prises sur le modèle Blender par outils/blender/voilier/navire_blocage.py) et celles des plans (mesures-plans.json) ne
// descendent jamais sous les minimums de regle-espace.json.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import path from "node:path";

const dossier = path.join(import.meta.dirname, "..", "jeux", "carte-dechiree");
const lire = async (f: string) => JSON.parse(await readFile(path.join(dossier, f), "utf8"));

type Bornes = { min?: Record<string, number>; max?: Record<string, number> };

function verifier(nom: string, mesures: Record<string, unknown>, bornes: Bornes): string[] {
  const fautes: string[] = [];
  for (const [cle, mini] of Object.entries(bornes.min ?? {})) {
    const v = mesures[cle];
    if (typeof v !== "number") fautes.push(`${nom}.${cle} : mesure absente`);
    else if (v < mini) fautes.push(`${nom}.${cle} = ${v} < ${mini}`);
  }
  for (const [cle, maxi] of Object.entries(bornes.max ?? {})) {
    const v = mesures[cle];
    if (typeof v !== "number") fautes.push(`${nom}.${cle} : mesure absente`);
    else if (v > maxi) fautes.push(`${nom}.${cle} = ${v} > ${maxi}`);
  }
  return fautes;
}

test("le navire à 2 ponts respecte la règle d'espace et les références (mesures prises dans Blender)", async () => {
  const regle = await lire("regle-espace.json");
  const m = await lire("blender/navire_mesures.json");
  assert.deepEqual(verifier("navire", m, regle.navire), []);
  assert.equal(m.verification, "OK");
  if (m.formes_triangles) {   // formes finales : chaque groupe et le total sous leur budget
    for (const [k, v] of Object.entries(m.formes_triangles as Record<string, number>)) {
      assert.ok(v <= m.formes_budget[k], `triangles ${k} : ${v} > ${m.formes_budget[k]}`);
    }
  }
});

test("navire jouable : chaque pièce mobile balayée sans traversée ni bout libre, sous budget, testé dans Godot", async () => {
  const m = await lire("blender/navire_mesures.json");
  const a = m.asset;
  assert.ok(a, "navire_mesures.json n'a pas la section asset (lancer navire_asset.py)");
  assert.ok(a.nombre_etats >= 80, `seulement ${a.nombre_etats} états balayés`);
  assert.equal(a.total_traversees, 0);
  assert.equal(a.total_bouts_libres, 0);
  for (const [k, v] of Object.entries(a.triangles as Record<string, number>)) {
    assert.ok(v <= a.budget[k], `triangles ${k} : ${v} > ${a.budget[k]}`);
  }
  for (const p of ["vergue_misaine", "vergue_grand", "vergue_tapecul", "roue", "safran", "cabestan", "ancre", "canot",
                   "mat_grand_haut", "porte_cabine", "mantelet_0"]) {
    assert.ok(a.pivots.includes(p), `pivot manquant : ${p}`);
  }
  const godot = await readFile(path.join(dossier, "blender", "godot_test_navire_asset.txt"), "utf8");
  assert.match(godot, /RESULTAT : OK \(0 erreurs\)/);
  const fiche = await readFile(path.join(dossier, "navire-fiche.md"), "utf8");
  assert.match(fiche, /## 7\. Cahier des charges fonctionnel/);
});

test("references-echelle.md cite ses sources et la cible du navire", async () => {
  const ref = await readFile(path.join(dossier, "references-echelle.md"), "utf8");
  assert.match(ref, /https:\/\/seaofthieves\.wiki\.gg/);
  assert.match(ref, /proportions seulement/);
  assert.match(ref, /14 à 18 h/);
});

test("les plans (kit et îles) respectent la règle d'espace", async () => {
  const regle = await lire("regle-espace.json");
  const plans = await lire("mesures-plans.json");
  const fautes = [
    ...verifier("architecture", plans.architecture, regle.architecture),
    ...verifier("exterieur", plans.exterieur, regle.exterieur),
  ];
  assert.deepEqual(fautes, []);
});

test("les documents annoncent les mêmes mesures que mesures-plans.json", async () => {
  const plans = await lire("mesures-plans.json");
  const kit = await readFile(path.join(dossier, "kit-modulaire.md"), "utf8");
  const iles = await readFile(path.join(dossier, "iles-plans.md"), "utf8");
  const fr = (n: number) => String(n).replace(".", ",");
  const a = plans.architecture;
  assert.ok(kit.includes(`${fr(a.porte_largeur_m)} × ${fr(a.porte_hauteur_m)}`), "porte du kit");
  assert.ok(kit.includes(`plafond de ${fr(a.plafond_m)}`), "plafond du kit");
  const e = plans.exterieur;
  assert.ok(iles.includes(`chemins de ${fr(e.chemin_largeur_m)} m de large`), "chemins des îles");
  assert.ok(iles.includes(`quais de ${fr(e.quai_largeur_m)} m`), "quais des îles");
  assert.ok(iles.includes(`${fr(e.passe_largeur_m)} m de large`), "passe de l'Écueil");
  assert.ok(iles.includes(`${fr(e.ponton_largeur_m)} × ${fr(e.ponton_longueur_m)} m`), "ponton de Karreg Ruz");
});
