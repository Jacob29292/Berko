// Sauvegardes du projet de jeu, avant chaque demande à Navigx, avec retour en arrière en un clic.
// On utilise git dans le dossier du jeu (local seulement, rien n'est envoyé en ligne).
// Marche pour Unity et Godot : les gros dossiers que le moteur refait tout seul sont ignorés.
import { existsSync } from "node:fs";
import { readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import type { Lanceur } from "./outils.js";

const IGNORES = [
  "# Créé par Navigx : ce que le moteur refait tout seul n'est pas sauvegardé.",
  "Library/", "Temp/", "Logs/", "obj/", "UserSettings/", "Build/", "Builds/",
  ".godot/", "web/", "*.tmp", "captures-test/",
].join("\n");

const IDENTITE = ["-c", "user.name=Navigx", "-c", "user.email=navigx@localhost", "-c", "core.autocrlf=false", "-c", "core.quotepath=false"];

export interface Sauvegarde {
  id: string;
  quand: string;
  message: string;
}

async function git(l: Lanceur, racine: string, args: string[]) {
  return l.lancer("git", [...IDENTITE, "-C", racine, ...args], { cwd: racine, delaiMs: 120_000 });
}

async function preparer(l: Lanceur, racine: string) {
  if (!existsSync(path.join(racine, ".git"))) {
    const r = await git(l, racine, ["init", "-q"]);
    if (r.code !== 0) throw new Error(`Sauvegarde impossible (git est-il installé ?) : ${r.sortie.slice(-300)}`);
  }
  const fichier = path.join(racine, ".gitignore");
  const actuel = await readFile(fichier, "utf8").catch(() => "");
  if (!actuel.includes("Créé par Navigx")) await writeFile(fichier, `${IGNORES}\n${actuel}`, "utf8");
}

/** Sauvegarde l'état du jeu. Renvoie l'identifiant, ou null s'il n'y avait rien de nouveau. */
export async function sauvegarder(l: Lanceur, racine: string, message: string): Promise<string | null> {
  await preparer(l, racine);
  await git(l, racine, ["add", "-A"]);
  const etat = await git(l, racine, ["status", "--porcelain"]);
  if (!etat.sortie.trim()) return null;
  const r = await git(l, racine, ["commit", "-q", "-m", message.slice(0, 200)]);
  if (r.code !== 0) throw new Error(`Sauvegarde impossible : ${r.sortie.slice(-300)}`);
  const id = await git(l, racine, ["rev-parse", "HEAD"]);
  return id.sortie.trim().split(/\s+/).at(-1) ?? null;
}

/** Les dernières sauvegardes, la plus récente d'abord. */
export async function listeSauvegardes(l: Lanceur, racine: string, max = 30): Promise<Sauvegarde[]> {
  if (!existsSync(path.join(racine, ".git"))) return [];
  const r = await git(l, racine, ["log", `-n${max}`, "--format=%H%x09%cI%x09%s"]);
  if (r.code !== 0) return [];
  return r.sortie
    .split("\n")
    .map((ligne) => ligne.split("\t"))
    .filter((p) => p.length >= 3 && /^[0-9a-f]{40}$/.test(p[0]))
    .map(([id, quand, ...m]) => ({ id, quand, message: m.join("\t") }));
}

/** Remet le jeu comme il était à cette sauvegarde. L'état actuel est sauvegardé avant : on peut toujours revenir. */
export async function revenir(l: Lanceur, racine: string, id: string): Promise<void> {
  if (!/^[0-9a-f]{40}$/.test(id)) throw new Error("Sauvegarde inconnue.");
  const liste = await listeSauvegardes(l, racine, 200);
  const cible = liste.find((s) => s.id === id);
  if (!cible) throw new Error("Sauvegarde inconnue.");
  await sauvegarder(l, racine, "Avant de revenir en arrière");
  const r = await git(l, racine, ["restore", `--source=${id}`, "--staged", "--worktree", "."]);
  if (r.code !== 0) throw new Error(`Retour impossible : ${r.sortie.slice(-300)}`);
  await sauvegarder(l, racine, `Retour à : ${cible.message}`);
}
