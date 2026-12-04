// Le style visuel du jeu (sa « DA ») : choisi par le créateur pendant la planification, appliqué à tout le jeu.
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
  import: path.join("Assets", "Navigx", "Editor", "NavigxImport.cs"),
  ciel: path.join("Assets", "Navigx", "Shaders", "NavigxCiel.shader"),
};

/** Vérifie un style (palette en couleurs valides, 3 à 8 couleurs). */
export function verifierStyle(brut: unknown): Style {
  // Les vieux styles n'ont pas de charte de proportions.
  const p = Style.safeParse(brut && typeof brut === "object" ? { proportions: null, ...(brut as object) } : brut);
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
  const c = await ecrireSiDifferent(path.join(racine, FICHIERS.import), SCRIPT_IMPORT);
  const d = await ecrireSiDifferent(path.join(racine, FICHIERS.ciel), SHADER_CIEL);
  return a || b || c || d;
}

/** À l'import des modèles : range des normales lissées dans UV4 pour que les contours restent fermés aux arêtes vives. */
export const SCRIPT_IMPORT = `// Ajouté par Navigx : prépare les modèles importés pour le style du jeu. Ne pas modifier.
// Range dans le canal UV4 des normales moyennées par position : le contour reste fermé aux arêtes vives.
using System.Collections.Generic;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;

namespace Navigx.Edition
{
    public class NavigxImport : AssetPostprocessor
    {
        public override uint GetVersion() { return 1; }

        void OnPostprocessModel(GameObject racine)
        {
            foreach (var f in racine.GetComponentsInChildren<MeshFilter>(true)) Lisser(f.sharedMesh);
            foreach (var s in racine.GetComponentsInChildren<SkinnedMeshRenderer>(true)) Lisser(s.sharedMesh);
        }

        static void Lisser(Mesh m)
        {
            if (m == null || m.vertexCount == 0 || m.vertexCount > 200000 || m.HasVertexAttribute(VertexAttribute.TexCoord3)) return;
            var pos = m.vertices;
            var nor = m.normals;
            if (nor == null || nor.Length != pos.Length) return;
            var somme = new Dictionary<Vector3, Vector3>();
            var cles = new Vector3[pos.Length];
            for (var i = 0; i < pos.Length; i++)
            {
                cles[i] = new Vector3(Mathf.Round(pos[i].x * 1000f), Mathf.Round(pos[i].y * 1000f), Mathf.Round(pos[i].z * 1000f));
                Vector3 v;
                somme.TryGetValue(cles[i], out v);
                somme[cles[i]] = v + nor[i];
            }
            var resultat = new List<Vector3>(pos.Length);
            for (var i = 0; i < pos.Length; i++) resultat.Add(somme[cles[i]].normalized);
            m.SetUVs(3, resultat);
        }
    }
}
`;

/** Le ciel : un dégradé (haut, horizon, sol) aux couleurs de l'éclairage du style, avec un halo autour du soleil. */
export const SHADER_CIEL = `// Ajouté par Navigx : le ciel du jeu, aux couleurs du style. Ne pas modifier.
Shader "Navigx/Ciel"
{
    Properties
    {
        _Haut ("Haut du ciel", Color) = (0.45, 0.68, 0.95, 1)
        _Horizon ("Horizon", Color) = (0.82, 0.9, 1, 1)
        _Sol ("Sous l'horizon", Color) = (0.42, 0.42, 0.4, 1)
        _Soleil ("Soleil", Color) = (1, 0.95, 0.85, 1)
        _DirSoleil ("Direction du soleil", Vector) = (0, 0.5, 0.8, 0)
    }
    SubShader
    {
        Tags { "Queue" = "Background" "RenderType" = "Background" "PreviewType" = "Skybox" }
        Cull Off
        ZWrite Off
        Pass
        {
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            half4 _Haut, _Horizon, _Sol, _Soleil;
            float4 _DirSoleil;
            struct Attributes { float4 positionOS : POSITION; };
            struct Varyings { float4 positionCS : SV_POSITION; float3 dir : TEXCOORD0; };
            Varyings vert(Attributes v)
            {
                Varyings o;
                o.positionCS = TransformObjectToHClip(v.positionOS.xyz);
                o.dir = v.positionOS.xyz;
                return o;
            }
            half4 frag(Varyings i) : SV_Target
            {
                float3 d = normalize(i.dir);
                half3 c = d.y > 0 ? lerp(_Horizon.rgb, _Haut.rgb, pow(saturate(d.y), 0.5))
                                  : lerp(_Horizon.rgb, _Sol.rgb, saturate(-d.y * 5));
                float s = saturate(dot(d, normalize(_DirSoleil.xyz)));
                c += _Soleil.rgb * (pow(s, 6) * 0.35 + pow(s, 900) * 1.5);
                return half4(c, 1);
            }
            ENDHLSL
        }
    }
}
`;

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
        _Contour ("Contour (pixels, 0 = aucun)", Float) = 0
        _CouleurContour ("Couleur du contour", Color) = (0.08, 0.06, 0.08, 1)
        _Bord ("Lumière de bord", Range(0, 1)) = 0.15
        _Ombre ("Couleur des ombres", Color) = (0.45, 0.45, 0.6, 1)
        _Cutoff ("Découpe alpha (0 = aucune)", Range(0, 1)) = 0
        _Sommets ("Couleurs des sommets", Float) = 0
        _EmissionMap ("Émission", 2D) = "white" {}
        [HDR] _EmissionColor ("Couleur d'émission", Color) = (0,0,0,1)
        _Cull ("Faces (0 = les deux, 2 = devant)", Float) = 2
        _Spherique ("Feuillage arrondi", Float) = 0
        _CentreFeuillage ("Centre du feuillage (xyz) et force (w)", Vector) = (0,0,0,0)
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
        half _Cutoff;
        half _Sommets;
        half4 _EmissionColor;
        half _Cull;
        half _Spherique;
        float4 _CentreFeuillage;
    CBUFFER_END
    TEXTURE2D(_BaseMap);
    SAMPLER(sampler_BaseMap);

    void Decouper(float2 uv)
    {
        if (_Cutoff > 0) clip(SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, uv).a * _BaseColor.a - _Cutoff);
    }
    ENDHLSL

    SubShader
    {
        Tags { "RenderType" = "Opaque" "RenderPipeline" = "UniversalPipeline" "Queue" = "Geometry" }

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForward" }
            Cull [_Cull]
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile_fog
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            TEXTURE2D(_EmissionMap);
            SAMPLER(sampler_EmissionMap);
            float4 _NavigxPalette[8];
            float _NavigxPaletteN;

            struct Attributes { float4 positionOS : POSITION; float3 normalOS : NORMAL; float2 uv : TEXCOORD0; float4 couleur : COLOR; };
            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
                float3 normalWS : TEXCOORD2;
                half fog : TEXCOORD3;
                half3 couleur : TEXCOORD4;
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
                o.couleur = _Sommets > 0.5 ? v.couleur.rgb : half3(1, 1, 1);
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
                // Seules les couleurs déjà proches d'une couleur de la palette s'en rapprochent :
                // l'écorce ou la pierre ne virent pas au rose ou au mauve.
                half proche = exp(-meilleur * 6.0);
                return lerp(c, saturate(choix * (l0 / l1)), _Unifier * proche);
            }

            half4 frag(Varyings i, bool devant : SV_IsFrontFace) : SV_Target
            {
                Decouper(i.uv);
                half4 tex = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.uv) * _BaseColor;
                half3 albedo = VersPalette(tex.rgb * i.couleur);
                float3 n = normalize(i.normalWS);
                if (!devant) n = -n; // feuilles et herbes vues de dos
                // Feuillage : on éclaire la touffe comme une boule (lumière d'un côté, ombre de l'autre)
                // au lieu de chaque petite carte au hasard. C'est ce qui donne des arbres ronds et lisibles.
                float forceBoule = _Spherique * _CentreFeuillage.w;
                if (forceBoule > 0) n = normalize(lerp(n, normalize(i.positionWS - _CentreFeuillage.xyz), forceBoule));
                Light l = GetMainLight(TransformWorldToShadowCoord(i.positionWS));
                // Lumière du soleil : en paliers nets, mais calculés sur la forme seulement.
                half ndl = saturate(dot(n, l.direction));
                half lumiere = ndl;
                if (_Paliers >= 1)
                {
                    half x = ndl * _Paliers;
                    lumiere = (floor(x) + smoothstep(0.5 - _Douceur, 0.5 + _Douceur, frac(x))) / _Paliers;
                }
                // Ombres portées adoucies à part : sinon les paliers les transforment en grain.
                half portee = smoothstep(0.15, 0.85, l.shadowAttenuation);
                lumiere *= portee;
                half3 ambiant = SampleSH(n);
                // La couleur du soleil teinte moins fort les objets que le ciel : sinon au coucher de soleil
                // les bruns virent au rouge et les verts au kaki.
                half3 soleil = lerp(dot(l.color, half3(0.299, 0.587, 0.114)).xxx, l.color, 0.6);
                half3 eclairage = lerp(_Ombre.rgb, soleil, lumiere) + ambiant * 0.6;
                half3 c = albedo * eclairage;
                float3 vue = normalize(GetWorldSpaceViewDir(i.positionWS));
                c += pow(1 - saturate(dot(n, vue)), 3) * _Bord * l.color * 0.5 * (0.35 + 0.65 * portee);
                c += SAMPLE_TEXTURE2D(_EmissionMap, sampler_EmissionMap, i.uv).rgb * _EmissionColor.rgb;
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

            // TEXCOORD3 : normales lissées préparées par NavigxStyle (sinon les contours se cassent aux arêtes).
            struct Attributes { float4 positionOS : POSITION; float3 normalOS : NORMAL; float3 lisse : TEXCOORD3; };
            struct Varyings { float4 positionCS : SV_POSITION; half fog : TEXCOORD0; };

            Varyings vert(Attributes v)
            {
                Varyings o;
                float3 nOS = dot(v.lisse, v.lisse) > 0.01 ? v.lisse : v.normalOS;
                float4 cs = TransformObjectToHClip(v.positionOS.xyz);
                float3 nCS = mul((float3x3)UNITY_MATRIX_VP, TransformObjectToWorldNormal(nOS));
                float2 dir = nCS.xy;
                float lg = length(dir);
                dir = lg > 0.0001 ? dir / lg : float2(0, 0);
                // Épaisseur en pixels, qui s'amincit au loin (sinon les objets lointains deviennent des taches).
                float px = _Contour * lerp(1.0, 0.35, saturate(cs.w / 45.0));
                cs.xy += dir * px * 2.0 / _ScreenParams.xy * cs.w;
                o.positionCS = cs;
                if (_Contour <= 0) o.positionCS = float4(0, 0, 0, 0);
                o.fog = ComputeFogFactor(cs.z);
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                return half4(MixFog(_CouleurContour.rgb, i.fog), 1);
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }
            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull [_Cull]
            HLSLPROGRAM
            #pragma vertex vertOmbre
            #pragma fragment fragOmbre
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            float3 _LightDirection;
            float3 _LightPosition;
            struct Attributes { float4 positionOS : POSITION; float3 normalOS : NORMAL; float2 uv : TEXCOORD0; };
            struct Varyings { float4 positionCS : SV_POSITION; float2 uv : TEXCOORD0; };
            Varyings vertOmbre(Attributes v)
            {
                Varyings o;
                float3 p = TransformObjectToWorld(v.positionOS.xyz);
                float3 nn = TransformObjectToWorldNormal(v.normalOS);
                #if _CASTING_PUNCTUAL_LIGHT_SHADOW
                    float3 ld = normalize(_LightPosition - p);
                #else
                    float3 ld = _LightDirection;
                #endif
                o.positionCS = TransformWorldToHClip(ApplyShadowBias(p, nn, ld));
                #if UNITY_REVERSED_Z
                    o.positionCS.z = min(o.positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #else
                    o.positionCS.z = max(o.positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #endif
                o.uv = TRANSFORM_TEX(v.uv, _BaseMap);
                return o;
            }
            half4 fragOmbre(Varyings i) : SV_Target { Decouper(i.uv); return 0; }
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode" = "DepthOnly" }
            ZWrite On
            ColorMask R
            Cull [_Cull]
            HLSLPROGRAM
            #pragma vertex vertProf
            #pragma fragment fragProf
            struct Attributes { float4 positionOS : POSITION; float2 uv : TEXCOORD0; };
            struct Varyings { float4 positionCS : SV_POSITION; float2 uv : TEXCOORD0; };
            Varyings vertProf(Attributes v)
            {
                Varyings o;
                o.positionCS = TransformObjectToHClip(v.positionOS.xyz);
                o.uv = TRANSFORM_TEX(v.uv, _BaseMap);
                return o;
            }
            half fragProf(Varyings i) : SV_Target { Decouper(i.uv); return i.positionCS.z; }
            ENDHLSL
        }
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
                var maillage = MaillageDe(r);
                // Les petites choses (herbe, fleurs, cailloux) restent sans contour : sinon elles deviennent des taches noires.
                var petit = r.bounds.size.magnitude < 1.2f;
                var sommets = CouleursUtiles(maillage);
                if (Style.contour && !petit) PreparerNormalesLisses(maillage);
                for (var i = 0; i < mats.Length; i++)
                {
                    if (mats[i] == null || mats[i].shader == stylise) continue;
                    var nouveau = Convertir(mats[i], petit, sommets);
                    if (nouveau != mats[i]) { mats[i] = nouveau; change = true; }
                }
                if (change)
                {
                    r.sharedMaterials = mats;
                    var feuillage = false;
                    foreach (var mat in mats) if (mat != null && mat.HasProperty("_Spherique") && mat.GetFloat("_Spherique") > 0.5f) feuillage = true;
                    if (feuillage)
                    {
                        // Centre de la touffe : un peu au-dessus du centre de l'objet (le tronc tire le centre vers le bas).
                        var b = r.bounds;
                        var centre = b.center + Vector3.up * b.extents.y * 0.3f;
                        var bloc = new MaterialPropertyBlock();
                        r.GetPropertyBlock(bloc);
                        bloc.SetVector("_CentreFeuillage", new Vector4(centre.x, centre.y, centre.z, 0.75f));
                        r.SetPropertyBlock(bloc);
                    }
                }
            }
        }

        static Mesh MaillageDe(Renderer r)
        {
            var peau = r as SkinnedMeshRenderer;
            if (peau != null) return peau.sharedMesh;
            var filtre = r.GetComponent<MeshFilter>();
            return filtre != null ? filtre.sharedMesh : null;
        }

        static readonly HashSet<Mesh> lisses = new HashSet<Mesh>();
        static readonly Dictionary<Mesh, bool> couleursUtiles = new Dictionary<Mesh, bool>();

        // Certains modèles mettent leurs couleurs dans les sommets. On s'en sert seulement si elles sont vraiment là
        // (ni toutes noires, ni toutes blanches), sinon un modèle pourrait virer au noir.
        static bool CouleursUtiles(Mesh m)
        {
            if (m == null) return false;
            bool oui;
            if (couleursUtiles.TryGetValue(m, out oui)) return oui;
            oui = false;
            if (m.isReadable && m.HasVertexAttribute(VertexAttribute.Color))
            {
                var c = m.colors32;
                var pas = Mathf.Max(1, c.Length / 500);
                float min = 1f, max = 0f, total = 0f; var n = 0;
                for (var i = 0; i < c.Length; i += pas)
                {
                    var l = (c[i].r + c[i].g + c[i].b) / 765f;
                    min = Mathf.Min(min, l); max = Mathf.Max(max, l); total += l; n++;
                }
                oui = n > 0 && total / n > 0.08f && (max - min > 0.02f || total / n < 0.97f);
            }
            couleursUtiles[m] = oui;
            return oui;
        }

        // Range dans le canal UV4 des normales moyennées par position : le contour reste fermé aux arêtes vives.
        static void PreparerNormalesLisses(Mesh m)
        {
            if (m == null || lisses.Contains(m)) return;
            lisses.Add(m);
            if (!m.isReadable || m.vertexCount > 60000 || m.HasVertexAttribute(VertexAttribute.TexCoord3)) return;
            var pos = m.vertices;
            var nor = m.normals;
            if (nor == null || nor.Length != pos.Length) return;
            var somme = new Dictionary<Vector3, Vector3>();
            for (var i = 0; i < pos.Length; i++)
            {
                var cle = new Vector3(Mathf.Round(pos[i].x * 1000f), Mathf.Round(pos[i].y * 1000f), Mathf.Round(pos[i].z * 1000f));
                Vector3 v;
                somme.TryGetValue(cle, out v);
                somme[cle] = v + nor[i];
            }
            var resultat = new List<Vector3>(pos.Length);
            for (var i = 0; i < pos.Length; i++)
            {
                var cle = new Vector3(Mathf.Round(pos[i].x * 1000f), Mathf.Round(pos[i].y * 1000f), Mathf.Round(pos[i].z * 1000f));
                resultat.Add(somme[cle].normalized);
            }
            m.SetUVs(3, resultat);
        }

        // Une liste de variantes par combinaison : [sans contour] + [couleurs des sommets].
        static readonly Dictionary<Material, Material>[] variantes =
        {
            new Dictionary<Material, Material>(), new Dictionary<Material, Material>(),
            new Dictionary<Material, Material>(), new Dictionary<Material, Material>(),
        };

        Material Convertir(Material m, bool petit, bool sommets)
        {
            var base_ = ConvertirBase(m);
            if (base_ == m) return m;
            var sansContour = petit || base_.GetFloat("_Cutoff") > 0f || base_.GetFloat("_Cull") < 0.5f;
            if (!sansContour && !sommets) return base_;
            var liste = variantes[(sansContour ? 1 : 0) + (sommets ? 2 : 0)];
            Material v;
            if (liste.TryGetValue(base_, out v) && v != null) return v;
            v = new Material(base_);
            if (sansContour) v.SetFloat("_Contour", 0f);
            if (sommets) v.SetFloat("_Sommets", 1f);
            liste[base_] = v;
            return v;
        }

        Material ConvertirBase(Material m)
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
            // Feuilles et herbes découpées dans une image : on garde la découpe, sinon on voit des carrés.
            var decoupe = (m.HasProperty("_AlphaClip") && m.GetFloat("_AlphaClip") > 0.5f) || m.IsKeywordEnabled("_ALPHATEST_ON")
                || (m.HasProperty("_Mode") && Mathf.Approximately(m.GetFloat("_Mode"), 1f));
            n.SetFloat("_Cutoff", decoupe ? Mathf.Max(0.05f, m.HasProperty("_Cutoff") ? m.GetFloat("_Cutoff") : 0.5f) : 0f);
            if (decoupe) n.renderQueue = (int)RenderQueue.AlphaTest;
            n.SetFloat("_Cull", m.HasProperty("_Cull") ? m.GetFloat("_Cull") : 2f);
            n.SetFloat("_Spherique", decoupe ? 1f : 0f);
            // Ce qui brille (lampes, fenêtres) continue de briller.
            if (m.HasProperty("_EmissionColor") && (m.IsKeywordEnabled("_EMISSION") || m.globalIlluminationFlags == MaterialGlobalIlluminationFlags.RealtimeEmissive))
            {
                n.SetColor("_EmissionColor", m.GetColor("_EmissionColor"));
                if (m.HasProperty("_EmissionMap") && m.GetTexture("_EmissionMap") != null) n.SetTexture("_EmissionMap", m.GetTexture("_EmissionMap"));
            }
            Regler(n);
            convertis[m] = n;
            return n;
        }

        void Regler(Material n)
        {
            var paliers = 0f; var douceur = 0.05f; var niveaux = 0f; var bord = 0.15f;
            switch (Style.rendu)
            {
                case "toon": paliers = 2f; douceur = 0.07f; bord = 0.2f; break;
                case "plat": paliers = 1f; douceur = 0.45f; bord = 0f; break;
                case "retro": paliers = 2f; douceur = 0.01f; niveaux = 6f; bord = 0f; break;
                case "peint": paliers = 2f; douceur = 0.25f; bord = 0.3f; break;
                default: paliers = 0f; bord = 0.25f; break; // doux
            }
            n.SetFloat("_Paliers", paliers);
            n.SetFloat("_Douceur", douceur);
            n.SetFloat("_Niveaux", niveaux);
            n.SetFloat("_Bord", bord);
            n.SetFloat("_Unifier", Mathf.Clamp01(Style.unifier));
            n.SetFloat("_Contour", Style.contour ? 1.6f : 0f); // en pixels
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
                case "soir": hauteur = 12f; direction = 250f; intensite = 0.95f; lumiere = new Color(1f, 0.72f, 0.5f); ciel = new Color(0.35f, 0.38f, 0.65f); horizon = new Color(1f, 0.55f, 0.4f); sol = new Color(0.3f, 0.25f, 0.3f); break;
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
            RenderSettings.fogStartDistance = Style.eclairage == "interieur" ? 60f : 55f;
            RenderSettings.fogEndDistance = Style.eclairage == "interieur" ? 220f : 240f;
            // Un vrai ciel en dégradé (haut, horizon, sol), au lieu d'un fond d'une seule couleur.
            var cielShader = Shader.Find("Navigx/Ciel");
            if (cielShader != null)
            {
                var m = new Material(cielShader);
                m.SetColor("_Haut", ciel);
                m.SetColor("_Horizon", horizon);
                m.SetColor("_Sol", sol);
                m.SetColor("_Soleil", lumiere);
                m.SetVector("_DirSoleil", -soleil.transform.forward);
                RenderSettings.skybox = m;
                cielDegrade = true;
            }
            couleurCiel = horizon;
        }

        Color couleurCiel = new Color(0.8f, 0.88f, 1f);
        bool cielDegrade;

        void ReglerCamera(Camera cam)
        {
            derniereCamera = cam;
            cam.clearFlags = cielDegrade ? CameraClearFlags.Skybox : CameraClearFlags.SolidColor;
            cam.backgroundColor = couleurCiel;
            var donnees = cam.GetUniversalAdditionalCameraData();
            if (donnees != null)
            {
                donnees.renderPostProcessing = true;
                // Bords lisses (contours et feuilles en escalier sinon).
                donnees.antialiasing = AntialiasingMode.SubpixelMorphologicalAntiAliasing;
                donnees.antialiasingQuality = AntialiasingQuality.High;
            }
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
