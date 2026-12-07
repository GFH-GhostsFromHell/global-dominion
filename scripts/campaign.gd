extends RefCounted
const Conflict = preload("res://scripts/territorial_conflict.gd")
const Production = preload("res://scripts/equipment_production.gd")
## Local, fictional game rules. Production multiplayer authority belongs on a future server.
var world: Dictionary
var nation: int
var day: int = 1
var credits: int = 120
var owner: Array = []
var buildings: Dictionary = {}
const FACILITIES = ["Farm","Factory","Power station","Gold mine","Oil refinery","Settlement","Road"]
const MAX_LEVEL = 5
const DAY_SECONDS = 86400 # Legacy API retained for old saves and tests.
const PLAY_DAY_SECONDS = 30.0
const PLAY_SPEEDS = [0, 1, 2, 3, 5]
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
	"partners": TYPE_DICTIONARY, "wars": TYPE_ARRAY, "occupations": TYPE_DICTIONARY, "rival_guard": TYPE_DICTIONARY,
	"equipment": TYPE_DICTIONARY, "templates": TYPE_ARRAY, "replay": TYPE_ARRAY, "scenario": TYPE_DICTIONARY,
	"ended": TYPE_BOOL, "city_plots": TYPE_DICTIONARY,
	"play_speed": TYPE_INT, "play_progress": TYPE_FLOAT, "play_time": TYPE_FLOAT,
	"claimed_objectives": TYPE_ARRAY,
	"rival_economies": TYPE_DICTIONARY,
}
var next_turn_at: float = 0
var play_speed: int = 0
var play_progress: float = 0.0
var play_time: float = 0.0
var claimed_objectives: Array = []
var rival_economies: Dictionary = {}
var stockpiles: Dictionary = {"Food": 18, "Fuel": 10, "Materials": 12}
var market_stock: Dictionary = {"Food": 60, "Fuel": 40, "Materials": 40}
var research: Dictionary = {"Industry": 0, "Infrastructure": 0, "Economy": 0}
var chronicle: Array = []
var partners: Dictionary = {}
var wars: Array = []
var occupations: Dictionary = {}
var rival_guard: Dictionary = {}
var equipment: Dictionary = {"Kits": 10, "Vehicles": 4, "Support gear": 0}
var templates: Array = Production.DEFAULT_TEMPLATES.duplicate(true)
var replay: Array = []
var scenario: Dictionary = {}
var ended = false
var city_plots: Dictionary = {}
const CITY_PLOT_COUNT = 36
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
			buildings[str(int(s.id))] = {"Settlement":2}
		if int(s.nation) == nation and (home < 0 or s.capital):
			home = int(s.id)
	if home >= 0:
		recruit(home, true)
func recruit(sector: int, free: bool = false) -> bool:
	if ended or not owns(sector) or (not free and (credits < 20 or int(equipment.Kits) < 2)):
		return false
	if not free:
		credits -= 20
		equipment.Kits -= 2
	units[next_unit] = {"id":next_unit,"sector":sector,"name":"Formation %02d" % next_unit}
	next_unit += 1
	return true
func owns(sector: int) -> bool:
	return valid_sector(sector) and owner[sector] == nation and not occupations.has(sector)
func valid_sector(sector: int) -> bool:
	return sector >= 0 and sector < owner.size()
func controller(sector: int) -> int:
	return Conflict.controller(self, sector) if valid_sector(sector) else -1
func queue_move(unit: int, target: int) -> bool:
	if ended or not units.has(unit) or not valid_sector(target):
		return false
	var source = int(units[unit].sector)
	if source == target:
		orders.erase(unit)
		return true
	if order_route(unit, target).is_empty():
		return false
	orders[unit] = target
	return true
func domestic_route(source: int, target: int) -> Array[int]:
	return Conflict.route(self, source, target, nation, false)
func order_route(unit: int, target: int) -> Array[int]:
	if not units.has(unit):
		return []
	return Conflict.route(self, int(units[unit].sector), target, nation, true)
func rival_at(sector: int) -> int:
	var faction = controller(sector)
	return faction if faction >= 0 and faction != nation else -1
func declare_conflict(faction: int) -> bool:
	if ended or faction < 0 or faction >= world.nations.size() or faction == nation or wars.has(faction):
		return false
	var neighboring = false
	for sector in range(owner.size()):
		if controller(sector) != nation:
			continue
		for neighbor in world.sectors[sector].adj:
			if controller(int(neighbor)) == faction:
				neighboring = true
				break
		if neighboring:
			break
	if not neighboring:
		return false
	wars.append(faction)
	if partners.has(faction):
		partners[faction].pending = false
		partners[faction].agreement = false
	record_event(-1, "Conflict opened with %s" % world.nations[faction].n)
	return true
func can_offer_peace(faction: int) -> bool:
	if ended or not wars.has(faction):
		return false
	for territory in occupations:
		var occupier = int(occupations[territory].nation)
		var original = int(owner[territory])
		if (occupier == nation and original == faction) or (occupier == faction and original == nation):
			return false
	return true
func offer_peace(faction: int) -> bool:
	if not can_offer_peace(faction):
		return false
	wars.erase(faction)
	record_event(-1, "Ceasefire established with %s" % world.nations[faction].n)
	return true
func standings() -> Array:
	var rows = []
	for faction in range(world.nations.size()):
		rows.append({"nation": faction, "sectors": 0, "development": 0})
	for sector in range(owner.size()):
		var row = rows[controller(sector)]
		row.sectors += 1
		for level in buildings.get(str(sector), {}).values():
			row.development += int(level)
	rows.sort_custom(func(a, b):
		var score_a = int(a.sectors) * 3 + int(a.development)
		var score_b = int(b.sectors) * 3 + int(b.development)
		return score_a > score_b if score_a != score_b else int(a.nation) < int(b.nation))
	return rows
func resolve_transfers():
	Conflict.resolve_orders(self)
func save_template(template: Dictionary) -> bool:
	if ended or not Production.valid_template(template):
		return false
	for i in range(templates.size()):
		if str(templates[i].name).nocasecmp_to(str(template.name)) == 0:
			templates[i] = template.duplicate()
			return true
	if templates.size() >= 12:
		return false
	templates.append(template.duplicate())
	return true
func build(sector: int, kind: String) -> bool:
	if ended or not owns(sector) or credits < 15 or int(stockpiles.Materials) < 2 or kind not in FACILITIES:
		return false
	var pending = 0
	for project in projects:
		if int(project.get("sector", -1)) == sector and project.get("kind", "") == kind and not project.get("repair",false):
			pending += 1
	if int(buildings.get(str(sector),{}).get(kind,0)) + pending >= MAX_LEVEL:
		return false
	credits -= 15
	stockpiles.Materials -= 2
	projects.append({"sector":sector,"kind":kind,"due":project_now() + 60.0 / (1.0 + int(research.Infrastructure) * 0.15)})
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
	if ended or not owns(sector) or credits < 8 or condition(sector,kind) >= 100:
		return false
	for project in projects:
		if int(project.get("sector", -1)) == sector and project.get("kind", "") == kind and project.get("repair",false):
			return false
	credits -= 8
	projects.append({"sector":sector,"kind":kind,"repair":true,"due":project_now()+30})
	return true
func finish_projects(now: float):
	if ended:
		return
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
			var sector = int(p.sector)
			if not owns(sector):
				record_event(sector, "Project lost when control changed in %s" % world.sectors[sector].n)
			elif p.has("equipment"):
				var kind = str(p.equipment)
				if Production.RECIPES.has(kind):
					equipment[kind] += int(Production.RECIPES[kind].batch)
					record_event(sector, "%s production completed" % kind)
			elif p.has("formation"):
				var template = p.formation
				units[next_unit] = {"id": next_unit, "sector": sector, "name": template.name, "groups": template.duplicate()}
				next_unit += 1
				record_event(sector, "%s training completed" % template.name)
			if not owns(sector) or p.has("equipment") or p.has("formation"):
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
	if ended or resource not in RESOURCES or amount < 1 or amount > 50:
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
	return partner >= 0 and partner < world.nations.size() and partner != nation and owner.has(partner) and not wars.has(partner)
func offer_trade_agreement(partner: int) -> bool:
	if ended or not valid_partner(partner) or not partners.has(partner):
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
	if ended or not RESEARCH.has(branch) or int(research[branch]) >= RESEARCH[branch].size():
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
		var access = 1.0 + minf(0.5, output_level(sector,"Road") * 0.1)
		farms += output_level(sector,"Farm") * access
		factories += output_level(sector,"Factory") * access
		power += output_level(sector,"Power station")
		mines += output_level(sector,"Gold mine") * access
		refineries += output_level(sector,"Oil refinery") * access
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
	if ended:
		return
	if scenario.is_empty():
		scenario = {"initial_territories": owner.count(nation), "deadline": day + 30, "result": "", "sandbox": false}
	if replay.is_empty():
		record_map_frame()
	finish_projects(at)
	resolve_transfers()
	day += 1
	Conflict.run_rivals(self)
	Conflict.advance_occupations(self)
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
	record_map_frame()
	check_scenario()
func advance_to(now: float) -> bool:
	var resolved = false
	for _turn in range(MAX_OFFLINE_DAYS):
		if ended or now < next_turn_at:
			break
		resolve(next_turn_at)
		resolved = true
	if not ended and now >= next_turn_at:
		next_turn_at = now + DAY_SECONDS
		record_event(-1, "Offline simulation paused after 30 daily turns")
	finish_projects(now)
	return resolved

func record_map_frame():
	var control: Array = []
	for sector in range(owner.size()):
		control.append(controller(sector))
	replay.append({"day": day, "owners": owner.duplicate(), "control": control})
	if replay.size() > 61:
		replay.pop_front()

func check_scenario():
	if scenario.sandbox:
		return
	var holding = owner.count(nation)
	var control_count = 0
	for sector in range(owner.size()):
		if controller(sector) == nation:
			control_count += 1
	if control_count == 0:
		scenario.result = "Defeat · no sectors remaining under your control"
	elif holding >= int(scenario.initial_territories) + 4 and int(research.Industry) >= 2:
		scenario.result = "Victory · integrated four additional sectors and reached Industry II"
	elif int(research.Industry) >= 2 and int(economy_report().output.Materials) >= 12 and int(stockpiles.Food) >= 20 and int(stockpiles.Fuel) >= 12:
		scenario.result = "Victory · reached Industry II with 12 materials per turn and reserve supplies"
	elif day >= int(scenario.deadline):
		scenario.result = "Campaign complete · %d sectors integrated, %d controlled" % [holding, control_count]
	if not str(scenario.result).is_empty():
		ended = true
		record_event(-1, scenario.result)

func resume_sandbox(now: float):
	if not ended or scenario.is_empty():
		return
	scenario.sandbox = true
	ended = false
	next_turn_at = now + DAY_SECONDS
	record_event(-1, "Continued as an open campaign")

# Plots contain completed facilities and reserved construction sites. Reconcile legacy
# saves and AI development without changing the authoritative facility counts.
func city_layout(sector: int) -> Dictionary:
	if not valid_sector(sector):
		return {}
	var sid = str(sector)
	var wanted: Dictionary = buildings.get(sid, {}).duplicate()
	for project in projects:
		if int(project.get("sector", -1)) == sector and not project.get("repair", false) and project.get("kind", "") in FACILITIES:
			var kind = str(project.kind)
			wanted[kind] = int(wanted.get(kind, 0)) + 1
	var layout: Dictionary = {}
	var used: Dictionary = {}
	var previous = city_plots.get(sid, {})
	if previous is Dictionary:
		for plot in range(CITY_PLOT_COUNT):
			var kind = previous.get(plot, "")
			if kind in FACILITIES and int(used.get(kind, 0)) < int(wanted.get(kind, 0)):
				layout[plot] = kind
				used[kind] = int(used.get(kind, 0)) + 1
	for kind in FACILITIES:
		for _i in range(maxi(0, int(wanted.get(kind, 0)) - int(used.get(kind, 0)))):
			for plot in range(CITY_PLOT_COUNT):
				if not layout.has(plot):
					layout[plot] = kind
					break
	city_plots[sid] = layout
	return layout

func build_on_plot(sector: int, kind: String, plot: int) -> bool:
	if not owns(sector) or plot < 0 or plot >= CITY_PLOT_COUNT:
		return false
	var layout = city_layout(sector)
	if layout.has(plot) or not build(sector, kind):
		return false
	layout[plot] = kind
	city_plots[str(sector)] = layout
	return true

# Interactive clock deliberately never simulates time while the application is closed.
# Legacy wall-clock methods remain available for compatibility with existing saves.
func set_play_speed(speed: int) -> bool:
	if speed not in PLAY_SPEEDS:
		return false
	play_speed = speed
	return true

func advance_play(delta: float, now: float) -> bool:
	if ended or play_speed == 0 or not is_finite(delta) or delta <= 0:
		return false
	var elapsed = minf(delta, 2.0) * play_speed
	if play_time > 0.0:
		play_time += elapsed
		now = play_time
		finish_projects(now)
	play_progress += elapsed
	var resolved = false
	while play_progress >= PLAY_DAY_SECONDS and not ended:
		play_progress -= PLAY_DAY_SECONDS
		resolve(now)
		resolved = true
	if ended:
		play_progress = 0.0
	return resolved

func play_remaining() -> int:
	return ceili((PLAY_DAY_SECONDS - play_progress) / maxi(1, play_speed))

# Store an absolute simulation timestamp so old wall-clock due dates remain readable.
# Once enabled, no project progresses while paused or the game is closed.
func enable_play_clock(now: float):
	if play_time <= 0.0:
		play_time = maxf(1.0, now)
	play_speed = 0

func project_now() -> float:
	return play_time if play_time > 0.0 else Time.get_unix_time_from_system()

func step_play_day():
	if ended:
		return
	if play_time > 0.0:
		play_time += PLAY_DAY_SECONDS - play_progress
	resolve(project_now())
	play_progress = 0.0

# Damage is attached to persistent regional facilities, not to a transient view.
func damage_after_capture(sector: int):
	if not valid_sector(sector):
		return
	var sid = str(sector)
	var site = buildings.get(sid, {})
	if site.is_empty():
		return
	if not damage.has(sid):
		damage[sid] = {}
	for kind in site:
		if int(site[kind]) > 0:
			damage[sid][kind] = maxi(0, condition(sector, kind) - 25)
	record_event(sector, "Infrastructure damaged during transfer of control")

# Optional campaign milestones reward actual completed development, not queued projects.
const OBJECTIVES = [
	{"id":"food","title":"Food security","description":"Produce at least 8 food per day.","target":8,"reward":25},
	{"id":"power","title":"National power grid","description":"Provide 12 power capacity.","target":12,"reward":30},
	{"id":"industry","title":"Industrial expansion","description":"Produce 9 materials per day.","target":9,"reward":40},
	{"id":"roads","title":"Connected regions","description":"Complete 3 operational road levels.","target":3,"reward":30},
	{"id":"army","title":"Standing army","description":"Field 4 military formations.","target":4,"reward":40},
	{"id":"research","title":"Modernization","description":"Complete 4 research levels.","target":4,"reward":50},
	{"id":"trade","title":"Trading nation","description":"Establish 2 trade agreements.","target":2,"reward":35},
	{"id":"development","title":"Growing settlements","description":"Maintain 8 operational settlement levels.","target":8,"reward":40},
]
func objective_progress(id: String) -> int:
	var report = economy_report()
	match id:
		"food": return int(report.output.Food)
		"power": return int(report.power)
		"industry": return int(report.output.Materials)
		"army": return units.size()
		"research": return int(research.Industry) + int(research.Infrastructure) + int(research.Economy)
		"trade":
			var count = 0
			for partner in partners:
				if valid_partner(int(partner)) and partners[partner].agreement:
					count += 1
			return count
		"roads", "development":
			var levels = 0.0
			var kind = "Road" if id == "roads" else "Settlement"
			for sid in buildings:
				if owns(int(sid)):
					levels += output_level(int(sid),kind)
			return floori(levels)
	return 0

func claim_objective(id: String) -> bool:
	if ended or id in claimed_objectives:
		return false
	for objective in OBJECTIVES:
		if objective.id == id and objective_progress(id) >= int(objective.target):
			claimed_objectives.append(id)
			credits += int(objective.reward)
			record_event(-1, "Objective complete: %s (+%d credits)" % [objective.title, objective.reward])
			return true
	return false

func regional_summary(sector: int) -> Dictionary:
	if not valid_sector(sector):
		return {}
	var sites: Dictionary = buildings.get(str(sector),{})
	var result = {"facilities":0,"damaged":0,"queued":0,"roads":output_level(sector,"Road"),"power":output_level(sector,"Power station")*5.0,"formations":0}
	for kind in sites:
		result.facilities += int(sites[kind])
		if condition(sector,kind) < 100:
			result.damaged += 1
	for job in projects:
		if int(job.get("sector",-1)) == sector:
			result.queued += 1
	for formation in units.values():
		if int(formation.sector) == sector:
			result.formations += 1
	return result
