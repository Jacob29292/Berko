// Matiere peinte (portee de Godot, navire/peint.gdshader) : tuile (UV0), teinte (couleur de sommet), lumiere cuite (UV1), relief.
Shader "Carte/Peint" {
 Properties { _Tuile("Tuile",2D)="white"{} _Lumiere("Lumiere",2D)="gray"{} [Normal]_Relief("Relief",2D)="bump"{} _AvecLumiere("avec lumiere",Float)=0 _AvecRelief("avec relief",Float)=0 _Vitre("vitre",Float)=0 _Coupe("decoupe",Float)=0 }
 SubShader { Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry"}
  HLSLINCLUDE
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
  CBUFFER_START(UnityPerMaterial)
  float _AvecLumiere,_AvecRelief,_Vitre,_Coupe;
  CBUFFER_END
  TEXTURE2D(_Tuile);SAMPLER(sampler_Tuile);TEXTURE2D(_Lumiere);SAMPLER(sampler_Lumiere);TEXTURE2D(_Relief);SAMPLER(sampler_Relief);
  ENDHLSL
  Pass { Name "Avant" Tags{"LightMode"="UniversalForward"} Cull Back
   HLSLPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
   #pragma multi_compile _ _SHADOWS_SOFT
   #pragma multi_compile _ _SCREEN_SPACE_OCCLUSION
   #pragma multi_compile_fog
   struct A{float4 p:POSITION;float3 n:NORMAL;float4 t:TANGENT;float2 u0:TEXCOORD0;float2 u1:TEXCOORD1;float4 c:COLOR;};
   struct V{float4 pos:SV_POSITION;float2 u0:TEXCOORD0;float2 u1:TEXCOORD1;float3 w:TEXCOORD2;float3 n:TEXCOORD3;float4 t:TEXCOORD4;float4 c:COLOR;float f:TEXCOORD5;};
   V vert(A i){V o;o.w=TransformObjectToWorld(i.p.xyz);o.pos=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);o.t=float4(TransformObjectToWorldDir(i.t.xyz),i.t.w);o.u0=i.u0;o.u1=i.u1;o.c=i.c;o.f=ComputeFogFactor(o.pos.z);return o;}
   half4 frag(V i):SV_Target{
    float4 tx=SAMPLE_TEXTURE2D(_Tuile,sampler_Tuile,i.u0); if(_Coupe>0.5) clip(tx.a-0.5);
    float3 c=tx.rgb*i.c.rgb*1.087;
    if(_AvecLumiere>0.5) c*=SAMPLE_TEXTURE2D_BIAS(_Lumiere,sampler_Lumiere,i.u1,-2.0).rgb*2.0;
    float3 n=normalize(i.n);
    if(_AvecRelief>0.5){float3 m=UnpackNormal(SAMPLE_TEXTURE2D(_Relief,sampler_Relief,i.u0));float3 b=cross(n,i.t.xyz)*i.t.w;n=normalize(m.x*i.t.xyz+m.y*b+m.z*n);}
    float3 v=normalize(GetWorldSpaceViewDir(i.w));
    Light l=GetMainLight(TransformWorldToShadowCoord(i.w));
    float w=smoothstep(-0.12,0.72,dot(n,l.direction))*l.shadowAttenuation;
    float bord=pow(1-saturate(dot(n,v)),4);
    float3 lum=l.color*(w+bord*w*0.55)+float3(0.50,0.60,0.95)*0.26*(1-w);
    float ao=1;
    #if defined(_SCREEN_SPACE_OCCLUSION)
    ao=SampleAmbientOcclusion(GetNormalizedScreenSpaceUV(i.pos));
    #endif
    lum+=SampleSH(n)*ao;
    float3 r=MixFog(c*lum,i.f);
    return half4(r,1);}
   ENDHLSL }
  Pass { Name "ShadowCaster" Tags{"LightMode"="ShadowCaster"} ZWrite On ColorMask 0
   HLSLPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"
   float3 _LightDirection;
   struct A{float4 p:POSITION;float3 n:NORMAL;float2 u:TEXCOORD0;};struct V{float4 pos:SV_POSITION;float2 u:TEXCOORD0;};
   V vert(A i){V o;float3 w=TransformObjectToWorld(i.p.xyz);o.pos=TransformWorldToHClip(ApplyShadowBias(w,TransformObjectToWorldNormal(i.n),_LightDirection));o.pos=ApplyShadowClamping(o.pos);o.u=i.u;return o;}
   half4 frag(V i):SV_Target{if(_Coupe>0.5)clip(SAMPLE_TEXTURE2D(_Tuile,sampler_Tuile,i.u).a-0.5);return 0;}
   ENDHLSL }
  Pass { Name "DepthNormals" Tags{"LightMode"="DepthNormals"} ZWrite On
   HLSLPROGRAM
   #pragma vertex vert
   #pragma fragment frag
   struct A{float4 p:POSITION;float3 n:NORMAL;};struct V{float4 pos:SV_POSITION;float3 n:TEXCOORD0;};
   V vert(A i){V o;o.pos=TransformObjectToHClip(i.p.xyz);o.n=TransformObjectToWorldNormal(i.n);return o;}
   half4 frag(V i):SV_Target{return half4(normalize(i.n),0);}
   ENDHLSL }
 } }
