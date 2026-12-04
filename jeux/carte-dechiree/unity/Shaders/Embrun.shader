// Embruns : gouttes et voile d'eau souleves par l'etrave.
Shader "Ile/Embrun" { Properties { _Type("type",Float)=0 } SubShader { Tags{"RenderPipeline"="UniversalPipeline" "Queue"="Transparent+5" "RenderType"="Transparent"} Blend SrcAlpha OneMinusSrcAlpha ZWrite Off Cull Off
 Pass { Tags{"LightMode"="UniversalForward"} HLSLPROGRAM
  #pragma vertex vert
  #pragma fragment frag
  #pragma multi_compile_fog
  #include "Base.hlsl"
  struct V{float4 pos:SV_POSITION;float2 u:TEXCOORD0;float4 c:COLOR;float3 w:TEXCOORD1;float f:TEXCOORD2;};
  V vert(float4 p:POSITION,float2 u:TEXCOORD0,float4 c:COLOR){V o;o.w=TransformObjectToWorld(p.xyz);o.pos=TransformWorldToHClip(o.w);o.u=u;o.c=c;o.f=ComputeFogFactor(o.pos.z);return o;}
  float _Type;
  half4 frag(V i):SV_Target{ float2 q=i.u*2-1; float r=length(q); float vie=saturate(i.c.a);
   float2 haut=normalize(ddy(i.u)+1e-6)*(_ProjectionParams.x<0?1:-1)*-1; Light l0=GetMainLight();
   if(_Type>.5){ // fumee : volutes rondes empilees, bord net, dessus clair et dessous mauve
    float se=floor(i.c.r*97); q+=(float2(Fbm(i.u*3.2+se),Fbm(i.u*3.2+se+13))-.5)*.50+(float2(Vag(i.u*11+se),Vag(i.u*11+se+5))-.5)*.10; float best=-1; float3 N=float3(0,0,1); for(int k=0;k<9;k++){ float an=Alea(float2(se,k))*6.283; float di=k==0?0:.18+.36*Alea(float2(se+9,k)); float2 ce=float2(cos(an),sin(an))*di; float ra=(k==0?.52:.20+.22*Alea(float2(se+31,k)))*lerp(.62,1,smoothstep(0,.5,vie)); float2 d=(q-ce)/ra; float h=1-dot(d,d); if(h>0){ float z=sqrt(h)*ra+Alea(float2(se+5,k))*.15; if(z>best){ best=z; N=float3(d,sqrt(h)); } } }
    float n2=Fbm(i.u*4+se); float ch=best+(n2-.5)*.22; float a=smoothstep(.08,.40,ch)*smoothstep(.0,.45,vie)*smoothstep(1.0,.80,r); clip(a-.01); float lu=saturate(dot(N.xy,haut)*.30+N.z*.16+.50+(n2-.5)*.30+dot(i.u*2-1,haut)*.22); float3 c=lerp(float3(.58,.55,.64),float3(1.0,.96,.90),smoothstep(.20,.80,lu))*lerp(.85,1.05,l0.color.r*.6); return half4(MixFog(c,i.f),a*lerp(.80,.97,vie)); }
   if(_Toon<.5){ // eau : nappe a bords dechires et gouttes rondes
    float se=floor(i.c.r*61); float2 w=q+(float2(Vag(i.u*3+se),Vag(i.u*3+se+7))-.5)*.5; float f=.62-length(w)*.72+(Fbm(i.u*4.5+se)-.5)*.75; float na=smoothstep(.10,.15,f-(1-vie)*.22); float go=0; float2 g=i.u*7+se; float2 gi=floor(g); for(int a0=-1;a0<=1;a0++)for(int b0=-1;b0<=1;b0++){ float2 o=gi+float2(a0,b0); float2 ce=o+float2(Alea(o+3),Alea(o+11)); float ra=.10+.26*Alea(o+23); go=max(go,smoothstep(ra,ra-.10,length(g-ce))*step(.52,Alea(o+41))); } go*=smoothstep(.98,.75,r); float al=max(na*.82,go)*smoothstep(0,.25,vie); clip(al-.01); float lu=saturate(.55+dot(q,haut)*.35+(f-.2)*.5); float3 c=lerp(float3(.40,.70,.80),float3(.97,1.0,1.0),lu)*lerp(.9,1.05,l0.color.r*.5); return half4(MixFog(c,i.f),al*.92); }
    float b=Fbm(i.u*5+i.w.xz*.7+i.c.r*9); float g=smoothstep(.55,.75,Vag(i.u*9+i.w.xy*2)); float a=lerp(pow(saturate(1-r),1.1)*smoothstep(.18,.62,b+.25*(1-r)),smoothstep(1,.2,r)*smoothstep(.30,.75,b*.8+g*.4),_Toon); Light l=GetMainLight(); float3 c=lerp(float3(.62,.78,.88),float3(1,1,.98),saturate(.5+q.y*.4))*lerp(.9,1.05,l.color.r*.5); return half4(MixFog(c,i.f),a*i.c.a); }
 ENDHLSL } } }
