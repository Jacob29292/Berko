using UnityEngine; using System.Collections; using System.IO;
// Navire jouable : flotte sur la meme houle que la mer, se pilote a la barre. A bord, le joueur marche dans une copie fixe
// (le fantome) et la camera est reportee sur le vrai navire : aucune secousse sous les pieds.
public class Navire : MonoBehaviour {
 public Transform fantome,roue,aiguille; Quaternion aig0; public float cap,vitesse,barre,voiles; public bool aBord,pilote; public string mot="";
 static readonly Vector4[] ON={new Vector4(.93f,.37f,64,.95f),new Vector4(.62f,.78f,43,.62f),new Vector4(.99f,-.14f,27,.44f),new Vector4(.36f,.93f,17,.27f),new Vector4(.80f,-.60f,11,.17f),new Vector4(-.25f,.97f,7,.10f)};
 Vector3 pos; float lx,lz,ly; Quaternion q0; public Texture2D masque; public System.Collections.Generic.List<Transform> flammes=new System.Collections.Generic.List<Transform>(); float toile; readonly System.Collections.Generic.Dictionary<Transform,Quaternion> flr=new System.Collections.Generic.Dictionary<Transform,Quaternion>(); public static readonly Vector3 Vent=new Vector3(.45f,0,-.89f).normalized; Quaternion roue0;
 void Start(){ pos=transform.position; pos.y=0; cap=transform.eulerAngles.y; aig0=aiguille?aiguille.localRotation:Quaternion.identity; roue0=roue?roue.localRotation:Quaternion.identity; }
 float Ampl(float x,float z){ float d=60; if(masque&&Mathf.Abs(x)<395&&Mathf.Abs(z)<395)d=(.5f-masque.GetPixelBilinear(x/800+.5f,z/800+.5f).g)*120; return Mathf.Lerp(.16f,1,Mathf.SmoothStep(0,1,Mathf.Clamp01((d-8)/52))); }
 Vector3 Dep(float x,float z,float am){ var r=Vector3.zero; float t=Time.timeSinceLevelLoad; foreach(var o in ON){ float k=6.2831853f/o.z,a=o.w*am,f=k*(o.x*x+o.y*z)-Mathf.Sqrt(9.81f*k)*t; r+=new Vector3(.85f*a*o.x*Mathf.Cos(f),a*Mathf.Sin(f),.85f*a*o.y*Mathf.Cos(f)); } return r; }
 public float Eau(float x,float z){ float am=Ampl(x,z); var d=Dep(x,z,am); d=Dep(x-d.x,z-d.z,am); d=Dep(x-d.x,z-d.z,am); return d.y; }
 public Vector3 Proue=>Quaternion.Euler(0,cap,0)*Vector3.back;
 bool Terre(Vector3 p){ return Physics.Raycast(new Vector3(p.x,60,p.z),Vector3.down,out var h,80)&&h.point.y>-3.0f; }
 void Update(){ float dt=Mathf.Min(Time.deltaTime,.05f); float allure=Mathf.Lerp(.35f,1,Mathf.SmoothStep(0,1,(Vector3.Dot(Proue,Vent)+.6f)/1.2f)); toile=Mathf.MoveTowards(toile,Mathf.Max(0,voiles),dt*.35f); float but=voiles>0?toile*allure*9:voiles*9; Shader.SetGlobalVector("_NavVoile",new Vector4(toile,Mathf.Lerp(.25f,1,allure),0,0)); if(aiguille)aiguille.localRotation=Quaternion.AngleAxis(-cap,aiguille.parent.InverseTransformDirection(transform.up))*aig0; foreach(var fl in flammes){ var loc=Quaternion.Inverse(Quaternion.Euler(0,cap,0))*Vent; fl.localRotation=Quaternion.AngleAxis(Mathf.Atan2(-loc.x,-loc.z)*Mathf.Rad2Deg,fl.parent.InverseTransformDirection(transform.up))*(flr.TryGetValue(fl,out var q1)?q1:(flr[fl]=fl.localRotation)); } vitesse=Mathf.MoveTowards(vitesse,but,dt*(but>vitesse?.8f:1.3f)); var av=Proue;
  if(vitesse>.05f)foreach(var s in new[]{-4f,0,4f}) if(Terre(pos+av*17+Quaternion.Euler(0,cap,0)*Vector3.right*s)){ vitesse=0; voiles=Mathf.Min(0,voiles); break; }
  if(vitesse<-.05f&&Terre(pos-av*18)){ vitesse=0; voiles=Mathf.Max(0,voiles); }
  cap+=barre*dt*Mathf.Lerp(1.2f,9,Mathf.Clamp01(Mathf.Abs(vitesse)/6)); pos+=av*vitesse*dt; var r=Quaternion.Euler(0,cap,0)*Vector3.right;
  float a=Eau(pos.x+av.x*12,pos.z+av.z*12),b=Eau(pos.x-av.x*12,pos.z-av.z*12),c=Eau(pos.x+r.x*4.5f,pos.z+r.z*4.5f),d=Eau(pos.x-r.x*4.5f,pos.z-r.z*4.5f);
  float e=1-Mathf.Exp(-dt*1.9f); ly=Mathf.Lerp(ly,(a+b+c+d)*.25f*.9f,e); lx=Mathf.Lerp(lx,Mathf.Atan2(a-b,24)*Mathf.Rad2Deg*.75f,e); lz=Mathf.Lerp(lz,Mathf.Atan2(c-d,9)*Mathf.Rad2Deg*.35f-barre*vitesse*.45f,e);
  transform.position=new Vector3(pos.x,ly,pos.z); transform.rotation=Quaternion.Euler(0,cap,0)*Quaternion.Euler(lx,0,lz); if(roue)roue.localRotation=Quaternion.AngleAxis(barre*200,roue.parent.InverseTransformDirection(transform.forward))*roue0;
  Shader.SetGlobalVector("_NavPos",new Vector4(pos.x,0,pos.z,Mathf.Abs(vitesse))); Shader.SetGlobalVector("_NavDir",av); }
 // ---- joueur
 public static Vector3 L(float bx,float by,float z)=>new Vector3(-bx,z,-by);
 public Vector3 F(Vector3 l)=>fantome.TransformPoint(l);
 public Vector3 Local(Marcheur m)=>fantome.InverseTransformPoint(m.transform.position);
 public void Monter(Marcheur m,Vector3 l,float lacet){ aBord=true; m.Remettre(F(l)); m.lacet=lacet; }
 static readonly Vector3 BARRE=L(0,-11.55f,5.97f);
 // vrai si le navire a pris la main sur ce tour
 public bool Gere(Marcheur m){ mot=""; float dt=Time.deltaTime;
  if(!aBord){ barre=Mathf.MoveTowards(barre,0,dt); var d=transform.InverseTransformPoint(m.transform.position); if(Mathf.Abs(d.x)<13&&Mathf.Abs(d.z)<24){ mot="E : monter à bord"; if(Input.GetKeyDown(KeyCode.E))Monter(m,L(0,-3.4f,2.7f),180); } return false; }
  var l=Local(m);
  if(pilote){ if(Input.GetKeyDown(KeyCode.E)){pilote=false; return true;} float h=Input.GetAxisRaw("Horizontal"),v=Input.GetAxisRaw("Vertical"); barre=Mathf.MoveTowards(barre,h,dt*.55f); voiles=Mathf.Clamp(voiles+v*dt*.5f,-.15f,1); m.Remettre(F(BARRE)); m.Avancer(Vector2.zero,false,false); mot="A D : tourner    W S : voiles "+Mathf.RoundToInt(voiles*100)+" %    E : lâcher la barre"; return true; }
  barre=Mathf.MoveTowards(barre,0,dt*.3f);
  if((l-BARRE).magnitude<2.2f){ mot="E : prendre la barre"; if(Input.GetKeyDown(KeyCode.E)){ pilote=true; m.lacet=180; m.tangage=2; return true; } }
  else if(Mathf.Abs(l.x)>3.4f&&l.y<4.2f&&Mathf.Abs(l.z)<9){ if(Rive(l,out var p)){ mot="E : débarquer"; if(Input.GetKeyDown(KeyCode.E)){ Quitter(m,p); return false; } } }
  if(l.y<.6f||Mathf.Abs(l.x)>7.5f){ Quitter(m,new Vector3(m.cam.transform.position.x,-.8f,m.cam.transform.position.z)); }
  return false; }
 bool Rive(Vector3 l,out Vector3 p){ var o=transform.TransformPoint(l); var s=transform.right*Mathf.Sign(l.x); s.y=0; for(float k=2;k<16;k+=1){ var q=o+s.normalized*k; if(Physics.Raycast(new Vector3(q.x,14,q.z),Vector3.down,out var h,16)&&h.point.y>.15f){ p=h.point+Vector3.up*.2f; return true; } } p=o; return false; }
 public void Quitter(Marcheur m,Vector3 p){ float y=m.lacet+cap; aBord=pilote=false; m.Remettre(p); m.lacet=y; m.cam.transform.localRotation=Quaternion.identity; }
 public Marcheur joueur;
 void LateUpdate(){ if(!aBord||!joueur)return; var ct=joueur.cam.transform; var lo=fantome.InverseTransformPoint(joueur.transform.position+Vector3.up*joueur.oeil); ct.position=transform.TransformPoint(lo); ct.rotation=transform.rotation*Quaternion.Euler(joueur.tangage,joueur.lacet,0); }
 // ---- essai automatique
 public IEnumerator Essai(Marcheur m,StreamWriter log,string D){ int bons=0,tot=0; Vector3 d0=transform.position;
  var T=new (string,Vector3,Vector3)[]{("pont_avant_arriere",L(1.95f,6.2f,2.8f),L(1.95f,-4.2f,2.7f)),("escalier_chateau_tribord",L(3.15f,-.8f,2.8f),L(3.15f,-8.2f,6)),("escalier_chateau_babord",L(-3.15f,-.8f,2.8f),L(-3.15f,-8.2f,6)),("chateau_vers_barre",L(2.4f,-8.4f,6.1f),L(1.6f,-11.4f,6)),("entre_cabine",L(0,-4.6f,2.8f),L(0,-10,2.7f)),("escalier_gaillard",L(2.25f,5.2f,2.8f),L(2.25f,10.2f,4.5f)),("gaillard_proue",L(1.2f,9.4f,4.6f),L(.6f,13,4.5f)),("descend_chateau",L(3.15f,-8.4f,6.1f),L(3.15f,-1.2f,2.7f))};
  foreach(var (n,a,b) in T){ tot++; Monter(m,a,180); yield return new WaitForSeconds(.5f); float t=0; while(t<9){ var v=F(b)-m.transform.position; v.y=0; if(v.magnitude<.5f)break; m.lacet=Mathf.Atan2(v.x,v.z)*Mathf.Rad2Deg; m.tangage=4; m.Avancer(new Vector2(0,1),false,false); t+=Time.deltaTime; yield return null; } var l=Local(m); bool ok=(l-b).magnitude<1.1f; if(ok)bons++; ScreenCapture.CaptureScreenshot(D+"nav_"+n+".png"); log.WriteLine((ok?"OK ":"ECHEC ")+n+" arrive "+l.ToString("F1")+" voulu "+b.ToString("F1")); yield return new WaitForSeconds(.3f); }
  Monter(m,BARRE,180); m.tangage=2; pilote=true; voiles=1; float cap0=cap; float tt=0,pire=0,haut=0; int f0=Time.frameCount; float u0=Time.unscaledTime; bool ph=false; while(tt<26){ barre=tt>12?Mathf.MoveTowards(barre,1,Time.deltaTime*.5f):0; m.Remettre(F(BARRE)); m.Avancer(Vector2.zero,false,false); pire=Mathf.Max(pire,Mathf.Abs(lx)+Mathf.Abs(lz)); haut=Mathf.Max(haut,Mathf.Abs(ly)); tt+=Time.deltaTime; if(!ph&&tt>10){ph=true;ScreenCapture.CaptureScreenshot(D+"nav_pilote.png");} yield return null; }
  ScreenCapture.CaptureScreenshot(D+"nav_vire.png"); var dep=transform.position-d0; tot++; bool okn=dep.magnitude>50&&Mathf.Abs(cap-cap0)>30; if(okn)bons++; log.WriteLine((okn?"OK ":"ECHEC ")+$"navigue {dep.magnitude:F0} m, cap {cap-cap0:F0} degres, vitesse {vitesse:F1}, inclinaison max {pire:F1}, houle max {haut:F2} m, {(Time.frameCount-f0)/(Time.unscaledTime-u0):F0} images/s");
  // echouage : droit sur l'ile, doit s'arreter avant la terre
  cap=0; pos=new Vector3(0,0,300); barre=0; voiles=1; float te=0; while(te<70){ m.Remettre(F(BARRE)); m.Avancer(Vector2.zero,false,false); te+=Time.deltaTime; yield return null; } tot++; bool sec=vitesse<.1f&&pos.z>90; if(sec)bons++; ScreenCapture.CaptureScreenshot(D+"nav_rive.png"); log.WriteLine((sec?"OK ":"ECHEC ")+"arret devant la terre, z "+pos.z.ToString("F0")+" vitesse "+vitesse.ToString("F1")); yield return new WaitForSeconds(.5f);
  log.WriteLine($"NAVIRE {bons}/{tot}"); aBord=pilote=false; }
}
