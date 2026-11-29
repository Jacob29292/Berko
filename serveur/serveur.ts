// Petit serveur local : sert la page de Navigx et parle à Claude.
// Le cerveau (dossier cerveau/) fait le vrai travail ; ici, on ne fait que brancher.
import { createServer, type IncomingMessage, type Server, type ServerResponse } from "node:http";
import { mkdir, readFile, readdir, writeFile } from "node:fs/promises";
import { existsSync } from "node:fs";
import { randomUUID } from "node:crypto";
import path from "node:path";
import { fileURLToPath } from "node:url";
import Anthropic from "@anthropic-ai/sdk";
import {
  type ClientClaude,
  ErreurNavigx,
  MESSAGE_DEBUT,
  type Partie,
  REGLAGES_PAR_DEFAUT,
  type Reglages,
  ficheEnJson,
  ficheEnMarkdown,
  jouerTour,
  nouvellePartie,
} from "../cerveau/index.js";
import { creerConstruction } from "./construction.js";
import { lanceurReel } from "../mains/unity/outils.js";

const ICI = path.dirname(fileURLToPath(import.meta.url));
const RACINE = path.resolve(ICI, "..");
const DOSSIER_PUBLIC = path.join(RACINE, "public");

const TYPES: Record<string, string> = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
};

interface Options {
  client: ClientClaude | null;
  reglages: Reglages;
  dossierParties: string;
  /** Les « mains » Unity (absentes dans certains tests). */
  construction?: ReturnType<typeof creerConstruction>;
}

function vuePartie(p: Partie) {
  return { id: p.id, etape: p.etape, langue: p.langue, fiche: p.fiche, affichage: p.affichage, usage: p.usage, modele: p.modele };
}

function envoyerJson(res: ServerResponse, code: number, donnees: unknown) {
  res.writeHead(code, { "content-type": "application/json; charset=utf-8" });
  res.end(JSON.stringify(donnees));
}

async function lireCorps(req: IncomingMessage): Promise<Record<string, unknown>> {
  let corps = "";
  for await (const morceau of req) {
    corps += morceau;
    if (corps.length > 20_000) throw new ErreurNavigx("Message trop long.");
  }
  if (!corps) return {};
  try {
    return JSON.parse(corps);
  } catch {
    throw new ErreurNavigx("Requête mal formée.");
  }
}

const ID_VALIDE = /^[a-f0-9-]{36}$/;

export function creerServeur(options: Options): Server {
  const { client, reglages, dossierParties, construction } = options;
  const occupees = new Set<string>();

  const fichierPartie = (id: string) => path.join(dossierParties, `${id}.json`);

  async function chargerPartie(id: string): Promise<Partie | null> {
    if (!ID_VALIDE.test(id)) return null;
    try {
      return JSON.parse(await readFile(fichierPartie(id), "utf8")) as Partie;
    } catch {
      return null;
    }
  }

  async function sauverPartie(p: Partie) {
    await mkdir(dossierParties, { recursive: true });
    await writeFile(fichierPartie(p.id), JSON.stringify(p, null, 2), "utf8");
  }

  async function tour(p: Partie, texte: string) {
    if (!client) throw new ErreurNavigx("Il manque la clé API. Relance Lancer-Navigx.bat pour l'entrer.");
    if (occupees.has(p.id)) throw new ErreurNavigx("Navigx réfléchit encore à ton dernier message.");
    occupees.add(p.id);
    try {
      await jouerTour(client, p, texte, reglages);
      await sauverPartie(p);
    } finally {
      occupees.delete(p.id);
    }
  }

  async function routeApi(req: IncomingMessage, res: ServerResponse, morceaux: string[]) {
    const methode = req.method ?? "GET";

    if (morceaux[0] === "etat" && methode === "GET") {
      return envoyerJson(res, 200, { cle_ok: client !== null, modele: reglages.modele });
    }

    if (morceaux[0] !== "parties") return envoyerJson(res, 404, { erreur: "Introuvable." });

    if (morceaux.length === 1 && methode === "GET") {
      const liste = [];
      if (existsSync(dossierParties)) {
        for (const nom of await readdir(dossierParties)) {
          if (!nom.endsWith(".json")) continue;
          const p = await chargerPartie(nom.slice(0, -5));
          if (p) liste.push({ id: p.id, titre: p.fiche.concept?.titre ?? null, etape: p.etape, cree_le: p.cree_le });
        }
      }
      liste.sort((a, b) => b.cree_le.localeCompare(a.cree_le));
      return envoyerJson(res, 200, liste);
    }

    if (morceaux.length === 1 && methode === "POST") {
      const p = nouvellePartie(randomUUID(), reglages.modele);
      await tour(p, MESSAGE_DEBUT);
      return envoyerJson(res, 200, vuePartie(p));
    }

    const p = await chargerPartie(morceaux[1] ?? "");
    if (!p) return envoyerJson(res, 404, { erreur: "Partie introuvable." });

    if (morceaux.length === 2 && methode === "GET") return envoyerJson(res, 200, vuePartie(p));

    if (morceaux[2] === "message" && methode === "POST") {
      const corps = await lireCorps(req);
      const texte = typeof corps.texte === "string" ? corps.texte : "";
      if (!texte.trim()) throw new ErreurNavigx("Le message est vide.");
      if (texte.length > 4000) throw new ErreurNavigx("Message trop long (4000 caractères maximum).");
      await tour(p, texte);
      return envoyerJson(res, 200, vuePartie(p));
    }

    if (morceaux[2] === "plan.md" && methode === "GET") {
      res.writeHead(200, {
        "content-type": "text/markdown; charset=utf-8",
        "content-disposition": `attachment; filename="plan-navigx.md"`,
      });
      return res.end(ficheEnMarkdown(p));
    }
    if (morceaux[2] === "construction") {
      if (!construction) return envoyerJson(res, 404, { erreur: "La construction n'est pas disponible." });
      if (morceaux.length === 3 && methode === "GET") return envoyerJson(res, 200, await construction.etat(p.id));
      if (morceaux.length === 3 && methode === "POST") {
        const corps = await lireCorps(req);
        const etape = Number(corps.etape);
        if (!Number.isInteger(etape) || etape < 1) throw new ErreurNavigx("Numéro d'étape invalide.");
        return envoyerJson(res, 200, await construction.demarrer(p, etape));
      }
      if (morceaux[3] === "message" && methode === "POST") {
        const corps = await lireCorps(req);
        const texte = typeof corps.texte === "string" ? corps.texte : "";
        if (texte.length > 4000) throw new ErreurNavigx("Message trop long (4000 caractères maximum).");
        return envoyerJson(res, 200, await construction.message(p.id, texte, p.fiche.style));
      }
      if (morceaux[3] === "continuer" && methode === "POST") return envoyerJson(res, 200, await construction.continuer(p.id));
      if (morceaux[3] === "arreter" && methode === "POST") return envoyerJson(res, 200, await construction.arreter(p.id));
      if (morceaux[3] === "web" && methode === "GET") return envoyerJson(res, 200, await construction.web(p.id));
      if (morceaux[3] === "web" && methode === "POST") return envoyerJson(res, 200, await construction.fabriquerWeb(p.id));
      if (morceaux[3] === "jeu" && methode === "GET") {
        const f = await construction.fichierJeu(p.id, morceaux.slice(4).join("/"));
        if (!f) return envoyerJson(res, 404, { erreur: "Introuvable." });
        res.writeHead(200, { "content-type": f.type, "cache-control": "no-store", "content-length": f.contenu.length });
        return res.end(f.contenu);
      }
      if (morceaux[3] === "captures" && methode === "GET") {
        const png = await construction.capture(p.id, morceaux[4] ?? "");
        if (!png) return envoyerJson(res, 404, { erreur: "Introuvable." });
        res.writeHead(200, { "content-type": "image/png" });
        return res.end(png);
      }
      return envoyerJson(res, 404, { erreur: "Introuvable." });
    }

    if (morceaux[2] === "plan.json" && methode === "GET") {
      res.writeHead(200, {
        "content-type": "application/json; charset=utf-8",
        "content-disposition": `attachment; filename="navigx-plan.json"`,
      });
      return res.end(ficheEnJson(p));
    }
    return envoyerJson(res, 404, { erreur: "Introuvable." });
  }

  async function fichierStatique(res: ServerResponse, chemin: string) {
    const relatif = chemin === "/" ? "index.html" : chemin.slice(1);
    const complet = path.resolve(DOSSIER_PUBLIC, relatif);
    if (!complet.startsWith(DOSSIER_PUBLIC + path.sep)) return envoyerJson(res, 404, { erreur: "Introuvable." });
    try {
      const contenu = await readFile(complet);
      res.writeHead(200, { "content-type": TYPES[path.extname(complet)] ?? "application/octet-stream" });
      res.end(contenu);
    } catch {
      envoyerJson(res, 404, { erreur: "Introuvable." });
    }
  }

  return createServer(async (req, res) => {
    const url = new URL(req.url ?? "/", "http://localhost");
    try {
      if (url.pathname.startsWith("/api/")) {
        await routeApi(req, res, url.pathname.slice(5).split("/").filter(Boolean));
      } else {
        await fichierStatique(res, url.pathname);
      }
    } catch (e) {
      if (e instanceof ErreurNavigx) return envoyerJson(res, 400, { erreur: e.message });
      if (e instanceof Anthropic.AuthenticationError) {
        return envoyerJson(res, 500, { erreur: "La clé API est refusée. Vérifie-la dans le fichier .env." });
      }
      if (e instanceof Anthropic.RateLimitError) {
        return envoyerJson(res, 503, { erreur: "Trop de demandes en même temps. Attends une minute et réessaie." });
      }
      if (e instanceof Anthropic.APIConnectionError) {
        return envoyerJson(res, 503, { erreur: "Impossible de joindre Claude. Vérifie ta connexion Internet." });
      }
      if (e instanceof Anthropic.APIError) {
        console.error("Erreur de l'API :", e.status, e.message);
        return envoyerJson(res, 502, { erreur: "Claude a eu un problème. Réessaie dans un instant." });
      }
      console.error(e);
      envoyerJson(res, 500, { erreur: "Erreur inattendue. Regarde la fenêtre noire de Navigx pour les détails." });
    }
  });
}

// Lancement direct : `npm start`
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    process.loadEnvFile(path.join(RACINE, ".env"));
  } catch {
    // Pas de fichier .env : on se fie aux variables déjà définies.
  }
  const cle = process.env.ANTHROPIC_API_KEY?.trim();
  const reglages: Reglages = {
    modele: process.env.NAVIGX_MODELE?.trim() || REGLAGES_PAR_DEFAUT.modele,
    effort: (process.env.NAVIGX_EFFORT?.trim() as Reglages["effort"]) || REGLAGES_PAR_DEFAUT.effort,
  };
  const port = Number(process.env.NAVIGX_PORT) || 5317;
  const client = cle ? new Anthropic({ apiKey: cle }) : null;
  const dossierParties = path.join(RACINE, "parties");
  const accueil = process.env.USERPROFILE || process.env.HOME || RACINE;
  // L'outil Unity s'installe ici sous Windows ; sinon on compte sur le PATH.
  const unityInstalle = () => {
    const local = process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, "Unity", "bin", "unity.exe") : "";
    return local && existsSync(local) ? local : "unity";
  };
  const construction = creerConstruction({
    client,
    reglages,
    dossierParties,
    dossierJeux: process.env.NAVIGX_DOSSIER_JEUX?.trim() || path.join(accueil, "navigx-jeux"),
    executableUnity: process.env.NAVIGX_UNITY?.trim() || unityInstalle(),
    versionEditeur: process.env.NAVIGX_UNITY_VERSION?.trim() || "6000.5.10f1",
    lanceur: lanceurReel,
    bibliotheque: process.env.NAVIGX_BIBLIOTHEQUE?.trim() || path.join(accueil, "navigx-bibliotheque"),
  });
  const serveur = creerServeur({ client, reglages, dossierParties, construction });
  serveur.listen(port, "127.0.0.1", () => {
    console.log(`Navigx est prêt : http://localhost:${port}`);
    console.log(`Modèle : ${reglages.modele} (effort ${reglages.effort})`);
    if (!cle) console.log("ATTENTION : pas de clé API. Ajoute ANTHROPIC_API_KEY dans le fichier .env.");
    console.log("Pour arrêter Navigx, ferme cette fenêtre.");
  });
}
