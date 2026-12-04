using UnityEngine;
[ExecuteAlways] public class MasqueIle : MonoBehaviour { public Texture2D masque; public void OnEnable(){ if(masque) Shader.SetGlobalTexture("_MasqueIle",masque); } }
