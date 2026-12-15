extends RefCounted

## Run with --test=loadout. Exercise the visible bank through the viewport,
## including the handoff from a saved deck to an edited deck in a real match.
var checks := 0
var failures := 0
var chooser: SeedChooser


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _press(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	chooser.get_viewport().push_input(key)
	key.pressed = false
	chooser.get_viewport().push_input(key)


func _click(control: Control) -> void:
	var click := InputEventMouseButton.new()
	click.position = control.get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	chooser.get_viewport().push_input(click, true)
	click.pressed = false
	chooser.get_viewport().push_input(click, true)


func run(game) -> void:
	if not App.transient_profile:
		push_error("Loadout checks require a temporary profile")
		game.get_tree().quit(1)
		return
	seed(74)
	chooser = game.chooser
	game._open_menu()
	game._choose_level("front-1")
	game.preview._plants_button.pressed.emit()
	await game.get_tree().process_frame
	_check(chooser._filter_index == SeedChooser.FILTERS.find("本关推荐"), "First visit needs a short list")
	_check(chooser.picks == Data.level("front-1").seeds, "First hand should be ready to play")
	_click(chooser._boxes[4])
	_check(chooser._filter_index == 0, "Empty slot should open all plants")
	_press(KEY_SPACE)
	var edited := chooser.picks.duplicate()
	_check(edited.size() == 5, "Plus action did not focus an available card")
	_press(KEY_ESCAPE)
	_check(game.mode == "preview", "Escape should return to the preview")
	game.preview._plants_button.pressed.emit()
	_check(chooser.picks == edited and App.picks_for("front-1").is_empty(), "Draft lost or saved during preview")
	chooser._reset_default()
	_check(chooser.picks == Data.level("front-1").seeds, "Restore tutorial defaults")
	_press(KEY_ESCAPE)
	_press(KEY_ESCAPE)
	await game.get_tree().process_frame
	game._choose_level("back-1")
	game.preview._plants_button.pressed.emit()
	await game.get_tree().process_frame
	_check(chooser._tiles[0].has_focus(), "Missing initial focus")
	var covered := {}
	for index in range(1, SeedChooser.FILTERS.size()):
		_press(KEY_E)
		_check(chooser._filter_index == index and chooser._first_match.has_focus(), "Filter navigation")
		for tile in chooser._tiles:
			if not tile.visible:
				continue
			_check(tile.get_rect().end.y < chooser._start.position.y, "Card overlaps footer " + tile.kind)
			if index > 1:
				covered[tile.kind] = true
	_check(covered.size() == Data.PLANTS.size(), "Every card needs at least one role")
	_press(KEY_E)
	_check(chooser._tiles.all(func(t): return t.visible), "Filter did not wrap to full bank")
	_press(KEY_Q)
	_check(chooser._filter_index == SeedChooser.FILTERS.size() - 1, "Reverse category cycling")
	_click(chooser._filter_buttons[SeedChooser.FILTERS.find("对空")])
	_check(chooser._first_match.kind == "blover", "Mouse category selection")
	var original := chooser.picks.duplicate()
	_press(KEY_RIGHT)
	_press(KEY_SPACE)
	_check(chooser._pending == "cactus" and chooser.picks == original and chooser._start.disabled, "Full hand should wait for a slot")
	_press(KEY_ESCAPE)
	_check(game.mode == "chooser" and chooser.picks == original and not chooser._start.disabled, "Swap cancel changed hand or left screen")
	_press(KEY_SPACE)
	_press(KEY_3)
	_check(chooser.picks[2] == "cactus" and chooser._advice.text.contains("睡莲"), "Numbered swap or missing pad warning")
	_check(App.picks_for("back-1").is_empty(), "Unconfirmed swap wrote progress")
	_click(chooser._tiles[Data.SEED_ORDER.find("cattail")])
	_click(chooser._boxes[1])
	_check(chooser.picks[1] == "cattail" and chooser.picks.size() == original.size(), "Mouse swap")
	chooser._reset_default()
	_check(chooser.picks == original and chooser._first_match.has_focus(), "Reset did not restore level recipe and keyboard control")
	chooser._on_tile_tapped("blover")
	_check(chooser._advice.text.contains("气球"), "Missing air warning")
	chooser._boxes[chooser.picks.size() - 1].grab_focus()
	for i in chooser.picks.size():
		_press(KEY_SPACE)
	_check(chooser.picks.is_empty() and chooser._start.disabled and chooser._first_match.has_focus(), "Removing the last slot lost focus")
	_press(KEY_ENTER)
	_check(game.mode == "chooser" and chooser.picks.is_empty(), "Enter with empty hand")
	for level in Data.LEVELS + [Data.ENDLESS]:
		chooser.open(level.id)
		_check(chooser.picks == level.seeds and chooser._advice.text.contains("开局阳光"), "Invalid recommended deck " + level.id)
		for i in 10:
			chooser._randomise()
			var unique := {}
			for packet in chooser.picks:
				unique[packet] = true
			_check(unique.size() == level.slots and chooser.picks.size() == level.slots, "Random size " + level.id)
			_check(chooser._advice.text.contains("开局阳光") and chooser.picks.any(func(k): return k in SeedChooser.OPENERS), "Unplayable random hand " + level.id)
	_check(chooser._first_match.has_focus(), "Random deck lost keyboard control")
	App.set_picks("front-1", ["wallnut"])
	chooser.open("front-1")
	_check(chooser.picks == ["wallnut"] and not chooser._start.disabled and chooser._filter_index == 0, "Saved single packet hand")
	chooser._on_tile_tapped("lilypad")
	_check(chooser._advice.text.contains("前院"), "Dry level advice")
	chooser._on_tile_tapped("lilypad")
	_press(KEY_ENTER)
	_check(game.mode == "playing" and game.match_ref.seeds == ["wallnut"], "A warning blocked custom play")
	print("[loadout] checks=", checks, " failures=", failures)
	game.get_tree().quit(1 if failures else 0)
