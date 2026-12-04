// Les « mains » Godot branchées au chantier : consignes + outils.
import type { Moteur } from "../unity/chantier.js";
import { CONSIGNES_GODOT } from "./consignes.js";
import { type ContexteGodot, Entrees, OUTILS, executerOutil, type NomOutilGodot } from "./outils.js";

export function moteurGodot(ctx: ContexteGodot): Moteur {
  return {
    nom: "Godot",
    consignes: CONSIGNES_GODOT,
    outils: OUTILS,
    connait: (nom) => nom in Entrees && nom !== "etape_terminee",
    executer: (nom, entree) => executerOutil(ctx, nom as Exclude<NomOutilGodot, "etape_terminee">, entree),
  };
}
