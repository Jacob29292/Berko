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
  IMAGES_PAR_SERIE,
  NOM_IMAGE_CIBLE,
  SERIES_MAX,
  dossierImagesCibles,
  directionImageCible,
  fichierMaquette,
  promptImageCible,
  promptRetoucheImageCible,
  sauverImageCible,
} from "../cerveau/index.js";
import type { ServiceImage } from "../cerveau/atelier/types.js";
import { openaiImage } from "../cerveau/atelier/openai.js";
import { aLaCle, masquer } from "../cerveau/atelier/cles.js";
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
  ".jpg": "image/jpeg",
};

interface Options {
  client: ClientClaude | null;
  reglages: Reglages;
  dossierParties: string;
  /** Les « mains » Unity (absentes dans certains tests). */
  construction?: ReturnType<typeof creerConstruction>;
  /** Le générateur d'images pour l'image cible (null = pas de clé OpenAI). */
  images?: ServiceImage | null;
}

function vuePartie(p: Partie) {
  return {
    id: p.id, etape: p.etape, langue: p.langue, fiche: p.fiche, affichage: p.affichage, usage: p.usage, modele: p.modele,
    images_cibles: (p.images_cibles ?? []).map((im) => im.fichier),
    images_cibles_directions: (p.images_cibles ?? []).map((im) => im.direction ?? ""),
    image_cible: p.image_cible ?? null,
  };
}

function envoyerJson(res: ServerResponse, code: number, donnees: unknown) {
  res.writeHead(code, { "content-type": "application/json; charset=utf-8" });
  res.end(JSON.stringify(donnees));
}

async function lireCorps(req: IncomingMessage, max = 20_000): Promise<Record<string, unknown>> {
  let corps = "";
  for await (const morceau of req) {
    corps += morceau;
    if (corps.length > max) throw new ErreurNavigx(max > 20_000 ? "Image trop grosse (3 Mo maximum)." : "Message trop long.");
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
  const images = options.images ?? null;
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
        const corps = await lireCorps(req, 4_200_000);
        const texte = typeof corps.texte === "string" ? corps.texte : "";
        if (texte.length > 4000) throw new ErreurNavigx("Message trop long (4000 caractères maximum).");
        let image: { media_type: "image/png" | "image/jpeg"; data: string } | null = null;
        if (typeof corps.image === "string" && corps.image) {
          const m = /^data:(image\/png|image\/jpeg);base64,([A-Za-z0-9+/=]+)$/.exec(corps.image);
          if (!m) throw new ErreurNavigx("L'image doit être un PNG ou un JPEG.");
          if (m[2].length > 4_000_000) throw new ErreurNavigx("Image trop grosse (3 Mo maximum).");
          image = { media_type: m[1] as "image/png" | "image/jpeg", data: m[2] };
        }
        return envoyerJson(res, 200, await construction.message(p.id, texte, p.fiche.style, image));
      }
      if (morceaux[3] === "continuer" && methode === "POST") return envoyerJson(res, 200, await construction.continuer(p.id));
      if (morceaux[3] === "sauvegardes" && methode === "GET") return envoyerJson(res, 200, await construction.sauvegardes(p.id));
      if (morceaux[3] === "revenir" && methode === "POST") {
        const corps = await lireCorps(req);
        return envoyerJson(res, 200, await construction.revenir(p.id, String(corps.sauvegarde ?? "")));
      }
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

    if (morceaux[2] === "images-cibles" && morceaux.length === 3 && methode === "POST") {
      if (!images) throw new ErreurNavigx("Il manque la clé OpenAI (OPENAI_API_KEY) dans le fichier .env pour dessiner les images.");
      if (!p.fiche.concept) throw new ErreurNavigx("Raconte d'abord ton idée de jeu à Navigx.");
      if (occupees.has(p.id)) throw new ErreurNavigx("Navigx est déjà en train de travailler sur ce jeu. Attends un peu.");
      const deja = p.images_cibles ?? [];
      const serie = Math.floor(deja.length / IMAGES_PAR_SERIE);
      if (serie >= SERIES_MAX) throw new ErreurNavigx(`Tu as déjà ${SERIES_MAX} séries d'images. Choisis parmi celles-là.`);
      occupees.add(p.id);
      try {
        const dossier = dossierImagesCibles(dossierParties, p.id);
        const resultats = await Promise.allSettled(
          Array.from({ length: IMAGES_PAR_SERIE }, async (_, i) => {
            // On repeint une vraie scène 3D grise (caméra de jeu à la 3e personne) : ça donne une vraie capture de gameplay, pas une illustration.
            const r = images.retoucher
              ? await images.retoucher(await readFile(fichierMaquette(i)), "image/jpeg", promptRetoucheImageCible(p.fiche, i), "1536x1024", "jpeg")
              : await images.image(promptImageCible(p.fiche, i), "1536x1024", "jpeg");
            const fichier = await sauverImageCible(dossier, `${serie + 1}-${i + 1}`, r.url);
            return { fichier, cout_usd: r.cout_usd, direction: directionImageCible(p.fiche, i).nom };
          }),
        );
        const reussies = resultats.flatMap((r) => (r.status === "fulfilled" ? [r.value] : []));
        if (!reussies.length) {
          const e = resultats.find((r) => r.status === "rejected") as PromiseRejectedResult | undefined;
          console.error("Image cible :", masquer(String(e?.reason)));
          throw new ErreurNavigx("Le dessin des images a échoué. Réessaie dans un instant.");
        }
        p.images_cibles = [...deja, ...reussies];
        // On complète la série pour que la suivante commence au bon numéro.
        while (p.images_cibles.length % IMAGES_PAR_SERIE) p.images_cibles.push({ fichier: "", cout_usd: 0 });
        p.usage.cout_usd += reussies.reduce((s, r) => s + r.cout_usd, 0);
        await sauverPartie(p);
      } finally {
        occupees.delete(p.id);
      }
      return envoyerJson(res, 200, vuePartie(p));
    }

    if (morceaux[2] === "images-cibles" && morceaux.length === 4 && methode === "GET") {
      const nom = morceaux[3];
      if (!NOM_IMAGE_CIBLE.test(nom) || !(p.images_cibles ?? []).some((im) => im.fichier === nom)) {
        return envoyerJson(res, 404, { erreur: "Introuvable." });
      }
      const contenu = await readFile(path.join(dossierImagesCibles(dossierParties, p.id), nom));
      res.writeHead(200, { "content-type": TYPES[path.extname(nom)], "cache-control": "max-age=86400" });
      return res.end(contenu);
    }

    if (morceaux[2] === "image-cible" && methode === "POST") {
      const corps = await lireCorps(req);
      const n = corps.numero === null ? null : Number(corps.numero);
      if (n !== null && (!Number.isInteger(n) || !p.images_cibles?.[n]?.fichier)) throw new ErreurNavigx("Cette image n'existe pas.");
      p.image_cible = n;
      await sauverPartie(p);
      return envoyerJson(res, 200, vuePartie(p));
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

/** Godot (moteur principal de Navigx) : NAVIGX_GODOT, sinon l'endroit où Navigx l'installe. */
function godotInstalle(accueil: string): string | undefined {
  const choix = process.env.NAVIGX_GODOT?.trim() || path.join(accueil, "godot", "Godot_v4.7.2-stable_win64_console.exe");
  return existsSync(choix) ? choix : undefined;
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
    // NAVIGX_RELECTEUR=aucun enlève le 2e vérificateur.
    relecteur: process.env.NAVIGX_RELECTEUR?.trim() === "aucun" ? null : process.env.NAVIGX_RELECTEUR?.trim() || REGLAGES_PAR_DEFAUT.relecteur,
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
    executableGodot: godotInstalle(accueil),
    moteur: process.env.NAVIGX_MOTEUR?.trim() === "unity" ? "unity" : undefined,
  });
  const serveur = creerServeur({ client, reglages, dossierParties, construction, images: aLaCle("openai") ? openaiImage() : null });
  serveur.listen(port, "127.0.0.1", () => {
    console.log(`Navigx est prêt : http://localhost:${port}`);
    console.log(`Modèle : ${reglages.modele} (effort ${reglages.effort})`);
    if (!cle) console.log("ATTENTION : pas de clé API. Ajoute ANTHROPIC_API_KEY dans le fichier .env.");
    console.log("Pour arrêter Navigx, ferme cette fenêtre.");
  });
}
