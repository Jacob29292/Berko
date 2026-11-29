// Les cartes : l'IA ne place plus les objets à l'aveugle avec des coordonnées.
// Elle écrit un plan en grille (le sol, les objets avec leur place et leur direction, les clôtures),
// Navigx le vérifie ici (pas de chevauchement, portes vers la rue…), puis un code fixe dans Unity
// (NavigxCarte.cs) pose tout : aligné, tourné du bon côté, bien sur le sol, à la bonne taille.
import { mkdir, readFile, readdir, writeFile } from "node:fs/promises";
import path from "node:path";
import { z } from "zod";
import { ErreurOutil } from "./outils.js";

const Direction = z.enum(["N", "E", "S", "O"]);
type Direction = z.infer<typeof Direction>;

export const CarteSchema = z.object({
  case_m: z.number().min(1).max(20),
  largeur: z.number().int().min(4).max(80),
  hauteur: z.number().int().min(4).max(80),
  sol: z.array(z.string()),
  types_sol: z.array(
    z.object({
      symbole: z.string().length(1),
      nom: z.string().min(1),
      couleur: z.string().regex(/^#[0-9a-fA-F]{6}$/),
      bloque: z.boolean().optional(),
    }),
  ).min(1),
  modeles: z.array(
    z.object({
      id: z.string().min(1),
      ressource: z.string().min(1),
      devant: z.enum(["+Z", "-Z", "+X", "-X"]),
      collider: z.boolean().optional(),
      hauteur_m: z.number().positive().optional(),
    }),
  ),
  objets: z.array(
    z.object({
      modele: z.string(),
      x: z.number().int(),
      y: z.number().int(),
      l: z.number().int().min(1).optional(),
      h: z.number().int().min(1).optional(),
      face: z.union([Direction, z.literal("rue")]),
      remplissage: z.number().min(0.3).max(1).optional(),
    }),
  ).optional(),
  lignes: z.array(
    z.object({ modele: z.string(), x1: z.number().int(), y1: z.number().int(), x2: z.number().int(), y2: z.number().int() }),
  ).optional(),
  // ----- L'âme de la carte (tout est optionnel) -----
  /** Relief : collines autour du terrain de jeu et petites bosses dedans (les rues et les objets restent à plat). */
  relief: z.object({
    collines: z.number().min(0).max(1).optional(),
    ondulation: z.number().min(0).max(1).optional(),
    bordure_cases: z.number().int().min(0).max(12).optional(),
  }).optional(),
  /** Quartiers avec une intention (la place, la ferme, le boisé). */
  zones: z.array(
    z.object({ nom: z.string().min(1), x: z.number().int(), y: z.number().int(), l: z.number().int().min(1), h: z.number().int().min(1), ambiance: z.string().optional() }),
  ).optional(),
  /** Décor semé tout seul : herbe, fleurs, roches, arbres… sur un type de sol, dans une zone, ou dans la bordure (hors du terrain). */
  decor: z.array(
    z.object({
      modele: z.string(),
      sur: z.string().min(1),
      zone: z.string().optional(),
      densite: z.number().min(0).max(3),
      echelle: z.array(z.number().positive()).length(2).optional(),
      collider: z.boolean().optional(),
      vent: z.boolean().optional(),
    }),
  ).optional(),
  /** Le long d'un sol (ex. lampadaires le long de la rue, tournés vers elle). */
  le_long: z.array(z.object({ modele: z.string(), sol: z.string().length(1), tous_les: z.number().int().min(1).max(20) })).optional(),
  /** Autour d'un type d'objet (ex. barils et caisses près des maisons). */
  autour: z.array(z.object({ modele: z.string(), pres_de: z.string(), nombre: z.number().int().min(1).max(6) })).optional(),
  /** Éléments vivants. */
  vivant: z.object({
    fumee: z.array(z.string()).optional(),
    feuilles: z.boolean().optional(),
    lucioles: z.boolean().optional(),
    papillons: z.boolean().optional(),
  }).optional(),
});
export type Carte = z.infer<typeof CarteSchema>;

const LETTRES = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
const FLECHE: Record<Direction, string> = { N: "↑", E: "→", S: "↓", O: "←" };

export interface ResultatCarte {
  erreurs: string[];
  /** La carte prête pour Unity : les faces « rue » sont remplacées par N, E, S ou O. */
  carte: Carte | null;
  apercu: string;
}

/** Vérifie une carte et dessine un aperçu en texte. `ressourceExiste` dit si un modèle est dans un dossier Resources. */
export function verifierCarte(
  brut: unknown,
  ressourceExiste: (r: string) => boolean,
  aideRessource = "dans un dossier Resources du projet (importe-le d'abord, sans l'extension dans le chemin)",
): ResultatCarte {
  const p = CarteSchema.safeParse(brut);
  if (!p.success) {
    return { erreurs: p.error.issues.map((i) => `${i.path.join(".") || "carte"} : ${i.message}`), carte: null, apercu: "" };
  }
  const c: Carte = structuredClone(p.data);
  const erreurs: string[] = [];
  const W = c.largeur;
  const H = c.hauteur;

  // Le sol.
  if (c.sol.length !== H) erreurs.push(`sol : ${c.sol.length} lignes, il en faut ${H} (hauteur).`);
  const types = new Map(c.types_sol.map((t) => [t.symbole, t]));
  c.sol.forEach((ligne, y) => {
    if ([...ligne].length !== W) erreurs.push(`sol ligne ${y} : ${[...ligne].length} cases, il en faut ${W} (largeur).`);
    for (const s of new Set(ligne)) if (!types.has(s)) erreurs.push(`sol ligne ${y} : le symbole « ${s} » n'est pas dans types_sol.`);
  });
  if (erreurs.length) return { erreurs, carte: null, apercu: "" };
  const sol = (x: number, y: number) => types.get([...c.sol[y]][x])!;
  const dedans = (x: number, y: number) => x >= 0 && y >= 0 && x < W && y < H;

  // Les modèles.
  const modeles = new Map<string, Carte["modeles"][number]>();
  for (const m of c.modeles) {
    if (modeles.has(m.id)) erreurs.push(`modèle « ${m.id} » défini deux fois.`);
    modeles.set(m.id, m);
    if (!ressourceExiste(m.ressource)) {
      erreurs.push(`modèle « ${m.id} » : « ${m.ressource} » est introuvable ${aideRessource}.`);
    }
  }

  // Qui occupe chaque case (pour les chevauchements et l'aperçu).
  const occupe: (string | null)[][] = Array.from({ length: H }, () => Array<string | null>(W).fill(null));
  const dessin: string[][] = c.sol.map((l) => [...l]);
  const legende: string[] = [];

  const boutsDeLignes = new Set<string>();
  (c.lignes ?? []).forEach((l, i) => {
    boutsDeLignes.add(`${l.x1},${l.y1}`);
    boutsDeLignes.add(`${l.x2},${l.y2}`);
    const nom = `ligne ${i + 1} (${l.modele})`;
    if (!modeles.has(l.modele)) erreurs.push(`${nom} : modèle inconnu.`);
    if (l.x1 !== l.x2 && l.y1 !== l.y2) return erreurs.push(`${nom} : une ligne doit être droite (même x ou même y).`);
    if (!dedans(l.x1, l.y1) || !dedans(l.x2, l.y2)) return erreurs.push(`${nom} : sort de la carte.`);
    const dx = Math.sign(l.x2 - l.x1);
    const dy = Math.sign(l.y2 - l.y1);
    for (let x = l.x1, y = l.y1; ; x += dx, y += dy) {
      const bout = (x === l.x1 && y === l.y1) || (x === l.x2 && y === l.y2);
      // Deux clôtures peuvent se toucher dans un coin (au bout d'une des deux).
      const coin = occupe[y][x]?.startsWith("ligne") && (bout || boutsDeLignes.has(`${x},${y}`));
      if (occupe[y][x] && !coin) erreurs.push(`${nom} : la case (${x},${y}) est déjà prise par ${occupe[y][x]}.`);
      else if (sol(x, y).bloque) erreurs.push(`${nom} : la case (${x},${y}) est du ${sol(x, y).nom} (bloqué).`);
      occupe[y][x] = nom;
      dessin[y][x] = dy === 0 ? "=" : "‖";
      if (x === l.x2 && y === l.y2) break;
    }
  });

  (c.objets ?? []).forEach((o, i) => {
    const lettre = LETTRES[i] ?? "?";
    const l = o.l ?? 1;
    const h = o.h ?? 1;
    const nom = `objet ${lettre} (${o.modele} en ${o.x},${o.y})`;
    if (!modeles.has(o.modele)) erreurs.push(`${nom} : modèle inconnu.`);
    if (!dedans(o.x, o.y) || !dedans(o.x + l - 1, o.y + h - 1)) return erreurs.push(`${nom} : sort de la carte.`);
    let probleme = false;
    for (let y = o.y; y < o.y + h; y++) {
      for (let x = o.x; x < o.x + l; x++) {
        if (occupe[y][x]) {
          erreurs.push(`${nom} : chevauche ${occupe[y][x]} en (${x},${y}).`);
          probleme = true;
        } else if (sol(x, y).bloque) {
          erreurs.push(`${nom} : posé sur du ${sol(x, y).nom} (bloqué) en (${x},${y}).`);
          probleme = true;
        } else if (sol(x, y).nom.toLowerCase() === "rue") {
          erreurs.push(`${nom} : posé sur la rue en (${x},${y}). Laisse les rues libres.`);
          probleme = true;
        }
        occupe[y][x] = nom;
        dessin[y][x] = lettre;
      }
    }
    if (o.face === "rue") {
      const face = faceVersRue(o.x, o.y, l, h, (x, y) => dedans(x, y) && sol(x, y).nom.toLowerCase() === "rue");
      if (!face) {
        erreurs.push(`${nom} : face « rue », mais aucune case « rue » ne touche ses côtés.`);
        probleme = true;
      } else o.face = face;
    }
    if (!probleme) legende.push(`${lettre} = ${o.modele} (${l}×${h} cases, regarde ${FLECHE[o.face as Direction]} ${o.face})`);
  });

  // L'âme : zones, décor, le long, autour, vivant.
  const zones = new Map((c.zones ?? []).map((z) => [z.nom, z]));
  (c.zones ?? []).forEach((z) => {
    if (!dedans(z.x, z.y) || !dedans(z.x + z.l - 1, z.y + z.h - 1)) erreurs.push(`zone « ${z.nom} » : sort de la carte.`);
  });
  (c.decor ?? []).forEach((d, i) => {
    const nom = `decor ${i + 1} (${d.modele})`;
    if (!modeles.has(d.modele)) erreurs.push(`${nom} : modèle inconnu.`);
    if (d.sur !== "bordure" && d.sur !== "partout" && !types.has(d.sur)) erreurs.push(`${nom} : « sur » doit être un symbole de types_sol, « partout » ou « bordure ».`);
    if (d.zone && !zones.has(d.zone)) erreurs.push(`${nom} : zone « ${d.zone} » inconnue.`);
    if (d.echelle && d.echelle[0] > d.echelle[1]) erreurs.push(`${nom} : echelle [min, max] à l'envers.`);
  });
  (c.le_long ?? []).forEach((d, i) => {
    if (!modeles.has(d.modele)) erreurs.push(`le_long ${i + 1} : modèle « ${d.modele} » inconnu.`);
    if (!types.has(d.sol)) erreurs.push(`le_long ${i + 1} : sol « ${d.sol} » absent de types_sol.`);
  });
  (c.autour ?? []).forEach((d, i) => {
    if (!modeles.has(d.modele)) erreurs.push(`autour ${i + 1} : modèle « ${d.modele} » inconnu.`);
    if (!modeles.has(d.pres_de)) erreurs.push(`autour ${i + 1} : pres_de « ${d.pres_de} » n'est pas un modèle de la carte.`);
  });
  for (const f of c.vivant?.fumee ?? []) if (!modeles.has(f)) erreurs.push(`vivant.fumee : modèle « ${f} » inconnu.`);
  const ame: string[] = [];
  if (c.zones?.length) ame.push(`Zones : ${c.zones.map((z) => `${z.nom} (${z.x},${z.y} ${z.l}×${z.h})${z.ambiance ? ` : ${z.ambiance}` : ""}`).join(" ; ")}`);
  if (c.relief) ame.push(`Relief : collines ${c.relief.collines ?? 0.6}, ondulation ${c.relief.ondulation ?? 0.25}, bordure ${c.relief.bordure_cases ?? 6} cases`);
  if (c.decor?.length) ame.push(`Décor : ${c.decor.map((d) => `${d.modele} sur ${d.sur}${d.zone ? ` (${d.zone})` : ""} ×${d.densite}`).join(", ")}`);
  if (c.le_long?.length || c.autour?.length) ame.push(`Accessoires : ${[...(c.le_long ?? []).map((d) => `${d.modele} le long de « ${d.sol} » tous les ${d.tous_les}`), ...(c.autour ?? []).map((d) => `${d.nombre} ${d.modele} près de chaque ${d.pres_de}`)].join(", ")}`);
  if (c.vivant) ame.push(`Vivant : ${Object.entries(c.vivant).filter(([, v]) => v && (!Array.isArray(v) || v.length)).map(([k]) => k).join(", ") || "rien"}`);
  else ame.push("Conseil : ajoute relief, decor et vivant pour que la carte ait de l'âme (voir les consignes).");

  const lignes = [
    `Aperçu (${W}×${H} cases de ${c.case_m} m ; x vers la droite = Est, y vers le bas = Sud ; le haut est le Nord) :`,
    ...dessin.map((r) => r.join("")),
    ...legende,
    `Sol : ${c.types_sol.map((t) => `${t.symbole} = ${t.nom}${t.bloque ? " (bloqué)" : ""}`).join(", ")} · Clôtures : = et ‖`,
    ...ame,
  ];
  return { erreurs, carte: erreurs.length ? null : c, apercu: lignes.join("\n") };
}

/** Le côté de l'objet qui touche le plus de cases « rue ». */
function faceVersRue(x: number, y: number, l: number, h: number, estRue: (x: number, y: number) => boolean): Direction | null {
  const compte: Record<Direction, number> = { N: 0, E: 0, S: 0, O: 0 };
  for (let i = 0; i < l; i++) {
    if (estRue(x + i, y - 1)) compte.N++;
    if (estRue(x + i, y + h)) compte.S++;
  }
  for (let j = 0; j < h; j++) {
    if (estRue(x - 1, y + j)) compte.O++;
    if (estRue(x + l, y + j)) compte.E++;
  }
  const meilleur = (Object.entries(compte) as [Direction, number][]).sort((a, b) => b[1] - a[1])[0];
  return meilleur[1] > 0 ? meilleur[0] : null;
}

/** Les chemins Resources du projet (sans extension), ex. « Modeles/House_1 ». */
export async function ressourcesDuProjet(racine: string): Promise<Set<string>> {
  const trouvees = new Set<string>();
  async function parcourir(dossier: string, dansResources: string | null) {
    const noms = await readdir(dossier, { withFileTypes: true }).catch(() => []);
    for (const n of noms) {
      const complet = path.join(dossier, n.name);
      if (n.isDirectory()) {
        const base = n.name === "Resources" ? complet : dansResources;
        await parcourir(complet, base);
      } else if (dansResources && !n.name.endsWith(".meta")) {
        const rel = path.relative(dansResources, complet).split(path.sep).join("/");
        trouvees.add(rel.replace(/\.[^./]+$/, ""));
      }
    }
  }
  await parcourir(path.join(racine, "Assets"), null);
  return trouvees;
}

export const DOSSIER_CARTES = path.join("Assets", "Navigx", "Resources", "Cartes");
const SCRIPT_CARTE_CHEMIN = path.join("Assets", "Navigx", "Runtime", "NavigxCarte.cs");

/** Vérifie et écrit la carte, et dépose le code de placement. Renvoie le texte pour Claude. */
export async function ecrireCarte(racine: string, nom: string, json: string): Promise<string> {
  if (!/^[A-Za-z0-9_-]{1,40}$/.test(nom)) throw new ErreurOutil("Nom de carte : lettres, chiffres, - et _ seulement.");
  let brut: unknown;
  try {
    brut = JSON.parse(json);
  } catch (e) {
    throw new ErreurOutil(`La carte n'est pas du JSON valide : ${(e as Error).message}`);
  }
  const ressources = await ressourcesDuProjet(racine);
  const r = verifierCarte(brut, (x) => ressources.has(x));
  if (!r.carte) {
    throw new ErreurOutil(`Carte refusée, rien n'a été écrit. À corriger :\n- ${r.erreurs.join("\n- ")}${r.apercu ? `\n\n${r.apercu}` : ""}`);
  }
  await mkdir(path.join(racine, DOSSIER_CARTES), { recursive: true });
  await writeFile(path.join(racine, DOSSIER_CARTES, `${nom}.json`), JSON.stringify(r.carte, null, 2), "utf8");
  const nouveau = await deposerScriptCarte(racine);
  return (
    `Carte « ${nom} » écrite dans ${DOSSIER_CARTES.split(path.sep).join("/")}/${nom}.json.\n${r.apercu}\n\n` +
    (nouveau ? `Le code de placement Navigx (Assets/Navigx/Runtime/NavigxCarte.cs) vient d'être ajouté : lance ["recompile"].\n` : "") +
    `Dans le jeu : Navigx.NavigxCarte.Construire("${nom}") au démarrage, puis regarde le résultat avec vue_de_haut (en mode jeu).`
  );
}

export async function deposerScriptCarte(racine: string): Promise<boolean> {
  const fichier = path.join(racine, SCRIPT_CARTE_CHEMIN);
  const actuel = await readFile(fichier, "utf8").catch(() => null);
  if (actuel === SCRIPT_CARTE) return false;
  await mkdir(path.dirname(fichier), { recursive: true });
  await writeFile(fichier, SCRIPT_CARTE, "utf8");
  return true;
}

// Le code de placement, le même pour tous les jeux. Il n'utilise que des API de base de Unity.
export const SCRIPT_CARTE = `// Ajouté par Navigx : pose une carte écrite en grille (Resources/Cartes/<nom>.json).
// Ne pas modifier : Navigx le remplace au besoin.
using System;
using System.Collections.Generic;
using System.IO;
using UnityEngine;

namespace Navigx
{
    [Serializable] public class TypeSol { public string symbole; public string nom; public string couleur; public bool bloque; }
    [Serializable] public class ModeleCarte { public string id; public string ressource; public string devant = "+Z"; public bool collider = true; public float hauteur_m; }
    [Serializable] public class ObjetCarte { public string modele; public int x; public int y; public int l = 1; public int h = 1; public string face = "S"; public float remplissage = 0.9f; }
    [Serializable] public class LigneCarte { public string modele; public int x1; public int y1; public int x2; public int y2; }
    [Serializable] public class ReliefCarte { public float collines = -1f; public float ondulation = -1f; public int bordure_cases = -1; }
    [Serializable] public class ZoneCarte { public string nom; public int x; public int y; public int l = 1; public int h = 1; public string ambiance; }
    [Serializable] public class DecorCarte { public string modele; public string sur; public string zone; public float densite; public float[] echelle; public bool collider; public bool vent; }
    [Serializable] public class LeLongCarte { public string modele; public string sol; public int tous_les = 3; }
    [Serializable] public class AutourCarte { public string modele; public string pres_de; public int nombre = 2; }
    [Serializable] public class VivantCarte { public string[] fumee; public bool feuilles; public bool lucioles; public bool papillons; }
    [Serializable] public class Carte
    {
        public float case_m = 4f; public int largeur; public int hauteur;
        public string[] sol; public TypeSol[] types_sol; public ModeleCarte[] modeles; public ObjetCarte[] objets; public LigneCarte[] lignes;
        public ReliefCarte relief; public ZoneCarte[] zones; public DecorCarte[] decor; public LeLongCarte[] le_long; public AutourCarte[] autour; public VivantCarte vivant;
    }

    public static class NavigxCarte
    {
        public static Carte Actuelle { get; private set; }
        public static GameObject Racine { get; private set; }
        static bool[,] occupe;
        static readonly Dictionary<string, Material> materiaux = new Dictionary<string, Material>();

        /// Pose la carte Resources/Cartes/<nom>.json et renvoie l'objet qui contient tout.
        public static GameObject Construire(string nom = "carte")
        {
            var texte = Resources.Load<TextAsset>("Cartes/" + nom);
            if (texte == null) { Debug.LogError("Navigx : carte introuvable : Resources/Cartes/" + nom); return null; }
            var c = JsonUtility.FromJson<Carte>(texte.text);
            Actuelle = c;
            occupe = new bool[c.largeur, c.hauteur];
            if (Racine != null) UnityEngine.Object.Destroy(Racine);
            Racine = new GameObject("Carte_" + nom);
            hasard = new System.Random(nom.GetHashCode());
            var modeles = new Dictionary<string, ModeleCarte>();
            if (c.modeles != null) foreach (var m in c.modeles) modeles[m.id] = m;
            PreparerRelief(c);
            ConstruireTerrain(c);
            if (c.objets != null)
                foreach (var o in c.objets)
                {
                    ModeleCarte m;
                    if (modeles.TryGetValue(o.modele, out m)) PlacerObjet(c, m, o);
                    else Debug.LogError("Navigx : modèle inconnu dans la carte : " + o.modele);
                }
            if (c.lignes != null)
                foreach (var l in c.lignes)
                {
                    ModeleCarte m;
                    if (modeles.TryGetValue(l.modele, out m)) PlacerLigne(c, m, l);
                    else Debug.LogError("Navigx : modèle inconnu dans la carte : " + l.modele);
                }
            try { Habiller(c, modeles); } catch (Exception e) { Debug.LogError("Navigx : décor de la carte : " + e.Message); }
            try { Animer(c, modeles); } catch (Exception e) { Debug.LogError("Navigx : éléments vivants : " + e.Message); }
            Physics.SyncTransforms();
            return Racine;
        }

        /// Le centre d'une case (x vers l'Est, y vers le Sud), posé sur le sol (relief compris).
        public static Vector3 Position(float x, float y)
        {
            var c = Actuelle;
            var p = new Vector3((x + 0.5f - c.largeur / 2f) * c.case_m, 0f, (c.hauteur / 2f - y - 0.5f) * c.case_m);
            p.y = Hauteur(p.x, p.z);
            return p;
        }

        /// La hauteur du sol à une position du monde (0 sur les rues et sous les objets).
        public static float Hauteur(float mondeX, float mondeZ)
        {
            var c = Actuelle;
            if (c == null || plat == null) return 0f;
            return HauteurCase(mondeX / c.case_m + c.largeur / 2f, c.hauteur / 2f - mondeZ / c.case_m);
        }

        /// La case qui contient une position du monde.
        public static Vector2Int Case(Vector3 p)
        {
            var c = Actuelle;
            return new Vector2Int(Mathf.FloorToInt(p.x / c.case_m + c.largeur / 2f), Mathf.FloorToInt(c.hauteur / 2f - p.z / c.case_m));
        }

        public static bool CaseLibre(int x, int y)
        {
            var c = Actuelle;
            if (c == null || x < 0 || y < 0 || x >= c.largeur || y >= c.hauteur) return false;
            return !occupe[x, y];
        }

        /// Une position libre au hasard (pas dans un objet, une clôture ou un sol bloqué), loin d'un point si demandé.
        public static Vector3 PositionLibreAleatoire(Vector3 loinDe, float distanceMin)
        {
            var c = Actuelle;
            for (var essai = 0; essai < 300; essai++)
            {
                var x = UnityEngine.Random.Range(0, c.largeur);
                var y = UnityEngine.Random.Range(0, c.hauteur);
                if (!CaseLibre(x, y)) continue;
                var p = Position(x, y);
                if (distanceMin > 0f && Vector3.Distance(p, loinDe) < distanceMin) continue;
                return p;
            }
            return Position(c.largeur / 2f - 0.5f, c.hauteur / 2f - 0.5f);
        }

        public static Vector3 PositionLibreAleatoire() { return PositionLibreAleatoire(Vector3.zero, 0f); }

        static Material Materiau(string couleur)
        {
            Material m;
            if (materiaux.TryGetValue(couleur, out m) && m != null) return m;
            var shader = Shader.Find("Universal Render Pipeline/Lit");
            if (shader == null) shader = Shader.Find("Standard");
            m = new Material(shader);
            Color col;
            if (!ColorUtility.TryParseHtmlString(couleur, out col)) col = Color.gray;
            m.color = col;
            if (m.HasProperty("_BaseColor")) m.SetColor("_BaseColor", col);
            materiaux[couleur] = m;
            return m;
        }

        // ---------- Le relief et le sol ----------

        static System.Random hasard = new System.Random(1);
        static float[,] plat;      // 1 = doit rester à plat (rue, objet, clôture) ; -1 = eau ; 0 = libre
        static float collines, ondulation; static int bordure;
        static TypeSol solBordure;
        static readonly List<Transform> plantes = new List<Transform>();

        static float Alea() { return (float)hasard.NextDouble(); }
        static float Alea(float a, float b) { return a + (b - a) * Alea(); }

        static bool EstRue(TypeSol t)
        {
            if (t == null) return false;
            var n = t.nom.ToLowerInvariant();
            return n.Contains("rue") || n.Contains("route") || n.Contains("chemin") || n.Contains("sentier") || n.Contains("trottoir") || n.Contains("place") || n.Contains("pav");
        }

        static bool EstEau(TypeSol t) { return t != null && t.bloque && (t.nom.ToLowerInvariant().Contains("eau") || t.nom.ToLowerInvariant().Contains("lac") || t.nom.ToLowerInvariant().Contains("riv")); }

        static Dictionary<char, TypeSol> typesSol;
        static TypeSol SolDe(int x, int y)
        {
            var c = Actuelle;
            if (x < 0 || y < 0 || x >= c.largeur || y >= c.hauteur || y >= c.sol.Length || x >= c.sol[y].Length) return solBordure;
            TypeSol t;
            return typesSol.TryGetValue(c.sol[y][x], out t) ? t : solBordure;
        }

        static void PreparerRelief(Carte c)
        {
            typesSol = new Dictionary<char, TypeSol>();
            if (c.types_sol != null) foreach (var t in c.types_sol) if (!string.IsNullOrEmpty(t.symbole)) typesSol[t.symbole[0]] = t;
            var r = c.relief ?? new ReliefCarte();
            collines = r.collines >= 0f ? r.collines : 0.6f;
            ondulation = r.ondulation >= 0f ? r.ondulation : 0.25f;
            bordure = r.bordure_cases >= 0 ? r.bordure_cases : 6;
            // Le sol de la bordure : le sol le plus courant qui n'est ni une rue ni bloqué (souvent l'herbe).
            var compte = new Dictionary<TypeSol, int>();
            solBordure = null;
            for (var y = 0; y < c.hauteur && y < c.sol.Length; y++)
                foreach (var ch in c.sol[y])
                {
                    TypeSol t;
                    if (!typesSol.TryGetValue(ch, out t) || t.bloque || EstRue(t)) continue;
                    int n; compte.TryGetValue(t, out n); compte[t] = n + 1;
                    if (solBordure == null || compte[t] > compte[solBordure]) solBordure = t;
                }
            if (solBordure == null) solBordure = new TypeSol { symbole = ".", nom = "herbe", couleur = "#6DA34D" };

            plat = new float[c.largeur, c.hauteur];
            for (var y = 0; y < c.hauteur; y++)
                for (var x = 0; x < c.largeur; x++)
                {
                    var t = SolDe(x, y);
                    if (EstEau(t)) { plat[x, y] = -1f; occupe[x, y] = true; }
                    else if (t != null && t.bloque) { plat[x, y] = 1f; occupe[x, y] = true; }
                    else if (EstRue(t)) plat[x, y] = 1f;
                }
            if (c.objets != null)
                foreach (var o in c.objets)
                    for (var y = o.y - 1; y <= o.y + Mathf.Max(1, o.h); y++)
                        for (var x = o.x - 1; x <= o.x + Mathf.Max(1, o.l); x++)
                            if (x >= 0 && y >= 0 && x < c.largeur && y < c.hauteur && plat[x, y] >= 0f) plat[x, y] = 1f;
            if (c.lignes != null)
                foreach (var l in c.lignes)
                {
                    int dx = Math.Sign(l.x2 - l.x1), dy = Math.Sign(l.y2 - l.y1);
                    var n = Mathf.Abs(l.x2 - l.x1) + Mathf.Abs(l.y2 - l.y1) + 1;
                    for (int x = l.x1, y = l.y1, i = 0; i < n; i++, x += dx, y += dy)
                        if (x >= 0 && y >= 0 && x < c.largeur && y < c.hauteur && plat[x, y] >= 0f) plat[x, y] = 1f;
                }
        }

        static float Bruit(float x, float y) { return Mathf.PerlinNoise(x + 37.1f, y + 91.7f); }

        /// Hauteur en coordonnées de cases (u vers l'Est, v vers le Sud ; peut sortir de la grille).
        static float HauteurCase(float u, float v)
        {
            var c = Actuelle;
            var dx = Mathf.Max(0f, Mathf.Max(-u, u - c.largeur));
            var dy = Mathf.Max(0f, Mathf.Max(-v, v - c.hauteur));
            var dehors = Mathf.Sqrt(dx * dx + dy * dy);
            if (dehors > 0f)
            {
                // Les collines montent doucement autour du terrain de jeu.
                var monte = Mathf.SmoothStep(0f, 1f, Mathf.Clamp01((dehors - 0.3f) / Mathf.Max(1f, bordure * 0.7f)));
                var forme = 0.55f + 0.45f * Bruit(u * 0.17f, v * 0.17f) + 0.15f * Bruit(u * 0.6f, v * 0.6f);
                return collines * 2.4f * c.case_m * monte * forme;
            }
            // Dedans : petites bosses douces, à plat près des rues et des objets, creux pour l'eau.
            var x0 = Mathf.Clamp(Mathf.FloorToInt(u - 0.5f), 0, c.largeur - 1); var x1 = Mathf.Clamp(x0 + 1, 0, c.largeur - 1);
            var y0 = Mathf.Clamp(Mathf.FloorToInt(v - 0.5f), 0, c.hauteur - 1); var y1 = Mathf.Clamp(y0 + 1, 0, c.hauteur - 1);
            var fx = Mathf.Clamp01(u - 0.5f - x0); var fy = Mathf.Clamp01(v - 0.5f - y0);
            float libre = 0f, eau = 0f;
            Echantillon(x0, y0, (1 - fx) * (1 - fy), ref libre, ref eau);
            Echantillon(x1, y0, fx * (1 - fy), ref libre, ref eau);
            Echantillon(x0, y1, (1 - fx) * fy, ref libre, ref eau);
            Echantillon(x1, y1, fx * fy, ref libre, ref eau);
            var bosse = (Bruit(u * 0.33f, v * 0.33f) - 0.35f) * ondulation * 0.25f * c.case_m;
            return Mathf.Max(0f, bosse) * libre - eau * 0.18f * c.case_m;
        }

        static void Echantillon(int x, int y, float poids, ref float libre, ref float eau)
        {
            var p = plat[x, y];
            if (p < 0f) eau += poids; else if (p < 0.5f) libre += poids;
        }

        const string VERSION_SOL = "sol-3";

        /// Un nom de fichier qui change dès que la carte ou le code du sol change.
        static string FichierCacheSol(Carte c, int l, int h)
        {
            try
            {
                var texte = VERSION_SOL + l + "x" + h + JsonUtility.ToJson(c);
                ulong empreinte = 14695981039346656037UL;
                foreach (var ch in texte) { empreinte ^= ch; empreinte *= 1099511628211UL; }
                var dossier = Path.Combine(Application.persistentDataPath, "navigx-cache");
                Directory.CreateDirectory(dossier);
                return Path.Combine(dossier, "sol-" + empreinte.ToString("x16") + ".png");
            }
            catch (Exception) { return null; }
        }

        static readonly Dictionary<string, Color> teintes = new Dictionary<string, Color>();

        static Color Teinte(TypeSol t)
        {
            Color col;
            var cle = t != null ? t.couleur ?? "" : "";
            if (teintes.TryGetValue(cle, out col)) return col; // appelé pour chaque pixel du sol : on garde le résultat
            if (t == null || !ColorUtility.TryParseHtmlString(t.couleur, out col)) col = new Color(0.42f, 0.6f, 0.3f);
            teintes[cle] = col;
            return col;
        }

        static void ConstruireTerrain(Carte c)
        {
            var go = new GameObject("Sol");
            go.transform.SetParent(Racine.transform, false);
            int W = c.largeur, H = c.hauteur, B = bordure;
            int tw = W + 2 * B, th = H + 2 * B;

            // La texture : les sols avec des bords irréguliers et des nuances, pas des cases.
            // 48 pixels par case : assez fin pour voir les dalles d'une place à hauteur des yeux.
            const int P = 48;
            var largeurTex = Mathf.Min(4096, tw * P); var hauteurTex = Mathf.Min(4096, th * P);
            var tex = new Texture2D(largeurTex, hauteurTex, TextureFormat.RGB24, true);
            tex.wrapMode = TextureWrapMode.Clamp;
            tex.anisoLevel = 8; // pavés nets même vus de biais
            // La texture du sol prend plusieurs secondes à calculer : on la garde sur le disque,
            // et on la recalcule seulement si la carte change.
            var cache = FichierCacheSol(c, largeurTex, hauteurTex);
            byte[] deja = null;
            try { if (cache != null && File.Exists(cache)) deja = File.ReadAllBytes(cache); } catch (Exception) { deja = null; }
            if (deja != null && tex.LoadImage(deja) && tex.width == largeurTex && tex.height == hauteurTex)
            {
                tex.wrapMode = TextureWrapMode.Clamp;
                tex.anisoLevel = 8;
                tex.Apply(true, false);
            }
            else
            {
            if (tex.width != largeurTex || tex.height != hauteurTex) { tex = new Texture2D(largeurTex, hauteurTex, TextureFormat.RGB24, true); tex.wrapMode = TextureWrapMode.Clamp; tex.anisoLevel = 8; }
            var px = new Color32[largeurTex * hauteurTex];
            // Les hauteurs sur une grille grossière (4 par case), puis interpolées : sinon le calcul
            // par pixel rend le lancement du jeu très lent.
            const int Q = 4;
            int hw = tw * Q + 1, hh = th * Q + 1;
            var hauteurs = new float[hw * hh];
            for (var j = 0; j < hh; j++)
                for (var i = 0; i < hw; i++)
                    hauteurs[j * hw + i] = HauteurCase((float)i / Q - B, (float)j / Q - B);
            for (var j = 0; j < hauteurTex; j++)
                for (var i = 0; i < largeurTex; i++)
                {
                    var u = (i + 0.5f) / largeurTex * tw - B;
                    var v = (hauteurTex - j - 0.5f) / hauteurTex * th - B;
                    var wu = u + (Bruit(u * 0.8f, v * 0.8f) - 0.5f) * 0.7f;
                    var wv = v + (Bruit(u * 0.8f + 50f, v * 0.8f) - 0.5f) * 0.7f;
                    var t = SolDe(Mathf.FloorToInt(wu), Mathf.FloorToInt(wv));
                    var col = Teinte(t);
                    var nuance = 0.88f + 0.16f * Bruit(u * 1.4f, v * 1.4f) + 0.06f * (Bruit(u * 6f, v * 6f) - 0.5f);
                    if (EstRue(t))
                    {
                        nuance = 0.95f + 0.08f * (Bruit(u * 3f, v * 3f) - 0.5f);
                        var nomSol = t.nom.ToLowerInvariant();
                        if (nomSol.Contains("place") || nomSol.Contains("pav"))
                        {
                            // Des pavés : petits joints plus foncés, rangées décalées, nuance par pavé.
                            // Pavés anciens : petits, pas tous pareils, bords irréguliers, rangées décalées au hasard.
                            var pv = v * 6f + (Bruit(u * 9f, v * 9f) - 0.5f) * 0.3f;
                            var rangee = Mathf.Floor(pv);
                            var pu = u * 6f * (0.8f + 0.4f * Bruit(rangee * 3.7f, 1.3f)) + Bruit(rangee * 5.1f, 7.7f) + (Bruit(u * 9f + 30f, v * 9f) - 0.5f) * 0.3f;
                            var joint = Mathf.Min(Mathf.Min(pu - Mathf.Floor(pu), 1f - (pu - Mathf.Floor(pu))), Mathf.Min(pv - rangee, 1f - (pv - rangee)));
                            var teintePave = Bruit(Mathf.Floor(pu) * 7.3f, rangee * 3.1f);
                            nuance *= 0.8f + 0.32f * teintePave;
                            col = Color.Lerp(col, new Color(0.62f, 0.6f, 0.58f), 0.25f * Bruit(Mathf.Floor(pu) * 2.1f, rangee * 4.3f)); // quelques pavés plus gris
                            if (joint < 0.06f) nuance *= 0.7f;
                            else if (joint < 0.13f) nuance *= 0.92f; // bord arrondi du pavé
                        }
                    }
                    col *= nuance;
                    // Les collines au loin sont un peu plus sombres et plus vertes.
                    var hu = Mathf.Clamp((u + B) * Q, 0f, hw - 1.001f); var hv = Mathf.Clamp((v + B) * Q, 0f, hh - 1.001f);
                    int hi = (int)hu, hj = (int)hv; float fu = hu - hi, fv = hv - hj;
                    var hauteur = Mathf.Lerp(Mathf.Lerp(hauteurs[hj * hw + hi], hauteurs[hj * hw + hi + 1], fu),
                        Mathf.Lerp(hauteurs[(hj + 1) * hw + hi], hauteurs[(hj + 1) * hw + hi + 1], fu), fv);
                    if (hauteur > 0.5f) col = Color.Lerp(col, col * 0.82f, Mathf.Clamp01(hauteur / (6f * c.case_m)));
                    px[j * largeurTex + i] = col;
                }
            tex.SetPixels32(px);
            tex.Apply(true, false);
            try { if (cache != null) File.WriteAllBytes(cache, tex.EncodeToPNG()); } catch (Exception) { }
            }

            // Le maillage : une grille fine qui suit le relief.
            const int R = 2;
            int nx = tw * R, nz = th * R;
            var sommets = new Vector3[(nx + 1) * (nz + 1)];
            var uvs = new Vector2[sommets.Length];
            for (var j = 0; j <= nz; j++)
                for (var i = 0; i <= nx; i++)
                {
                    var u = (float)i / R - B;
                    var v = H + B - (float)j / R; // j monte vers le Nord
                    var x = (u - W / 2f) * c.case_m;
                    var z = (H / 2f - v) * c.case_m;
                    sommets[j * (nx + 1) + i] = new Vector3(x, HauteurCase(u, v), z);
                    uvs[j * (nx + 1) + i] = new Vector2((float)i / nx, (float)j / nz);
                }
            var triangles = new int[nx * nz * 6];
            var k = 0;
            for (var j = 0; j < nz; j++)
                for (var i = 0; i < nx; i++)
                {
                    var a = j * (nx + 1) + i;
                    triangles[k++] = a; triangles[k++] = a + nx + 1; triangles[k++] = a + 1;
                    triangles[k++] = a + 1; triangles[k++] = a + nx + 1; triangles[k++] = a + nx + 2;
                }
            var mesh = new Mesh();
            mesh.indexFormat = UnityEngine.Rendering.IndexFormat.UInt32;
            mesh.vertices = sommets; mesh.uv = uvs; mesh.triangles = triangles;
            mesh.RecalculateNormals(); mesh.RecalculateBounds();
            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            var shader = Shader.Find("Universal Render Pipeline/Lit");
            if (shader == null) shader = Shader.Find("Standard");
            var mat = new Material(shader);
            if (mat.HasProperty("_BaseMap")) mat.SetTexture("_BaseMap", tex);
            mat.mainTexture = tex;
            if (mat.HasProperty("_Smoothness")) mat.SetFloat("_Smoothness", 0.05f);
            go.AddComponent<MeshRenderer>().sharedMaterial = mat;
            go.AddComponent<MeshCollider>().sharedMesh = mesh;

            // L'eau : une surface plate dans les creux.
            for (var y = 0; y < H; y++)
                for (var x = 0; x < W; x++)
                {
                    if (plat[x, y] >= 0f) continue;
                    var eau = GameObject.CreatePrimitive(PrimitiveType.Quad);
                    eau.name = "Eau";
                    UnityEngine.Object.Destroy(eau.GetComponent<Collider>());
                    eau.transform.SetParent(go.transform, false);
                    var centre = new Vector3((x + 0.5f - W / 2f) * c.case_m, -0.06f * c.case_m, (H / 2f - y - 0.5f) * c.case_m);
                    eau.transform.position = centre;
                    eau.transform.rotation = Quaternion.Euler(90f, 0f, 0f);
                    eau.transform.localScale = new Vector3(c.case_m * 1.02f, c.case_m * 1.02f, 1f);
                    eau.GetComponent<Renderer>().sharedMaterial = Materiau(SolDe(x, y).couleur);
                }
        }

        // ---------- Le décor semé tout seul ----------

        static bool DansZone(Carte c, string zone, int x, int y)
        {
            if (string.IsNullOrEmpty(zone) || c.zones == null) return true;
            foreach (var z in c.zones)
                if (z.nom == zone) return x >= z.x && y >= z.y && x < z.x + z.l && y < z.y + z.h;
            return false;
        }

        static GameObject Semer(Carte c, ModeleCarte m, Vector3 position, float echelle, float lacet, bool collider, bool vent, Transform parent)
        {
            var racine = new GameObject(m.id);
            racine.transform.SetParent(parent, false);
            var v = Visuel(m, racine.transform);
            var b = Bornes(v);
            var taille = echelle;
            if (m.hauteur_m > 0f) taille *= m.hauteur_m / Mathf.Max(0.01f, b.size.y);
            v.transform.localScale = v.transform.localScale * taille;
            b = Bornes(v);
            v.transform.localPosition = new Vector3(-b.center.x, -b.min.y - 0.03f * b.size.y, -b.center.z);
            racine.transform.position = position;
            racine.transform.rotation = Quaternion.Euler(Alea(-3f, 3f), lacet, Alea(-3f, 3f));
            if (collider)
            {
                var boite = racine.AddComponent<BoxCollider>();
                // Pour un arbre : seulement le tronc (le bas, étroit) bloque.
                var etroit = Mathf.Min(b.size.x, b.size.z) * (b.size.y > 2.5f * Mathf.Min(b.size.x, b.size.z) ? 0.3f : 0.8f);
                boite.size = new Vector3(etroit, b.size.y, etroit);
                boite.center = new Vector3(0f, b.size.y / 2f, 0f);
            }
            if (vent) plantes.Add(v.transform);
            return racine;
        }

        static void Habiller(Carte c, Dictionary<string, ModeleCarte> modeles)
        {
            var parent = new GameObject("Decor").transform;
            parent.SetParent(Racine.transform, false);
            plantes.Clear();
            var total = 0;
            const int MAX = 2500;

            // Le long d'un sol : lampadaires, bancs… tournés vers lui, sur les cases libres qui le touchent.
            if (c.le_long != null)
                foreach (var d in c.le_long)
                {
                    ModeleCarte m;
                    if (!modeles.TryGetValue(d.modele, out m) || string.IsNullOrEmpty(d.sol)) continue;
                    var n = 0;
                    for (var y = 0; y < c.hauteur; y++)
                        for (var x = 0; x < c.largeur; x++)
                        {
                            if (!CaseLibre(x, y) || SolDe(x, y).symbole == d.sol) continue;
                            string face = null;
                            if (y > 0 && SolDe(x, y - 1).symbole == d.sol) face = "N";
                            else if (y < c.hauteur - 1 && SolDe(x, y + 1).symbole == d.sol) face = "S";
                            else if (x > 0 && SolDe(x - 1, y).symbole == d.sol) face = "O";
                            else if (x < c.largeur - 1 && SolDe(x + 1, y).symbole == d.sol) face = "E";
                            if (face == null) continue;
                            if (n++ % Mathf.Max(1, d.tous_les) != 0) continue;
                            var dir = Direction(face);
                            var p = Position(x, y) + dir * (c.case_m * 0.38f);
                            var lacet = Angle(dir) - Angle(AxeDevant(m.devant));
                            var g = Semer(c, m, p, 1f, lacet, true, false, parent);
                            g.transform.rotation = Quaternion.Euler(0f, lacet, 0f);
                            occupe[x, y] = true;
                            if (++total > MAX) return;
                        }
                }

            // Autour des objets : barils, caisses, pots de fleurs près des maisons.
            if (c.autour != null && c.objets != null)
                foreach (var d in c.autour)
                {
                    ModeleCarte m;
                    if (!modeles.TryGetValue(d.modele, out m)) continue;
                    foreach (var o in c.objets)
                    {
                        if (o.modele != d.pres_de) continue;
                        var poses = 0;
                        for (var essai = 0; essai < 30 && poses < d.nombre; essai++)
                        {
                            var x = o.x - 1 + hasard.Next(Mathf.Max(1, o.l) + 2);
                            var y = o.y - 1 + hasard.Next(Mathf.Max(1, o.h) + 2);
                            if (!CaseLibre(x, y) || EstRue(SolDe(x, y))) continue;
                            // Collé contre l'objet, pas au milieu de la case.
                            var centreObjet = Position(o.x + (Mathf.Max(1, o.l) - 1) / 2f, o.y + (Mathf.Max(1, o.h) - 1) / 2f);
                            var p = Position(x, y);
                            var versObjet = centreObjet - p; versObjet.y = 0f;
                            p += versObjet.normalized * c.case_m * 0.3f + new Vector3(Alea(-0.2f, 0.2f), 0f, Alea(-0.2f, 0.2f)) * c.case_m;
                            p.y = Hauteur(p.x, p.z);
                            Semer(c, m, p, Alea(0.85f, 1.15f), Alea(0f, 360f), true, false, parent);
                            occupe[x, y] = true;
                            poses++;
                            if (++total > MAX) return;
                        }
                    }
                }

            // Le décor semé : sur un type de sol, dans une zone, ou dans la bordure autour du terrain.
            if (c.decor != null)
                foreach (var d in c.decor)
                {
                    ModeleCarte m;
                    if (!modeles.TryGetValue(d.modele, out m)) continue;
                    var emin = d.echelle != null && d.echelle.Length == 2 ? d.echelle[0] : 0.8f;
                    var emax = d.echelle != null && d.echelle.Length == 2 ? d.echelle[1] : 1.25f;
                    var bordureSeulement = d.sur == "bordure";
                    int xmin = bordureSeulement ? -bordure : 0, ymin = bordureSeulement ? -bordure : 0;
                    int xmax = bordureSeulement ? c.largeur + bordure : c.largeur, ymax = bordureSeulement ? c.hauteur + bordure : c.hauteur;
                    for (var y = ymin; y < ymax; y++)
                        for (var x = xmin; x < xmax; x++)
                        {
                            var dedans = x >= 0 && y >= 0 && x < c.largeur && y < c.hauteur;
                            if (bordureSeulement == dedans) continue;
                            if (dedans)
                            {
                                if (occupe[x, y]) continue;
                                // Sur une rue ou une place : seulement si le décor le demande exprès (pots, bancs sur la place).
                                if (EstRue(SolDe(x, y)) ? SolDe(x, y).symbole != d.sur : (d.sur != "partout" && SolDe(x, y).symbole != d.sur)) continue;
                                if (!DansZone(c, d.zone, x, y)) continue;
                            }
                            // densite = nombre moyen par case (0,3 = une case sur trois).
                            var nombre = Mathf.FloorToInt(d.densite) + (Alea() < d.densite - Mathf.Floor(d.densite) ? 1 : 0);
                            for (var i = 0; i < nombre; i++)
                            {
                                var p = Position(x + Alea(-0.42f, 0.42f), y + Alea(-0.42f, 0.42f));
                                p.y = Hauteur(p.x, p.z);
                                Semer(c, m, p, Alea(emin, emax), Alea(0f, 360f), d.collider && dedans, d.vent, parent);
                                if (++total > MAX) return;
                            }
                            if (d.collider && dedans && nombre > 0) occupe[x, y] = true;
                        }
                }
        }

        // ---------- Les éléments vivants ----------

        static Material materiauParticule;
        static Material MateriauParticule()
        {
            if (materiauParticule != null) return materiauParticule;
            const int n = 64;
            var tex = new Texture2D(n, n, TextureFormat.RGBA32, false);
            for (var y = 0; y < n; y++)
                for (var x = 0; x < n; x++)
                {
                    var d = new Vector2(x - n / 2f + 0.5f, y - n / 2f + 0.5f).magnitude / (n / 2f);
                    var a = Mathf.Clamp01(1f - d); a = a * a * (3f - 2f * a);
                    tex.SetPixel(x, y, new Color(1f, 1f, 1f, a));
                }
            tex.Apply();
            var shader = Shader.Find("Sprites/Default");
            materiauParticule = new Material(shader);
            materiauParticule.mainTexture = tex;
            return materiauParticule;
        }

        static ParticleSystem Particules(string nom, Transform parent, Vector3 position)
        {
            var go = new GameObject(nom);
            go.transform.SetParent(parent, false);
            go.transform.position = position;
            var ps = go.AddComponent<ParticleSystem>();
            ps.Stop(true, ParticleSystemStopBehavior.StopEmittingAndClear);
            var rendu = go.GetComponent<ParticleSystemRenderer>();
            rendu.sharedMaterial = MateriauParticule();
            var main = ps.main;
            main.simulationSpace = ParticleSystemSimulationSpace.World;
            main.playOnAwake = true;
            main.loop = true;
            return ps;
        }

        static void Animer(Carte c, Dictionary<string, ModeleCarte> modeles)
        {
            var v = c.vivant;
            var parent = new GameObject("Vivant").transform;
            parent.SetParent(Racine.transform, false);
            var etendue = new Vector3(c.largeur * c.case_m, 1f, c.hauteur * c.case_m);

            // Fumée des cheminées : au-dessus de chaque objet de ces modèles.
            if (v != null && v.fumee != null && v.fumee.Length > 0)
                foreach (Transform enfant in Racine.transform)
                {
                    var avecFumee = false;
                    foreach (var id in v.fumee) if (!string.IsNullOrEmpty(id) && enfant.name.StartsWith(id + "_")) avecFumee = true;
                    if (!avecFumee) continue;
                    var b = Bornes(enfant.gameObject);
                    var ps = Particules("Fumee", parent, new Vector3(b.center.x + b.extents.x * 0.35f, b.max.y, b.center.z));
                    var main = ps.main;
                    main.startLifetime = 5f; main.startSpeed = 0.6f; main.startSize = new ParticleSystem.MinMaxCurve(0.8f, 1.6f);
                    main.startColor = new Color(0.85f, 0.85f, 0.88f, 0.55f); main.maxParticles = 60;
                    var em = ps.emission; em.rateOverTime = 3f;
                    var forme = ps.shape; forme.shapeType = ParticleSystemShapeType.Cone; forme.angle = 8f; forme.radius = 0.2f;
                    forme.rotation = new Vector3(-90f, 0f, 0f);
                    var taille = ps.sizeOverLifetime; taille.enabled = true; taille.size = new ParticleSystem.MinMaxCurve(1f, AnimationCurve.Linear(0f, 0.6f, 1f, 2.2f));
                    var couleur = ps.colorOverLifetime; couleur.enabled = true;
                    var g = new Gradient();
                    g.SetKeys(new[] { new GradientColorKey(Color.white, 0f), new GradientColorKey(Color.white, 1f) },
                        new[] { new GradientAlphaKey(0f, 0f), new GradientAlphaKey(0.6f, 0.15f), new GradientAlphaKey(0f, 1f) });
                    couleur.color = g;
                    var vel = ps.velocityOverLifetime; vel.enabled = true; vel.space = ParticleSystemSimulationSpace.World;
                    vel.x = new ParticleSystem.MinMaxCurve(0.3f, 0.7f); vel.y = new ParticleSystem.MinMaxCurve(0.4f, 0.8f); vel.z = new ParticleSystem.MinMaxCurve(-0.1f, 0.2f);
                    ps.Play();
                }

            // Feuilles qui tombent doucement sur tout le terrain.
            if (v != null && v.feuilles)
            {
                var ps = Particules("Feuilles", parent, new Vector3(0f, 9f, 0f));
                var main = ps.main;
                main.startLifetime = 9f; main.startSpeed = 0f; main.startSize = new ParticleSystem.MinMaxCurve(0.12f, 0.25f);
                main.startRotation = new ParticleSystem.MinMaxCurve(0f, 6.28f);
                main.gravityModifier = 0.02f; main.maxParticles = 300;
                main.startColor = new ParticleSystem.MinMaxGradient(new Color(0.85f, 0.55f, 0.2f), new Color(0.6f, 0.75f, 0.25f));
                var em = ps.emission; em.rateOverTime = 14f;
                var forme = ps.shape; forme.shapeType = ParticleSystemShapeType.Box; forme.scale = etendue;
                var bruit = ps.noise; bruit.enabled = true; bruit.strength = 0.8f; bruit.frequency = 0.25f;
                var rot = ps.rotationOverLifetime; rot.enabled = true; rot.z = new ParticleSystem.MinMaxCurve(-2f, 2f);
                ps.Play();
            }

            // Lucioles (la nuit) ou papillons (le jour) : petits points qui flottent près du sol.
            if (v != null && (v.lucioles || v.papillons))
            {
                var ps = Particules(v.lucioles ? "Lucioles" : "Papillons", parent, new Vector3(0f, 1.2f, 0f));
                var main = ps.main;
                main.startLifetime = 6f; main.startSpeed = 0.1f; main.maxParticles = 150;
                main.startSize = v.lucioles ? new ParticleSystem.MinMaxCurve(0.12f, 0.2f) : new ParticleSystem.MinMaxCurve(0.15f, 0.25f);
                main.startColor = v.lucioles ? new ParticleSystem.MinMaxGradient(new Color(1f, 0.95f, 0.5f), new Color(0.8f, 1f, 0.4f))
                    : new ParticleSystem.MinMaxGradient(new Color(1f, 1f, 1f), new Color(1f, 0.8f, 0.3f));
                var em = ps.emission; em.rateOverTime = 15f;
                var forme = ps.shape; forme.shapeType = ParticleSystemShapeType.Box; forme.scale = new Vector3(etendue.x, 1.5f, etendue.z);
                var bruit = ps.noise; bruit.enabled = true; bruit.strength = 1.2f; bruit.frequency = 0.5f;
                var couleur = ps.colorOverLifetime; couleur.enabled = true;
                var g = new Gradient();
                g.SetKeys(new[] { new GradientColorKey(Color.white, 0f), new GradientColorKey(Color.white, 1f) },
                    new[] { new GradientAlphaKey(0f, 0f), new GradientAlphaKey(1f, 0.2f), new GradientAlphaKey(1f, 0.8f), new GradientAlphaKey(0f, 1f) });
                couleur.color = g;
                ps.Play();
            }

            // Le vent : les plantes et les arbres se balancent un peu.
            if (plantes.Count > 0) Racine.AddComponent<NavigxVent>().Suivre(plantes);
        }
        static float Angle(Vector3 d) { return Mathf.Atan2(d.x, d.z) * Mathf.Rad2Deg; }

        static Vector3 AxeDevant(string devant)
        {
            switch (devant)
            {
                case "-Z": return Vector3.back;
                case "+X": return Vector3.right;
                case "-X": return Vector3.left;
                default: return Vector3.forward;
            }
        }

        static Vector3 Direction(string face)
        {
            switch (face)
            {
                case "N": return Vector3.forward;
                case "E": return Vector3.right;
                case "O": return Vector3.left;
                default: return Vector3.back;
            }
        }

        static Bounds Bornes(GameObject g)
        {
            var rendus = g.GetComponentsInChildren<Renderer>();
            if (rendus.Length == 0) return new Bounds(g.transform.position, Vector3.one);
            var b = rendus[0].bounds;
            for (var i = 1; i < rendus.Length; i++) b.Encapsulate(rendus[i].bounds);
            return b;
        }

        static GameObject Visuel(ModeleCarte m, Transform parent)
        {
            var modele = Resources.Load<GameObject>(m.ressource);
            GameObject v;
            if (modele == null)
            {
                Debug.LogError("Navigx : modèle introuvable : Resources/" + m.ressource);
                v = GameObject.CreatePrimitive(PrimitiveType.Cube);
            }
            else v = UnityEngine.Object.Instantiate(modele);
            v.name = "Visuel";
            v.transform.SetParent(parent, false);
            v.transform.localPosition = Vector3.zero;
            // Garder la rotation d'origine du modèle (souvent -90° venant de Blender), sinon il se couche.
            v.transform.localRotation = modele != null ? modele.transform.localRotation : Quaternion.identity;
            // Le modèle est seulement visuel : la collision est une boîte simple sur l'objet racine.
            foreach (var col in v.GetComponentsInChildren<Collider>()) UnityEngine.Object.Destroy(col);
            return v;
        }

        static void PlacerObjet(Carte c, ModeleCarte m, ObjetCarte o)
        {
            var l = Mathf.Max(1, o.l);
            var h = Mathf.Max(1, o.h);
            var racine = new GameObject(o.modele + "_" + o.x + "_" + o.y);
            racine.transform.SetParent(Racine.transform, false);
            var v = Visuel(m, racine.transform);
            // Tourner pour que le devant du modèle regarde du bon côté.
            var lacet = Angle(Direction(o.face)) - Angle(AxeDevant(m.devant));
            v.transform.localRotation = Quaternion.Euler(0f, lacet, 0f) * v.transform.localRotation;

            // Mettre à l'échelle pour remplir la place prévue (ou à la hauteur demandée).
            var b = Bornes(v);
            var remplissage = o.remplissage > 0f ? o.remplissage : 0.9f;
            var echelle = Mathf.Min(l * c.case_m * remplissage / Mathf.Max(0.01f, b.size.x), h * c.case_m * remplissage / Mathf.Max(0.01f, b.size.z));
            if (m.hauteur_m > 0f) echelle = Mathf.Min(echelle, m.hauteur_m / Mathf.Max(0.01f, b.size.y));
            v.transform.localScale = v.transform.localScale * echelle;

            // Centrer sur la place et poser sur le sol.
            b = Bornes(v);
            v.transform.localPosition = new Vector3(-b.center.x, -b.min.y, -b.center.z);
            racine.transform.position = Position(o.x + (l - 1) / 2f, o.y + (h - 1) / 2f);

            if (m.collider)
            {
                var boite = racine.AddComponent<BoxCollider>();
                boite.size = b.size;
                boite.center = new Vector3(0f, b.size.y / 2f, 0f);
            }
            for (var y = o.y; y < o.y + h; y++)
                for (var x = o.x; x < o.x + l; x++)
                    if (x >= 0 && y >= 0 && x < c.largeur && y < c.hauteur) occupe[x, y] = true;
        }

        static void PlacerLigne(Carte c, ModeleCarte m, LigneCarte ligne)
        {
            var debut = Position(ligne.x1, ligne.y1);
            var fin = Position(ligne.x2, ligne.y2);
            var dir = fin - debut;
            if (dir.sqrMagnitude < 0.0001f) dir = Vector3.right;
            dir.Normalize();
            var cases = Mathf.Abs(ligne.x2 - ligne.x1) + Mathf.Abs(ligne.y2 - ligne.y1) + 1;
            var longueurTotale = cases * c.case_m;
            var depart = debut - dir * (c.case_m / 2f);

            var racine = new GameObject("Ligne_" + ligne.modele);
            racine.transform.SetParent(Racine.transform, false);

            // Mesurer un morceau : son côté le plus long suit la ligne.
            var essai = Visuel(m, racine.transform);
            var b = Bornes(essai);
            var axeLongX = b.size.x >= b.size.z;
            var longueurMorceau = Mathf.Max(0.1f, axeLongX ? b.size.x : b.size.z);
            var epaisseur = Mathf.Max(0.3f, axeLongX ? b.size.z : b.size.x);
            var hauteur = b.size.y;
            UnityEngine.Object.Destroy(essai);

            var nombre = Mathf.Max(1, Mathf.RoundToInt(longueurTotale / longueurMorceau));
            var etirement = longueurTotale / (nombre * longueurMorceau);
            var lacet = Angle(dir) - (axeLongX ? 90f : 0f);
            for (var i = 0; i < nombre; i++)
            {
                var morceau = new GameObject("Morceau_" + i);
                morceau.transform.SetParent(racine.transform, false);
                var v = Visuel(m, morceau.transform);
                var bm = Bornes(v);
                v.transform.localPosition = new Vector3(-bm.center.x, -bm.min.y, -bm.center.z);
                // On étire le parent (axes du monde avant la rotation) : la rotation propre du modèle ne compte pas.
                morceau.transform.localScale = axeLongX ? new Vector3(etirement, 1f, 1f) : new Vector3(1f, 1f, etirement);
                morceau.transform.position = depart + dir * (longueurMorceau * etirement * (i + 0.5f));
                morceau.transform.rotation = Quaternion.Euler(0f, lacet, 0f);
            }
            if (m.collider)
            {
                var mur = new GameObject("Collision");
                mur.transform.SetParent(racine.transform, false);
                mur.transform.position = depart + dir * (longueurTotale / 2f);
                mur.transform.rotation = Quaternion.LookRotation(dir, Vector3.up);
                var boite = mur.AddComponent<BoxCollider>();
                boite.size = new Vector3(epaisseur, hauteur, longueurTotale);
                boite.center = new Vector3(0f, hauteur / 2f, 0f);
            }
            var dx = Math.Sign(ligne.x2 - ligne.x1);
            var dy = Math.Sign(ligne.y2 - ligne.y1);
            for (int x = ligne.x1, y = ligne.y1, n = 0; n < cases; n++, x += dx, y += dy)
                if (x >= 0 && y >= 0 && x < c.largeur && y < c.hauteur) occupe[x, y] = true;
        }

        /// Photo de toute la carte vue du ciel (le Nord en haut). Pour que Navigx vérifie le placement.
        public static string CaptureVueDeHaut(string chemin, int taille)
        {
            var c = Actuelle;
            if (c == null) return "Aucune carte construite : lance le mode jeu d'abord.";
            var go = new GameObject("NavigxCameraHaut");
            var cam = go.AddComponent<Camera>();
            cam.orthographic = true;
            cam.orthographicSize = Mathf.Max(c.largeur, c.hauteur) * c.case_m / 2f * 1.05f;
            cam.transform.position = new Vector3(0f, 200f, 0f);
            cam.transform.rotation = Quaternion.Euler(90f, 0f, 0f);
            cam.nearClipPlane = 1f;
            cam.farClipPlane = 400f;
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = Color.black;
            var rt = new RenderTexture(taille, taille, 24);
            cam.targetTexture = rt;
            var brouillard = RenderSettings.fog;
            RenderSettings.fog = false; // Le brouillard du style cacherait tout vu de si haut.
            cam.Render();
            RenderSettings.fog = brouillard;
            var avant = RenderTexture.active;
            RenderTexture.active = rt;
            var tex = new Texture2D(taille, taille, TextureFormat.RGB24, false);
            tex.ReadPixels(new Rect(0, 0, taille, taille), 0, 0);
            tex.Apply();
            RenderTexture.active = avant;
            cam.targetTexture = null;
            File.WriteAllBytes(chemin, tex.EncodeToPNG());
            UnityEngine.Object.DestroyImmediate(go);
            UnityEngine.Object.DestroyImmediate(rt);
            UnityEngine.Object.DestroyImmediate(tex);
            return "ok";
        }

        /// 4 vues d'un modèle côte à côte, vu depuis +Z, +X, -Z puis -X, pour trouver son devant.
        public static string PlancheModele(string ressource, string chemin)
        {
            var modele = Resources.Load<GameObject>(ressource);
            if (modele == null) return "Introuvable : Resources/" + ressource;
            var v = UnityEngine.Object.Instantiate(modele, new Vector3(0f, -500f, 0f), Quaternion.identity);
            var b = Bornes(v);
            var go = new GameObject("NavigxCameraPlanche");
            var cam = go.AddComponent<Camera>();
            cam.fieldOfView = 30f;
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.85f, 0.85f, 0.85f);
            var lumiere = new GameObject("NavigxLumierePlanche").AddComponent<Light>();
            lumiere.type = LightType.Directional;
            lumiere.transform.rotation = Quaternion.Euler(50f, 30f, 0f);
            const int cote = 256;
            var rt = new RenderTexture(cote, cote, 24);
            var tex = new Texture2D(cote * 4, cote, TextureFormat.RGB24, false);
            var distance = b.extents.magnitude / Mathf.Tan(15f * Mathf.Deg2Rad) * 1.1f;
            var directions = new[] { Vector3.forward, Vector3.right, Vector3.back, Vector3.left };
            var avant = RenderTexture.active;
            for (var i = 0; i < 4; i++)
            {
                cam.transform.position = b.center + (directions[i] + Vector3.up * 0.35f).normalized * distance;
                cam.transform.LookAt(b.center);
                cam.nearClipPlane = 0.05f;
                cam.farClipPlane = distance * 4f;
                cam.targetTexture = rt;
                var brouillard = RenderSettings.fog;
            RenderSettings.fog = false; // Le brouillard du style cacherait tout vu de si haut.
            cam.Render();
            RenderSettings.fog = brouillard;
                RenderTexture.active = rt;
                tex.ReadPixels(new Rect(0, 0, cote, cote), i * cote, 0);
            }
            tex.Apply();
            RenderTexture.active = avant;
            cam.targetTexture = null;
            File.WriteAllBytes(chemin, tex.EncodeToPNG());
            var taille = b.size;
            UnityEngine.Object.DestroyImmediate(v);
            UnityEngine.Object.DestroyImmediate(go);
            UnityEngine.Object.DestroyImmediate(lumiere.gameObject);
            UnityEngine.Object.DestroyImmediate(rt);
            UnityEngine.Object.DestroyImmediate(tex);
            return "Taille réelle (mètres) : largeur X " + taille.x.ToString("0.0") + ", hauteur Y " + taille.y.ToString("0.0") + ", profondeur Z " + taille.z.ToString("0.0");
        }
    }

    /// Fait balancer doucement les plantes et les arbres (un seul script pour tous).
    public class NavigxVent : MonoBehaviour
    {
        readonly List<Transform> plantes = new List<Transform>();
        readonly List<Quaternion> depart = new List<Quaternion>();
        readonly List<float> phase = new List<float>();

        public void Suivre(List<Transform> liste)
        {
            foreach (var t in liste)
            {
                if (t == null) continue;
                plantes.Add(t); depart.Add(t.localRotation); phase.Add(UnityEngine.Random.Range(0f, 6.28f));
            }
        }

        void Update()
        {
            var temps = Time.time;
            for (var i = 0; i < plantes.Count; i++)
            {
                var t = plantes[i];
                if (t == null) continue;
                var a = Mathf.Sin(temps * 1.3f + phase[i]) * 1.6f + Mathf.Sin(temps * 2.9f + phase[i] * 2f) * 0.5f;
                t.localRotation = Quaternion.Euler(a, 0f, a * 0.6f) * depart[i];
            }
        }
    }
}
`;
