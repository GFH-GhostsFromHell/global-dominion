extends AcceptDialog
const ProductionPanel = preload("res://scripts/production_panel.gd")

signal updated
signal formation_selected(id: int)

var game
var objective_buttons: Dictionary = {}
var objective_labels: Dictionary = {}
var economy: Label
var market_quote: Label
var market_status: Label
var resource: OptionButton
var partner: OptionButton
var agreement: Button
var relationship_status: Label
var quantity: SpinBox
var buy: Button
var sell: Button
var research_summary: Label
var research_buttons: Dictionary = {}
var history: Label
var scenario_summary: Label
var continue_campaign: Button
var production
var selected_sector = -1
var formation_ids: Array = []
var standings_label: Label
var recent_events: Label
var formations: OptionButton
var formation_summary: Label
var focus_formation: Button
var cancel_transfer: Button

func setup(campaign):
	game = campaign
	title = "Campaign command"
	get_ok_button().text = "Back to map"
	var tabs = TabContainer.new()
	add_child(tabs)
	var industry = add_tab(tabs, "Economy")
	economy = paragraph(industry)
	var trade_row = HFlowContainer.new()
	industry.add_child(trade_row)
	partner = OptionButton.new()
	partner.tooltip_text = "Trading partner"
	partner.custom_minimum_size = Vector2(170, 44)
	trade_row.add_child(partner)
	partner.item_selected.connect(func(_index): refresh())
	resource = OptionButton.new()
	resource.custom_minimum_size = Vector2(125, 44)
	for key in game.RESOURCES:
		resource.add_item(key)
	trade_row.add_child(resource)
	resource.item_selected.connect(func(_index): refresh())
	quantity = SpinBox.new()
	quantity.min_value = 1
	quantity.max_value = 50
	quantity.value = 5
	quantity.prefix = "Qty"
	quantity.custom_minimum_size = Vector2(110, 44)
	trade_row.add_child(quantity)
	quantity.value_changed.connect(func(_value): refresh())
	buy = action(trade_row, "Buy", func(): transact(true))
	sell = action(trade_row, "Sell", func(): transact(false))
	market_quote = paragraph(industry)
	market_status = paragraph(industry)
	relationship_status = paragraph(industry)
	agreement = action(industry, "Offer trade agreement", func():
		if game.offer_trade_agreement(trade_partner()):
			updated.emit()
		refresh())
	var goals = add_tab(tabs, "Objectives")
	var intro = paragraph(goals)
	intro.text = "Build a stronger nation. Complete these optional milestones to earn funds for further development."
	for objective in game.OBJECTIVES:
		var id = str(objective.id)
		objective_labels[id] = paragraph(goals)
		objective_buttons[id] = action(goals, "Claim reward", func():
			if game.claim_objective(id):
				updated.emit()
			refresh())
	var technology = add_tab(tabs, "Research")
	research_summary = paragraph(technology)
	for branch in game.RESEARCH:
		research_buttons[branch] = action(technology, branch, func():
			if game.start_research(branch, game.project_now()):
				updated.emit()
			refresh())
	var operations = add_tab(tabs, "Formations")
	formations = OptionButton.new()
	formations.custom_minimum_size.y = 44
	operations.add_child(formations)
	formations.item_selected.connect(func(_index): refresh_formation())
	formation_summary = paragraph(operations)
	focus_formation = action(operations, "Select formation on map", func():
		formation_selected.emit(formations.get_selected_id())
		hide())
	cancel_transfer = action(operations, "Cancel transfer", func():
		game.orders.erase(formations.get_selected_id())
		updated.emit()
		refresh_formation())
	var factories = add_tab(tabs, "Production")
	production = ProductionPanel.new()
	factories.add_child(production)
	production.setup()
	production.changed.connect(func():
		updated.emit()
		refresh())
	var dispatches = add_tab(tabs, "Chronicle")
	scenario_summary = paragraph(dispatches)
	continue_campaign = action(dispatches, "Continue campaign", func():
		game.resume_sandbox(game.project_now())
		updated.emit()
		refresh())
	standings_label = paragraph(dispatches)
	recent_events = paragraph(dispatches)
	history = paragraph(dispatches)
	set_campaign(campaign)

func set_campaign(campaign):
	game = campaign
	refresh_partners()
	market_status.text = ""
	formations.clear()
	formation_ids.clear()
	selected_sector = game.home
	production.set_campaign(game)
	refresh()

func refresh_partners():
	var previous = trade_partner()
	var eligible = []
	for nation in game.world.nations:
		var id = int(nation.id)
		if game.valid_partner(id):
			eligible.append(id)
	var same = partner.item_count == eligible.size()
	if same:
		for index in range(eligible.size()):
			if partner.get_item_id(index) != eligible[index]:
				same = false
				break
	if same:
		return
	partner.clear()
	for nation in game.world.nations:
		var id = int(nation.id)
		if game.valid_partner(id):
			partner.add_item(str(nation.n), id)
			if id == previous:
				partner.select(partner.item_count - 1)

func add_tab(tabs: TabContainer, tab_name: String) -> VBoxContainer:
	var scroller = ScrollContainer.new()
	scroller.name = tab_name
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroller)
	var column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroller.add_child(column)
	return column

func paragraph(parent: Control) -> Label:
	var label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func action(parent: Control, caption: String, callback: Callable) -> Button:
	var control = Button.new()
	control.text = caption
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	control.custom_minimum_size = Vector2(0, 44)
	control.pressed.connect(callback)
	parent.add_child(control)
	return control

func show_campaign():
	refresh()
	var available = get_viewport().get_visible_rect().size
	popup_centered(Vector2i(minf(available.x * 0.9, 660), minf(available.y * 0.85, 520)))

func trade_resource() -> String:
	return resource.get_item_text(resource.selected)

func trade_partner() -> int:
	return partner.get_selected_id() if partner.selected >= 0 else -1

func transact(buying: bool):
	var goods = trade_resource()
	var amount = int(quantity.value)
	if game.trade(goods, amount, buying, trade_partner()):
		market_status.text = game.events[0].text
		updated.emit()
	else:
		market_status.text = "Trade unavailable. Check treasury, inventory, and market capacity."
	refresh()

func refresh():
	refresh_partners()
	for objective in game.OBJECTIVES:
		var id = str(objective.id)
		var progress = game.objective_progress(id)
		var claimed = id in game.claimed_objectives
		objective_labels[id].text = "%s  ·  %d/%d\n%s" % [objective.title, mini(progress,int(objective.target)),objective.target,objective.description]
		objective_buttons[id].text = "Completed" if claimed else "Claim %d credits" % objective.reward
		objective_buttons[id].disabled = claimed or progress < int(objective.target) or game.ended
	production.sector = selected_sector
	production.refresh()
	if game.scenario.is_empty():
		scenario_summary.text = "Reach Industry II in 30 turns. Integrate four new sectors, or produce 12 materials per turn with 20 food and 12 fuel in reserve."
	elif not str(game.scenario.result).is_empty():
		scenario_summary.text = str(game.scenario.result)
	else:
		var gained = game.owner.count(game.nation) - int(game.scenario.initial_territories)
		scenario_summary.text = "Campaign objective · %d/4 additional sectors · Industry %d/2 · %d turns left" % [gained, game.research.Industry, maxi(0, int(game.scenario.deadline) - game.day)]
	continue_campaign.visible = game.ended
	var report = game.economy_report()
	var summary = PackedStringArray([
		"Treasury  %d credits · Base income +%d next turn" % [game.credits, report.income],
		"Power capacity %d · Demand %d" % [report.power, report.demand],
		"Stockpile · Production and consumption per turn",
	])
	for goods in game.RESOURCES:
		summary.append("%s  %d  |  +%d produced · %d used" % [goods, game.stockpiles[goods], report.output[goods], report.use[goods]])
	economy.text = "\n".join(summary)
	var selected = trade_resource()
	var amount = int(quantity.value)
	var counterpart = trade_partner()
	var purchase = game.market_price(selected, true, counterpart) * amount
	var proceeds = game.market_price(selected, false, counterpart) * amount
	var relation = game.partners.get(counterpart, {})
	var volume = int(relation.get("volume", 0))
	var has_agreement = bool(relation.get("agreement", false))
	var pending = bool(relation.get("pending", false))
	relationship_status.text = "Agreement active · reduced trade costs" if has_agreement else (
		"Agreement awaiting the next turn" if pending else "Trade %d/10 units with this partner to offer an agreement" % mini(10, volume))
	agreement.disabled = game.ended or counterpart < 0 or volume < 10 or pending or has_agreement
	market_quote.text = "Shared market  %d %s available\nBuy for %d credits · Sell for %d credits" % [game.market_stock[selected], selected.to_lower(), purchase, proceeds]
	buy.disabled = game.ended or counterpart < 0 or game.credits < purchase or int(game.market_stock[selected]) < amount
	sell.disabled = game.ended or counterpart < 0 or int(game.stockpiles[selected]) < amount or int(game.market_stock[selected]) + amount > 100
	var project = game.active_research()
	research_summary.text = "Industry improves materials output, infrastructure expands grid capacity, and economy raises daily income."
	if not project.is_empty():
		var next = game.RESEARCH[project.branch][game.research[project.branch]]
		research_summary.text += "\n%s completes in %ds." % [next, maxi(0, ceili(project.due - game.project_now()))]
	for branch in research_buttons:
		var control: Button = research_buttons[branch]
		var level = int(game.research[branch])
		var research_nodes = game.RESEARCH[branch]
		control.disabled = game.ended or level >= research_nodes.size() or not project.is_empty() or game.credits < game.research_cost(branch)
		control.text = "%s · All %d projects complete" % [branch, level] if level >= research_nodes.size() else "%s · %s · %d credits (%d/%d)" % [branch, research_nodes[level], game.research_cost(branch), level, research_nodes.size()]
	var ranking = PackedStringArray(["Faction standings"])
	var rank = 1
	for row in game.standings():
		if rank <= 5 or int(row.nation) == game.nation:
			ranking.append("%d. %s · %d controlled · %d development" % [rank, game.world.nations[row.nation].n, row.sectors, row.development])
		rank += 1
	var rival_budget = game.rival_economies.get(trade_partner(),{})
	if not rival_budget.is_empty():
		relationship_status.text += "\nPartner economy: %d credits · %d materials" % [rival_budget.credits,rival_budget.materials]
	standings_label.text = "\n".join(ranking)
	var dispatch = PackedStringArray(["Recent events"])
	for event in game.events.slice(0, 8):
		dispatch.append("Day %d · %s" % [event.day, event.text])
	recent_events.text = "\n".join(dispatch) if dispatch.size() > 1 else ""
	var reports = PackedStringArray()
	for entry in game.chronicle:
		reports.append("DAY %d   +%d credits → %d treasury\n%d territories · %d formations\nFood %d · Fuel %d · Materials %d\nUnmet demand  %d food · %d fuel" % [
			entry.day, entry.income, entry.credits, entry.territories, entry.formations,
			entry.stockpiles.Food, entry.stockpiles.Fuel, entry.stockpiles.Materials, entry.shortages.Food, entry.shortages.Fuel])
	history.text = "The first campaign report appears when a daily turn resolves." if reports.is_empty() else "\n\n".join(reports)
	var selected_formation = formations.get_selected_id()
	if formation_ids != game.units.keys():
		formation_ids = game.units.keys()
		formations.clear()
		for id in game.units:
			formations.add_item(str(game.units[id].name), int(id))
			if int(id) == selected_formation:
				formations.select(formations.item_count - 1)
	refresh_formation()

func refresh_formation():
	var id = formations.get_selected_id()
	var available = game.units.has(id)
	focus_formation.disabled = not available
	cancel_transfer.disabled = not game.orders.has(id)
	formation_summary.text = "Recruit a formation in an owned territory." if not available else "Current sector  %s" % game.world.sectors[game.units[id].sector].n
	if available and game.orders.has(id):
		var destination = int(game.orders[id])
		var route = game.order_route(id, destination)
		if route.size() >= 2:
			var names = PackedStringArray()
			for sector in route:
				names.append(str(game.world.sectors[sector].n))
			formation_summary.text += "\nRoute  %s\n%d turns to arrival" % [" → ".join(names), route.size() - 1]
		else:
			formation_summary.text += "\nThis order has no valid route."
