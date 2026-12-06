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
	var writer = FileAccess.open(path, FileAccess.WRITE)
	assert(writer != null)
	writer.store_var(legacy, false)
	writer.close()
	var migrated = Campaign.new(world, 0)
	assert(Saves.restore_campaign(migrated, path))
	assert(migrated.day == game.day and migrated.units == game.units)
	assert(migrated.chronicle.is_empty() and migrated.stockpiles.Food == 18)
	assert(Saves.nation_path(0, 0) == Saves.SAVE_PATH)
	assert(Saves.nation_path(1, 0) != Saves.SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
