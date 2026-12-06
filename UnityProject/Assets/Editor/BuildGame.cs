using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEditor.Build.Reporting;
using UnityEngine;
using System.IO;
namespace GlobalDominion.Editor {
 public static class BuildGame {
 [MenuItem("Global Dominion/Create playable scene")] public static void CreateScene(){Directory.CreateDirectory("Assets/Scenes");var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);EditorSceneManager.SaveScene(scene,"Assets/Scenes/Campaign.unity");EditorBuildSettings.scenes=new[]{new EditorBuildSettingsScene("Assets/Scenes/Campaign.unity",true)};}
 [MenuItem("Global Dominion/Build Windows")] public static void Windows(){Build(BuildTarget.StandaloneWindows64,"../dist/Unity/GlobalDominion.exe");}
 [MenuItem("Global Dominion/Build Android (preview)")] public static void Android(){PlayerSettings.Android.useCustomKeystore=false;Build(BuildTarget.Android,"../dist/Unity/GlobalDominion-preview.apk");}
 static void Build(BuildTarget target,string path){CreateScene();PlayerSettings.productName="Global Dominion";PlayerSettings.companyName="Global Dominion";PlayerSettings.SetApplicationIdentifier(UnityEditor.Build.NamedBuildTarget.Android,"com.globaldominion.unitypreview");Directory.CreateDirectory(Path.GetDirectoryName(path));var report=BuildPipeline.BuildPlayer(new[]{"Assets/Scenes/Campaign.unity"},path,target,BuildOptions.None);if(report.summary.result!=BuildResult.Succeeded)throw new System.Exception("Build failed: "+report.summary.result);}
 }
}