extends RefCounted
## Local, fictional game rules. Production multiplayer authority belongs on a future server.
var world: Dictionary
var nation: int
var day: int = 1
var credits: int = 120
var owner: Array = []
var buildings: Dictionary = {}
const FACILITIES = ["Farm","Factory","Power station","Gold mine","Oil refinery","Settlement"]
const MAX_LEVEL = 5
var damage: Dictionary = {}
var events: Array = []
var units: Dictionary = {}
var orders: Dictionary = {}
var next_unit: int = 1
var projects: Array = []
var home: int = -1
func _init(data: Dictionary, player: int = -1):
	world = data
	nation = randi_range(0, world.nations.size()-1) if player < 0 else player
	for s in world.sectors:
		owner.append(int(s.nation))
		if s.capital:
			buildings[str(s.id)] = {"Settlement":2}
		if int(s.nation) == nation and (home < 0 or s.capital):
			home = int(s.id)
	if home >= 0:
		recruit(home, true)
func recruit(sector: int, free: bool = false) -> bool:
	if not owns(sector) or (not free and credits < 20):
		return false
	if not free:
		credits -= 20
	units[next_unit] = {"id":next_unit,"sector":sector,"name":"Formation %02d" % next_unit}
	next_unit += 1
	return true
func owns(sector: int) -> bool:
	return sector >= 0 and sector < owner.size() and owner[sector] == nation
func queue_move(unit: int, target: int) -> bool:
	if not units.has(unit) or not owns(target):
		return false
	var source = int(units[unit].sector)
	if source == target:
		orders.erase(unit)
		return true
	# Native preview supports domestic transfers only, no operational combat simulation.
	orders[unit] = target
	return true
func build(sector: int, kind: String) -> bool:
	if not owns(sector) or credits < 15 or kind not in FACILITIES:
		return false
	var pending = 0
	for project in projects:
		if int(project.sector) == sector and project.kind == kind and not project.get("repair",false):
			pending += 1
	if int(buildings.get(str(sector),{}).get(kind,0)) + pending >= MAX_LEVEL:
		return false
	credits -= 15
	projects.append({"sector":sector,"kind":kind,"due":Time.get_unix_time_from_system()+60})
	return true
func condition(sector: int, kind: String) -> int:
	return int(damage.get(str(sector),{}).get(kind,100))
func output_level(sector: int, kind: String) -> float:
	return float(buildings.get(str(sector),{}).get(kind,0))*condition(sector,kind)/100.0
func record_event(sector: int, description: String):
	events.push_front({"day":day,"sector":sector,"text":description})
	if events.size() > 100:
		events.pop_back()
func demo_disruption(sector: int, kind: String) -> bool:
	# Local sandbox test only. No live targets, weapon parameters or combat routing.
	if not owns(sector) or int(buildings.get(str(sector),{}).get(kind,0)) <= 0:
		return false
	var sid = str(sector)
	if not damage.has(sid):
		damage[sid] = {}
	var old = condition(sector,kind)
	if old <= 0:
		return false
	damage[sid][kind] = maxi(0,old-50)
	record_event(sector,"%s: %d%% condition (test event)" % [kind,condition(sector,kind)])
	return true
func repair(sector: int, kind: String) -> bool:
	if not owns(sector) or credits < 8 or condition(sector,kind) >= 100:
		return false
	for project in projects:
		if int(project.sector) == sector and project.kind == kind and project.get("repair",false):
			return false
	credits -= 8
	projects.append({"sector":sector,"kind":kind,"repair":true,"due":Time.get_unix_time_from_system()+30})
	return true
func finish_projects(now: float):
	for i in range(projects.size()-1,-1,-1):
		var p = projects[i]
		if now >= p.due:
			var sid = str(p.sector)
			if not buildings.has(sid):
				buildings[sid] = {}
			if p.get("repair",false):
				if damage.has(sid):
					damage[sid].erase(p.kind)
				record_event(int(p.sector),"%s restored" % p.kind)
			else:
				buildings[sid][p.kind] = mini(MAX_LEVEL,int(buildings[sid].get(p.kind,0))+1)
				record_event(int(p.sector),"%s upgraded to level %d" % [p.kind,buildings[sid][p.kind]])
			projects.remove_at(i)
func resolve():
	for id in orders:
		if units.has(id) and owns(int(orders[id])):
			units[id].sector = int(orders[id])
	orders.clear()
	day += 1
	credits += 12
	for sid in buildings:
		var sector = int(sid)
		if not owns(sector):
			continue
		credits += int(2*output_level(sector,"Factory") + 3*output_level(sector,"Gold mine") + 2*output_level(sector,"Oil refinery") + output_level(sector,"Settlement"))
