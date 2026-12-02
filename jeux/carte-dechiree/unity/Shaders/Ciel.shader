// Ciel de jour : bleu franc et cumulus ronds faits de boules posees sur une base plate. Ecrit pour Unity.
Shader "Ile/Ciel" { SubShader { Tags{"Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox"} Cull Off ZWrite Off
 Pass { HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #include "Base.hlsl"
  struct V{float4 pos:SV_POSITION;float3 d:TEXCOORD0;};
  V vert(float4 p:POSITION){V o;o.pos=TransformObjectToHClip(p.xyz);o.d=p.xyz;return o;}
  // un nuage = douze boules ; renvoie densite (x) et lumiere (y)
  float2 Nuage(float2 q,float g){ float2 r=float2(0,0); float m=9; float lum=0; for(int k=0;k<14;k++){ float a=Alea(float2(g,k)),b=Alea(float2(g+31,k)),c=Alea(float2(g+57,k)); float x=(a-.5)*2; float ra=lerp(.16,.36,c)*(1.15-abs(x)*.75); float2 ce=float2(x*.95,ra*.55+b*.42*(1-x*x)); float d=length((q-ce)/float2(1,.9))-ra; if(d<m){m=d; float2 nn=(q-ce)/ra; lum=dot(nn,normalize(float2(-.5,.85)));} }
   float base=q.y; m=max(m,-base-.02+.03*sin(q.x*9+g)); m+=(Vag(q*9+g*3)-.5)*.05; return float2(m,lum*.5+.5+q.y*.25); }
  half4 frag(V i):SV_Target{ float3 d=normalize(i.d); float y=d.y;
   float3 c=lerp(float3(.62,.83,.94),float3(.16,.46,.88),smoothstep(0,.30,y)); c=lerp(c,float3(.03,.17,.60),smoothstep(.22,.9,y));
   float az=atan2(d.x,d.z)/6.2831853+.5; float al=asin(saturate(y));
   for(int r=0;r<3;r++){ float nb=r==0?14:r==1?9:6; float h0=r==0?.035:r==1?.13:.30; float te=r==0?.050:r==1?.105:.16; float u=az*nb+_Time.y*.0012*(r+1); float ib=floor(u);
    for(int s=-1;s<=1;s++){ float id=fmod(ib+s+nb*4,nb); float g=id+r*40; if(Alea(float2(g,9))<(r==2?.45:.2))continue; float cx=ib+s+.5+(Alea(float2(g,5))-.5)*.5; float t=te*lerp(.6,1.25,Alea(float2(g,6))); float hh=h0+(Alea(float2(g,7))-.5)*.06;
     float2 q=float2((u-cx)/nb*6.2831853,(al-hh))/t; q.x*=.62; if(abs(q.x)>1.5||q.y<-.4||q.y>1.4)continue; float2 N=Nuage(q,g);
     float a=1-smoothstep(-.012,.012,N.x); float3 n=lerp(float3(.50,.63,.84),float3(.80,.87,.95),smoothstep(.25,.50,N.y)); n=lerp(n,float3(1,.985,.94),smoothstep(.56,.70,N.y)); n=lerp(n,float3(.66,.84,.94),r==0?.35:r==1?.12:0); c=lerp(c,n,a); } }
   if(y<0)c=lerp(float3(.62,.83,.94),float3(.05,.30,.48),saturate(-y*6));
   float so=saturate(dot(d,_MainLightPosition.xyz)); c+=float3(1,.88,.6)*(pow(so,10)*.14+smoothstep(.9986,.9993,so)*1.3);
   return half4(c,1); }
 ENDHLSL } } }
