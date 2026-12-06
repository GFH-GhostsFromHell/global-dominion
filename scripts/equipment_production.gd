extends RefCounted

const RECIPES = {
	"Kits": {"batch": 4, "credits": 12, "materials": 2, "seconds": 45, "level": 0},
	"Vehicles": {"batch": 2, "credits": 20, "materials": 3, "seconds": 70, "level": 0},
	"Support gear": {"batch": 2, "credits": 25, "materials": 4, "seconds": 90, "level": 2},
}
const GROUPS = ["Line", "Mobile", "Support"]
const DEFAULT_TEMPLATES = [
	{"name": "Field formation", "Line": 2, "Mobile": 0, "Support": 0},
	{"name": "Mobile formation", "Line": 1, "Mobile": 2, "Support": 0},
]
static func valid_template(template: Dictionary) -> bool:
	var label = str(template.get("name", "")).strip_edges()
	if label.is_empty() or label.length() > 32:
		return false
	var total = 0
	for group in GROUPS:
		var count = template.get(group)
		if not count is int or count < 0 or count > 6:
			return false
		total += count
	return total >= 1 and total <= 12

static func training_cost(template: Dictionary) -> Dictionary:
	return {
		"Kits": int(template.Line) * 2 + int(template.Mobile),
		"Vehicles": int(template.Mobile) * 2,
		"Support gear": int(template.Support) * 2,
		"credits": 12 * int(template.Line) + 18 * int(template.Mobile) + 22 * int(template.Support),
		"seconds": 25 + 10 * int(template.Line) + 15 * int(template.Mobile) + 20 * int(template.Support),
	}

static func queue_production(game, sector: int, kind: String, now: float) -> bool:
	if game.ended or not game.owns(sector) or not RECIPES.has(kind):
		return false
	var line_count = floori(game.output_level(sector, "Factory"))
	var recipe = RECIPES[kind]
	if line_count < 1 or int(game.research.Industry) < int(recipe.level) or game.credits < int(recipe.credits) or int(game.stockpiles.Materials) < int(recipe.materials):
		return false
	var used = 0
	for job in game.projects:
		if job.has("equipment") and int(job.sector) == sector:
			used += 1
	if used >= line_count:
		return false
	game.credits -= int(recipe.credits)
	game.stockpiles.Materials -= int(recipe.materials)
	game.projects.append({"sector": sector, "equipment": kind, "due": now + float(recipe.seconds)})
	return true

static func queue_training(game, sector: int, template: Dictionary, now: float) -> bool:
	if game.ended or not game.owns(sector) or not valid_template(template):
		return false
	for job in game.projects:
		if job.has("formation") and int(job.sector) == sector:
			return false
	var cost = training_cost(template)
	if game.credits < int(cost.credits):
		return false
	for kind in RECIPES:
		if int(game.equipment[kind]) < int(cost[kind]):
			return false
	game.credits -= int(cost.credits)
	for kind in RECIPES:
		game.equipment[kind] -= int(cost[kind])
	game.projects.append({"sector": sector, "formation": template.duplicate(), "due": now + float(cost.seconds)})
	return true
