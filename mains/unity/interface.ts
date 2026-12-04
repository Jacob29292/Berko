// Le kit d'interface Navigx : une vraie interface de jeu (compteurs, chrono, objectif, annonces, écran titre,
// pause, fin de partie) faite à l'avance, propre, animée, et peinte avec la palette et le style du jeu.
// Le constructeur l'appelle (Navigx.NavigxUI.…) au lieu de dessiner ses propres zones de texte.
// Navigx dépose dans le projet :
// - Assets/Navigx/Runtime/NavigxUI.cs : le kit ;
// - Assets/Navigx/Resources/NavigxPolices/Titre.ttf et Texte.ttf : deux polices choisies selon le rendu du style ;
// - Assets/Navigx/Polices/ : les licences des polices (OFL ou Apache, permises dans un jeu vendu).
import { copyFile, mkdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const DOSSIER_POLICES = fileURLToPath(new URL("./polices/", import.meta.url));

interface JeuPolices {
  titre: string;
  texte: string;
  licences: string[];
  /** Certaines polices sont très larges (pixel) ou très petites : on corrige la taille. */
  echelle_titre: number;
  echelle_texte: number;
}

/** Deux polices par rendu : une pour les titres et les chiffres, une pour le texte. */
export const POLICES: Record<string, JeuPolices> = {
  toon: { titre: "LuckiestGuy-Regular.ttf", texte: "VarelaRound-Regular.ttf", licences: ["LICENSE-luckiestguy.txt", "OFL-varelaround.txt"], echelle_titre: 1, echelle_texte: 1 },
  doux: { titre: "LilitaOne-Regular.ttf", texte: "VarelaRound-Regular.ttf", licences: ["OFL-lilitaone.txt", "OFL-varelaround.txt"], echelle_titre: 1, echelle_texte: 1 },
  realiste: { titre: "BarlowCondensed-Bold.ttf", texte: "Barlow-Regular.ttf", licences: ["OFL-barlowcondensed.txt", "OFL-barlow.txt"], echelle_titre: 1.1, echelle_texte: 1 },
  plat: { titre: "RussoOne-Regular.ttf", texte: "Barlow-SemiBold.ttf", licences: ["OFL-russoone.txt", "OFL-barlow.txt"], echelle_titre: 0.95, echelle_texte: 1 },
  peint: { titre: "LilitaOne-Regular.ttf", texte: "VarelaRound-Regular.ttf", licences: ["OFL-lilitaone.txt", "OFL-varelaround.txt"], echelle_titre: 1, echelle_texte: 1 },
  retro: { titre: "PressStart2P-Regular.ttf", texte: "VT323-Regular.ttf", licences: ["OFL-pressstart2p.txt", "OFL-vt323.txt"], echelle_titre: 0.6, echelle_texte: 1.35 },
};

export function policesPour(rendu: string | null | undefined): JeuPolices {
  return POLICES[rendu ?? ""] ?? POLICES.plat;
}

async function ecrireSiDifferent(fichier: string, contenu: string | Buffer): Promise<boolean> {
  const actuel = await readFile(fichier).catch(() => null);
  const nouveau = typeof contenu === "string" ? Buffer.from(contenu, "utf8") : contenu;
  if (actuel && actuel.equals(nouveau)) return false;
  await mkdir(path.dirname(fichier), { recursive: true });
  await writeFile(fichier, nouveau);
  return true;
}

/** Dépose le kit et les polices du rendu. Renvoie vrai si le code a changé (il faut alors recompiler). */
export async function deposerInterface(racine: string, rendu: string | null | undefined): Promise<boolean> {
  const p = policesPour(rendu);
  const dossierRes = path.join(racine, "Assets", "Navigx", "Resources", "NavigxPolices");
  await ecrireSiDifferent(path.join(dossierRes, "Titre.ttf"), await readFile(path.join(DOSSIER_POLICES, p.titre)));
  await ecrireSiDifferent(path.join(dossierRes, "Texte.ttf"), await readFile(path.join(DOSSIER_POLICES, p.texte)));
  await ecrireSiDifferent(
    path.join(dossierRes, "Polices.json"),
    JSON.stringify({ titre: p.titre, texte: p.texte, echelle_titre: p.echelle_titre, echelle_texte: p.echelle_texte }, null, 2),
  );
  const dossierLic = path.join(racine, "Assets", "Navigx", "Polices");
  await mkdir(dossierLic, { recursive: true });
  for (const l of p.licences) await copyFile(path.join(DOSSIER_POLICES, l), path.join(dossierLic, l));
  await ecrireSiDifferent(
    path.join(dossierLic, "LISEZMOI.txt"),
    `Polices du jeu (ajoutées par Navigx) :\n- Titres : ${p.titre}\n- Texte : ${p.texte}\nLicences dans ce dossier (SIL Open Font License ou Apache 2.0) : permises dans un jeu vendu, garder ces fichiers avec le jeu.\n`,
  );
  return ecrireSiDifferent(path.join(racine, "Assets", "Navigx", "Runtime", "NavigxUI.cs"), SCRIPT_UI);
}

export const SCRIPT_UI = `// Ajouté par Navigx : le kit d'interface du jeu. Ne pas modifier : Navigx le remplace au besoin.
// Utilisation (depuis n'importe quel script) :
//   NavigxUI.EcranTitre("Mon jeu", "Sous-titre", () => { /* lancer la partie */ });
//   NavigxUI.Compteur("colis", "colis", "Colis", 3, 10);   // icône, libellé, valeur, maximum (-1 = aucun)
//   NavigxUI.Chrono(secondesRestantes);                     // en haut à droite, rouge sous 10 s
//   NavigxUI.Objectif("Livre les colis avant la nuit");
//   NavigxUI.Barre("vie", "Énergie", 0.75f);
//   NavigxUI.Annonce("+1 colis !");                         // gros texte animé au centre
//   NavigxUI.Notification("Nouveau quartier débloqué", "etoile");
//   NavigxUI.Aide("E", "Ramasser");                         // touche + action, en bas ; Aide(null, null) la cache
//   NavigxUI.EcranFin("Bravo !", new[] { "Colis : 10", "Temps : 1:42" }, () => { /* rejouer */ });
//   NavigxUI.SurRecommencer(() => { /* remettre la partie à zéro */ });  // ajoute « Recommencer » à la pause
//   if (!NavigxUI.EnJeu) return;                            // dans Update : rien ne bouge pendant un menu
// Icônes : etoile, coeur, piece, horloge, colis, eclair, cible, drapeau, personne, cle, maison.
using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;

namespace Navigx
{
    public static class NavigxUI
    {
        static NavigxInterface hote;
        static NavigxInterface H
        {
            get
            {
                if (hote == null)
                {
                    var go = new GameObject("Navigx_Interface");
                    UnityEngine.Object.DontDestroyOnLoad(go);
                    hote = go.AddComponent<NavigxInterface>();
                    hote.Construire();
                }
                return hote;
            }
        }

        /// Vrai quand le joueur joue (pas d'écran titre, de pause ou de fin ouverts).
        public static bool EnJeu { get { return hote == null || !hote.MenuOuvert; } }
        /// Échap (ou P, ou Start sur une manette) ouvre le menu pause.
        public static bool PauseActive = true;

        public static void EcranTitre(string titre, string sousTitre, Action jouer) { H.EcranTitre(titre, sousTitre, jouer); }
        public static void Compteur(string id, string icone, string libelle, int valeur, int max = -1) { H.Compteur(id, icone, libelle, valeur, max); }
        public static void Chrono(float secondes) { H.Chrono(secondes); }
        public static void Objectif(string texte) { H.Objectif(texte); }
        public static void Barre(string id, string libelle, float fraction) { H.Barre(id, libelle, fraction); }
        public static void Annonce(string texte, string couleurHex = null) { H.Annonce(texte, couleurHex); }
        public static void Notification(string texte, string icone = null) { H.Notification(texte, icone); }
        public static void Aide(string touche, string action) { H.Aide(touche, action); }
        public static void EcranFin(string titre, string[] lignes, Action rejouer) { H.EcranFin(titre, lignes, rejouer); }
        public static void SurRecommencer(Action recommencer) { H.recommencer = recommencer; }
        public static void Masquer(string id) { H.Masquer(id); }
        public static void Pause(bool ouverte) { H.Pause(ouverte); }
        /// Les couleurs de l'interface (pour accorder d'autres éléments).
        public static Color Accent { get { return H.T.accent; } }
        public static Color Fond { get { return H.T.fond; } }
        public static Color CouleurTexte { get { return H.T.texte; } }
    }

    // ---------------------------------------------------------------------------------------------
    // Le thème : couleurs tirées de la palette du jeu, polices choisies par Navigx.
    // ---------------------------------------------------------------------------------------------
    public class ThemeUI
    {
        public Color fond, fondClair, texte, texteDoux, accent, accent2, surAccent, danger, ombre;
        public Font titre, corps;
        public float echelleTitre = 1f, echelleTexte = 1f;
        /// Look « illustré » (cartoon, doux) : contour d'encre, formes un peu croches, grain de papier, panneaux penchés.
        public bool illustre;
        public Color encre;

        [Serializable] class StyleLu { public string[] palette; public string rendu; }
        [Serializable] class PolicesLues { public float echelle_titre = 1f; public float echelle_texte = 1f; }

        static float Lum(Color c) { return 0.299f * c.r + 0.587f * c.g + 0.114f * c.b; }
        static float Sat(Color c) { float h, s, v; Color.RGBToHSV(c, out h, out s, out v); return s * Mathf.Min(1f, v * 1.4f); }

        public static ThemeUI Charger()
        {
            var t = new ThemeUI();
            var hex = new[] { "#14213D", "#22335C", "#FCA311", "#4CC9F0", "#E5E5E5", "#FFFFFF" };
            var style = Resources.Load<TextAsset>("NavigxStyle");
            if (style != null)
            {
                var lu = JsonUtility.FromJson<StyleLu>(style.text);
                if (lu != null && lu.palette != null && lu.palette.Length >= 3) hex = lu.palette;
                if (lu != null) t.illustre = lu.rendu == "toon" || lu.rendu == "doux";
            }
            var couleurs = new List<Color>();
            foreach (var h in hex) { Color c; if (ColorUtility.TryParseHtmlString(h, out c)) couleurs.Add(c); }
            couleurs.Sort((a, b) => Lum(a).CompareTo(Lum(b)));
            var fonce = couleurs[0];
            var clair = couleurs[couleurs.Count - 1];
            t.fond = Color.Lerp(fonce, Color.black, Lum(fonce) > 0.3f ? 0.65f : 0.3f); t.fond.a = 0.9f;
            t.fondClair = Color.Lerp(t.fond, clair, 0.12f); t.fondClair.a = 0.95f;
            t.texte = Lum(clair) < 0.85f ? Color.Lerp(clair, Color.white, 0.6f) : clair; t.texte.a = 1f;
            t.texteDoux = Color.Lerp(t.texte, t.fond, 0.15f); t.texteDoux.a = 1f;
            // Accent : la couleur la plus vive de la palette (ni trop foncée, ni trop pâle).
            var candidats = couleurs.FindAll(c => Lum(c) > 0.22f && Lum(c) < 0.9f);
            if (candidats.Count == 0) candidats = couleurs;
            candidats.Sort((a, b) => Sat(b).CompareTo(Sat(a)));
            t.accent = candidats[0];
            if (Sat(t.accent) < 0.25f) t.accent = new Color(1f, 0.72f, 0.2f);
            t.accent2 = candidats.Count > 1 ? candidats[1] : Color.Lerp(t.accent, Color.white, 0.35f);
            t.surAccent = Lum(t.accent) > 0.6f ? Color.Lerp(t.fond, Color.black, 0.4f) : Color.white;
            t.surAccent.a = 1f;
            if (t.illustre) t.surAccent = t.texte; // texte crème avec contour d'encre : lisible et « jeu »
            t.danger = new Color(0.93f, 0.27f, 0.27f);
            t.ombre = new Color(0f, 0f, 0f, 0.45f);
            t.encre = Color.Lerp(new Color(t.fond.r, t.fond.g, t.fond.b, 1f), Color.black, 0.55f);

            t.titre = Resources.Load<Font>("NavigxPolices/Titre");
            t.corps = Resources.Load<Font>("NavigxPolices/Texte");
            var defaut = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            if (t.titre == null) t.titre = defaut;
            if (t.corps == null) t.corps = defaut;
            var infos = Resources.Load<TextAsset>("NavigxPolices/Polices");
            if (infos != null)
            {
                var p = JsonUtility.FromJson<PolicesLues>(infos.text);
                if (p != null) { t.echelleTitre = p.echelle_titre; t.echelleTexte = p.echelle_texte; }
            }
            return t;
        }
    }

    // ---------------------------------------------------------------------------------------------
    // Les images de base (coins arrondis, ombres douces, icônes), dessinées par code une seule fois.
    // ---------------------------------------------------------------------------------------------
    public static class FormesUI
    {
        public const float RayonSprite = 32f;
        static Sprite arrondi, ombre, contour, cercle, degrade;
        static readonly Dictionary<string, Sprite> icones = new Dictionary<string, Sprite>();

        static float RoundBox(Vector2 p, Vector2 b, float r)
        {
            var q = new Vector2(Mathf.Abs(p.x) - b.x + r, Mathf.Abs(p.y) - b.y + r);
            return new Vector2(Mathf.Max(q.x, 0f), Mathf.Max(q.y, 0f)).magnitude + Mathf.Min(Mathf.Max(q.x, q.y), 0f) - r;
        }

        static Sprite Neuf(int taille, float bord, Func<Vector2, float> alpha)
        {
            var tex = new Texture2D(taille, taille, TextureFormat.RGBA32, false);
            tex.wrapMode = TextureWrapMode.Clamp;
            tex.filterMode = FilterMode.Bilinear;
            var px = new Color32[taille * taille];
            for (var y = 0; y < taille; y++)
                for (var x = 0; x < taille; x++)
                {
                    var a = Mathf.Clamp01(alpha(new Vector2(x + 0.5f, y + 0.5f)));
                    px[y * taille + x] = new Color32(255, 255, 255, (byte)Mathf.RoundToInt(a * 255f));
                }
            tex.SetPixels32(px);
            tex.Apply(false, true);
            return Sprite.Create(tex, new Rect(0, 0, taille, taille), new Vector2(0.5f, 0.5f), 100f, 0, SpriteMeshType.FullRect, new Vector4(bord, bord, bord, bord));
        }

        /// Rectangle aux coins arrondis (à étirer en 9 morceaux). Rayon 32 px.
        public static Sprite Arrondi
        {
            get
            {
                if (arrondi == null)
                {
                    const int n = 72; var c = n / 2f;
                    arrondi = Neuf(n, 34, p => 0.5f - RoundBox(p - new Vector2(c, c), new Vector2(c - 1, c - 1), RayonSprite));
                }
                return arrondi;
            }
        }

        static Sprite croche, grain;
        /// Rectangle arrondi aux bords un peu irréguliers, comme dessiné à la main.
        public static Sprite ArrondiCroche
        {
            get
            {
                if (croche == null)
                {
                    const int n = 72; var c = n / 2f;
                    croche = Neuf(n, 34, p =>
                    {
                        var d = RoundBox(p - new Vector2(c, c), new Vector2(c - 3, c - 3), RayonSprite);
                        d += 1.1f * Mathf.Sin(p.x * 0.37f + 0.6f) + 0.9f * Mathf.Cos(p.y * 0.31f) + 0.5f * Mathf.Sin((p.x + p.y) * 0.9f);
                        return 0.5f - d;
                    });
                }
                return croche;
            }
        }

        /// Grain de papier (à répéter en mosaïque par-dessus un fond).
        public static Sprite Grain
        {
            get
            {
                if (grain == null)
                {
                    const int n = 128;
                    var tex = new Texture2D(n, n, TextureFormat.RGBA32, false);
                    tex.wrapMode = TextureWrapMode.Repeat;
                    var hasard = new System.Random(7);
                    var px = new Color32[n * n];
                    for (var i = 0; i < px.Length; i++)
                    {
                        var x = i % n; var y = i / n;
                        // Grain fin et doux (pas de motif visible).
                        var v = 0.5f + ((float)hasard.NextDouble() - 0.5f) * 0.7f;
                        var b = (byte)(v > 0.5f ? 255 : 0);
                        px[i] = new Color32(b, b, b, (byte)(Mathf.Abs(v - 0.5f) * 2f * 255f));
                    }
                    tex.SetPixels32(px);
                    tex.Apply(false, true);
                    grain = Sprite.Create(tex, new Rect(0, 0, n, n), new Vector2(0.5f, 0.5f), 100f, 0, SpriteMeshType.FullRect);
                }
                return grain;
            }
        }

        /// Ombre douce d'un rectangle arrondi.
        public static Sprite Ombre
        {
            get
            {
                if (ombre == null)
                {
                    const int n = 128; var c = n / 2f;
                    ombre = Neuf(n, 62, p =>
                    {
                        var d = RoundBox(p - new Vector2(c, c), new Vector2(c - 30, c - 30), RayonSprite);
                        var t = Mathf.Clamp01(1f - (d + 6f) / 28f);
                        return t * t * (3f - 2f * t);
                    });
                }
                return ombre;
            }
        }

        /// Liseré intérieur (bordure fine) d'un rectangle arrondi.
        public static Sprite Contour
        {
            get
            {
                if (contour == null)
                {
                    const int n = 72; var c = n / 2f;
                    contour = Neuf(n, 34, p =>
                    {
                        var d = RoundBox(p - new Vector2(c, c), new Vector2(c - 1, c - 1), RayonSprite);
                        return Mathf.Min(0.5f - d, 0.5f + d + 3f);
                    });
                }
                return contour;
            }
        }

        public static Sprite Cercle
        {
            get
            {
                if (cercle == null) { const int n = 128; cercle = Neuf(n, 0, p => 0.5f - ((p - new Vector2(64, 64)).magnitude - 62f)); }
                return cercle;
            }
        }

        static Sprite reflet;
        /// Dégradé vertical doux : transparent en bas, opaque en haut (reflet des panneaux).
        public static Sprite Reflet
        {
            get
            {
                if (reflet == null)
                {
                    var tex = new Texture2D(4, 64, TextureFormat.RGBA32, false);
                    tex.wrapMode = TextureWrapMode.Clamp;
                    for (var y = 0; y < 64; y++)
                    {
                        var t = y / 63f; var a = t * t * (3f - 2f * t);
                        for (var x = 0; x < 4; x++) tex.SetPixel(x, y, new Color(1, 1, 1, a));
                    }
                    tex.Apply(false, true);
                    reflet = Sprite.Create(tex, new Rect(0, 0, 4, 64), new Vector2(0.5f, 0.5f), 100f);
                }
                return reflet;
            }
        }

        /// Dégradé vertical (transparent en haut, opaque en bas) pour les fonds d'écran de menu.
        public static Sprite Degrade
        {
            get
            {
                if (degrade == null)
                {
                    var tex = new Texture2D(4, 128, TextureFormat.RGBA32, false);
                    tex.wrapMode = TextureWrapMode.Clamp;
                    for (var y = 0; y < 128; y++)
                    {
                        var a = Mathf.Lerp(1f, 0.55f, y / 127f);
                        for (var x = 0; x < 4; x++) tex.SetPixel(x, y, new Color(1, 1, 1, a));
                    }
                    tex.Apply(false, true);
                    degrade = Sprite.Create(tex, new Rect(0, 0, 4, 128), new Vector2(0.5f, 0.5f), 100f);
                }
                return degrade;
            }
        }

        // ----- Icônes : formes simples dessinées par distance (bords lisses à toute taille) -----

        static float Segment(Vector2 p, Vector2 a, Vector2 b, float largeur)
        {
            var pa = p - a; var ba = b - a;
            var h = Mathf.Clamp01(Vector2.Dot(pa, ba) / Vector2.Dot(ba, ba));
            return (pa - ba * h).magnitude - largeur;
        }

        static float Polygone(Vector2 p, Vector2[] v)
        {
            var d = (p - v[0]).sqrMagnitude; var s = 1f;
            for (int i = 0, j = v.Length - 1; i < v.Length; j = i, i++)
            {
                var e = v[j] - v[i]; var w = p - v[i];
                var b = w - e * Mathf.Clamp01(Vector2.Dot(w, e) / Vector2.Dot(e, e));
                d = Mathf.Min(d, b.sqrMagnitude);
                bool c1 = p.y >= v[i].y, c2 = p.y < v[j].y, c3 = e.x * w.y > e.y * w.x;
                if ((c1 && c2 && c3) || (!c1 && !c2 && !c3)) s = -s;
            }
            return s * Mathf.Sqrt(d);
        }

        static Vector2[] Etoile(int branches, float r1, float r2, float decalageY)
        {
            var v = new Vector2[branches * 2];
            for (var i = 0; i < v.Length; i++)
            {
                var a = Mathf.PI / 2f + i * Mathf.PI / branches;
                var r = i % 2 == 0 ? r1 : r2;
                v[i] = new Vector2(Mathf.Cos(a) * r, Mathf.Sin(a) * r + decalageY);
            }
            return v;
        }

        static Vector2[] coeur;
        static Vector2[] Coeur()
        {
            if (coeur != null) return coeur;
            var v = new Vector2[72];
            for (var i = 0; i < v.Length; i++)
            {
                var t = i / (float)v.Length * Mathf.PI * 2f;
                var x = 16f * Mathf.Pow(Mathf.Sin(t), 3);
                var y = 13f * Mathf.Cos(t) - 5f * Mathf.Cos(2 * t) - 2f * Mathf.Cos(3 * t) - Mathf.Cos(4 * t);
                v[i] = new Vector2(x / 18f, y / 18f + 0.08f);
            }
            return coeur = v;
        }

        static float Forme(string nom, Vector2 p)
        {
            var l = p.magnitude;
            switch (nom)
            {
                case "etoile": return Polygone(p, Etoile(5, 0.95f, 0.42f, -0.06f)) - 0.02f;
                case "coeur": return Polygone(p, Coeur());
                case "piece": return Mathf.Max(l - 0.88f, -(Mathf.Abs(l - 0.6f) - 0.07f));
                case "horloge":
                    return Mathf.Min(Mathf.Abs(l - 0.74f) - 0.13f,
                        Mathf.Min(Segment(p, Vector2.zero, new Vector2(0f, 0.45f), 0.09f), Segment(p, Vector2.zero, new Vector2(0.33f, -0.12f), 0.09f)));
                case "colis":
                {
                    // Un carton : contour épais, rabat du couvercle et ruban adhésif.
                    var boite = RoundBox(p - new Vector2(0f, -0.06f), new Vector2(0.8f, 0.68f), 0.1f);
                    var cadre = Mathf.Abs(boite + 0.08f) - 0.08f;
                    var rabat = Segment(p, new Vector2(-0.72f, 0.28f), new Vector2(0.72f, 0.28f), 0.07f);
                    var ruban = Mathf.Max(Mathf.Abs(p.x) - 0.13f, Mathf.Max(p.y - 0.62f, -(p.y - 0.28f)));
                    return Mathf.Min(cadre, Mathf.Min(rabat, ruban));
                }
                case "eclair":
                    return Polygone(p, new[] { new Vector2(0.18f, 0.98f), new Vector2(-0.62f, -0.1f), new Vector2(-0.05f, -0.1f), new Vector2(-0.22f, -0.98f), new Vector2(0.62f, 0.15f), new Vector2(0.05f, 0.15f) });
                case "cible": return Mathf.Min(Mathf.Min(Mathf.Abs(l - 0.8f) - 0.1f, Mathf.Abs(l - 0.45f) - 0.1f), l - 0.16f);
                case "drapeau":
                    return Mathf.Min(Segment(p, new Vector2(-0.6f, -0.95f), new Vector2(-0.6f, 0.9f), 0.09f),
                        Polygone(p, new[] { new Vector2(-0.55f, 0.9f), new Vector2(0.75f, 0.62f), new Vector2(-0.55f, 0.15f) }));
                case "personne":
                    return Mathf.Min((p - new Vector2(0f, 0.45f)).magnitude - 0.36f, RoundBox(p - new Vector2(0f, -0.55f), new Vector2(0.62f, 0.38f), 0.36f));
                case "cle":
                    return Mathf.Min(Mathf.Abs((p - new Vector2(-0.45f, 0.3f)).magnitude - 0.3f) - 0.12f,
                        Mathf.Min(Segment(p, new Vector2(-0.25f, 0.1f), new Vector2(0.65f, -0.8f), 0.1f), Segment(p, new Vector2(0.35f, -0.5f), new Vector2(0.55f, -0.3f), 0.09f)));
                case "maison":
                    return Mathf.Min(Polygone(p, new[] { new Vector2(0f, 0.95f), new Vector2(-0.92f, 0.1f), new Vector2(0.92f, 0.1f) }),
                        Mathf.Max(RoundBox(p - new Vector2(0f, -0.42f), new Vector2(0.65f, 0.52f), 0.06f), -RoundBox(p - new Vector2(0f, -0.62f), new Vector2(0.18f, 0.32f), 0.04f)));
                default: return l - 0.7f;
            }
        }

        public static Sprite Icone(string nom)
        {
            nom = string.IsNullOrEmpty(nom) ? "etoile" : nom.ToLowerInvariant();
            Sprite s;
            if (icones.TryGetValue(nom, out s) && s != null) return s;
            const int n = 128;
            s = Neuf(n, 0, px =>
            {
                var p = (px - new Vector2(n / 2f, n / 2f)) / (n / 2f - 4f);
                return 0.5f - Forme(nom, p) * (n / 2f - 4f);
            });
            icones[nom] = s;
            return s;
        }
    }

    /// Bouton qui grossit au survol et s'enfonce au clic.
    public class BoutonVivant : MonoBehaviour, IPointerEnterHandler, IPointerExitHandler, IPointerDownHandler, IPointerUpHandler, ISelectHandler, IDeselectHandler
    {
        public Image fond; public Color couleur, survol;
        float cible = 1f, actuel = 1f; bool dessus;
        public void OnPointerEnter(PointerEventData e) { dessus = true; cible = 1.07f; }
        public void OnPointerExit(PointerEventData e) { dessus = false; cible = 1f; }
        public void OnPointerDown(PointerEventData e) { cible = 0.95f; }
        public void OnPointerUp(PointerEventData e) { cible = dessus ? 1.07f : 1f; }
        public void OnSelect(BaseEventData e) { cible = 1.07f; dessus = true; }
        public void OnDeselect(BaseEventData e) { cible = 1f; dessus = false; }
        void Update()
        {
            actuel = Mathf.Lerp(actuel, cible, 1f - Mathf.Exp(-18f * Time.unscaledDeltaTime));
            transform.localScale = Vector3.one * actuel;
            if (fond != null) fond.color = Color.Lerp(fond.color, dessus ? survol : couleur, 1f - Mathf.Exp(-14f * Time.unscaledDeltaTime));
        }
    }

    // ---------------------------------------------------------------------------------------------
    // L'interface elle-même.
    // ---------------------------------------------------------------------------------------------
    public class NavigxInterface : MonoBehaviour
    {
        [NonSerialized] public ThemeUI T;
        public Action recommencer;
        RectTransform racine, hud, colonneGauche, colonneDroite, haut, ecrans;
        CanvasGroup groupeHud;
        bool pause, titreOuvert, finOuverte;
        float echelleTempsAvant = 1f;
        CursorLockMode curseurAvant; bool curseurVisibleAvant;
        GameObject ecranPause;

        public bool MenuOuvert { get { return pause || titreOuvert || finOuverte; } }

        class Anim { public float t, duree, delai; public Action<float> pas; public Action fin; }
        readonly List<Anim> anims = new List<Anim>();

        class CompteurUI { public RectTransform rt; public Text valeur; public Image pastille; public float affiche; public int cible, max; }
        readonly Dictionary<string, CompteurUI> compteurs = new Dictionary<string, CompteurUI>();
        class BarreUI { public RectTransform rt, rempli; public Text texte; public float affiche, cible; }
        readonly Dictionary<string, BarreUI> barres = new Dictionary<string, BarreUI>();
        RectTransform chrono; Text chronoTexte; Image chronoPastille; float chronoSecondes = -1f;
        RectTransform objectif; Text objectifTexte;
        RectTransform aide; Text aideTouche, aideAction;

        // ---------- Construction ----------

        public void Construire()
        {
            T = ThemeUI.Charger();
            var canvas = gameObject.AddComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            canvas.sortingOrder = 500;
            var echelle = gameObject.AddComponent<CanvasScaler>();
            echelle.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            echelle.referenceResolution = new Vector2(1920, 1080);
            echelle.matchWidthOrHeight = 0.5f;
            gameObject.AddComponent<GraphicRaycaster>();
            racine = (RectTransform)transform;

            if (FindAnyObjectByType<EventSystem>() == null)
            {
                var es = new GameObject("EventSystem");
                DontDestroyOnLoad(es);
                es.AddComponent<EventSystem>();
#if ENABLE_INPUT_SYSTEM
                es.AddComponent<UnityEngine.InputSystem.UI.InputSystemUIInputModule>();
#else
                es.AddComponent<StandaloneInputModule>();
#endif
            }

            hud = Plein("HUD", racine);
            groupeHud = hud.gameObject.AddComponent<CanvasGroup>();
            groupeHud.blocksRaycasts = false;
            colonneGauche = Colonne("Gauche", hud, new Vector2(0, 1), new Vector2(40, -36), TextAnchor.UpperLeft);
            colonneDroite = Colonne("Droite", hud, new Vector2(1, 1), new Vector2(-40, -36), TextAnchor.UpperRight);
            haut = Colonne("Haut", hud, new Vector2(0.5f, 1), new Vector2(0, -36), TextAnchor.UpperCenter);
            ecrans = Plein("Ecrans", racine);
        }

        static RectTransform Noeud(string nom, Transform parent)
        {
            var go = new GameObject(nom, typeof(RectTransform));
            go.layer = 5; // UI
            var rt = (RectTransform)go.transform;
            rt.SetParent(parent, false);
            return rt;
        }

        static RectTransform Plein(string nom, Transform parent)
        {
            var rt = Noeud(nom, parent);
            rt.anchorMin = Vector2.zero; rt.anchorMax = Vector2.one; rt.offsetMin = Vector2.zero; rt.offsetMax = Vector2.zero;
            return rt;
        }

        static RectTransform Colonne(string nom, Transform parent, Vector2 coin, Vector2 pos, TextAnchor alignement)
        {
            var rt = Noeud(nom, parent);
            rt.anchorMin = rt.anchorMax = rt.pivot = coin;
            rt.anchoredPosition = pos;
            var v = rt.gameObject.AddComponent<VerticalLayoutGroup>();
            v.spacing = 14; v.childAlignment = alignement;
            v.childControlWidth = v.childControlHeight = true;
            v.childForceExpandWidth = v.childForceExpandHeight = false;
            var f = rt.gameObject.AddComponent<ContentSizeFitter>();
            f.horizontalFit = f.verticalFit = ContentSizeFitter.FitMode.PreferredSize;
            return rt;
        }

        static Image Img(RectTransform rt, Sprite s, Color c, bool tranches)
        {
            var i = rt.gameObject.AddComponent<Image>();
            i.sprite = s; i.color = c; i.raycastTarget = false;
            if (tranches) i.type = Image.Type.Sliced;
            return i;
        }

        static void HorsMiseEnPage(RectTransform rt)
        {
            rt.gameObject.AddComponent<LayoutElement>().ignoreLayout = true;
        }

        /// Un panneau : ombre, fond arrondi et liseré (ou contour d'encre et grain en look illustré). Les enfants s'ajoutent dedans.
        RectTransform Panneau(string nom, Transform parent, float rayon, Color fond, bool liseré = true)
        {
            var rt = Noeud(nom, parent);
            var mult = FormesUI.RayonSprite / Mathf.Max(4f, rayon);
            var o = Noeud("Ombre", rt); HorsMiseEnPage(o);
            o.anchorMin = Vector2.zero; o.anchorMax = Vector2.one;
            if (T.illustre)
            {
                // Ombre franche décalée, comme dans une bande dessinée.
                o.offsetMin = new Vector2(-1, -11); o.offsetMax = new Vector2(7, -3);
                Img(o, FormesUI.ArrondiCroche, new Color(0, 0, 0, 0.38f), true).pixelsPerUnitMultiplier = mult;
                var e = Noeud("Encre", rt); HorsMiseEnPage(e);
                e.anchorMin = Vector2.zero; e.anchorMax = Vector2.one; e.offsetMin = new Vector2(-5, -6); e.offsetMax = new Vector2(5, 5);
                Img(e, FormesUI.ArrondiCroche, T.encre, true).pixelsPerUnitMultiplier = mult;
            }
            else
            {
                o.offsetMin = new Vector2(-26, -34); o.offsetMax = new Vector2(26, 18);
                Img(o, FormesUI.Ombre, T.ombre, true).pixelsPerUnitMultiplier = mult;
            }
            var f = Noeud("Fond", rt); HorsMiseEnPage(f);
            f.anchorMin = Vector2.zero; f.anchorMax = Vector2.one; f.offsetMin = f.offsetMax = Vector2.zero;
            var plein = fond; if (T.illustre) plein.a = 1f;
            var i = Img(f, T.illustre ? FormesUI.ArrondiCroche : FormesUI.Arrondi, plein, true);
            i.pixelsPerUnitMultiplier = mult;
            // Un reflet clair en haut donne du volume.
            var masque = f.gameObject.AddComponent<Mask>();
            masque.showMaskGraphic = true;
            var reflet = Noeud("Reflet", f);
            reflet.anchorMin = new Vector2(0f, 0.25f); reflet.anchorMax = Vector2.one; reflet.offsetMin = reflet.offsetMax = Vector2.zero;
            Img(reflet, FormesUI.Reflet, new Color(1, 1, 1, T.illustre ? 0.12f : 0.07f), false);
            if (T.illustre)
            {
                var g = Noeud("Grain", f);
                g.anchorMin = Vector2.zero; g.anchorMax = Vector2.one; g.offsetMin = g.offsetMax = Vector2.zero;
                var ig = Img(g, FormesUI.Grain, new Color(1, 1, 1, 0.05f), false);
                ig.pixelsPerUnitMultiplier = 2f;
                ig.type = Image.Type.Tiled;
            }
            else if (liseré)
            {
                var l = Noeud("Lisere", rt); HorsMiseEnPage(l);
                l.anchorMin = Vector2.zero; l.anchorMax = Vector2.one; l.offsetMin = l.offsetMax = Vector2.zero;
                var c = T.texte; c.a = 0.14f;
                Img(l, FormesUI.Contour, c, true).pixelsPerUnitMultiplier = mult;
            }
            return rt;
        }

        Text Texte(Transform parent, string texte, bool titre, int taille, Color couleur, TextAnchor ancre = TextAnchor.MiddleLeft)
        {
            var rt = Noeud("Texte", parent);
            var t = rt.gameObject.AddComponent<Text>();
            t.font = titre ? T.titre : T.corps;
            t.fontSize = Mathf.RoundToInt(taille * (titre ? T.echelleTitre : T.echelleTexte));
            t.color = couleur; t.alignment = ancre; t.text = texte;
            t.horizontalOverflow = HorizontalWrapMode.Overflow; t.verticalOverflow = VerticalWrapMode.Overflow;
            t.raycastTarget = false;
            var s = rt.gameObject.AddComponent<Shadow>();
            s.effectColor = new Color(0, 0, 0, 0.35f); s.effectDistance = new Vector2(0, -3);
            if (T.illustre && titre)
            {
                s.effectColor = T.encre; s.effectDistance = new Vector2(0, -5);
                Contourner(t, T.encre, 2.5f);
            }
            return t;
        }

        static void Contourner(Text t, Color c, float epaisseur)
        {
            var o = t.gameObject.AddComponent<Outline>();
            o.effectColor = c; o.effectDistance = new Vector2(epaisseur, -epaisseur);
        }

        RectTransform Pastille(Transform parent, string icone, float taille, Color fond, Color couleurIcone, out Image image)
        {
            var rt = Noeud("Pastille", parent);
            var le = rt.gameObject.AddComponent<LayoutElement>();
            le.preferredWidth = le.preferredHeight = taille; le.minWidth = le.minHeight = taille;
            if (T.illustre)
            {
                var e = Noeud("Encre", rt);
                e.anchorMin = Vector2.zero; e.anchorMax = Vector2.one; e.offsetMin = new Vector2(-4, -5); e.offsetMax = new Vector2(4, 4);
                Img(e, FormesUI.Cercle, T.encre, false);
            }
            var disque = Noeud("Disque", rt);
            disque.anchorMin = Vector2.zero; disque.anchorMax = Vector2.one; disque.offsetMin = disque.offsetMax = Vector2.zero;
            image = Img(disque, FormesUI.Cercle, fond, false);
            var ic = Noeud("Icone", rt);
            ic.anchorMin = Vector2.zero; ic.anchorMax = Vector2.one;
            var marge = taille * (T.illustre ? 0.17f : 0.2f);
            ic.offsetMin = new Vector2(marge, marge); ic.offsetMax = new Vector2(-marge, -marge);
            var ii = Img(ic, FormesUI.Icone(icone), couleurIcone, false);
            ii.preserveAspect = true;
            if (T.illustre)
            {
                var o = ic.gameObject.AddComponent<Outline>();
                o.effectColor = T.encre; o.effectDistance = new Vector2(2.5f, -2.5f);
            }
            return rt;
        }

        static HorizontalLayoutGroup Rangee(RectTransform rt, int gauche, int droite, int hautBas, float espace)
        {
            var h = rt.gameObject.AddComponent<HorizontalLayoutGroup>();
            h.padding = new RectOffset(gauche, droite, hautBas, hautBas);
            h.spacing = espace; h.childAlignment = TextAnchor.MiddleLeft;
            h.childControlWidth = h.childControlHeight = true;
            h.childForceExpandWidth = h.childForceExpandHeight = false;
            var f = rt.gameObject.AddComponent<ContentSizeFitter>();
            f.horizontalFit = f.verticalFit = ContentSizeFitter.FitMode.PreferredSize;
            return h;
        }

        // ---------- Animations ----------

        void Animer(float duree, Action<float> pas, Action fin = null, float delai = 0f)
        {
            pas(0f);
            anims.Add(new Anim { duree = Mathf.Max(0.01f, duree), pas = pas, fin = fin, delai = delai });
        }

        static float Rebond(float t) { var s = 1.70158f * 1.4f; t -= 1f; return t * t * ((s + 1f) * t + s) + 1f; }
        static float Doux(float t) { return 1f - Mathf.Pow(1f - t, 3f); }

        void Secousse(RectTransform rt, float force)
        {
            if (rt == null) return;
            Animer(0.35f, t => { if (rt != null) rt.localScale = Vector3.one * (1f + force * Mathf.Sin(t * Mathf.PI) * (1f - t)); });
        }

        void Update()
        {
            var dt = Time.unscaledDeltaTime;
            for (var i = anims.Count - 1; i >= 0; i--)
            {
                var a = anims[i];
                if (a.delai > 0f) { a.delai -= dt; continue; }
                a.t += dt;
                var k = Mathf.Clamp01(a.t / a.duree);
                try { a.pas(k); } catch (Exception) { anims.RemoveAt(i); continue; }
                if (k >= 1f) { anims.RemoveAt(i); if (a.fin != null) a.fin(); }
            }

            foreach (var c in compteurs.Values)
            {
                if (Mathf.Abs(c.affiche - c.cible) < 0.01f) continue;
                c.affiche = Mathf.MoveTowards(c.affiche, c.cible, Mathf.Max(8f, Mathf.Abs(c.cible - c.affiche) * 6f) * dt);
                var n = Mathf.RoundToInt(c.affiche);
                c.valeur.text = c.max >= 0 ? n + "<size=" + Mathf.RoundToInt(c.valeur.fontSize * 0.6f) + "> / " + c.max + "</size>" : n.ToString();
            }
            foreach (var b in barres.Values)
            {
                b.affiche = Mathf.Lerp(b.affiche, b.cible, 1f - Mathf.Exp(-8f * dt));
                b.rempli.anchorMax = new Vector2(Mathf.Max(0.04f, b.affiche), 1f);
            }
            if (chrono != null && chronoSecondes >= 0f && chronoSecondes <= 10f)
                chrono.localScale = Vector3.one * (1f + 0.06f * Mathf.Abs(Mathf.Sin(Time.unscaledTime * 6f)));

            if (NavigxUI.PauseActive && !titreOuvert && !finOuverte && ToucheMenu()) Pause(!pause);
            if (titreOuvert && ToucheValider() && actionTitre != null) actionTitre();
        }

        static bool ToucheMenu()
        {
#if ENABLE_INPUT_SYSTEM
            var k = UnityEngine.InputSystem.Keyboard.current;
            if (k != null && (k.escapeKey.wasPressedThisFrame || k.pKey.wasPressedThisFrame)) return true;
            var g = UnityEngine.InputSystem.Gamepad.current;
            return g != null && g.startButton.wasPressedThisFrame;
#else
            return Input.GetKeyDown(KeyCode.Escape) || Input.GetKeyDown(KeyCode.P);
#endif
        }

        static bool ToucheValider()
        {
#if ENABLE_INPUT_SYSTEM
            var k = UnityEngine.InputSystem.Keyboard.current;
            if (k != null && (k.enterKey.wasPressedThisFrame || k.spaceKey.wasPressedThisFrame)) return true;
            var g = UnityEngine.InputSystem.Gamepad.current;
            return g != null && g.buttonSouth.wasPressedThisFrame;
#else
            return Input.GetKeyDown(KeyCode.Return) || Input.GetKeyDown(KeyCode.Space);
#endif
        }

        // ---------- Le HUD ----------

        public void Compteur(string id, string icone, string libelle, int valeur, int max)
        {
            CompteurUI c;
            if (!compteurs.TryGetValue(id, out c))
            {
                c = new CompteurUI();
                c.rt = Panneau("Compteur " + id, colonneGauche, 40f, T.fond);
                Rangee(c.rt, 12, 30, 10, 14);
                Pastille(c.rt, icone, 60f, T.accent, T.surAccent, out c.pastille);
                var col = Noeud("Colonne", c.rt);
                var v = col.gameObject.AddComponent<VerticalLayoutGroup>();
                v.spacing = 2; v.childControlWidth = v.childControlHeight = true; v.childForceExpandWidth = v.childForceExpandHeight = false;
                Texte(col, (libelle ?? "").ToUpperInvariant(), false, 25, T.texteDoux);
                c.valeur = Texte(col, valeur.ToString(), true, 44, T.texte);
                c.valeur.supportRichText = true;
                c.affiche = valeur - 0.5f; c.cible = valeur; c.max = max;
                compteurs[id] = c;
                Apparaitre(c.rt, new Vector2(-60, 0));
                return;
            }
            var monte = valeur > c.cible;
            var change = valeur != c.cible || max != c.max;
            c.cible = valeur; c.max = max;
            if (change)
            {
                c.affiche += monte ? 0f : -0.001f;
                Secousse(c.rt, monte ? 0.12f : 0.08f);
                var image = c.pastille;
                var depart = monte ? Color.white : T.danger;
                Animer(0.5f, t => { if (image != null) image.color = Color.Lerp(depart, T.accent, Doux(t)); });
            }
        }

        public void Chrono(float secondes)
        {
            if (chrono == null)
            {
                chrono = Panneau("Chrono", colonneDroite, 40f, T.fond);
                Rangee(chrono, 12, 30, 10, 14);
                Pastille(chrono, "horloge", 60f, T.accent, T.surAccent, out chronoPastille);
                chronoTexte = Texte(chrono, "0:00", true, 48, T.texte);
                Apparaitre(chrono, new Vector2(60, 0));
            }
            var avant = chronoSecondes;
            chronoSecondes = Mathf.Max(0f, secondes);
            var s = Mathf.CeilToInt(chronoSecondes);
            chronoTexte.text = (s / 60) + ":" + (s % 60).ToString("00");
            var urgent = chronoSecondes <= 10f;
            chronoTexte.color = urgent ? Color.Lerp(T.danger, Color.white, 0.25f) : T.texte;
            chronoPastille.color = urgent ? T.danger : T.accent;
            if (!urgent) chrono.localScale = Vector3.one;
            if (urgent && Mathf.CeilToInt(avant) != s && s > 0) Secousse(chrono, 0.1f);
        }

        public void Objectif(string texte)
        {
            if (string.IsNullOrEmpty(texte)) { Masquer("objectif"); return; }
            if (objectif == null)
            {
                objectif = Panneau("Objectif", haut, 34f, T.fond);
                Rangee(objectif, 12, 30, 10, 14);
                Image p;
                Pastille(objectif, "drapeau", 50f, T.accent2, T.surAccent, out p);
                objectifTexte = Texte(objectif, texte, false, 30, T.texte);
                Apparaitre(objectif, new Vector2(0, 60));
                return;
            }
            if (objectifTexte.text == texte) return;
            objectifTexte.text = texte;
            Secousse(objectif, 0.1f);
        }

        public void Barre(string id, string libelle, float fraction)
        {
            BarreUI b;
            if (!barres.TryGetValue(id, out b))
            {
                b = new BarreUI();
                b.rt = Panneau("Barre " + id, colonneGauche, 26f, T.fond);
                var v = b.rt.gameObject.AddComponent<VerticalLayoutGroup>();
                v.padding = new RectOffset(22, 22, 12, 16); v.spacing = 8;
                v.childControlWidth = v.childControlHeight = true; v.childForceExpandWidth = true; v.childForceExpandHeight = false;
                var f = b.rt.gameObject.AddComponent<ContentSizeFitter>();
                f.horizontalFit = f.verticalFit = ContentSizeFitter.FitMode.PreferredSize;
                b.texte = Texte(b.rt, (libelle ?? "").ToUpperInvariant(), false, 23, T.texteDoux);
                var piste = Noeud("Piste", b.rt);
                var le = piste.gameObject.AddComponent<LayoutElement>();
                le.preferredWidth = 300; le.preferredHeight = le.minHeight = 20;
                var cp = T.texte; cp.a = 0.12f;
                Img(piste, FormesUI.Arrondi, cp, true).pixelsPerUnitMultiplier = FormesUI.RayonSprite / 10f;
                b.rempli = Noeud("Rempli", piste);
                b.rempli.anchorMin = Vector2.zero; b.rempli.anchorMax = new Vector2(0.04f, 1f); b.rempli.offsetMin = b.rempli.offsetMax = Vector2.zero;
                Img(b.rempli, FormesUI.Arrondi, T.accent, true).pixelsPerUnitMultiplier = FormesUI.RayonSprite / 10f;
                barres[id] = b;
                Apparaitre(b.rt, new Vector2(-60, 0));
            }
            b.cible = Mathf.Clamp01(fraction);
            b.texte.text = (libelle ?? "").ToUpperInvariant();
        }

        public void Aide(string touche, string action)
        {
            if (string.IsNullOrEmpty(action)) { if (aide != null) { Destroy(aide.gameObject); aide = null; } return; }
            if (aide == null)
            {
                aide = Panneau("Aide", hud, 30f, T.fond);
                aide.anchorMin = aide.anchorMax = aide.pivot = new Vector2(0.5f, 0f);
                aide.anchoredPosition = new Vector2(0, 60);
                Rangee(aide, 12, 26, 10, 14);
                var cle = Panneau("Touche", aide, 12f, T.texte, false);
                var le = cle.gameObject.AddComponent<LayoutElement>();
                le.minWidth = 52; le.minHeight = 52;
                Rangee(cle, 14, 14, 4, 0).childAlignment = TextAnchor.MiddleCenter;
                aideTouche = Texte(cle, "", true, 30, T.fond, TextAnchor.MiddleCenter);
                aideTouche.GetComponent<Shadow>().enabled = false;
                aideAction = Texte(aide, "", false, 28, T.texte);
                Apparaitre(aide, new Vector2(0, -40));
            }
            aideTouche.transform.parent.gameObject.SetActive(!string.IsNullOrEmpty(touche));
            aideTouche.text = (touche ?? "").ToUpperInvariant();
            aideAction.text = action;
        }

        public void Masquer(string id)
        {
            CompteurUI c; BarreUI b;
            if (compteurs.TryGetValue(id, out c)) { Destroy(c.rt.gameObject); compteurs.Remove(id); }
            if (barres.TryGetValue(id, out b)) { Destroy(b.rt.gameObject); barres.Remove(id); }
            if (id == "chrono" && chrono != null) { Destroy(chrono.gameObject); chrono = null; chronoSecondes = -1f; }
            if (id == "objectif" && objectif != null) { Destroy(objectif.gameObject); objectif = null; }
            if (id == "aide") Aide(null, null);
        }

        void Apparaitre(RectTransform rt, Vector2 depuis)
        {
            // La position est gérée par la colonne : on anime seulement l'opacité, la taille et une petite rotation.
            var g = rt.gameObject.AddComponent<CanvasGroup>();
            var penche = depuis.x < 0 ? 4f : (depuis.x > 0 ? -4f : 0f);
            var repos = T.illustre ? UnityEngine.Random.Range(-1.4f, 1.4f) : 0f;
            Animer(0.45f, t =>
            {
                if (rt == null) return;
                g.alpha = Doux(t);
                rt.localScale = Vector3.one * Mathf.LerpUnclamped(0.7f, 1f, Rebond(t));
                rt.localEulerAngles = new Vector3(0, 0, Mathf.Lerp(penche, repos, t));
            });
        }

        // ---------- Messages ----------

        public void Annonce(string texte, string couleurHex)
        {
            var c = T.accent;
            if (!string.IsNullOrEmpty(couleurHex)) ColorUtility.TryParseHtmlString(couleurHex, out c);
            var rt = Noeud("Annonce", hud);
            rt.anchorMin = rt.anchorMax = new Vector2(0.5f, 0.62f);
            rt.sizeDelta = new Vector2(1600, 200);
            var t = Texte(rt, texte, true, 112, c, TextAnchor.MiddleCenter);
            ((RectTransform)t.transform).anchorMin = Vector2.zero; ((RectTransform)t.transform).anchorMax = Vector2.one;
            ((RectTransform)t.transform).offsetMin = ((RectTransform)t.transform).offsetMax = Vector2.zero;
            Contourner(t, Color.Lerp(T.fond, Color.black, 0.5f), 5f);
            t.GetComponent<Shadow>().effectDistance = new Vector2(0, -9);
            var g = rt.gameObject.AddComponent<CanvasGroup>();
            Animer(0.4f, k => { rt.localScale = Vector3.one * Mathf.LerpUnclamped(0.3f, 1f, Rebond(k)); rt.localEulerAngles = new Vector3(0, 0, (1f - k) * -8f); g.alpha = Mathf.Clamp01(k * 3f); });
            Animer(0.45f, k =>
            {
                if (rt == null) return;
                g.alpha = 1f - k;
                rt.anchoredPosition = new Vector2(0, 70f * Doux(k));
                rt.localScale = Vector3.one * (1f + 0.1f * k);
            }, () => { if (rt != null) Destroy(rt.gameObject); }, 1.2f);
        }

        public void Notification(string texte, string icone)
        {
            var rt = Panneau("Notification", colonneDroite, 30f, T.fondClair);
            Rangee(rt, 12, 26, 8, 12);
            Image p;
            Pastille(rt, string.IsNullOrEmpty(icone) ? "etoile" : icone, 46f, T.accent2, T.surAccent, out p);
            Texte(rt, texte, false, 26, T.texte);
            var g = rt.gameObject.AddComponent<CanvasGroup>();
            Animer(0.4f, k => { g.alpha = Doux(k); rt.localScale = Vector3.one * Mathf.LerpUnclamped(0.7f, 1f, Rebond(k)); });
            Animer(0.4f, k => { if (rt != null) g.alpha = 1f - k; }, () => { if (rt != null) Destroy(rt.gameObject); }, 2.8f);
        }

        // ---------- Les écrans (titre, pause, fin) ----------

        Action actionTitre;

        void OuvrirMenu()
        {
            if (!MenuOuvert)
            {
                echelleTempsAvant = Time.timeScale;
                curseurAvant = Cursor.lockState; curseurVisibleAvant = Cursor.visible;
            }
            Time.timeScale = 0f;
            Cursor.lockState = CursorLockMode.None; Cursor.visible = true;
        }

        void FermerMenu()
        {
            if (MenuOuvert) return;
            Time.timeScale = echelleTempsAvant <= 0f ? 1f : echelleTempsAvant;
            Cursor.lockState = curseurAvant; Cursor.visible = curseurVisibleAvant;
        }

        RectTransform Ecran(string nom, float opacite)
        {
            var rt = Plein(nom, ecrans);
            var c = Color.Lerp(T.fond, Color.black, 0.35f); c.a = opacite;
            var fond = Img(rt, FormesUI.Degrade, c, false);
            fond.raycastTarget = true; // bloque les clics vers le jeu
            var g = rt.gameObject.AddComponent<CanvasGroup>();
            Animer(0.35f, k => { if (g != null) g.alpha = Doux(k); });
            return rt;
        }

        RectTransform Pile(RectTransform parent, float y)
        {
            var rt = Noeud("Pile", parent);
            rt.anchorMin = rt.anchorMax = rt.pivot = new Vector2(0.5f, 0.5f);
            rt.anchoredPosition = new Vector2(0, y);
            var v = rt.gameObject.AddComponent<VerticalLayoutGroup>();
            v.spacing = 22; v.childAlignment = TextAnchor.MiddleCenter;
            v.childControlWidth = v.childControlHeight = true; v.childForceExpandWidth = v.childForceExpandHeight = false;
            var f = rt.gameObject.AddComponent<ContentSizeFitter>();
            f.horizontalFit = f.verticalFit = ContentSizeFitter.FitMode.PreferredSize;
            return rt;
        }

        Button Bouton(Transform parent, string texte, bool principal, Action clic, float delai)
        {
            var couleur = principal ? T.accent : T.fondClair;
            var rt = Panneau("Bouton " + texte, parent, 22f, couleur, !principal);
            var le = rt.gameObject.AddComponent<LayoutElement>();
            le.minWidth = 420; le.minHeight = 84;
            Rangee(rt, 40, 40, 14, 0).childAlignment = TextAnchor.MiddleCenter;
            Texte(rt, texte.ToUpperInvariant(), true, 40, principal ? T.surAccent : T.texte, TextAnchor.MiddleCenter);
            var fond = rt.Find("Fond").GetComponent<Image>();
            fond.raycastTarget = true;
            var b = rt.gameObject.AddComponent<Button>();
            b.transition = Selectable.Transition.None;
            b.targetGraphic = fond;
            b.onClick.AddListener(() => clic());
            var vivant = rt.gameObject.AddComponent<BoutonVivant>();
            vivant.fond = fond; vivant.couleur = couleur;
            vivant.survol = Color.Lerp(couleur, Color.white, 0.18f); vivant.survol.a = 1f;
            var g = rt.gameObject.AddComponent<CanvasGroup>();
            Animer(0.4f, k => { if (g != null) g.alpha = Doux(k); }, null, delai);
            return b;
        }

        static void Selectionner(Button b)
        {
            if (b != null && EventSystem.current != null) EventSystem.current.SetSelectedGameObject(b.gameObject);
        }

        static bool PeutQuitter { get { return Application.platform != RuntimePlatform.WebGLPlayer; } }

        public void EcranTitre(string titre, string sousTitre, Action jouer)
        {
            OuvrirMenu();
            titreOuvert = true;
            groupeHud.alpha = 0f;
            var ecran = Ecran("Ecran titre", 0.75f);
            var pile = Pile(ecran, 40);
            var t = Texte(pile, titre, true, 150, T.texte, TextAnchor.MiddleCenter);
            Contourner(t, Color.Lerp(T.accent, Color.black, 0.45f), 6f);
            t.GetComponent<Shadow>().effectDistance = new Vector2(0, -12);
            var trt = (RectTransform)t.transform;
            Animer(0.7f, k => { if (trt != null) trt.localScale = Vector3.one * Mathf.LerpUnclamped(0.5f, 1f, Rebond(k)); });
            if (!string.IsNullOrEmpty(sousTitre))
            {
                var s = Texte(pile, sousTitre, false, 36, T.texteDoux, TextAnchor.MiddleCenter);
                var g = s.gameObject.AddComponent<CanvasGroup>();
                Animer(0.5f, k => { if (g != null) g.alpha = k; }, null, 0.3f);
            }
            var espace = Noeud("Espace", pile); espace.gameObject.AddComponent<LayoutElement>().minHeight = 30;
            Action lancer = () =>
            {
                if (!titreOuvert) return;
                titreOuvert = false; actionTitre = null;
                var g = ecran.GetComponent<CanvasGroup>();
                Animer(0.3f, k => { if (g != null) g.alpha = 1f - k; groupeHud.alpha = k; }, () => Destroy(ecran.gameObject));
                FermerMenu();
                if (jouer != null) jouer();
            };
            actionTitre = lancer;
            var b = Bouton(pile, "Jouer", true, lancer, 0.45f);
            if (PeutQuitter) Bouton(pile, "Quitter", false, () => Application.Quit(), 0.55f);
            Selectionner(b);
            // Le titre flotte doucement.
            Animer(100000f, k => { if (trt != null && titreOuvert) trt.localEulerAngles = new Vector3(0, 0, Mathf.Sin(Time.unscaledTime * 1.3f) * 1.2f); });
        }

        public void Pause(bool ouverte)
        {
            if (ouverte == pause) return;
            if (ouverte)
            {
                OuvrirMenu();
                pause = true;
                var ecran = Ecran("Pause", 0.7f);
                ecranPause = ecran.gameObject;
                var panneau = Panneau("Panneau", ecran, 36f, T.fond);
                panneau.anchorMin = panneau.anchorMax = panneau.pivot = new Vector2(0.5f, 0.5f);
                var v = panneau.gameObject.AddComponent<VerticalLayoutGroup>();
                v.padding = new RectOffset(60, 60, 50, 60); v.spacing = 22; v.childAlignment = TextAnchor.MiddleCenter;
                v.childControlWidth = v.childControlHeight = true; v.childForceExpandWidth = v.childForceExpandHeight = false;
                var f = panneau.gameObject.AddComponent<ContentSizeFitter>();
                f.horizontalFit = f.verticalFit = ContentSizeFitter.FitMode.PreferredSize;
                Texte(panneau, "Pause", true, 84, T.texte, TextAnchor.MiddleCenter);
                var espace = Noeud("Espace", panneau); espace.gameObject.AddComponent<LayoutElement>().minHeight = 8;
                var b = Bouton(panneau, "Reprendre", true, () => Pause(false), 0.05f);
                if (recommencer != null) Bouton(panneau, "Recommencer", false, () => { Pause(false); recommencer(); }, 0.1f);
                if (PeutQuitter) Bouton(panneau, "Quitter", false, () => Application.Quit(), 0.15f);
                Animer(0.4f, k => { if (panneau != null) panneau.localScale = Vector3.one * Mathf.LerpUnclamped(0.8f, 1f, Rebond(k)); });
                Selectionner(b);
            }
            else
            {
                pause = false;
                if (ecranPause != null) Destroy(ecranPause);
                FermerMenu();
            }
        }

        public void EcranFin(string titre, string[] lignes, Action rejouer)
        {
            if (pause) Pause(false);
            OuvrirMenu();
            finOuverte = true;
            var ecran = Ecran("Fin", 0.8f);
            var pile = Pile(ecran, 30);
            var t = Texte(pile, titre, true, 130, T.accent, TextAnchor.MiddleCenter);
            Contourner(t, Color.Lerp(T.fond, Color.black, 0.5f), 6f);
            t.GetComponent<Shadow>().effectDistance = new Vector2(0, -10);
            var trt = (RectTransform)t.transform;
            Animer(0.6f, k => { if (trt != null) trt.localScale = Vector3.one * Mathf.LerpUnclamped(0.3f, 1f, Rebond(k)); });
            if (lignes != null && lignes.Length > 0)
            {
                var panneau = Panneau("Resultats", pile, 30f, T.fond);
                var v = panneau.gameObject.AddComponent<VerticalLayoutGroup>();
                v.padding = new RectOffset(60, 60, 30, 34); v.spacing = 10; v.childAlignment = TextAnchor.MiddleCenter;
                v.childControlWidth = v.childControlHeight = true; v.childForceExpandWidth = v.childForceExpandHeight = false;
                for (var i = 0; i < lignes.Length; i++)
                {
                    var l = Texte(panneau, lignes[i], false, 38, T.texte, TextAnchor.MiddleCenter);
                    var g = l.gameObject.AddComponent<CanvasGroup>();
                    var lrt = (RectTransform)l.transform;
                    Animer(0.35f, k => { if (g != null) { g.alpha = k; lrt.localScale = Vector3.one * Mathf.LerpUnclamped(0.6f, 1f, Rebond(k)); } }, null, 0.5f + i * 0.25f);
                }
            }
            var espace = Noeud("Espace", pile); espace.gameObject.AddComponent<LayoutElement>().minHeight = 16;
            var action = rejouer ?? recommencer;
            Button b = null;
            var delai = 0.6f + (lignes != null ? lignes.Length * 0.25f : 0f);
            if (action != null)
                b = Bouton(pile, "Rejouer", true, () =>
                {
                    finOuverte = false;
                    Destroy(ecran.gameObject);
                    FermerMenu();
                    action();
                }, delai);
            if (PeutQuitter) Bouton(pile, "Quitter", action == null, () => Application.Quit(), delai + 0.1f);
            Selectionner(b);
        }
    }
}
`;
