// Prépare le projet Godot du jeu : le crée s'il n'existe pas (project.godot, scène de départ),
// y dépose le kit Navigx (carte, style, ciel, interface, capture) et les polices du style,
// puis laisse Godot importer les fichiers. Godot 4.7.2 (vérifié sur le PC de Jacob le 29 nov. 2026).
import { existsSync } from "node:fs";
import { copyFile, mkdir, readFile, readdir, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import type { Style } from "../../cerveau/fiche.js";
import { policesPour } from "../unity/interface.js";
import { nomDeProjet } from "../unity/projet.js";
import type { Lanceur } from "../unity/outils.js";

const DOSSIER_KIT = fileURLToPath(new URL("./modele/navigx/", import.meta.url));
const DOSSIER_POLICES = fileURLToPath(new URL("../unity/polices/", import.meta.url));

export const AUTOLOADS = {
  NavigxStyle: "*res://navigx/navigx_style.gd",
  NavigxUI: "*res://navigx/navigx_ui.gd",
  NavigxCapture: "*res://navigx/navigx_capture.gd",
  NavigxReglages: "*res://navigx/navigx_reglages.gd",
  NavigxPunch: "*res://navigx/navigx_punch.gd",
  NavigxPhoto: "*res://navigx/navigx_photo.gd",
};

export interface OptionsProjetGodot {
  lanceur: Lanceur;
  executableGodot: string;
  dossierJeux: string;
  noter: (texte: string) => Promise<void> | void;
  /** Ajouté au nom du dossier (ex. « -Godot » pour un essai à côté de la version Unity). */
  suffixe?: string;
}

async function ecrireSiDifferent(fichier: string, contenu: string | Buffer): Promise<boolean> {
  const actuel = await readFile(fichier).catch(() => null);
  const nouveau = typeof contenu === "string" ? Buffer.from(contenu, "utf8") : contenu;
  if (actuel && actuel.equals(nouveau)) return false;
  await mkdir(path.dirname(fichier), { recursive: true });
  await writeFile(fichier, nouveau);
  return true;
}

export function projectGodot(nom: string): string {
  return `; Projet créé par Navigx.
config_version=5

[application]

config/name="${nom.replace(/"/g, "")}"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.7", "Forward Plus")

[autoload]

${Object.entries(AUTOLOADS).map(([n, v]) => `${n}="${v}"`).join("\n")}

[display]

window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"

[rendering]

renderer/rendering_method="forward_plus"
renderer/rendering_method.web="gl_compatibility"
anti_aliasing/quality/msaa_3d=2
anti_aliasing/quality/screen_space_aa=1
`;
}

/** Remet les autoloads Navigx dans project.godot s'ils manquent (sans toucher au reste). */
export function avecAutoloads(texte: string): string {
  let t = texte;
  if (!/^\[autoload\]/m.test(t)) t = t.trimEnd() + "\n\n[autoload]\n";
  for (const [n, v] of Object.entries(AUTOLOADS)) {
    if (new RegExp(`^${n}=`, "m").test(t)) continue;
    t = t.replace(/^\[autoload\]\s*\n/m, (m) => `${m}\n${n}="${v}"\n`);
  }
  return t;
}

/**
 * Les préréglages d'export (venus de « L'île du phare ») : Web et Windows. Les fichiers .json et .bin (plans, cartes,
 * terrains cuits) sont toujours inclus (Godot ne les embarque pas tout seul), web/ et export/ jamais.
 * exclure : chemins à ne pas embarquer (ex. ce que le jeu ne charge jamais, liste faite avec --verbose).
 */
export function presetsExport(exclure: string[] = []): string {
  const exclus = ["web/*", "export/*", ...exclure].join(", ");
  return `[preset.0]

name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="*.json, *.bin"
exclude_filter="${exclus}"
export_path="web/index.html"

[preset.0.options]

variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/canvas_resize_policy=2
progressive_web_app/enabled=false

[preset.1]

name="Windows"
platform="Windows Desktop"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.json, *.bin"
exclude_filter="${exclus}"
export_path="export/jeu.exe"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.1.options]

custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=1
binary_format/embed_pck=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=false
`;
}

const EXPORT_PRESETS = presetsExport();

const SCENE_DEPART = `[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://main.gd" id="1"]

[node name="Main" type="Node3D"]
script = ExtResource("1")
`;

const SCRIPT_DEPART = `extends Node3D
# Scène de départ créée par Navigx. Le constructeur la remplace par le vrai jeu.
`;

/** La mémoire du projet : Navigx y note les pièges rencontrés et les relit à chaque étape. */
export const LECONS_DEPART = `# Leçons de ce jeu

Navigx écrit ici ce qu'il a appris en construisant ce jeu (un piège, puis la solution), et le relit au début de chaque étape.
Tu peux aussi y écrire toi-même (ex. « le saut doit rester court »).

`;

/** Dépose le kit Navigx, le style et les polices. Renvoie vrai si quelque chose a changé. */
export async function deposerKitGodot(racine: string, style: Style | null): Promise<boolean> {
  let change = false;
  const dest = path.join(racine, "navigx");
  for (const n of await readdir(DOSSIER_KIT)) {
    if (!/\.(gd|gdshader)$/.test(n)) continue;
    change = (await ecrireSiDifferent(path.join(dest, n), await readFile(path.join(DOSSIER_KIT, n)))) || change;
  }
  if (style) change = (await ecrireSiDifferent(path.join(dest, "style.json"), JSON.stringify(style, null, 2))) || change;
  let rendu: string | null = style?.rendu ?? null;
  if (!rendu) {
    try {
      rendu = JSON.parse(await readFile(path.join(dest, "style.json"), "utf8")).rendu ?? null;
    } catch {
      rendu = null;
    }
  }
  const p = policesPour(rendu);
  const pol = path.join(dest, "polices");
  change = (await ecrireSiDifferent(path.join(pol, "titre.ttf"), await readFile(path.join(DOSSIER_POLICES, p.titre)))) || change;
  change = (await ecrireSiDifferent(path.join(pol, "texte.ttf"), await readFile(path.join(DOSSIER_POLICES, p.texte)))) || change;
  change = (await ecrireSiDifferent(
    path.join(pol, "polices.json"),
    JSON.stringify({ titre: p.titre, texte: p.texte, echelle_titre: p.echelle_titre, echelle_texte: p.echelle_texte }, null, 2),
  )) || change;
  await mkdir(path.join(pol, "licences"), { recursive: true });
  for (const l of p.licences) await copyFile(path.join(DOSSIER_POLICES, l), path.join(pol, "licences", l));
  const fichierProjet = path.join(racine, "project.godot");
  const actuel = await readFile(fichierProjet, "utf8").catch(() => null);
  if (actuel !== null) change = (await ecrireSiDifferent(fichierProjet, avecAutoloads(actuel))) || change;
  return change;
}

/**
 * Fait importer les fichiers par Godot (nouveaux modèles, scripts).
 * Puis relie chaque nouveau personnage au squelette humanoïde commun (navigx_os_communs.gd) et réimporte :
 * toutes les animations marchent alors sur tous les personnages.
 */
export async function importer(lanceur: Lanceur, executableGodot: string, racine: string) {
  const r = await lanceur.lancer(executableGodot, ["--headless", "--path", racine, "--import"], { cwd: racine, delaiMs: 600_000 });
  if (r.code !== 0 || !existsSync(path.join(racine, "navigx", "navigx_os_communs.gd"))) return r;
  const os = await lanceur.lancer(executableGodot, ["--headless", "--path", racine, "--script", "res://navigx/navigx_os_communs.gd"], { cwd: racine, delaiMs: 300_000 });
  const m = os.sortie.match(/NAVIGX_OS: (.*)/);
  let relies: { fichier: string }[] = [];
  try {
    relies = m ? (JSON.parse(m[1]).relies ?? []) : [];
  } catch {
    relies = [];
  }
  if (!relies.length) return r;
  const r2 = await lanceur.lancer(executableGodot, ["--headless", "--path", racine, "--import"], { cwd: racine, delaiMs: 600_000 });
  return {
    code: r2.code,
    sortie: `${r.sortie}\n${r2.sortie}\nNAVIGX: personnages reliés au squelette commun (os Hips, Head, LeftHand…) : ${relies.map((x) => x.fichier).join(", ")}`,
  };
}

export async function preparerProjetGodot(o: OptionsProjetGodot, titre: string | null | undefined, style: Style | null): Promise<string> {
  const nom = nomDeProjet(titre) + (o.suffixe ?? "");
  const racine = path.join(o.dossierJeux, nom);
  if (!existsSync(path.join(racine, "project.godot"))) {
    await o.noter(`Création du projet Godot ${nom}…`);
    await mkdir(racine, { recursive: true });
    await writeFile(path.join(racine, "project.godot"), projectGodot(titre?.trim() || nom), "utf8");
    await writeFile(path.join(racine, "main.tscn"), SCENE_DEPART, "utf8");
    await writeFile(path.join(racine, "main.gd"), SCRIPT_DEPART, "utf8");
  }
  await ecrireSiDifferent(path.join(racine, "export_presets.cfg"), EXPORT_PRESETS);
  if (!existsSync(path.join(racine, "lecons.md"))) await writeFile(path.join(racine, "lecons.md"), LECONS_DEPART, "utf8");
  await mkdir(path.join(racine, "web"), { recursive: true });
  await ecrireSiDifferent(path.join(racine, "web", ".gdignore"), "");
  await deposerKitGodot(racine, style);
  await o.noter("Godot importe les fichiers du projet…");
  const r = await importer(o.lanceur, o.executableGodot, racine);
  if (r.code !== 0) throw new Error(`Godot n'a pas pu importer le projet :\n${r.sortie.slice(-2000)}`);
  await o.noter("Projet Godot prêt.");
  return racine;
}

/** Fabrique la version web (Compatibility, sans threads : aucun en-tête spécial à servir). */
export async function exporterWeb(lanceur: Lanceur, executableGodot: string, racine: string) {
  await mkdir(path.join(racine, "web"), { recursive: true });
  return lanceur.lancer(
    executableGodot,
    ["--headless", "--path", racine, "--export-release", "Web", path.join(racine, "web", "index.html")],
    { cwd: racine, delaiMs: 900_000 },
  );
}
