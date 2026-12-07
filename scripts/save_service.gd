extends RefCounted
## Local prototype saves are versioned and stored outside the application directory.
const SAVE_PATH = "user://campaign.save"
const SCHEMA = 1
const PREFERENCES_PATH = "user://campaign-selection.cfg"

static func nation_path(nation: int, tutorial: int) -> String:
	return SAVE_PATH if nation == tutorial else "user://campaign-%d.save" % nation

static func selected_nation(fallback: int) -> int:
	var settings = ConfigFile.new()
	if settings.load(PREFERENCES_PATH) != OK:
		return fallback
	var nation = settings.get_value("campaign", "nation", fallback)
	return nation if nation is int else fallback

static func save_selection(nation: int) -> bool:
	var settings = ConfigFile.new()
	settings.set_value("campaign", "nation", nation)
	return settings.save(PREFERENCES_PATH) == OK
const FIELDS = ["day","credits","owner","buildings","damage","events","units","orders","next_unit","projects","home"]
static func save_campaign(game, path: String = SAVE_PATH) -> bool:
	var state = {"schema":SCHEMA, "nation":game.nation}
	for field in FIELDS:
		state[field] = game.get(field)
	for field in game.SAVED_CAMPAIGN_FIELDS:
		state[field] = game.get(field)
	var file = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(state, false)
	file.flush()
	var error = file.get_error()
	file.close()
	if error != OK:
		return false
	var actual = ProjectSettings.globalize_path(path)
	var temp = actual + ".tmp"
	var backup = actual + ".bak"
	if FileAccess.file_exists(actual):
		if FileAccess.file_exists(backup) and DirAccess.remove_absolute(backup) != OK:
			return false
		if DirAccess.rename_absolute(actual, backup) != OK:
			return false
	if DirAccess.rename_absolute(temp, actual) != OK:
		return false
	return true
static func restore_campaign(game, path: String = SAVE_PATH) -> bool:
	for candidate in [path, path + ".bak"]:
		var file = FileAccess.open(candidate, FileAccess.READ)
		if file == null:
			continue
		if file.get_length() > 16777216:
			file.close()
			continue
		var state = file.get_var(false)
		file.close()
		if not state is Dictionary or state.get("schema") != SCHEMA or state.get("nation") != game.nation:
			continue
		if not state.get("owner") is Array or state.owner.size() != game.world.sectors.size():
			continue
		if not state.get("day") is int or state.day < 1 or not state.get("credits") is int or state.credits < 0:
			continue
		if not state.get("next_unit") is int or not state.get("home") is int:
			continue
		if state.home < 0 or state.home >= state.owner.size():
			continue
		var valid = true
		for field in ["buildings","damage","units","orders"]:
			if not state.get(field) is Dictionary:
				valid = false
		for field in ["projects","events"]:
			if not state.get(field) is Array:
				valid = false
		for item in state.owner:
			if not item is int or item < 0 or item >= game.world.nations.size():
				valid = false
		if not valid:
			continue
		if not valid_campaign_extension(game, state):
			continue
		for field in FIELDS:
			var value = state[field]
			if field == "buildings" or field == "damage":
				value = normalize_sector_keys(game, value)
			game.set(field, value)
		for field in game.SAVED_CAMPAIGN_FIELDS:
			if state.has(field):
				game.set(field, state[field])
		return true
	return false

static func valid_campaign_extension(game, state: Dictionary) -> bool:
	for field in game.SAVED_CAMPAIGN_FIELDS:
		if state.has(field) and typeof(state[field]) != game.SAVED_CAMPAIGN_FIELDS[field]:
			return false
	if state.has("rival_economies"):
		for faction in state.rival_economies:
			var budget = state.rival_economies[faction]
			if not valid_rival(game,faction) or not budget is Dictionary:
				return false
			for key in ["credits","materials"]:
				var value = budget.get(key)
				if not value is int or value < 0 or value > (500 if key == "credits" else 100):
					return false
	if state.has("claimed_objectives"):
		var allowed = []
		for objective in game.OBJECTIVES:
			allowed.append(objective.id)
		var seen = []
		for id in state.claimed_objectives:
			if id not in allowed or id in seen:
				return false
			seen.append(id)
	if state.has("play_time") and (not is_finite(state.play_time) or state.play_time < 0.0):
		return false
	if state.has("play_speed") and state.play_speed not in game.PLAY_SPEEDS:
		return false
	if state.has("play_progress") and (not is_finite(state.play_progress) or state.play_progress < 0 or state.play_progress >= game.PLAY_DAY_SECONDS):
		return false
	if state.has("next_turn_at") and (not is_finite(state.next_turn_at) or state.next_turn_at <= 0):
		return false
	for field in ["stockpiles", "market_stock", "research"]:
		if not state.has(field):
			continue
		for key in game.get(field):
			var value = state[field].get(key)
			if not value is int or value < 0:
				return false
			if field == "market_stock" and value > 100:
				return false
			if field == "research" and value > game.RESEARCH[key].size():
				return false
	if state.has("city_plots"):
		for sid in state.city_plots:
			if not sid is String or not sid.is_valid_int() or not valid_sector(game, int(sid)):
				return false
			var layout = state.city_plots[sid]
			if not layout is Dictionary or layout.size() > game.CITY_PLOT_COUNT:
				return false
			for plot in layout:
				if not plot is int or plot < 0 or plot >= game.CITY_PLOT_COUNT or layout[plot] not in game.FACILITIES:
					return false
	if state.has("wars"):
		for rival in state.wars:
			if not valid_rival(game, rival):
				return false
	if state.has("occupations"):
		for sector in state.occupations:
			var occupation = state.occupations[sector]
			if not valid_sector(game, sector) or not occupation is Dictionary:
				return false
			var faction = occupation.get("nation")
			var turns = occupation.get("turns")
			if not faction is int or faction < 0 or faction >= game.world.nations.size() or faction == state.owner[sector]:
				return false
			if not turns is int or turns < 0 or turns >= game.Conflict.OCCUPATION_TURNS:
				return false
	if state.has("rival_guard"):
		for sector in state.rival_guard:
			var strength = state.rival_guard[sector]
			if not valid_sector(game, sector) or not strength is int or strength < 1 or strength > 12:
				return false
	if state.has("equipment"):
		for kind in game.Production.RECIPES:
			var quantity = state.equipment.get(kind)
			if not quantity is int or quantity < 0:
				return false
	if state.has("templates"):
		if state.templates.is_empty() or state.templates.size() > 12:
			return false
		for template in state.templates:
			if not template is Dictionary or not game.Production.valid_template(template):
				return false
	if state.has("replay"):
		if state.replay.size() > 61:
			return false
		var last_day = 0
		for frame in state.replay:
			if not frame is Dictionary or not frame.get("day") is int or frame.day <= last_day:
				return false
			last_day = frame.day
			for field in ["owners", "control"]:
				if not frame.get(field) is Array or frame[field].size() != game.world.sectors.size():
					return false
				for faction in frame[field]:
					if not faction is int or faction < 0 or faction >= game.world.nations.size():
						return false
	if state.has("scenario") and not state.scenario.is_empty():
		var scenario = state.scenario
		if not scenario.get("initial_territories") is int or not scenario.get("deadline") is int or not scenario.get("result") is String or not scenario.get("sandbox") is bool:
			return false
	if state.get("ended", false) and state.get("scenario", {}).is_empty():
		return false
	if state.has("partners"):
		for partner in state.partners:
			var relationship = state.partners[partner]
			if not partner is int or partner < 0 or partner >= game.world.nations.size() or partner == game.nation or not relationship is Dictionary:
				return false
			if not relationship.get("volume") is int or relationship.volume < 0 or relationship.volume > 100:
				return false
			if not relationship.get("pending") is bool or not relationship.get("agreement") is bool:
				return false
	if state.has("chronicle"):
		if state.chronicle.size() > 60:
			return false
		for entry in state.chronicle:
			if not entry is Dictionary or not entry.get("day") is int or not entry.get("income") is int or not entry.get("credits") is int or not entry.get("territories") is int or not entry.get("formations") is int:
				return false
			for key in ["stockpiles", "shortages"]:
				if not entry.get(key) is Dictionary:
					return false
				for resource in game.RESOURCES:
					if not entry[key].get(resource) is int:
						return false
	return true

static func valid_rival(game, faction) -> bool:
	return faction is int and faction >= 0 and faction < game.world.nations.size() and faction != game.nation

static func valid_sector(game, sector) -> bool:
	return sector is int and sector >= 0 and sector < game.world.sectors.size()

static func normalize_sector_keys(game, records: Dictionary) -> Dictionary:
	var normalized = {}
	for key in records:
		var text = str(key)
		if not text.is_valid_float():
			continue
		var numeric = float(text)
		if not is_finite(numeric) or numeric != floor(numeric) or numeric < 0 or numeric >= game.world.sectors.size():
			continue
		var id = str(int(numeric))
		if not records[key] is Dictionary:
			continue
		if not normalized.has(id):
			normalized[id] = {}
		normalized[id].merge(records[key], text == id)
	return normalized
