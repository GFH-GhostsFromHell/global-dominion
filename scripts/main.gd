extends Control
const Campaign = preload("res://scripts/campaign.gd")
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
var damage_button: Button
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
	# Canada is the fixed tutorial nation. Random matchmaking is a later feature.
	var tutorial_id = 0
	for n in data.nations:
		if n.iso == "CAN":
			tutorial_id = int(n.id)
	game = Campaign.new(data,tutorial_id)
	Saves.restore_campaign(game)
	game.finish_projects(Time.get_unix_time_from_system())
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
	var top = HFlowContainer.new()
	root.add_child(top)
	button(top,"My nation",func(): map.focus_home())
	button(top,"World",func(): map.focus_world())
	button(top,"+",func(): map.zoom_at(map.size/2,1.3))
	button(top,"−",func(): map.zoom_at(map.size/2,1.0/1.3))
	button(top,"Terrain / ownership",func(): map.political = not map.political; map.queue_redraw())
	button(top,"Resolve day (test)",func(): game.resolve(); map.queue_redraw(); refresh())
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
	base_panel.hide()
	settlement.viewport3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
	button(top,"3D settlement",func(): toggle_base(not viewing_base))
	var controls = HFlowContainer.new()
	root.add_child(controls)
	recruit_button = button(controls,"Recruit · 20",func():
		if game.recruit(map.selected):
			map.queue_redraw(); refresh())
	selected_build = OptionButton.new()
	selected_build.custom_minimum_size = Vector2(150,44)
	for kind in Campaign.FACILITIES:
		selected_build.add_item(kind)
	controls.add_child(selected_build)
	selected_build.item_selected.connect(func(_index): refresh())
	build_button = button(controls,"Build / upgrade · 15",func():
		if game.build(map.selected,selected_build.get_item_text(selected_build.selected)):
			refresh())
	repair_button = button(controls,"Repair · 8",func():
		if game.repair(map.selected,selected_build.get_item_text(selected_build.selected)):
			refresh())
	damage_button = button(controls,"Test damage",func():
		if game.demo_disruption(map.selected,selected_build.get_item_text(selected_build.selected)):
			refresh())
	clear_button = button(controls,"Cancel order",func():
		if map.unit >= 0:
			game.orders.erase(map.unit)
		map.unit = -1
		map.queue_redraw(); refresh())
	message = Label.new()
	message.text = "Drag a formation or select it and tap an owned territory. Drag empty map to pan. Pinch or scroll to zoom."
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
			if not Saves.save_campaign(game):
				update_label.text = "Could not save campaign. Update cancelled."
				return
			if update_service.launch_installer():
				get_tree().quit())
	download_button.hide()
	update_service.status_changed.connect(func(status, url):
		update_label.text = status
		download_button.visible = not url.is_empty()
		download_button.disabled = update_service.downloading or update_service.busy
		download_button.text = "Download update" if update_service.installer_path.is_empty() else "Install update and restart")
	add_child(update_service)
	tick = Timer.new()
	tick.wait_time = 1
	tick.timeout.connect(func():
		game.finish_projects(Time.get_unix_time_from_system())
		refresh()
		if Time.get_ticks_msec() - last_save >= 5000:
			last_save = Time.get_ticks_msec()
			Saves.save_campaign(game))
	add_child(tick)
	tick.start()
	refresh()
func refresh():
	headline.text = "%s   |   DAY %d   |   CREDITS %d" % [game.world.nations[game.nation].n.to_upper(),game.day,game.credits]
	var s = map.selected
	var name = "Select territory"
	var status = ""
	if s >= 0:
		name = str(game.world.sectors[s].n)
		status = "Owned" if game.owns(s) else "Other nation"
		var site = game.buildings.get(str(s),{})
		for kind in site:
			status += "   %s L%d (%d%%)" % [kind,site[kind],game.condition(s,kind)]
	var pending = ""
	if not game.projects.is_empty():
		var p = game.projects[0]
		pending = " | %d projects · next %ds" % [game.projects.size(),maxi(0,int(ceil(p.due-Time.get_unix_time_from_system()))) ]
	details.text = "%s · %s | %d formations | %d queued orders%s" % [name,status,game.units.size(),game.orders.size(),pending]
	recruit_button.disabled = not game.owns(s) or game.credits < 20
	build_button.disabled = not game.owns(s) or game.credits < 15
	clear_button.disabled = map.unit < 0
	var kind = selected_build.get_item_text(selected_build.selected)
	var has_site = int(game.buildings.get(str(s),{}).get(kind,0)) > 0
	repair_button.disabled = not game.owns(s) or not has_site or game.condition(s,kind) >= 100 or game.credits < 8
	damage_button.disabled = not game.owns(s) or not has_site or game.condition(s,kind) <= 0
	event_label.text = "Latest event: " + (str(game.events[0].text) if not game.events.is_empty() else "None")
	map.queue_redraw()

	if viewing_base:
		var formations = 0
		for unit_id in game.units:
			if int(game.units[unit_id].sector) == s:
				formations += 1
		settlement.refresh(game.buildings.get(str(s), {}), formations, game.damage.get(str(s),{}))
func toggle_base(show_base: bool):
	viewing_base = show_base
	map_panel.visible = not show_base
	base_panel.visible = show_base
	settlement.viewport3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show_base else SubViewport.UPDATE_DISABLED
	refresh()

func _notification(what):
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED) and game != null:
		Saves.save_campaign(game)
