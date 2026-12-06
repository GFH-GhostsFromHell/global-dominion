using System;
using System.Collections.Generic;
using UnityEngine;
namespace GlobalDominion {
public class StrategyMap {
 public GameObject Root; readonly Campaign game; readonly Dictionary<int,MeshRenderer> regions=new(); readonly List<GameObject> markers=new(); Material baseMaterial;
 public StrategyMap(Campaign campaign) { game=campaign;Root=new GameObject("Strategic world");baseMaterial=new Material(Shader.Find("Universal Render Pipeline/Unlit")??Shader.Find("Unlit/Color"));
  foreach(var s in game.World.sectors){var vertices=new List<Vector3>();var triangles=new List<int>();
   foreach(var polygon in s.polys){var points=new List<Vector2>();foreach(var p in polygon){var v=new Vector2(p[0],-p[1]);if(points.Count==0||Vector2.Distance(points[points.Count-1],v)>0.001f)points.Add(v);}if(points.Count>2&&Vector2.Distance(points[0],points[points.Count-1])<0.001f)points.RemoveAt(points.Count-1);int start=vertices.Count;foreach(var p in points)vertices.Add(new Vector3(p.x,0,p.y));foreach(int k in Triangulate(points))triangles.Add(start+k);}
   if(triangles.Count==0)continue;var go=new GameObject("Sector "+s.id);go.transform.SetParent(Root.transform);var mesh=new Mesh();mesh.SetVertices(vertices);mesh.SetTriangles(triangles,0);mesh.RecalculateNormals();go.AddComponent<MeshFilter>().sharedMesh=mesh;var mr=go.AddComponent<MeshRenderer>();mr.sharedMaterial=baseMaterial;regions[s.id]=mr;var collider=go.AddComponent<MeshCollider>();collider.sharedMesh=mesh;go.AddComponent<SectorHit>().Id=s.id;
  } Refresh(-1);
 }
 public static Vector3 Position(Sector s)=>new Vector3(s.xy[0],0,-s.xy[1]);
 public void Refresh(int selected){foreach(var kv in regions){var b=new MaterialPropertyBlock();int nation=game.S.regions[kv.Key].owner;Color color=Color.HSVToRGB((nation*.6180339f)%1,.35f,.66f);if(nation==game.S.player)color=new Color(.22f,.53f,.38f);if(kv.Key==selected)color=new Color(.89f,.71f,.34f);b.SetColor("_BaseColor",color);b.SetColor("_Color",color);kv.Value.SetPropertyBlock(b);}
  foreach(var m in markers)UnityEngine.Object.Destroy(m);markers.Clear();
  foreach(var a in game.S.armies){var marker=GameObject.CreatePrimitive(PrimitiveType.Cube);marker.name="Formation "+a.id;marker.transform.SetParent(Root.transform);marker.transform.position=Position(game.World.sectors[a.sector])+Vector3.up*1.3f;marker.transform.localScale=new Vector3(2.8f,1.5f,2);marker.GetComponent<Renderer>().material.color=new Color(.12f,.34f,.22f);marker.AddComponent<ArmyHit>().Id=a.id;markers.Add(marker);}
  for(int i=0;i<game.S.regions.Count;i++){var r=game.S.regions[i];if(r.plots.Count==0)continue;var m=GameObject.CreatePrimitive(PrimitiveType.Cylinder);m.transform.SetParent(Root.transform);m.transform.position=Position(game.World.sectors[i])+new Vector3(2,0.4f,1);m.transform.localScale=new Vector3(1.2f+Mathf.Min(3,r.plots.Count)*.3f,.4f,1.2f);m.GetComponent<Renderer>().material.color=new Color(.78f,.65f,.43f);UnityEngine.Object.Destroy(m.GetComponent<Collider>());markers.Add(m);}
 }
 static float Cross(Vector2 a,Vector2 b,Vector2 c)=>(b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x);
 static bool Inside(Vector2 p,Vector2 a,Vector2 b,Vector2 c)=>Cross(a,b,p)>=-1e-5f&&Cross(b,c,p)>=-1e-5f&&Cross(c,a,p)>=-1e-5f;
 public static List<int> Triangulate(List<Vector2> p){var result=new List<int>();if(p.Count<3)return result;var v=new List<int>();float area=0;for(int i=0;i<p.Count;i++){v.Add(i);var a=p[i];var b=p[(i+1)%p.Count];area+=a.x*b.y-b.x*a.y;}if(area<0)v.Reverse();int guard=p.Count*p.Count;while(v.Count>2&&guard-->0){bool found=false;for(int i=0;i<v.Count;i++){int a=v[(i+v.Count-1)%v.Count],b=v[i],c=v[(i+1)%v.Count];if(Cross(p[a],p[b],p[c])<=1e-6f)continue;bool blocked=false;foreach(int x in v)if(x!=a&&x!=b&&x!=c&&Inside(p[x],p[a],p[b],p[c])){blocked=true;break;}if(blocked)continue;result.Add(a);result.Add(c);result.Add(b);v.RemoveAt(i);found=true;break;}if(!found)break;}return result;}
}
public class SectorHit:MonoBehaviour{public int Id;}
public class ArmyHit:MonoBehaviour{public int Id;}
}