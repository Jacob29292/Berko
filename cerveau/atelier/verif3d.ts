// Vérifications automatiques d'un modèle 3D (.glb) dès qu'il arrive de l'IA, avant de le montrer au client.
// La recherche (vidéos) : des modèles 2 fois trop lourds, 4 sur 18 à l'envers, des échelles en centimètres, des textures noires.
// On lit seulement l'en-tête du .glb (JSON) : rapide, sans moteur de jeu.
import { readFile } from "node:fs/promises";

export interface Verif3D {
  triangles: number;
  /** Taille du modèle en mètres (largeur x, hauteur y, profondeur z). */
  taille_m: [number, number, number];
  /** Le point le plus bas (les pieds d'un personnage devraient être près de 0). */
  bas_m: number;
  textures: number;
  /** Problèmes trouvés, en mots simples (vide = tout est correct). */
  problemes: string[];
  /** Le squelette (si on en attendait un) : nombre d'os et os humains essentiels introuvables. */
  os?: { nombre: number; manquants: string[] };
  /** Les noms des animations du fichier. */
  animations?: string[];
}

/** Les os qu'il faut pour relier un personnage au squelette humanoïde commun (même liste que navigx_os_communs.gd). */
const OS_ESSENTIELS: Record<string, string[]> = {
  "hanches": ["hips", "pelvis", "hip"],
  "tête": ["head"],
  "bras gauche": ["leftarm", "upperarm_l", "leftupperarm", "l_upperarm", "upper_arm.l", "arm_l"],
  "main gauche": ["lefthand", "hand_l", "l_hand", "hand.l"],
  "bras droit": ["rightarm", "upperarm_r", "rightupperarm", "r_upperarm", "upper_arm.r", "arm_r"],
  "main droite": ["righthand", "hand_r", "r_hand", "hand.r"],
  "cuisse gauche": ["leftupleg", "thigh_l", "leftupperleg", "l_thigh", "thigh.l", "upperleg_l"],
  "pied gauche": ["leftfoot", "foot_l", "l_foot", "foot.l"],
  "cuisse droite": ["rightupleg", "thigh_r", "rightupperleg", "r_thigh", "thigh.r", "upperleg_r"],
  "pied droit": ["rightfoot", "foot_r", "r_foot", "foot.r"],
};

function nomSimple(nom: string): string {
  let n = nom.toLowerCase();
  for (const p of ["mixamorig:", "mixamorig_", "mixamorig", "armature_", "bip01_", "bip01 ", "def-", "def_"]) if (n.startsWith(p)) n = n.slice(p.length);
  return n.replace(/ /g, "").replace(/-/g, "_");
}

type M4 = number[];
const IDENTITE: M4 = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];

function multiplier(a: M4, b: M4): M4 {
  const r = new Array(16).fill(0);
  for (let c = 0; c < 4; c++) for (let l = 0; l < 4; l++) for (let k = 0; k < 4; k++) r[c * 4 + l] += a[k * 4 + l] * b[c * 4 + k];
  return r;
}

function matriceNoeud(n: any): M4 {
  if (Array.isArray(n.matrix) && n.matrix.length === 16) return n.matrix;
  const [x, y, z, w] = n.rotation ?? [0, 0, 0, 1];
  const [sx, sy, sz] = n.scale ?? [1, 1, 1];
  const [tx, ty, tz] = n.translation ?? [0, 0, 0];
  return [
    (1 - 2 * (y * y + z * z)) * sx, 2 * (x * y + z * w) * sx, 2 * (x * z - y * w) * sx, 0,
    2 * (x * y - z * w) * sy, (1 - 2 * (x * x + z * z)) * sy, 2 * (y * z + x * w) * sy, 0,
    2 * (x * z + y * w) * sz, 2 * (y * z - x * w) * sz, (1 - 2 * (x * x + y * y)) * sz, 0,
    tx, ty, tz, 1,
  ];
}

function appliquer(m: M4, p: number[]): number[] {
  return [0, 1, 2].map((i) => m[i] * p[0] + m[4 + i] * p[1] + m[8 + i] * p[2] + m[12 + i]);
}

/** Lit le JSON d'un fichier .glb. */
export function jsonDuGlb(octets: Buffer): any {
  if (octets.length < 20 || octets.readUInt32LE(0) !== 0x46546c67) throw new Error("Ce fichier n'est pas un .glb.");
  const longueur = octets.readUInt32LE(12);
  if (octets.readUInt32LE(16) !== 0x4e4f534a) throw new Error("Le .glb n'a pas de partie JSON.");
  return JSON.parse(octets.subarray(20, 20 + longueur).toString("utf8"));
}

export interface AttentesVerif {
  categorie: "personnage" | "objet";
  /** Budget de triangles (par défaut 10 000 pour un perso, 3 000 pour un objet). */
  budget?: number;
  /** Hauteur voulue en mètres (perso : 1,7). */
  hauteur_m?: number;
  /** On attend un squelette (après le rig) et des animations (après l'animation). */
  squelette?: boolean;
  animations?: boolean;
}

function verifierOs(g: any, a: AttentesVerif, problemes: string[]): Pick<Verif3D, "os" | "animations"> {
  const r: Pick<Verif3D, "os" | "animations"> = {};
  const noeuds = g.nodes ?? [];
  const skins = g.skins ?? [];
  if (a.squelette || a.animations) {
    if (!skins.length) {
      problemes.push("Pas de squelette : le personnage ne pourra pas bouger.");
    } else {
      const joints: number[] = [...new Set<number>(skins.flatMap((s: any) => s.joints ?? []))];
      const noms = new Set(joints.map((j) => nomSimple(String(noeuds[j]?.name ?? ""))));
      const manquants = Object.entries(OS_ESSENTIELS).filter(([, syn]) => !syn.some((x) => noms.has(x))).map(([k]) => k);
      r.os = { nombre: joints.length, manquants };
      if (manquants.length) problemes.push(`Os introuvables (${manquants.join(", ")}) : les animations partagées ne marcheront pas sur ce personnage.`);
      const lies = noeuds.some((n: any) => n.skin !== undefined && n.mesh !== undefined &&
        (g.meshes?.[n.mesh]?.primitives ?? []).some((p: any) => p.attributes?.JOINTS_0 !== undefined && p.attributes?.WEIGHTS_0 !== undefined));
      if (!lies) problemes.push("La peau n'est pas liée aux os : le corps ne suivra pas les animations.");
    }
  }
  if (a.animations) {
    const anims = g.animations ?? [];
    r.animations = anims.map((x: any, i: number) => String(x.name ?? `animation ${i + 1}`));
    if (!anims.length) problemes.push("Aucune animation dans le fichier.");
    const joints = new Set<number>(skins.flatMap((s: any) => s.joints ?? []));
    for (const [i, an] of anims.entries()) {
      const nom = r.animations![i];
      const canaux = an.channels ?? [];
      if (!canaux.length) {
        problemes.push(`L'animation « ${nom} » est vide.`);
        continue;
      }
      const duree = Math.max(0, ...canaux.map((c: any) => Number(g.accessors?.[an.samplers?.[c.sampler]?.input]?.max?.[0] ?? 0)));
      if (duree < 0.1) problemes.push(`L'animation « ${nom} » dure moins de 0,1 s.`);
      if (joints.size && !canaux.some((c: any) => joints.has(c.target?.node))) problemes.push(`L'animation « ${nom} » ne bouge aucun os du squelette.`);
    }
  }
  return r;
}

export function verifierGltf(g: any, a: AttentesVerif): Verif3D {
  const acc = g.accessors ?? [];
  let triangles = 0;
  for (const m of g.meshes ?? []) {
    for (const p of m.primitives ?? []) {
      const mode = p.mode ?? 4;
      const n = p.indices != null ? acc[p.indices]?.count ?? 0 : acc[p.attributes?.POSITION]?.count ?? 0;
      if (mode === 4) triangles += Math.floor(n / 3);
      else if (mode === 5 || mode === 6) triangles += Math.max(0, n - 2);
    }
  }
  // Boîte englobante dans le monde : on suit les transformations des nœuds (souvent une échelle 0,01 quand le modèle est en cm).
  const min = [Infinity, Infinity, Infinity];
  const max = [-Infinity, -Infinity, -Infinity];
  const noeuds = g.nodes ?? [];
  const visiter = (i: number, parent: M4) => {
    const n = noeuds[i];
    if (!n) return;
    const m = multiplier(parent, matriceNoeud(n));
    if (n.mesh != null) {
      // Un mesh avec squelette ignore la transformation de son nœud (règle glTF) : ses sommets sont déjà placés.
      const base = n.skin != null ? IDENTITE : m;
      for (const p of g.meshes?.[n.mesh]?.primitives ?? []) {
        const pos = acc[p.attributes?.POSITION];
        if (!pos?.min || !pos?.max) continue;
        for (let c = 0; c < 8; c++) {
          const coin = [c & 1 ? pos.max[0] : pos.min[0], c & 2 ? pos.max[1] : pos.min[1], c & 4 ? pos.max[2] : pos.min[2]];
          const w = appliquer(base, coin);
          for (let k = 0; k < 3; k++) {
            min[k] = Math.min(min[k], w[k]);
            max[k] = Math.max(max[k], w[k]);
          }
        }
      }
    }
    for (const e of n.children ?? []) visiter(e, m);
  };
  const scene = g.scenes?.[g.scene ?? 0];
  for (const r of scene?.nodes ?? noeuds.map((_: unknown, i: number) => i)) visiter(r, IDENTITE);
  const taille = [0, 1, 2].map((k) => (Number.isFinite(max[k] - min[k]) ? max[k] - min[k] : 0)) as [number, number, number];
  const bas = Number.isFinite(min[1]) ? min[1] : 0;

  const problemes: string[] = [];
  const budget = a.budget ?? (a.categorie === "personnage" ? 10_000 : 3_000);
  if (triangles === 0) problemes.push("Le modèle est vide (aucun triangle).");
  else if (triangles > budget * 1.2) problemes.push(`Trop lourd : ${triangles} triangles pour un budget de ${budget}. Il faut le réduire.`);
  const plusGrand = Math.max(...taille);
  if (plusGrand > 0 && (plusGrand > 50 || plusGrand < 0.05)) {
    problemes.push(`Mauvaise échelle : ${plusGrand.toFixed(2)} m de grand (probablement en centimètres ou en kilomètres).`);
  }
  if (a.categorie === "personnage" && plusGrand > 0) {
    if (taille[1] < Math.max(taille[0], taille[2])) problemes.push("Le personnage semble couché ou de travers (il est plus large que haut).");
    if (Math.abs(bas) > taille[1] * 0.15) problemes.push(`Les pieds ne sont pas au sol (le bas est à ${bas.toFixed(2)} m).`);
    if (a.hauteur_m && Math.abs(taille[1] - a.hauteur_m) > a.hauteur_m * 0.5) {
      problemes.push(`Hauteur de ${taille[1].toFixed(2)} m au lieu d'environ ${a.hauteur_m} m.`);
    }
  }
  const textures = (g.textures ?? []).length;
  const mats = g.materials ?? [];
  if (!mats.length) problemes.push("Aucun matériau : le modèle sera tout gris.");
  for (const m of mats) {
    const pbr = m.pbrMetallicRoughness ?? {};
    const f = pbr.baseColorFactor ?? [1, 1, 1, 1];
    if (!pbr.baseColorTexture && f[0] + f[1] + f[2] < 0.05) problemes.push(`Le matériau « ${m.name ?? "sans nom"} » est tout noir.`);
    if (pbr.baseColorTexture && f[0] + f[1] + f[2] < 0.05) problemes.push(`La couleur du matériau « ${m.name ?? "sans nom"} » est réglée à noir : sa texture sera noire.`);
  }
  const os = verifierOs(g, a, problemes);
  return { triangles, taille_m: taille, bas_m: bas, textures, problemes: [...new Set(problemes)], ...os };
}

export async function verifierGlb(fichier: string, a: AttentesVerif): Promise<Verif3D> {
  return verifierGltf(jsonDuGlb(await readFile(fichier)), a);
}

/** Une phrase pour le client. */
export function resumeVerif(v: Verif3D): string {
  const base = `${v.triangles} triangles, ${v.taille_m[1].toFixed(2)} m de haut` +
    (v.os ? `, ${v.os.nombre} os` : "") + (v.animations?.length ? `, animations : ${v.animations.join(", ")}` : "");
  return v.problemes.length ? `${base}. À corriger : ${v.problemes.join(" ")}` : `${base}. Vérifications OK.`;
}
