extends RefCounted
## Local prototype saves are versioned and stored outside the application directory.
const SAVE_PATH = "user://campaign.save"
const SCHEMA = 1
const FIELDS = ["day","credits","owner","buildings","damage","events","units","orders","next_unit","projects","home"]
static func save_campaign(game, path: String = SAVE_PATH) -> bool:
	var state = {"schema":SCHEMA, "nation":game.nation}
	for field in FIELDS:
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
		for field in FIELDS:
			game.set(field,state[field])
		return true
	return false
