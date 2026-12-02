using System.Collections.Generic; using UnityEngine; using UnityEngine.Rendering;
// Seme l'herbe sur le sol de l'ile (rayons vers le bas) et la dessine par carres de 24 m. Ecrit pour Unity.
[ExecuteAlways] public class Prairie : MonoBehaviour {
 public Material mat; public Texture2D masque; public MeshCollider sol; public float pas=.62f; public float portee=95f;
 class Carre { public Vector3 c; public List<Matrix4x4[]> t=new List<Matrix4x4[]>(); }
 Dictionary<Vector2Int,Carre> faits=new Dictionary<Vector2Int,Carre>(); Mesh touffe;
 void OnEnable(){ faits.Clear(); RenderPipelineManager.beginCameraRendering+=Dessiner; }
 void OnDisable(){ RenderPipelineManager.beginCameraRendering-=Dessiner; }
 Mesh Touffe(){ var r=new System.Random(5); var v=new List<Vector3>(); var u=new List<Vector2>(); var ix=new List<int>(); float F(float a,float b)=>a+(b-a)*(float)r.NextDouble();
  for(int k=0;k<9;k++){ float a=F(0,6.283f); var d=new Vector3(Mathf.Cos(a),0,Mathf.Sin(a)); var l=new Vector3(-d.z,0,d.x)*F(.025f,.045f); var b=d*F(.02f,.30f); float h=F(.26f,.52f); var m=b+d*.07f+Vector3.up*h*.6f; var s=b+d*F(.12f,.24f)+Vector3.up*h; int i=v.Count;
   v.AddRange(new[]{b-l,b+l,m-l*.75f,m+l*.75f,s}); u.AddRange(new[]{Vector2.zero,Vector2.zero,new Vector2(0,.6f),new Vector2(0,.6f),Vector2.up}); ix.AddRange(new[]{i,i+1,i+2,i+2,i+1,i+3,i+2,i+3,i+4}); }
  var me=new Mesh{name="touffe",hideFlags=HideFlags.DontSave}; me.SetVertices(v);me.SetUVs(0,u);me.SetTriangles(ix,0);me.RecalculateNormals();me.RecalculateBounds();return me; }
 Carre Semer(Vector2Int k){ var c=new Carre{c=new Vector3((k.x+.5f)*24,0,(k.y+.5f)*24)}; var r=new System.Random(k.x*7919+k.y*104729); var l=new List<Matrix4x4>(); int n=Mathf.CeilToInt(24/pas);
  for(int j=0;j<n;j++)for(int i=0;i<n;i++){ float x=k.x*24+(i+(float)r.NextDouble())*pas, z=k.y*24+(j+(float)r.NextDouble())*pas; float al=(float)r.NextDouble(), ro=(float)r.NextDouble()*360, ec=.7f+.65f*(float)r.NextDouble();
   var m=masque.GetPixelBilinear(x/800+.5f,z/800+.5f); float dc=m.r*8, cote=(m.g-.5f)*120; if(cote<5||dc<1.9f)continue; float nap=Mathf.PerlinNoise(x*.045f+50,z*.045f+50); if(nap+al*.5f<.48f)continue;
   if(!Physics.Raycast(new Vector3(x,200,z),Vector3.down,out var h,400))continue; if(h.collider!=sol||h.normal.y<.83f)continue; if(m.b>.3f&&h.point.y<4.2f)continue; if(dc<3.5f)ec*=.65f; l.Add(Matrix4x4.TRS(h.point-Vector3.up*.03f,Quaternion.Euler(0,ro,0),new Vector3(ec,ec*(.8f+.4f*al),ec))); }
  for(int q=0;q<l.Count;q+=500)c.t.Add(l.GetRange(q,Mathf.Min(500,l.Count-q)).ToArray()); if(l.Count>0)c.c.y=l[0].m13; return c; }
 readonly Plane[] pl=new Plane[6];
 void Dessiner(ScriptableRenderContext x,Camera cam){ if(!mat||!masque||!sol||cam.cameraType==CameraType.Preview)return; if(!touffe)touffe=Touffe(); GeometryUtility.CalculateFrustumPlanes(cam,pl); var p=cam.transform.position; int R=Mathf.CeilToInt(portee/24); int kx=Mathf.FloorToInt(p.x/24),kz=Mathf.FloorToInt(p.z/24); int neufs=0;
  for(int dz=-R;dz<=R;dz++)for(int dx=-R;dx<=R;dx++){ var k=new Vector2Int(kx+dx,kz+dz); if(!faits.TryGetValue(k,out var c)){ if(Application.isPlaying&&neufs>=2)continue; faits[k]=c=Semer(k); neufs++; } if(c.t.Count==0)continue; var bo=new Bounds(c.c,new Vector3(26,40,26)); if((c.c-p).magnitude>portee+17||!GeometryUtility.TestPlanesAABB(pl,bo))continue;
   foreach(var t in c.t){ var rp=new RenderParams(mat){camera=cam,worldBounds=bo,shadowCastingMode=ShadowCastingMode.Off,receiveShadows=true}; Graphics.RenderMeshInstanced(rp,touffe,0,t); } } }
}
