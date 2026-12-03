using UnityEngine; using UnityEngine.Rendering;
// Corps du joueur : choisit et fond les animations selon ce qu'il fait. V : premiere ou troisieme personne. G : saluer.
[DefaultExecutionOrder(100)] public class Perso : MonoBehaviour {
 public Marcheur m; public Navire nav; public Animation anim; public SkinnedMeshRenderer peau; public bool trois; float dist=3.2f,tour,dernierVy,atter=-9,salue=-9,tir=-9,face; int tirsVus; string en=""; bool solAvant=true; float air;
 float th; readonly System.Collections.Generic.Dictionary<string,Transform> os=new System.Collections.Generic.Dictionary<string,Transform>();
 Transform O(string n){ if(os.Count==0)foreach(var t in GetComponentsInChildren<Transform>())os[t.name]=t; return os.TryGetValue(n,out var r)?r:null; }
 // cinematique inverse a deux os : le poignet va sur la cible, la main garde son orientation
 void Main(string c,Vector3 cib,Vector3 pole){ var a=O("bras_"+c); var b=O("avant_"+c); var h=O("main_"+c); if(!a||!b||!h)return; var q=h.rotation; float l1=Vector3.Distance(a.position,b.position),l2=Vector3.Distance(b.position,h.position); var d=cib-a.position; float L=Mathf.Min(d.magnitude,(l1+l2)*.995f); d.Normalize(); float ca=Mathf.Clamp((l1*l1+L*L-l2*l2)/(2*l1*L),-1,1); var po=Vector3.ProjectOnPlane(pole,d).normalized; var k=a.position+(d*ca+po*Mathf.Sqrt(1-ca*ca))*l1; a.rotation=Quaternion.FromToRotation(b.position-a.position,k-a.position)*a.rotation; b.rotation=Quaternion.FromToRotation(h.position-b.position,a.position+d*L-b.position)*b.rotation; h.rotation=q; }
 public float EcartMain(string c,float s){ var p=nav.Jante(s,th,out var rad); return Vector3.Distance(O("main_"+c).position,nav.transform.TransformPoint(p-Vector3.back*.085f+rad*.02f)); }
 void Start(){ foreach(AnimationState s in anim){ s.wrapMode=(s.name=="feu"||s.name=="reception"||s.name=="salut")?WrapMode.ClampForever:WrapMode.Loop; } face=m.lacet; Voir(); }
 public void Voir(){ peau.shadowCastingMode=trois?ShadowCastingMode.On:ShadowCastingMode.ShadowsOnly; }
 void Jouer(string n,float v=1,float fondu=.18f){ var s=anim[n]; if(s==null)return; s.speed=v; if(en!=n){ if(s.wrapMode==WrapMode.ClampForever)s.time=0; anim.CrossFade(n,fondu); en=n; } }
 void Update(){ if(Input.GetKeyDown(KeyCode.V)&&!m.Essaie){ trois=!trois; Voir(); } if(Input.GetKeyDown(KeyCode.G)&&!m.Essaie)salue=Time.time; }
 public void Saluer(){ salue=Time.time; }
 void LateUpdate(){ if(!m||!anim)return; float dt=Time.deltaTime; var l=m.transform.position; bool bord=nav&&nav.aBord; var loc=bord?nav.fantome.InverseTransformPoint(l):l; float but=m.lacet; var el=m.Elan; el.y=0; float v=el.magnitude; var rel=Quaternion.Inverse(Quaternion.Euler(0,m.lacet,0))*el; bool sol=m.AuSol;
  if(sol)air=0; else air+=dt; if(sol&&!solAvant&&dernierVy<-4.2f)atter=Time.time; solAvant=sol; dernierVy=m.Vy; if(nav&&nav.tirs!=tirsVus){ tirsVus=nav.tirs; if(bord&&nav.Servi)tir=Time.time; }
  bool fixe=false; Quaternion q=Quaternion.identity;
  if(bord&&nav.pilote){ loc=Navire.L(0,-10.20f,5.96f); but=180; fixe=true; string n=nav.barre>.18f?"barre_d":nav.barre<-.18f?"barre_g":"barre"; Jouer(n,1,.45f); }
  else if(bord&&nav.Servi){ nav.PosteCanon(out loc,out but); fixe=true; if(Time.time-tir<1.2f)Jouer("feu",1,.06f); else Jouer("canon",1,.3f); }
  else if(bord&&nav.Grimpe){ but=180; fixe=true; float g=Input.GetAxisRaw("Vertical"); if(m.Essaie)g=1; Jouer("grimper",Mathf.Abs(g)<.1f?0:g*1.7f,.2f); loc.y-=.25f; }
  else if(bord&&nav.Leve){ nav.PosteCabestan(out loc,out but); fixe=true; Jouer("cabestan",1.25f,.25f); }
  else if(bord&&nav.Tient){ Jouer("cordes",nav.Tire?1.15f:.12f,.25f); }
  else if(m.Nage){ Jouer("nage",.8f+v*.25f,.3f); loc.y+=.15f; if(v>.4f)but=Mathf.Atan2(el.x,el.z)*Mathf.Rad2Deg; }
  else if(air>.16f){ Jouer("saut",1,.10f); }
  else if(Time.time-atter<.42f&&v<2.2f){ Jouer("reception",1.35f,.05f); }
  else if(v>.35f){ if(trois){ but=Mathf.Atan2(el.x,el.z)*Mathf.Rad2Deg; if(v>3.6f)Jouer("course",v/5f,.16f); else Jouer("marche",v/1.7f,.18f); } else if(rel.z<-.4f*v)Jouer("recule",v/1.4f); else if(Mathf.Abs(rel.x)>.75f*v)Jouer(rel.x>0?"cote_d":"cote_g",v/1.5f); else if(v>3.6f)Jouer("course",v/5f); else Jouer("marche",v/1.7f); }
  else if(Time.time-salue<2.5f)Jouer("salut",1,.15f); else { Jouer("repos",1,.28f); if(trois&&!fixe)but=face; }
  face=fixe?but:Mathf.LerpAngle(face,but,1-Mathf.Exp(-dt*(trois?11:18))); q=Quaternion.Euler(0,face,0);
  if(bord){ transform.position=nav.transform.TransformPoint(loc); transform.rotation=nav.transform.rotation*q; } else { transform.position=loc; transform.rotation=q; }
  if(bord&&nav.pilote){ float w=nav.barre*430; float but2=w-Mathf.Round(w/64)*64; th=Mathf.MoveTowards(th,but2,dt*420); foreach(var (c,s) in new[]{("g",-1f),("d",1f)}){ var p=nav.Jante(s,th,out var rad); var av=Vector3.back; var cib=nav.transform.TransformPoint(p-av*.085f+rad*.02f); Main(c,cib,nav.transform.TransformDirection(new Vector3(-s*.9f,-.55f,.35f))); } }
  if(trois&&!(bord&&nav.Servi)){ var ct=m.cam.transform; var pivL=l+Vector3.up*1.62f; if(fixe&&bord)pivL=nav.fantome.TransformPoint(loc)+Vector3.up*1.62f; var rq=Quaternion.Euler(m.tangage,m.lacet,0); var ep=rq*new Vector3(.42f,.10f,0); float vise=bord?2.7f:2.9f; var dir=rq*Vector3.back; int msk=~(1<<2); float d=vise; if(Physics.SphereCast(pivL+ep*.5f,.16f,dir,out var h,vise,msk,QueryTriggerInteraction.Ignore))d=Mathf.Max(.7f,h.distance-.05f); dist=Mathf.Lerp(dist,d,1-Mathf.Exp(-dt*(d<dist?30:5))); var p=pivL+ep+dir*dist; if(bord){ ct.position=nav.transform.TransformPoint(nav.fantome.InverseTransformPoint(p)); ct.rotation=nav.transform.rotation*rq; } else { ct.position=p; ct.rotation=rq; } }
 }
}
