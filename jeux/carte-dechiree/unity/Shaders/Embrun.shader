// Embruns : gouttes et voile d'eau souleves par l'etrave.
Shader "Ile/Embrun" { SubShader { Tags{"RenderPipeline"="UniversalPipeline" "Queue"="Transparent+5" "RenderType"="Transparent"} Blend SrcAlpha OneMinusSrcAlpha ZWrite Off Cull Off
 Pass { Tags{"LightMode"="UniversalForward"} HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma multi_compile_fog
  #include "Base.hlsl"
  struct V{float4 pos:SV_POSITION;float2 u:TEXCOORD0;float4 c:COLOR;float3 w:TEXCOORD1;float f:TEXCOORD2;};
  V vert(float4 p:POSITION,float2 u:TEXCOORD0,float4 c:COLOR){V o;o.w=TransformObjectToWorld(p.xyz);o.pos=TransformWorldToHClip(o.w);o.u=u;o.c=c;o.f=ComputeFogFactor(o.pos.z);return o;}
  half4 frag(V i):SV_Target{ float2 q=i.u*2-1; float r=length(q); float b=Fbm(i.u*5+i.w.xz*.7+i.c.r*9); float g=smoothstep(.55,.75,Vag(i.u*9+i.w.xy*2)); float a=lerp(pow(saturate(1-r),1.1)*smoothstep(.18,.62,b+.25*(1-r)),smoothstep(1,.2,r)*smoothstep(.30,.75,b*.8+g*.4),_Toon); Light l=GetMainLight(); float3 c=lerp(float3(.62,.78,.88),float3(1,1,.98),saturate(.5+q.y*.4))*lerp(.9,1.05,l.color.r*.5); return half4(MixFog(c,i.f),a*i.c.a); }
 ENDHLSL } } }
