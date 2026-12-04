using UnityEngine;
// Touche T : rendu toon.
public class Toon : MonoBehaviour { public bool actif=false; float dit=-9; void Start(){ Mettre(); } public void Mettre(){ Shader.SetGlobalFloat("_Toon",actif?1:0); }
 void Update(){ if(Input.GetKeyDown(KeyCode.T)){ actif=!actif; dit=Time.time+2.5f; Mettre(); } }
 void OnGUI(){ if(Time.time>dit)return; var s=new GUIStyle(GUI.skin.label){fontSize=24,alignment=TextAnchor.MiddleCenter}; GUI.Label(new Rect(Screen.width/2-200,100,400,40),actif?"Rendu : toon":"Rendu : volume",s); } }
