// Ciel de jour peint (porte de Godot, iles/ciel_jour.gdshader).
Shader "Carte/CielJour" { SubShader { Tags{"Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox"} Cull Off ZWrite Off
 Pass { HLSLPROGRAM
 #pragma vertex vert
 #pragma fragment frag
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
 #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
 struct V{float4 pos:SV_POSITION;float3 d:TEXCOORD0;};
 V vert(float4 p:POSITION){V o;o.pos=TransformObjectToHClip(p.xyz);o.d=p.xyz;return o;}
 float2 h2(float2 p){float3 a=frac(float3(p.xyx)*float3(.1031,.1030,.0973));a+=dot(a,a.yzx+33.33);return frac((a.xx+a.yz)*a.zy)*2-1;}
 float br(float2 p){float2 i=floor(p),f=frac(p);float2 u=f*f*f*(f*(f*6-15)+10);return lerp(lerp(dot(h2(i),f),dot(h2(i+float2(1,0)),f-float2(1,0)),u.x),lerp(dot(h2(i+float2(0,1)),f-float2(0,1)),dot(h2(i+float2(1,1)),f-float2(1,1)),u.x),u.y);}
 float masse(float2 p){return br(p)+(.5-abs(br(p*2.1+3.7)))*.55+(.5-abs(br(p*4.6+9.1)))*.26+br(p*9.5+1.3)*.12;}
 half4 frag(V i):SV_Target{float3 d=normalize(i.d);float y=max(d.y,0);
  float3 ho=float3(.604,.806,.931),mi=float3(.089,.342,.827),ha=float3(.0100,.107,.571);
  float3 c=lerp(ho,mi,smoothstep(0,.22,y));c=lerp(c,ha,smoothstep(.15,.75,y));
  if(d.y>0){float az=atan2(d.x,d.z);for(int k=0;k<2;k++){float ech=k==0?5.0:3.0;float base=k==0?.035:.12;
   float2 p=float2(az*ech*3+_Time.y*.004*(k+1),(d.y-base)*ech*3.4)+k*17;
   float m=masse(p*float2(.5,.95));float h=(d.y-base)*(k==0?8.0:5.0);float pr=br(float2(p.x*.18,k*5))*1.2;
   float dens=m+pr*1.1+.12-h*h*1.1-(1-smoothstep(-.18,0,h))*2;float a=smoothstep(.34,.39,dens);
   float m2=masse((p+float2(-.16,.22))*float2(.5,.95))+pr*1.1+.12-pow(abs(h+.3),2)*1.1;
   float lum=smoothstep(-.25,.3,dens-m2)*.6+.4*smoothstep(0,.9,h);
   float3 n=lerp(float3(.40,.52,.74),float3(.62,.72,.88),smoothstep(.22,.34,lum));n=lerp(n,float3(.93,.91,.85),smoothstep(.46,.58,lum));
   n=lerp(ho,n,k==0?.72:.94);c=lerp(c,n,a);}}
  else c=lerp(ho,float3(.022,.095,.147),saturate(-d.y*4));
  float s=saturate(dot(d,_MainLightPosition.xyz));c+=float3(1,.9,.65)*(pow(s,12)*.16+smoothstep(.9988,.9994,s)*1.2);
  return half4(c,1);}
 ENDHLSL } } }
