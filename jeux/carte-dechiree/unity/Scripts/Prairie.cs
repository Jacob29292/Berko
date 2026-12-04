using System.Collections.Generic; using UnityEngine; using UnityEngine.Rendering;
// Seme l'herbe sur le sol de l'ile (rayons vers le bas) et la dessine par carres de 24 m. Ecrit pour Unity.
[ExecuteAlways] public class Prairie : MonoBehaviour {
 public Material mat; public Texture2D masque; public MeshCollider sol; public float pas=.46f; public float portee=110f; public float pres=34f;
 class Carre { public Vector3 c; public List<Matrix4x4[]> t=new List<Matrix4x4[]>(); }
 Dictionary<Vector2Int,Carre> faits=new Dictionary<Vector2Int,Carre>(); Mesh touffe,loin;
 void OnEnable(){ faits.Clear(); RenderPipelineManager.beginCameraRendering+=Dessiner; }
 void OnDisable(){ RenderPipelineManager.beginCameraRendering-=Dessiner; }
 // brins courbes : dense de pres (trois segments), leger au loin (un pli)
 Mesh Touffe(int nb,bool fine){ var r=new System.Random(5); var v=new List<Vector3>(); var u=new List<Vector2>(); var no=new List<Vector3>(); var ix=new List<int>(); float F(float a,float b)=>a+(b-a)*(float)r.NextDouble();
  for(int k=0;k<nb;k++){ float a=F(0,6.283f); var d=new Vector3(Mathf.Cos(a),0,Mathf.Sin(a)); float la=F(0,6.283f); var l=new Vector3(Mathf.Cos(la),0,Mathf.Sin(la)); float w=fine?F(.011f,.022f):F(.030f,.048f); float ra=Mathf.Sqrt(F(0,1))*.40f; var b=d*ra; float h=F(.20f,.40f)*(F(0,1)<.14f?1.45f:1); float pen=F(.08f,.30f)*(.6f+ra); int S=fine?3:1; int i0=v.Count; float id=F(0,1); var n=(Vector3.up*.75f+d*.7f).normalized;
   for(int q=0;q<=S;q++){ float t=q/(float)(S+1); var c=b+d*pen*t*t+Vector3.up*h*(t-.18f*t*t); float e=w*(1-.55f*t*t); v.Add(c-l*e); v.Add(c+l*e); for(int z=0;z<2;z++){ u.Add(new Vector2(id,t)); no.Add(n); } if(q>0){ int i=i0+(q-1)*2; ix.AddRange(new[]{i,i+1,i+2,i+2,i+1,i+3}); } }
   v.Add(b+d*pen+Vector3.up*h*.82f); u.Add(new Vector2(id,1)); no.Add(n); int f=i0+S*2; ix.AddRange(new[]{f,f+1,f+2}); }
  var me=new Mesh{name="touffe",hideFlags=HideFlags.DontSave}; me.SetVertices(v);me.SetUVs(0,u);me.SetNormals(no);me.SetTriangles(ix,0);me.RecalculateBounds();return me; }
 Carre Semer(Vector2Int k){ var c=new Carre{c=new Vector3((k.x+.5f)*24,0,(k.y+.5f)*24)}; var r=new System.Random(k.x*7919+k.y*104729); var l=new List<Matrix4x4>(); int n=Mathf.CeilToInt(24/pas);
  for(int j=0;j<n;j++)for(int i=0;i<n;i++){ float x=k.x*24+(i+(float)r.NextDouble())*pas, z=k.y*24+(j+(float)r.NextDouble())*pas; float al=(float)r.NextDouble(), ro=(float)r.NextDouble()*360, ec=.7f+.65f*(float)r.NextDouble();
   var m=masque.GetPixelBilinear(x/800+.5f,z/800+.5f); float dc=m.r*8, cote=(m.g-.5f)*120; if(cote<5||dc<1.6f+.35f*(float)al)continue; float nap=Mathf.PerlinNoise(x*.045f+50,z*.045f+50); if(nap+al*.7f<.26f)continue;
   if(!Physics.Raycast(new Vector3(x,200,z),Vector3.down,out var h,400))continue; if(h.collider!=sol||h.normal.y<.83f)continue; if(m.b>.3f&&h.point.y<4.2f)continue; ec*=.72f+.75f*Mathf.PerlinNoise(x*.11f+9,z*.11f+4)+.25f*nap; if(dc<2.6f)ec*=.70f+.30f*Mathf.InverseLerp(1.6f,2.6f,dc); l.Add(Matrix4x4.TRS(h.point-Vector3.up*.03f,Quaternion.FromToRotation(Vector3.up,Vector3.Lerp(Vector3.up,h.normal,.8f))*Quaternion.Euler(0,ro,0),new Vector3(ec,ec*(.8f+.4f*al),ec))); }
  for(int q=0;q<l.Count;q+=500)c.t.Add(l.GetRange(q,Mathf.Min(500,l.Count-q)).ToArray()); if(l.Count>0)c.c.y=l[0].m13; return c; }
 readonly Plane[] pl=new Plane[6];
 void Dessiner(ScriptableRenderContext x,Camera cam){ if(!mat||!masque||!sol||cam.cameraType==CameraType.Preview)return; if(!touffe){ touffe=Touffe(22,true); loin=Touffe(9,false); } Shader.SetGlobalFloat("_Portee",portee); GeometryUtility.CalculateFrustumPlanes(cam,pl); var p=cam.transform.position; int R=Mathf.CeilToInt(portee/24); int kx=Mathf.FloorToInt(p.x/24),kz=Mathf.FloorToInt(p.z/24); int neufs=0;
  for(int dz=-R;dz<=R;dz++)for(int dx=-R;dx<=R;dx++){ var k=new Vector2Int(kx+dx,kz+dz); if(!faits.TryGetValue(k,out var c)){ if(Application.isPlaying&&neufs>=1)continue; faits[k]=c=Semer(k); neufs++; } if(c.t.Count==0)continue; var bo=new Bounds(c.c,new Vector3(26,40,26)); if((c.c-p).magnitude>portee+17||!GeometryUtility.TestPlanesAABB(pl,bo))continue;
   var plat=c.c-p; bool tout=plat.magnitude<pres; foreach(var t in c.t){ var rp=new RenderParams(mat){camera=cam,worldBounds=bo,shadowCastingMode=tout?ShadowCastingMode.On:ShadowCastingMode.Off,receiveShadows=true}; Graphics.RenderMeshInstanced(rp,tout?touffe:loin,0,t); } } }
}
