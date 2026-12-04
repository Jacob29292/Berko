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
  // cailloux poses sur le sol : x = presence, y = bombe, z = teinte
  float3 Cailloux(float2 p,float f,float seuil){ float2 q=p*f,g=floor(q); float3 r=0; for(int a=-1;a<=1;a++)for(int b=-1;b<=1;b++){ float2 o=g+float2(a,b); if(Alea(o+21)<seuil)continue; float2 c=o+float2(Alea(o+3),Alea(o+29)); float an=Alea(o+5)*6.28; float2 d=q-c; d=float2(d.x*cos(an)-d.y*sin(an),d.x*sin(an)+d.y*cos(an)); float ra=.16+.26*Alea(o+13); float2 de=d*float2(1,1.2+.4*Alea(o+17)); float l=length(de)/ra; float fac=abs(frac(atan2(de.y,de.x)/6.2832*(5+floor(Alea(o+9)*3))+Alea(o))-.5); l*=1+(fac-.25)*.45; if(l<1.35){ float m=1-smoothstep(.86,1.0,l); if(m>=r.x||r.x==0)r=float3(m,smoothstep(1.0,.45,l)*(.72+.28*saturate(.5+d.x/ra)),Alea(o+2)); } } return r; }
  float HTerre(float2 p){ float2 q=p+.35*float2(Vag(p*1.7),Vag(p*1.7+9)); return .55*Fbm(q*.9)+.30*Vag(q*4.1)+.17*Vag(q*11)+.09*Vag(q*27); }
  float HHerbe(float2 p){ return .6*Fbm(p*.7+3)+.25*Vag(p*3.3)+.22*Vag(float2(p.x*13+Vag(p*2)*5,p.y*7)); }
  float HSable(float2 p){ float2 q=p+1.3*(float2(Vag(p*.3),Vag(p*.3+7))-.5); return .30*sin(q.y*9+q.x*1.9+3.4*Vag(p*.45))*smoothstep(.35,.65,Fbm(p*.16+3))+.35*Fbm(p*.5)+.12*Vag(p*14)+.06*Vag(p*37); }
  float HRoche(float2 u){ float2 q=u+.4*float2(Vag(u*1.3),Vag(u*1.3+4)); float a=1-abs(Vag(q*float2(.9,2.6))*2-1), b=1-abs(Vag(q*2.7+3)*2-1); return .8*a*a+.42*b*b+.22*Vag(q*8)+.10*Vag(q*21); }
  half4 frag(V i):SV_Target{ float3 n=normalize(i.n); float2 p=i.w.xz; float fin=Fbm(p*.9); float4 mq=Masque(p); float dch=mq.r*8+(Fbm(p*.45+3)-.5)*1.1+(fin-.5)*.7; float chm=1-smoothstep(1.5,1.9,dch);
   float3 c=Herbe(p);
   float pente=1-n.y; float ro=saturate(max(i.c.b,smoothstep(.16,.30,pente+(fin-.5)*.12))); ro=smoothstep(.35,.60,ro+(fin-.5)*.35);
   c=lerp(c,float3(.23,.165,.095)*lerp(.85,1.15,Touche(p,float2(.8,1.1))),smoothstep(.08,.20,pente+(fin-.5)*.1)*.55*(1-ro));
   float dist=distance(i.w,_WorldSpaceCameraPos); float pres=1-smoothstep(18,60,dist); c*=lerp(1,.62+.62*HHerbe(p),.85*pres); float ch=smoothstep(.25,.75,chm+(HTerre(p*1.6)-.55)*.55); float3 terre=lerp(float3(.30,.205,.12),float3(.50,.375,.235),smoothstep(.35,.65,Fbm(p*.55+4))); float pt=Pinceau(p,1.3,.3); terre=lerp(terre,terre*float3(1.28,1.18,1.02),smoothstep(.6,.9,pt)*.7); terre=lerp(terre,terre*float3(.66,.64,.74),smoothstep(.4,.1,pt)*.7); terre*=lerp(.9,1.1,Vag(p*5));
   float orn=abs(mq.r*8-.75); terre*=1-.24*(1-smoothstep(.08,.35,orn)); terre*=lerp(.74,1,smoothstep(1.85,1.2,dch)); float ht=HTerre(p); terre*=lerp(.86+.24*ht,.62+.66*ht,_Toon); terre=lerp(terre,terre*float3(.80,.70,.62),smoothstep(.50,.36,Fbm(p*.23+17))*.7);
   float3 k1=Cailloux(p,2.0,.88),k2=Cailloux(p+31,4.4,.66),k3=Cailloux(p+77,10.5,.55); k3.x*=pres*_Toon; k2.x*=lerp(step(.80,k2.z),1,_Toon); k1.x*=lerp(step(.45,k1.z),1,_Toon); float bk=0; float3 gco=float3(.36,.33,.31);
   terre=lerp(terre,lerp(float3(.24,.19,.14),float3(.50,.43,.34),k3.z)*(.5+.6*k3.y),k3.x*.75); terre=lerp(terre,lerp(float3(.26,.235,.22),float3(.54,.47,.385),k2.z)*(.42+.72*k2.y),k2.x*.95); terre=lerp(terre,lerp(gco*.8,float3(.56,.50,.42),k1.z)*(.42+.72*k1.y)*(.8+.4*Vag(p*23)),k1.x); bk=(k1.x*k1.y*.10+k2.x*k2.y*.05+k3.x*k3.y*.018)*ch;
   c=lerp(c*lerp(1,.70,1-smoothstep(1.8,3.4,dch)),terre,ch);
   float2 ur=abs(n.x)>abs(n.z)?i.w.zy:i.w.xy; if(n.y>.75)ur=p; float hr=HRoche(ur*.55); float3 rc=Roche(i.w,n); rc*=lerp(1,.52+.80*hr,.9*(1-smoothstep(60,260,dist))); rc=lerp(rc,float3(.20,.235,.095)*(.7+.6*Vag(p*9)),smoothstep(.62,.92,n.y+(hr-.5)*.5)*smoothstep(.45,.62,Fbm(p*.5+8))*.75); c=lerp(c,rc,ro*(1-ch));
   float sa=smoothstep(.35,.60,i.c.r+(fin-.5)*.35); float3 s=lerp(float3(.66,.49,.29),float3(.89,.745,.50),smoothstep(.35,.65,Fbm(p*.07)));
   float2 q=p+1.3*(float2(Vag(p*.3),Vag(p*.3+7))-.5); float ri=sin(q.y*4.4+q.x*.9+2.4*Vag(p*.2)); s*=1+(.10*smoothstep(.3,.8,ri)-.13*smoothstep(-.3,-.8,ri))*smoothstep(.3,.6,Fbm(p*.12+3))*smoothstep(1,2,i.w.y);
   s=lerp(s,float3(.44,.315,.185),1-smoothstep(.25,.95,i.w.y+.4*(fin-.5))); s=lerp(s,float3(.27,.235,.13),(1-smoothstep(.03,.12,abs(i.w.y-1.15+.5*(Fbm(p*.1)-.5))))*step(.55,Fbm(p*1.3))*.7);
   s*=lerp(1,.80+.38*HSable(p),pres); { float3 cq=Cailloux(p+120,2.1,.90); float ba=smoothstep(3.2,1.2,i.w.y); s=lerp(s,lerp(float3(.30,.26,.23),float3(.80,.72,.60),cq.z)*(.5+.6*cq.y),cq.x*ba*pres); bk+=cq.x*cq.y*.05*ba*sa; }
   c=lerp(c,s,sa*(1-ro));
   c=lerp(c,float3(.12,.22,.20),1-smoothstep(-1.5,-.4,i.w.y));
   // relief : pente de la hauteur peinte, mesuree dans le plan de la surface
   float pr2=1-smoothstep(25,110,dist); float3 nn=n; if(pr2>.01){ float3 tx=normalize(abs(n.y)>.5?cross(n,float3(0,0,1)):cross(n,float3(0,1,0))), tz=cross(tx,n); float e=.02+dist*.0016; float w1=ch,w2=sa*(1-ro),w3=ro*(1-ch),w4=saturate(1-w1-w2-w3);
    #define HT(q,r) (w1*.22*HTerre(q)+w2*.12*HSable(q)+w4*.20*HHerbe(q)+w3*.62*HRoche(r*.55))
    float2 rx=abs(n.x)>abs(n.z)?tx.zy:tx.xy, rz=abs(n.x)>abs(n.z)?tz.zy:tz.xy; if(n.y>.75){rx=tx.xz;rz=tz.xz;}
    float h0=HT(p,ur); float hx=HT(p+tx.xz*e,ur+rx*e), hz=HT(p+tz.xz*e,ur+rz*e); nn=normalize(n-(tx*(hx-h0)+tz*(hz-h0))/e*pr2*lerp(lerp(.22,.9,ro),.9,_Toon));
    float3 dx=ddx(i.w),dy=ddy(i.w); float3 r1=cross(dy,n),r2=cross(n,dx); float de=dot(dx,r1); float3 gr=sign(de)*(ddx(bk*pres)*r1+ddy(bk*pres)*r2); nn=normalize(abs(de)*nn-gr*.8); }
   { float lt=dot(c,float3(.3,.59,.11)); c=lerp(lerp(lt.xxx,c,.95),c,_Toon); } return half4(Peindre(c,nn,i.w,i.pos,i.f,.12),1); }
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
