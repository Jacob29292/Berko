Shader "Carte/SolEssai" { SubShader { Tags{"RenderPipeline"="UniversalPipeline"}
 Pass { Tags{"LightMode"="UniversalForward"} HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
 #pragma multi_compile _ _SHADOWS_SOFT
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
 struct V{float4 pos:SV_POSITION;float3 w:TEXCOORD0;};
 V vert(float4 p:POSITION){V o;o.w=TransformObjectToWorld(p.xyz);o.pos=TransformWorldToHClip(o.w);return o;}
 float h1(float2 p){float3 a=frac(float3(p.xyx)*.1031);a+=dot(a,a.yzx+33.33);return frac((a.x+a.y)*a.z);}
 float b(float2 p){float2 i=floor(p),f=frac(p);f=f*f*(3-2*f);return lerp(lerp(h1(i),h1(i+float2(1,0)),f.x),lerp(h1(i+float2(0,1)),h1(i+float2(1,1)),f.x),f.y);}
 float b3(float2 p){p+=.9*(float2(b(p*.7+19),b(p*.7+5))-.5);return b(p)*.5+b(p*2.13+7)*.32+b(p*4.7+3)*.18;}
 half4 frag(V i):SV_Target{float2 p=i.w.xz;float v=b3(p*.018)*.55+b3(p*.09+11)*.45;
  float3 c=lerp(float3(.045,.15,.065),float3(.135,.30,.05),smoothstep(.36,.5,v));c=lerp(c,float3(.27,.40,.06),smoothstep(.53,.64,v));
  c*=.8+.36*smoothstep(.38,.6,b3(p*.9+5));
  Light l=GetMainLight(TransformWorldToShadowCoord(i.w));float w=saturate(l.direction.y)*l.shadowAttenuation;
  return half4(c*(l.color*w+SampleSH(float3(0,1,0))),1);}
 ENDHLSL } } }
