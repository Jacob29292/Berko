// La version web du jeu : Unity la fabrique pour que le créateur joue directement dans la page de Navigx.
// Navigx dépose un petit script d'éditeur dans le projet. Ce script surveille un fichier « demande »
// et lance la fabrication dans l'éditeur déjà ouvert (pas besoin de fermer Unity), puis écrit son état
// dans un fichier que Navigx lit. Comme ça, une fabrication de plusieurs minutes ne bloque rien.
import { mkdir, readFile, stat, writeFile } from "node:fs/promises";
import path from "node:path";

export const DOSSIER_WEB = path.join("Builds", "NavigxWeb");
const SCRIPT = path.join("Assets", "Navigx", "Editor", "NavigxWeb.cs");
const DEMANDE = path.join("Temp", "navigx-web-demande");
const ETAT = path.join("Temp", "navigx-web-etat.json");

export const SCRIPT_EDITEUR = `// Ajouté par Navigx : fabrique la version web du jeu pour y jouer dans la page de Navigx.
// Ne pas modifier : Navigx le remplace au besoin.
using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;

namespace Navigx
{
    [InitializeOnLoad]
    public static class NavigxWeb
    {
        const string Demande = "Temp/navigx-web-demande";
        const string Etat = "Temp/navigx-web-etat.json";
        const string Sortie = "Builds/NavigxWeb";
        static double prochain;
        static bool enCours;

        [Serializable]
        class EtatWeb { public string etat; public string message; public string quand; }

        static NavigxWeb()
        {
            EditorApplication.update += Verifier;
        }

        static void Ecrire(string etat, string message)
        {
            Directory.CreateDirectory("Temp");
            File.WriteAllText(Etat, JsonUtility.ToJson(new EtatWeb { etat = etat, message = message, quand = DateTime.UtcNow.ToString("o") }));
        }

        static void Verifier()
        {
            if (enCours || EditorApplication.timeSinceStartup < prochain) return;
            prochain = EditorApplication.timeSinceStartup + 1;
            if (!File.Exists(Demande)) return;
            if (EditorApplication.isCompiling || EditorApplication.isUpdating) return;
            if (EditorApplication.isPlaying) { EditorApplication.isPlaying = false; return; }
            File.Delete(Demande);
            enCours = true;
            Ecrire("en_cours", "Unity fabrique la version web du jeu.");
            EditorApplication.delayCall += Fabriquer;
        }

        public static void Fabriquer()
        {
            try
            {
                if (!BuildPipeline.IsBuildTargetSupported(BuildTargetGroup.WebGL, BuildTarget.WebGL))
                {
                    Ecrire("module_manquant", "Le module Web de Unity n'est pas installé pour cette version de l'éditeur.");
                    return;
                }
                var scenes = EditorBuildSettings.scenes.Where(s => s.enabled).Select(s => s.path).ToArray();
                if (scenes.Length == 0)
                {
                    var active = EditorSceneManager.GetActiveScene().path;
                    scenes = !string.IsNullOrEmpty(active)
                        ? new[] { active }
                        : AssetDatabase.FindAssets("t:Scene", new[] { "Assets" }).Select(AssetDatabase.GUIDToAssetPath).Take(1).ToArray();
                }
                if (scenes.Length == 0)
                {
                    Ecrire("erreur", "Aucune scène à mettre dans le jeu.");
                    return;
                }
                // Pas de compression : le petit serveur de Navigx sert les fichiers tels quels.
                PlayerSettings.WebGL.compressionFormat = WebGLCompressionFormat.Disabled;
                // Le jeu crée ses objets par code : rien dans la scène ne dit à Unity de garder
                // les shaders et composants qu'il utilise. Sans ça : objets magenta, colliders absents.
                PlayerSettings.stripEngineCode = false;
                InclureShaders(
                    "Universal Render Pipeline/Lit", "Universal Render Pipeline/Simple Lit", "Universal Render Pipeline/Unlit",
                    "Universal Render Pipeline/Particles/Unlit", "Sprites/Default", "UI/Default", "Unlit/Color", "Standard", "Navigx/Stylise", "Navigx/Ciel");
                // Une vieille version ne doit jamais passer pour la nouvelle.
                var index = Path.Combine(Sortie, "index.html");
                if (File.Exists(index)) File.Delete(index);
                var options = new BuildPlayerOptions { scenes = scenes, locationPathName = Sortie, target = BuildTarget.WebGL, options = BuildOptions.None };
                var rapport = BuildPipeline.BuildPlayer(options);
                if (rapport.summary.result == BuildResult.Succeeded && File.Exists(index))
                    Ecrire("pret", "Version web prête en " + Math.Round(rapport.summary.totalTime.TotalSeconds) + " s.");
                else if (!File.Exists(index) && rapport.summary.result == BuildResult.Succeeded)
                    Ecrire("module_manquant", "Unity n'a rien fabriqué. Si le module Web vient d'être installé, il faut fermer et rouvrir Unity.");
                else
                    Ecrire("erreur", "La fabrication a échoué (" + rapport.summary.result + ", " + rapport.summary.totalErrors + " erreur(s)). Regarde la console de Unity.");
            }
            catch (Exception e)
            {
                Ecrire("erreur", e.Message);
            }
            finally
            {
                enCours = false;
            }
        }

        /// Ajoute ces shaders à « Always Included Shaders », pour que Shader.Find marche dans le jeu fabriqué.
        static void InclureShaders(params string[] noms)
        {
            var reglages = AssetDatabase.LoadAssetAtPath<GraphicsSettings>("ProjectSettings/GraphicsSettings.asset");
            if (reglages == null) return;
            var so = new SerializedObject(reglages);
            var liste = so.FindProperty("m_AlwaysIncludedShaders");
            foreach (var nom in noms)
            {
                var shader = Shader.Find(nom);
                if (shader == null) continue;
                var deja = false;
                for (var i = 0; i < liste.arraySize; i++)
                    if (liste.GetArrayElementAtIndex(i).objectReferenceValue == shader) deja = true;
                if (deja) continue;
                liste.InsertArrayElementAtIndex(liste.arraySize);
                liste.GetArrayElementAtIndex(liste.arraySize - 1).objectReferenceValue = shader;
            }
            so.ApplyModifiedProperties();
            AssetDatabase.SaveAssets();
        }
    }
}
`;

export type EtatWeb = "aucune" | "demandee" | "en_cours" | "pret" | "erreur" | "module_manquant";

export interface VueWeb {
  etat: EtatWeb;
  message: string;
  /** Une version jouable existe (peut-être plus ancienne que la dernière demande). */
  jouable: boolean;
  quand: string | null;
}

/** Dépose le script d'éditeur (seulement s'il a changé, pour ne pas forcer une recompilation). */
export async function installerScript(racine: string): Promise<boolean> {
  const fichier = path.join(racine, SCRIPT);
  const actuel = await readFile(fichier, "utf8").catch(() => null);
  if (actuel === SCRIPT_EDITEUR) return false;
  await mkdir(path.dirname(fichier), { recursive: true });
  await writeFile(fichier, SCRIPT_EDITEUR, "utf8");
  return true;
}

/** Demande une nouvelle version web. L'éditeur la fabrique dès qu'il est libre. */
export async function demanderVersionWeb(racine: string): Promise<boolean> {
  const nouveauScript = await installerScript(racine);
  await mkdir(path.join(racine, "Temp"), { recursive: true });
  await writeFile(path.join(racine, DEMANDE), new Date().toISOString(), "utf8");
  await writeFile(
    path.join(racine, ETAT),
    JSON.stringify({ etat: "demandee", message: "En attente de Unity.", quand: new Date().toISOString() }),
    "utf8",
  );
  return nouveauScript;
}

export async function etatVersionWeb(racine: string): Promise<VueWeb> {
  const jouable = await stat(path.join(racine, DOSSIER_WEB, "index.html")).then(() => true, () => false);
  try {
    const e = JSON.parse(await readFile(path.join(racine, ETAT), "utf8")) as { etat: EtatWeb; message: string; quand: string };
    // Une demande que Unity ne prend jamais (éditeur fermé, script pas compilé) ne doit rien bloquer.
    const age = Date.now() - Date.parse(e.quand ?? "");
    if (e.etat === "demandee" && age > 5 * 60_000) {
      return { etat: "erreur", message: "Unity n'a pas pris la demande. L'éditeur du jeu est-il ouvert ?", quand: e.quand, jouable };
    }
    if (e.etat === "en_cours" && age > 60 * 60_000) {
      return { etat: "erreur", message: "La fabrication dure depuis plus d'une heure. Regarde la fenêtre de Unity.", quand: e.quand, jouable };
    }
    return { etat: e.etat, message: e.message ?? "", quand: e.quand ?? null, jouable };
  } catch {
    return { etat: jouable ? "pret" : "aucune", message: "", quand: null, jouable };
  }
}

const TYPES_JEU: Record<string, string> = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".wasm": "application/wasm",
  ".data": "application/octet-stream",
  ".json": "application/json; charset=utf-8",
  ".png": "image/png",
  ".ico": "image/x-icon",
  ".svg": "image/svg+xml",
};

/** Un fichier de la version web, sans pouvoir sortir de son dossier. */
export async function fichierJeu(racine: string, relatif: string): Promise<{ type: string; contenu: Buffer } | null> {
  const base = path.resolve(racine, DOSSIER_WEB);
  const normal = decodeURIComponent(relatif || "index.html").replace(/\\/g, "/");
  const complet = path.resolve(base, normal);
  if (!complet.startsWith(base + path.sep)) return null;
  const type = TYPES_JEU[path.extname(complet).toLowerCase()];
  if (!type) return null;
  const contenu = await readFile(complet).catch(() => null);
  if (!contenu) return null;
  if (path.basename(complet).toLowerCase() === "index.html") return { type, contenu: Buffer.from(avecProtections(contenu.toString("utf8")), "utf8") };
  return { type, contenu };
}

// Le navigateur peut refuser de capturer la souris (page pas encore cliquée, cadre, autre onglet).
// Sans ça, Unity affiche une grosse alerte d'erreur au joueur : on ignore ce refus, le jeu continue.
const PROTECTIONS = `<script>/* Navigx */window.addEventListener("unhandledrejection",function(e){var r=String(e.reason&&(e.reason.name||"")+" "+(e.reason.message||e.reason));if(/pointer ?lock|WrongDocumentError|NotAllowedError/i.test(r)){e.preventDefault();e.stopImmediatePropagation();}},true);</script>`;

export function avecProtections(html: string): string {
  if (html.includes("/* Navigx */")) return html;
  return /<head[^>]*>/i.test(html) ? html.replace(/<head[^>]*>/i, (m) => m + PROTECTIONS) : PROTECTIONS + html;
}
