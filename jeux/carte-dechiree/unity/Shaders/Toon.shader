// Contours toon : silhouettes et plis tires de la profondeur, trait epais pres, fin loin.
Shader "Ile/Toon" { SubShader { Tags{"RenderPipeline"="UniversalPipeline"} ZWrite Off ZTest Always Cull Off
 Pass { HLSLPROGRAM
  #pragma vertex Vert
  #pragma fragment frag
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
  #include "Packages/com.unity.render-pipelines.core/Runtime/Utilities/Blit.hlsl"
  #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
  float _Toon;
  float P(float2 u){ return LinearEyeDepth(SampleSceneDepth(u),_ZBufferParams); }
  half4 frag(Varyings i):SV_Target{ float2 u=i.texcoord; float4 c=SAMPLE_TEXTURE2D_X(_BlitTexture,sampler_LinearClamp,u); if(_Toon<.01)return c;
   float d=P(u); float2 px=1/_ScreenParams.xy*max(1,_ScreenParams.y/720)*lerp(1.45,.85,smoothstep(3,45,d)); float L=P(u-float2(px.x,0)),R=P(u+float2(px.x,0)),B=P(u-float2(0,px.y)),T=P(u+float2(0,px.y)); float A1=P(u+px),A2=P(u-px),A3=P(u+float2(px.x,-px.y)),A4=P(u+float2(-px.x,px.y));
   // 1/z est lineaire sur un plan : la courbure de 1/z ne marque que les vraies aretes
   float z=1/d; float cou=max(max(abs(1/L+1/R-2*z),abs(1/B+1/T-2*z)),max(abs(1/A1+1/A2-2*z),abs(1/A3+1/A4-2*z)))*d; float e=smoothstep(.014,.034,cou); float dm=min(d,min(min(L,R),min(B,T))); e*=1-smoothstep(60,200,dm); { float3 wp=ComputeWorldSpacePosition(u,SampleSceneDepth(u),UNITY_MATRIX_I_VP); e*=smoothstep(-.75,.05,wp.y); }
   float l=dot(c.rgb,float3(.3,.59,.11)); c.rgb=lerp(l.xxx,c.rgb,1+.10*_Toon); c.rgb=lerp(c.rgb,c.rgb*c.rgb*(3-2*saturate(c.rgb)),.22*_Toon*step(c.rgb,1)); float3 tr=c.rgb*.08+float3(.012,.008,.020); c.rgb=lerp(c.rgb,tr,e*.96*_Toon); return c; }
 ENDHLSL } } }
