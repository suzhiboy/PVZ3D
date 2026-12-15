extends RefCounted

## Route real events through the viewport, including the 3D menu's physics ray.
var checks := 0
var failures := 0


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _press(game, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	for down in [true, false]:
		event.pressed = down
		game.get_viewport().push_input(event)


func _click(game, point: Vector2, code := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = code
	event.position = point
	for down in [true, false]:
		event.pressed = down
		game.get_viewport().push_input(event, true)


func run(game) -> void:
	if not App.transient_profile:
		push_error("Navigation checks require a temporary profile")
		game.get_tree().quit(1)
		return
	game._open_menu()
	var menu = game.tomb
	var preview = game.preview
	await game.get_tree().physics_frame
	await game.get_tree().process_frame
	_check(menu._hover.get("id") == "front-1", "Fresh menu lacks initial focus")
	_press(game, KEY_DOWN)
	_press(game, KEY_ENTER)
	_check(game.mode == "menu" and menu._goal_label.mesh.text.contains("清晨"), "Locked level skipped the prerequisite")
	_press(game, KEY_RIGHT)
	_check(menu._page == 1 and menu._hover.get("id") == "back-2", "Lost row when changing pages")
	_press(game, KEY_RIGHT)
	_press(game, KEY_RIGHT)
	_check(menu._page == 2 and not menu._page_next.body.visible, "Next page should stop on the last chapter")
	_click(game, Vector2.ZERO, MOUSE_BUTTON_WHEEL_UP)
	_check(menu._page == 1, "Mouse wheel could not turn the page")
	_press(game, KEY_LEFT)
	_press(game, KEY_UP)
	_press(game, KEY_ENTER)
	await game.get_tree().process_frame
	_check(game.mode == "preview" and preview._plants_button.has_focus(), "Enter should focus the primary preview action")
	_check(preview._brief.text.contains("150") and preview._wave_title.text.contains("10 只"), "Opening sun or wave count incorrect")
	_press(game, KEY_UP)
	_press(game, KEY_RIGHT)
	_check(preview._model_kind == "cone" and preview._wave_title.text.contains("4 只"), "Focus should immediately preview the new enemy and its count")
	_press(game, KEY_ENTER)
	_check(game.mode == "chooser", "Cannot proceed from the roster")
	_press(game, KEY_ESCAPE)
	_check(game.mode == "preview" and preview._model_kind == "cone", "Draft return lost the enemy selection")
	_press(game, KEY_ESCAPE)
	_check(game.mode == "menu" and menu._hover.get("id") == "front-1", "Menu focus lost on return")
	for i in 5:
		_press(game, KEY_DOWN)
	_check(menu._hover.get("id") == "almanac", "Invisible continue button received focus")
	_press(game, KEY_ENTER)
	await game.get_tree().process_frame
	var book: AlmanacScreen = game.almanac
	_check(book.root.visible and book._grid.get_child(0).has_focus(), "Almanac did not focus first entry")
	_press(game, KEY_END)
	_check(book.selected == Data.SEED_ORDER.back(), "Last plant inaccessible")
	_press(game, KEY_E)
	_press(game, KEY_END)
	_check(book.tab == "zombies" and book.selected == Data.zombie_kinds().back(), "Last zombie inaccessible")
	_press(game, KEY_Q)
	_check(book.tab == "plants" and book.selected == Data.SEED_ORDER.back(), "Almanac forgot selection after tab switch")
	_press(game, KEY_HOME)
	_press(game, KEY_RIGHT)
	_check(book.selected == Data.SEED_ORDER[1], "Almanac keyboard focus does not update details")
	_press(game, KEY_ESCAPE)
	_check(menu.is_open() and book._icon.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Almanac still live after exit")
	_press(game, KEY_RIGHT)
	_press(game, KEY_ENTER)
	var shop: StoreScreen = game.store
	_check(shop.root.visible and shop._back.has_focus() and shop._status.text.contains("120"), "Store should show the next affordable amount")
	_press(game, KEY_ESCAPE)
	App.save["coins"] = 200
	_press(game, KEY_ENTER)
	_press(game, KEY_DOWN)
	_check(shop._rows.sun_bank.buy.has_focus(), "First affordable upgrade not reachable")
	_press(game, KEY_DOWN)
	_check(shop._rows.shovel.buy.has_focus(), "Focus should skip unaffordable upgrades")
	_press(game, KEY_DOWN)
	_press(game, KEY_ENTER)
	_check(App.wallet() == 0 and App.upgrade_level("purse") == 1 and shop._back.has_focus(), "Purchase did not restore focus after reaching max level")
	_press(game, KEY_ESCAPE)
	_check(menu.is_open() and not shop._coin.is_processing(), "Coin viewport still active after closing store")
	_press(game, KEY_RIGHT)
	_press(game, KEY_ENTER)
	_press(game, KEY_DOWN)
	_check(game.menu._settings.visible and menu._hover.get("id") == "settings", "Settings leaked input to the tomb")
	_press(game, KEY_ESCAPE)
	_check(not game.menu._settings.visible, "Settings did not close")
	_press(game, KEY_UP)
	_press(game, KEY_ENTER)
	_check(game.mode == "preview" and preview.level_id == "endless" and not preview._wave_row.visible, "Endless mode showed scripted waves")
	await game.get_tree().process_frame
	var last: Button = preview._list.get_child(-1)
	_click(game, last.get_global_rect().get_center())
	_check(preview._model_kind == "gargantuar" and preview._wave_title.text.contains("14 波"), "Last enemy is unreachable or has wrong entry wave")
	_click(game, preview._plants_button.get_global_rect().get_center())
	_check(game.mode == "chooser", "Mouse could not enter the chooser")
	_press(game, KEY_ESCAPE)
	_press(game, KEY_ESCAPE)
	await game.get_tree().physics_frame
	_click(game, game.menu_cam.unproject_position(menu._levels[0].body.global_position))
	_check(game.mode == "preview" and preview.level_id == "front-1", "Raycast missed the first plaque")
	_press(game, KEY_ESCAPE)
	for i in 4:
		App.save["stars"][Data.LEVELS[i]["id"]] = 2
	menu.refresh()
	_press(game, KEY_RIGHT)
	_press(game, KEY_ENTER)
	_check(game.mode == "preview" and preview.level_id == "front-4", "Unlocked second chapter did not open")
	_press(game, KEY_ESCAPE)
	_check(menu._page == 1 and menu._hover.get("id") == "front-4", "Page lost on return from chapter two")
	print("[navigation] checks=", checks, " failures=", failures)
	game.get_tree().quit(1 if failures else 0)
