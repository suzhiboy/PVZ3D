extends RefCounted

## Integration checks for menu transitions, saves and multi-step combat rules.
## Run with --test=regression. Use explicit failures even in exported builds.
var failures := 0
var checks := 0


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _press(game, code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	game.get_viewport().push_input(key)
	key.pressed = false
	game.get_viewport().push_input(key)


func run(game) -> void:
	if not App.transient_profile:
		push_error("Regression run requires a temporary profile")
		game.get_tree().quit(1)
		return
	seed(42)
	game._open_menu()
	ZombieUnit.warm_hd_scene()
	game._choose_level("front-1")
	var deadline := Time.get_ticks_msec() + 5000
	while game.preview._model.hd_anim == null and Time.get_ticks_msec() < deadline:
		# A headless fixed-fps run can otherwise exhaust its frame guard before I/O finishes.
		OS.delay_msec(4)
		await game.get_tree().process_frame
	_check(game.preview._model.hd_anim != null and game.preview._stage.get_child_count() == 1, "background model load failed")
	_press(game, KEY_ESCAPE)
	await game.get_tree().process_frame
	game._open_store()
	_press(game, KEY_ESCAPE)
	_check(not game.store.root.visible and game.tomb.is_open(), "Esc did not close store")
	App.save["coins"] = 200
	game._open_store()
	game.store._rows["purse"]["buy"].pressed.emit()
	game.store.close()
	_check(App.wallet() == 0 and App.upgrade_level("purse") == 1, "purchase failed")
	_check(game.menu.cards.all(func(card): return not card.is_visible_in_tree()), "old level cards reappeared")
	game._choose_level("endless")
	var preview = game.preview
	_check(preview._viewport.find_world_3d() != game.get_viewport().find_world_3d(), "preview world shared")
	_check(not preview._meta_label.text.contains("章") and not preview._zombie_kinds.has("flag"), "wrong endless metadata")
	preview._zombies_button.pressed.emit()
	_check(preview._list.get_child(1).has_focus() and preview._model_kind == "cone", "roster has no keyboard focus")
	for kind in preview._zombie_kinds:
		preview._select_zombie(kind)
		_check(preview._stage.get_child_count() == 1 and not preview._ability.text.is_empty(), "bad preview " + kind)
	preview._plants_button.pressed.emit()
	_check(preview._stage.get_child_count() == 0 and not preview._viewport.render_target_update_mode, "hidden stage still live")
	var original: Array = game.chooser.picks.duplicate()
	_press(game, KEY_SPACE)
	_check(game.chooser.picks.size() == original.size() - 1, "keyboard could not remove first pick")
	var draft: Array = game.chooser.picks.duplicate()
	_press(game, KEY_ESCAPE)
	_check(game.mode == "preview" and preview._model_kind == "gargantuar", "preview selection lost")
	preview._plants_button.pressed.emit()
	_check(game.chooser.picks == draft and App.picks_for("endless").is_empty(), "draft changed the save or was discarded")
	_press(game, KEY_ESCAPE)
	_press(game, KEY_ESCAPE)
	_check(game.mode == "menu" and game.tomb.is_open(), "Esc did not return to tomb")
	game._choose_level("front-1")
	preview._plants_button.pressed.emit()
	_press(game, KEY_ENTER)
	_check(game.mode == "playing", "Enter must start the selected level")
	game._pause()
	_check(not game.player.can_process() and not game.match_ref.can_process(), "world is running while paused")
	game.hud.restart_pressed.emit()
	_check(not game.hud._pause.is_visible_in_tree() and game.mode == "playing", "restart left pause panel open")
	game._pause()
	game.hud.menu_pressed.emit()
	game._choose_level("front-1")
	preview._plants_button.pressed.emit()
	game.chooser._confirm()
	_check(not game.hud._pause.is_visible_in_tree() and not game.get_tree().paused, "menu left pause panel open")
	await game.get_tree().process_frame
	var m: Match = game.match_ref
	m.spawn_coin(Vector3.ZERO, 3)
	for coin in m.coins:
		m._collect_coin(coin)
	m.state = "won"
	m.state_changed.emit("won")
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	_check(game.hud._coin.shown == 3 and App.wallet() == 3, "double-counted wallet")
	game.hud.next_pressed.emit()
	_check(not game.hud.visible and game.match_ref == null and game.mode == "preview", "old match remains in preview")
	preview._plants_button.pressed.emit()
	game.chooser._confirm()
	m = game.match_ref
	m.spawn_coin(Vector3.ZERO)
	m._collect_coin(m.coins[0])
	_check(m.stat_coins == 2 and game.hud._coin.shown == 5, "purse remainder lost between matches")
	_check_combat(m)
	_check_orbs(m)
	_check_mowers(m)
	print("[regression] checks=", checks, " failures=", failures)
	game.get_tree().quit(1 if failures else 0)


func _check_combat(m: Match) -> void:
	m.sun = 9000
	var cell := Vector2i(3, 1)
	m.plant_at(cell, "chomper")
	m.spawn_zombie("balloon", 1)
	var air: ZombieUnit = m.zombies[-1]
	air.body_x = m.cell_center(cell).x + 0.5
	air.global_position.x = air.body_x
	m.plants[cell].tick(0.1, m)
	_check(air.dying == 0 and m.plants[cell].chewing == 0, "chomper reached a balloon")
	for kind in ["bucket", "football", "newspaper", "screendoor"]:
		m.spawn_zombie(kind, 2)
		var z: ZombieUnit = m.zombies[-1]
		z.body_x = 0.0
		z.global_position.x = 0.0
		m.fume_cone(Vector3(-1, 0, 0), 2, 4.0, 25.0)
		m._on_lob_landed(z.global_position, 2, 20.0, "kernelpult", false)
		if kind == "screendoor":
			_check(z.hp == z.max_hp - 45 and z.armor == z.max_armor, "screen door was not bypassed")
		else:
			_check(z.hp == z.max_hp and z.armor == z.max_armor - 45, "ignored armor on " + kind)
		z.start_dying(true)
	m.spawn_zombie("dancer", 3)
	_check(App.seen("dancer") and not App.seen("backup"), "hidden backup counted in almanac")


func _check_orbs(m: Match) -> void:
	m.spawn_coin(Vector3(0, 1, 0))
	var coin: CoinOrb = m.coins[-1]
	coin.advance(0.016, coin.global_position + Vector3(1.95, 0, 0))
	m.spawn_sun(Vector3(0, 9, 0), false)
	var sun: SunOrb = m.suns[-1]
	var far_away := Vector3(24, 1, 0)
	for i in range(1800):
		coin.advance(1.0 / 60, far_away)
		sun.advance(1.0 / 60, far_away, true)
	_check(coin.landed and coin.expired and not coin.collected, "abandoned coin did not expire")
	_check(sun.landed and sun.expired and not sun.collected, "simulated sun did not expire")


func _check_mowers(m: Match) -> void:
	m.spares_left = 1
	m.spawn_zombie("basic", 0)
	m.breach(m.zombies[-1])
	m._update_mowers(2.0)
	_check(m._mower_for(0) == null, "spent mower still selected")
	for i in range(2):
		m.spawn_zombie("basic", 0)
		var z: ZombieUnit = m.zombies[-1]
		z.body_x = m.goal_x + 0.001
		z.global_position.x = z.body_x
	m.update(1.0 / 60)
	_check(m.state == "playing" and m.spares_left == 0 and m.mowers_used == 2, "double breach wasted spare")
	m._update_mowers(2.0)
	m.spawn_zombie("basic", 0)
	var attacker: ZombieUnit = m.zombies[-1]
	attacker.body_x = m.goal_x + 0.001
	attacker.global_position.x = attacker.body_x
	var balance := m.stat_coins
	m.spawn_coin(m.player.global_position)
	m.update(1.0 / 60.0)
	_check(m.state == "lost" and m.breach_lane == 0, "unprotected lane should lose")
	_check(m.stat_coins == balance, "pickup processed after defeat was already banked")
