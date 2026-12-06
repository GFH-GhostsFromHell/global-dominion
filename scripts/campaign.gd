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
const DAY_SECONDS = 86400
const MAX_OFFLINE_DAYS = 30
const RESOURCES = ["Food", "Fuel", "Materials"]
const MARKET_PRICE = {"Food": 2, "Fuel": 4, "Materials": 5}
const RESEARCH = {
	"Industry": ["Industrial planning", "Automated production", "Advanced manufacturing"],
	"Infrastructure": ["Regional development", "Integrated logistics", "National infrastructure"],
	"Economy": ["Economic planning", "Resource efficiency", "Advanced industry policy"],
}
const SAVED_CAMPAIGN_FIELDS = {
	"next_turn_at": TYPE_FLOAT, "stockpiles": TYPE_DICTIONARY, "market_stock": TYPE_DICTIONARY,
	"research": TYPE_DICTIONARY, "chronicle": TYPE_ARRAY,
	"partners": TYPE_DICTIONARY,
}
var next_turn_at: float = 0
var stockpiles: Dictionary = {"Food": 18, "Fuel": 10, "Materials": 12}
var market_stock: Dictionary = {"Food": 60, "Fuel": 40, "Materials": 40}
var research: Dictionary = {"Industry": 0, "Infrastructure": 0, "Economy": 0}
var chronicle: Array = []
var partners: Dictionary = {}
var damage: Dictionary = {}
var events: Array = []
var units: Dictionary = {}
var orders: Dictionary = {}
var next_unit: int = 1
var projects: Array = []
var home: int = -1
func _init(data: Dictionary, player: int = -1):
	world = data
	next_turn_at = Time.get_unix_time_from_system() + DAY_SECONDS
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
	if domestic_route(source, target).is_empty():
		return false
	orders[unit] = target
	return true
func domestic_route(source: int, target: int) -> Array[int]:
	if not owns(source) or not owns(target):
		return []
	var frontier: Array[int] = [source]
	var parents = {source: -1}
	var cursor = 0
	while cursor < frontier.size():
		var current = frontier[cursor]
		cursor += 1
		if current == target:
			var route: Array[int] = [target]
			while route[0] != source:
				route.push_front(int(parents[route[0]]))
			return route
		for candidate in world.sectors[current].adj:
			var neighbor = int(candidate)
			if owns(neighbor) and not parents.has(neighbor):
				parents[neighbor] = current
				frontier.append(neighbor)
	return []
func resolve_transfers():
	for unit in orders.keys():
		if not units.has(unit):
			orders.erase(unit)
			continue
		var target = int(orders[unit])
		var route = domestic_route(int(units[unit].sector), target)
		if route.size() < 2:
			orders.erase(unit)
			if route.is_empty():
				record_event(-1, "%s transfer cancelled: no domestic route" % units[unit].name)
			continue
		units[unit].sector = route[1]
		if route[1] == target:
			orders.erase(unit)
			record_event(target, "%s arrived in %s" % [units[unit].name, world.sectors[target].n])
func build(sector: int, kind: String) -> bool:
	if not owns(sector) or credits < 15 or int(stockpiles.Materials) < 2 or kind not in FACILITIES:
		return false
	var pending = 0
	for project in projects:
		if int(project.get("sector", -1)) == sector and project.kind == kind and not project.get("repair",false):
			pending += 1
	if int(buildings.get(str(sector),{}).get(kind,0)) + pending >= MAX_LEVEL:
		return false
	credits -= 15
	stockpiles.Materials -= 2
	projects.append({"sector":sector,"kind":kind,"due":Time.get_unix_time_from_system() + 60.0 / (1.0 + int(research.Infrastructure) * 0.15)})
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
		if int(project.get("sector", -1)) == sector and project.kind == kind and project.get("repair",false):
			return false
	credits -= 8
	projects.append({"sector":sector,"kind":kind,"repair":true,"due":Time.get_unix_time_from_system()+30})
	return true
func finish_projects(now: float):
	for i in range(projects.size()-1,-1,-1):
		var p = projects[i]
		if now >= p.due:
			if p.has("branch"):
				var branch = str(p.branch)
				if RESEARCH.has(branch) and int(research[branch]) < RESEARCH[branch].size():
					var level = int(research[branch])
					research[branch] = level + 1
					record_event(-1, "%s researched" % RESEARCH[branch][level])
				projects.remove_at(i)
				continue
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
func market_price(resource: String, buying: bool, partner: int = -1) -> int:
	var base = int(MARKET_PRICE.get(resource, 0))
	if base == 0:
		return 0
	if partners.get(partner, {}).get("agreement", false):
		return base
	return base + 1 if buying else maxi(1, base - 1)
func trade(resource: String, amount: int, buying: bool, partner: int = -1) -> bool:
	if resource not in RESOURCES or amount < 1 or amount > 50:
		return false
	if partner != -1 and not valid_partner(partner):
		return false
	var value = market_price(resource, buying, partner) * amount
	if buying and (credits < value or int(market_stock[resource]) < amount):
		return false
	if not buying and (int(stockpiles[resource]) < amount or int(market_stock[resource]) + amount > 100):
		return false
	var change = amount if buying else -amount
	stockpiles[resource] += change
	market_stock[resource] -= change
	credits += -value if buying else value
	var counterpart = ""
	if valid_partner(partner):
		var relationship = partners.get(partner, {"volume": 0, "pending": false, "agreement": false})
		relationship.volume = mini(100, int(relationship.volume) + amount)
		partners[partner] = relationship
		counterpart = " · " + str(world.nations[partner].n)
	record_event(-1, "%s %d %s for %d credits%s" % ["Bought" if buying else "Sold", amount, resource.to_lower(), value, counterpart])
	return true
func valid_partner(partner: int) -> bool:
	return partner >= 0 and partner < world.nations.size() and partner != nation and owner.has(partner)
func offer_trade_agreement(partner: int) -> bool:
	if not valid_partner(partner) or not partners.has(partner):
		return false
	var relationship = partners[partner]
	if int(relationship.volume) < 10 or relationship.pending or relationship.agreement:
		return false
	relationship.pending = true
	record_event(-1, "Trade agreement offered to %s" % world.nations[partner].n)
	return true
func resolve_diplomacy():
	for partner in partners:
		var relationship = partners[partner]
		if relationship.pending and valid_partner(partner):
			relationship.pending = false
			relationship.agreement = true
			record_event(-1, "%s accepted the trade agreement" % world.nations[partner].n)
func research_cost(branch: String) -> int:
	return 30 + int(research.get(branch, 0)) * 20
func active_research() -> Dictionary:
	for project in projects:
		if project.has("branch"):
			return project
	return {}
func start_research(branch: String, now: float) -> bool:
	if not RESEARCH.has(branch) or int(research[branch]) >= RESEARCH[branch].size():
		return false
	var cost = research_cost(branch)
	if credits < cost or not active_research().is_empty():
		return false
	credits -= cost
	projects.append({"branch": branch, "due": now + 90.0 * (int(research[branch]) + 1)})
	return true
func economy_report() -> Dictionary:
	var farms := 0.0
	var factories := 0.0
	var power := 0.0
	var mines := 0.0
	var refineries := 0.0
	var settlements := 0.0
	for sid in buildings:
		var sector = int(sid)
		if not owns(sector):
			continue
		farms += output_level(sector,"Farm")
		factories += output_level(sector,"Factory")
		power += output_level(sector,"Power station")
		mines += output_level(sector,"Gold mine")
		refineries += output_level(sector,"Oil refinery")
		settlements += output_level(sector,"Settlement")
	var capacity = 2 + int(power * 5) + int(research.Infrastructure) * 2
	var demand = int(ceil(factories * 2 + refineries + settlements))
	var efficiency = minf(1.0, float(capacity) / maxi(1, demand))
	var output = {
		"Food": int(farms * 4 * efficiency),
		"Fuel": int(refineries * 4 * efficiency),
		"Materials": int(factories * (3 + int(research.Industry)) * efficiency),
	}
	var use = {"Food": int(ceil(settlements)) + units.size(), "Fuel": int(ceil(factories)), "Materials": 0}
	return {
		"power": capacity, "demand": demand, "output": output, "use": use,
		"income": 12 + int((factories * 2 + mines * 3 + refineries * 2) * efficiency + settlements) + int(research.Economy) * 3,
	}
func resolve(at: float = Time.get_unix_time_from_system()):
	finish_projects(at)
	resolve_transfers()
	day += 1
	resolve_diplomacy()
	next_turn_at = at + DAY_SECONDS
	var report = economy_report()
	var unmet = {}
	for resource in RESOURCES:
		var balance = int(stockpiles[resource]) + int(report.output[resource]) - int(report.use[resource])
		unmet[resource] = maxi(0, -balance)
		stockpiles[resource] = maxi(0, balance)
		market_stock[resource] = mini(100, int(market_stock[resource]) + 8)
	var income = maxi(0, int(report.income) - int(unmet.Food) - int(unmet.Fuel) * 2)
	credits += income
	chronicle.push_front({
		"day": day, "credits": credits, "income": income, "stockpiles": stockpiles.duplicate(),
		"shortages": unmet, "territories": owner.count(nation), "formations": units.size(),
	})
	if chronicle.size() > 60:
		chronicle.pop_back()
	record_event(-1, "Daily report: +%d credits, %d food and %d fuel unmet" % [income, unmet.Food, unmet.Fuel])
func advance_to(now: float) -> bool:
	var resolved = false
	for _turn in range(MAX_OFFLINE_DAYS):
		if now < next_turn_at:
			break
		resolve(next_turn_at)
		resolved = true
	if now >= next_turn_at:
		next_turn_at = now + DAY_SECONDS
		record_event(-1, "Offline simulation paused after 30 daily turns")
	finish_projects(now)
	return resolved
