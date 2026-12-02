// Navire : bois peint par le code (fil, aretes usees, creux), peinture ecaillee, or, fer, corde, voile translucide.
Shader "Ile/Navire" { Properties { _Genre("genre",Float)=0 _Embleme("embleme",2D)="black"{} _Force("force embleme",Float)=0 _Voile("teinte voile",Color)=(.80,.70,.50,1) _Encre("encre",Color)=(.02,.16,.17,1) _Bande("bande",Float)=0 _Pli("pli",Float)=0 _Toile("toile",Vector)=(1,1,0,0) _Avant("avant",Vector)=(0,0,-1,0) }
 SubShader { Tags{"RenderPipeline"="UniversalPipeline" "RenderType"="Opaque"}
 HLSLINCLUDE
 #include "Base.hlsl"
 CBUFFER_START(UnityPerMaterial)
 float _Genre,_Force,_Bande,_Pli; float4 _Toile,_Avant; float4 _Voile,_Encre;
 CBUFFER_END
 // x = part de toile dehors, y = gonflement
 float3 Plier(float3 w,float2 b){ if(_Pli<.5)return w; float k=lerp(.07,1,_Toile.x),g=min(k,_Toile.y); float3 f=normalize(float3(_Avant.x,0,_Avant.z)+float3(0,0,1e-5)); w.y+=b.x*(1-k); w-=f*b.y*(1-g); w+=f*(sin(b.x*7+w.x*.3)*.16+.12)*(1-k)*saturate(b.x); return w; }
 TEXTURE2D(_Embleme);SAMPLER(sampler_Embleme);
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
  // relief : la hauteur h (en metres) penche la normale
  float3 Relief(float3 n,float3 w,float h){ float3 dx=ddx(w),dy=ddy(w); float3 r1=cross(dy,n),r2=cross(n,dx); float de=dot(dx,r1); float3 g=sign(de)*(ddx(h)*r1+ddy(h)*r2); return normalize(abs(de)*n-g); }
  half4 frag(V i,FRONT_FACE_TYPE ff:FRONT_FACE_SEMANTIC):SV_Target{ float3 n=normalize(i.n); if(!IS_FRONT_VFACE(ff,true,false))n=-n; float3 c=i.c.rgb; float us=saturate(i.c.a),ao=_Pli>.5?1:saturate(i.b.x),h=_Pli>.5?.37:i.b.y; float G=_Genre; float3 v=normalize(GetWorldSpaceViewDir(i.w)); float spec=0,pui=20; float loin=1-smoothstep(18,70,distance(i.w,_WorldSpaceCameraPos));
   Light l=GetMainLight(TransformWorldToShadowCoord(i.w));
   if(G<1.5){ float2 f=Fil(i.a,h); float gr=Vag(i.a*3+h*40);
     float3 bo=c; float3 fonce=bo*float3(.50,.44,.46),clair=bo*float3(1.38,1.30,1.10)+float3(.015,.01,0);
     float3 b=lerp(bo,fonce,smoothstep(.52,.34,f.x)*.80*lerp(.45,1,loin)); b=lerp(b,clair,smoothstep(.56,.72,f.x)*.55*lerp(.5,1,loin)); b=lerp(b,b*float3(1.22,1.12,.90),smoothstep(.55,.75,f.y)*.6); b=lerp(b,b*float3(.70,.72,.82),smoothstep(.42,.25,f.y)*.6);
     float fi=smoothstep(.018,.0,abs(frac(i.a.y*2.3+h*7+Vag(i.a*float2(.7,1)+h*9)*.35)-.5)*.5)*smoothstep(.55,.75,Vag(i.a*float2(.5,.8)+h*21)); b=lerp(b,b*.35,fi*loin);
     if(G>.5){ float ecl=smoothstep(.70,.76,Vag(i.a*float2(1.4,6)+h*31)*.60+f.x*.40+us*.30-.06); float3 nu=lerp(float3(.26,.16,.08),float3(.42,.27,.14),f.x); float3 pe=c*(.80+.42*f.y)*lerp(1,.80,smoothstep(.45,.3,f.x)); c=lerp(pe,nu,ecl); c=lerp(c,c*1.5+.03,us*smoothstep(.3,.6,gr)*.6); }
     else { float e=us*smoothstep(.22,.62,gr+.12); c=lerp(b,c*float3(1.75,1.70,1.50)+float3(.05,.04,.02),e*.75); }
     float pres=1-smoothstep(7,30,distance(i.w,_WorldSpaceCameraPos)); float gouge=Vag(i.a*float2(1.6,4.5)+h*23); float hh=(f.x*.010+gouge*.011-fi*.008-smoothstep(.45,.2,gr)*us*.012)*pres*step(fwidth(i.a.y)+fwidth(i.a.x),.12); n=Relief(n,i.w,hh);
     // coque : mouille, algues et coulures pres de la flottaison (les pieces sans pivot sont en repere navire)
     float hau=i.ob.y+.35*(Vag(i.ob.zy*float2(.9,.5))-.5); if(abs(i.ob.x)>1.0||abs(i.ob.z)>11){ float mou=smoothstep(1.35,.25,hau); c*=lerp(1,.62,mou*.8); c=lerp(c,float3(.035,.075,.030),smoothstep(.75,-.15,hau)*smoothstep(.2,.9,Fbm(i.ob.zy*float2(1.4,2.4)))*.45); float cou=smoothstep(.62,.85,Vag(float2(i.ob.z*4.5,i.ob.y*.35)))*smoothstep(4.4,2.2,i.ob.y); c*=1-.32*cou; spec=.18*mou; }
     spec+=.05+.10*f.x*smoothstep(.3,.7,gouge); pui=18; }
   else if(G<2.5){ float t=Vag(i.a*5+h*9); c=lerp(c*float3(.42,.32,.22),c,smoothstep(.15,.5,t*.5+ao*.5)); n=Relief(n,i.w,Vag(i.a*9+h*5)*.006+Vag(i.a*23)*.002); c=lerp(c,float3(.80,.46,.11),us*.6*smoothstep(.2,.6,t)); spec=.45;pui=26; }
   else if(G<3.5){ float t=Vag(i.a*6+h*9); n=Relief(n,i.w,Vag(i.a*11+h*5)*.005+Vag(i.a*31)*.0018); c=lerp(c*.6,c*1.35,smoothstep(.3,.7,t)); c=lerp(c,float3(.10,.04,.018),smoothstep(.62,.8,Vag(i.a*3+h*20))*.55); c=lerp(c,float3(.13,.125,.12),us*.6); spec=.16;pui=22; }
   else if(G<4.5){ float tw=abs(frac(i.a.x*7+i.a.y*2)-.5)*2; n=Relief(n,i.w,tw*.012*loin); c*=lerp(1,lerp(.50,1.25,smoothstep(.1,.8,tw)),loin); }
   else if(G<5.5){ c*=.9+.2*Vag(i.a*9); }
   else if(G>9.5&&G<10.5){ return half4(MixFog(float3(1.0,.55,.16)*lerp(1.0,1.7,Vag(i.w.xz*2+i.w.y)),i.f),1); }
   else if(G>10.5){ return half4(lerp(float3(.55,.74,.86),float3(.95,.98,1),Vag(i.w.zy*1.6+i.w.x))*1.05,1); }
   else if(G<6.5){ float fr=.15+.85*pow(1-saturate(dot(n,v)),3); c=lerp(float3(.03,.07,.08),float3(.10,.13,.11),Vag(i.w.xz*2+i.w.y)); return half4(MixFog(lerp(c,float3(.42,.64,.86),fr*.75),i.f),1); }
   else if(G<7.5){ float2 u=i.a; float3 s=_Voile.rgb; float pn=floor(u.x*9); float vr=Alea(float2(pn,h*97)); s*=.90+.16*vr; float se=abs(frac(u.x*9)-.5); s*=1-.28*smoothstep(.465,.495,se); float lz=abs(frac(u.y*3+vr*.6)-.5); s*=1-.16*smoothstep(.485,.497,lz);
     float ta=Fbm(u*float2(7,5)+h*30); s=lerp(s,s*float3(.80,.70,.52),smoothstep(.50,.72,ta)*.75); s=lerp(s,s*float3(.66,.60,.52),smoothstep(.16,0,u.y+.12*(Fbm(u*9)-.5))*.65); s*=.93+.14*Vag(u*float2(160,24)); s=lerp(s,s*1.10,Vag(u*float2(4,60)+3)*.5);
     float ba=max(step(.93,u.y),smoothstep(.012,0,abs(u.y-.895)-.006)); float us2=smoothstep(.22,.50,Fbm(u*float2(16,11)+4)+.14); s=lerp(s,_Encre.rgb*(.75+.5*ta),max(ba*_Bande,SAMPLE_TEXTURE2D(_Embleme,sampler_Embleme,u).r*_Force)*us2*.92);
     s=lerp(s,s*.62,us*.5); float se2=smoothstep(.43,.5,se); n=Relief(n,i.w,-se2*.02+.012*Vag(u*float2(60,44))+.05*Fbm(u*float2(14,9)+h*7)); float nl=dot(n,l.direction); float so=l.shadowAttenuation; float3 j=s*l.color*(saturate(nl*.75+.25)*so*1.02+saturate(-nl)*.62*lerp(.35,1,so)*float3(1.0,.86,.60)); float ci=n.y*.5+.5; float3 am=s*lerp(float3(.30,.34,.38),float3(.42,.54,.78),ci)*.92; return half4(MixFog(j+am,i.f),1); }
   else if(G<8.5){ c*=.8+.4*Vag(i.a*float2(3,9)); }
   else { c=lerp(c,float3(.86,.80,.66),.4)*(.82+.3*Vag(i.w.zy*7)); }
   float cr=smoothstep(.35,.98,ao); c*=lerp(float3(.16,.10,.11),1,cr); if(G<2.5)c=lerp(c,c*float3(.72,.60,.62),smoothstep(6,0,i.w.y)*.15); ao=lerp(.55,1,cr);
   float3 r=Peindre(c,n,i.w,i.pos,i.f,.02); r=lerp(r,r*float3(.80,.70,.70),(1-l.shadowAttenuation*step(0,dot(n,l.direction)))*.7); float3 hv=normalize(v+l.direction); float sp=pow(saturate(dot(n,hv)),pui); r+=l.color*spec*sp*l.shadowAttenuation*(G>1.5&&G<2.5?c*2.2:float3(1,.9,.7))*ao;
   float3 rf=reflect(-v,n); r+=spec*.35*lerp(float3(.10,.22,.30),float3(.45,.62,.85),smoothstep(-.2,.5,rf.y))*pow(1-saturate(dot(n,v)),2)*cr;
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
