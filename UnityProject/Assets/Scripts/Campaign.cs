using System;
using System.Collections.Generic;
using System.Linq;
using Newtonsoft.Json;
namespace GlobalDominion {
[Serializable] public class Nation { public int id; public string n, iso; public float[] xy; }
[Serializable] public class Sector { public int id,nation; public string n; public bool capital; public float[] xy; public int[] adj; public float[][][] polys; }
[Serializable] public class World { public Nation[] nations; public Sector[] sectors; }
public enum Facility { Housing, Farm, Mine, Refinery, Factory, Power, Road, Barracks }
[Serializable] public class Plot { public int index; public Facility kind; public int level=1, condition=100, remaining; }
[Serializable] public class Region { public int owner, population=100; public List<Plot> plots=new List<Plot>(); }
[Serializable] public class Army { public int id, faction, sector, target=-1, strength=100, supply=100; }
[Serializable] public class State {
 public int schema=1, player, day=1, treasury=200, food=50, ore=25, fuel=30, materials=40, nextArmy=1, research=0;
 public List<int> wars=new List<int>(); public List<Region> regions=new List<Region>(); public List<Army> armies=new List<Army>(); public List<string> journal=new List<string>();
}
public class Campaign {
 public readonly World World; public State S; public const int Grid=10; public const float SecondsPerDay=12;
 public static readonly int[] Costs={15,12,20,25,25,20,5,20};
 public Campaign(World world,int player) { World=world; S=new State{player=player};
  foreach(var sector in world.sectors) { var region=new Region{owner=sector.nation,population=sector.capital?300:100}; if(sector.capital) { region.plots.Add(new Plot{index=44,kind=Facility.Housing}); region.plots.Add(new Plot{index=45,kind=Facility.Road}); region.plots.Add(new Plot{index=46,kind=Facility.Farm}); region.plots.Add(new Plot{index=55,kind=Facility.Power}); region.plots.Add(new Plot{index=56,kind=Facility.Factory}); } S.regions.Add(region); }
  int home=Home; if(home>=0) S.armies.Add(new Army{id=S.nextArmy++,sector=home,faction=player});
 }
 public int Home => Array.FindIndex(World.sectors,x=>x.nation==S.player&&x.capital);
 public bool Owns(int id)=>id>=0&&id<S.regions.Count&&S.regions[id].owner==S.player;
 public bool Build(int sector,int index,Facility kind) {
  if(!Owns(sector)||index<0||index>=Grid*Grid||(int)kind<0||(int)kind>=Costs.Length||S.regions[sector].plots.Any(p=>p.index==index)||S.treasury<Costs[(int)kind]||S.materials<2)return false;
  S.treasury-=Costs[(int)kind]; S.materials-=2; S.regions[sector].plots.Add(new Plot{index=index,kind=kind,remaining=2}); return true;
 }
 public bool Upgrade(int sector,int index) { if(!Owns(sector))return false; var p=S.regions[sector].plots.Find(x=>x.index==index); if(p==null||p.level>=3||p.remaining>0||S.treasury<20||S.materials<4)return false; S.treasury-=20;S.materials-=4;p.level++;p.remaining=2;return true; }
 public bool Repair(int sector,int index) { if(!Owns(sector))return false;var p=S.regions[sector].plots.Find(x=>x.index==index);if(p==null||p.condition==100||S.treasury<10)return false;S.treasury-=10;p.condition=100;return true; }
 public int Output(int sector,Facility kind)=>S.regions[sector].plots.Where(p=>p.kind==kind&&p.remaining==0).Sum(p=>p.level*p.condition/100);
 public bool Recruit(int sector) { if(!Owns(sector)||Output(sector,Facility.Barracks)==0||S.treasury<35||S.materials<8)return false;S.treasury-=35;S.materials-=8;S.armies.Add(new Army{id=S.nextArmy++,faction=S.player,sector=sector});return true; }
 public bool Declare(int faction) { if(faction==S.player||faction<0||faction>=World.nations.Length||S.wars.Contains(faction))return false;S.wars.Add(faction);return true; }
 public bool Trade(string goods,bool buy) { int price=goods=="food"?3:goods=="fuel"?5:goods=="ore"?4:6;int amount=buy?5:-5;int available=goods=="food"?S.food:goods=="fuel"?S.fuel:goods=="ore"?S.ore:S.materials;if(buy&&S.treasury<price*5||!buy&&available<5)return false;S.treasury+=buy?-price*5:price*5;if(goods=="food")S.food+=amount;else if(goods=="fuel")S.fuel+=amount;else if(goods=="ore")S.ore+=amount;else S.materials+=amount;return true; }
 public bool Research(){if(S.research>=5||S.treasury<80)return false;S.treasury-=80;S.research++;return true;}
 public int[] Route(int source,int target,int faction) {
  if(source<0||target<0||source>=S.regions.Count||target>=S.regions.Count)return Array.Empty<int>();
  var parent=new Dictionary<int,int>{{source,-1}};var q=new Queue<int>();q.Enqueue(source);
  while(q.Count>0){int a=q.Dequeue();if(a==target){var path=new List<int>();for(int k=a;k>=0;k=parent[k])path.Add(k);path.Reverse();return path.ToArray();}
   foreach(int b in World.sectors[a].adj){if(b<0||b>=S.regions.Count||parent.ContainsKey(b))continue;int owner=S.regions[b].owner;if(owner!=faction&&!(b==target&&faction==S.player&&S.wars.Contains(owner)))continue;parent[b]=a;q.Enqueue(b);}}
  return Array.Empty<int>();
 }
 public bool Move(int id,int target){var a=S.armies.Find(x=>x.id==id&&x.faction==S.player);if(a==null||Route(a.sector,target,a.faction).Length==0)return false;a.target=target;return true;}
 void Log(string text){S.journal.Insert(0,"Day "+S.day+": "+text);if(S.journal.Count>50)S.journal.RemoveAt(50);}
 public void Tick() {
  S.day++;int food=0,ore=0,fuel=0,materials=0,tax=0,demand=0;
  for(int i=0;i<S.regions.Count;i++){var r=S.regions[i];foreach(var p in r.plots)if(p.remaining>0)p.remaining--;
   if(r.owner!=S.player) { if((S.day+i)%31==0&&r.plots.Count<8){int free=Enumerable.Range(0,100).First(x=>!r.plots.Any(p=>p.index==x));r.plots.Add(new Plot{index=free,kind=(Facility)((S.day+i)%8),remaining=2});} continue; }
   int power=2+Output(i,Facility.Power)*5,industry=Output(i,Facility.Factory),refinery=Output(i,Facility.Refinery),roads=Output(i,Facility.Road);
   int active=Math.Min(industry+refinery,power/2);int refined=Math.Min(refinery,active);int made=Math.Min(industry,active-refined);
   food+=Output(i,Facility.Farm)*6;ore+=Output(i,Facility.Mine)*5;int raw=Math.Min(made*2,S.ore+ore);ore-=raw;materials+=raw*(2+S.research);fuel+=refined*4;demand+=Math.Max(1,r.population/200);
   r.population+=Output(i,Facility.Housing)*2+(roads>0?1:0);tax+=r.population/100;
  }
  S.food=Math.Max(0,S.food+food-demand);S.ore=Math.Max(0,S.ore+ore);S.fuel+=fuel;S.materials+=materials;S.treasury+=tax;
  foreach(var a in S.armies.ToArray()){if(a.faction!=S.player)continue;bool supplied=S.food>0&&S.fuel>0; if(supplied){S.food--;S.fuel--;a.supply=Math.Min(100,a.supply+10);}else a.supply=Math.Max(0,a.supply-15);
   if(a.target<0)continue;var path=Route(a.sector,a.target,a.faction);if(path.Length<2){a.target=-1;continue;}int next=path[1];var region=S.regions[next];if(region.owner!=a.faction){int defense=World.sectors[next].capital?65:30;int attack=a.strength*a.supply/100;if(attack<=defense){a.strength=Math.Max(10,a.strength-12);a.target=-1;Log("Formation repelled at "+World.sectors[next].n);continue;}region.owner=a.faction;a.strength=Math.Max(10,a.strength-8);foreach(var p in region.plots)p.condition=Math.Max(0,p.condition-35);Log("Captured "+World.sectors[next].n);}
   a.sector=next;if(next==a.target)a.target=-1;
  }
 }
 public string Save()=>JsonConvert.SerializeObject(S);
 public bool Restore(string json){try{var candidate=JsonConvert.DeserializeObject<State>(json);if(candidate==null||candidate.schema!=1||candidate.player!=S.player||candidate.regions==null||candidate.regions.Count!=World.sectors.Length||candidate.armies==null||candidate.wars==null||candidate.journal==null||candidate.regions.Any(r=>r==null||r.owner<0||r.owner>=World.nations.Length||r.plots==null||r.plots.Any(p=>p==null||p.index<0||p.index>=100||(int)p.kind<0||(int)p.kind>=Costs.Length)||r.plots.Select(p=>p.index).Distinct().Count()!=r.plots.Count)||candidate.armies.Any(a=>a==null||a.sector<0||a.sector>=candidate.regions.Count))return false;S=candidate;return true;}catch{return false;}}
}
}