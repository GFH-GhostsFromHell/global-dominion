extends VBoxContainer

signal changed

const Production = preload("res://scripts/equipment_production.gd")

var game
var sector = -1
var summary: Label
var queue_label: Label
var recipe_buttons: Dictionary = {}
var selected_template: OptionButton
var formation_name: LineEdit
var group_counts: Dictionary = {}
var costs: Label
var save_button: Button
var train_button: Button
var status: Label

func setup():
	add_theme_constant_override("separation", 8)
	summary = add_label()
	var production_row = HFlowContainer.new()
	add_child(production_row)
	for kind in Production.RECIPES:
		recipe_buttons[kind] = add_button(production_row, kind, func():
			var queued = Production.queue_production(game, sector, kind, Time.get_unix_time_from_system())
			report("Production queued" if queued else "Production unavailable. Check local factory capacity, research and resources.", queued))
	queue_label = add_label()
	selected_template = OptionButton.new()
	selected_template.custom_minimum_size.y = 44
	add_child(selected_template)
	selected_template.item_selected.connect(func(index): load_template(index))
	formation_name = LineEdit.new()
	formation_name.placeholder_text = "Formation name"
	formation_name.max_length = 32
	formation_name.custom_minimum_size.y = 44
	formation_name.text_changed.connect(func(_value): refresh_cost())
	add_child(formation_name)
	var inputs = HFlowContainer.new()
	add_child(inputs)
	for group in Production.GROUPS:
		var spin = SpinBox.new()
		spin.prefix = group
		spin.min_value = 0
		spin.max_value = 6
		spin.custom_minimum_size = Vector2(135, 44)
		spin.value_changed.connect(func(_value): refresh_cost())
		inputs.add_child(spin)
		group_counts[group] = spin
	costs = add_label()
	var actions = HFlowContainer.new()
	add_child(actions)
	save_button = add_button(actions, "Save template", func():
		var saved = game.save_template(template())
		if saved:
			reload_templates(formation_name.text.strip_edges())
		report("Template saved" if saved else "Choose a name and 1–12 groups. Up to 12 templates can be saved.", saved))
	train_button = add_button(actions, "Train at selected sector", func():
		var queued = Production.queue_training(game, sector, template(), Time.get_unix_time_from_system())
		report("Training queued" if queued else "Training unavailable. Check sector, equipment, treasury and existing jobs.", queued))
	status = add_label()

func add_label() -> Label:
	var label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label

func add_button(parent: Control, caption: String, callback: Callable) -> Button:
	var button = Button.new()
	button.text = caption
	button.custom_minimum_size.y = 44
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func set_campaign(campaign):
	game = campaign
	sector = game.home
	reload_templates("")
	status.text = ""
	refresh()

func reload_templates(selected_name: String):
	selected_template.clear()
	var selected = 0
	for i in range(game.templates.size()):
		var label = str(game.templates[i].name)
		selected_template.add_item(label)
		if label.nocasecmp_to(selected_name) == 0:
			selected = i
	if not game.templates.is_empty():
		selected_template.select(selected)
		load_template(selected)

func load_template(index: int):
	var saved = game.templates[index]
	formation_name.text = str(saved.name)
	for group in Production.GROUPS:
		group_counts[group].set_value_no_signal(saved[group])
	refresh_cost()

func template() -> Dictionary:
	var result = {"name": formation_name.text.strip_edges()}
	for group in Production.GROUPS:
		result[group] = int(group_counts[group].value)
	return result

func report(message: String, success: bool):
	status.text = message
	if success:
		changed.emit()
	refresh()

func refresh_cost():
	if costs == null or game == null:
		return
	var design = template()
	var valid = Production.valid_template(design)
	save_button.disabled = game.ended or not valid
	train_button.disabled = game.ended or not valid or not game.owns(sector)
	if not valid:
		costs.text = "Enter a name and choose 1–12 groups."
		return
	var requirements = Production.training_cost(design)
	costs.text = "%d credits · %d kits · %d vehicles · %d support gear · %ds training" % [
		requirements.credits, requirements.Kits, requirements.Vehicles, requirements["Support gear"], requirements.seconds]
	for kind in Production.RECIPES:
		if int(game.equipment[kind]) < int(requirements[kind]):
			train_button.disabled = true
	if game.credits < int(requirements.credits):
		train_button.disabled = true

func refresh():
	var lines = floori(game.output_level(sector, "Factory")) if game.owns(sector) else 0
	var selected = str(game.world.sectors[sector].n) if game.valid_sector(sector) else "Select a sector"
	summary.text = "%s · %d active factory lines\nEquipment · %d kits, %d vehicles, %d support gear" % [
		selected, lines, game.equipment.Kits, game.equipment.Vehicles, game.equipment["Support gear"]]
	var running = 0
	var in_training = false
	var jobs = PackedStringArray()
	for job in game.projects:
		if int(job.get("sector", -1)) != sector:
			continue
		var seconds = maxi(0, ceili(job.due - Time.get_unix_time_from_system()))
		if job.has("equipment"):
			running += 1
			jobs.append("%s · %ds" % [job.equipment, seconds])
		if job.has("formation"):
			in_training = true
			jobs.append("%s · %ds" % [job.formation.name, seconds])
	queue_label.text = "Production and training queue is clear." if jobs.is_empty() else "\n".join(jobs)
	for kind in recipe_buttons:
		var recipe = Production.RECIPES[kind]
		var button: Button = recipe_buttons[kind]
		button.text = "%s ×%d · %d credits + %d materials" % [kind, recipe.batch, recipe.credits, recipe.materials]
		if int(game.research.Industry) < int(recipe.level):
			button.text += " · Industry II"
		button.disabled = game.ended or running >= lines or int(game.research.Industry) < int(recipe.level) or game.credits < int(recipe.credits) or int(game.stockpiles.Materials) < int(recipe.materials)
	refresh_cost()
	if in_training:
		train_button.disabled = true
