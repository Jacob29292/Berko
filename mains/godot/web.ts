// La version web d'un jeu Godot, pour y jouer dans la page de Navigx (export en quelques secondes).
import { readFile, stat, writeFile } from "node:fs/promises";
import path from "node:path";
import type { Lanceur } from "../unity/outils.js";
import { type VueWeb, avecProtections } from "../unity/web.js";
import { exporterWeb } from "./projet.js";

const ETAT = path.join("web", ".navigx-etat.json");

const TYPES: Record<string, string> = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".wasm": "application/wasm",
  ".pck": "application/octet-stream",
  ".png": "image/png",
  ".ico": "image/x-icon",
  ".svg": "image/svg+xml",
  ".json": "application/json; charset=utf-8",
};

export async function fabriquerWebGodot(l: Lanceur, executableGodot: string, racine: string): Promise<VueWeb> {
  const quand = new Date().toISOString();
  const r = await exporterWeb(l, executableGodot, racine);
  const ok = r.code === 0 && (await stat(path.join(racine, "web", "index.html")).then(() => true, () => false));
  const etat = ok
    ? { etat: "pret" as const, message: "", quand }
    : { etat: "erreur" as const, message: `Godot n'a pas pu fabriquer la version web : ${r.sortie.slice(-400)}`, quand };
  await writeFile(path.join(racine, ETAT), JSON.stringify(etat), "utf8").catch(() => {});
  return { ...etat, jouable: ok };
}

export async function etatWebGodot(racine: string): Promise<VueWeb> {
  const jouable = await stat(path.join(racine, "web", "index.html")).then(() => true, () => false);
  try {
    const e = JSON.parse(await readFile(path.join(racine, ETAT), "utf8"));
    return { etat: e.etat, message: e.message ?? "", quand: e.quand ?? null, jouable };
  } catch {
    return { etat: jouable ? "pret" : "aucune", message: "", quand: null, jouable };
  }
}

/** Un fichier de la version web, sans pouvoir sortir de son dossier. */
export async function fichierJeuGodot(racine: string, relatif: string): Promise<{ type: string; contenu: Buffer } | null> {
  const base = path.resolve(racine, "web");
  const normal = decodeURIComponent(relatif || "index.html").replace(/\\/g, "/");
  const complet = path.resolve(base, normal);
  if (!complet.startsWith(base + path.sep)) return null;
  const type = TYPES[path.extname(complet).toLowerCase()];
  if (!type) return null;
  const contenu = await readFile(complet).catch(() => null);
  if (!contenu) return null;
  if (path.basename(complet).toLowerCase() === "index.html") return { type, contenu: Buffer.from(avecProtections(contenu.toString("utf8")), "utf8") };
  return { type, contenu };
}
