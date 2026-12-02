using UnityEngine; using System.Collections.Generic;
// Tous les sons sont fabriques par le code : mer, vent, coque, toile, pas, canon, chocs, cordages.
public class Sons : MonoBehaviour {
 static Sons moi; const int F=44100; readonly Dictionary<string,AudioClip> clips=new Dictionary<string,AudioClip>(); readonly Dictionary<string,AudioSource> cont=new Dictionary<string,AudioSource>(); readonly Dictionary<string,float> vu=new Dictionary<string,float>(); AudioSource mer,vent,coque,toile; Navire nav; float craque=4; System.Random rnd=new System.Random(5);
 float B()=>(float)(rnd.NextDouble()*2-1);
 AudioClip Clip(string n,float duree,System.Func<float,int,float> f,bool boucle=false){ int N=(int)(duree*F); var d=new float[N]; for(int k=0;k<N;k++)d[k]=f(k/(float)F,k); if(boucle){ int x=F/2; var r=new float[N-x]; for(int k=0;k<N-x;k++){ float a=k<x?k/(float)x:1; r[k]=d[k]*a+(k<x?d[N-x+k]*(1-a):0); } d=r; } float m=1e-4f; foreach(var v in d)m=Mathf.Max(m,Mathf.Abs(v)); for(int k=0;k<d.Length;k++)d[k]*=.9f/m; var c=AudioClip.Create(n,d.Length,1,F,false); c.SetData(d,0); clips[n]=c; return c; }
 AudioSource Boucle(string n,float v){ var s=gameObject.AddComponent<AudioSource>(); s.clip=clips[n]; s.loop=true; s.volume=v; s.spatialBlend=0; s.Play(); return s; }
 void Awake(){ moi=this; nav=GetComponent<Navire>(); float a=0,b=0,c=0,e=0;
  Clip("mer",9,(t,k)=>{ a+=(B()-a)*.045f; b+=(a-b)*.25f; float h=.55f+.45f*Mathf.Sin(t*6.2832f/4.5f); return b*h+(B()-a)*.012f*h; },true); a=b=0;
  Clip("vent",8,(t,k)=>{ float fc=.020f+.012f*Mathf.Sin(t*6.2832f/4)+.006f*Mathf.Sin(t*6.2832f/1.6f); a+=(B()-a)*fc; b+=(a-b)*.06f; return a-b; },true); a=b=0;
  Clip("coque",5,(t,k)=>{ a+=(B()-a)*.16f; b+=(a-b)*.05f; return (a-b)*(.6f+.4f*Mathf.Sin(t*6.2832f/1.25f+Mathf.Sin(t*2.5f))); },true); a=b=0;
  Clip("toile",4,(t,k)=>{ a+=(B()-a)*.07f; float p=Mathf.Pow(Mathf.Max(0,Mathf.Sin(t*6.2832f*2.5f+Mathf.Sin(t*9)*1.2f)),6); return a*p; },true); a=b=0;
  Clip("canon",2.6f,(t,k)=>{ a+=(B()-a)*Mathf.Lerp(.5f,.02f,Mathf.Clamp01(t*3)); b+=(a-b)*.5f; float g=Mathf.Sin(6.2832f*(70*t-18*t*t))*Mathf.Exp(-t*5); return (b*Mathf.Exp(-t*2.3f)*1.6f+g*.9f)*Mathf.Min(1,t*900); }); a=b=0;
  Clip("plouf",1.4f,(t,k)=>{ a+=(B()-a)*Mathf.Lerp(.35f,.06f,Mathf.Clamp01(t*2)); return a*Mathf.Exp(-t*3.4f)*Mathf.Min(1,t*60)+Mathf.Sin(6.2832f*(180*t-70*t*t))*Mathf.Exp(-t*14)*.15f; }); a=0;
  Clip("choc",.9f,(t,k)=>{ a+=(B()-a)*.28f; return a*Mathf.Exp(-t*9)+Mathf.Sin(6.2832f*95*t)*Mathf.Exp(-t*16)*.7f+Mathf.Sin(6.2832f*231*t)*Mathf.Exp(-t*26)*.3f; }); a=0;
  for(int q=0;q<4;q++){ float f0=78+q*9; Clip("pas"+q,.22f,(t,k)=>{ a+=(B()-a)*.2f; return Mathf.Sin(6.2832f*f0*t)*Mathf.Exp(-t*34)+a*Mathf.Exp(-t*55)*.8f+Mathf.Sin(6.2832f*f0*3.1f*t)*Mathf.Exp(-t*60)*.25f; }); Clip("herbe"+q,.25f,(t,k)=>{ a+=(B()-a)*.45f; b+=(a-b)*.1f; return (a-b)*Mathf.Exp(-Mathf.Pow((t-.06f-q*.008f)*16,2)); }); }
  for(int q=0;q<3;q++){ float f0=170+q*60; float ph=0,gr=0; Clip("craque"+q,1.3f,(t,k)=>{ float f=f0*(1+.35f*Mathf.Sin(t*5+q)); gr+=f*.22f/F; if(gr>=1){gr-=1;ph=0;} ph+=1f/F; float imp=Mathf.Exp(-ph*420)*Mathf.Sin(6.2832f*(620+q*150)*ph); return imp*Mathf.Sin(Mathf.PI*Mathf.Clamp01(t/1.3f))*(.6f+.4f*Mathf.Sin(t*17)); }); }
  { float ph=0; Clip("corde",1.2f,(t,k)=>{ ph+=1f/F; if(ph>.034f)ph=0; a+=(B()-a)*.3f; return a*.35f+Mathf.Exp(-ph*300)*Mathf.Sin(6.2832f*900*ph)*.25f; },true); ph=0; Clip("cabestan",1.2f,(t,k)=>{ ph+=1f/F; if(ph>.14f)ph=0; a+=(B()-a)*.12f; return a*.18f+Mathf.Exp(-ph*70)*Mathf.Sin(6.2832f*310*ph)+Mathf.Exp(-ph*160)*Mathf.Sin(6.2832f*1300*ph)*.4f; },true); }
  mer=Boucle("mer",.30f); vent=Boucle("vent",.16f); coque=Boucle("coque",0); toile=Boucle("toile",0); foreach(var n in new[]{"corde","cabestan"}){ cont[n]=Boucle(n,0); vu[n]=-9; } AudioListener.volume=.8f; }
 void Update(){ if(!nav)return; float v=Mathf.Clamp01(nav.vitesse/9),bord=nav.aBord?1:.25f; coque.volume=Mathf.Lerp(.05f,.42f,v)*bord; coque.pitch=.85f+.3f*v; vent.volume=.12f+.16f*v; float fl=0; for(int k=0;k<3;k++)fl+=nav.Toile(k)*(1-nav.Prise(k)); toile.volume=Mathf.Clamp01(fl*.22f)*bord; mer.volume=.30f; foreach(var n in cont.Keys)cont[n].volume=Mathf.MoveTowards(cont[n].volume,Time.time-vu[n]<.12f?.4f:0,Time.deltaTime*4);
  craque-=Time.deltaTime; if(craque<0){ craque=Random.Range(2.2f,6f); if(nav.aBord)Un("craque"+Random.Range(0,3),.14f,Random.Range(.8f,1.15f)); } }
 void Un(string n,float v,float p){ var s=gameObject.AddComponent<AudioSource>(); s.clip=clips[n]; s.volume=v; s.pitch=p; s.Play(); Destroy(s,clips[n].length/p+.1f); }
 public static void Jouer(string n,Vector3 o,float v){ if(!moi||!moi.clips.ContainsKey(n))return; var g=new GameObject("son"); g.transform.position=o; var s=g.AddComponent<AudioSource>(); s.clip=moi.clips[n]; s.volume=v; s.spatialBlend=.7f; s.minDistance=12; s.maxDistance=400; s.pitch=Random.Range(.93f,1.07f); s.Play(); Destroy(g,s.clip.length+.2f); }
 public static void Continu(string n){ if(moi&&moi.vu.ContainsKey(n))moi.vu[n]=Time.time; }
 public static void Pas(bool bois){ if(moi)moi.Un((bois?"pas":"herbe")+Random.Range(0,4),bois?.30f:.16f,Random.Range(.92f,1.08f)); }
}
