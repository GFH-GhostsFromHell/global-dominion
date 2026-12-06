using System;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEngine;
using UnityEngine.Rendering;
namespace GlobalDominion.Editor {
 public static class BuildGame {
 const string ScenePath="Assets/Scenes/Campaign.unity";
 [MenuItem("Global Dominion/Create playable scene")] public static void CreateScene(){
  Directory.CreateDirectory("Assets/Scenes");Directory.CreateDirectory("Assets/Resources");
  // Explicit built-in rendering fallback until the URP asset is validated on both targets.
  GraphicsSettings.defaultRenderPipeline=null;QualitySettings.renderPipeline=null;
  var shader=Shader.Find("Standard");if(shader==null)throw new Exception("Standard shader unavailable");
  var material=AssetDatabase.LoadAssetAtPath<Material>("Assets/Resources/WorldMaterial.mat");
  if(material==null){material=new Material(shader);AssetDatabase.CreateAsset(material,"Assets/Resources/WorldMaterial.mat");}
  var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
  EditorSceneManager.SaveScene(scene,ScenePath);
  EditorBuildSettings.scenes=new[]{new EditorBuildSettingsScene(ScenePath,true)};
  AssetDatabase.SaveAssets();
 }
 [MenuItem("Global Dominion/Build Windows preview")] public static void Windows(){Build(BuildTarget.StandaloneWindows64,"../dist/Unity/GlobalDominion.exe");}
 [MenuItem("Global Dominion/Build Android preview")] public static void Android(){Build(BuildTarget.Android,"../dist/Unity/GlobalDominion-preview.apk");}
 static string Argument(string name){var args=Environment.GetCommandLineArgs();for(int i=0;i+1<args.Length;i++)if(args[i]==name)return args[i+1];throw new Exception("Missing "+name);}
 public static void CI(){var target=(BuildTarget)Enum.Parse(typeof(BuildTarget),Argument("-customBuildTarget"));Build(target,Argument("-customBuildPath"));}
 static void Build(BuildTarget target,string path){
  if(target!=BuildTarget.Android&&target!=BuildTarget.StandaloneWindows64)throw new Exception("Unsupported target");
  CreateScene();PlayerSettings.productName="Global Dominion Unity Preview";PlayerSettings.companyName="Global Dominion";
  PlayerSettings.bundleVersion="0.1.0";PlayerSettings.defaultInterfaceOrientation=UIOrientation.LandscapeLeft;
  PlayerSettings.SetApplicationIdentifier(NamedBuildTarget.Android,"com.globaldominion.unitypreview");
  PlayerSettings.SetApplicationIdentifier(NamedBuildTarget.Standalone,"com.globaldominion.unitypreview");
  if(target==BuildTarget.Android){
   EditorUserBuildSettings.buildAppBundle=false;PlayerSettings.Android.useCustomKeystore=false;
   PlayerSettings.Android.bundleVersionCode=1;PlayerSettings.Android.minSdkVersion=AndroidSdkVersions.AndroidApiLevel26;
   PlayerSettings.SetScriptingBackend(NamedBuildTarget.Android,ScriptingImplementation.IL2CPP);PlayerSettings.Android.targetArchitectures=AndroidArchitecture.ARM64;
  }
  Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(path)));
  var report=BuildPipeline.BuildPlayer(new[]{ScenePath},path,target,BuildOptions.None);
  if(report.summary.result!=BuildResult.Succeeded)throw new Exception("Build failed: "+report.summary.result);
 }
 }
}