// Base commune, ecrite pour Unity (URP) : bruit, coups de pinceau, eclairage peint a trois valeurs.
#ifndef CARTE_BASE
#define CARTE_BASE
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
TEXTURE2D(_MasqueIle);SAMPLER(sampler_MasqueIle);
float4 Masque(float2 xz){ return SAMPLE_TEXTURE2D_LOD(_MasqueIle,sampler_MasqueIle,xz/800+.5,0); }
uint Hache(int2 p){ uint n=(uint)p.x*1664525u+(uint)p.y*1013904223u; n^=n>>15; n*=2246822519u; n^=n>>13; return n; }
float Alea(float2 p){ return (Hache(int2(floor(p)))&0xFFFFu)/65535.0; }
float Vag(float2 p){ float2 i=floor(p),f=p-i; f=f*f*f*(f*(f*6-15)+10); return lerp(lerp(Alea(i),Alea(i+float2(1,0)),f.x),lerp(Alea(i+float2(0,1)),Alea(i+1),f.x),f.y); }
float Fbm(float2 p){ float s=0,a=.5; for(int k=0;k<4;k++){ s+=a*Vag(p); p=mul(float2x2(1.6,1.2,-1.2,1.6),p)+3.7; a*=.5; } return s/.9375; }
// touche de pinceau : cellules etirees et orientees, chacune d'une seule valeur
float Touche(float2 p,float2 ech){ p*=ech; float2 i=floor(p); float m=9,v=0; for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++){ float2 o=i+float2(x,y); float2 c=o+float2(Alea(o+11),Alea(o+37)); float d=dot(abs(p-c),float2(1,.8)); if(d<m){m=d;v=Alea(o+71);} } return v; }
float3 Triplan(float3 w,float3 n,float ech,out float3 poids){ poids=pow(abs(n),4); poids/=dot(poids,1); return w*ech; }
float3 Herbe(float2 p){ float g=Fbm(p*.022),m=Fbm(p*.10+9); float v=g*.6+m*.4; float t=Touche(p,float2(.45,.75));
   float3 c=lerp(float3(.05,.155,.06),float3(.12,.275,.045),smoothstep(.40,.50,v)); c=lerp(c,float3(.235,.375,.06),smoothstep(.52,.60,v));
   c=lerp(c,float3(.40,.36,.10),smoothstep(.56,.68,Fbm(p*.035+51))*.65); return c*lerp(.84,1.16,t); }
float3 Peindre(float3 c,float3 n,float3 w,float4 ecran,float brume,float doux){
 Light l=GetMainLight(TransformWorldToShadowCoord(w));
 float nl=dot(n,l.direction); float k=smoothstep(-.10-doux,.55+doux,nl)*l.shadowAttenuation;
 float ao=1;
 #if defined(_SCREEN_SPACE_OCCLUSION)
 ao=SampleAmbientOcclusion(GetNormalizedScreenSpaceUV(ecran));
 #endif
 float3 ombre=c*lerp(float3(.30,.36,.62),float3(.52,.58,.70),saturate(n.y*.5+.5))*ao;      // ombre froide, jamais noire
 float3 jour=c*l.color*1.08;
 float demi=k*(1-k)*4; float3 r=lerp(ombre,jour,k)+c*float3(.20,.07,.0)*demi*.35;      // passage chaud entre les deux
 float bord=pow(1-saturate(dot(n,normalize(GetWorldSpaceViewDir(w)))),3)*k; r+=c*l.color*bord*.22;
 return MixFog(r,brume); }
#define OMBRES_PRAGMAS
#endif
