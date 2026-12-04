// L'atelier d'assets : image de concept → modèle 3D → squelette (rig) → animations.
// Ce dossier ne connaît ni Unity ni Godot : il produit des fichiers .png et .glb
// que les « mains » d'un moteur importent ensuite.
// C'est Navigx qui détient les comptes des services (18+), jamais le client.

/** Une petite fonction fetch qu'on peut remplacer dans les tests. */
export type Fetch = (url: string, init?: RequestInit) => Promise<Response>;

export interface Resultat {
  /** URL où télécharger le fichier produit (ou data: URL pour une image). */
  url: string;
  /** Nom du service, ex. « openai », « meshy », « trellis ». */
  service: string;
  /** Modèle exact utilisé, ex. « gpt-image-1.5 », « meshy-7.1 ». */
  modele: string;
  /** Coût de cet appel, en dollars US. */
  cout_usd: number;
  /** true si le coût est une estimation (prix pas confirmé par la réponse du service). */
  cout_estime: boolean;
  /** Identifiant de la tâche chez le service (pour enchaîner rig → animation). */
  tache?: string;
}

export interface ServiceImage {
  nom: string;
  /** taille : ex. « 1536x1024 » pour du paysage ; format jpeg = fichier plus léger (OpenAI seulement). */
  image(demande: string, taille?: string, format?: "png" | "jpeg"): Promise<Resultat>;
  /** Repeint une image de départ (ex. une maquette grise) selon la demande, en gardant son cadrage. */
  retoucher?(depart: Buffer, typeDepart: "image/png" | "image/jpeg", demande: string, taille?: string, format?: "png" | "jpeg"): Promise<Resultat>;
}

export interface Service3D {
  nom: string;
  /** Transforme une image de concept en modèle 3D texturé (.glb). */
  /** budget : triangles voulus (3 000 pour un objet ; défaut du service sinon). */
  modele3d(image: string, budget?: number): Promise<Resultat>;
}

export interface ServiceRig {
  nom: string;
  /** Ajoute un squelette à un personnage. Renvoie le .glb « riggé ». */
  rig(modele: Resultat, hauteur_m: number): Promise<Resultat>;
}

export interface ServiceAnimation {
  nom: string;
  /** Une animation (marcher, courir…) sur un personnage déjà riggé. */
  animer(rig: Resultat, action: string): Promise<Resultat>;
}

export class ErreurAtelier extends Error {
  /** true quand réessayer avec le même service ne sert à rien (clé refusée, plus de crédits). */
  constructor(message: string, public readonly fatale = false) {
    super(message);
  }
}

/** Attend sans bloquer (remplaçable dans les tests). */
export const attendre = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));
