// Branche les « mains » Unity au serveur : lance un chantier en arrière-plan,
// le sauvegarde après chaque action, et laisse la page le suivre en direct.
import { readFile, readdir, writeFile, mkdir } from "node:fs/promises";
import path from "node:path";
import { type ClientClaude, ErreurNavigx, type ImageEnBase64, type Partie, type Reglages, lireImageChoisie } from "../cerveau/index.js";
import {
  type Chantier,
  ajouterMessageAdo,
  augmenterPlafond,
  avancer,
  nouveauChantier,
} from "../mains/unity/chantier.js";
import { type Lanceur, ErreurOutil } from "../mains/unity/outils.js";
import { preparerProjet } from "../mains/unity/projet.js";
import { listeSauvegardes, revenir, sauvegarder } from "../mains/unity/sauvegarde.js";
import { demanderVersionWeb, etatVersionWeb, fichierJeu } from "../mains/unity/web.js";
import { deposerStyle, renduDuProjet, verifierStyle } from "../mains/unity/style.js";
import { deposerInterface } from "../mains/unity/interface.js";
import type { Style } from "../cerveau/fiche.js";
import { deposerKitGodot, preparerProjetGodot } from "../mains/godot/projet.js";
import { moteurGodot } from "../mains/godot/moteur.js";
import { etatWebGodot, fabriquerWebGodot, fichierJeuGodot } from "../mains/godot/web.js";

export interface OptionsConstruction {
  client: ClientClaude | null;
  reglages: Reglages;
  dossierParties: string;
  dossierJeux: string;
  executableUnity: string;
  versionEditeur: string;
  lanceur: Lanceur;
  bibliotheque?: string;
  /** Godot (le moteur principal de Navigx). Absent = on construit avec Unity. */
  executableGodot?: string;
  /** Le moteur des nouvelles constructions (par défaut : Godot s'il est installé, sinon Unity). */
  moteur?: "unity" | "godot";
}

export function vueChantier(ch: Chantier | null) {
  if (!ch) return null;
  return {
    etape: ch.etape,
    statut: ch.statut,
    racine: ch.racine === "{{RACINE}}" ? null : ch.racine,
    cout_usd: ch.usage.cout_usd,
    plafond_usd: ch.plafond_usd,
    debut_demande_usd: ch.debut_demande_usd ?? 0,
    journal: ch.journal.slice(-200),
    resultat: ch.resultat,
    moteur: ch.moteur ?? "unity",
  };
}

export function creerConstruction(o: OptionsConstruction) {
  const actifs = new Map<string, { arret: boolean }>();
  const fichier = (id: string) => path.join(o.dossierParties, `${id}.chantier.json`);
  const moteurNeuf: "unity" | "godot" = o.moteur ?? (o.executableGodot ? "godot" : "unity");
  const estGodot = (ch: Chantier) => ch.moteur === "godot";
  function exeGodot(): string {
    if (!o.executableGodot) throw new ErreurNavigx("Godot est introuvable. Mets son chemin dans NAVIGX_GODOT (fichier .env).");
    return o.executableGodot;
  }

  async function charger(id: string): Promise<Chantier | null> {
    try {
      const ch = JSON.parse(await readFile(fichier(id), "utf8")) as Chantier;
      // Un chantier « en cours » sans travail actif vient d'un arrêt de Navigx : on le marque arrêté.
      if (ch.statut === "en_cours" && !actifs.has(id)) ch.statut = "arrete";
      return ch;
    } catch {
      return null;
    }
  }

  async function sauver(ch: Chantier) {
    await mkdir(o.dossierParties, { recursive: true });
    await writeFile(fichier(ch.partie_id), JSON.stringify(ch), "utf8");
  }

  async function lancerVersionWeb(ch: Chantier) {
    if (estGodot(ch)) {
      const w = await fabriquerWebGodot(o.lanceur, exeGodot(), ch.racine);
      ch.journal.push({ quand: new Date().toISOString(), type: w.jouable && w.etat === "pret" ? "info" : "erreur", texte: w.etat === "pret" ? "Version web prête : clique sur ▶ Jouer." : w.message });
      await sauver(ch);
      return;
    }
    const nouveauScript = await demanderVersionWeb(ch.racine);
    // Un nouveau script doit être compilé par Unity avant de pouvoir agir.
    if (nouveauScript) {
      await o.lanceur.lancer(o.executableUnity, ["recompile", "--project-path", ch.racine, "--json"], { cwd: ch.racine, delaiMs: 180_000 });
    }
    ch.journal.push({ quand: new Date().toISOString(), type: "info", texte: "Unity fabrique la version web pour que tu joues ici. Ça prend quelques minutes." });
    await sauver(ch);
  }

  async function webOccupe(ch: Chantier) {
    if (ch.racine === "{{RACINE}}" || estGodot(ch)) return false;
    const w = await etatVersionWeb(ch.racine);
    return w.etat === "demandee" || w.etat === "en_cours";
  }

  /** Dépose le kit d'interface et le style de la fiche (sans écraser un style changé pendant la construction). */
  async function deposerKit(ch: Chantier) {
    if (ch.racine === "{{RACINE}}") return;
    if (estGodot(ch)) {
      // Le kit Godot à jour, et le style de la fiche s'il a changé.
      const texte = ch.style ? JSON.stringify(ch.style) : null;
      let style: Style | null = null;
      if (ch.style && texte !== ch.style_depose) {
        try {
          style = verifierStyle(ch.style);
        } catch {
          style = null;
        }
      }
      await deposerKitGodot(ch.racine, style);
      if (style) {
        ch.style_depose = texte;
        ch.journal.push({ quand: new Date().toISOString(), type: "info", texte: `Style visuel appliqué : ${style.direction}.` });
      }
      await sauver(ch);
      return;
    }
    let nouveauCode = false;
    let style: Style | null = null;
    const texte = ch.style ? JSON.stringify(ch.style) : null;
    if (ch.style && texte !== ch.style_depose) {
      try {
        style = verifierStyle(ch.style);
      } catch {
        style = null; // Style incomplet dans la fiche : Claude pourra en écrire un avec ecrire_style.
      }
      if (style) nouveauCode = (await deposerStyle(ch.racine, style)) || nouveauCode;
    }
    // Les polices suivent le rendu du style en place dans le projet (celui de la fiche ou celui écrit par Claude).
    const rendu = style?.rendu ?? (await renduDuProjet(ch.racine));
    nouveauCode = (await deposerInterface(ch.racine, rendu)) || nouveauCode;
    if (nouveauCode) {
      await o.lanceur.lancer(o.executableUnity, ["recompile", "--project-path", ch.racine, "--json"], { cwd: ch.racine, delaiMs: 180_000 });
    }
    if (style) {
      ch.style_depose = texte;
      ch.journal.push({ quand: new Date().toISOString(), type: "info", texte: `Style visuel appliqué : ${style.direction}.` });
    }
    await sauver(ch);
  }

  /** avant : le nom de la sauvegarde faite juste avant que Navigx touche au jeu (null = pas de sauvegarde). */
  function lancerTravail(ch: Chantier, preparer: Partie | null, avant: string | null) {
    if (!o.client) throw new ErreurNavigx("Il manque la clé API. Relance Lancer-Navigx.bat pour l'entrer.");
    const client = o.client;
    const controle = { arret: false };
    actifs.set(ch.partie_id, controle);
    const noter = async (texte: string) => {
      ch.journal.push({ quand: new Date().toISOString(), type: "info", texte });
      await sauver(ch);
    };
    (async () => {
      try {
        if (preparer && estGodot(ch)) {
          let style: Style | null = null;
          try {
            style = preparer.fiche.style ? verifierStyle(preparer.fiche.style) : null;
          } catch {
            style = null;
          }
          ch.racine = await preparerProjetGodot(
            { lanceur: o.lanceur, executableGodot: exeGodot(), dossierJeux: o.dossierJeux, noter, suffixe: "-Godot", bibliotheque: o.bibliotheque },
            preparer.fiche.concept?.titre,
            style,
          );
          if (style) ch.style_depose = JSON.stringify(preparer.fiche.style);
        } else if (preparer) {
          ch.racine = await preparerProjet(
            { lanceur: o.lanceur, executableUnity: o.executableUnity, dossierJeux: o.dossierJeux, versionEditeur: o.versionEditeur, noter },
            preparer.fiche.concept?.titre,
          );
        }
        if (preparer) {
          // Claude reçoit le vrai chemin du projet dans son premier message.
          const premier = ch.historique[0];
          if (premier && typeof premier.content === "string") {
            premier.content = premier.content.replace("{{RACINE}}", ch.racine);
          } else if (premier && Array.isArray(premier.content)) {
            // Avec une image cible, le premier message est [image, texte].
            for (const b of premier.content) if (b.type === "text") b.text = b.text.replace("{{RACINE}}", ch.racine);
          }
        }
        await deposerKit(ch);
        if (avant) {
          await sauvegarder(o.lanceur, ch.racine, avant).catch((e) =>
            noter(`Sauvegarde pas faite : ${e instanceof Error ? e.message : String(e)}`),
          );
        }
        await avancer(
          client,
          ch,
          { racine: ch.racine, executableUnity: o.executableUnity, lanceur: o.lanceur, bibliotheque: o.bibliotheque },
          o.reglages,
          () => sauver(ch),
          () => controle.arret,
          async (png) => {
            const dossier = path.join(o.dossierParties, "captures", ch.partie_id);
            await mkdir(dossier, { recursive: true });
            const n = (await readdir(dossier)).length + 1;
            await writeFile(path.join(dossier, `${n}.png`), png);
            return `/api/parties/${ch.partie_id}/construction/captures/${n}.png`;
          },
          estGodot(ch)
            ? moteurGodot({ racine: ch.racine, executableGodot: exeGodot(), lanceur: o.lanceur, bibliotheque: o.bibliotheque })
            : undefined,
        );
        // Étape finie : on fabrique tout de suite la version web pour que le créateur joue dans la page.
        if (ch.statut === "attente_ado" && ch.resultat) {
          await sauvegarder(o.lanceur, ch.racine, `Étape ${ch.etape} : ${ch.resultat.resume}`).catch(() => null);
          await lancerVersionWeb(ch);
        }
      } catch (e) {
        ch.statut = "erreur";
        const message = e instanceof Error ? e.message : String(e);
        console.error("Chantier :", e);
        ch.journal.push({ quand: new Date().toISOString(), type: "erreur", texte: `Problème : ${message}` });
        await sauver(ch).catch(() => {});
      } finally {
        actifs.delete(ch.partie_id);
      }
    })();
  }

  return {
    async etat(id: string) {
      return vueChantier(await charger(id));
    },

    async demarrer(partie: Partie, etape: number) {
      if (actifs.has(partie.id)) throw new ErreurNavigx("Navigx construit déjà. Attends ou arrête-le.");
      const ancien = await charger(partie.id);
      if (ancien && ancien.etape === etape && ancien.statut !== "erreur") {
        throw new ErreurNavigx("Cette étape est déjà commencée : écris à Navigx dans la construction pour continuer.");
      }
      let ch: Chantier;
      try {
        ch = nouveauChantier(partie, etape, "{{RACINE}}", moteurNeuf, await lireImageChoisie(o.dossierParties, partie));
      } catch (e) {
        if (e instanceof ErreurOutil) throw new ErreurNavigx(e.message);
        throw e;
      }
      await sauver(ch);
      lancerTravail(ch, partie, `Avant l'étape ${etape}`);
      return vueChantier(ch);
    },

    async message(id: string, texte: string, style?: Style | null, image: ImageEnBase64 | null = null) {
      const ch = await charger(id);
      if (!ch) throw new ErreurNavigx("Aucune construction en cours.");
      if (actifs.has(id)) throw new ErreurNavigx("Navigx construit encore. Attends qu'il ait fini ou arrête-le.");
      if (await webOccupe(ch)) throw new ErreurNavigx("Unity fabrique la version web. Attends qu'elle soit prête (quelques minutes).");
      if (ch.racine === "{{RACINE}}") throw new ErreurNavigx("Le projet du jeu n'a pas été créé. Recommence la construction.");
      if (style !== undefined) ch.style = style;
      try {
        ajouterMessageAdo(ch, texte, image);
        if (image) {
          // On garde la capture annotée pour l'afficher dans le fil.
          const dossier = path.join(o.dossierParties, "captures", ch.partie_id);
          await mkdir(dossier, { recursive: true });
          const n = (await readdir(dossier)).length + 1;
          await writeFile(path.join(dossier, `${n}.png`), Buffer.from(image.data, "base64"));
          ch.journal.push({ quand: new Date().toISOString(), type: "image", texte: `/api/parties/${ch.partie_id}/construction/captures/${n}.png` });
        }
      } catch (e) {
        if (e instanceof ErreurOutil) throw new ErreurNavigx(e.message);
        throw e;
      }
      await sauver(ch);
      lancerTravail(ch, null, `Avant ta demande : ${texte.replace(/\s+/g, " ").slice(0, 80)}`);
      return vueChantier(ch);
    },

    async continuer(id: string) {
      const ch = await charger(id);
      if (!ch) throw new ErreurNavigx("Aucune construction en cours.");
      if (actifs.has(id)) throw new ErreurNavigx("Navigx construit déjà.");
      // Pendant la version web, Unity ne répond plus : Navigx paierait pour attendre.
      if (await webOccupe(ch)) throw new ErreurNavigx("Unity fabrique la version web. Attends qu'elle soit prête (quelques minutes), puis continue.");
      try {
        augmenterPlafond(ch);
      } catch (e) {
        if (e instanceof ErreurOutil) throw new ErreurNavigx(e.message);
        throw e;
      }
      await sauver(ch);
      lancerTravail(ch, null, null);
      return vueChantier(ch);
    },

    async sauvegardes(id: string) {
      const ch = await charger(id);
      if (!ch || ch.racine === "{{RACINE}}") return [];
      return listeSauvegardes(o.lanceur, ch.racine);
    },

    async revenir(id: string, sauvegarde: string) {
      const ch = await charger(id);
      if (!ch || ch.racine === "{{RACINE}}") throw new ErreurNavigx("Aucun jeu à remettre en arrière.");
      if (actifs.has(id)) throw new ErreurNavigx("Navigx construit encore. Arrête-le d'abord.");
      if (await webOccupe(ch)) throw new ErreurNavigx("Attends que la version web soit prête, puis réessaie.");
      try {
        await revenir(o.lanceur, ch.racine, sauvegarde);
      } catch (e) {
        throw new ErreurNavigx(e instanceof Error ? e.message : String(e));
      }
      ch.journal.push({ quand: new Date().toISOString(), type: "info", texte: "Le jeu est revenu à une sauvegarde. (L'état d'avant est sauvegardé aussi.)" });
      await sauver(ch);
      return vueChantier(ch);
    },

    async web(id: string) {
      const ch = await charger(id);
      if (!ch || ch.racine === "{{RACINE}}") return { etat: "aucune", message: "", jouable: false, quand: null };
      return estGodot(ch) ? etatWebGodot(ch.racine) : etatVersionWeb(ch.racine);
    },

    async fabriquerWeb(id: string) {
      const ch = await charger(id);
      if (!ch || ch.racine === "{{RACINE}}") throw new ErreurNavigx("Construis d'abord une étape du jeu.");
      if (actifs.has(id)) throw new ErreurNavigx("Navigx construit encore. La version web se fera quand il aura fini.");
      if (await webOccupe(ch)) return etatVersionWeb(ch.racine);
      await lancerVersionWeb(ch);
      return estGodot(ch) ? etatWebGodot(ch.racine) : etatVersionWeb(ch.racine);
    },

    async fichierJeu(id: string, relatif: string) {
      const ch = await charger(id);
      if (!ch || ch.racine === "{{RACINE}}") return null;
      return estGodot(ch) ? fichierJeuGodot(ch.racine, relatif) : fichierJeu(ch.racine, relatif);
    },

    async capture(id: string, nom: string): Promise<Buffer | null> {
      if (!/^\d{1,5}\.png$/.test(nom)) return null;
      return readFile(path.join(o.dossierParties, "captures", id, nom)).catch(() => null);
    },

    async arreter(id: string) {
      const actif = actifs.get(id);
      if (actif) actif.arret = true;
      return vueChantier(await charger(id));
    },
  };
}
