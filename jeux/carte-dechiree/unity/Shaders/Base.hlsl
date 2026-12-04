// Base commune, ecrite pour Unity (URP) : bruit, coups de pinceau, eclairage peint a trois valeurs.
#ifndef CARTE_BASE
#define CARTE_BASE
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
float _Toon; // 0 = rendu normal, 1 = toon
float Cel(float x){ return lerp(x,smoothstep(.16,.20,x)*.42+smoothstep(.48,.56,x)*.58,_Toon*.62); }
float CelR(float x){ return lerp(x,smoothstep(.40,.60,x)*.75,_Toon*.35); }
TEXTURE2D(_MasqueIle);SAMPLER(sampler_MasqueIle);
float4 Masque(float2 xz){ return SAMPLE_TEXTURE2D_LOD(_MasqueIle,sampler_MasqueIle,xz/800+.5,0); }
uint Hache(int2 p){ uint n=(uint)p.x*1664525u+(uint)p.y*1013904223u; n^=n>>15; n*=2246822519u; n^=n>>13; return n; }
float Alea(float2 p){ return (Hache(int2(floor(p)))&0xFFFFu)/65535.0; }
float Vag(float2 p){ float2 i=floor(p),f=p-i; f=f*f*f*(f*(f*6-15)+10); return lerp(lerp(Alea(i),Alea(i+float2(1,0)),f.x),lerp(Alea(i+float2(0,1)),Alea(i+1),f.x),f.y); }
float Fbm(float2 p){ float s=0,a=.5; for(int k=0;k<4;k++){ s+=a*Vag(p); p=mul(float2x2(1.6,1.2,-1.2,1.6),p)+3.7; a*=.5; } return s/.9375; }
// touche de pinceau : cellules etirees et orientees, chacune d'une seule valeur
float Touche(float2 p,float2 ech){ p*=ech; float2 i=floor(p); float m=9,v=0; for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++){ float2 o=i+float2(x,y); float2 c=o+float2(Alea(o+11),Alea(o+37)); float d=dot(abs(p-c),float2(1,.8)); if(d<m){m=d;v=Alea(o+71);} } return v; }
float3 Triplan(float3 w,float3 n,float ech,out float3 poids){ poids=pow(abs(n),4); poids/=dot(poids,1); return w*ech; }
float Pinceau(float2 p,float ech,float sens){ p*=ech; float2 i=floor(p); float best=-1,val=.5;
 for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++){ float2 o=i+float2(x,y); float2 c=o+float2(Alea(o+3),Alea(o+29)); float a=sens+(Alea(o+53)-.5)*1.3; float s=sin(a),co=cos(a); float2 q=p-c; q=float2(co*q.x+s*q.y,-s*q.x+co*q.y); q.y+=.10*sin(q.x*3+Alea(o)*6);
  float soie=Vag(float2(q.y*16+o.x*7,q.x*1.1+o.y*5)); float m=smoothstep(1.0,.80,abs(q.x)*(.95+.28*soie))*smoothstep(.40,.30,abs(q.y)+.06*soie); float pr=Alea(o+91); if(m*(.2+pr)>.1&&pr>best){ best=pr; val=lerp(val,Alea(o+71),m); } }
 return val; }
float3 Herbe(float2 p){ float g=Fbm(p*.022),m=Fbm(p*.10+9); float v=g*.6+m*.4; float t=Touche(p,float2(.45,.75));
   float3 c=lerp(float3(.040,.112,.040),float3(.092,.190,.036),smoothstep(.36,.52,v)); c=lerp(c,float3(.165,.255,.050),smoothstep(.48,.64,v));
   c=lerp(c,float3(.30,.265,.095),smoothstep(.54,.70,Fbm(p*.035+51))*.60); float pi=lerp(Pinceau(p,.85,.6+m*3),.5,_Toon*.25); pi=lerp(lerp(pi,.5,.6),pi,_Toon); c=lerp(c,c*float3(1.28,1.14,.72),smoothstep(.62,.9,pi)*.75); c=lerp(c,c*float3(.62,.78,.80),smoothstep(.38,.1,pi)*.75); c*=lerp(.93,1.07,t); float lg=dot(c,float3(.3,.59,.11)); return lerp(lerp(lg.xxx,c,1.06)*float3(.74,1.02,.92),c,_Toon); }
float3 Lampes(float3 c,float3 n,float3 w,float4 ecran){ float3 r=0;
 #if defined(_ADDITIONAL_LIGHTS)
 InputData inputData=(InputData)0; inputData.positionWS=w; inputData.normalizedScreenSpaceUV=GetNormalizedScreenSpaceUV(ecran); uint nb=GetAdditionalLightsCount();
 LIGHT_LOOP_BEGIN(nb)
  Light l=GetAdditionalLight(lightIndex,w); r+=c*l.color*l.distanceAttenuation*smoothstep(-.3,.8,dot(n,l.direction));
 LIGHT_LOOP_END
 #endif
 return r; }
float3 Peindre(float3 c,float3 n,float3 w,float4 ecran,float brume,float doux){
 Light l=GetMainLight(TransformWorldToShadowCoord(w));
 float nl=dot(n,l.direction); float k=Cel(smoothstep(-.10-doux,.55+doux,nl)*l.shadowAttenuation);
 float ao=1;
 #if defined(_SCREEN_SPACE_OCCLUSION)
 ao=SampleAmbientOcclusion(GetNormalizedScreenSpaceUV(ecran));
 #endif
 float ciel=saturate(n.y*.5+.5);
 float3 ombre=c*lerp(lerp(float3(.42,.40,.42),float3(.46,.56,.86),ciel)*1.15,lerp(float3(.30,.30,.24),float3(.36,.50,.86),ciel)*1.05,_Toon)*lerp(lerp(float3(.62,.54,.66),float3(.45,.36,.50),_Toon),1,ao);      // bas : rebond du sol ; haut : bleu du ciel
 float3 jour=c*l.color*1.12+c*float3(.10,.15,.26)*ciel*ao;
 float demi=k*(1-k)*4; float3 r=lerp(ombre,jour*lerp(.82,1,ao),k)+c*float3(.26,.10,.02)*demi*.45;
 float3 v=normalize(GetWorldSpaceViewDir(w)); float bord=pow(1-saturate(dot(n,v)),3);
 r+=c*l.color*lerp(bord,smoothstep(.25,.35,bord),_Toon)*k*.30; r+=c*float3(.25,.42,.75)*bord*(1-k)*.18;
 float contre=pow(saturate(dot(-v,l.direction)),4); r+=c*l.color*contre*bord*.5*l.shadowAttenuation;
 r*=lerp(1,lerp(float3(1,1,1),float3(.84,.95,1.16),1-k),1-_Toon); r+=Lampes(c,n,w,ecran);
 return MixFog(r,brume); }
#define OMBRES_PRAGMAS
#endif
