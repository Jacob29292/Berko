using UnityEngine; using UnityEditor; using UnityEditor.SceneManagement; using UnityEngine.Rendering; using UnityEngine.Rendering.Universal; using System.IO; using System.Linq;
public static class Batir {
 static Material Matiere(string brut){ string nom=brut.Replace("peint_tuile_","").Split('.')[0]; var mo=nom.Split(new[]{"__"},System.StringSplitOptions.None); string tu=mo[0], pi=mo.Length>1?mo[1]:"";
  string f="Assets/Materiaux/"+nom+".mat"; var m=AssetDatabase.LoadAssetAtPath<Material>(f); if(m==null){m=new Material(Shader.Find("Carte/Peint"));AssetDatabase.CreateAsset(m,f);}
  var t=AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Textures/tuile_"+tu+".png"); if(!t) t=AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Textures/Navire/tuile_"+tu+".png"); if(!t) Debug.LogWarning("MANQUE tuile "+tu); m.SetTexture("_Tuile",t);
  var n=AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Textures/tuile_"+tu+"_n.png"); m.SetTexture("_Relief",n); m.SetFloat("_AvecRelief",n?1:0);
  var l=AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Textures/kit_"+pi+"_lumiere.png"); m.SetTexture("_Lumiere",l); m.SetFloat("_AvecLumiere",l?1:0);
  m.SetFloat("_Vitre",tu=="style_vitre"?1:0); m.SetFloat("_Coupe",tu.StartsWith("filet")?1:0); EditorUtility.SetDirty(m); return m; }
 public static GameObject Poser(string nom, Vector3 p, float ry){ var a=AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Modeles/"+nom+".fbx"); var g=(GameObject)PrefabUtility.InstantiatePrefab(a); g.transform.position=p; g.transform.rotation=Quaternion.Euler(0,ry,0)*g.transform.rotation;
  int tri=0; foreach(var r in g.GetComponentsInChildren<MeshRenderer>()){ string s=r.name; if(s.EndsWith("_collision")||s.Contains("_col")||s.EndsWith("_lod1")){r.enabled=false;continue;} r.sharedMaterials=r.sharedMaterials.Select(x=>x?Matiere(x.name):null).ToArray(); var mf=r.GetComponent<MeshFilter>().sharedMesh; tri+=mf.triangles.Length/3; Debug.Log("MESH "+s+" sommets "+mf.vertexCount+" uv1 "+mf.uv2.Length+" couleurs "+mf.colors.Length+" boite "+r.bounds); }
  Debug.Log("POSE "+nom+" triangles "+tri); return g; }
 public static void Pipeline(){ Directory.CreateDirectory("Assets/Reglages"); var f="Assets/Reglages/urp.asset"; var u=AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(f);
  if(u==null){ var rd=ScriptableObject.CreateInstance<UniversalRendererData>(); AssetDatabase.CreateAsset(rd,"Assets/Reglages/rendu.asset"); ResourceReloader.ReloadAllNullIn(rd,"Packages/com.unity.render-pipelines.universal"); u=UniversalRenderPipelineAsset.Create(rd); AssetDatabase.CreateAsset(u,f);}
  u.msaaSampleCount=4; u.shadowDistance=160; u.shadowCascadeCount=4; u.supportsHDR=true; EditorUtility.SetDirty(u);
  GraphicsSettings.defaultRenderPipeline=u; QualitySettings.renderPipeline=u; PlayerSettings.colorSpace=ColorSpace.Linear; AssetDatabase.SaveAssets(); }
 public static void Essai(){ Pipeline(); var sc=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene);
  var s=new GameObject("Soleil").AddComponent<Light>(); s.type=LightType.Directional; s.color=new Color(1,.93f,.78f); s.intensity=1.5f; s.shadows=LightShadows.Soft; s.shadowStrength=1; s.transform.rotation=Quaternion.Euler(40,200,0); RenderSettings.sun=s;
  var ciel=new Material(Shader.Find("Carte/CielJour")); AssetDatabase.CreateAsset(ciel,"Assets/Materiaux/ciel.mat"); RenderSettings.skybox=ciel; RenderSettings.ambientMode=AmbientMode.Trilight; RenderSettings.ambientSkyColor=new Color(.36f,.47f,.66f); RenderSettings.ambientEquatorColor=new Color(.36f,.42f,.46f); RenderSettings.ambientGroundColor=new Color(.18f,.2f,.14f);
  var sol=GameObject.CreatePrimitive(PrimitiveType.Plane); sol.name="Sol"; sol.transform.localScale=Vector3.one*60; var ms=new Material(Shader.Find("Carte/SolEssai")); AssetDatabase.CreateAsset(ms,"Assets/Materiaux/sol_essai.mat"); sol.GetComponent<MeshRenderer>().sharedMaterial=ms;
  var g=Poser("maison_longue",Vector3.zero,0);
  var b=new Bounds(); bool d=false; foreach(var r in g.GetComponentsInChildren<MeshRenderer>()) if(r.enabled){ if(!d){b=r.bounds;d=true;} else b.Encapsulate(r.bounds);} Debug.Log("BOITE "+b);
  EditorSceneManager.SaveScene(sc,"Assets/Scenes/Essai.unity");
  Vector3 c=b.center; string D="C:/Users/berge/navigx-atelier/polissage/unity/"; Directory.CreateDirectory(D);
  Image(D+"a.png",c+new Vector3(-14,1,-17),c); Image(D+"b.png",c+new Vector3(14,1,-17),c); Image(D+"c.png",c+new Vector3(14,1,17),c); Image(D+"d.png",c+new Vector3(-14,1,17),c); Image(D+"e.png",c+new Vector3(0,-3,-9),c+new Vector3(0,-2,0)); Image(D+"f.png",c+new Vector3(0,-3,9),c+new Vector3(0,-2,0)); }
 public static void Image(string f, Vector3 p, Vector3 vers){ var go=new GameObject("cam"); var cam=go.AddComponent<Camera>(); cam.fieldOfView=62; cam.farClipPlane=4000; cam.allowHDR=true; go.AddComponent<UniversalAdditionalCameraData>(); go.transform.position=p; go.transform.LookAt(vers);
  var rt=new RenderTexture(1280,720,24,RenderTextureFormat.ARGB32,RenderTextureReadWrite.sRGB); rt.antiAliasing=4; cam.targetTexture=rt; cam.Render(); cam.Render(); RenderTexture.active=rt; var t=new Texture2D(1280,720,TextureFormat.RGB24,false); t.ReadPixels(new Rect(0,0,1280,720),0,0); t.Apply(); File.WriteAllBytes(f,t.EncodeToPNG()); RenderTexture.active=null; Object.DestroyImmediate(go); Debug.Log("IMAGE "+f); }
}
