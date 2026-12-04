// Herbe en touffes, dessinee par instances. Ecrit pour Unity.
Shader "Ile/Herbe" { SubShader { Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
 Pass { Tags{"LightMode"="UniversalForward"} Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma multi_compile_instancing
  #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
  #pragma multi_compile _ _SHADOWS_SOFT
  #pragma multi_compile_fog
  #include "Base.hlsl"
  struct A{float4 p:POSITION;float3 n:NORMAL;float2 u:TEXCOORD0;UNITY_VERTEX_INPUT_INSTANCE_ID};
  struct V{float4 pos:SV_POSITION;float3 w:TEXCOORD0;float3 c:TEXCOORD1;float2 h:TEXCOORD2;float f:TEXCOORD3;float3 n:TEXCOORD4;};
  float _Portee;
  V vert(A i){V o;UNITY_SETUP_INSTANCE_ID(i);float3 c=float3(UNITY_MATRIX_M._m03,UNITY_MATRIX_M._m13,UNITY_MATRIX_M._m23); float di=distance(c,_WorldSpaceCameraPos); float fo=1-smoothstep(_Portee*.72,_Portee,di); float3 w=TransformObjectToWorld(i.p.xyz); w=lerp(c,w,float3(1,fo,1)); w.y-=(1-fo)*.1;
   float raf=smoothstep(.4,.75,Fbm(c.xz*.05-_Time.y*float2(.35,.12))); float fr=sin(_Time.y*3.7+i.u.x*40+c.x)*.018; float b=(sin(_Time.y*1.9+c.x*.5+c.z*.7)*.07+raf*.34+fr)*i.u.y*i.u.y; w+=float3(b,-b*b*.5,b*.4);


   o.w=w;o.pos=TransformWorldToHClip(w);o.h=float2(i.u.y,i.u.x);float al=Alea(float2(i.u.x*97,c.x*7+c.z*3)); o.c=Herbe(c.xz)*lerp(.78,1.22,al)*(1+raf*.14); o.c=lerp(o.c,float3(.33,.275,.105),smoothstep(.86,.97,Alea(float2(i.u.x*53+3,c.z*11)))*.7); o.n=normalize(TransformObjectToWorldNormal(i.n)); o.f=ComputeFogFactor(o.pos.z);return o;}
  half4 frag(V i,FRONT_FACE_TYPE ff:FRONT_FACE_SEMANTIC):SV_Target{ float3 c=i.c*lerp(.34,1.18,smoothstep(0,.75,i.h.x)); c=lerp(c,c*float3(1.34,1.22,.80),smoothstep(.55,1,i.h.x)); float3 n=normalize(lerp(i.n,float3(0,1,0),.45)); float3 r=Peindre(c,n,i.w,i.pos,i.f,.22);
   float3 v=normalize(GetWorldSpaceViewDir(i.w)); Light l=GetMainLight(TransformWorldToShadowCoord(i.w)); float tr=pow(saturate(dot(-v,normalize(l.direction+float3(0,-.15,0)))),3); r+=c*float3(1.05,1.15,.35)*l.color*tr*l.shadowAttenuation*i.h.x*1.1; float3 hv=normalize(v+l.direction); r+=l.color*pow(saturate(dot(n,hv)),24)*.07*i.h.x*l.shadowAttenuation; return half4(r,1); }
  ENDHLSL }
 Pass { Name "ShadowCaster" Tags{"LightMode"="ShadowCaster"} ColorMask 0 Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma multi_compile_instancing
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"
  float3 _LightDirection;
  struct A{float4 p:POSITION;float3 n:NORMAL;float2 u:TEXCOORD0;UNITY_VERTEX_INPUT_INSTANCE_ID};
  float4 vert(A i):SV_POSITION{UNITY_SETUP_INSTANCE_ID(i);float3 w=TransformObjectToWorld(i.p.xyz);return ApplyShadowClamping(TransformWorldToHClip(ApplyShadowBias(w,float3(0,1,0),_LightDirection)));}
  half4 frag():SV_Target{return 0;}
  ENDHLSL } } }
