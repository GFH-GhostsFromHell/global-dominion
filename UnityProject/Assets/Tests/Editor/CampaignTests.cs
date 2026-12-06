using NUnit.Framework;
using UnityEngine;
using System.Collections.Generic;
namespace GlobalDominion {
public class CampaignTests {
 Campaign Make()=>new Campaign(new World{nations=new[]{new Nation{id=0,n="A"},new Nation{id=1,n="B"}},sectors=new[]{new Sector{id=0,nation=0,capital=true,adj=new[]{1}},new Sector{id=1,nation=1,capital=true,adj=new[]{0}}}},0);
 [Test] public void ConstructionEconomyAndSave(){var g=Make();Assert.IsTrue(g.Build(0,1,Facility.Mine));Assert.IsFalse(g.Build(0,1,Facility.Farm));g.Tick();Assert.AreEqual(0,g.Output(0,Facility.Mine));g.Tick();Assert.AreEqual(1,g.Output(0,Facility.Mine));var copy=Make();Assert.IsTrue(copy.Restore(g.Save()));Assert.AreEqual(g.S.day,copy.S.day);Assert.AreEqual(1,copy.Output(0,Facility.Mine));}
 [Test] public void WarCaptureAndDamage(){var g=Make();Assert.IsFalse(g.Move(1,1));Assert.IsTrue(g.Declare(1));Assert.IsTrue(g.Move(1,1));g.Tick();Assert.AreEqual(0,g.S.regions[1].owner);Assert.AreEqual(65,g.S.regions[1].plots[0].condition);}
 [Test] public void ConcaveProvince(){var p=new List<Vector2>{new(0,0),new(4,0),new(4,4),new(2,2),new(0,4)};Assert.AreEqual(9,StrategyMap.Triangulate(p).Count);}
}
}