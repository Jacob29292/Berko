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
  float3 Relief(float3 n,float3 w,float h){ float3 dx=ddx(w),dy=ddy(w); float3 r1=cross(dy,n),r2=cross(n,dx); float de=dot(dx,r1); float3 g=sign(de)*(ddx(h)*r1+ddy(h)*r2); float lg=length(g)/max(abs(de),1e-12); g*=min(1,.55/max(lg,1e-4)); return normalize(abs(de)*n-g); }
  #define TRI(T,e) (W.x*SAMPLE_TEXTURE2D_BIAS(T,sampler_Mtissu,i.o.yz/(e),-.5)+W.y*SAMPLE_TEXTURE2D_BIAS(T,sampler_Mtissu,i.o.xz/(e)+.37,-.5)+W.z*SAMPLE_TEXTURE2D_BIAS(T,sampler_Mtissu,i.o.xy/(e)+.71,-.5))
  float3 Rampe(float3 c,float t,float3 fo,float3 cl){ t=lerp(.5,t,lerp(.14,.40,_Toon)); t=lerp(t,(floor(t*6)+.5)/6*.85+.075,_Toon*.20); float3 a=c*fo,b=c*cl+.010; return t<.5?lerp(a,c,smoothstep(0,1,t*2)):lerp(c,b,smoothstep(0,1,t*2-1)); }
  half4 frag(V i,FRONT_FACE_TYPE ff:FRONT_FACE_SEMANTIC):SV_Target{ float3 n=normalize(i.n); if(!IS_FRONT_VFACE(ff,true,false))n=-n; float3 c=i.c.rgb; float cu=i.c.a,ao=saturate(i.b.x),m=i.b.y; float2 u=i.a; float3 v=normalize(GetWorldSpaceViewDir(i.w)); float pres=1-smoothstep(3,14,distance(i.w,_WorldSpaceCameraPos)); float rug=.7,metal=0,sss=0;
   float bord=smoothstep(.56,.80,cu),creux=smoothstep(.46,.28,cu); float pin=lerp(Pinceau(u,26,.9),.5,_Toon*.4); float q=lerp(Vag(u*34),.5,_Toon*.3);
   float3 W=pow(abs(i.m)+.001,4); W/=dot(W,1); float4 x=.5; if(m<.05)x=TRI(_Mpeau,.17); else if(m<.15)x=TRI(_Mtissu,.30); else if(m<.25)x=TRI(_Mcuir,.22); else if(m>.35&&m<.45)x=TRI(_Mpoil,.13);
   if(m<.05){ c=Rampe(c,x.r,float3(.62,.48,.46),float3(1.32,1.24,1.14)); n=Relief(n,i.w,x.a*.0012*pres*(1-.05*_Toon)); c=lerp(c,c*float3(1.18,.66,.55),saturate(creux*.45+smoothstep(.75,.35,ao)*.32)); c=lerp(c,c*float3(1.16,1.10,1.0),bord*.5); float tac=smoothstep(.60,.74,Vag(i.o.xz*95+i.o.y*60))*smoothstep(.35,.6,Vag(i.o.xz*16)); c=lerp(c,c*float3(.80,.62,.52),tac*.55*pres*_Toon); float marb=Fbm(i.o.xz*22+i.o.y*17); c=lerp(c*lerp(float3(1.03,.95,.93),float3(1.06,.90,.86),_Toon),c*float3(.97,1.03,1.02),smoothstep(.35,.65,marb)); float rid=Vag(float2(i.o.x*34+Vag(i.o.xz*30)*3,i.o.z*190)); n=Relief(n,i.w,rid*.0007*pres*_Toon); float po=Vag(u*260); n=Relief(n,i.w,(po*.0006+Vag(u*90)*.0005)*pres*(.25+.75*_Toon)); c*=lerp(1,.90+.2*po,pres*.5); rug=.46; sss=1; }
   else if(m<.15){ float tr=Vag(u*float2(330,60))*.5+Vag(u*float2(60,330))*.5; c=Rampe(c,x.r,float3(.40,.40,.50),float3(1.75,1.65,1.45)); n=Relief(n,i.w,x.a*.0003*pres*(1-.05*_Toon)); c=lerp(c,c*lerp(1.55,2.0,_Toon)+.016,bord*lerp(.60,.85,_Toon)); c=lerp(c,c*lerp(float3(.58,.54,.66),float3(.36,.33,.46),_Toon),creux*.85); n=Relief(n,i.w,tr*.0002*pres); float2 tq=float2(i.o.x+i.o.y*.8,i.o.z)*620; float tra=sin(tq.x)*sin(tq.y); float ptr=1-smoothstep(1.2,4.5,distance(i.w,_WorldSpaceCameraPos));  float use=.45*smoothstep(.58,.76,Fbm(i.o.xz*13+i.o.y*9)+bord*.18); float lu=dot(c,float3(.3,.59,.11)); c=lerp(c,lerp(c,lu.xxx*float3(1.25,1.15,1.0),.45)*1.25,use*.22*_Toon); float sa=smoothstep(.55,.75,Fbm(i.o.xz*5+7))*smoothstep(1.15,.35,i.o.z); c=lerp(c,c*float3(.62,.52,.42),sa*.30*_Toon); rug=.90; }
   else if(m<.25){ c=Rampe(c,x.r,float3(.36,.30,.32),float3(2.0,1.75,1.45)); n=Relief(n,i.w,x.a*.0005*pres*_Toon); c=lerp(c,c*2.1+float3(.03,.018,.008),bord*lerp(.55,smoothstep(.25,.6,q),_Toon)*.8); c=lerp(c,c*lerp(.6,.4,_Toon),creux*.7); float2 cu2=float2(i.o.x+i.o.y,i.o.z)*70; float2 cw=cu2+float2(Vag(cu2*.6),Vag(cu2*.6+5))*1.4; float cra=min(abs(Vag(cw)-.5),abs(Vag(cw*1.9+3)-.5)); cra=smoothstep(.055,.0,cra)*smoothstep(.4,.65,Vag(cu2*.16)); c*=1-.12*cra*pres*_Toon; n=Relief(n,i.w,_Toon*(Vag(u*40)*.0006-cra*.0004)*pres*(1-smoothstep(.8,2.2,distance(i.w,_WorldSpaceCameraPos)))); rug=lerp(.56,.74,q); }
   else if(m<.35){ c=lerp(c*.45,c,smoothstep(.2,.6,q*.6+ao*.4)); c=lerp(c,float3(.85,.52,.14),bord*.6); n=Relief(n,i.w,Vag(u*90)*.0008*pres); rug=.34; metal=.9; }
   else if(m<.45){ float f=Vag(u*float2(170,26)); c=Rampe(c,x.r,float3(.34,.24,.24),float3(2.1,1.75,1.30)); n=Relief(n,i.w,x.a*.0022*pres*1.15*_Toon); c=lerp(c,c*lerp(1.65,2.3,_Toon)+float3(.02,.006,0),bord*lerp(.6,.8,_Toon)); c=lerp(c,c*lerp(float3(.52,.44,.50),float3(.28,.22,.25),_Toon),creux*.9); { float lh=dot(c,float3(.3,.59,.11)); c=lerp(lerp(lh.xxx,c,1.18)*.74,c,_Toon); } float fi=Vag(float2(u.x*520+Vag(u*40)*6,u.y*38)); c*=lerp(1,.90+.20*fi,pres*.8*_Toon); n=Relief(n,i.w,(f*.0005+fi*.0003)*pres*_Toon); rug=.50; }
   else if(m<.55){ rug=.06; // oeil dessine au pixel : blanc veine, iris strie avec anneau, pupille, reflet
     float sg=i.o.x>0?1:-1; float3 e=normalize(i.o-float3(sg*.0365,-.0805,1.650)); float an=degrees(acos(clamp(-e.y*.985-sg*e.x*.05,-1,1))); float th=atan2(e.z,e.x); float fw=max(fwidth(an),.4); float3 ir=float3(.055,.34,.33)*(_Perso>.5?_Ratio[10].rgb:1); float st2=Vag(float2(th*9,an*.10))*.6+Vag(float2(th*23,an*.25+4))*.4; float3 ic=ir*lerp(.45,1.75,st2)*lerp(1.35,.60,smoothstep(16,34,an)); ic=lerp(ic,ir*.18,smoothstep(29,34,an)); ic=lerp(ic,float3(.50,.30,.08)*(.4+ir),smoothstep(21,15,an)*.45);
     float3 bl=float3(.80,.76,.69)*lerp(1,.80,smoothstep(45,85,an)); float ve=smoothstep(.06,.0,abs(Vag(float2(th*6+an*.05,an*.12))-.5))*smoothstep(42,70,an); bl=lerp(bl,float3(.70,.30,.24),ve*.30+smoothstep(60,90,an)*.22); c=lerp(ic,bl,smoothstep(34-fw,36+fw,an)); c=lerp(float3(.004,.004,.006),c,smoothstep(14-fw,15+fw,an)); float2 rq=e.xz-float2(.20,.30); c=lerp(c,1.5,1-smoothstep(.095,.13,length(rq))); c=lerp(c,.75,(1-smoothstep(.03,.06,length(e.xz-float2(-.16,-.20))))*.6); c*=lerp(.55,1.05,smoothstep(.25,.75,ao)); }
   else { c*=.85+.3*Vag(u*float2(50,160)); rug=.75; }
   float cr=smoothstep(.25,1.0,ao); c*=lerp(m<.05?float3(.72,.56,.54):lerp(float3(.52,.46,.56),float3(.36,.30,.34),_Toon),1,cr); float oc=lerp(.45,1,cr);
   Light l=GetMainLight(TransformWorldToShadowCoord(i.w)); float nl=dot(n,l.direction); float so=l.shadowAttenuation; float ss=1;
   #if defined(_SCREEN_SPACE_OCCLUSION)
   ss=SampleAmbientOcclusion(GetNormalizedScreenSpaceUV(i.pos));
   #endif
   float di=Cel(saturate(nl*.92+.08)*so); float3 dc=c*(1-metal*.8),f0=lerp(.045.xxx,c,metal); float h=n.y*.5+.5; float3 am=lerp(lerp(lerp(float3(.44,.38,.40),float3(.46,.48,.62),smoothstep(.15,.6,h)),float3(.52,.64,.90),smoothstep(.5,1,h)),lerp(float3(.32,.22,.135),lerp(float3(.34,.40,.50),float3(.42,.56,.84),smoothstep(.5,1,h)),smoothstep(.1,.62,h))*.95,_Toon); float o2=oc*lerp(.4,1,ss); am*=1+.34*sss; am+=float3(.11,.065,.04)*sss*(1+.8*saturate(1-c.r*4));
   float3 r=dc*(l.color*1.18*di+am*o2); r+=dc*float3(.38,.15,.085)*sss*l.color*(saturate(nl*.5+.5)*so-di)*.75; r+=dc*float3(.30,.12,.03)*saturate(di*(1-di)*4)*.20;
   float3 hv=normalize(v+l.direction); float nh=saturate(dot(n,hv)),nv=saturate(dot(n,v)),vh=saturate(dot(v,hv)); float a=rug*rug,a2=a*a; float d=a2/(3.1416*pow(nh*nh*(a2-1)+1,2)); float k=(rug+1)*(rug+1)/8; float g=1/((saturate(nl)*(1-k)+k)*(nv*(1-k)+k)); float3 F=f0+(1-f0)*pow(1-vh,5); r+=l.color*F*CelR(min(d*g*.25,8)*saturate(nl))*so;
   float3 rf=reflect(-v,n); float ho=smoothstep(-.25*rug-.05,.25*rug+.1,rf.y); float3 env=lerp(float3(.15,.12,.09),lerp(float3(.62,.78,.90),float3(.22,.46,.82),saturate(rf.y*1.3)),ho); float3 Fv=f0+(max(1-rug,f0)-f0)*pow(1-nv,5); r+=env*Fv*o2*lerp(1,.4,rug*(1-metal));
   float bo=pow(1-nv,3); bo=lerp(bo,smoothstep(.22,.34,bo),_Toon); r+=c*l.color*bo*so*saturate(nl+.35)*.45+c*float3(.25,.42,.75)*bo*.14*o2; float vo=1-_Toon; r*=lerp(1,lerp(float3(1,1,1),float3(.84,.94,1.16),(1-di)*(1-metal)*(1-sss*.6)),vo); r+=vo*dc*l.color*float3(.28,.17,.10)*saturate(.35-n.y*.65)*o2*.55; r+=vo*env*pow(1-nv,4)*.14*o2*(1-metal); r+=Lampes(dc,n,i.w,i.pos)*oc;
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
