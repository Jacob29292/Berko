// Ciel de jour v2 : bleu franc et cumulus en volume (parcours de rayon), lumiere chaude d'un cote, dessous bleute.
Shader "Ile/Ciel" { SubShader { Tags{"Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox"} Cull Off ZWrite Off
 Pass { HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma target 4.5
  #include "Base.hlsl"
  struct V{float4 pos:SV_POSITION;float3 d:TEXCOORD0;};
  V vert(float4 p:POSITION){V o;o.pos=TransformObjectToHClip(p.xyz);o.d=p.xyz;return o;}
  float H3(int3 p){ uint n=(uint)p.x*1664525u+(uint)p.y*1013904223u+(uint)p.z*2654435761u; n^=n>>15; n*=2246822519u; n^=n>>13; return (n&0xFFFFu)/65535.0; }
  float V3(float3 p){ int3 i=floor(p); float3 f=p-i; f=f*f*(3-2*f); float4 a=float4(H3(i),H3(i+int3(1,0,0)),H3(i+int3(0,1,0)),H3(i+int3(1,1,0))),b=float4(H3(i+int3(0,0,1)),H3(i+int3(1,0,1)),H3(i+int3(0,1,1)),H3(i+int3(1,1,1))); a=lerp(a,b,f.z); float2 c=lerp(a.xz,a.yw,f.x); return lerp(c.x,c.y,f.y); }
  #define BAS 260.0
  #define HAUT 620.0
  float Dens(float3 p,bool fin){ p.xz+=_Time.y*float2(6,2.5); float y=saturate((p.y-BAS)/(HAUT-BAS)); float am=V3(float3(p.xz*.00085,3)); float am2=V3(float3(p.xz*.0024,9)); float cou=am*.62+am2*.38; float so=smoothstep(.615,.80,cou); if(so<=0)return 0;
   float prof=smoothstep(0,.07,y)*(1-smoothstep(so*.55,so*1.05+.02,y)); float b=V3(p*.0062); float bo=abs(b*2-1); float d=so*1.15*prof+(V3(p*.011)-.5)*.62+(.5-bo)*.22-.22; if(fin)d+=(V3(p*.027)-.5)*.20+(V3(p*.065)-.5)*.05; return prof>0.001?saturate(d*3.2):0; }
  half4 frag(V i):SV_Target{ float3 d=normalize(i.d); float y=d.y; float3 L=_MainLightPosition.xyz;
   float3 c=lerp(float3(.66,.88,.90),float3(.20,.56,.84),smoothstep(0,.22,y)); c=lerp(c,float3(.035,.22,.58),smoothstep(.16,.85,y)); c=lerp(c,float3(.80,.94,.90),exp(-max(y,0)*16)*.45);
   if(y>.012){ float t0=BAS/y,t1=min(HAUT/y,t0+1900); int N=112; float st=(t1-t0)/N; float j=.15+.7*frac(52.9829189*frac(dot(i.pos.xy,float2(.06711056,.00583715)))); float t=t0+st*j; float T=1; float3 a=0; float3 o=float3(_WorldSpaceCameraPos.x,0,_WorldSpaceCameraPos.z); float prem=0;
    for(int k=0;k<N&&T>.02;k++){ float3 p=o+d*t; float de=Dens(p,true); if(de>.01){ float om=Dens(p+L*32,true)*.9+Dens(p+L*80,false)*.9+Dens(p+L*150,false)*.7; float lu=exp(-om*1.05); float hy=saturate((p.y-BAS)/(HAUT-BAS)); float3 amb=lerp(float3(.56,.68,.86),float3(.84,.92,1.0),smoothstep(0,.40,hy)); float3 ccl=lerp(amb*.94,float3(1.16,1.07,.92),smoothstep(.14,.66,lu)); ccl+=float3(1.0,.80,.50)*pow(saturate(dot(d,L)),12)*lu*.55; float al=1-exp(-de*st*.030); a+=T*al*ccl; T*=1-al; if(prem==0)prem=t; } t+=st; }
    float lo=smoothstep(2500,15000,max(prem,t0)); float3 nu=lerp(a,float3(.66,.84,.93)*(1-T),lo*.85); c=lerp(c,c*T+nu,smoothstep(.012,.035,y)); }
   if(y<0)c=lerp(float3(.58,.80,.92),float3(.05,.30,.48),saturate(-y*6));
   float so=saturate(dot(d,L)); c+=float3(1,.88,.62)*(pow(so,5)*.10+pow(so,28)*.16+pow(so,220)*.45+smoothstep(.9993,.9997,so)*1.2);
   return half4(c,1); }
 ENDHLSL } } }
