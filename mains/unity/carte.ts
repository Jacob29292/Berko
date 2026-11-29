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
export function verifierCarte(brut: unknown, ressourceExiste: (r: string) => boolean): ResultatCarte {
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
      erreurs.push(`modèle « ${m.id} » : « ${m.ressource} » est introuvable dans un dossier Resources du projet (importe-le d'abord, sans l'extension dans le chemin).`);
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

  const lignes = [
    `Aperçu (${W}×${H} cases de ${c.case_m} m ; x vers la droite = Est, y vers le bas = Sud ; le haut est le Nord) :`,
    ...dessin.map((r) => r.join("")),
    ...legende,
    `Sol : ${c.types_sol.map((t) => `${t.symbole} = ${t.nom}${t.bloque ? " (bloqué)" : ""}`).join(", ")} · Clôtures : = et ‖`,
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
    [Serializable] public class Carte
    {
        public float case_m = 4f; public int largeur; public int hauteur;
        public string[] sol; public TypeSol[] types_sol; public ModeleCarte[] modeles; public ObjetCarte[] objets; public LigneCarte[] lignes;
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
            ConstruireSol(c);
            var modeles = new Dictionary<string, ModeleCarte>();
            if (c.modeles != null) foreach (var m in c.modeles) modeles[m.id] = m;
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
            Physics.SyncTransforms();
            return Racine;
        }

        /// Le centre d'une case (x vers l'Est, y vers le Sud), au niveau du sol.
        public static Vector3 Position(float x, float y)
        {
            var c = Actuelle;
            return new Vector3((x + 0.5f - c.largeur / 2f) * c.case_m, 0f, (c.hauteur / 2f - y - 0.5f) * c.case_m);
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

        static void ConstruireSol(Carte c)
        {
            var types = new Dictionary<char, TypeSol>();
            if (c.types_sol != null) foreach (var t in c.types_sol) if (!string.IsNullOrEmpty(t.symbole)) types[t.symbole[0]] = t;
            var sol = new GameObject("Sol");
            sol.transform.SetParent(Racine.transform, false);
            for (var y = 0; y < c.hauteur && y < c.sol.Length; y++)
            {
                var ligne = c.sol[y];
                var x = 0;
                while (x < c.largeur && x < ligne.Length)
                {
                    var s = ligne[x];
                    var debut = x;
                    while (x < c.largeur && x < ligne.Length && ligne[x] == s) x++;
                    TypeSol t;
                    if (!types.TryGetValue(s, out t)) continue;
                    var bande = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    bande.name = "Sol_" + t.nom;
                    bande.transform.SetParent(sol.transform, false);
                    var longueur = x - debut;
                    var centre = Position(debut + (longueur - 1) / 2f, y);
                    bande.transform.position = new Vector3(centre.x, -0.1f, centre.z);
                    bande.transform.localScale = new Vector3(longueur * c.case_m, 0.2f, c.case_m);
                    bande.GetComponent<Renderer>().sharedMaterial = Materiau(t.couleur);
                    if (t.bloque) for (var i = debut; i < x; i++) occupe[i, y] = true;
                }
            }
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
}
`;
