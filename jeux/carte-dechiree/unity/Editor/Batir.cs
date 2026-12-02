using UnityEngine; using UnityEditor; using UnityEditor.SceneManagement; using UnityEngine.Rendering; using UnityEngine.Rendering.Universal; using System.IO; using System.Linq; using System.Reflection;
public static class Batir {
 static Material M(string n,string sh){ Directory.CreateDirectory("Assets/Materiaux"); string f="Assets/Materiaux/"+n+".mat"; var m=AssetDatabase.LoadAssetAtPath<Material>(f); var s=Shader.Find(sh); if(!s)Debug.LogError("SHADER ABSENT "+sh); if(!m){m=new Material(s);AssetDatabase.CreateAsset(m,f);} m.shader=s; return m; }
 static Texture2D T(string n){ var t=AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Textures/"+n+".png"); return t?t:AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Textures/Navire/"+n+".png"); }
 static Material Matiere(string brut){ string nom=brut.Replace("peint_tuile_","").Split('.')[0]; var mo=nom.Split(new[]{"__"},System.StringSplitOptions.None); string tu=mo[0]=="vitre"?"style_vitre":mo[0], pi=mo.Length>1?mo[1]:"";
  var m=M(nom,"Ile/Objet"); var t=T("tuile_"+tu); if(!t)Debug.LogWarning("MANQUE tuile "+tu); m.SetTexture("_Tuile",t);
  var n=T("tuile_"+tu+"_n"); m.SetTexture("_Relief",n); m.SetFloat("_ARelief",n?1:0);
  Texture2D l=null; if(pi!=""){ l=T("kit_"+pi+"_lumiere"); if(!l)l=T("navire_"+pi.Replace("voilier_navire_","")+"_lumiere"); } m.SetTexture("_Cuite",l); m.SetFloat("_ACuite",l?1:0);
  m.SetFloat("_Vitre",tu=="style_vitre"||tu=="ciel"||tu=="verre"?1:0); m.SetFloat("_Coupe",tu.StartsWith("filet")?1:0); EditorUtility.SetDirty(m); return m; }
 static bool Cache(string s)=>s.Contains("_collision")||s.EndsWith("_col")||s.Contains("_col.")||s.EndsWith("_lod1")||s.EndsWith("_repare")||s.EndsWith("_troue")||s.StartsWith("eclats_")||s.EndsWith("_largues")||s.StartsWith("voile_")||s.StartsWith("glene_")||s=="voilier_navire_figure";
 // position Blender (x,y,z) -> Unity (-x, z, -y) ; rz : degres, sens Blender
 public static GameObject Poser(string nom,Vector3 b,float rz){ var a=AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Modeles/"+nom+".fbx"); if(!a){Debug.LogError("MODELE ABSENT "+nom);return null;} var g=(GameObject)PrefabUtility.InstantiatePrefab(a); var q=g.transform.rotation; g.transform.position=new Vector3(-b.x,b.z,-b.y); g.transform.rotation=Quaternion.Euler(0,-rz,0)*q;
  foreach(var r in g.GetComponentsInChildren<MeshRenderer>()){ if(Cache(r.name)){r.enabled=false;continue;} r.sharedMaterials=r.sharedMaterials.Select(x=>x?Matiere(x.name):null).ToArray(); } return g; }
 public static void Pipeline(){ Directory.CreateDirectory("Assets/Reglages"); var f="Assets/Reglages/urp.asset"; var u=AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(f); var rd=AssetDatabase.LoadAssetAtPath<UniversalRendererData>("Assets/Reglages/rendu.asset");
  if(u==null){ rd=ScriptableObject.CreateInstance<UniversalRendererData>(); AssetDatabase.CreateAsset(rd,"Assets/Reglages/rendu.asset"); ResourceReloader.ReloadAllNullIn(rd,"Packages/com.unity.render-pipelines.universal"); u=UniversalRenderPipelineAsset.Create(rd); AssetDatabase.CreateAsset(u,f);}
  u.msaaSampleCount=4; u.shadowDistance=220; u.shadowCascadeCount=4; u.supportsHDR=true; u.supportsCameraDepthTexture=true; u.supportsCameraOpaqueTexture=true;
  var so=new SerializedObject(u); foreach(var (n,v) in new[]{("m_MainLightShadowmapResolution",4096),("m_SoftShadowsSupported",1)}){ var p=so.FindProperty(n); if(p!=null){ if(p.propertyType==SerializedPropertyType.Boolean)p.boolValue=v!=0; else p.intValue=v; } } so.ApplyModifiedProperties(); EditorUtility.SetDirty(u);
  GraphicsSettings.defaultRenderPipeline=u; QualitySettings.renderPipeline=u; PlayerSettings.colorSpace=ColorSpace.Linear; AssetDatabase.SaveAssets(); }
 static Vector3 Haut(float x,float y,float z)=>new Vector3(-x,z,-y);
 public static void Jeu(){ Tout(); PlayerSettings.companyName="Essai"; PlayerSettings.productName="La carte dechiree"; PlayerSettings.runInBackground=true; PlayerSettings.fullScreenMode=FullScreenMode.FullScreenWindow; PlayerSettings.defaultScreenWidth=1920; PlayerSettings.defaultScreenHeight=1080; AssetDatabase.SaveAssets();
  var r=BuildPipeline.BuildPlayer(new[]{"Assets/Scenes/Ile.unity"},"C:/Users/berge/navigx-jeux/Carte-dechiree-Unity-jeu/La carte dechiree.exe",BuildTarget.StandaloneWindows64,BuildOptions.None); Debug.Log("JEU "+r.summary.result+" erreurs "+r.summary.totalErrors+" taille "+r.summary.totalSize/1000000+" Mo"); }
 static float Sol(float bx,float by){ return Physics.Raycast(new Vector3(-bx,200,-by),Vector3.down,out var h,400)?h.point.y:0; }
 public static void Tout(){ Pipeline(); var sc=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene);
  var s=new GameObject("Soleil").AddComponent<Light>(); s.type=LightType.Directional; s.color=new Color(1,.94f,.80f); s.intensity=1.35f; s.shadows=LightShadows.Soft; s.shadowStrength=1; s.shadowBias=.6f; s.transform.rotation=Quaternion.LookRotation(new Vector3(-.50f,-.62f,-.60f)); RenderSettings.sun=s;
  RenderSettings.skybox=M("ciel","Ile/Ciel"); RenderSettings.ambientMode=AmbientMode.Flat; RenderSettings.ambientLight=new Color(.5f,.6f,.75f); RenderSettings.fog=true; RenderSettings.fogMode=FogMode.Linear; RenderSettings.fogColor=new Color(.62f,.83f,.94f); RenderSettings.fogStartDistance=180; RenderSettings.fogEndDistance=2200;
  Directory.CreateDirectory("Assets/Scripts"); var ml=new GameObject("Masque").AddComponent<MasqueIle>(); ml.masque=T("masque_ile_lumiere"); ml.OnEnable();
  var ile=(GameObject)PrefabUtility.InstantiatePrefab(AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Modeles/ile.fbx")); ile.name="Ile"; var mt=M("terrain","Ile/Terrain");
  foreach(var r in ile.GetComponentsInChildren<MeshRenderer>()){ r.sharedMaterial=mt; r.gameObject.AddComponent<MeshCollider>(); Debug.Log("ILE "+r.name+" "+r.bounds+" couleurs "+r.GetComponent<MeshFilter>().sharedMesh.colors.Length); }
  Physics.SyncTransforms();
  var pr=new GameObject("Prairie"); pr.SetActive(false); var pc=pr.AddComponent<Prairie>(); pc.mat=M("herbe","Ile/Herbe"); pc.mat.enableInstancing=true; pc.masque=T("masque_ile_lumiere"); pc.sol=ile.GetComponentsInChildren<MeshCollider>().First(x=>x.name.StartsWith("sol"));
  // plan garde (repere Blender) : coin du plan de chaque maison, deduit du centre et de la rotation
  void Maison(string n,float cx,float cy,float px,float py,float rz){ float a=rz*Mathf.Deg2Rad; float ox=cx-(px*Mathf.Cos(a)-py*Mathf.Sin(a)), oy=cy-(px*Mathf.Sin(a)+py*Mathf.Cos(a)); float z=Sol(cx,cy); Debug.Log("MAISON "+n+" sol "+z); Poser(n,new Vector3(ox,oy,z-.03f),rz); }
  Maison("maison_etage",10,-62,3.5f,3.5f,0); Maison("maison_ell",42,-64,1.7f,4,0); Maison("maison_longue",6,-110,6.5f,3,180); Maison("maison_trapue",46,-104,3.2f,3.2f,180);
  Poser("phare_complet",new Vector3(-270,55,Sol(-270,55)-.03f),0); Poser("chapelle_complete",new Vector3(232.5f,47.75f,Sol(247,52)-.03f),0);
  Poser("port_complet",new Vector3(0,-146,0),0); Poser("navire_complet",new Vector3(0,-152.05f,0),90);
  // mer : grille serree pres de l'ile, large ensuite
  var me=new Mesh{name="mer",indexFormat=IndexFormat.UInt32}; int N=420; var v=new Vector3[(N+1)*(N+1)]; var ix=new int[N*N*6]; float G(int k){ float x=(k/(float)N)*2-1; return Mathf.Sign(x)*(Mathf.Abs(x)*420+Mathf.Pow(Mathf.Abs(x),6)*3600); }
  for(int j=0;j<=N;j++)for(int k=0;k<=N;k++)v[j*(N+1)+k]=new Vector3(G(k),0,G(j)); int q=0; for(int j=0;j<N;j++)for(int k=0;k<N;k++){int a=j*(N+1)+k; ix[q++]=a;ix[q++]=a+N+1;ix[q++]=a+1;ix[q++]=a+1;ix[q++]=a+N+1;ix[q++]=a+N+2;} me.vertices=v;me.triangles=ix;me.RecalculateBounds(); AssetDatabase.CreateAsset(me,"Assets/Modeles/mer.asset");
  var mer=new GameObject("Mer"); mer.AddComponent<MeshFilter>().sharedMesh=me; var mr=mer.AddComponent<MeshRenderer>(); mr.sharedMaterial=M("mer","Ile/Mer"); mr.shadowCastingMode=ShadowCastingMode.Off;
  foreach(var r in Object.FindObjectsByType<MeshRenderer>(FindObjectsSortMode.None)) if(r.enabled&&!r.GetComponent<Collider>()&&r.name!="Mer"&&!r.name.Contains("decor")&&!r.name.Contains("hauban")&&!r.name.Contains("cordage")&&!r.name.Contains("etais")) r.gameObject.AddComponent<MeshCollider>();
  Physics.SyncTransforms(); pr.SetActive(true);
  var jo=new GameObject("Joueur"); var cc=jo.AddComponent<CharacterController>(); cc.height=1.77f; cc.radius=.32f; cc.center=new Vector3(0,.885f,0); cc.stepOffset=.45f; cc.slopeLimit=50; cc.skinWidth=.04f;
  var co=new GameObject("Camera"); co.tag="MainCamera"; co.transform.SetParent(jo.transform); co.transform.localPosition=Vector3.up*1.65f; var ca=co.AddComponent<Camera>(); ca.fieldOfView=68; ca.nearClipPlane=.12f; ca.farClipPlane=6000; co.AddComponent<UniversalAdditionalCameraData>(); co.AddComponent<AudioListener>();
  var ma=jo.AddComponent<Marcheur>(); ma.cam=ca; ma.depart=O(27,-92,.3f); jo.transform.position=ma.depart; jo.transform.rotation=Quaternion.Euler(0,160,0);
  Vector3 Q(float x,float y)=>O(x,y,.2f);
  ma.noms=new[]{"plage_village","village_fourche","fourche_phare_1","vers_phare","fourche_sommet","sommet_flanc","chapelle_chemin","entre_longue","entre_etage","entre_ell","entre_trapue","entre_phare"};
  ma.etapes=new[]{Q(22,-118),Q(26,-100),Q(27,-80),Q(20,-40),Q(-15,-4),Q(-70,-18),Q(-205,22),Q(-262,52),Q(-15,-4),Q(-58,2),Q(-128,62),Q(-116,100),Q(140,14),Q(200,24),
   Haut(6.6f,-101,5.8f),Haut(6.6f,-109,5.8f),Haut(10.8f,-70,5.8f),Haut(10.8f,-61.5f,5.8f),Haut(44,-74,5.8f),Haut(44,-65,5.8f),Haut(46.5f,-96,5.8f),Haut(46.5f,-104,5.8f),Haut(-262,51,27.3f),Haut(-269,54.5f,27.3f)};
  Directory.CreateDirectory("Assets/Scenes"); EditorSceneManager.SaveScene(sc,"Assets/Scenes/Ile.unity"); Vues(); }
 public static void Revoir(){ EditorSceneManager.OpenScene("Assets/Scenes/Ile.unity"); Physics.SyncTransforms(); Vues(); }
 static Vector3 U(float x,float y,float z)=>new Vector3(-x,z,-y);
 static Vector3 O(float x,float y,float h)=>U(x,y,Sol(x,y)+h);
 static void Vues(){ string D="C:/Users/berge/navigx-atelier/polissage/unity/"; Directory.CreateDirectory(D); Image(D+"u_ensemble.png",U(150,-470,150),U(0,-10,10)); Image(D+"u_village.png",O(72,-122,8),U(22,-80,10)); Image(D+"u_falaise.png",U(-400,-60,14),U(-285,40,18)); Image(D+"u_port.png",U(40,-196,9),U(0,-146,4)); Image(D+"u_sentier.png",O(16,-30,2.2f),U(-72,70,50)); Image(D+"u_phare.png",O(-222,36,4),U(-270,55,36)); }
 public static void Image(string f,Vector3 p,Vector3 vers){ var go=new GameObject("cam"); var cam=go.AddComponent<Camera>(); cam.fieldOfView=62; cam.nearClipPlane=.2f; cam.farClipPlane=6000; go.AddComponent<UniversalAdditionalCameraData>(); go.transform.position=p; go.transform.LookAt(vers);
  var rt=new RenderTexture(1280,720,32,RenderTextureFormat.ARGB32,RenderTextureReadWrite.sRGB); rt.antiAliasing=4; cam.targetTexture=rt; cam.Render(); cam.Render(); RenderTexture.active=rt; var t=new Texture2D(1280,720,TextureFormat.RGB24,false); t.ReadPixels(new Rect(0,0,1280,720),0,0); t.Apply(); File.WriteAllBytes(f,t.EncodeToPNG()); RenderTexture.active=null; Object.DestroyImmediate(go); Debug.Log("IMAGE "+f); }
}
