// Le style visuel du jeu (sa « DA ») : choisi par l'ado pendant la planification, appliqué à tout le jeu.
// Navigx dépose dans le projet :
// - NavigxStyle.json : le style (palette, rendu, éclairage, contour) ;
// - NavigxStylise.shader : une façon de peindre qui unifie tous les modèles (ombres en aplats ou douces,
//   couleurs ramenées vers la palette, contour, lumière de bord) ;
// - NavigxStyle.cs : applique tout ça tout seul au lancement (matériaux, lumière, ciel, brouillard,
//   effets de caméra), même sur les objets créés plus tard par le jeu.
// Le rendu « realiste » garde les matériaux d'origine et change seulement l'ambiance.
import { mkdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { Style } from "../../cerveau/fiche.js";
import { ErreurOutil } from "./outils.js";

const FICHIERS = {
  json: path.join("Assets", "Navigx", "Resources", "NavigxStyle.json"),
  shader: path.join("Assets", "Navigx", "Shaders", "NavigxStylise.shader"),
  script: path.join("Assets", "Navigx", "Runtime", "NavigxStyle.cs"),
};

/** Vérifie un style (palette en couleurs valides, 3 à 8 couleurs). */
export function verifierStyle(brut: unknown): Style {
  const p = Style.safeParse(brut);
  if (!p.success) throw new ErreurOutil(`Style invalide : ${p.error.issues.map((i) => `${i.path.join(".")} : ${i.message}`).join(" ; ")}`);
  const s = p.data;
  const palette = s.palette.filter((c) => /^#[0-9a-fA-F]{6}$/.test(c));
  if (palette.length < 3) throw new ErreurOutil("La palette doit avoir au moins 3 couleurs en #RRGGBB.");
  return { ...s, palette: palette.slice(0, 8), unifier: Math.min(1, Math.max(0, s.unifier)) };
}

async function ecrireSiDifferent(fichier: string, contenu: string): Promise<boolean> {
  const actuel = await readFile(fichier, "utf8").catch(() => null);
  if (actuel === contenu) return false;
  await mkdir(path.dirname(fichier), { recursive: true });
  await writeFile(fichier, contenu, "utf8");
  return true;
}

/** Le rendu du style déjà dans le projet, s'il y en a un. */
export async function renduDuProjet(racine: string): Promise<string | null> {
  try {
    const s = JSON.parse(await readFile(path.join(racine, FICHIERS.json), "utf8"));
    return typeof s.rendu === "string" ? s.rendu : null;
  } catch {
    return null;
  }
}

/** Dépose le style et son code. Renvoie vrai si du code a changé (il faut alors recompiler). */
export async function deposerStyle(racine: string, style: Style): Promise<boolean> {
  await ecrireSiDifferent(path.join(racine, FICHIERS.json), JSON.stringify(style, null, 2));
  const a = await ecrireSiDifferent(path.join(racine, FICHIERS.shader), SHADER_STYLISE);
  const b = await ecrireSiDifferent(path.join(racine, FICHIERS.script), SCRIPT_STYLE);
  return a || b;
}

export const SHADER_STYLISE = `// Ajouté par Navigx : peint tous les modèles du jeu dans le même style. Ne pas modifier.
Shader "Navigx/Stylise"
{
    Properties
    {
        [MainTexture] _BaseMap ("Texture", 2D) = "white" {}
        [MainColor] _BaseColor ("Couleur", Color) = (1,1,1,1)
        _Paliers ("Paliers d'ombre (0 = doux)", Float) = 0
        _Douceur ("Douceur des bords d'ombre", Range(0.001, 0.5)) = 0.05
        _Unifier ("Ramener vers la palette", Range(0, 1)) = 0
        _Niveaux ("Niveaux de couleur (0 = tous)", Float) = 0
        _Contour ("Contour (mètres)", Float) = 0
        _CouleurContour ("Couleur du contour", Color) = (0.08, 0.06, 0.08, 1)
        _Bord ("Lumière de bord", Range(0, 1)) = 0.15
        _Ombre ("Couleur des ombres", Color) = (0.45, 0.45, 0.6, 1)
    }

    HLSLINCLUDE
    #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
    CBUFFER_START(UnityPerMaterial)
        float4 _BaseMap_ST;
        half4 _BaseColor;
        half _Paliers;
        half _Douceur;
        half _Unifier;
        half _Niveaux;
        half _Contour;
        half4 _CouleurContour;
        half _Bord;
        half4 _Ombre;
    CBUFFER_END
    ENDHLSL

    SubShader
    {
        Tags { "RenderType" = "Opaque" "RenderPipeline" = "UniversalPipeline" "Queue" = "Geometry" }

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForward" }
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile_fog
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);
            float4 _NavigxPalette[8];
            float _NavigxPaletteN;

            struct Attributes { float4 positionOS : POSITION; float3 normalOS : NORMAL; float2 uv : TEXCOORD0; };
            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
                float3 normalWS : TEXCOORD2;
                half fog : TEXCOORD3;
            };

            Varyings vert(Attributes v)
            {
                Varyings o;
                VertexPositionInputs p = GetVertexPositionInputs(v.positionOS.xyz);
                o.positionCS = p.positionCS;
                o.positionWS = p.positionWS;
                o.normalWS = TransformObjectToWorldNormal(v.normalOS);
                o.uv = TRANSFORM_TEX(v.uv, _BaseMap);
                o.fog = ComputeFogFactor(p.positionCS.z);
                return o;
            }

            // Garde la clarté de la couleur, mais prend la teinte de la couleur la plus proche de la palette.
            half3 VersPalette(half3 c)
            {
                if (_NavigxPaletteN < 1 || _Unifier <= 0) return c;
                half meilleur = 100000;
                half3 choix = c;
                [unroll] for (int i = 0; i < 8; i++)
                {
                    if (i < (int)_NavigxPaletteN)
                    {
                        half3 p = _NavigxPalette[i].rgb;
                        half d = dot(c - p, c - p);
                        if (d < meilleur) { meilleur = d; choix = p; }
                    }
                }
                half l0 = dot(c, half3(0.299, 0.587, 0.114));
                half l1 = max(dot(choix, half3(0.299, 0.587, 0.114)), 0.001);
                return lerp(c, saturate(choix * (l0 / l1)), _Unifier);
            }

            half4 frag(Varyings i) : SV_Target
            {
                half4 tex = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.uv) * _BaseColor;
                half3 albedo = VersPalette(tex.rgb);
                float3 n = normalize(i.normalWS);
                Light l = GetMainLight(TransformWorldToShadowCoord(i.positionWS));
                half ndl = saturate(dot(n, l.direction)) * l.shadowAttenuation;
                half lumiere = ndl;
                if (_Paliers >= 1)
                {
                    half x = ndl * _Paliers;
                    lumiere = (floor(x) + smoothstep(0.5 - _Douceur, 0.5 + _Douceur, frac(x))) / _Paliers;
                }
                half3 ambiant = SampleSH(n);
                half3 eclairage = lerp(_Ombre.rgb, l.color, lumiere) + ambiant * 0.35;
                half3 c = albedo * eclairage;
                float3 vue = normalize(GetWorldSpaceViewDir(i.positionWS));
                c += pow(1 - saturate(dot(n, vue)), 3) * _Bord * l.color * 0.5;
                if (_Niveaux >= 2) c = floor(c * _Niveaux + 0.5) / _Niveaux;
                c = MixFog(c, i.fog);
                return half4(c, 1);
            }
            ENDHLSL
        }

        Pass
        {
            Name "Contour"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Cull Front
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fog

            struct Attributes { float4 positionOS : POSITION; float3 normalOS : NORMAL; };
            struct Varyings { float4 positionCS : SV_POSITION; half fog : TEXCOORD0; };

            Varyings vert(Attributes v)
            {
                Varyings o;
                float3 positionWS = TransformObjectToWorld(v.positionOS.xyz);
                float3 normalWS = normalize(TransformObjectToWorldNormal(v.normalOS));
                o.positionCS = TransformWorldToHClip(positionWS + normalWS * _Contour);
                // Sans contour : triangles plats, rien n'est dessiné.
                if (_Contour <= 0) o.positionCS = float4(0, 0, 0, 0);
                o.fog = ComputeFogFactor(o.positionCS.z);
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                return half4(MixFog(_CouleurContour.rgb, i.fog), 1);
            }
            ENDHLSL
        }

        UsePass "Universal Render Pipeline/Lit/ShadowCaster"
        UsePass "Universal Render Pipeline/Lit/DepthOnly"
    }
    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}
`;

export const SCRIPT_STYLE = `// Ajouté par Navigx : applique le style du jeu (Resources/NavigxStyle.json) à tout ce qui s'affiche.
// Ne pas modifier : Navigx le remplace au besoin. Pour changer le style, change NavigxStyle.json.
using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace Navigx
{
    [Serializable]
    public class StyleJeu
    {
        public string direction;
        public string rendu = "doux";
        public string[] palette;
        public string eclairage = "jour";
        public bool contour;
        public float unifier = 0.4f;
    }

    public class NavigxStyle : MonoBehaviour
    {
        public static StyleJeu Style { get; private set; }
        public static Color[] Palette { get; private set; } = new Color[0];
        static readonly Dictionary<Material, Material> convertis = new Dictionary<Material, Material>();
        Shader stylise;
        float prochain;
        Camera derniereCamera;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        static void Demarrer()
        {
            var texte = Resources.Load<TextAsset>("NavigxStyle");
            if (texte == null) return;
            Style = JsonUtility.FromJson<StyleJeu>(texte.text);
            var go = new GameObject("Navigx_Style");
            DontDestroyOnLoad(go);
            go.AddComponent<NavigxStyle>();
        }

        /// Une couleur de la palette du jeu (pour les objets et l'interface créés par code).
        public static Color Couleur(int i)
        {
            if (Palette.Length == 0) return Color.gray;
            return Palette[Mathf.Abs(i) % Palette.Length];
        }

        void Start()
        {
            var liste = new List<Color>();
            if (Style.palette != null)
                foreach (var h in Style.palette)
                {
                    Color c;
                    if (ColorUtility.TryParseHtmlString(h, out c)) liste.Add(c);
                }
            Palette = liste.ToArray();
            var vecteurs = new Vector4[8];
            for (var i = 0; i < 8; i++) vecteurs[i] = i < Palette.Length ? (Vector4)Palette[i].linear : Vector4.zero;
            Shader.SetGlobalVectorArray("_NavigxPalette", vecteurs);
            Shader.SetGlobalFloat("_NavigxPaletteN", Mathf.Min(8, Palette.Length));

            stylise = Shader.Find("Navigx/Stylise");
            if (stylise != null && !stylise.isSupported) stylise = null;
            Ambiance();
            EffetsDeCamera();
            Appliquer();
        }

        void Update()
        {
            if (Time.unscaledTime < prochain) return;
            prochain = Time.unscaledTime + 0.5f;
            Appliquer();
            if (Camera.main != null && Camera.main != derniereCamera) ReglerCamera(Camera.main);
        }

        // ---------- Les matériaux ----------

        void Appliquer()
        {
            if (stylise == null || Style.rendu == "realiste") return;
            foreach (var r in FindObjectsByType<Renderer>())
            {
                if (r is ParticleSystemRenderer || r is LineRenderer || r is TrailRenderer || r is SpriteRenderer) continue;
                var mats = r.sharedMaterials;
                var change = false;
                for (var i = 0; i < mats.Length; i++)
                {
                    if (mats[i] == null || mats[i].shader == stylise) continue;
                    var nouveau = Convertir(mats[i]);
                    if (nouveau != mats[i]) { mats[i] = nouveau; change = true; }
                }
                if (change) r.sharedMaterials = mats;
            }
        }

        Material Convertir(Material m)
        {
            Material deja;
            if (convertis.TryGetValue(m, out deja) && deja != null) return deja;
            var nom = m.shader != null ? m.shader.name : "";
            // On ne touche qu'aux matériaux ordinaires (pas l'eau, le texte, les effets spéciaux…).
            var ordinaire = nom.StartsWith("Universal Render Pipeline/Lit") || nom.StartsWith("Universal Render Pipeline/Simple Lit")
                || nom.StartsWith("Universal Render Pipeline/Unlit") || nom.StartsWith("Universal Render Pipeline/Baked Lit")
                || nom == "Standard" || nom.StartsWith("Legacy Shaders/Diffuse") || nom == "Unlit/Color" || nom == "Unlit/Texture";
            if (!ordinaire) { convertis[m] = m; return m; }
            if (m.HasProperty("_Surface") && m.GetFloat("_Surface") > 0.5f) { convertis[m] = m; return m; } // transparent

            var n = new Material(stylise);
            n.name = m.name + " (Navigx)";
            var cleTexture = m.HasProperty("_BaseMap") ? "_BaseMap" : (m.HasProperty("_MainTex") ? "_MainTex" : null);
            if (cleTexture != null && m.GetTexture(cleTexture) != null)
            {
                n.SetTexture("_BaseMap", m.GetTexture(cleTexture));
                n.SetTextureScale("_BaseMap", m.GetTextureScale(cleTexture));
                n.SetTextureOffset("_BaseMap", m.GetTextureOffset(cleTexture));
            }
            var couleur = m.HasProperty("_BaseColor") ? m.GetColor("_BaseColor") : (m.HasProperty("_Color") ? m.GetColor("_Color") : Color.white);
            n.SetColor("_BaseColor", couleur);
            Regler(n);
            convertis[m] = n;
            return n;
        }

        void Regler(Material n)
        {
            var paliers = 0f; var douceur = 0.05f; var niveaux = 0f; var bord = 0.15f;
            switch (Style.rendu)
            {
                case "toon": paliers = 2f; douceur = 0.02f; bord = 0.2f; break;
                case "plat": paliers = 1f; douceur = 0.45f; bord = 0f; break;
                case "retro": paliers = 2f; douceur = 0.01f; niveaux = 6f; bord = 0f; break;
                default: paliers = 0f; bord = 0.25f; break; // doux
            }
            n.SetFloat("_Paliers", paliers);
            n.SetFloat("_Douceur", douceur);
            n.SetFloat("_Niveaux", niveaux);
            n.SetFloat("_Bord", bord);
            n.SetFloat("_Unifier", Mathf.Clamp01(Style.unifier));
            n.SetFloat("_Contour", Style.contour ? 0.03f : 0f);
            n.SetColor("_Ombre", CouleurOmbre());
            var foncee = Palette.Length > 0 ? Palette[0] : Color.black;
            for (var i = 1; i < Palette.Length; i++) if (Palette[i].grayscale < foncee.grayscale) foncee = Palette[i];
            n.SetColor("_CouleurContour", Color.Lerp(foncee, Color.black, 0.6f));
        }

        Color CouleurOmbre()
        {
            switch (Style.eclairage)
            {
                case "matin": return new Color(0.55f, 0.5f, 0.65f);
                case "soir": return new Color(0.45f, 0.35f, 0.55f);
                case "nuit": return new Color(0.12f, 0.14f, 0.25f);
                case "interieur": return new Color(0.4f, 0.35f, 0.35f);
                default: return Style.rendu == "plat" ? new Color(0.75f, 0.75f, 0.8f) : new Color(0.5f, 0.52f, 0.62f);
            }
        }

        // ---------- La lumière, le ciel, le brouillard ----------

        void Ambiance()
        {
            Light soleil = RenderSettings.sun;
            if (soleil == null)
                foreach (var l in FindObjectsByType<Light>())
                    if (l.type == LightType.Directional) { soleil = l; break; }
            if (soleil == null)
            {
                soleil = new GameObject("Soleil").AddComponent<Light>();
                soleil.type = LightType.Directional;
            }
            soleil.shadows = LightShadows.Soft;

            float hauteur, direction, intensite;
            Color lumiere, ciel, horizon, sol;
            switch (Style.eclairage)
            {
                case "matin": hauteur = 22f; direction = 60f; intensite = 1f; lumiere = new Color(1f, 0.86f, 0.75f); ciel = new Color(0.6f, 0.75f, 0.95f); horizon = new Color(1f, 0.82f, 0.72f); sol = new Color(0.4f, 0.38f, 0.42f); break;
                case "soir": hauteur = 12f; direction = 250f; intensite = 0.95f; lumiere = new Color(1f, 0.62f, 0.38f); ciel = new Color(0.35f, 0.38f, 0.65f); horizon = new Color(1f, 0.55f, 0.4f); sol = new Color(0.3f, 0.25f, 0.3f); break;
                case "nuit": hauteur = 40f; direction = 200f; intensite = 0.35f; lumiere = new Color(0.6f, 0.7f, 1f); ciel = new Color(0.04f, 0.06f, 0.14f); horizon = new Color(0.1f, 0.12f, 0.25f); sol = new Color(0.03f, 0.03f, 0.06f); break;
                case "interieur": hauteur = 70f; direction = 30f; intensite = 0.85f; lumiere = new Color(1f, 0.9f, 0.78f); ciel = new Color(0.35f, 0.3f, 0.28f); horizon = new Color(0.45f, 0.4f, 0.35f); sol = new Color(0.25f, 0.22f, 0.2f); break;
                default: hauteur = 50f; direction = 35f; intensite = 1.1f; lumiere = new Color(1f, 0.96f, 0.9f); ciel = new Color(0.45f, 0.68f, 0.95f); horizon = new Color(0.82f, 0.9f, 1f); sol = new Color(0.42f, 0.42f, 0.4f); break;
            }
            // Un soupçon de la palette dans le ciel, pour que tout aille ensemble.
            if (Palette.Length > 0)
            {
                ciel = Color.Lerp(ciel, Palette[Palette.Length - 1], 0.12f);
                horizon = Color.Lerp(horizon, Palette[0], 0.08f);
            }
            soleil.transform.rotation = Quaternion.Euler(hauteur, direction, 0f);
            soleil.color = lumiere;
            soleil.intensity = intensite;
            RenderSettings.sun = soleil;

            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = ciel;
            RenderSettings.ambientEquatorColor = horizon;
            RenderSettings.ambientGroundColor = sol;

            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.Linear;
            RenderSettings.fogColor = horizon;
            RenderSettings.fogStartDistance = Style.eclairage == "interieur" ? 60f : 35f;
            RenderSettings.fogEndDistance = Style.eclairage == "interieur" ? 200f : 140f;
            couleurCiel = horizon;
        }

        Color couleurCiel = new Color(0.8f, 0.88f, 1f);

        void ReglerCamera(Camera cam)
        {
            derniereCamera = cam;
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = couleurCiel;
            var donnees = cam.GetUniversalAdditionalCameraData();
            if (donnees != null) donnees.renderPostProcessing = true;
        }

        void EffetsDeCamera()
        {
            if (Camera.main != null) ReglerCamera(Camera.main);
            var volume = gameObject.AddComponent<Volume>();
            volume.isGlobal = true;
            volume.priority = 10f;
            var profil = ScriptableObject.CreateInstance<VolumeProfile>();
            var tons = profil.Add<Tonemapping>(true);
            tons.mode.Override(TonemappingMode.Neutral);
            var lueur = profil.Add<Bloom>(true);
            lueur.threshold.Override(0.95f);
            lueur.intensity.Override(Style.eclairage == "nuit" ? 0.8f : 0.35f);
            var couleurs = profil.Add<ColorAdjustments>(true);
            couleurs.saturation.Override(Style.rendu == "realiste" ? 0f : (Style.rendu == "retro" ? 5f : 12f));
            couleurs.contrast.Override(Style.rendu == "toon" ? 12f : 6f);
            var coins = profil.Add<Vignette>(true);
            coins.intensity.Override(Style.eclairage == "nuit" ? 0.35f : 0.22f);
            coins.smoothness.Override(0.4f);
            volume.sharedProfile = profil;
        }
    }
}
`;
