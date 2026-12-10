extends SceneTree
const Campaign = preload("res://scripts/campaign.gd")
const Saves = preload("res://scripts/save_service.gd")
func _initialize():
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world.json"))
	var game = Campaign.new(data,0)
	var s = game.home
	assert(game.owns(s))
	assert(game.build(s,"Gold mine"))
	game.finish_projects(Time.get_unix_time_from_system()+61)
	assert(game.output_level(s,"Gold mine") == 1.0)
	assert(game.demo_disruption(s,"Gold mine"))
	assert(game.output_level(s,"Gold mine") == 0.5)
	assert(game.demo_disruption(s,"Gold mine"))
	assert(game.output_level(s,"Gold mine") == 0.0)
	assert(not game.demo_disruption(s,"Gold mine"))
	assert(game.repair(s,"Gold mine"))
	assert(not game.repair(s,"Gold mine"))
	game.finish_projects(Time.get_unix_time_from_system()+31)
	assert(game.output_level(s,"Gold mine") == 1.0)
	var path = "user://ci-save-test-" + str(Time.get_ticks_usec()) + ".save"
	game.day = 7
	assert(Saves.save_campaign(game, path))
	var copy = Campaign.new(data,0)
	assert(Saves.restore_campaign(copy, path))
	assert(copy.day == 7)
	assert(copy.output_level(s,"Gold mine") == 1.0)
	assert(copy.units == game.units)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: local development, disruption and repair")
	print("PASS: local save and restore")
	verify_campaign_loop()
	print("PASS: turn clock, economy, diplomacy, research, transfers and save upgrades")
	verify_complete_campaign()
	print("PASS: production, formation training, rival response, occupation, replay and campaign outcomes")
	verify_city_plots(data)
	print("PASS: persistent city plot construction")
	verify_interactive_clock(data)
	print("PASS: interactive campaign clock and save migration")
	verify_project_clock(data)
	print("PASS: unified campaign project clock")
	verify_infrastructure(data)
	print("PASS: regional infrastructure and capture damage")
	verify_objectives(data)
	print("PASS: campaign objectives and regional dashboard")
	verify_frontier_priority()
	print("PASS: rival frontier prioritization")
	verify_rival_economy()
	print("PASS: independent rival development budgets")
	verify_rival_reinforcement()
	print("PASS: budgeted rival reinforcements")
	quit()

func verify_campaign_loop():
	var world = {
		"nations": [{"n": "Aurora"}, {"n": "Boreal"}],
		"sectors": [
			{"id": 0, "n": "Capital", "nation": 0, "capital": true, "adj": [1, 3]},
			{"id": 1, "n": "Plains", "nation": 0, "capital": false, "adj": [0, 2]},
			{"id": 2, "n": "Coast", "nation": 0, "capital": false, "adj": [1]},
			{"id": 3, "n": "Neighbor", "nation": 1, "capital": true, "adj": [0]},
		],
	}
	var game = Campaign.new(world, 0)
	assert(game.domestic_route(0, 2) == [0, 1, 2])
	assert(not game.queue_move(1, 3))
	assert(game.queue_move(1, 2))
	assert(game.trade("Food", 10, true, 1))
	assert(game.stockpiles.Food == 28 and game.market_stock.Food == 50)
	assert(game.offer_trade_agreement(1))
	assert(not game.offer_trade_agreement(1))
	assert(game.start_research("Infrastructure", game.next_turn_at - 100))
	assert(not game.start_research("Economy", game.next_turn_at - 100))
	var deadline = game.next_turn_at
	assert(not game.advance_to(deadline - 1))
	assert(game.research.Infrastructure == 1)
	assert(game.advance_to(deadline))
	assert(game.units[1].sector == 1 and game.orders[1] == 2)
	assert(game.partners[1].agreement and game.market_price("Food", true, 1) == 2)
	assert(game.stockpiles.Food == 25)
	assert(game.chronicle[0].day == 2)
	assert(game.advance_to(deadline + Campaign.DAY_SECONDS))
	assert(game.units[1].sector == 2 and game.orders.is_empty())
	var path = "user://campaign-loop-" + str(Time.get_ticks_usec()) + ".save"
	assert(Saves.save_campaign(game, path))
	var loaded = Campaign.new(world, 0)
	assert(Saves.restore_campaign(loaded, path))
	assert(loaded.next_turn_at == game.next_turn_at)
	assert(loaded.stockpiles == game.stockpiles and loaded.research == game.research)
	assert(loaded.chronicle == game.chronicle and loaded.partners == game.partners)
	var legacy = {"schema": Saves.SCHEMA, "nation": game.nation}
	for field in Saves.FIELDS:
		legacy[field] = game.get(field)
	legacy.buildings = game.buildings.duplicate(true)
	legacy.buildings["0.0"] = {"Settlement": 4, "Factory": 1}
	var writer = FileAccess.open(path, FileAccess.WRITE)
	assert(writer != null)
	writer.store_var(legacy, false)
	writer.close()
	var migrated = Campaign.new(world, 0)
	assert(Saves.restore_campaign(migrated, path))
	assert(migrated.day == game.day and migrated.units == game.units)
	assert(migrated.buildings["0"].Settlement == 2 and migrated.buildings["0"].Factory == 1)
	assert(not migrated.buildings.has("0.0"))
	assert(migrated.chronicle.is_empty() and migrated.stockpiles.Food == 18)
	assert(Saves.nation_path(0, 0) == Saves.SAVE_PATH)
	assert(Saves.nation_path(1, 0) != Saves.SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func verify_complete_campaign():
	var world = {
		"nations": [{"n": "Aurora"}, {"n": "Boreal"}],
		"sectors": [
			{"id": 0, "n": "Capital", "nation": 0, "capital": true, "adj": [1]},
			{"id": 1, "n": "Frontier", "nation": 1, "capital": false, "adj": [0, 2]},
			{"id": 2, "n": "Rival capital", "nation": 1, "capital": true, "adj": [1]},
		],
	}
	var game = Campaign.new(world, 0)
	game.buildings["0"]["Factory"] = 1
	assert(game.Production.queue_production(game, 0, "Kits", 100))
	assert(not game.Production.queue_production(game, 0, "Vehicles", 100))
	game.finish_projects(200)
	assert(game.equipment.Kits == 14)
	var design = {"name": "Frontier force", "Line": 3, "Mobile": 1, "Support": 0}
	assert(game.save_template(design))
	assert(game.Production.queue_training(game, 0, design, 200))
	assert(not game.Production.queue_training(game, 0, design, 200))
	game.finish_projects(400)
	assert(game.units[2].name == "Frontier force" and game.Conflict.unit_strength(game.units[2]) == 14)
	assert(game.equipment.Kits == 7 and game.equipment.Vehicles == 2)
	assert(not game.queue_move(2, 1))
	assert(game.declare_conflict(1) and not game.valid_partner(1))
	assert(game.queue_move(2, 1))
	game.resolve(500)
	assert(game.controller(1) == game.nation and int(game.owner[1]) == 1)
	assert(game.occupations[1].turns == 1 and not game.owns(1))
	assert(game.replay[0].control[1] == 1 and game.replay[1].control[1] == 0)
	assert(not game.offer_peace(1))
	var path = "user://full-campaign-test-%d.save" % Time.get_ticks_usec()
	assert(Saves.save_campaign(game, path))
	var loaded = Campaign.new(world, 0)
	assert(Saves.restore_campaign(loaded, path))
	assert(loaded.equipment == game.equipment and loaded.templates == game.templates)
	assert(loaded.replay == game.replay and loaded.occupations == game.occupations and loaded.wars == game.wars)
	for _turn in range(4):
		loaded.resolve(loaded.next_turn_at)
	assert(loaded.owner[1] == 0 and loaded.owns(1) and not loaded.occupations.has(1))
	assert(loaded.offer_peace(1) and loaded.valid_partner(1))
	assert(loaded.standings().size() == 2)
	loaded.day = int(loaded.scenario.deadline) - 1
	loaded.resolve(loaded.next_turn_at)
	assert(loaded.ended and not str(loaded.scenario.result).is_empty())
	loaded.resume_sandbox(900)
	assert(not loaded.ended and loaded.scenario.sandbox)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var defense = Campaign.new(world, 0)
	assert(defense.declare_conflict(1))
	defense.rival_guard[1] = 9
	defense.day = 1
	defense.resolve(500)
	assert(defense.controller(0) == 1 and defense.ended)
	assert(str(defense.scenario.result).begins_with("Defeat"))

func verify_city_plots(world: Dictionary):
	var game = Campaign.new(world, 0)
	var sector = game.home
	var layout = game.city_layout(sector)
	assert(not layout.has(35))
	assert(game.build_on_plot(sector, "Factory", 35))
	assert(not game.build_on_plot(sector, "Farm", 35))
	assert(not game.build_on_plot(sector, "Farm", 36))
	assert(game.city_layout(sector)[35] == "Factory")
	assert(game.output_level(sector, "Factory") == 0.0)
	var path = "user://city-plot-test-%d.save" % Time.get_ticks_usec()
	assert(Saves.save_campaign(game, path))
	var loaded = Campaign.new(world, 0)
	assert(Saves.restore_campaign(loaded, path))
	assert(loaded.city_layout(sector)[35] == "Factory")
	loaded.finish_projects(Time.get_unix_time_from_system()+120)
	assert(loaded.output_level(sector, "Factory") == 1.0)
	assert(loaded.city_layout(sector)[35] == "Factory")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func verify_interactive_clock(world: Dictionary):
	var game = Campaign.new(world, 0)
	assert(not game.advance_play(100.0, 1000.0))
	assert(game.day == 1 and game.play_progress == 0.0)
	assert(not game.set_play_speed(4))
	assert(game.set_play_speed(5))
	for _i in range(5):
		assert(not game.advance_play(1.0, 1000.0))
	assert(game.play_progress == 25.0)
	assert(game.set_play_speed(0))
	assert(not game.advance_play(2.0, 1000.0))
	assert(game.play_progress == 25.0)
	var path = "user://clock-test-%d.save" % Time.get_ticks_usec()
	assert(Saves.save_campaign(game, path))
	var restored = Campaign.new(world, 0)
	assert(Saves.restore_campaign(restored, path))
	assert(restored.play_progress == 25.0 and restored.play_speed == 0)
	assert(restored.set_play_speed(5))
	assert(restored.advance_play(1.0, 1001.0))
	assert(restored.day == 2 and restored.play_progress == 0.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func verify_project_clock(world: Dictionary):
	var game = Campaign.new(world, 0)
	game.enable_play_clock(1000.0)
	var sector = game.home
	assert(game.build(sector, "Factory"))
	assert(game.projects[0].due == 1060.0)
	assert(not game.advance_play(2.0, 5000.0))
	assert(game.project_now() == 1000.0)
	assert(game.set_play_speed(5))
	for _i in range(5):
		game.advance_play(2.0, 5000.0)
	assert(game.project_now() == 1050.0)
	assert(game.output_level(sector, "Factory") == 0.0)
	var path = "user://project-clock-%d.save" % Time.get_ticks_usec()
	assert(Saves.save_campaign(game, path))
	var loaded = Campaign.new(world, 0)
	assert(Saves.restore_campaign(loaded, path))
	loaded.enable_play_clock(9000.0)
	assert(loaded.project_now() == 1050.0 and loaded.play_speed == 0)
	loaded.step_play_day()
	assert(loaded.project_now() == 1060.0)
	assert(loaded.output_level(sector, "Factory") == 1.0)
	assert(loaded.start_research("Industry", loaded.project_now()))
	assert(loaded.active_research().due == 1150.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func verify_infrastructure(world: Dictionary):
	var game = Campaign.new(world,0)
	var sector = game.home
	game.buildings[str(sector)] = {"Farm": 5, "Power station": 5, "Settlement": 2}
	var before = int(game.economy_report().output.Food)
	assert(game.build_on_plot(sector, "Road", 35))
	game.finish_projects(Time.get_unix_time_from_system()+120)
	assert(game.city_layout(sector)[35] == "Road")
	assert(int(game.economy_report().output.Food) > before)
	game.damage_after_capture(sector)
	assert(game.condition(sector, "Road") == 75)
	assert(game.condition(sector, "Farm") == 75)
	assert(game.repair(sector,"Road"))
	game.finish_projects(Time.get_unix_time_from_system()+120)
	assert(game.condition(sector,"Road") == 100)
	var path = "user://infrastructure-%d.save" % Time.get_ticks_usec()
	assert(Saves.save_campaign(game,path))
	var loaded = Campaign.new(world,0)
	assert(Saves.restore_campaign(loaded,path))
	assert(loaded.city_layout(sector)[35] == "Road")
	assert(loaded.condition(sector,"Farm") == 75)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func verify_objectives(world: Dictionary):
	var game = Campaign.new(world,0)
	assert(not game.claim_objective("roads"))
	game.buildings[str(game.home)] = {"Road":3,"Power station":2,"Farm":3,"Settlement":2}
	assert(game.objective_progress("roads") == 3)
	var previous = game.credits
	assert(game.claim_objective("roads"))
	assert(game.credits == previous + 30)
	assert(not game.claim_objective("roads"))
	assert(game.regional_summary(game.home).facilities == 10)
	assert(game.regional_summary(game.home).roads == 3.0)
	game.damage_after_capture(game.home)
	assert(game.objective_progress("roads") == 2)
	assert(game.regional_summary(game.home).damaged == 4)
	var path = "user://objective-%d.save" % Time.get_ticks_usec()
	assert(Saves.save_campaign(game,path))
	var restored = Campaign.new(world,0)
	assert(Saves.restore_campaign(restored,path))
	assert("roads" in restored.claimed_objectives)
	assert(not restored.claim_objective("roads"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func verify_frontier_priority():
	var world = {"nations":[{"n":"Aurora"},{"n":"Boreal"}],"sectors":[
		{"id":0,"n":"Capital","nation":0,"capital":true,"adj":[1,2]},
		{"id":1,"n":"Industry","nation":0,"capital":false,"adj":[0,2]},
		{"id":2,"n":"Rival","nation":1,"capital":true,"adj":[0,1]}]}
	var game = Campaign.new(world,0)
	game.rival_guard[2] = 9
	game.units[1].groups = {"Line":4}
	assert(game.Conflict.choose_frontier(game,[[2,0],[2,1]],1) == [2,1])
	game.units[1].sector = 1
	assert(game.Conflict.choose_frontier(game,[[2,0],[2,1]],1) == [2,0])

func verify_rival_economy():
	var world = {"nations":[{"n":"Aurora"},{"n":"Boreal"}],"sectors":[
		{"id":0,"n":"Capital","nation":0,"capital":true,"adj":[1]},
		{"id":1,"n":"Rival","nation":1,"capital":true,"adj":[0]}]}
	var game = Campaign.new(world,0)
	game.Conflict.develop_rival(game,1,[1])
	assert(game.buildings["1"].Farm == 1)
	assert(game.rival_economies[1].credits == 30)
	assert(game.rival_economies[1].materials == 7)
	game.rival_economies[1] = {"credits":0,"materials":0}
	var before = game.buildings["1"].duplicate()
	game.Conflict.develop_rival(game,1,[1])
	assert(game.buildings["1"] == before)
	assert(game.credits == 120)
	var path = "user://rival-budget-%d.save" % Time.get_ticks_usec()
	assert(Saves.save_campaign(game,path))
	var restored = Campaign.new(world,0)
	assert(Saves.restore_campaign(restored,path))
	assert(restored.rival_economies == game.rival_economies)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func verify_rival_reinforcement():
	var world = {"nations":[{"n":"Aurora"},{"n":"Boreal"}],"sectors":[
		{"id":0,"n":"Capital","nation":0,"capital":true,"adj":[1]},
		{"id":1,"n":"Rival","nation":1,"capital":true,"adj":[0]}]}
	var game = Campaign.new(world,0)
	game.rival_economies[1] = {"credits":8,"materials":1}
	assert(game.Conflict.reinforce_rival(game,1,1) == 5)
	assert(game.rival_economies[1] == {"credits":0,"materials":0})
	assert(game.Conflict.reinforce_rival(game,1,1) == 5)
	game.rival_economies[1] = {"credits":20,"materials":3}
	game.rival_guard[1] = 12
	assert(game.Conflict.reinforce_rival(game,1,1) == 12)
	assert(game.rival_economies[1].credits == 20)
	assert(not game.Conflict.can_reinforce(game,1,0))
	game.rival_economies[1] = {"credits":10,"materials":1}
	game.Conflict.develop_rival(game,1,[1],true)
	assert(game.rival_economies[1].credits == 15)
	assert(game.rival_economies[1].materials == 2)
