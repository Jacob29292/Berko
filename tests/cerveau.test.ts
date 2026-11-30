import { test } from "node:test";
import assert from "node:assert/strict";
import { fauxClient, reponse } from "./aides.js";
import {
  ErreurNavigx,
  MESSAGE_DEBUT,
  ficheEnJson,
  ficheEnMarkdown,
  ficheVide,
  fusionnerFiche,
  jouerTour,
  nouvellePartie,
} from "../cerveau/index.js";

const CONCEPT = {
  titre: "Pêche Panique",
  pitch: "Des amis pêchent sur un radeau qui coule.",
  joueurs: "2 à 4 en coop en ligne",
  plateforme: "PC, Steam",
  ambiance: "Couleurs vives, ton absurde",
  genres_inspirants: ["jeux coop physiques"],
  ce_qui_le_rend_unique: "Le radeau est fait des poissons pêchés.",
};

test("une mise à jour ne touche que les sections non nulles", () => {
  const avant = fusionnerFiche(ficheVide(), { ...ficheVide(), concept: CONCEPT });
  const apres = fusionnerFiche(avant, {
    ...ficheVide(),
    alertes: [{ type: "taille", texte: "Trop de cartes." }],
  });
  assert.deepEqual(apres.concept, CONCEPT);
  assert.equal(apres.alertes?.length, 1);
  assert.equal(apres.boucle, null);
});

test("un tour ajoute à l'historique sans rien modifier, et compte le coût", async () => {
  const { client, requetes } = fauxClient([
    reponse(),
    reponse({ message: "Cool !", etape: "fun", mise_a_jour: { ...ficheVide(), concept: CONCEPT } }),
  ]);
  const partie = nouvellePartie("test", "claude-opus-5-5");

  await jouerTour(client, partie, MESSAGE_DEBUT);
  assert.equal(partie.affichage.length, 1, "le message de début n'est pas affiché");
  assert.equal(partie.historique.length, 2);
  const premierTour = structuredClone(partie.historique);

  await jouerTour(client, partie, "Un jeu de pêche sur un radeau qui coule");
  assert.deepEqual(partie.historique.slice(0, 2), premierTour, "l'historique déjà envoyé reste identique");
  assert.deepEqual(requetes[1].messages.slice(0, 2), premierTour);
  assert.equal(partie.etape, "fun");
  assert.equal(partie.fiche.concept?.titre, "Pêche Panique");
  assert.equal(partie.affichage.at(-1)?.texte, "Cool !");

  // La réflexion de Claude est gardée telle quelle ; le champ ajouté par le SDK est retiré.
  const blocs = partie.historique[1].content as any[];
  assert.equal(blocs[0].type, "thinking");
  assert.equal(blocs[1].parsed_output, undefined);

  // 2 tours × (1000 × 4 $ + 500 × 20 $ + 2000 × 0,20 $) / 1 000 000
  assert.equal(partie.usage.tours, 2);
  assert.ok(Math.abs(partie.usage.cout_usd - 0.0288) < 1e-9);

  // Les consignes sont mises en cache et le repli de sécurité est activé.
  assert.equal(requetes[0].system[0].cache_control.type, "ephemeral");
  assert.equal(requetes[0].fallbacks, "default");
});

test("un refus ne change pas la partie", async () => {
  const { client } = fauxClient([reponse()], "refusal");
  const partie = nouvellePartie("test", "claude-opus-5-5");
  await assert.rejects(jouerTour(client, partie, "allo"), ErreurNavigx);
  assert.equal(partie.historique.length, 0);
  assert.equal(partie.usage.tours, 0);
});

test("le plan lisible contient toutes les sections et le total des semaines", () => {
  const partie = nouvellePartie("test", "claude-opus-5-5");
  partie.fiche = {
    ...ficheVide(),
    concept: CONCEPT,
    contenu: [
      { nom: "Radeau", categorie: "lieu", priorite: "essentiel", note: "Le cœur du jeu." },
      { nom: "Requin", categorie: "personnage", priorite: "coupe", note: "Trop long pour la v1." },
    ],
    plan: [
      { numero: 2, titre: "Coop en ligne", objectif: "Deux amis sur le radeau", comment_tester: "Jouer sur deux PC", verifications: [], semaines: 3 },
      { numero: 1, titre: "Prototype en cubes", objectif: "Pêcher un poisson", comment_tester: "Jouer 5 minutes", verifications: [], semaines: 2 },
    ],
  };
  const md = ficheEnMarkdown(partie);
  assert.match(md, /# Plan de jeu : Pêche Panique/);
  assert.match(md, /### Essentiel/);
  assert.match(md, /### Coupé/);
  assert.ok(md.indexOf("1. Prototype") < md.indexOf("2. Coop"), "étapes triées");
  assert.match(md, /Total estimé\*\* : 5 semaine/);

  partie.langue = "en";
  assert.match(ficheEnMarkdown(partie), /# Game plan : Pêche Panique/);

  const json = JSON.parse(ficheEnJson(partie));
  assert.equal(json.format, "navigx-plan");
  assert.equal(json.fiche.plan.length, 2);
});
