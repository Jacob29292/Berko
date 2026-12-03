using UnityEngine;
// Reglages du joueur, gardes d'une partie a l'autre.
public static class Reglages {
 static float L(string n,float d)=>PlayerPrefs.GetFloat("r_"+n,d); static void E(string n,float v)=>PlayerPrefs.SetFloat("r_"+n,v);
 public static float Souris{get=>L("souris",1);set=>E("souris",value);} public static float Champ{get=>L("champ",70);set=>E("champ",value);} public static float Stable{get=>L("stable",.5f);set=>E("stable",value);} public static float Volume{get=>L("volume",.8f);set=>E("volume",value);} public static float Balance{get=>L("balance",.6f);set=>E("balance",value);} public static bool Inverse{get=>L("inverse",0)>.5f;set=>E("inverse",value?1:0);}
}
