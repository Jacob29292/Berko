using UnityEngine; using System.Collections; using System.Collections.Generic; using System.IO; using System.Linq;
// Marche a la premiere personne : W A S D (ou fleches), souris, Maj pour courir, Espace pour sauter, E pour les portes, Echap pour la souris, F pour finir.
[RequireComponent(typeof(CharacterController))] public class Marcheur : MonoBehaviour {
 public Camera cam; public Vector3 depart; public Navire navire; CharacterController cc; [System.NonSerialized] public float lacet,tangage; [System.NonSerialized] public float oeil=1.65f; float vy,bal,pas; Vector3 elan; public Perso perso; public Vector3 Elan=>elan; public float Vy=>vy; public bool AuSol=>cc&&cc.isGrounded; public bool Essaie=>essai; public bool Nage=>transform.position.y<-.95f; string mot=""; bool essai; float fps; Texture2D noir;
 readonly Dictionary<Transform,(Quaternion f,bool ouvert,float t)> portes=new Dictionary<Transform,(Quaternion,bool,float)>();
 void Start(){ cc=GetComponent<CharacterController>(); essai=System.Environment.GetCommandLineArgs().Contains("-essai"); lacet=transform.eulerAngles.y;
  foreach(var t in FindObjectsByType<Transform>(FindObjectsSortMode.None)) if((t.name.StartsWith("battant")||t.name.StartsWith("porte_cabine")||t.name.StartsWith("phare_porte"))&&!t.name.Contains("col")) portes[t]=(t.localRotation,false,0);
  noir=new Texture2D(1,1); noir.SetPixel(0,0,new Color(0,0,0,.5f)); noir.Apply();
  if(!essai&&navire)navire.Monter(this,Navire.L(.9f,-12.2f,6),180); if(essai)StartCoroutine(Essai()); else { Cursor.lockState=CursorLockMode.Locked; Cursor.visible=false; } }
 void Update(){ fps=Mathf.Lerp(fps,1/Mathf.Max(1e-4f,Time.unscaledDeltaTime),.05f); Portes(); if(essai)return;
  if(Input.GetKeyDown(KeyCode.Escape)){ bool l=Cursor.lockState==CursorLockMode.Locked; Cursor.lockState=l?CursorLockMode.None:CursorLockMode.Locked; Cursor.visible=l; }
  if(Cursor.visible&&Input.GetMouseButtonDown(0)){ Cursor.lockState=CursorLockMode.Locked; Cursor.visible=false; }
  if(Input.GetKeyDown(KeyCode.F)&&Cursor.visible)Application.Quit();
  if(Cursor.lockState==CursorLockMode.Locked){ lacet+=Input.GetAxisRaw("Mouse X")*2.2f; tangage=Mathf.Clamp(tangage-Input.GetAxisRaw("Mouse Y")*2.2f,-85,85); }
  string mn=""; if(navire){ bool pris=navire.Gere(this); mn=navire.mot; if(pris){mot=mn;return;} }
  Avancer(new Vector2(Input.GetAxisRaw("Horizontal"),Input.GetAxisRaw("Vertical")),Input.GetKey(KeyCode.LeftShift),Input.GetKeyDown(KeyCode.Space)); Viser(); if(Input.GetKeyDown(KeyCode.E)&&vise&&mn=="")Basculer(vise); if(mn!="")mot=mn; }
 Transform vise;
 void Viser(){ vise=null; float m=3.2f; foreach(var p in portes.Keys){ var b=p.GetComponentInChildren<Renderer>(); var c=b?b.bounds.center:p.position; float d=Vector3.Distance(c,transform.position+Vector3.up*1.2f); if(d<m&&Vector3.Dot((c-cam.transform.position).normalized,cam.transform.forward)>.4f){m=d;vise=p;} } mot=vise?(portes[vise].ouvert?"E : fermer":"E : ouvrir"):""; }
 void Basculer(Transform p){ var v=portes[p]; portes[p]=(v.f,!v.ouvert,v.t); }
 void Portes(){ foreach(var p in portes.Keys.ToList()){ var v=portes[p]; float but=v.ouvert?1:0; if(Mathf.Approximately(v.t,but))continue; float t=Mathf.MoveTowards(v.t,but,Time.deltaTime/.6f); portes[p]=(v.f,v.ouvert,t); p.rotation=Quaternion.AngleAxis(85*Mathf.SmoothStep(0,1,t),Vector3.up)*(p.parent?p.parent.rotation:Quaternion.identity)*v.f; } }
 public void Avancer(Vector2 e,bool court,bool saut){ transform.rotation=Quaternion.Euler(0,lacet,0); cam.transform.localRotation=Quaternion.Euler(tangage,0,0); var d=transform.right*e.x+transform.forward*e.y; if(d.sqrMagnitude>1)d.Normalize();
  bool nage=transform.position.y<-.95f; float v=(court?5.6f:2.7f)*(nage?.55f:1);
  if(cc.isGrounded){ vy=saut?5.2f:-3f; } else vy-=14*Time.deltaTime; if(nage)vy=Mathf.Lerp(vy,(-.9f-transform.position.y)*4+(Input.GetKey(KeyCode.Space)?2:0),.2f);
  elan=Vector3.Lerp(elan,d*v,1-Mathf.Exp(-Time.deltaTime*(cc.isGrounded?11:3))); cc.Move((elan+Vector3.up*vy)*Time.deltaTime); if(cc.isGrounded&&d.sqrMagnitude>.1f){ pas+=v*Time.deltaTime; if(pas>1.9f){ pas=0; Sons.Pas(navire&&navire.aBord); } } bal+=d.magnitude*v*Time.deltaTime*(cc.isGrounded?1:0); oeil=1.65f+Mathf.Sin(bal*2.1f)*.025f; cam.transform.localPosition=new Vector3(0,oeil,0);
  if(transform.position.y<-25)Remettre(depart); }
 public void Remettre(Vector3 p){ cc.enabled=false; transform.position=p; vy=0; elan=Vector3.zero; cc.enabled=true; }
 void OnGUI(){ if(essai)return; var s=new GUIStyle(GUI.skin.label){fontSize=20,alignment=TextAnchor.MiddleCenter}; s.normal.textColor=Color.white; float W=Screen.width,H=Screen.height; GUI.DrawTexture(new Rect(W/2-2,H/2-2,4,4),Texture2D.whiteTexture);
  if(mot!=""){ float lm=Mathf.Max(180,mot.Length*11+30); GUI.DrawTexture(new Rect(W/2-lm/2,H*.72f,lm,36),noir); GUI.Label(new Rect(W/2-lm/2,H*.72f,lm,36),mot,s); }
  if(Time.timeSinceLevelLoad<14){ GUI.DrawTexture(new Rect(W/2-620,H-64,1240,44),noir); GUI.Label(new Rect(W/2-620,H-64,1240,44),"W A S D : marcher    Souris : regarder    Maj : courir    Espace : sauter    E : agir    V : vue    G : saluer    O : autre eau    T : toon    Échap : souris",s); }
  if(Cursor.visible){ GUI.DrawTexture(new Rect(W/2-230,H/2-50,460,64),noir); GUI.Label(new Rect(W/2-230,H/2-50,460,64),"Clique pour continuer. F pour quitter.",s); } }
 // ---- essai automatique : suit les chemins, entre dans les maisons, mesure
 public Vector3[] etapes; public string[] noms;
 IEnumerator Essai(){ string D="C:/Users/berge/navigx-atelier/polissage/unity/essai/"; Directory.CreateDirectory(D); var log=new StreamWriter(D+"essai.txt"){AutoFlush=true}; yield return new WaitForSeconds(2); QualitySettings.vSyncCount=0; Application.targetFrameRate=-1;
  int bons=0; for(int k=0;k+1<etapes.Length;k+=2){ Remettre(etapes[k]+Vector3.up*.3f); yield return new WaitForSeconds(.6f); var but=etapes[k+1]; float t=0,im=0,dt=0; float lim=Vector3.Distance(etapes[k],but)/2.4f+14; var pr=transform.position; float bloc=0; float plusBas=99;
   foreach(var p in portes.Keys.ToList()){ if(Vector3.Distance(p.position,etapes[k])<14&&!portes[p].ouvert)Basculer(p); } yield return new WaitForSeconds(.8f); int f0=Time.frameCount; float t0=Time.unscaledTime; bool photo=false;
   while(t<lim){ var d=but-transform.position; d.y=0; if(d.magnitude<1.2f)break; lacet=Mathf.Atan2(d.x,d.z)*Mathf.Rad2Deg; tangage=4; Avancer(new Vector2(0,1),true,false); t+=Time.deltaTime; bloc+=Time.deltaTime; if(bloc>2){ bloc=0; if(Vector3.Distance(pr,transform.position)<.6f)break; pr=transform.position; } plusBas=Mathf.Min(plusBas,transform.position.y); if(!photo&&t>1.2f){photo=true;ScreenCapture.CaptureScreenshot(D+noms[k/2]+".png");} yield return null; }
   var r=but-transform.position; r.y=0; bool ok=r.magnitude<1.6f; if(ok)bons++; log.WriteLine($"{(ok?"OK":"ECHEC")} {noms[k/2]} reste {r.magnitude:F1} m, position {transform.position}, {(Time.frameCount-f0)/(Time.unscaledTime-t0):F0} images/s"); yield return new WaitForSeconds(.3f); }
  if(navire)yield return navire.Essai(this,log,D);
  log.WriteLine($"RESULTAT {bons}/{etapes.Length/2}"); log.Close(); Application.Quit(); }
}
