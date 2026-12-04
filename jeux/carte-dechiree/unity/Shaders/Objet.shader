// Modeles Blender : tuile (UV0) x teinte (sommets) x peinture cuite (UV1) + relief. Ecrit pour Unity.
Shader "Ile/Objet" { Properties { _Tuile("Tuile",2D)="white"{} _Cuite("Peinture cuite",2D)="gray"{} [Normal]_Relief("Relief",2D)="bump"{} _ACuite("cuite",Float)=0 _ARelief("relief",Float)=0 _Vitre("vitre",Float)=0 _Coupe("decoupe",Float)=0 _Appareil("appareil",Float)=0 }
 SubShader { Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
 HLSLINCLUDE
 #include "Base.hlsl"
 CBUFFER_START(UnityPerMaterial)
 float _ACuite,_ARelief,_Vitre,_Coupe,_Appareil;
 CBUFFER_END
 TEXTURE2D(_Tuile);SAMPLER(sampler_Tuile);TEXTURE2D(_Cuite);SAMPLER(sampler_Cuite);TEXTURE2D(_Relief);SAMPLER(sampler_Relief);
 ENDHLSL
 Pass { Tags{"LightMode"="UniversalForward"} Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
  #pragma multi_compile _ _SHADOWS_SOFT
  #pragma multi_compile _ _SCREEN_SPACE_OCCLUSION
  #pragma multi_compile_fog
  #pragma multi_compile _ _ADDITIONAL_LIGHTS
  #pragma multi_compile _ _FORWARD_PLUS _CLUSTER_LIGHT_LOOP
  struct A{float4 p:POSITION;float3 n:NORMAL;float4 t:TANGENT;float2 a:TEXCOORD0;float2 b:TEXCOORD1;float4 c:COLOR;};
  struct V{float4 pos:SV_POSITION;float2 a:TEXCOORD0;float2 b:TEXCOORD1;float3 w:TEXCOORD2;float3 n:TEXCOORD3;float4 t:TEXCOORD4;float4 c:COLOR;float f:TEXCOORD5;};
  V vert(A i){V o;o.w=TransformObjectToWorld(i.p.xyz);o.pos=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);o.t=float4(TransformObjectToWorldDir(i.t.xyz),i.t.w);o.a=i.a;o.b=i.b;o.c=i.c;o.f=ComputeFogFactor(o.pos.z);return o;}
  half4 frag(V i,FRONT_FACE_TYPE ff:FRONT_FACE_SEMANTIC):SV_Target{ float4 tx=SAMPLE_TEXTURE2D(_Tuile,sampler_Tuile,i.a); float3 tf=SAMPLE_TEXTURE2D_BIAS(_Tuile,sampler_Tuile,i.a,4.5).rgb; if(_Coupe>.5)clip(tx.a-.5);
   float3 c=lerp(lerp(tf,tx.rgb,.42),tx.rgb,_Toon)*i.c.rgb; { float lo=dot(c,float3(.3,.59,.11)); c=lerp(lerp(lo.xxx,c,.76),c,_Toon); } if(_ACuite>.5)c*=SAMPLE_TEXTURE2D_BIAS(_Cuite,sampler_Cuite,i.b,-1.5).rgb*2;
   float3 n=normalize(i.n); if(_ARelief>.5){float3 m=UnpackNormal(SAMPLE_TEXTURE2D(_Relief,sampler_Relief,i.a));m.xy*=lerp(.55,1,_Toon); n=normalize(m.x*i.t.xyz+m.y*cross(n,i.t.xyz)*i.t.w+m.z*n);}
   if(!IS_FRONT_VFACE(ff,true,false))n=-n;
   if(_Vitre>.5){ float3 v=normalize(GetWorldSpaceViewDir(i.w)); float3 r=reflect(-v,n); float fr=pow(1-saturate(dot(n,v)),3); float3 ci=lerp(float3(.55,.70,.85),float3(.12,.30,.62),saturate(r.y)); return half4(MixFog(lerp(c*.55,ci,.25+.6*fr),i.f),1);}
   return half4(Peindre(c,n,i.w,i.pos,i.f,.08),1); }
  ENDHLSL }
 Pass { Name "ShadowCaster" Tags{"LightMode"="ShadowCaster"} ColorMask 0 Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"
  float3 _LightDirection; struct V{float4 pos:SV_POSITION;float2 a:TEXCOORD0;};
  V vert(float4 p:POSITION,float3 n:NORMAL,float2 a:TEXCOORD0){V o;o.pos=ApplyShadowClamping(TransformWorldToHClip(ApplyShadowBias(TransformObjectToWorld(p.xyz),TransformObjectToWorldNormal(n),_LightDirection)));o.a=a;return o;}
  half4 frag(V i):SV_Target{if(_Coupe>.5)clip(SAMPLE_TEXTURE2D(_Tuile,sampler_Tuile,i.a).a-.5);return 0;}
  ENDHLSL }
 Pass { Name "DepthOnly" Tags{"LightMode"="DepthOnly"} ColorMask R Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  float4 vert(float4 p:POSITION):SV_POSITION{ return TransformObjectToHClip(p.xyz); }
  half4 frag(float4 p:SV_POSITION):SV_Target{return p.z;}
  ENDHLSL }
 } }
