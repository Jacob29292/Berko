// Mer, version 2 : memes couleurs et meme houle que la version 1, avec reflets du decor, rides fines, caustiques, ecume en relief.
Shader "Ile/MerMieux" { SubShader { Tags{"RenderPipeline"="UniversalPipeline" "Queue"="Transparent-10" "RenderType"="Transparent"}
 Pass { Tags{"LightMode"="UniversalForward"} ZWrite On Cull Off
  HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma target 4.5
  #pragma multi_compile_fog
  #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
  #pragma multi_compile _ _SHADOWS_SOFT
  #include "Base.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareOpaqueTexture.hlsl"
  float4 _NavPos; float4 _NavDir; float _NavCale,_SousEau; // xz position, w = vitesse ; xz direction de la proue
  static const float4 ON[6]={float4(.93,.37,64,.95),float4(.62,.78,43,.62),float4(.99,-.14,27,.44),float4(.36,.93,17,.27),float4(.80,-.60,11,.17),float4(-.25,.97,7,.10)};
  struct V{float4 pos:SV_POSITION;float3 w:TEXCOORD0;float2 p:TEXCOORD1;float h:TEXCOORD2;float f:TEXCOORD3;float am:TEXCOORD4;};
  float Ampl(float2 p){ float m=(.5-Masque(p).g)*120; float d=any(abs(p)>395)?60:m; return lerp(.16,1,smoothstep(8,60,d)); }
  void Houle(float2 p,float am,float lo,out float3 dep,out float2 g,out float j){ dep=0;g=0;j=0; float t=_Time.y; for(int k=0;k<6;k++){ float L=ON[k].z; float kk=6.2831853/L; float a=ON[k].w*am*(k<2?1:lo); float x=kk*dot(ON[k].xy,p)-sqrt(9.81*kk)*t; float s,c; sincos(x,s,c); float q=.85; dep.y+=a*s; dep.xz+=q*a*ON[k].xy*c; g+=ON[k].xy*kk*a*c; j+=q*kk*a*s; } }
  V vert(float4 p:POSITION){ V o; float3 w=p.xyz; w.xz+=floor(_WorldSpaceCameraPos.xz); w.y=0; float am=Ampl(w.xz); float lo=1-smoothstep(150,600,distance(w,_WorldSpaceCameraPos)); float3 d;float2 g;float j; Houle(w.xz,am,lo,d,g,j); o.p=w.xz; o.am=am; w+=d; o.w=w;o.h=d.y;o.pos=TransformWorldToHClip(w);o.f=ComputeFogFactor(o.pos.z);return o;}
  float2 Rid(float2 p){ float e=.12; float a=Fbm(p); return float2(Fbm(p+float2(e,0))-a,Fbm(p+float2(0,e))-a)/e; }
  // dentelle d'ecume : bords de cellules
  float Dent(float2 p){ float2 i=floor(p); float a=9,b=9; for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++){ float2 o=i+float2(x,y); float2 c=o+float2(Alea(o+5),Alea(o+17)); float d=distance(p,c); if(d<a){b=a;a=d;}else b=min(b,d); } return 1-smoothstep(.02,.26,b-a); }
  // rides fines : seize trains d'ondes a crete pointue, orientes autour du vent, coupes selon la distance
  float2 Fines(float2 p,float t,float dist){ float2 g=0; float L=6.5,a=.055; float an=.4; for(int k=0;k<16;k++){ an+=2.399963; float b=.75+sin(an)*1.15; float2 d=float2(sin(b),cos(b)); float kk=6.2831853/L; float x=kk*dot(d,p)-sqrt(9.81*kk)*t+k*1.7; float e=exp(sin(x)-1); float co=e*cos(x); float ga=1-smoothstep(L*22,L*75,dist); g+=d*kk*a*co*2*ga; p-=d*co*a*kk*.35; L*=.79; a*=.80; } return g; }
  // reflet du decor deja dessine, par marche a l'ecran
  float4 Reflet(float3 w,float3 r,float brui){ float pas=.5; float tt=.6+brui*.12; [loop] for(int k=0;k<30;k++){ float3 q=w+r*tt; float4 cl=TransformWorldToHClip(q); if(cl.w<=0)break; float2 u=ComputeNormalizedDeviceCoordinates(q,UNITY_MATRIX_VP); if(any(u<0)||any(u>1))break; float z=SampleSceneDepth(u); float ze=LinearEyeDepth(z,_ZBufferParams); if(z>.000001&&cl.w>ze&&cl.w<ze+.6+pas*2.2){ float bo=smoothstep(0,.10,min(min(u.x,1-u.x),min(u.y,1-u.y))); return float4(SampleSceneColor(u),bo*(1-smoothstep(60,110,tt))); } tt+=pas; pas*=1.13; } return 0; }
  half4 frag(V i):SV_Target{ float2 uv=i.pos.xy/_ScaledScreenParams.xy; float2 p=i.p; float3 cam=_WorldSpaceCameraPos; float dist=distance(i.w,cam); float t=_Time.y;
   float3 dp;float2 g;float j; Houle(p,i.am,1-smoothstep(250,900,dist),dp,g,j);
   float pr=1-smoothstep(30,260,dist); float2 r=Rid(p*.33+t*float2(.22,.13))*.26+Rid(p*.9-t*float2(.25,.34))*.15*pr+Rid(p*2.4+t*.5)*.07*(1-smoothstep(10,60,dist)); r=r*.55+Fines(p,t,dist)*.62; r*=lerp(.6,1,i.am);
   float3 n=normalize(float3(-g.x-r.x,1,-g.y-r.y)); n=normalize(lerp(n,float3(0,1,0),smoothstep(300,2200,dist)*.75));
   float z=SampleSceneDepth(uv); float3 fond=ComputeWorldSpacePosition(uv,z,UNITY_MATRIX_I_VP); float ep=max(0,i.w.y-fond.y); if(z<=0.000001)ep=40;
   float large=(.5-Masque(p).g)*120; float e=min(ep+smoothstep(.4,2.6,ep)*18,max(0,large)*.20)+1.6*(Fbm(p*.11)-.5); e=any(abs(p)>395)?20:e; { float2 dn=p-_NavPos.xz; if(dot(dn,dn)<484&&all(abs(p)<395))e=max(0,large)*.20+1.6*(Fbm(p*.11)-.5); }
   Light l=GetMainLight(TransformWorldToShadowCoord(i.w)); float so=lerp(.45,1,l.shadowAttenuation); float3 v=normalize(cam-i.w);
   float3 c=lerp(float3(.004,.058,.135),float3(.006,.115,.205),smoothstep(-1.0,.9,i.h)); c=lerp(c,float3(.004,.15,.20),smoothstep(.4,.7,Fbm(p*.02+t*.006))*.6);
   float facing=saturate(dot(n,normalize(float3(l.direction.x,.35,l.direction.z)))); c*=lerp(.62,1.28,facing);
   float cre=smoothstep(.15,1.35,i.h/max(.3,i.am)+dot(n.xz,-v.xz)*-.2); float dos=pow(saturate(dot(-v,normalize(l.direction+n*.5))*.5+.5),2); c+=float3(.005,.30,.29)*cre*(.35+.9*dos)*so*i.am; float per=pow(saturate(dot(v,-l.direction)*.5+.5),3)*saturate(i.h/max(.4,i.am)*.6+.25)*saturate(1-n.y+.25); c+=float3(.01,.34,.27)*per*so*i.am*1.2;
   c=lerp(float3(.02,.40,.52),c,smoothstep(5.5,9,e)); c=lerp(float3(.05,.58,.62),c,smoothstep(2.6,3.8,e)); c=lerp(float3(.34,.82,.74),c,smoothstep(.7,1.7,e)); c*=lerp(.8,1,so);
   float2 ur=uv+n.xz*.045*saturate(ep)/(1+dist*.04); float zr=SampleSceneDepth(ur); float3 fr2=ComputeWorldSpacePosition(ur,zr,UNITY_MATRIX_I_VP); if(fr2.y>i.w.y)ur=uv; float3 dessous=SampleSceneColor(ur); float cau=Dent(fond.xz*.8+float2(t*.35,t*.2))*Dent(fond.xz*1.1-float2(t*.28,-t*.3)); dessous*=1+cau*1.5*smoothstep(.15,.8,ep)*(1-smoothstep(3,8,ep))*l.shadowAttenuation*(1-smoothstep(40,110,dist)); c=lerp(c,dessous*float3(.50,.88,.86),(1-smoothstep(0,2.0,ep))*.5);
   float fr=.02+.98*pow(1-saturate(dot(n,v)),5); float3 rf=reflect(-v,n); rf.y=abs(rf.y); float3 ci=lerp(float3(.60,.80,.92),float3(.10,.34,.74),smoothstep(0,.55,rf.y)); float4 ssr=dist<260?Reflet(i.w,normalize(reflect(-v,normalize(lerp(n,float3(0,1,0),.70)))),frac(52.9829189*frac(dot(i.pos.xy,float2(.06711056,.00583715))))):0; c=lerp(c,ci,saturate(fr)*.62); c=lerp(c,ssr.rgb*float3(.55,.84,.95),ssr.a*saturate(.11+fr*.80));
   float3 hv=normalize(v+l.direction); float ru=smoothstep(20,400,dist); float sp=pow(saturate(dot(n,hv)),lerp(420,120,ru)); c+=l.color*smoothstep(.12,.5,sp)*1.1*l.shadowAttenuation*(1-smoothstep(150,900,dist)); c+=l.color*pow(saturate(dot(n,hv)),36)*.11*lerp(1,.6,ru);
   // ecume
   float2 q=p+r*1.5; float rug=Fbm(q*.10+t*.02); float mou=smoothstep(.16,.62,j+.36*(rug-.45)+.25*i.h*.4-.05)*i.am; float den=Dent(q*.75+float2(t*.12,0))*.75+Dent(q*2.1-t*.15)*.5*pr; float grain=Fbm(q*1.3+t*.1); float bul=Dent(q*5.2+float2(t*.2,-t*.1))*(1-smoothstep(8,45,dist)); den=saturate(den*.86+bul*.24); c=lerp(c,float3(.03,.36,.40),smoothstep(.05,.9,mou+.35*grain-.15)*.40*so);
   float ec=mou*smoothstep(.30,.75,den+mou*.8*grain); float tra=smoothstep(.50,.72,Fbm(float2(dot(q,float2(.37,-.93))*.30,dot(q,float2(.93,.37))*.035)+3))*Dent(q*.42+t*.05)*.50*i.am*smoothstep(-.9,.5,i.h); ec=max(ec,tra*pr);
   // sillage : ecume collee a la coque, moustache, trainee
   { float2 d=p-_NavPos.xz; float2 f=normalize(_NavDir.xz); float av=dot(d,f),la=dot(d,float2(-f.y,f.x)); float ala=abs(la); float u=av/17; float lar=u<1?5.3*(1-pow(saturate(u),2.6))*(u<-.45?1-.5*saturate((-u-.45)/.5):1):0; float hors=ala-lar; if(_NavCale>.5)clip(max(abs(u)-1.03,hors-.9)); else if(abs(u)<.93)clip(ala-max(0,lar-.75)); float vit=saturate(_NavPos.w/6); 
    float co=(u<1.05&&u>-1.02)?exp(-max(0,hors-.1)*1.1):0; co=max(co,exp(-ala*.9)*smoothstep(1.16,.98,u)*smoothstep(.8,.88,u)); float mo=exp(-pow((ala-(lar+.4+(17-av)*.20))/(.5+(17-av)*.045),2))*smoothstep(17.5,14,av)*smoothstep(-38,8,av); float tr=av<-13?exp(-pow(ala/(3.2+(-13-av)*.07),2))*exp((av+13)*.020):0; float w=max(max(co,mo*.95),tr*.8)*vit; w=max(w,co*.32); ec=max(ec,smoothstep(.22,.75,w*(.55+den*.75+grain*.3))); c=lerp(c,float3(.05,.48,.50),saturate(w)*.45); }
   float rou=frac(e*.42+t*.07); float bo=smoothstep(.78,.86,rou)*(1-smoothstep(.93,1,rou))*step(.45,Fbm(p*.35+7))*(1-smoothstep(2,3.2,e))*(1-smoothstep(200,500,dist)); bo=max(bo,(1-smoothstep(.0,.16+.10*sin(t*.8+p.x*.2),ep))*step(.28,Fbm(p*.8+t*.1)+.1)); ec=max(ec,bo);
   float2 ge=float2(ddx(ec),ddy(ec)); float rel=saturate(.5+dot(ge,normalize(float2(dot(l.direction,UNITY_MATRIX_V[0].xyz),-dot(l.direction,UNITY_MATRIX_V[1].xyz))+1e-4))*-2.2); float3 blanc=lerp(.82,1.06,rel)*lerp(float3(.46,.64,.78),float3(.97,.99,.98),saturate(dot(n,l.direction)*.6+.5)*so); c=lerp(c,blanc,saturate(ec)*.92);
   c=lerp(c,float3(.56,.78,.90),smoothstep(500,3200,dist)*.72);
   if(_SousEau>.5){ float3 ho=SampleSceneColor(uv+n.xz*.05); float fe=smoothstep(.35,.75,dot(n,-v)); c=lerp(float3(.03,.30,.40),lerp(ho,float3(.14,.52,.60),.30),fe); c+=.10*smoothstep(.5,.8,Fbm(p*.5+t*.2)); }
   return half4(c,1); }
  ENDHLSL } } }
