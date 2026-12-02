// Mer ecrite pour Unity : houle (4 ondes), paliers de turquoise selon le fond, ecume au bord et sur les cretes.
Shader "Ile/Mer" { SubShader { Tags{"RenderPipeline"="UniversalPipeline" "Queue"="Transparent-10" "RenderType"="Transparent"}
 Pass { Tags{"LightMode"="UniversalForward"} ZWrite On Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma multi_compile_fog
  #include "Base.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareOpaqueTexture.hlsl"
  struct V{float4 pos:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float h:TEXCOORD2;float f:TEXCOORD3;};
  void Onde(float2 p,float2 d,float L,float a,float v,inout float h,inout float2 g){ float k=6.2831853/L; float x=k*(dot(d,p)-v*_Time.y); h+=a*sin(x); g+=d*k*a*cos(x); }
  V vert(float4 p:POSITION){ V o; float3 w=TransformObjectToWorld(p.xyz); float lo=1-smoothstep(120,420,distance(w,_WorldSpaceCameraPos)); float h=0; float2 g=0;
   Onde(w.xz,normalize(float2(.9,.35)),34,.26*lo,5,h,g); Onde(w.xz,normalize(float2(-.3,.95)),21,.17*lo,4,h,g); Onde(w.xz,normalize(float2(.6,-.8)),13,.10*lo,3.2,h,g); Onde(w.xz,normalize(float2(-.9,-.2)),8,.06*lo,2.6,h,g);
   w.y+=h; o.w=w;o.h=h;o.n=normalize(float3(-g.x,1,-g.y));o.pos=TransformWorldToHClip(w);o.f=ComputeFogFactor(o.pos.z);return o; }
  half4 frag(V i):SV_Target{ float2 uv=i.pos.xy/_ScaledScreenParams.xy; float2 p=i.w.xz; float dist=distance(i.w,_WorldSpaceCameraPos); float t=_Time.y;
   float z=SampleSceneDepth(uv); float3 fond=ComputeWorldSpacePosition(uv,z,UNITY_MATRIX_I_VP); float ep=max(0,i.w.y-fond.y); if(z<=0.000001)ep=40;
   float2 r=float2(Vag(p*.7+t*.5)-Vag(p*.7+float2(.3,0)+t*.5),Vag(p*.7-t*.4)-Vag(p*.7+float2(0,.3)-t*.4))+.5*float2(Vag(p*2.1+t)-Vag(p*2.1+float2(.3,0)+t),Vag(p*2.1-t)-Vag(p*2.1+float2(0,.3)-t));
   float3 n=normalize(i.n+float3(r.x,0,r.y)*.55*(1-smoothstep(40,220,dist)));
   float large=(.5-Masque(p).g)*120; float e=min(ep<1.2?ep:99,max(0,large)*.20)+1.6*(Fbm(p*.11)-.5); e=abs(p.x)>395||abs(p.y)>395?20:e;
   float3 c=lerp(float3(.015,.15,.36),float3(.02,.25,.48),smoothstep(.35,.65,Fbm(p*.012+t*.004)));
   c=lerp(float3(.03,.46,.62),c,smoothstep(5.5,9,e)); c=lerp(float3(.07,.64,.67),c,smoothstep(2.6,3.8,e)); c=lerp(float3(.38,.86,.78),c,smoothstep(.7,1.7,e));
   c=lerp(c,float3(.05,.55,.64),smoothstep(.12,.55,i.h)*.45*(1-smoothstep(60,260,dist)));
   float3 dessous=SampleSceneColor(uv+n.xz*.02*saturate(ep)); c=lerp(c,dessous*float3(.62,.95,.92),(1-smoothstep(0,2.2,ep))*.55);
   Light l=GetMainLight(); float3 v=normalize(GetWorldSpaceViewDir(i.w)); float fr=pow(1-saturate(dot(n,v)),5); c=lerp(c,float3(.45,.70,.92),fr*.55*(1-smoothstep(400,1600,dist)*.5));
   float sp=pow(saturate(dot(reflect(-l.direction,n),v)),220); c+=float3(1,.95,.8)*step(.35,sp)*.9*(1-smoothstep(100,300,dist));
   float rou=frac(e*.42+t*.07); float ec=smoothstep(.78,.86,rou)*(1-smoothstep(.93,1,rou))*step(.45,Fbm(p*.35+7))*(1-smoothstep(2,3.2,e))*(1-smoothstep(200,500,dist));
   ec=max(ec,(1-smoothstep(.0,.16+.10*sin(t*.8+p.x*.2),ep))*step(.28,Fbm(p*.8+t*.1)+.1)); ec=max(ec,smoothstep(.40,.5,i.h+.12*Fbm(p*.5))*step(.62,Fbm(p*float2(.25,.9)+t*.15))*(1-smoothstep(60,200,dist))*.8);
   c=lerp(c,float3(.95,.99,1),saturate(ec));
   c=lerp(c,float3(.62,.83,.94),smoothstep(500,2600,dist)*.75);
   return half4(c,1); }
  ENDHLSL } } }
