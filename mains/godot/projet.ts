// Prépare le projet Godot du jeu : le crée s'il n'existe pas (project.godot, scène de départ),
// y dépose le kit Navigx (carte, style, ciel, interface, capture) et les polices du style,
// puis laisse Godot importer les fichiers. Godot 4.7.2 (vérifié sur le PC de Jacob le 29 nov. 2026).
import { createHash } from "node:crypto";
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
  /** La bibliothèque Navigx (assets à licence vérifiée) : on y prend le mannequin animé du joueur. */
  bibliotheque?: string;
}

/** Le mannequin animé de NavigxJoueur (Universal Animation Library de Quaternius, CC0), dans la bibliothèque Navigx. */
export const MANNEQUIN = {
  dossier: path.join("UniversalAnimationLibrary", "Universal Animation Library[Standard]"),
  glb: path.join("Unreal-Godot", "UAL1_Standard.glb"),
  dest: path.join("animations", "quaternius"),
};

/**
 * Copie le mannequin animé dans le projet (res://animations/quaternius/UAL1_Standard.glb, là où NavigxJoueur le cherche)
 * avec sa licence et sa fiche (le registre des crédits la lit). Renvoie faux si la bibliothèque ne l'a pas : le joueur
 * aura alors une silhouette simple.
 */
export async function deposerMannequin(racine: string, bibliotheque: string): Promise<boolean> {
  const src = path.join(bibliotheque, MANNEQUIN.dossier);
  if (!existsSync(path.join(src, MANNEQUIN.glb))) return false;
  const dest = path.join(racine, MANNEQUIN.dest);
  await mkdir(dest, { recursive: true });
  await ecrireSiDifferent(path.join(dest, "UAL1_Standard.glb"), await readFile(path.join(src, MANNEQUIN.glb)));
  for (const f of ["License.txt", "README.txt"]) {
    if (existsSync(path.join(src, f))) await ecrireSiDifferent(path.join(dest, f), await readFile(path.join(src, f)));
  }
  const fiche = path.join(bibliotheque, "UniversalAnimationLibrary", "navigx-pack.json");
  if (existsSync(fiche)) await ecrireSiDifferent(path.join(dest, "navigx-pack.json"), await readFile(fiche));
  return true;
}

/**
 * La garde du kit dans un projet : les fichiers navigx/*.gd|gdshader doivent être ceux du modèle (EMPREINTES.json).
 * Renvoie les fichiers changés ou manquants (vide = le kit est intact).
 */
export async function verifierKitGodot(racine: string): Promise<{ changes: string[]; manquants: string[] }> {
  const attendu = JSON.parse(await readFile(path.join(DOSSIER_KIT, "EMPREINTES.json"), "utf8")) as Record<string, string>;
  const changes: string[] = [];
  const manquants: string[] = [];
  for (const [f, e] of Object.entries(attendu)) {
    if (!/\.(gd|gdshader)$/.test(f)) continue;
    const texte = await readFile(path.join(racine, "navigx", f)).catch(() => null);
    if (!texte) {
      manquants.push(f);
      continue;
    }
    const h = createHash("sha256").update(texte.toString("utf8").replace(/\r\n/g, "\n")).digest("hex").slice(0, 16);
    if (h !== e) changes.push(f);
  }
  return { changes, manquants };
}

/** Ce que disent les tests du kit (navigx_test_*.gd) : une ligne par test, et vrai si tout est à 0. */
export interface ResultatTests {
  ok: boolean;
  lignes: string[];
  fps?: number;
}

/**
 * Lance les tests du kit sur le projet : placement et rives (sans fenêtre), caméra (petite fenêtre, 30 i/s fixes),
 * et, si mesurerFps, les images/seconde en qualité Bas (fenêtre). argsFenetre : où ouvrir la fenêtre.
 */
export async function testerProjetGodot(lanceur: Lanceur, executableGodot: string, racine: string, o: { mesurerFps?: boolean; argsFenetre?: string[] } = {}): Promise<ResultatTests> {
  const fen = o.argsFenetre ?? [];
  const lignes: string[] = [];
  let ok = true;
  const nombres = (l: string) => [...l.matchAll(/: (\d+)/g)].map((m) => Number(m[1]));
  const pl = await lanceur.lancer(executableGodot, ["--headless", "--path", racine, "-s", "res://navigx/navigx_test_placement.gd"], { cwd: racine, delaiMs: 300_000 });
  const lp = pl.sortie.split("\n").filter((l) => l.startsWith("TEST_PLACEMENT"));
  lignes.push(...lp);
  if (lp.length < 3 || lp.slice(1).some((l) => nombres(l).some((n) => n > 0))) ok = false;
  // Les collisions (passe collisions, déc. 2026) : objets qui s'interpénètrent, objets à portée sans collision.
  const co = await lanceur.lancer(executableGodot, ["--headless", "--path", racine, "-s", "res://navigx/navigx_test_collisions.gd"], { cwd: racine, delaiMs: 300_000 });
  const lco = co.sortie.split("\n").filter((l) => /^COLLISIONS (objets|rochers)/.test(l));
  lignes.push(...lco);
  if (lco.filter((l) => l.startsWith("COLLISIONS objets")).some((l) => /: [1-9]\d*$/.test(l.trim()))) ok = false;
  const ri = await lanceur.lancer(executableGodot, ["--headless", "--path", racine, "-s", "res://navigx/navigx_test_rives.gd"], { cwd: racine, delaiMs: 300_000 });
  const lr = ri.sortie.split("\n").filter((l) => l.startsWith("RIVES"));
  lignes.push(...lr);
  if (lr.length < 2 || !/pièges sans sortie : 0/.test(lr.join("\n"))) ok = false;
  const ca = await lanceur.lancer(executableGodot, [...fen, "--path", racine, "--fixed-fps", "30", "-s", "res://navigx/navigx_test_camera.gd"], { cwd: racine, delaiMs: 600_000 });
  const lc = ca.sortie.split("\n").find((l) => l.startsWith("TEST_CAMERA images testées"));
  // L'horizon (s'il y a un lointain du kit) : pas de ciel sous les cimes, une ligne qui varie, des crêtes lisibles.
  const ho = await lanceur.lancer(executableGodot, [...fen, "--path", racine, "--fixed-fps", "30", "-s", "res://navigx/navigx_test_horizon.gd"], { cwd: racine, delaiMs: 300_000 });
  const lh = ho.sortie.split("\n").find((l) => l.startsWith("HORIZON bilan"));
  if (lh) {
    lignes.push(lh);
    const m = lh.match(/au pire ([\d.]+) %.*au pire ([\d.]+) %.*au pire (\d+)\/255/);
    if (!m || Number(m[1]) >= 5 || Number(m[2]) <= 3 || Number(m[3]) < 10) ok = false;
  }
  lignes.push(lc ?? "TEST_CAMERA : pas de résultat");
  if (!lc || nombres(lc).slice(1).some((n) => n > 0) || nombres(lc)[0] < 100) ok = false;
  let fps: number | undefined;
  if (o.mesurerFps) {
    // Sur le jeu EXPORTÉ (Windows) : c'est ce que le joueur aura. Si l'export échoue (modèles d'export absents),
    // on mesure dans l'éditeur et on le dit.
    const ex = await exporterWindows(lanceur, executableGodot, racine);
    const exe = [path.join(racine, "export", "jeu.console.exe"), path.join(racine, "export", "jeu.exe")].find((f) => existsSync(f));
    const exporte = ex.code === 0 && exe !== undefined;
    const f = exporte && exe
      ? await lanceur.lancer(exe, [...fen, "--", "--mesure-fps", "--qualite=bas"], { cwd: path.dirname(exe), delaiMs: 180_000 })
      : await lanceur.lancer(executableGodot, [...fen, "--path", racine, "--", "--mesure-fps", "--qualite=bas"], { cwd: racine, delaiMs: 180_000 });
    const lf = f.sortie.split("\n").find((l) => l.startsWith("FPS moyenne"));
    lignes.push(lf ? `${lf} — ${exporte ? "jeu exporté" : "dans l'éditeur (export impossible)"}` : "FPS : pas de résultat");
    if (!exporte) lignes.push(`EXPORT Windows : échec\n${ex.sortie.slice(-600)}`);
    const m = lf?.match(/FPS moyenne (\d+)/);
    fps = m ? Number(m[1]) : undefined;
    if (!fps || fps < 60) ok = false;
  }
  const erreurs = [pl.sortie, ri.sortie, ca.sortie].join("\n").split("\n").filter((l) => /SCRIPT ERROR|Parse Error/.test(l));
  if (erreurs.length) {
    ok = false;
    lignes.push(...erreurs.slice(0, 5));
  }
  return { ok, lignes, fps };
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

/**
 * La scène de départ d'un jeu NEUF : déjà jouable avec le kit (un terrain doux peint, le joueur animé du kit et sa
 * caméra, quelques rochers posés, les points de visite et les crochets des tests). Le constructeur la fait grandir
 * étape par étape ; hauteur(x, z) reste (le kit et les tests s'en servent).
 */
export const SCRIPT_DEPART = `extends Node3D
# Scène de départ créée par Navigx : déjà jouable avec le kit. Le constructeur la fait grandir étape par étape.
# Garde hauteur(x, z) (le kit et les tests s'en servent), le joueur NavigxJoueur et les points « navigx_visite ».
# Tests : godot --path . --fixed-fps 30 -s res://navigx/navigx_test_camera.gd ; --headless -s res://navigx/navigx_test_placement.gd ;
# --headless -s res://navigx/navigx_test_rives.gd ; images/seconde : lance le jeu avec  -- --mesure-fps --qualite=bas

var joueur: NavigxJoueur


## Le relief : une prairie qui ondule doucement (au-dessus de l'eau partout : la mer du kit est au niveau 0).
func hauteur(x: float, z: float) -> float:
	return 2.0 + 0.7 * sin(x * 0.08) * cos(z * 0.07) + 0.3 * sin(x * 0.21 + z * 0.13)


func _ready() -> void:
	NavigxIle.terrain(self, hauteur, 80.0, 1.0, [], 3.0, Callable(), -5.0, 0.0)
	# Le lointain du kit : collines et forêt en silhouettes jusqu'à 2 km (on ne voit jamais le bord du terrain).
	NavigxLointain.creer(self, hauteur, 80.0)
	# Quelques rochers du kit, marqués pour le test de placement (rien ne flotte, rien ne se chevauche).
	for k in 3:
		var ou := [Vector3(9, 0, -6), Vector3(-11, 0, 4), Vector3(4, 0, 13)][k] as Vector3
		var ro := KitRoche.rocher("rocher_%d" % (1 + k), 40 + k)
		add_child(ro)
		ro.global_position = Vector3(ou.x, hauteur(ou.x, ou.z) - 0.15, ou.z)
		ro.set_meta("navigx_pose", "rocher_%d" % (1 + k))
		ro.set_meta("navigx_solide", 1.0)
	# Le joueur du kit : personnage animé (repos, marche, course), caméra 3e personne, E = action.
	joueur = NavigxJoueur.new()
	joueur.jeu = self
	add_child(joueur)
	joueur.global_position = Vector3(0, hauteur(0, 0) + 0.4, 0)
	# Points de visite du test caméra : le joueur y marche comme un vrai joueur.
	var visite := [Vector3(0, 0, -8), Vector3(8, 0, -2), Vector3(2, 0, 9), Vector3(-9, 0, 0)]
	for k in visite.size():
		var m := Marker3D.new(); m.name = "Visite%02d" % k
		m.add_to_group("navigx_visite")
		add_child(m)
		var v: Vector3 = visite[k]
		m.global_position = Vector3(v.x, hauteur(v.x, v.z), v.z)
	NavigxCamera.arreter_sur_objets_construits.call_deferred(self, [joueur])
	if OS.get_cmdline_user_args().has("--mesure-fps"):
		var mf := Node.new()
		mf.set_script(load("res://navigx/navigx_test_fps.gd"))
		mf.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(mf)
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
  // Le joueur animé du kit : le mannequin de la bibliothèque Navigx (sinon NavigxJoueur prend une silhouette simple).
  const biblio = o.bibliotheque ?? path.join(process.env.USERPROFILE || process.env.HOME || ".", "navigx-bibliotheque");
  if (!(await deposerMannequin(racine, biblio))) await o.noter("Mannequin animé introuvable dans la bibliothèque : le joueur sera une silhouette simple.");
  await o.noter("Godot importe les fichiers du projet…");
  const r = await importer(o.lanceur, o.executableGodot, racine);
  if (r.code !== 0) throw new Error(`Godot n'a pas pu importer le projet :\n${r.sortie.slice(-2000)}`);
  const kit = await verifierKitGodot(racine);
  if (kit.changes.length || kit.manquants.length) throw new Error(`Le kit Navigx du projet n'est pas intact (changés : ${kit.changes.join(", ") || "aucun"} ; manquants : ${kit.manquants.join(", ") || "aucun"}).`);
  await o.noter("Projet Godot prêt.");
  return racine;
}

/** Fabrique la version Windows (export/jeu.exe ; préréglage « Windows » de export_presets.cfg). */
export async function exporterWindows(lanceur: Lanceur, executableGodot: string, racine: string) {
  await mkdir(path.join(racine, "export"), { recursive: true });
  await ecrireSiDifferent(path.join(racine, "export", ".gdignore"), "");
  return lanceur.lancer(
    executableGodot,
    ["--headless", "--path", racine, "--export-release", "Windows", path.join(racine, "export", "jeu.exe")],
    { cwd: racine, delaiMs: 900_000 },
  );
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
