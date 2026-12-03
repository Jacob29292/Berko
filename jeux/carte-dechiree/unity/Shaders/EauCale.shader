// Eau qui monte dans la cale.
Shader "Ile/EauCale" { SubShader { Tags{"RenderPipeline"="UniversalPipeline" "Queue"="Geometry+20" "RenderType"="Opaque"} Cull Off
 Pass { Tags{"LightMode"="UniversalForward"} HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma multi_compile _ _ADDITIONAL_LIGHTS
  #pragma multi_compile _ _FORWARD_PLUS _CLUSTER_LIGHT_LOOP
  #include "Base.hlsl"
  struct V{float4 pos:SV_POSITION;float3 w:TEXCOORD0;float3 o:TEXCOORD1;};
  V vert(float4 p:POSITION){ V o; o.o=p.xyz; p.y+=sin(p.x*1.7+_Time.y*2.1)*.03+sin(p.z*1.1-_Time.y*1.6)*.035; o.w=TransformObjectToWorld(p.xyz); o.pos=TransformWorldToHClip(o.w); return o; }
  half4 frag(V i):SV_Target{ float2 p=i.o.xz; float t=_Time.y; float e=.06; float h=Fbm(p*1.4+t*float2(.3,.2)); float2 g=float2(Fbm(p*1.4+float2(e,0)+t*float2(.3,.2))-h,Fbm(p*1.4+float2(0,e)+t*float2(.3,.2))-h)/e; float3 n=normalize(float3(-g.x*.35,1,-g.y*.35)); float3 v=normalize(GetWorldSpaceViewDir(i.w)); float fr=pow(1-saturate(dot(n,v)),4); float3 c=lerp(float3(.01,.11,.14),float3(.03,.26,.28),smoothstep(.35,.7,h)); c+=Lampes(float3(.25,.45,.45),n,i.w,i.pos); float ec=smoothstep(.62,.70,Fbm(p*2.3-t*.25)); c=lerp(c,float3(.55,.72,.74),ec*.22+fr*.35); return half4(c,1); }
 ENDHLSL }
 Pass { Name "DepthOnly" Tags{"LightMode"="DepthOnly"} ColorMask R Cull Off HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #include "Base.hlsl"
  float4 vert(float4 p:POSITION):SV_POSITION{ p.y+=sin(p.x*1.7+_Time.y*2.1)*.03+sin(p.z*1.1-_Time.y*1.6)*.035; return TransformObjectToHClip(p.xyz); }
  half4 frag(float4 p:SV_POSITION):SV_Target{ return p.z; }
 ENDHLSL } } }
