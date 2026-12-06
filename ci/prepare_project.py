from pathlib import Path
import shutil

def replace(path, old, new):
    p = Path(path)
    s = p.read_text(encoding="utf-8")
    if s.count(old) != 1:
        raise RuntimeError(f"Unexpected original content: {path}: {old[:100]}")
    p.write_text(s.replace(old, new), encoding="utf-8")

shutil.copyfile("ci/update_service.gd", "scripts/update_service.gd")
shutil.copyfile("ci/save_service.gd", "scripts/save_service.gd")
replace("project.godot", 'config/version="0.15.0"', 'config/version="0.15.1"')
replace("project.godot", 'update_manifest_url=""', 'update_manifest_url="https://github.com/GFH-GhostsFromHell/global-dominion/releases/latest/download/manifest.json"')
replace("export_presets.cfg", 'version/code=15', 'version/code=16')
replace("export_presets.cfg", 'version/name="0.15.0"', 'version/name="0.15.1"')
p=Path("export_presets.cfg")
p.write_text(p.read_text().replace('tests/*,*.md', 'tests/*,ci/*,*.md'))
replace("GlobalDominion.iss", 'AppVersion=0.15.0', 'AppVersion=0.15.1')
replace("scripts/main.gd", 'const Updates = preload("res://scripts/update_service.gd")', 'const Updates = preload("res://scripts/update_service.gd")\nconst Saves = preload("res://scripts/save_service.gd")\nvar last_save = 0')
replace("scripts/main.gd", 'game = Campaign.new(data,tutorial_id)', 'game = Campaign.new(data,tutorial_id)\n\tSaves.restore_campaign(game)\n\tgame.finish_projects(Time.get_unix_time_from_system())')
replace("scripts/main.gd", 'update_label.text = "v0.15.0"', 'update_label.text = "v" + Updates.VERSION')
replace("scripts/main.gd", '''download_button = button(update_bar,"Open update download",func():
		if not update_service.download_url.is_empty():
			OS.shell_open(update_service.download_url))''', '''download_button = button(update_bar,"Download update",func():
		if update_service.installer_path.is_empty():
			update_service.begin_download()
		else:
			if not Saves.save_campaign(game):
				update_label.text = "Could not save campaign. Update cancelled."
				return
			if update_service.launch_installer():
				get_tree().quit())''')
replace("scripts/main.gd", 'download_button.visible = not url.is_empty()', '''download_button.visible = not url.is_empty()
		download_button.disabled = update_service.downloading or update_service.busy
		download_button.text = "Download update" if update_service.installer_path.is_empty() else "Install update and restart"''')
replace("scripts/main.gd", 'tick.timeout.connect(func(): game.finish_projects(Time.get_unix_time_from_system()); refresh())', '''tick.timeout.connect(func():
		game.finish_projects(Time.get_unix_time_from_system())
		refresh()
		if Time.get_ticks_msec() - last_save >= 5000:
			last_save = Time.get_ticks_msec()
			Saves.save_campaign(game))''')
p=Path("scripts/main.gd")
p.write_text(p.read_text() + '''
func _notification(what):
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED) and game != null:
		Saves.save_campaign(game)
''')
p=Path("tests/test_development.gd")
s=p.read_text()
s=s.replace('func _initialize():','const Saves = preload("res://scripts/save_service.gd")\nfunc _initialize():')
s=s.replace('\tprint("PASS: local development, disruption and repair")','''	var path = "user://ci-save-test-" + str(Time.get_ticks_usec()) + ".save"
	game.day = 7
	assert(Saves.save_campaign(game, path))
	var copy = Campaign.new(data,0)
	assert(Saves.restore_campaign(copy, path))
	assert(copy.day == 7)
	assert(copy.output_level(s,"Gold mine") == 1.0)
	assert(copy.units == game.units)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: local development, disruption and repair")
	print("PASS: local save and restore")''')
p.write_text(s)
print("Prepared version 0.15.1 with release updates and local campaign saves.")
