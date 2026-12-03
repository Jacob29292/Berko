// Navire : bois peint par le code (fil, aretes usees, creux), peinture ecaillee, or, fer, corde, voile translucide.
Shader "Ile/Navire" { Properties { _Genre("genre",Float)=0 _Embleme("embleme",2D)="black"{} _Force("force embleme",Float)=0 _Voile("teinte voile",Color)=(.80,.70,.50,1) _Encre("encre",Color)=(.02,.16,.17,1) _Bande("bande",Float)=0 _Planches("planches",2D)="gray"{} [Normal]_PlanchesN("planches normale",2D)="bump"{} _Pli("pli",Float)=0 _Toile("toile",Vector)=(1,1,0,0) _Avant("avant",Vector)=(0,0,-1,0) _Teinte("teinte",Color)=(1,1,1,1) }
 SubShader { Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
 HLSLINCLUDE
 #include "Base.hlsl"
 CBUFFER_START(UnityPerMaterial)
 float _Genre,_Force,_Bande,_Pli; float4 _Toile,_Avant; float4 _Voile,_Encre,_Teinte;
 CBUFFER_END
 // x = part de toile dehors, y = gonflement
 float3 Plier(float3 w,float2 b){ if(_Pli<.5)return w; float k=lerp(.07,1,_Toile.x),g=min(k,lerp(.48,1.0,saturate(_Toile.y))); float3 f=normalize(float3(_Avant.x,0,_Avant.z)+float3(0,0,1e-5)); w.y+=b.x*(1-k); w-=f*b.y*(1-g); float ro=(1-k)*(1-k); float3 la=float3(f.z,0,-f.x); float lx=dot(w,la); float an=b.x*4.6; float rl=.30*(.82+.18*sin(lx*3.1))*saturate(b.x*3); w.y+=ro*(rl*(cos(an)-1)*.75+.10*sin(lx*3.1)); w+=f*ro*(rl*sin(an)*.9+.10); return w; }
 TEXTURE2D(_Embleme);SAMPLER(sampler_Embleme); TEXTURE2D(_Planches);SAMPLER(sampler_Planches); TEXTURE2D(_PlanchesN);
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
  struct A{float4 p:POSITION;float3 n:NORMAL;float2 a:TEXCOORD0;float2 b:TEXCOORD1;float4 c:COLOR;};
  struct V{float4 pos:SV_POSITION;float2 a:TEXCOORD0;float2 b:TEXCOORD1;float3 w:TEXCOORD2;float3 n:TEXCOORD3;float4 c:COLOR;float f:TEXCOORD5;float3 ob:TEXCOORD6;};
  float3 Vent(float3 w,float3 n,float2 u){ float t=_Time.y; if(_Genre>6.5&&_Genre<7.5){ float b=lerp(.15,1,_Toile.x)*sin(3.1416*saturate(u.x))*sin(3.1416*saturate(u.y)); float o=sin(t*1.1+w.x*.12+w.z*.12)*.16+sin(t*3.1+u.x*9+u.y*5)*.045+sin(t*4.7-u.x*14+u.y*8)*.022; w+=n*o*b; } else if(_Genre>7.5&&_Genre<8.5){ float k=saturate(u.x/4); w+=n*(sin(t*5-u.x*3.2)*.28+sin(t*8.3-u.x*5)*.10)*k; w.y+=sin(t*3.7-u.x*2.4)*.12*k; } return w; }
  V vert(A i){V o;o.n=TransformObjectToWorldNormal(i.n);o.w=Plier(Vent(TransformObjectToWorld(i.p.xyz),o.n,i.a),i.b);o.pos=TransformWorldToHClip(o.w);o.n=TransformObjectToWorldNormal(i.n);o.a=i.a;o.b=i.b;o.c=i.c;o.ob=i.p.xyz;o.f=ComputeFogFactor(o.pos.z);return o;}
  float2 Fil(float2 u,float h){ float2 q=u+h*13; float on=Vag(q*float2(.9,3))*.22; float2 g=float2(q.x*.55,(q.y+on)*9); float a=Vag(g),b=Vag(g*float2(2.1,2.7)+5); return float2(a*.6+b*.4,Vag(q*float2(.35,2.2)+9)); }
  // normale de la sculpture, repere tire des derivees des coordonnees
  float3 Sculpte(float3 n,float3 w,float2 u,float force){ float3 m=UnpackNormal(SAMPLE_TEXTURE2D(_PlanchesN,sampler_Planches,u/2.8)); m.xy*=force*(1-.10*_Toon)*(1-.62*smoothstep(3,16,distance(w,_WorldSpaceCameraPos))); float3 p1=ddx(w),p2=ddy(w); float2 u1=ddx(u),u2=ddy(u); float3 q2=cross(p2,n),q1=cross(n,p1); float3 T=q2*u1.x+q1*u2.x,B=q2*u1.y+q1*u2.y; float iv=rsqrt(max(max(dot(T,T),dot(B,B)),1e-12)); return normalize(T*iv*m.x+B*iv*m.y+n*m.z); }
  float3 Rampe(float3 c,float t){ t=lerp(t,(floor(t*5)+.5)/5*.80+.10,_Toon*.22); float3 a=c*float3(.22,.13,.12),b=c*float3(2.0,1.70,1.18)+float3(.026,.016,.004); return t<.5?lerp(a,c,smoothstep(0,1,t*2)):lerp(c,b,smoothstep(0,1,t*2-1)); }
  // lumiere du navire : soleil, ciel, rebond du pont, reflet
  float3 Eclairer(float3 c,float3 n,float3 v,V i,Light l,float ao,float rug,float metal){ float nl=dot(n,l.direction); float so=l.shadowAttenuation; float di=Cel(saturate(nl*.94+.06)*so); float ss=1;
   #if defined(_SCREEN_SPACE_OCCLUSION)
   ss=SampleAmbientOcclusion(GetNormalizedScreenSpaceUV(i.pos));
   #endif
   float3 dc=c*(1-metal*.80),f0=lerp(.045.xxx,c,metal); float h=n.y*.5+.5; float3 am=lerp(lerp(lerp(float3(.44,.38,.40),float3(.46,.48,.62),smoothstep(.15,.6,h)),float3(.52,.64,.90),smoothstep(.5,1,h))*.82,lerp(float3(.30,.205,.125),lerp(float3(.34,.40,.50),float3(.40,.55,.84),smoothstep(.5,1,h)),smoothstep(.1,.62,h))*.92,_Toon); float oc=lerp(lerp(.45,1,ao),ao,_Toon)*lerp(lerp(.60,.35,_Toon),1,ss);
   float3 r=dc*(l.color*1.18*di+am*oc); r+=dc*float3(.30,.12,.03)*saturate(di*(1-di)*4)*.22;
   float3 hv=normalize(v+l.direction); float nh=saturate(dot(n,hv)),nv=saturate(dot(n,v)),vh=saturate(dot(v,hv)); float a=rug*rug,a2=a*a; float d=a2/(3.1416*pow(nh*nh*(a2-1)+1,2)); float k=(rug+1)*(rug+1)/8; float g=1/((saturate(nl)*(1-k)+k)*(nv*(1-k)+k)); float3 F=f0+(1-f0)*pow(1-vh,5); r+=l.color*F*CelR(min(d*g*.25,6)*saturate(nl))*so*lerp(.35,1,ss);
   float3 rf=reflect(-v,n); float ho=smoothstep(-.25*rug-.05,.25*rug+.1,rf.y); float3 env=lerp(float3(.15,.12,.09),lerp(float3(.62,.78,.90),float3(.22,.46,.82),saturate(rf.y*1.3)),ho); env*=lerp(1,lerp(.12,1,smoothstep(-.75,-.15,n.y)),1-_Toon); float3 Fv=f0+(max(1-rug,f0)-f0)*pow(1-nv,5); r+=env*Fv*oc*oc*lerp(1,.35,rug*(1-metal));
   // rendu volume : ombre bleue, rebond chaud du pont, voile de reflet large, liseré de ciel
   float vo=1-_Toon; float omb=1-di; r*=lerp(1,lerp(float3(1,1,1),float3(.80,.92,1.20),omb*(1-metal)),vo); r+=vo*dc*l.color*float3(.30,.17,.09)*saturate(.35-n.y*.65)*oc*.55;
   float a3=.55; float d3=a3*a3/(3.1416*pow(nh*nh*(a3*a3-1)+1,2)); r+=vo*l.color*(1-metal)*.020*d3*saturate(nl)*so; r+=vo*env*pow(1-nv,4)*.16*oc*(1-metal);
   if(metal>.3){ float3 es=lerp(float3(.30,.24,.20),lerp(float3(.95,.93,.86),float3(.30,.52,.86),smoothstep(0,.5,rf.y)),smoothstep(-.10,.06,rf.y)); es+=l.color*pow(saturate(dot(rf,l.direction)),lerp(60,12,rug))*1.6*so; r+=vo*f0*es*lerp(.55,1,1-rug)*metal*lerp(.5,1,oc); }
   r+=Lampes(dc,n,i.w,i.pos)*ao; return MixFog(r,i.f); }
  // relief : la hauteur h (en metres) penche la normale
  float3 Relief(float3 n,float3 w,float h){ float3 dx=ddx(w),dy=ddy(w); float3 r1=cross(dy,n),r2=cross(n,dx); float de=dot(dx,r1); float3 g=sign(de)*(ddx(h)*r1+ddy(h)*r2); float lg=length(g)/max(abs(de),1e-12); g*=min(1,.45/max(lg,1e-4)); return normalize(abs(de)*n-g); }
  // jour qui entre dans la cabine : taches molles projetees par les cinq fenetres de poupe et les quatre de flanc
  float Carre(float2 d,float2 e,float f){ d=smoothstep(e+f,e-f,abs(d)); return d.x*d.y; }
  float3 Jour(float3 o,float3 n){ if(o.z<6.9||o.z>17.3||o.y<2.45||o.y>5.95||abs(o.x)>4.6)return 0; float3 r=0; float3 d=normalize(float3(.10,-.50,-1)); float t=(o.z-16.95)/d.z; if(t>0){ float3 q=o-d*t; float f=.05+t*.022; float m=0; for(int k=-2;k<=2;k++)m+=Carre(q.xy-float2(k*1.35,4.25),float2(.46,.86),f); m*=1-.55*smoothstep(.05+f,0,abs(q.y-4.25))*step(abs(q.y-4.25),.2); r+=float3(.95,1.02,1.0)*m*saturate(dot(n,-d)*.85+.15)*exp(-t*.10)*2.6; }
   for(int s=-1;s<=1;s+=2){ float3 e=normalize(float3(-s,-.62,-.10)); float u=(o.x-s*4.15)/e.x; if(u>0){ float3 q=o-e*u; float f=.06+u*.03; float m=Carre(q.zy-float2(13.6,4.25),float2(.55,.50),f)+Carre(q.zy-float2(10.6,4.25),float2(.55,.50),f); r+=float3(.75,.90,1.0)*m*saturate(dot(n,-e)*.85+.15)*exp(-u*.14)*1.9; } }
   return r+float3(.46,.50,.52)*saturate(n.z*.35+.65); }
  half4 frag(V i,FRONT_FACE_TYPE ff:FRONT_FACE_SEMANTIC):SV_Target{ float3 n=normalize(i.n); if(!IS_FRONT_VFACE(ff,true,false))n=-n; float3 c=i.c.rgb*_Teinte.rgb; float us=saturate(i.c.a),ao=_Pli>.5?1:saturate(i.b.x),h=_Pli>.5?.37:i.b.y; float G=_Genre; float3 v=normalize(GetWorldSpaceViewDir(i.w)); float spec=0,pui=20; float loin=1-smoothstep(18,70,distance(i.w,_WorldSpaceCameraPos));
   Light l=GetMainLight(TransformWorldToShadowCoord(i.w));
   float rug=.7,metal=0;
   if(G<1.5){ float4 m=SAMPLE_TEXTURE2D_BIAS(_Planches,sampler_Planches,i.a/2.8,-.6); float t=m.r; float gr=Vag(i.a*3+h*40); n=Sculpte(n,i.w,i.a,.30*_Toon); ao*=lerp(1,m.g,.15*_Toon); t=lerp(.5,t,lerp(.16,.42,_Toon)); float larg=Vag(float2(i.a.x*.55+h*31,h*57)); t=saturate(t+(larg-.5)*.20); float fin2=(1-smoothstep(3,12,distance(i.w,_WorldSpaceCameraPos)))*saturate(1.4-fwidth(i.a.y)*220); float vei=.5,pore=0; if(fin2>.01){ vei=Vag(float2(i.a.x*2.2+h*9,i.a.y*170+Vag(i.a*float2(1.3,6))*5)); pore=smoothstep(.70,.86,Vag(float2(i.a.x*9,i.a.y*260+h*71))); } t=saturate(t+((vei-.5)*.12-pore*.06)*fin2*_Toon); n=Relief(n,i.w,_Toon*(vei*.0007-pore*.0006)*(1-smoothstep(.8,3.2,distance(i.w,_WorldSpaceCameraPos))));
     if(G>.5){ float ecl=smoothstep(lerp(.74,.56,_Toon),lerp(.78,.66,_Toon),m.b*.55+(1-m.a)*.36+Fbm(i.a*float2(.8,2.2)+h*31)*.42+us*.16-.06); float3 pe=lerp(lerp(c*.78,c*.42,_Toon),lerp(c*1.30,c*1.42,_Toon)+.008,smoothstep(.1,.95,t)); pe*=lerp(lerp(.82,1.18,Alea(float2(h*77,5))),1,_Toon); pe=lerp(pe+us*smoothstep(.2,.8,us)*(pe*.6+.02),pe,_Toon); float3 nu=Rampe(float3(.30,.165,.075),t); float bor=smoothstep(.40,.56,m.b*.55+(1-m.a)*.36+Fbm(i.a*float2(.8,2.2)+h*31)*.42+us*.16-.06)*(1-ecl); pe*=1+bor*.30; c=lerp(pe,nu,ecl); rug=lerp(.46,.78,ecl); }
     else { { float lu0=dot(c,float3(.3,.59,.11)); float3 bo=lerp(c,lu0*float3(1.46,.95,.60),.50); bo=pow(max(bo,1e-4),1.12)*.80; float gd=Vag(float2(i.a.x*.7+h*31,i.a.y*2.4+h*17)); bo*=lerp(float3(.80,.80,.90),float3(1.16,1.10,1.0),smoothstep(.25,.75,gd)); c=lerp(bo,c,_Toon); } c*=lerp(lerp(float3(.93,.95,1.0),float3(1.05,1.0,.95),Alea(float2(h*613,7)))*lerp(.90,1.10,Alea(float2(h*211,3))),lerp(float3(.86,.90,1.0),float3(1.12,1.0,.86),Alea(float2(h*613,7))),_Toon); c=Rampe(c,saturate(t+us*.20*smoothstep(.3,.65,gr))); float gris=saturate(n.y*1.4-.35)*smoothstep(.35,.75,Fbm(i.w.xz*.5+h*3)); float lu=dot(c,float3(.3,.59,.11)); c=lerp(c,lu*float3(1.10,1.04,.95)*1.12,gris*.30); float sal=smoothstep(.85,.45,ao*m.g); c=lerp(c,c*float3(.46,.40,.36),sal*smoothstep(.25,.7,Fbm(i.a*float2(1.5,6)+h*9))*.75*_Toon); rug=lerp(.62,lerp(.80,.42,m.a)+.10*(vei-.5),_Toon); c=lerp(c*1.0+us*smoothstep(.2,.8,us)*(c*.75+.018),c,_Toon); }
     // coque : mouille, algues et coulures pres de la flottaison (les pieces sans pivot sont en repere navire)
     float hau=i.ob.y+.35*(Vag(i.ob.zy*float2(.9,.5))-.5); if(abs(i.ob.x)>1.0||abs(i.ob.z)>11){ float mou=smoothstep(1.35,.25,hau); c*=lerp(1,.62,mou*.8); c=lerp(c,float3(.035,.075,.030),smoothstep(.75,-.15,hau)*smoothstep(.2,.9,Fbm(i.ob.zy*float2(1.4,2.4)))*lerp(.28,.45,_Toon)); float cou=smoothstep(.62,.85,Vag(float2(i.ob.z*4.5,i.ob.y*.35)))*smoothstep(4.4,2.2,i.ob.y); c*=1-lerp(.10,.42,_Toon)*cou; float sel=smoothstep(.55,.80,Fbm(i.ob.zy*float2(.8,1.9)+11))*smoothstep(2.6,1.0,hau)*smoothstep(.2,.9,hau); c=lerp(c,float3(.46,.44,.38),sel*lerp(.10,.30,_Toon)); float rou=smoothstep(.72,.90,Vag(float2(i.ob.z*2.6+5,i.ob.y*.22)))*smoothstep(5.2,3.2,i.ob.y)*smoothstep(1.2,2.4,i.ob.y); c=lerp(c,float3(.19,.065,.018),rou*lerp(.06,.38,_Toon)); c*=lerp(lerp(.92,1.08,Fbm(i.ob.zy*float2(.16,.45)+3)),lerp(.80,1.14,Fbm(i.ob.zy*float2(.16,.45)+3)),_Toon); rug=lerp(rug,.30,mou*.8); } }
   else if(G<2.5){ float t=Vag(i.a*5+h*9); float pat=smoothstep(.38,.70,Fbm(i.w.xz*2.6+i.w.y*3.1)+(1-ao)*.35); c=lerp(c*float3(1.10,1.02,.92),c*lerp(float3(.55,.44,.34),float3(.34,.27,.20),_Toon),pat*lerp(.45,.75,_Toon)); float ray=smoothstep(.80,.92,Vag(float2(i.a.x*90,i.a.y*7+h*30))); c*=1+.35*ray*(1-pat); n=Relief(n,i.w,Vag(i.w.xz*26+i.w.y*31)*.0005*loin); rug=.40; c=lerp(c,float3(.80,.46,.11),us*.6*smoothstep(.2,.6,t)); rug=lerp(lerp(.44,.62,pat),.28,us*.7);metal=.85; rug*=lerp(.72,1,_Toon); }
   else if(G<3.5){ float3 o=i.ob; float t=Vag(i.a*6+h*9); float gra=Vag(o.zy*46+o.x*37)*.6+Vag(o.xz*83+o.y*71)*.4; n=Relief(n,i.w,(gra*.0006)*loin*_Toon); c=lerp(float3(.020,.022,.027),float3(.075,.078,.084),smoothstep(.3,.75,lerp(t*.45+.28,t*.6+gra*.4,_Toon)))*lerp(.8,1.2,Alea(float2(h*77,3)));
     float ro=smoothstep(.54,.70,Fbm(float2(o.z*2.4+o.x*1.7,o.y*3.1+h*7))+(1-ao)*.22-us*.10); c=lerp(c,lerp(float3(.075,.028,.012),float3(.26,.095,.028),gra),ro*lerp(.16,.62,_Toon)); c*=lerp(float3(1.15,1.2,1.35),1,_Toon); float cou=smoothstep(.66,.86,Vag(float2(o.z*9+o.x*7,o.y*1.3)))*smoothstep(.3,.8,t); c=lerp(c,float3(.17,.06,.02),cou*.30*_Toon); float ar=us*lerp(.16,smoothstep(.25,.6,gra+.15),_Toon); c=lerp(c,float3(.26,.255,.25),ar*.75); rug=lerp(lerp(.46,.82,ro),.32,ar); metal=lerp(.75,.15,ro); }
   else if(G<4.5){ c*=.88+.24*Vag(float2(i.a.x*30,i.a.y*40)); rug=.9; }
   else if(G<5.5){ c*=.9+.2*Vag(i.a*9); float2 dq=i.ob.xz-float2(1.25,10.0); float dr=length(dq); if(dr<.33){ // cadran de boussole : papier vieilli, cercles, graduations, rose a huit pointes
     float da=atan2(dq.x,dq.y)/6.28318; float fw=max(fwidth(dr),.0008); float3 pa=float3(.44,.33,.185)*(.80+.35*Fbm(dq*14))*lerp(1,.55,smoothstep(.18,.30,dr)); float en=0; en=max(en,1-smoothstep(.003,.003+fw,abs(dr-.265))); en=max(en,1-smoothstep(.002,.002+fw,abs(dr-.215))); float gr=abs(frac(da*32)-.5)*2; en=max(en,smoothstep(.80,.88,gr)*step(.218,dr)*step(dr,.262)); float p4=abs(frac(da*4+.5)-.5)*2,p8=abs(frac(da*4)-.5)*2; float et=step(dr,.205*pow(saturate(1-p4*1.0),2.2)+.012); float et2=step(dr,.130*pow(saturate(1-p8*1.0),2.2)+.012); float dem=step(.5,frac(da*4)); pa=lerp(pa,lerp(float3(.30,.10,.035),float3(.34,.24,.12),dem),et2*.9); pa=lerp(pa,lerp(float3(.02,.085,.085),float3(.40,.28,.12),dem),et); c=lerp(pa,float3(.045,.028,.018),en*.85); rug=.85; } }
   else if(G>9.5&&G<10.5){ float nv=saturate(dot(n,v)); float vac=.88+.12*sin(_Time.y*9+i.w.x*7)*sin(_Time.y*5.3+i.w.z); float coe=pow(nv,2.2); float3 ve=lerp(float3(.30,.105,.018),float3(1.15,.50,.10),coe)*vac; ve+=float3(2.6,1.7,.65)*pow(nv,9)*vac; float cr2=smoothstep(.45,.75,Fbm(float2(i.a.x*9,i.w.x*4+i.w.z*4))); ve*=lerp(1,.62,cr2*.6); float3 rf=reflect(-v,n); ve+=lerp(float3(.2,.3,.4),float3(.6,.8,1),saturate(rf.y))*pow(1-nv,4)*.6; float3 hv=normalize(v+l.direction); ve+=l.color*pow(saturate(dot(n,hv)),90)*1.4*l.shadowAttenuation; return half4(MixFog(ve,i.f),1); }
   else if(G>10.5&&G<11.5){ float3 d=-v; float3 ci=lerp(float3(.70,.86,.93),float3(.24,.52,.86),smoothstep(0,.35,d.y)); ci=lerp(ci,float3(.06,.30,.42),smoothstep(.01,-.05,d.y)); float on=Vag(i.w.zy*7+i.w.x*5); ci*=.86+.22*on; float sa=smoothstep(.40,.75,Fbm(i.w.zy*2.6+i.w.x*3)); ci=lerp(ci,float3(.50,.46,.34),sa*.35); return half4(ci,1); }
   else if(G<6.5){ n=Relief(n,i.w,Vag(i.w.zy*3.1+i.w.x*3)*.010); float fr=.12+.88*pow(1-saturate(dot(n,v)),3); c=lerp(float3(.02,.045,.05),float3(.12,.10,.06),Vag(i.w.xz*2+i.w.y)); float3 rf=reflect(-v,n); float3 ci=lerp(float3(.62,.78,.90),float3(.20,.44,.82),saturate(rf.y*1.6)); ci=lerp(ci,float3(.05,.24,.34),smoothstep(.02,-.06,rf.y)); c=lerp(c,ci,fr*.8); float lum=smoothstep(.95,.05,length((i.a-float2(.5,.35))*float2(1.1,1.0))); c+=float3(.50,.235,.065)*lum*(.75+.25*Vag(i.w.xy*3+i.w.z))*(1-fr*.7); float3 hv=normalize(v+l.direction); c+=l.color*pow(saturate(dot(n,hv)),220)*2*l.shadowAttenuation; return half4(MixFog(c,i.f),1); }
   else if(G<7.5){ float2 u=i.a; float loin2=1-smoothstep(12,45,distance(i.w,_WorldSpaceCameraPos)); float3 s=_Voile.rgb; float pn=floor(u.x*9); float vr=Alea(float2(pn,h*97)); s*=.90+.16*vr; float se=abs(frac(u.x*9)-.5); s*=i.c.rgb/float3(.80,.70,.50); float lz=abs(frac(u.y*3+vr*.6)-.5); 
     float ta=Fbm(u*float2(7,5)+h*30); ta=lerp(ta,smoothstep(.50,.56,ta)*.35+.35,_Toon*.3); s=lerp(s,s*float3(.80,.70,.52),smoothstep(.50,.72,ta)*lerp(.18,.75,_Toon)); s=lerp(s,s*float3(.66,.60,.52),smoothstep(.16,0,u.y+.12*(Fbm(u*9)-.5))*.65); s*=lerp(1,.93+.14*Vag(u*float2(160,24)),_Toon); s=lerp(s,s*1.10,Vag(u*float2(4,60)+3)*.5*_Toon);
     float ba=max(step(.93,u.y),smoothstep(.012,0,abs(u.y-.895)-.006)); float us2=smoothstep(.22,.50,Fbm(u*float2(16,11)+4)+.14); s=lerp(s,_Encre.rgb*(.75+.5*ta),max(ba*_Bande,SAMPLE_TEXTURE2D(_Embleme,sampler_Embleme,u).r*_Force)*us2*.92);
     { float3 ng=cross(ddy(i.w),ddx(i.w)); ng=normalize(ng+1e-9); ng*=dot(ng,v)<0?-1:1; n=normalize(lerp(n,ng,saturate((.6-_Toile.x)*4))); s*=lerp(1,.72+.28*saturate(ng.y*.6+.5),saturate((.6-_Toile.x)*4)); } s*=lerp(1.0,1,_Toon); s=lerp(s,s*.62,us*.5*_Toon); float se2=smoothstep(.43,.5,se)*_Toon; n=Relief(n,i.w,(-se2*.02+.012*Vag(u*float2(60,44))+.05*Fbm(u*float2(14,9)+h*7))*(1-.60*_Toon)); float nl=dot(n,l.direction); float so=l.shadowAttenuation; float3 j=s*l.color*(Cel(saturate(nl*.75+.25)*so)*1.02+saturate(-nl)*1.05*lerp(.30,1,so)*float3(1.05,.82,.50)*(1-.35*smoothstep(.46,.49,se))+pow(saturate(dot(-v,l.direction)),4)*.9*so*float3(1.0,.80,.48)); float ci=n.y*.5+.5; float ss3=1;
   #if defined(_SCREEN_SPACE_OCCLUSION)
   ss3=SampleAmbientOcclusion(GetNormalizedScreenSpaceUV(i.pos));
   #endif
   float3 am=s*lerp(float3(.36,.33,.27),float3(.40,.52,.78),ci)*.88*lerp(.35,1,ss3); return half4(MixFog(j+am,i.f),1); }
   else if(G>11.5&&G<12.5){ float q=Vag(i.a*9)*.6+Vag(i.a*23)*.4; c*=lerp(.86,1.12,smoothstep(.3,.7,q)); c=lerp(c,c*float3(1.25,.72,.60),smoothstep(.95,.55,ao)*.6); n=Relief(n,i.w,Vag(i.a*38)*.0006); rug=.52; }
   else if(G>12.5){ float2 tq=float2(i.a.x,i.a.y)*300; float tra=sin(tq.x)*sin(tq.y); float ptr=1-smoothstep(.6,2.0,distance(i.w,_WorldSpaceCameraPos)); c*=1+tra*.10*ptr; c*=.84+.30*Vag(i.a*float2(9,5)); float lu=dot(c,float3(.3,.59,.11)); c=lerp(c,lu*float3(1.3,1.18,1.0),smoothstep(.58,.80,Fbm(i.a*3.2))*.40); c=lerp(c,c*float3(.60,.48,.38),smoothstep(.56,.78,Fbm(i.a*2.1+9))*.50); n=Relief(n,i.w,tra*.00012*ptr); rug=.90; }
   else if(G<8.5){ c*=.8+.4*Vag(i.a*float2(3,9)); }
   else { // figure de proue : peinture ecaillee sur bois sculpte, plumes striees, crasse dans les creux
     float3 o=i.ob; float bl=smoothstep(.35,.62,dot(c,float3(.33,.33,.33))); float3 pe=lerp(c*.80,float3(.78,.73,.62),.45*bl); pe*=.86+.22*Fbm(o.zy*5); float bar=Vag(float2((o.z*.8+o.y*.6)*34,(o.y*.8-o.z*.6)*5+o.x*3)); pe*=lerp(1,.80+.36*bar,.75*bl); n=Relief(n,i.w,(bar*.0030+Vag(o.zy*60)*.0008)*loin);
     float fil=Vag(float2(o.z*3,o.y*38+Vag(o.zy*3)*4)); float3 bo=lerp(float3(.12,.060,.028),float3(.38,.21,.09),fil); float ec=smoothstep(.725,.765,Fbm(float2(o.z*2.1+o.x,o.y*3.4))+(1-ao)*.02+.06*Vag(o.zy*30)); float lis=smoothstep(.69,.72,Fbm(float2(o.z*2.1+o.x,o.y*3.4))+(1-ao)*.02+.06*Vag(o.zy*30))*(1-ec); pe*=1+lis*.25; c=lerp(pe,bo,ec); c=lerp(c,c*float3(.38,.36,.36),smoothstep(.92,.55,ao)*.7); float cou=smoothstep(.62,.85,Vag(float2(o.z*6+o.x*4,o.y*.8))); c*=1-.28*cou; rug=lerp(.45,.80,ec); }
   float cr=smoothstep(.35,.98,ao); c*=lerp(lerp(float3(.36,.28,.36),float3(.30,.22,.22),_Toon),1,lerp(pow(cr,.75),cr,_Toon)); if(G<2.5)c=lerp(c,c*float3(.72,.60,.62),smoothstep(6,0,i.w.y)*.15); ao=lerp(.55,1,cr);
   float3 r=Eclairer(c,n,v,i,l,ao,rug,metal); if(G<4.5)r+=c*(1-metal*.6)*Jour(i.ob,n)*lerp(.62,1,ao);
   return half4(r,1); }
  ENDHLSL }
 Pass { Name "ShadowCaster" Tags{"LightMode"="ShadowCaster"} ColorMask 0 Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"
  float3 _LightDirection;
  float4 vert(float4 p:POSITION,float3 n:NORMAL,float2 b:TEXCOORD1):SV_POSITION{return ApplyShadowClamping(TransformWorldToHClip(ApplyShadowBias(Plier(TransformObjectToWorld(p.xyz),b),TransformObjectToWorldNormal(n),_LightDirection)));}
  half4 frag():SV_Target{return 0;}
  ENDHLSL }
 Pass { Name "DepthOnly" Tags{"LightMode"="DepthOnly"} ColorMask R Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  float4 vert(float4 p:POSITION,float2 b:TEXCOORD1):SV_POSITION{ return TransformWorldToHClip(Plier(TransformObjectToWorld(p.xyz),b)); }
  half4 frag(float4 p:SV_POSITION):SV_Target{return p.z;}
  ENDHLSL }
 } }
