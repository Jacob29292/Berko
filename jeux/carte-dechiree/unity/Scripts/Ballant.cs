using UnityEngine; using System.Collections.Generic;
// Poids du corps : barbe, queue de cheveux et pans du manteau suivent avec retard ; le corps penche a l'elan et dans les virages ; la tete regarde ou il va.
[DefaultExecutionOrder(103)] public class Ballant : MonoBehaviour {
 public Perso perso; public Marcheur m; public Navire nav; public float ecartMax;
 class Os { public Transform t; public float lon,raide,frein,max; public Vector3 p,v; public Vector3 bp; public Quaternion br,er; public bool vu; }
 readonly List<Os> os=new List<Os>(); Transform tete,dos; bool bordAvant; bool pret; Vector3 vAvant; float penX,penZ,tour,yAvant; Quaternion tb,te,db,de; bool tv;
 void Awake(){ var d=new Dictionary<string,Transform>(); foreach(var t in GetComponentsInChildren<Transform>())d[t.name]=t; void A(string n,float l,float r,float f,float mx){ if(d.TryGetValue(n,out var t))os.Add(new Os{t=t,lon=l,raide=r,frein=f,max=mx}); }
  A("barbe1",.09f,260,17,16); A("barbe2",.08f,170,12,26); A("queue1",.10f,170,10,34); A("queue2",.12f,110,8,46); foreach(var c in new[]{"g","d"}){ A("pan1_"+c,.21f,130,10,26); A("pan2_"+c,.22f,80,7,40); A("flanc1_"+c,.20f,150,11,20); A("flanc2_"+c,.20f,90,8,34); } tete=d["tete"]; dos=d["dos"]; }
 void LateUpdate(){ if(!perso||!m)return; float dt=Mathf.Min(Time.deltaTime,.033f); if(dt<=0)return; bool bord=nav&&nav.aBord; Vector3 Vers(Vector3 w)=>bord?nav.transform.InverseTransformPoint(w):w; Vector3 De(Vector3 l)=>bord?nav.transform.TransformPoint(l):l; if(bord!=bordAvant){ bordAvant=bord; pret=false; }
  // penche : seulement quand il se deplace librement
  var el=m.Elan; el.y=0; float yaw=(bord?(Quaternion.Inverse(nav.transform.rotation)*transform.rotation):transform.rotation).eulerAngles.y; float dy=Mathf.DeltaAngle(yAvant,yaw)/dt; yAvant=yaw; if(!pret){ dy=0; vAvant=el; penX=penZ=tour=0; } var acc=(el-vAvant)/dt; vAvant=el; var la=Quaternion.Inverse(Quaternion.Euler(0,yaw,0))*Vector3.ClampMagnitude(acc,14); float v=el.magnitude; bool libre=!perso.fixe&&!m.Nage&&!m.EnTrajet;
  float bx=libre?Mathf.Clamp(la.z*.55f+Mathf.Max(0,v-3f)*1.1f,-7,9):0, bz=libre?Mathf.Clamp(-dy*v*.011f,-11,11):0; penX=Mathf.Lerp(penX,bx,1-Mathf.Exp(-dt*6)); penZ=Mathf.Lerp(penZ,bz,1-Mathf.Exp(-dt*7)); if(libre&&perso.trois)transform.rotation=transform.rotation*Quaternion.Euler(penX,0,penZ);
  // tete et dos : anticipent le virage, se redressent contre la penche
  if(tv&&Memes(tete.localRotation,te))tete.localRotation=tb; if(tv&&Memes(dos.localRotation,de))dos.localRotation=db; tb=tete.localRotation; db=dos.localRotation; float bt=libre&&perso.trois?Mathf.Clamp(dy*.14f,-28,28):0; tour=Mathf.Lerp(tour,bt,1-Mathf.Exp(-dt*5)); var h=transform.up; dos.rotation=Quaternion.AngleAxis(tour*.25f,h)*dos.rotation; tete.rotation=Quaternion.AngleAxis(tour*.75f,h)*Quaternion.AngleAxis(-penZ*.6f,transform.forward)*Quaternion.AngleAxis(-penX*.5f,transform.right)*tete.rotation; te=tete.localRotation; de=dos.localRotation; tv=true;
  ecartMax=0; foreach(var o in os){ if(o.vu&&Memes(o.t.localRotation,o.er))o.t.localRotation=o.br; o.br=o.t.localRotation; var cible=Vers(o.t.position+o.t.up*o.lon); if(!pret||(cible-o.p).sqrMagnitude>4){ o.p=cible; o.v=Vector3.zero; }
   // deux demi-pas : stable meme a basse cadence
   for(int k=0;k<2;k++){ float h2=dt*.5f; o.v+=((cible-o.p)*o.raide-o.v*o.frein)*h2; o.p+=o.v*h2; }
   var a=o.t.position; var d0=o.t.up; var d1=De(o.p)-a; if(d1.sqrMagnitude<1e-6f)continue; var q=Quaternion.FromToRotation(d0,d1.normalized); q.ToAngleAxis(out float an,out var ax); if(an>180){ an=360-an; ax=-ax; } if(float.IsNaN(ax.x)||float.IsInfinity(ax.x))continue; ecartMax=Mathf.Max(ecartMax,an); an=Mathf.Min(an,o.max); o.t.rotation=Quaternion.AngleAxis(an,ax)*o.t.rotation; o.p=Vers(a+Quaternion.AngleAxis(an,ax)*d0*Mathf.Min(d1.magnitude,o.lon*1.15f)); o.er=o.t.localRotation; o.vu=true; }
  pret=true; }
 static bool Memes(Quaternion a,Quaternion b)=>a.x==b.x&&a.y==b.y&&a.z==b.z&&a.w==b.w;
}
