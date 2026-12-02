// Sol et falaises de l'ile. Couleur de sommet : r sable, g chemin, b roche. Ecrit pour Unity.
Shader "Ile/Terrain" { SubShader { Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
 Pass { Tags{"LightMode"="UniversalForward"} Cull Back
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
  #pragma multi_compile _ _SHADOWS_SOFT
  #pragma multi_compile _ _SCREEN_SPACE_OCCLUSION
  #pragma multi_compile_fog
  #pragma multi_compile _ _ADDITIONAL_LIGHTS
  #pragma multi_compile _ _FORWARD_PLUS _CLUSTER_LIGHT_LOOP
  #include "Base.hlsl"
  struct A{float4 p:POSITION;float3 n:NORMAL;float4 c:COLOR;};
  struct V{float4 pos:SV_POSITION;float3 w:TEXCOORD0;float3 n:TEXCOORD1;float4 c:COLOR;float f:TEXCOORD2;};
  V vert(A i){V o;o.w=TransformObjectToWorld(i.p.xyz);o.pos=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);o.c=i.c;o.f=ComputeFogFactor(o.pos.z);return o;}
  float3 Roche(float3 w,float3 n){
   float2 uv=abs(n.x)>abs(n.z)?w.zy:w.xy; if(n.y>.75)uv=w.xz;
   float banc=w.y*.42+.5*Fbm(w.xz*.05)+uv.x*.03; float ib=floor(banc),fb=frac(banc);
   float t=Touche(uv+ib*7,float2(.55,.9)); float g=Fbm(uv*.11+ib);
   float3 c=lerp(float3(.235,.205,.225),float3(.50,.415,.33),saturate(g*.7+Alea(float2(ib,3))*.45));
   c=lerp(c,float3(.60,.50,.38),step(.78,t)*.5); c=lerp(c,float3(.20,.185,.235),step(t,.16)*.5);
   float pr=Pinceau(uv+ib*3,.75,.15); c=lerp(c,c*float3(1.30,1.16,.96),smoothstep(.6,.9,pr)*.8); c=lerp(c,c*float3(.62,.62,.82),smoothstep(.4,.1,pr)*.8); c*=lerp(.72,1.12,smoothstep(.05,.9,fb)); c*=1-.35*(1-smoothstep(.0,.06,fb));
   c=lerp(c,float3(.42,.40,.20),smoothstep(.60,.66,Fbm(uv*.6+31))*.35);
   c=lerp(c,float3(.10,.125,.075),(1-smoothstep(.2,2.2,w.y+1.2*Fbm(uv*.4)))*.8);
   return c; }
  half4 frag(V i):SV_Target{ float3 n=normalize(i.n); float2 p=i.w.xz; float fin=Fbm(p*.9); float4 mq=Masque(p); float dch=mq.r*8+(Fbm(p*.45+3)-.5)*1.1+(fin-.5)*.7; float chm=1-smoothstep(1.5,1.9,dch);
   float3 c=Herbe(p);
   float pente=1-n.y; float ro=saturate(max(i.c.b,smoothstep(.16,.30,pente+(fin-.5)*.12))); ro=smoothstep(.35,.60,ro+(fin-.5)*.35);
   c=lerp(c,float3(.23,.165,.095)*lerp(.85,1.15,Touche(p,float2(.8,1.1))),smoothstep(.08,.20,pente+(fin-.5)*.1)*.55*(1-ro));
   float ch=chm; float3 terre=lerp(float3(.30,.205,.12),float3(.50,.375,.235),smoothstep(.35,.65,Fbm(p*.55+4))); float pt=Pinceau(p,1.3,.3); terre=lerp(terre,terre*float3(1.28,1.18,1.02),smoothstep(.6,.9,pt)*.7); terre=lerp(terre,terre*float3(.66,.64,.74),smoothstep(.4,.1,pt)*.7); terre*=lerp(.9,1.1,Vag(p*5));
   float orn=abs(mq.r*8-.75); terre*=1-.24*(1-smoothstep(.08,.35,orn)); terre*=lerp(.74,1,smoothstep(1.85,1.2,dch)); float2 gq=p*2.3; float2 gi=floor(gq); float2 gd=frac(gq)-float2(.3+.4*Alea(gi),.3+.4*Alea(gi+7)); float gray=.10+.20*Alea(gi+13); float gl=length(gd*float2(1,1.35)); if(Alea(gi+21)>.80){ terre*=1-.45*(1-smoothstep(gray,gray+.10,length((gd+float2(-.03,.06))*float2(1,1.35)))); float3 gc=lerp(float3(.34,.32,.34),float3(.62,.56,.48),Alea(gi+2)); gc*=.75+.5*saturate(.5+gd.y/gray*.5); terre=lerp(terre,gc,1-smoothstep(gray-.04,gray,gl)); }
   c=lerp(c*lerp(1,.80,1-smoothstep(1.8,3.2,dch)),terre,ch);
   c=lerp(c,Roche(i.w,n),ro*(1-ch));
   float sa=smoothstep(.35,.60,i.c.r+(fin-.5)*.35); float3 s=lerp(float3(.66,.49,.29),float3(.89,.745,.50),smoothstep(.35,.65,Fbm(p*.07)));
   float2 q=p+1.3*(float2(Vag(p*.3),Vag(p*.3+7))-.5); float ri=sin(q.y*4.4+q.x*.9+2.4*Vag(p*.2)); s*=1+(.10*smoothstep(.3,.8,ri)-.13*smoothstep(-.3,-.8,ri))*smoothstep(.3,.6,Fbm(p*.12+3))*smoothstep(1,2,i.w.y);
   s=lerp(s,float3(.44,.315,.185),1-smoothstep(.25,.95,i.w.y+.4*(fin-.5))); s=lerp(s,float3(.27,.235,.13),(1-smoothstep(.03,.12,abs(i.w.y-1.15+.5*(Fbm(p*.1)-.5))))*step(.55,Fbm(p*1.3))*.7);
   c=lerp(c,s,sa*(1-ro));
   c=lerp(c,float3(.12,.22,.20),1-smoothstep(-1.5,-.4,i.w.y));
   float3 nn=normalize(n+float3(Fbm(p*1.3+2)-.5,0,Fbm(p*1.3+40)-.5)*.25*(1-ro)+ro*.5*(float3(Touche(i.w.zy,float2(.5,.8)),Touche(p,float2(.5,.5)),Touche(i.w.xy,float2(.5,.8)))-.5));
   return half4(Peindre(c,nn,i.w,i.pos,i.f,.12),1); }
  ENDHLSL }
 Pass { Name "ShadowCaster" Tags{"LightMode"="ShadowCaster"} ColorMask 0
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #include "Base.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"
  float3 _LightDirection;
  float4 vert(float4 p:POSITION,float3 n:NORMAL):SV_POSITION{ return ApplyShadowClamping(TransformWorldToHClip(ApplyShadowBias(TransformObjectToWorld(p.xyz),TransformObjectToWorldNormal(n),_LightDirection))); }
  half4 frag():SV_Target{return 0;}
  ENDHLSL }
 Pass { Name "DepthOnly" Tags{"LightMode"="DepthOnly"} ColorMask R
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #include "Base.hlsl"
  float4 vert(float4 p:POSITION):SV_POSITION{ return TransformObjectToHClip(p.xyz); }
  half4 frag(float4 p:SV_POSITION):SV_Target{return p.z;}
  ENDHLSL }
 } }
