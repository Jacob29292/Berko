// Contours toon : silhouettes et plis tires de la profondeur, trait epais pres, fin loin.
Shader "Ile/Toon" { SubShader { Tags{"RenderPipeline"="UniversalPipeline"} ZWrite Off ZTest Always Cull Off
 Pass { HLSLPROGRAM
  #pragma vertex Vert
  #pragma fragment frag
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
  #include "Packages/com.unity.render-pipelines.core/Runtime/Utilities/Blit.hlsl"
  #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
  float _Toon,_SousEau,_Fumee;
  float Al(float2 p){ p=frac(p*float2(127.1,311.7)); p+=dot(p,p+34.5); return frac(p.x*p.y); }
  float No(float2 p){ float2 i=floor(p),f=p-i; f=f*f*(3-2*f); return lerp(lerp(Al(i),Al(i+float2(1,0)),f.x),lerp(Al(i+float2(0,1)),Al(i+1),f.x),f.y); }
  float P(float2 u){ return LinearEyeDepth(SampleSceneDepth(u),_ZBufferParams); }
  half4 frag(Varyings i):SV_Target{ float2 u=i.texcoord; if(_SousEau>.01)u+=float2(sin(u.y*22+_Time.y*1.9),cos(u.x*18+_Time.y*1.5))*.0022*_SousEau; float4 c=SAMPLE_TEXTURE2D_X(_BlitTexture,sampler_LinearClamp,u);
   if(_SousEau>.01){ float rz=SampleSceneDepth(u); float3 w=ComputeWorldSpacePosition(u,rz,UNITY_MATRIX_I_VP); float3 cam=_WorldSpaceCameraPos; float3 dv=w-cam; float dl=length(dv); float3 d=dv/max(dl,1e-3); if(rz<=.000001){ d=normalize(dv); dl=400; } if(d.y>.02){ float s=(.2-cam.y)/d.y; dl=min(dl,max(s,0)); }
    float pf=saturate(-cam.y/14); float3 br=lerp(float3(.03,.34,.40),float3(.005,.11,.19),saturate(pf-d.y*.45+.1)); float3 ab=exp(-dl*float3(.115,.040,.032)); float3 sc=c.rgb*ab; if(w.y<-.2&&rz>.000001){ float2 q=w.xz*.55; float a=abs(No(q+_Time.y*.45)-No(q*1.3-_Time.y*.38)); sc*=1+smoothstep(.11,.0,a)*1.5*exp(-dl*.05); } float vo=1-exp(-dl*.055); c.rgb=lerp(sc,br,vo);
    float2 rp=d.xz/max(.25,abs(d.y)+.25); float ry=No(float2(atan2(d.x,d.z)*9+_Time.y*.10,_Time.y*.12))*No(float2(atan2(d.x,d.z)*23-_Time.y*.16,3)); c.rgb+=float3(.20,.52,.50)*smoothstep(.28,.75,ry)*saturate(d.y*.7+.42)*(1-pf)*.55*saturate(dl*.1);
    float po=0; for(int k=0;k<2;k++){ float2 g=u*_ScreenParams.xy/_ScreenParams.y*(16+k*13)+float2(_Time.y*(.25+k*.1),_Time.y*-.18); float2 gi=floor(g); float2 gc=float2(Al(gi),Al(gi+7.3)); po+=smoothstep(.07,.0,length(g-gi-gc))*step(.80,Al(gi+3.1)); } c.rgb+=po*.16; }
   // air eclaire : la lumiere du soleil se voit la ou elle passe, entre les voiles, les cordages et par les ouvertures
   if(_SousEau<.01&&_Toon<.5){ float rz=SampleSceneDepth(u); float3 w=ComputeWorldSpacePosition(u,rz,UNITY_MATRIX_I_VP); float3 cam=_WorldSpaceCameraPos; float3 dv=w-cam; float dl=min(length(dv),42); float3 d=normalize(dv); const int N=16; float j=frac(52.9829189*frac(dot(i.positionCS.xy,float2(.06711056,.00583715)))); float s=0,pd=0;
    for(int k=0;k<N;k++){ float t0=(k+j)/N; t0*=t0; float t=t0*dl; float dt=dl*(2*(k+.5)/N)/N; float3 q=cam+d*t; float po=.75+.5*No(q.xz*.9+q.y*.7+_Time.y*.15); s+=MainLightRealtimeShadow(TransformWorldToShadowCoord(q))*dt*po; pd+=dt; }
    float3 L=_MainLightPosition.xyz; float mu=saturate(dot(d,L)); float ph=.35+1.4*pow(mu,3)+4.0*pow(mu,18); float prot=1; if(rz<=.000001)prot=.30; else if(w.y<2.2)prot=lerp(.12,1,smoothstep(1.2,2.6,w.y)); c.rgb+=_MainLightColor.rgb*float3(1,.88,.66)*s*ph*.0034*prot; }
   if(_Toon<.01)return c;
   float d=P(u); float2 px=1/_ScreenParams.xy*max(1,_ScreenParams.y/720)*lerp(1.5,.75,smoothstep(3,40,d)); float L=P(u-float2(px.x,0)),R=P(u+float2(px.x,0)),B=P(u-float2(0,px.y)),T=P(u+float2(0,px.y)); float A1=P(u+px),A2=P(u-px),A3=P(u+float2(px.x,-px.y)),A4=P(u+float2(-px.x,px.y));
   // 1/z est lineaire sur un plan : la courbure de 1/z ne marque que les vraies aretes
   float z=1/d; float cou=max(max(abs(1/L+1/R-2*z),abs(1/B+1/T-2*z)),max(abs(1/A1+1/A2-2*z),abs(1/A3+1/A4-2*z)))*d; float e=smoothstep(.010,.030,cou); float dm=min(d,min(min(L,R),min(B,T))); e*=1-smoothstep(22,110,dm)*.92; { float3 wp=ComputeWorldSpacePosition(u,SampleSceneDepth(u),UNITY_MATRIX_I_VP); e*=lerp(smoothstep(-.75,.05,wp.y),exp(-d*.09)*smoothstep(.15,-.25,wp.y),_SousEau); }
   { float mx=max(c.r,max(c.g,c.b)),mn=min(c.r,min(c.g,c.b)); e*=1-_Fumee*smoothstep(.28,.10,(mx-mn)/max(mx,.01))*smoothstep(.22,.5,mx); }
   float l=dot(c.rgb,float3(.3,.59,.11)); c.rgb=lerp(l.xxx,c.rgb,1+.10*_Toon); c.rgb=lerp(c.rgb,c.rgb*c.rgb*(3-2*saturate(c.rgb)),.22*_Toon*step(c.rgb,1)); float3 tr=c.rgb*lerp(.20,.10,smoothstep(2,12,d))+float3(.010,.007,.014); c.rgb=lerp(c.rgb,tr,e*lerp(.85,.60,smoothstep(8,50,dm))*_Toon); return c; }
 ENDHLSL } } }
