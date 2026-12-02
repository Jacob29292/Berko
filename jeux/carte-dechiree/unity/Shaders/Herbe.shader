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
  struct A{float4 p:POSITION;float2 u:TEXCOORD0;UNITY_VERTEX_INPUT_INSTANCE_ID};
  struct V{float4 pos:SV_POSITION;float3 w:TEXCOORD0;float3 c:TEXCOORD1;float h:TEXCOORD2;float f:TEXCOORD3;};
  V vert(A i){V o;UNITY_SETUP_INSTANCE_ID(i);float3 w=TransformObjectToWorld(i.p.xyz);float3 c=float3(UNITY_MATRIX_M._m03,UNITY_MATRIX_M._m13,UNITY_MATRIX_M._m23);
   float raf=smoothstep(.4,.75,Fbm(c.xz*.05-_Time.y*float2(.35,.12))); float b=(sin(_Time.y*1.9+c.x*.5+c.z*.7)*.10+raf*.45)*i.u.y*i.u.y; w+=float3(b,-b*b*.4,b*.4);
   o.w=w;o.pos=TransformWorldToHClip(w);o.h=i.u.y;o.c=Herbe(c.xz)*lerp(.86,1.16,Alea(c.xz*7))*(1+raf*.18);o.f=ComputeFogFactor(o.pos.z);return o;}
  half4 frag(V i):SV_Target{ float3 c=lerp(i.c*.60,i.c*float3(1.42,1.30,1.0),i.h); return half4(Peindre(c,float3(0,1,0),i.w,i.pos,i.f,.1),1); }
  ENDHLSL } } }
