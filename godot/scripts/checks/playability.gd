extends RefCounted

## Combined settings, camera, controls, accelerated waiting and result lifecycle.
var count := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(label)


func _wheel(game, button: MouseButton) -> void:
	var input := InputEventMouseButton.new()
	input.button_index = button
	input.pressed = true
	game._unhandled_input(input)


func run(game) -> void:
	if not App.transient_profile:
		game.get_tree().quit(2)
		return
	var hud: Hud = game.hud
	var tree: SceneTree = game.get_tree()
	game._open_menu()
	App.profile_notice = "保存测试"
	_check(game._notice.visible and game._notice.text == App.profile_notice, "No profile warning")
	App.profile_notice = ""
	_check(not game._notice.visible, "Profile warning did not clear")
	game._on_menu_settings()
	var prefs = game.menu._preferences
	prefs.fields.fov.value = 76
	prefs.fields.steady.button_pressed = true
	prefs.fields.lightweight.button_pressed = true
	_check(prefs.fields.shake.disabled, "Steady mode must override shake")
	_check(not game.world.get_node("WorldEnvironment").environment.ssao_enabled, "Lightweight menu still uses SSAO")
	game.menu._back.pressed.emit()
	game._start_level("front-1", ["sunflower", "repeater", "peashooter"])
	var m: Match = game.match_ref
	var p: PlayerController = game.player
	_check(p.camera.fov == 76 and game.get_viewport().msaa_3d == Viewport.MSAA_DISABLED, "Preferences lost on start")
	for i in 26:
		await tree.physics_frame
	_check(m.aim_cell().x >= 0 and not m.is_water_cell(m.aim_cell()), "Opening camera misses front lawn")
	_check(hud._hint.text.contains("向日葵"), "First action unclear")
	game._cycle_seed(1)
	_check(m.selected == "sunflower", "Wheel did not select first available card")
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_wheel(game, MOUSE_BUTTON_WHEEL_DOWN)
	else:
		game._cycle_seed(1)
	_check(m.selected == "peashooter", "Wheel tried to buy an unaffordable card")
	game._pause()
	var now := m.time
	_check(hud._preferences.fields.fov.value == 76 and hud._resume_btn.has_focus(), "Pause panel out of sync")
	hud._preferences.fields.music.value = 0.25
	hud._preferences.fields.lightweight.button_pressed = false
	_check(game.world.get_node("WorldEnvironment").environment.ssao_enabled and App.settings.music == 0.25, "Pause controls did not apply")
	await tree.process_frame
	await tree.process_frame
	_check(now == m.time, "Pause advanced the simulation")
	game._resume()
	_check(m.selected == "peashooter" and is_instance_valid(m._ghost), "Resume discarded the packet")
	game._cycle_seed(-1)
	_check(m.selected == "sunflower" and m.plant_here(), "Could not plant at spawn")
	m.shove()
	p.play_trowel(false)
	hud._process(0.1)
	_check(hud._reticle.recovery > 0 and p._shake == 0.0, "Missing recovery or unexpected camera shake")
	for i in 26:
		await tree.physics_frame
	_check(is_zero_approx(p._dig) and is_zero_approx(p._swing) and is_equal_approx(p._view.rotation.x, deg_to_rad(-8)), "Interrupted hand animation stuck")
	_check(p.camera.position == Vector3.UP * p.EYE and p.camera.fov == 76, "Unsteady camera")
	game._pause()
	var restart: Button = hud._resume_btn.get_parent().get_child(hud._resume_btn.get_index() + 1)
	restart.pressed.emit()
	_check(game.mode == "paused" and hud._confirm == restart, "Restart discarded progress on one click")
	game._resume()
	_check(hud._confirm == null, "Confirmation survived resume")
	now = m.time
	m.advance_frame(0.05, true)
	_check(is_equal_approx(m.time, now + 0.15), "No accelerated waiting")
	var first: Dictionary = m.spawn_queue[0]
	m.time = first.t - 3.02
	m.advance_frame(0.03, true)
	_check(is_equal_approx(m.time, first.t - 2.99), "Skipped the last three seconds")
	hud._lanes.scan(m, p.position)
	_check(hud._lanes._incoming == 1 << int(first.lane), "Spawn preview on incorrect lane")
	m.time = first.t
	m.advance_frame(0.02, true)
	_check(m.zombies.size() == 1 and not m.can_hurry() and is_equal_approx(m.time, first.t + 0.02), "Time still accelerated in combat")
	Input.action_press("grid")
	hud._process(0.1)
	_check(hud._condition.visible and hud._hint.text.contains("限时"), "Missing condition overlay")
	Input.action_release("grid")
	m.spawn_sun(p.position, false)
	m._collect(m.suns[-1])
	_check(hud._deltas[0].visible and hud._deltas[0].text == "+25", "No sun feedback")
	m.spawn_coin(p.position)
	m._collect_coin(m.coins[-1])
	_check(hud._deltas[1].visible and hud._deltas[1].text == "+1", "No coin feedback")
	m.time = m.level.par + 0.2
	m.state = "won"
	m.state_changed.emit("won")
	m.state_changed.emit("won")
	_check(game.mode == "end" and App.wallet() == 1, "Result banked more than once")
	_check(App.stars_for("front-1") == 2 and hud._end_stars[2].text == "☆", "Incorrect time star")
	_check(hud._end_note.text.contains(hud._end_metrics[0].text) and hud._next_btn.has_focus(), "Inconsistent best time or lost focus")
	_check(not hud._condition.visible and not hud._deltas[1].visible, "Old HUD over result")
	hud.reselect_pressed.emit()
	_check(game.mode == "chooser" and game.chooser.level_id == "front-1" and game.match_ref == null, "Reselect left stale match")
	game._start_level("back-1")
	m = game.match_ref
	_check(m.aim_cell().x >= 0 and not m.is_water_cell(m.aim_cell()), "Opening camera misses poolside lawn")
	m.breach_lane = 0
	m.state = "lost"
	m.state_changed.emit("lost")
	_check(hud._end_title.text.contains("6 路") and not hud._end_goals.visible, "Pool report used world lane order")
	game._start_level("endless")
	m = game.match_ref
	m.endless_wave = 7
	m.state = "lost"
	m.state_changed.emit("lost")
	_check(App.endless_best() == 7 and hud._end_title.text.contains("7 波") and hud._retry_btn.has_focus(), "Endless result incorrect")
	game._open_menu()
	game._on_menu_settings()
	_check(prefs.fields.music.value == 0.25 and not prefs.fields.lightweight.button_pressed, "Stale menu values after pause")
	await tree.process_frame
	print("[playability] checks=%d failures=%d" % [count, failures])
	tree.quit(1 if failures else 0)
