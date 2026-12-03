// Personnage : peinture a la main par le code selon la matiere (peau, tissu, cuir, metal, poil, oeil, plume), lumiere physique, lueur sous la peau.
Shader "Ile/Perso" { Properties { _Dummy("x",Float)=0 _Mtissu("t",2D)="gray"{} _Mcuir("c",2D)="gray"{} _Mpoil("p",2D)="gray"{} _Mpeau("k",2D)="gray"{} }
 SubShader { Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
 HLSLINCLUDE
 #include "Base.hlsl"
 CBUFFER_START(UnityPerMaterial)
 float _Dummy;
 CBUFFER_END
 float4 _Ratio[16]; float _Vis[32]; float _Perso;
 TEXTURE2D(_Mtissu);TEXTURE2D(_Mcuir);TEXTURE2D(_Mpoil);TEXTURE2D(_Mpeau);SAMPLER(sampler_Mtissu);
 ENDHLSL
 Pass { Tags{"LightMode"="UniversalForward"} Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
  #pragma multi_compile _ _SHADOWS_SOFT
  #pragma multi_compile _ _SCREEN_SPACE_OCCLUSION
  #pragma multi_compile_fog
  #pragma multi_compile _ _ADDITIONAL_LIGHTS
  #pragma multi_compile _ _FORWARD_PLUS _CLUSTER_LIGHT_LOOP
  struct A{float4 p:POSITION;float3 n:NORMAL;float2 a:TEXCOORD0;float2 b:TEXCOORD1;float4 c:COLOR;float2 d:TEXCOORD2;float2 e:TEXCOORD3;float2 g:TEXCOORD4;};
  struct V{float4 pos:SV_POSITION;float2 a:TEXCOORD0;float2 b:TEXCOORD1;float3 w:TEXCOORD2;float3 n:TEXCOORD3;float4 c:COLOR;float f:TEXCOORD5;float3 o:TEXCOORD6;float3 m:TEXCOORD7;};
  V vert(A i){V o;o.w=TransformObjectToWorld(i.p.xyz);o.pos=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);o.o=float3(i.a.x,i.d.x,i.a.y);o.m=float3(i.d.y,i.e.x,i.e.y);o.a=float2(i.a.x+i.d.x*.7,i.a.y);o.b=i.b;o.c=i.c; if(_Perso>.5){ o.c.rgb*=_Ratio[(int)(i.g.x+.5)].rgb; if(_Vis[(int)(i.g.y+.5)]<.5)o.pos=float4(3,3,3,1); }o.f=ComputeFogFactor(o.pos.z);return o;}
  float3 Relief(float3 n,float3 w,float h){ float3 dx=ddx(w),dy=ddy(w); float3 r1=cross(dy,n),r2=cross(n,dx); float de=dot(dx,r1); float3 g=sign(de)*(ddx(h)*r1+ddy(h)*r2); return normalize(abs(de)*n-g); }
  #define TRI(T,e) (W.x*SAMPLE_TEXTURE2D_BIAS(T,sampler_Mtissu,i.o.yz/(e),-.5)+W.y*SAMPLE_TEXTURE2D_BIAS(T,sampler_Mtissu,i.o.xz/(e)+.37,-.5)+W.z*SAMPLE_TEXTURE2D_BIAS(T,sampler_Mtissu,i.o.xy/(e)+.71,-.5))
  float3 Rampe(float3 c,float t,float3 fo,float3 cl){ t=lerp(t,(floor(t*4)+.5)/4*.75+.125,_Toon*.8); float3 a=c*fo,b=c*cl+.010; return t<.5?lerp(a,c,smoothstep(0,1,t*2)):lerp(c,b,smoothstep(0,1,t*2-1)); }
  half4 frag(V i,FRONT_FACE_TYPE ff:FRONT_FACE_SEMANTIC):SV_Target{ float3 n=normalize(i.n); if(!IS_FRONT_VFACE(ff,true,false))n=-n; float3 c=i.c.rgb; float cu=i.c.a,ao=saturate(i.b.x),m=i.b.y; float2 u=i.a; float3 v=normalize(GetWorldSpaceViewDir(i.w)); float pres=1-smoothstep(3,14,distance(i.w,_WorldSpaceCameraPos)); float rug=.7,metal=0,sss=0;
   float bord=smoothstep(.56,.80,cu),creux=smoothstep(.46,.28,cu); float pin=lerp(Pinceau(u,26,.9),.5,_Toon*.8); float q=lerp(Vag(u*34),.5,_Toon*.8);
   float3 W=pow(abs(i.m)+.001,4); W/=dot(W,1); float4 x=.5; if(m<.05)x=TRI(_Mpeau,.17); else if(m<.15)x=TRI(_Mtissu,.30); else if(m<.25)x=TRI(_Mcuir,.22); else if(m>.35&&m<.45)x=TRI(_Mpoil,.13);
   if(m<.05){ c=Rampe(c,x.r,float3(.62,.48,.46),float3(1.32,1.24,1.14)); n=Relief(n,i.w,x.a*.0012*pres*(1-.5*_Toon)); c=lerp(c,c*float3(1.18,.66,.55),saturate(creux*.45+smoothstep(.75,.35,ao)*.32)); c=lerp(c,c*float3(1.16,1.10,1.0),bord*.5); float po=Vag(u*260); n=Relief(n,i.w,(po*.0006+Vag(u*90)*.0005)*pres); c*=lerp(1,.90+.2*po,pres*.5); rug=.46; sss=1; }
   else if(m<.15){ float tr=Vag(u*float2(330,60))*.5+Vag(u*float2(60,330))*.5; c=Rampe(c,x.r,float3(.40,.40,.50),float3(1.75,1.65,1.45)); n=Relief(n,i.w,x.a*.0013*pres*(1-.5*_Toon)); c=lerp(c,c*2.0+.016,bord*.85); c=lerp(c,c*float3(.36,.33,.46),creux*.85); n=Relief(n,i.w,tr*.0007*pres); rug=.88; }
   else if(m<.25){ c=Rampe(c,x.r,float3(.36,.30,.32),float3(2.0,1.75,1.45)); n=Relief(n,i.w,x.a*.0013*pres*(1-.5*_Toon)); c=lerp(c,c*2.1+float3(.03,.018,.008),bord*smoothstep(.25,.6,q)*.8); c=lerp(c,c*.4,creux*.7); n=Relief(n,i.w,(Vag(u*120)*.0009+Vag(u*40)*.0010)*pres); rug=lerp(.52,.72,q); }
   else if(m<.35){ c=lerp(c*.45,c,smoothstep(.2,.6,q*.6+ao*.4)); c=lerp(c,float3(.85,.52,.14),bord*.6); n=Relief(n,i.w,Vag(u*90)*.0008*pres); rug=.34; metal=.9; }
   else if(m<.45){ float f=Vag(u*float2(170,26)); c=Rampe(c,x.r,float3(.34,.24,.24),float3(2.1,1.75,1.30)); n=Relief(n,i.w,x.a*.0022*pres*(1-.4*_Toon)); c=lerp(c,c*2.3+float3(.02,.006,0),bord*.8); c=lerp(c,c*float3(.28,.22,.25),creux*.9); n=Relief(n,i.w,f*.0012*pres); rug=.62; }
   else if(m<.55){ rug=.07; c*=lerp(.62,1.05,smoothstep(.25,.75,ao)); }
   else { c*=.85+.3*Vag(u*float2(50,160)); rug=.75; }
   float cr=smoothstep(.25,1.0,ao); c*=lerp(m<.05?float3(.66,.50,.46):float3(.36,.30,.34),1,cr); float oc=lerp(.45,1,cr);
   Light l=GetMainLight(TransformWorldToShadowCoord(i.w)); float nl=dot(n,l.direction); float so=l.shadowAttenuation; float ss=1;
   #if defined(_SCREEN_SPACE_OCCLUSION)
   ss=SampleAmbientOcclusion(GetNormalizedScreenSpaceUV(i.pos));
   #endif
   float di=Cel(saturate(nl*.92+.08)*so); float3 dc=c*(1-metal*.8),f0=lerp(.045.xxx,c,metal); float h=n.y*.5+.5; float3 am=lerp(float3(.32,.22,.135),lerp(float3(.34,.40,.50),float3(.42,.56,.84),smoothstep(.5,1,h)),smoothstep(.1,.62,h))*.95; float o2=oc*lerp(.4,1,ss); am*=1+.34*sss; am+=float3(.11,.065,.04)*sss*(1+.8*saturate(1-c.r*4));
   float3 r=dc*(l.color*1.18*di+am*o2); r+=dc*float3(.38,.15,.085)*sss*l.color*(saturate(nl*.5+.5)*so-di)*.75; r+=dc*float3(.30,.12,.03)*saturate(di*(1-di)*4)*.20;
   float3 hv=normalize(v+l.direction); float nh=saturate(dot(n,hv)),nv=saturate(dot(n,v)),vh=saturate(dot(v,hv)); float a=rug*rug,a2=a*a; float d=a2/(3.1416*pow(nh*nh*(a2-1)+1,2)); float k=(rug+1)*(rug+1)/8; float g=1/((saturate(nl)*(1-k)+k)*(nv*(1-k)+k)); float3 F=f0+(1-f0)*pow(1-vh,5); r+=l.color*F*CelR(min(d*g*.25,8)*saturate(nl))*so;
   float3 rf=reflect(-v,n); float ho=smoothstep(-.25*rug-.05,.25*rug+.1,rf.y); float3 env=lerp(float3(.15,.12,.09),lerp(float3(.62,.78,.90),float3(.22,.46,.82),saturate(rf.y*1.3)),ho); float3 Fv=f0+(max(1-rug,f0)-f0)*pow(1-nv,5); r+=env*Fv*o2*lerp(1,.4,rug*(1-metal));
   float bo=pow(1-nv,3); bo=lerp(bo,smoothstep(.22,.34,bo),_Toon); r+=c*l.color*bo*so*saturate(nl+.35)*.45+c*float3(.25,.42,.75)*bo*.14*o2; r+=Lampes(dc,n,i.w,i.pos)*oc;
   return half4(MixFog(r,i.f),1); }
  ENDHLSL }
 Pass { Name "ShadowCaster" Tags{"LightMode"="ShadowCaster"} ColorMask 0 Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"
  float3 _LightDirection;
  float4 vert(float4 p:POSITION,float3 n:NORMAL,float2 g:TEXCOORD4):SV_POSITION{ if(_Perso>.5&&_Vis[(int)(g.y+.5)]<.5)return float4(3,3,3,1); return ApplyShadowClamping(TransformWorldToHClip(ApplyShadowBias(TransformObjectToWorld(p.xyz),TransformObjectToWorldNormal(n),_LightDirection)));}
  half4 frag():SV_Target{return 0;}
  ENDHLSL }
 Pass { Name "DepthOnly" Tags{"LightMode"="DepthOnly"} ColorMask R Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  float4 vert(float4 p:POSITION,float2 g:TEXCOORD4):SV_POSITION{ if(_Perso>.5&&_Vis[(int)(g.y+.5)]<.5)return float4(3,3,3,1); return TransformObjectToHClip(p.xyz); }
  half4 frag(float4 p:SV_POSITION):SV_Target{return p.z;}
  ENDHLSL }
 } }
