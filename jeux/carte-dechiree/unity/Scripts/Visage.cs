using UnityEngine; using System.Collections.Generic;
// Visage : regard, clignements, sourcils, coins de la bouche, joues, machoire. S'ajoute par-dessus les animations.
[DefaultExecutionOrder(105)] public class Visage : MonoBehaviour {
 public Perso perso; public Marcheur m; public Navire nav; public float sourire,effort,surprise,fatigue; readonly Dictionary<string,Transform> os=new Dictionary<string,Transform>(); Vector3 hd,dr,av; Transform tete; float cli=2,ferme; Vector2 reg,butReg; float prochain; bool pret;
 public void Preparer(){ if(pret)return; pret=true; foreach(var t in GetComponentsInChildren<Transform>())os[t.name]=t; tete=os["tete"]; hd=tete.InverseTransformDirection(transform.up); dr=tete.InverseTransformDirection(transform.right); av=tete.InverseTransformDirection(transform.forward); }
 void Awake(){ Preparer(); }
 // si l'animation n'a pas reecrit un os depuis la derniere image, on le remet a sa base : sinon les deplacements s'additionnent sans fin
 static readonly string[] BOUGES={"oeil_g","oeil_d","paup_g","paup_d","sourcil_g","sourcil_d","coin_g","coin_d","joue_g","joue_d","machoire"}; readonly Vector3[] bp=new Vector3[11],ep=new Vector3[11]; readonly Quaternion[] br=new Quaternion[11],er=new Quaternion[11]; bool vu;
 void Avant(){ for(int k=0;k<11;k++){ var t=os[BOUGES[k]]; if(vu&&t.localPosition==ep[k]&&t.localRotation==er[k]){ t.localPosition=bp[k]; t.localRotation=br[k]; } bp[k]=t.localPosition; br[k]=t.localRotation; } }
 void Apres(){ for(int k=0;k<11;k++){ var t=os[BOUGES[k]]; ep[k]=t.localPosition; er[k]=t.localRotation; } vu=true; }
 // sourire, effort, surprise : 0 a 1 ; regard en degres (x droite, y haut) ; paupieres fermees 0 a 1
 public void Appliquer(float so,float ef,float su,float fa,Vector2 r,float pa){ var H=tete.TransformDirection(hd).normalized; var D=tete.TransformDirection(dr).normalized; var A=tete.TransformDirection(av).normalized; float e=tete.lossyScale.x>0?1:1;
  foreach(var c in new[]{"g","d"}){ float s=c=="g"?-1:1; var oe=os["oeil_"+c]; oe.rotation=Quaternion.AngleAxis(r.x,H)*Quaternion.AngleAxis(-r.y,D)*oe.rotation;
   var pp=os["paup_"+c]; float fer=Mathf.Clamp(pa+ef*.34f+so*.18f+fa*.35f-su*.42f-r.y*.012f,-.5f,1); pp.rotation=Quaternion.AngleAxis(fer*46,D)*pp.rotation;
   var sc=os["sourcil_"+c]; sc.position+=(H*(su*.016f-ef*.009f+so*.003f)+D*s*(ef*-.004f+su*.002f))*e; sc.rotation=Quaternion.AngleAxis(s*(ef*-20+su*9-fa*10+so*4),A)*sc.rotation;
   var co=os["coin_"+c]; co.position+=H*(so*.015f-ef*.005f-fa*.008f+su*-.004f)+D*s*(so*.010f+ef*.008f-su*.008f)+A*(so*-.004f); co.rotation=Quaternion.AngleAxis(s*(so*16-fa*8+ef*-6),A)*co.rotation;
   var jo=os["joue_"+c]; jo.position+=H*(so*.011f+ef*.008f-su*.004f)+A*(so*.005f+ef*.004f); }
  var ma=os["machoire"]; ma.rotation=Quaternion.AngleAxis(su*20+so*5-ef*1.5f+fa*8,D)*ma.rotation; }
 void LateUpdate(){ if(!perso||!m)return; float dt=Time.deltaTime; string n=perso.Anim; float bs=0,be=0,bu=0,bf=0; if(n=="salut")bs=1; else if(n=="repos_horizon")be=.5f; else if(n=="repos_barbe")bs=.35f; else if(n=="arret")bu=.35f; else if(n=="repos")bs=.18f+.18f*Mathf.Sin(Time.time*.31f); else if(n=="cordes"||n=="cabestan"){be=nav&&(nav.Tire||nav.Leve)?1:.25f;} else if(n=="course"){be=.35f;bf=.25f;} else if(n=="feu")bu=1; else if(n=="saut")bu=.55f; else if(n=="reception")be=.8f; else if(n=="grimper")be=.6f; else if(n.StartsWith("barre"))be=.15f; else if(n=="nage")be=.4f; if(nav&&nav.vitesse>8&&n.StartsWith("barre"))bs=.6f;
  float k=1-Mathf.Exp(-dt*7); sourire=Mathf.Lerp(sourire,bs,k); effort=Mathf.Lerp(effort,be,k); surprise=Mathf.Lerp(surprise,bu,1-Mathf.Exp(-dt*14)); fatigue=Mathf.Lerp(fatigue,bf,k);
  cli-=dt; if(cli<0){ cli=Random.Range(1.6f,4.8f); ferme=1; } ferme=Mathf.MoveTowards(ferme,0,dt*7); float pa=ferme>.5f?(1-ferme)*2:ferme*2; prochain-=dt; if(prochain<0){ prochain=Random.Range(.5f,2.2f); butReg=new Vector2(Random.Range(-16f,16f),Random.Range(-6f,7f)); if(Random.value<.45f)butReg=Vector2.zero; }
  // en troisieme personne, il regarde la camera si elle est devant lui
  if(perso.trois&&n!="cordes"){ var v=m.cam.transform.position-tete.position; var A=tete.TransformDirection(av); var D=tete.TransformDirection(dr); var H=tete.TransformDirection(hd); float a=Vector3.Dot(v.normalized,A); if(a>.55f)butReg=new Vector2(Mathf.Clamp(Mathf.Asin(Vector3.Dot(v.normalized,D))*Mathf.Rad2Deg,-26,26),Mathf.Clamp(Mathf.Asin(Vector3.Dot(v.normalized,H))*Mathf.Rad2Deg,-14,14)); }
  reg=Vector2.Lerp(reg,butReg,1-Mathf.Exp(-dt*22)); Avant(); Appliquer(sourire,effort,surprise,fatigue,reg,pa); Apres(); }
}
