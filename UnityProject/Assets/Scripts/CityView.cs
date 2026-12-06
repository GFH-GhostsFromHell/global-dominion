using UnityEngine;
namespace GlobalDominion {
public class CityView {
 public GameObject Root; public CityView(Campaign game,int sector,int selected){Root=new GameObject("Local city");var r=game.S.regions[sector];for(int i=0;i<100;i++){var pos=new Vector3(i%10*4,0,i/10*4);var tile=Box("Plot "+i,pos,new Vector3(3.8f,.18f,3.8f),i==selected?new Color(.8f,.65f,.3f):new Color(.24f,.35f,.25f));tile.AddComponent<PlotHit>().Id=i;var p=r.plots.Find(x=>x.index==i);if(p==null)continue;var group=new GameObject(p.kind.ToString());group.transform.SetParent(Root.transform);group.transform.position=pos;var color=p.condition<100?new Color(.45f,.32f,.25f):new Color(.63f,.66f,.64f);float level=p.level;
 if(p.remaining>0){Part(group,"Foundation",new Vector3(0,.25f,0),new Vector3(3,.3f,3),new Color(.7f,.56f,.3f));continue;}
 switch(p.kind){
 case Facility.Road:Part(group,"Asphalt",new Vector3(0,.15f,0),new Vector3(3.8f,.1f,3.8f),new Color(.19f,.21f,.23f));Part(group,"Lane marking",new Vector3(0,.22f,0),new Vector3(.12f,.03f,3.4f),Color.white);break;
 case Facility.Farm:for(int row=0;row<5;row++)Part(group,"Crops",new Vector3(-1.4f+row*.7f,.3f,0),new Vector3(.45f,.3f,3),new Color(.58f,.66f,.24f));break;
 case Facility.Mine:Part(group,"Shaft",new Vector3(0,.5f,0),new Vector3(2.6f,.8f,2.6f),new Color(.17f,.16f,.14f));for(int j=0;j<4;j++)Part(group,"Headframe",new Vector3(j%2*1.4f-.7f,1.8f,j/2*1.4f-.7f),new Vector3(.2f,3.6f,.2f),color);Part(group,"Hoist",new Vector3(0,3.7f,0),new Vector3(2,.4f,2),color);break;
 case Facility.Refinery:for(int j=0;j<3;j++){var tank=GameObject.CreatePrimitive(PrimitiveType.Cylinder);tank.transform.SetParent(group.transform);tank.transform.localPosition=new Vector3(j-1,1.1f,0);tank.transform.localScale=new Vector3(.9f,1,.9f);tank.GetComponent<Renderer>().material.color=color;Object.Destroy(tank.GetComponent<Collider>());}break;
 case Facility.Power:case Facility.Factory:Part(group,"Industrial hall",new Vector3(0,.8f,0),new Vector3(3,1.5f,2.6f),color);for(int j=0;j<2;j++)Part(group,"Stack",new Vector3(j*1.3f-.65f,2.1f,-.9f),new Vector3(.45f,3.8f,.45f),new Color(.5f,.32f,.23f));break;
 case Facility.Barracks:for(int j=0;j<2;j++)Part(group,"Barracks",new Vector3(j*1.6f-.8f,.65f,0),new Vector3(1.3f,1.2f,2.8f),new Color(.32f,.39f,.27f));break;
 default:for(int j=0;j<2;j++){Part(group,"Residential block",new Vector3(j*1.6f-.8f,level*.75f,0),new Vector3(1.3f,level*1.5f,2.5f),color);for(int f=0;f<p.level;f++)Part(group,"Window band",new Vector3(j*1.6f-.8f,.6f+f*1.1f,1.27f),new Vector3(1,.3f,.03f),new Color(.12f,.24f,.33f));}break;
 }
 }}
 GameObject Box(string name,Vector3 position,Vector3 scale,Color color){var go=GameObject.CreatePrimitive(PrimitiveType.Cube);go.name=name;go.transform.SetParent(Root.transform);go.transform.position=position;go.transform.localScale=scale;go.GetComponent<Renderer>().material.color=color;return go;}
 void Part(GameObject parent,string name,Vector3 position,Vector3 scale,Color color){var go=GameObject.CreatePrimitive(PrimitiveType.Cube);go.name=name;go.transform.SetParent(parent.transform);go.transform.localPosition=position;go.transform.localScale=scale;go.GetComponent<Renderer>().material.color=color;Object.Destroy(go.GetComponent<Collider>());}
}
public class PlotHit:MonoBehaviour{public int Id;}
}