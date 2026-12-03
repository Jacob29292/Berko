using UnityEngine;
// Vraie corde en 3D : tube a trois torons torsades, recalcule seulement quand un bout bouge. Repere du navire.
public class Cordage {
 const int N=12; readonly Transform nav; readonly float r,mou; readonly Mesh m; Vector3 a0,b0; int n; Vector3[] v,no; float[] rr; bool pret; readonly Color col=new Color(.40f,.26f,.115f,0);
 public Cordage(Transform nav,Material mat,float rayon,float mou){ this.nav=nav; r=rayon; this.mou=mou; var g=new GameObject("Corde"); g.layer=2; g.transform.SetParent(nav,false); m=new Mesh{indexFormat=UnityEngine.Rendering.IndexFormat.UInt32}; m.MarkDynamic(); g.AddComponent<MeshFilter>().sharedMesh=m; g.AddComponent<MeshRenderer>().sharedMaterial=mat; }
 void Preparer(float lon){ n=Mathf.Clamp(Mathf.CeilToInt(lon/(r*1.0f)),12,420); v=new Vector3[n*N]; no=new Vector3[n*N]; rr=new float[n*N]; var uv=new Vector2[n*N]; var uv2=new Vector2[n*N]; var c=new Color[n*N]; var t=new int[(n-1)*N*6]; float pas=lon/(n-1);
  for(int i=0;i<n;i++)for(int j=0;j<N;j++){ float an=j*Mathf.PI*2/N,l=i*pas; float q=.80f+.26f*Mathf.Pow(Mathf.Abs(Mathf.Cos(1.5f*(an-l/r*.62f))),.8f); int k=i*N+j; rr[k]=r*q; uv[k]=new Vector2(l,j/(float)N); float s=q<.90f?.42f:1; uv2[k]=new Vector2(s<1?.6f:1,.37f); c[k]=new Color(col.r*s,col.g*s,col.b*s,0); }
  int w=0; for(int i=0;i<n-1;i++)for(int j=0;j<N;j++){ int p=i*N+j,q=i*N+(j+1)%N; t[w++]=p; t[w++]=p+N; t[w++]=q; t[w++]=q; t[w++]=p+N; t[w++]=q+N; }
  m.vertices=v; m.normals=no; m.uv=uv; m.uv2=uv2; m.colors=c; m.triangles=t; pret=true; }
 public void Tendre(Vector3 aM,Vector3 bM){ var a=nav.InverseTransformPoint(aM); var b=nav.InverseTransformPoint(bM); if(pret&&(a-a0).sqrMagnitude<9e-6f&&(b-b0).sqrMagnitude<9e-6f)return; a0=a; b0=b; float lon=(b-a).magnitude; if(lon<.02f)return; if(!pret)Preparer(lon);
  var d=b-a; var X=Vector3.Cross(d,Vector3.up); if(X.sqrMagnitude<1e-4f)X=Vector3.right; X.Normalize();
  for(int i=0;i<n;i++){ float f=i/(float)(n-1); var P=a+d*f+Vector3.down*(mou*4*f*(1-f)); var T=(d+Vector3.down*(mou*4*(1-2*f))).normalized; var Y=Vector3.Cross(T,X); for(int j=0;j<N;j++){ float an=j*Mathf.PI*2/N; var e=X*Mathf.Cos(an)+Y*Mathf.Sin(an); int k=i*N+j; no[k]=e; v[k]=P+e*rr[k]; } }
  m.vertices=v; m.normals=no; m.RecalculateBounds(); }
}
