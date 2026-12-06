extends Control
const Campaign = preload("res://scripts/campaign.gd")
const CampaignPanel = preload("res://scripts/campaign_panel.gd")
var campaign_panel
var turn_label: Label
var speed_picker: OptionButton
var last_tick_usec: int = 0
var end_day_button: Button
var conflict_button: Button
var conflict_confirmation: ConfirmationDialog
var restart_confirmation: ConfirmationDialog
var pending_rival = -1
var replay_button: Button
var replay_bar: HFlowContainer
var replay_slider: HSlider
var replay_caption: Label
var replay_timer: Timer
var replay_play: Button
var tutorial_id: int
var nation_picker: AcceptDialog
var nation_choices: OptionButton
var available_nations: Array
const StrategyMap = preload("res://scripts/strategy_map.gd")
var game
var map
var headline: Label
var details: Label
var message: Label
var tick: Timer
var selected_build: OptionButton
var recruit_button: Button
var build_button: Button
var clear_button: Button
var repair_button: Button
var event_label: Label
const Updates = preload("res://scripts/update_service.gd")
const Saves = preload("res://scripts/save_service.gd")
var last_save = 0
const Settlement = preload("res://scripts/settlement_view.gd")
var update_service
var update_label: Label
var download_button: Button
var settlement
var map_panel: PanelContainer
var base_panel: VBoxContainer
var viewing_base = false
var selected_plot = -1
var plot_status: Label
var plot_build: Button
var region_summary: Label
var plot_repair: Button
var resources_label: Label
var map_mode: OptionButton
func button(parent, title: String, action: Callable):
	var b = Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(0,44)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
func _ready():
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world.json"))
	if not data is Dictionary:
		push_error("World data could not be loaded")
		return
	for n in data.nations:
		if n.iso == "CAN":
			tutorial_id = int(n.id)
	var playable = {}
	for sector in data.sectors:
		playable[int(sector.nation)] = true
	available_nations = data.nations.filter(func(n): return playable.has(int(n.id)))
	available_nations.sort_custom(func(a, b): return str(a.n).naturalnocasecmp_to(str(b.n)) < 0)
	var selected_nation = Saves.selected_nation(tutorial_id)
	if not playable.has(selected_nation):
		selected_nation = tutorial_id
	game = Campaign.new(data, selected_nation)
	Saves.restore_campaign(game, campaign_path())
	game.enable_play_clock(Time.get_unix_time_from_system())
	var theme_custom = Theme.new()
	theme_custom.default_font_size = 17
	for type in ["Button","OptionButton"]:
		for state in ["normal","hover","pressed","disabled"]:
			var style = StyleBoxFlat.new()
			style.bg_color = Color("283c3d") if state == "normal" else (Color("344e4a") if state != "disabled" else Color("202a2d"))
			style.border_color = Color("6b8275")
			style.set_border_width_all(1)
			style.set_corner_radius_all(5)
			style.content_margin_left = 10
			style.content_margin_right = 10
			theme_custom.set_stylebox(state,type,style)
	theme = theme_custom
	var background = ColorRect.new()
	background.color = Color("17252b")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["margin_left","margin_top","margin_right","margin_bottom"]:
		margin.add_theme_constant_override(edge,8)
	add_child(margin)
	var root = VBoxContainer.new()
	root.add_theme_constant_override("separation",6)
	margin.add_child(root)
	headline = Label.new()
	headline.add_theme_font_size_override("font_size",21)
	headline.add_theme_color_override("font_color",Color("e9d3a0"))
	root.add_child(headline)
	resources_label = Label.new()
	resources_label.add_theme_color_override("font_color",Color("b6d9c7"))
	root.add_child(resources_label)
	var top = HFlowContainer.new()
	root.add_child(top)
	button(top,"My nation",func(): map.focus_home())
	button(top,"World",func(): map.focus_world())
	button(top,"+",func(): map.zoom_at(map.size/2,1.3))
	button(top,"−",func(): map.zoom_at(map.size/2,1.0/1.3))
	map_mode = OptionButton.new()
	for mode in ["Political","Terrain","Industry","Military"]:
		map_mode.add_item(mode)
	top.add_child(map_mode)
	map_mode.item_selected.connect(func(index):
		map.display_mode = index
		map.political = index != 1
		map.queue_redraw())
	button(top,"Campaign",func(): campaign_panel.show_campaign())
	button(top,"Switch nation",open_nation_picker)
	button(top,"New campaign",func(): restart_confirmation.popup_centered(Vector2i(420, 150)))
	end_day_button = button(top,"Step day",end_day)
	speed_picker = OptionButton.new()
	speed_picker.custom_minimum_size = Vector2(110, 44)
	for speed in Campaign.PLAY_SPEEDS:
		speed_picker.add_item("Paused" if speed == 0 else "%d× speed" % speed, speed)
	top.add_child(speed_picker)
	speed_picker.item_selected.connect(func(_index):
		game.set_play_speed(speed_picker.get_selected_id())
		last_tick_usec = Time.get_ticks_usec()
		refresh())
	replay_button = button(top,"Map replay",toggle_replay)
	turn_label = Label.new()
	top.add_child(turn_label)
	replay_bar = HFlowContainer.new()
	root.add_child(replay_bar)
	replay_caption = Label.new()
	replay_bar.add_child(replay_caption)
	replay_slider = HSlider.new()
	replay_slider.custom_minimum_size = Vector2(160, 38)
	replay_slider.step = 1
	replay_bar.add_child(replay_slider)
	replay_timer = Timer.new()
	replay_timer.wait_time = 0.7
	add_child(replay_timer)
	replay_play = button(replay_bar, "Play", func():
		if replay_timer.is_stopped():
			if replay_slider.value >= replay_slider.max_value:
				replay_slider.value = 0
			replay_timer.start()
			replay_play.text = "Pause"
		else:
			stop_replay_playback())
	replay_timer.timeout.connect(func():
		if replay_slider.value >= replay_slider.max_value:
			stop_replay_playback()
		else:
			replay_slider.value += 1)
	replay_slider.value_changed.connect(func(value):
		map.replay_index = int(value)
		refresh())
	var compare = CheckButton.new()
	compare.text = "Show changes"
	replay_bar.add_child(compare)
	compare.toggled.connect(func(value):
		map.compare_replay = value
		map.queue_redraw())
	replay_bar.hide()
	var panel = PanelContainer.new()
	map_panel = panel
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0,200)
	panel.clip_contents = true
	root.add_child(panel)
	map = StrategyMap.new()
	map.clip_contents = true
	map.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_child(map)
	map.setup(game)
	map.changed.connect(refresh)
	map.notice.connect(func(s): message.text = s)
	details = Label.new()
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(details)
	base_panel = VBoxContainer.new()
	base_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(base_panel)
	var base_tools = HFlowContainer.new()
	base_panel.add_child(base_tools)
	button(base_tools,"Map",func(): toggle_base(false))
	button(base_tools,"Rotate left",func(): settlement.orbit(-0.35))
	button(base_tools,"Rotate right",func(): settlement.orbit(0.35))
	button(base_tools,"Zoom +",func(): settlement.zoom_view(0.85))
	button(base_tools,"Zoom −",func(): settlement.zoom_view(1.18))
	settlement = Settlement.new()
	settlement.custom_minimum_size = Vector2(0,180)
	settlement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	base_panel.add_child(settlement)
	plot_status = Label.new()
	plot_status.text = "Choose a numbered plot and a facility."
	base_tools.add_child(plot_status)
	plot_build = button(base_tools,"Construct on selected plot",func():
		if game.build_on_plot(map.selected, selected_build.get_item_text(selected_build.selected), selected_plot):
			Saves.save_campaign(game, campaign_path())
			message.text = "Construction queued."
		else:
			message.text = "Construction unavailable: choose an empty plot with sufficient resources."
		refresh())
	plot_repair = button(base_tools,"Repair selected facility",func():
		var kind = str(game.city_layout(map.selected).get(selected_plot,""))
		if not kind.is_empty() and game.repair(map.selected,kind):
			Saves.save_campaign(game,campaign_path())
			message.text = "Repair queued."
		refresh())
	region_summary = Label.new()
	region_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	base_panel.add_child(region_summary)
	settlement.plot_chosen.connect(func(plot):
		selected_plot = plot
		refresh())
	base_panel.hide()
	settlement.viewport3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	button(top,"3D settlement",func(): toggle_base(not viewing_base))
	conflict_confirmation = ConfirmationDialog.new()
	conflict_confirmation.title = "Open a conflict"
	add_child(conflict_confirmation)
	conflict_confirmation.confirmed.connect(func():
		if game.declare_conflict(pending_rival):
			Saves.save_campaign(game, campaign_path())
		else:
			message.text = "Conflict requires a shared frontier."
		refresh())
	conflict_button = button(top, "Open conflict", open_conflict)
	var controls = HFlowContainer.new()
	root.add_child(controls)
	recruit_button = button(controls,"Recruit · 20 credits + 2 kits",func():
		if game.recruit(map.selected):
			map.queue_redraw(); refresh())
	selected_build = OptionButton.new()
	selected_build.custom_minimum_size = Vector2(150,44)
	for kind in Campaign.FACILITIES:
		selected_build.add_item(kind)
	controls.add_child(selected_build)
	selected_build.item_selected.connect(func(_index): refresh())
	build_button = button(controls,"Build · 15 credits + 2 materials",func():
		if game.build(map.selected,selected_build.get_item_text(selected_build.selected)):
			Saves.save_campaign(game, campaign_path())
			refresh())
	repair_button = button(controls,"Repair · 8",func():
		if game.repair(map.selected,selected_build.get_item_text(selected_build.selected)):
			refresh())
	clear_button = button(controls,"Cancel order",func():
		if map.unit >= 0:
			game.orders.erase(map.unit)
		map.unit = -1
		map.queue_redraw(); refresh())
	message = Label.new()
	message.text = "Select or drag a formation to plan a route. Open a conflict to contest a neighboring rival. Pinch or scroll to zoom."
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_color_override("font_color",Color("a9c3b9"))
	root.add_child(message)
	event_label = Label.new()
	event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(event_label)
	var update_bar = HFlowContainer.new()
	root.add_child(update_bar)
	update_label = Label.new()
	update_label.text = "v" + Updates.VERSION
	update_bar.add_child(update_label)
	update_service = Updates.new()
	button(update_bar,"Check updates",func(): update_service.check_now())
	download_button = button(update_bar,"Download update",func():
		if update_service.installer_path.is_empty():
			update_service.begin_download()
		else:
			if not Saves.save_campaign(game, campaign_path()):
				update_label.text = "Could not save campaign. Update cancelled."
				return
			if update_service.launch_installer():
				get_tree().quit())
	download_button.hide()
	update_service.status_changed.connect(func(status, url):
		update_label.text = "v" + Updates.VERSION + " · " + status
		download_button.visible = not url.is_empty()
		download_button.disabled = update_service.downloading or update_service.busy
		download_button.text = "Download update" if update_service.installer_path.is_empty() else "Install update and restart")
	add_child(update_service)
	campaign_panel = CampaignPanel.new()
	add_child(campaign_panel)
	campaign_panel.setup(game)
	campaign_panel.formation_selected.connect(func(id):
		if game.units.has(id):
			map.unit = id
			map.selected = int(game.units[id].sector)
			map.center = map.position_of(map.selected)
			map.zoom = maxf(5.0, map.zoom)
			toggle_base(false))
	setup_nation_picker()
	restart_confirmation = ConfirmationDialog.new()
	restart_confirmation.title = "Restart this nation"
	restart_confirmation.dialog_text = "Archive this campaign and start a new campaign for the current nation?"
	restart_confirmation.get_ok_button().text = "Archive and restart"
	restart_confirmation.confirmed.connect(restart_campaign)
	add_child(restart_confirmation)
	campaign_panel.updated.connect(func():
		Saves.save_campaign(game, campaign_path())
		refresh())
	tick = Timer.new()
	tick.wait_time = 0.5
	last_tick_usec = Time.get_ticks_usec()
	tick.timeout.connect(func():
		var now_ticks = Time.get_ticks_usec()
		var elapsed = float(now_ticks - last_tick_usec) / 1000000.0
		last_tick_usec = now_ticks
		if map.replay_index < 0:
			var now = Time.get_unix_time_from_system()
			game.advance_play(elapsed, now)
		if campaign_panel.visible:
			campaign_panel.refresh()
		refresh()
		if Time.get_ticks_msec() - last_save >= 5000:
			last_save = Time.get_ticks_msec()
			Saves.save_campaign(game, campaign_path()))
	add_child(tick)
	tick.start()
	refresh()
func campaign_path() -> String:
	return Saves.nation_path(game.nation, tutorial_id)
func setup_nation_picker():
	nation_picker = AcceptDialog.new()
	nation_picker.title = "Choose a nation"
	nation_picker.get_ok_button().text = "Open campaign"
	add_child(nation_picker)
	var layout = VBoxContainer.new()
	nation_picker.add_child(layout)
	var help = Label.new()
	help.text = "Each nation has its own local campaign."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(help)
	var search = LineEdit.new()
	search.placeholder_text = "Find a nation"
	search.custom_minimum_size.y = 44
	layout.add_child(search)
	nation_choices = OptionButton.new()
	nation_choices.custom_minimum_size = Vector2(230, 44)
	layout.add_child(nation_choices)
	search.text_changed.connect(filter_nations)
	nation_picker.about_to_popup.connect(func():
		search.clear()
		filter_nations("")
		search.grab_focus())
	nation_picker.confirmed.connect(switch_nation)
func open_nation_picker():
	nation_picker.popup_centered(Vector2i(340, 220))
func filter_nations(query: String):
	nation_choices.clear()
	for nation in available_nations:
		if query.strip_edges().is_empty() or str(nation.n).findn(query.strip_edges()) >= 0 or str(nation.iso).nocasecmp_to(query.strip_edges()) == 0:
			nation_choices.add_item(str(nation.n), int(nation.id))
			if int(nation.id) == game.nation:
				nation_choices.select(nation_choices.item_count - 1)
	nation_picker.get_ok_button().disabled = nation_choices.item_count == 0
func switch_nation():
	var next_nation = nation_choices.get_selected_id()
	if next_nation < 0 or next_nation == game.nation:
		return
	if not Saves.save_campaign(game, campaign_path()) or not Saves.save_selection(next_nation):
		message.text = "Could not save the campaign. Nation unchanged."
		return
	game = Campaign.new(game.world, next_nation)
	Saves.restore_campaign(game, campaign_path())
	game.enable_play_clock(Time.get_unix_time_from_system())
	map.setup(game)
	stop_replay_playback()
	replay_bar.hide()
	campaign_panel.set_campaign(game)
	toggle_base(false)
	message.text = "%s campaign loaded." % game.world.nations[game.nation].n
func restart_campaign():
	var path = campaign_path()
	if not Saves.save_campaign(game, path):
		message.text = "Could not save the current campaign."
		return
	var original = ProjectSettings.globalize_path(path)
	var archive = original.get_basename() + "-archive-%d-%d.save" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec()]
	if DirAccess.copy_absolute(original, archive) != OK:
		message.text = "Could not archive the campaign."
		return
	var fresh = Campaign.new(game.world, game.nation)
	if not Saves.save_campaign(fresh, path):
		message.text = "Could not start a new campaign. Your archive is available."
		return
	game = fresh
	game.enable_play_clock(Time.get_unix_time_from_system())
	map.setup(game)
	stop_replay_playback()
	replay_bar.hide()
	campaign_panel.set_campaign(game)
	toggle_base(false)
	message.text = "New campaign started. Previous save archived."

func open_conflict():
	pending_rival = game.rival_at(map.selected)
	if pending_rival < 0:
		return
	if game.wars.has(pending_rival):
		if game.offer_peace(pending_rival):
			Saves.save_campaign(game, campaign_path())
		refresh()
		return
	conflict_confirmation.dialog_text = "Open a conflict with %s? Trade ends and their formations can contest your frontier on the next turn." % game.world.nations[pending_rival].n
	conflict_confirmation.popup_centered(Vector2i(420, 150))

func stop_replay_playback():
	replay_timer.stop()
	replay_play.text = "Play"

func toggle_replay():
	if map.replay_index >= 0:
		stop_replay_playback()
		map.replay_index = -1
		replay_bar.hide()
	elif not game.replay.is_empty():
		toggle_base(false)
		map.unit = -1
		replay_slider.max_value = game.replay.size() - 1
		replay_slider.set_value_no_signal(replay_slider.max_value)
		map.replay_index = int(replay_slider.value)
		replay_bar.show()
	refresh()

func end_day():
	if game.ended or map.replay_index >= 0:
		return
	game.step_play_day()
	Saves.save_campaign(game, campaign_path())
	refresh()
func refresh():
	var replaying = map.replay_index >= 0
	replay_button.text = "Live map" if replaying else "Map replay"
	replay_button.disabled = game.replay.is_empty()
	end_day_button.disabled = replaying or game.ended
	if replaying:
		replay_slider.max_value = game.replay.size() - 1
		replay_play.disabled = game.replay.size() < 2
		var frame = game.replay[map.replay_index]
		replay_caption.text = "Recorded day %d · %d/%d" % [frame.day, map.replay_index + 1, game.replay.size()]
	speed_picker.disabled = replaying or game.ended
	var speed_index = Campaign.PLAY_SPEEDS.find(game.play_speed)
	if speed_picker.selected != speed_index:
		speed_picker.select(speed_index)
	turn_label.text = "Campaign completed" if game.ended else ("Paused · step or choose speed" if game.play_speed == 0 else "Next day in %ds" % game.play_remaining())
	headline.text = "%s   |   DAY %d   |   CREDITS %d" % [game.world.nations[game.nation].n.to_upper(),game.day,game.credits]
	var report = game.economy_report()
	resources_label.text = "FOOD %d (%+d)    FUEL %d (%+d)    MATERIALS %d (%+d)    POWER %d/%d" % [game.stockpiles.Food,report.output.Food-report.use.Food,game.stockpiles.Fuel,report.output.Fuel-report.use.Fuel,game.stockpiles.Materials,report.output.Materials-report.use.Materials,report.demand,report.power]
	var s = map.selected
	var name = "Select territory"
	var status = ""
	if s >= 0:
		name = str(game.world.sectors[s].n)
		if replaying:
			var frame = game.replay[map.replay_index]
			status = str(game.world.nations[int(frame.control[s])].n)
			if frame.control[s] != frame.owners[s]:
				status += " · occupied"
		elif game.occupations.has(s):
			var occupation = game.occupations[s]
			status = "%s occupation · %d/5 turns" % [game.world.nations[int(occupation.nation)].n, occupation.turns]
		else:
			status = str(game.world.nations[int(game.owner[s])].n)
		var rival_control = game.rival_at(s)
		if not replaying and rival_control >= 0 and game.wars.has(rival_control):
			status += " · %d rival strength" % game.Conflict.rival_strength(game, s)
		var site = game.buildings.get(str(s),{})
		for kind in site if not replaying else {}:
			status += "   %s L%d (%d%%)" % [kind,site[kind],game.condition(s,kind)]
	var pending = ""
	if not game.projects.is_empty():
		var next_due = float(game.projects[0].due)
		for project in game.projects:
			next_due = minf(next_due, float(project.due))
		pending = " | %d projects · next %ds" % [game.projects.size(), maxi(0, ceili(next_due - game.project_now()))]
	details.text = "%s · %s | %d formations | %d queued orders%s" % [name,status,game.units.size(),game.orders.size(),pending]
	var rival = game.rival_at(s)
	var hostile = rival >= 0 and game.wars.has(rival)
	conflict_button.text = "Offer ceasefire" if hostile else "Open conflict"
	conflict_button.disabled = replaying or game.ended or rival < 0 or (hostile and not game.can_offer_peace(rival))
	conflict_button.tooltip_text = "Resolve current occupations before offering a ceasefire." if hostile and not game.can_offer_peace(rival) else ""
	if campaign_panel != null:
		campaign_panel.selected_sector = s
	recruit_button.disabled = replaying or game.ended or not game.owns(s) or game.credits < 20 or int(game.equipment.Kits) < 2
	build_button.disabled = replaying or game.ended or not game.owns(s) or game.credits < 15 or game.stockpiles.Materials < 2
	clear_button.disabled = replaying or map.unit < 0
	var kind = selected_build.get_item_text(selected_build.selected)
	var has_site = int(game.buildings.get(str(s),{}).get(kind,0)) > 0
	repair_button.disabled = replaying or game.ended or not game.owns(s) or not has_site or game.condition(s,kind) >= 100 or game.credits < 8
	event_label.text = "Latest event: " + (str(game.events[0].text) if not game.events.is_empty() else "None")
	map.queue_redraw()

	if viewing_base:
		var formations = 0
		for unit_id in game.units:
			if int(game.units[unit_id].sector) == s:
				formations += 1
		var layout = game.city_layout(s)
		plot_status.text = "Choose a numbered plot" if selected_plot < 0 else "Plot %02d · %s" % [selected_plot+1, layout.get(selected_plot,"Empty")]
		plot_build.disabled = selected_plot < 0 or layout.has(selected_plot) or not game.owns(s) or game.ended or game.credits < 15 or game.stockpiles.Materials < 2
		var chosen_kind = str(layout.get(selected_plot,""))
		plot_repair.disabled = chosen_kind.is_empty() or not game.owns(s) or game.ended or game.condition(s,chosen_kind) >= 100 or game.credits < 8
		var region = game.regional_summary(s)
		region_summary.text = "" if region.is_empty() else "REGION  ·  %d facilities  |  %d damaged types  |  %d projects  |  %d formations  |  %.1f road levels  |  %.1f power" % [region.facilities,region.damaged,region.queued,region.formations,region.roads,region.power]
		build_button.disabled = true
		settlement.refresh(game.buildings.get(str(s), {}), formations, game.damage.get(str(s),{}), layout, selected_plot)
func toggle_base(show_base: bool):
	if show_base and map.replay_index >= 0:
		stop_replay_playback()
		map.replay_index = -1
		replay_bar.hide()
	selected_plot = -1
	viewing_base = show_base
	map_panel.visible = not show_base
	base_panel.visible = show_base
	settlement.viewport3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show_base else SubViewport.UPDATE_DISABLED
	refresh()

func _notification(what):
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED) and game != null:
		Saves.save_campaign(game, campaign_path())
