extends RefCounted
## Abstract board-game rules. Strength and territory are unitless game values.

const OCCUPATION_TURNS = 5

static func controller(game, sector: int) -> int:
	return int(game.occupations.get(sector, {}).get("nation", game.owner[sector]))

static func route(game, source: int, target: int, faction: int, contested: bool) -> Array[int]:
	if source < 0 or target < 0 or source >= game.owner.size() or target >= game.owner.size():
		return []
	if controller(game, source) != faction:
		return []
	var target_faction = controller(game, target)
	if target_faction != faction and (not contested or not game.wars.has(target_faction)):
		return []
	var frontier: Array[int] = [source]
	var parents = {source: -1}
	var cursor = 0
	while cursor < frontier.size():
		var current = frontier[cursor]
		cursor += 1
		if current == target:
			var result: Array[int] = [target]
			while result[0] != source:
				result.push_front(int(parents[result[0]]))
			return result
		for item in game.world.sectors[current].adj:
			var neighbor = int(item)
			if not parents.has(neighbor) and (neighbor == target or controller(game, neighbor) == faction):
				parents[neighbor] = current
				frontier.append(neighbor)
	return []

static func unit_strength(unit: Dictionary) -> int:
	var groups = unit.get("groups", {})
	return 3 if groups.is_empty() else int(groups.get("Line", 0)) * 3 + int(groups.get("Mobile", 0)) * 5 + int(groups.get("Support", 0)) * 4

static func player_strength(game, sector: int) -> int:
	var result = 0
	for unit in game.units.values():
		if int(unit.sector) == sector:
			result += unit_strength(unit)
	return result

static func rival_strength(game, sector: int) -> int:
	return int(game.rival_guard.get(sector, 4 if game.world.sectors[sector].capital else 2))

static func resolve_orders(game):
	var assaults: Dictionary = {}
	for id in game.orders.keys():
		var target = int(game.orders[id])
		if not game.units.has(id):
			game.orders.erase(id)
			continue
		var source = int(game.units[id].sector)
		var path = route(game, source, target, game.nation, true)
		if path.size() < 2:
			game.orders.erase(id)
			if path.is_empty():
				game.record_event(source, "%s order cancelled: destination is unreachable" % game.units[id].name)
			continue
		var step = path[1]
		if controller(game, step) == game.nation:
			game.units[id].sector = step
			if step == target:
				game.orders.erase(id)
				game.record_event(step, "%s arrived in %s" % [game.units[id].name, game.world.sectors[step].n])
		else:
			if not assaults.has(step):
				assaults[step] = []
			assaults[step].append(id)
			game.orders.erase(id)
	for sector in assaults:
		var strength = 0
		for id in assaults[sector]:
			strength += unit_strength(game.units[id])
		if strength > rival_strength(game, sector):
			game.rival_guard.erase(sector)
			set_control(game, sector, game.nation)
			for id in assaults[sector]:
				game.units[id].sector = sector
		else:
			game.record_event(sector, "Contest for %s failed · %d vs %d strength" % [game.world.sectors[sector].n, strength, rival_strength(game, sector)])

static func set_control(game, sector: int, faction: int):
	if controller(game, sector) != faction:
		game.damage_after_capture(sector)
	if int(game.owner[sector]) == faction:
		game.occupations.erase(sector)
		game.record_event(sector, "%s regained control of %s" % [game.world.nations[faction].n, game.world.sectors[sector].n])
	else:
		game.occupations[sector] = {"nation": faction, "turns": 0}
		game.record_event(sector, "%s began occupying %s" % [game.world.nations[faction].n, game.world.sectors[sector].n])

static func run_rivals(game):
	var nations: Dictionary = {}
	for sector in range(game.owner.size()):
		var faction = controller(game, sector)
		if faction == game.nation:
			continue
		if not nations.has(faction):
			nations[faction] = []
		nations[faction].append(sector)
	for faction in nations:
		develop_rival(game,int(faction),nations[faction],game.wars.has(faction))
		if not game.wars.has(faction):
			continue
		var candidates: Array = []
		for sector in nations[faction]:
			for neighbor_id in game.world.sectors[sector].adj:
				var neighbor = int(neighbor_id)
				if controller(game, neighbor) == game.nation:
					candidates.append([sector, neighbor])
		if candidates.is_empty():
			continue
		var pair = choose_frontier(game, candidates, int(faction))
		var source = int(pair[0])
		var target = int(pair[1])
		var guard = reinforce_rival(game, int(faction), source)
		var defense = player_strength(game, target) + (2 if game.world.sectors[target].capital else 0)
		if (game.day + int(faction)) % 3 != 0 or guard < defense + 3:
			continue
		var retreat = -1
		for neighbor_id in game.world.sectors[target].adj:
			var neighbor = int(neighbor_id)
			if controller(game, neighbor) == game.nation:
				retreat = neighbor
				break
		for id in game.units.keys():
			if int(game.units[id].sector) != target:
				continue
			game.orders.erase(id)
			if retreat >= 0:
				game.units[id].sector = retreat
			else:
				game.units.erase(id)
		game.rival_guard[source] = maxi(1, guard - 3)
		game.rival_guard[target] = 3
		set_control(game, target, int(faction))

static func advance_occupations(game):
	for sector in game.occupations.keys():
		var entry = game.occupations[sector]
		if int(entry.nation) == game.nation and player_strength(game, sector) <= 0:
			game.occupations.erase(sector)
			game.record_event(sector, "Occupation ended in %s without a garrison" % game.world.sectors[sector].n)
			continue
		entry.turns = int(entry.turns) + 1
		if int(entry.turns) >= OCCUPATION_TURNS:
			game.owner[sector] = int(entry.nation)
			game.occupations.erase(sector)
			game.record_event(sector, "%s joined %s after %d turns of occupation" % [game.world.sectors[sector].n, game.world.nations[entry.nation].n, OCCUPATION_TURNS])

# Prefer attainable, valuable objectives rather than rotating blindly across the frontier.
static func choose_frontier(game, candidates: Array, faction: int) -> Array:
	var best: Array = candidates[0]
	var best_score = -INF
	for pair in candidates:
		var source = int(pair[0])
		var target = int(pair[1])
		var defense = player_strength(game,target) + (2 if game.world.sectors[target].capital else 0)
		var guard = rival_strength(game,source)
		if can_reinforce(game,faction,source):
			guard += 1
		var value = 0.0
		for kind in game.buildings.get(str(target),{}):
			value += game.output_level(target,kind)
		var score = float(guard-defense)*4.0 + minf(value,8.0)
		if game.world.sectors[target].capital:
			score += 3.0
		if guard < defense+3:
			score -= 20.0
		# Stable tie breaking rotates equally attractive objectives.
		score += float((game.day+source+target+faction)%7)*0.01
		if score > best_score:
			best_score = score
			best = pair
	return best

# Each rival earns and spends its own credits and materials. One regional investment
# per day keeps development bounded even on very large maps.
static func develop_rival(game, faction: int, sectors: Array, wartime: bool = false):
	var budget: Dictionary = game.rival_economies.get(faction, {"credits":40,"materials":8})
	var farms = 0.0
	var factories = 0.0
	var power = 0.0
	var settlements = 0.0
	for sector in sectors:
		farms += game.output_level(int(sector),"Farm")
		factories += game.output_level(int(sector),"Factory")
		power += game.output_level(int(sector),"Power station")
		settlements += game.output_level(int(sector),"Settlement")
	var efficiency = minf(1.0,(2.0+power*5.0)/maxf(1.0,factories*2.0+settlements))
	budget.credits = mini(500,int(budget.credits)+4+mini(20,sectors.size())+int(factories*efficiency))
	budget.materials = mini(100,int(budget.materials)+1+int(factories*efficiency))
	game.rival_economies[faction] = budget
	if budget.credits < (23 if wartime else 15) or budget.materials < (3 if wartime else 2):
		return
	var priority = ["Factory","Farm","Power station","Settlement","Road"]
	if farms*4.0 < settlements+1.0:
		priority = ["Farm","Power station","Factory","Settlement","Road"]
	elif efficiency < 0.8:
		priority = ["Power station","Factory","Farm","Settlement","Road"]
	for kind in priority:
		var chosen = -1
		var lowest = 6
		for sector in sectors:
			var level = int(game.buildings.get(str(sector),{}).get(kind,0))
			if level < lowest and level < game.MAX_LEVEL:
				chosen = int(sector)
				lowest = level
		if chosen < 0:
			continue
		var site: Dictionary = game.buildings.get(str(chosen),{})
		site[kind] = lowest+1
		game.buildings[str(chosen)] = site
		budget.credits -= 15
		budget.materials -= 2
		return

# Reinforcements consume national resources; reserve one purchase before wartime construction.
static func can_reinforce(game, faction: int, sector: int) -> bool:
	var budget: Dictionary = game.rival_economies.get(faction, {})
	return controller(game,sector) == faction and rival_strength(game,sector) < 12 and int(budget.get("credits",0)) >= 8 and int(budget.get("materials",0)) >= 1

static func reinforce_rival(game, faction: int, sector: int) -> int:
	var guard = rival_strength(game,sector)
	if not can_reinforce(game,faction,sector):
		return guard
	var budget: Dictionary = game.rival_economies[faction]
	budget.credits -= 8
	budget.materials -= 1
	game.rival_guard[sector] = guard + 1
	return guard + 1
