extends RefCounted

## Exercise the real storage code on disposable files. The App autoload stays
## transient throughout, including when this check runs without APPDATA isolation.
class TestProfile extends "res://scripts/app.gd":
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_load_save()


var checks := 0
var failures := 0
var path := ""


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _open(game) -> TestProfile:
	var profile := TestProfile.new()
	profile._profile_path = path
	game.add_child(profile)
	return profile


func _write(file_path: String, content: String) -> void:
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	file.store_string(content)
	file.close()


func run(game) -> void:
	if not App.transient_profile:
		push_error("Profile tests require a temporary profile")
		game.get_tree().quit(1)
		return
	path = "user://profile-check-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	var backup := path + ".bak"
	var profile := _open(game)
	_check(profile.profile_notice.is_empty() and not FileAccess.file_exists(path), "New game incorrectly reported save corruption")
	profile.add_coins(12, 3)
	_check(FileAccess.file_exists(path) and FileAccess.file_exists(backup), "First save should create a backup")
	profile.add_coins(8, 1)
	profile.free()
	profile = _open(game)
	_check(profile.wallet() == 20 and profile.save.purse_quarters == 1, "Latest progress not saved")
	var old_backup := FileAccess.get_file_as_string(backup)
	profile.free()
	# A truncated file can be syntactically valid, so checking parse alone is insufficient.
	_write(path, FileAccess.get_file_as_string(path).get_slice("[settings]", 0))
	profile = _open(game)
	_check(profile.wallet() == 12 and profile.save.purse_quarters == 3 and profile.profile_notice.contains("备份"), "Damaged primary did not fall back to the previous save")
	profile.add_coins(2, 0)
	profile.free()
	_check(FileAccess.get_file_as_string(backup) == old_backup, "Broken primary overwrote a valid backup")
	profile = _open(game)
	_check(profile.wallet() == 14 and profile.profile_notice.is_empty(), "Recovered profile did not resume normal saving")
	profile.free()
	DirAccess.remove_absolute(path)
	profile = _open(game)
	_check(profile.wallet() == 12 and profile.profile_notice.contains("备份"), "Missing primary ignored the available backup")
	profile.free()
	_check(FileAccess.file_exists(path), "Recovered progress not flushed on exit")

	var legacy := ConfigFile.new()
	legacy.set_value("save", "coins", 700)
	legacy.set_value("save", "stars", {"front-1": 2, "front-2": 8, "front-3": -1, "front-4": []})
	legacy.set_value("save", "best", {"front-1": 115.4, "front-2": [], "bad": -20, "not_finite": INF})
	legacy.set_value("save", "upgrades", {"sun_bank": 2, "shovel": 19, "purse": -5, "spare_mower": "bad"})
	legacy.set_value("save", "picks", {"front-1": ["wallnut", 3, "wallnut", "missing", "sunflower"]})
	legacy.set_value("save", "seen", ["basic", "basic", "backup", "missing", "peashooter"])
	legacy.set_value("settings", "shake", false)
	legacy.set_value("settings", "music", -2.0)
	legacy.set_value("settings", "volume", INF)
	legacy.set_value("settings", "fov", 999.0)
	legacy.save(path)
	profile = _open(game)
	_check(profile.wallet() == 700 and profile.save.purse_quarters == 0 and profile.profile_notice.is_empty(), "Legacy profile no longer loads")
	_check(profile.stars_for("front-1") == 2 and profile.stars_for("front-2") == 3 and profile.stars_for("front-3") == 0 and profile.stars_for("front-4") == 0, "Bad stars")
	_check(profile.save.best == {"front-1": 115.4}, "Non-numeric or infinite records accepted")
	_check(profile.starting_sun_bonus() == 50 and profile.shovel_refund() == 0.5 and profile.spare_mowers() == 0 and profile.upgrade_cost("purse") == 200, "Out-of-range upgrade effects")
	_check(profile.picks_for("front-1") == ["wallnut", "sunflower"] and profile.seen_count() == 2, "Stale cards or species survived migration")
	_check(not profile.settings.shake and profile.settings.music == 0 and profile.settings.volume == 0.7 and profile.settings.fov == 95, "Invalid settings were not normalized")
	profile.settings.fov = 73.0
	profile.queue_settings_save()
	profile.free()
	profile = _open(game)
	_check(profile.settings.fov == 73 and profile.wallet() == 700, "Exiting before the debounce timer dropped a change")
	profile.settings.fov = 82.0
	profile.queue_settings_save()
	game.get_tree().paused = true
	await game.get_tree().create_timer(0.4).timeout
	game.get_tree().paused = false
	_check(not profile._save_pending and profile._read_profile(path).get_value("settings", "fov") == 82.0, "Paused game did not save settings")
	var prior := FileAccess.get_file_as_string(path)
	var prior_backup := FileAccess.get_file_as_string(backup)
	# A directory at the staging path reliably blocks writes even for elevated users.
	_check(DirAccess.make_dir_absolute(path + ".tmp") == OK, "Could not set up a blocked staging file")
	profile.add_coins(5)
	_check(profile._save_pending and profile.profile_notice == App.PROFILE_WRITE_ERROR, "Write failure went unnoticed")
	_check(FileAccess.get_file_as_string(path) == prior and FileAccess.get_file_as_string(backup) == prior_backup, "Write failure damaged existing progress")
	DirAccess.remove_absolute(path + ".tmp")
	profile.persist()
	_check(profile.profile_notice.is_empty() and not profile._save_pending and profile._read_profile(path).get_value("save", "coins") == 705, "Retry after a write failure lost progress")
	profile.free()

	_write(path, "[save]\ncoins=\"bad\"\n")
	_write(backup, "[unrelated]\nvalue=42\n")
	var broken := FileAccess.get_file_as_string(path)
	var broken_backup := FileAccess.get_file_as_string(backup)
	profile = _open(game)
	_check(profile._read_only and not profile.profile_notice.is_empty(), "No notice when neither file is usable")
	profile.add_coins(80)
	profile.queue_settings_save()
	profile.free()
	_check(FileAccess.get_file_as_string(path) == broken and FileAccess.get_file_as_string(backup) == broken_backup, "Damaged files were replaced by blank progress")
	for suffix in ["", ".bak", ".tmp", ".bak.tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	print("[profile] checks=", checks, " failures=", failures)
	game.get_tree().quit(1 if failures > 0 else 0)
