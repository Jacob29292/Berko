using UnityEngine; using UnityEditor; using System.IO;
public class Importe : AssetPostprocessor {
 void OnPreprocessTexture(){ if(!assetPath.StartsWith("Assets/Textures"))return; var t=(TextureImporter)assetImporter; string n=Path.GetFileNameWithoutExtension(assetPath);
  if(n.EndsWith("_n")||n.EndsWith("_normal")) t.textureType=TextureImporterType.NormalMap; else if(n.Contains("lumiere")) t.sRGBTexture=false;
  t.isReadable=n.StartsWith("masque"); t.maxTextureSize=4096; t.anisoLevel=8; t.mipmapEnabled=true; t.textureCompression=TextureImporterCompression.CompressedHQ; t.wrapMode=n.Contains("lumiere")&&!n.StartsWith("planches")?TextureWrapMode.Clamp:TextureWrapMode.Repeat; }
 void OnPreprocessModel(){ if(!assetPath.StartsWith("Assets/Modeles"))return; var m=(ModelImporter)assetImporter; m.importNormals=ModelImporterNormals.Import; m.importTangents=ModelImporterTangents.CalculateMikk; m.materialImportMode=ModelImporterMaterialImportMode.ImportStandard; m.importAnimation=false; m.importCameras=false; m.importLights=false; m.isReadable=true; m.generateSecondaryUV=false; }
}
