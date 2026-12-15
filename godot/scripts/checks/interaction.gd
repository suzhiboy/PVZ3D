extends RefCounted

## Exercise the actual player camera, inventory and simulation with --test=interaction.
var checks := 0
var failures := 0


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)


func run(game) -> void:
	if not App.transient_profile:
		push_error("Interaction checks require a temporary profile")
		game.get_tree().quit(1)
		return
	seed(71)
	game._start_level("front-1", ["sunflower", "peashooter", "imitater"])
	var m: Match = game.match_ref
	_planting(m)
	_pickups(m)
	_combat(m)
	game._start_level("back-1", ["lilypad", "pumpkin", "imitater"])
	_water(game.match_ref)
	_combat(game.match_ref)
	print("[interaction] checks=", checks, " failures=", failures)
	game.get_tree().quit(1 if failures else 0)


func _planting(m: Match) -> void:
	_check(m.hint_text().contains("1-3"), "The hint must reflect the active belt size")
	Input.action_press("grid")
	m._update_aim()
	_check(m._grid.visible and m.selected.is_empty(), "Grid inspection should not select a packet")
	Input.action_release("grid")
	m._update_aim()
	_check(not m._grid.visible, "Grid stayed open after releasing Tab")
	m.select_seed("imitater")
	_check(m.selected.is_empty() and m.hint_text().contains("复制"), "Missing imitater source feedback")
	m.sun = 75
	m.select_seed("peashooter")
	_check(m.selected.is_empty() and m.hint_text().contains("25 阳光"), "Show the exact missing sunlight")
	m.select_seed("sunflower")
	var first := Vector2i(1, 2)
	var second := Vector2i(3, 2)
	m.player.camera.look_at(m.cell_center(first))
	m._update_aim()
	_check(m._aim == first and m._aim_ok and m._ghost.visible, "Missing initial valid placement preview")
	m.player.camera.look_at(m.cell_center(second))
	var used: Array[int] = []
	m.seed_used.connect(func(slot: int): used.append(slot))
	_check(m.plant_here() and m.plants.has(second) and not m.plants.has(first), "Click used the previous frame's cell")
	_check(m.selected.is_empty() and m._ghost == null and not m._highlight.visible, "Stale preview after planting")
	_check(not m.plant_here() and m.sun == 25 and used == [0], "Duplicate debit or missed seed event")
	_check(m.hint_text().contains("300 / 300"), "Show the plant the shovel will remove")
	m.select_seed("sunflower")
	_check(m.hint_text().contains("7 秒"), "Missing cooldown time")
	m.update(0.1)
	m.select_seed("imitater")
	_check(m.hint_text().contains("25 阳光"), "Imitater must quote the source cost")
	m.sun = 100
	m.select_seed("imitater")
	_check(not m.plant_here() and m.selected == "imitater" and m.sun == 100, "Invalid planting must retain the packet and sun")
	m.player.camera.look_at(m.cell_center(first))
	_check(m.plant_here() and used == [0, 2] and m.sun == 50, "Imitater must resolve the copied packet independently")
	m.player.camera.look_at(m.cell_center(second))
	_check(m.dig_here(m.aim_cell()) and m.plants.has(first) and not m.plants.has(second), "Shovel used stale aim")


func _pickups(m: Match) -> void:
	m.player.spawn(Vector3.ZERO, 0.0)
	var eye := m.player.camera.global_position
	m.spawn_sun(eye + Vector3(1.2, 0, -3), false, 15)
	m.spawn_sun(eye + Vector3(0, 0, -8), false, 25)
	m.spawn_coin(eye)
	m.coins[0].global_position = eye + Vector3(0, 0, -6)
	_check(m.hint_text().contains("金币") and not m.hint_text(false).contains("金币"), "Context prompts must outrank pickup hints")
	_check(m.collect_nearby() and m.coins[0].collected and m.stat_coins == 1, "Ignored the nearer coin directly under the reticle")
	_check(m.hint_text().contains("25 阳光") and m.collect_nearby() and m.suns[1].collected, "Side pickup stole the aimed sun")
	_check(m.collect_nearby() and m.stat_sun == 40 and not m.collect_nearby(), "A collected orb was awarded twice")
	m.spawn_sun(eye + Vector3(0, 0, -9.1), false)
	m.spawn_sun(eye + Vector3(0, 0, 4), false)
	m.spawn_sun(eye + Vector3(0, 0, -3), false)
	m.suns[-1].expired = true
	_check(not m.collect_nearby(), "Collected an expired, distant, or behind-camera orb")


func _water(m: Match) -> void:
	m.sun = 500
	var cell := Vector2i(3, 2)
	m.player.camera.look_at(m.cell_center(cell))
	m.select_seed("lilypad")
	_check(m.plant_here() and m.pads.has(cell), "Reversed pool aim missed a lily pad")
	m.select_seed("imitater")
	m.player.camera.look_at(m.cell_center(Vector2i(3, 0)))
	m._update_aim()
	_check(not m._aim_ok and m.hint_text().contains("水面"), "Imitater missed copied terrain requirements")
	m.player.camera.look_at(m.cell_center(cell))
	m.select_seed("pumpkin")
	m._update_aim()
	_check(not m._aim_ok and m.hint_text().contains("陆生植物"), "Pumpkin on a bare pad needs an inner plant")
	m.select_seed("pumpkin")
	_check(m.selected.is_empty() and not m._highlight.visible, "Reselecting a packet must cancel it")


func _enemy(m: Match, col: int, row: int, dx := 0.0) -> ZombieUnit:
	m.spawn_zombie("bucket", row)
	var z: ZombieUnit = m.zombies[-1]
	z.body_x = Data.col_x(m.yard, col) - dx * m.dir
	z.position.x = z.body_x
	return z


func _combat(m: Match) -> void:
	m.sun = 5000
	var far := _enemy(m, 5, 0)
	var close := _enemy(m, 4, 0)
	var origin := m.cell_center(Vector2i(1, 0))
	for col in [2, 3]:
		m.cooldowns.erase("torchwood")
		m.plant_at(Vector2i(col, 0), "torchwood")
	m.fire_pea(origin, 0, 25.0, true, 0.1)
	m._update_peas(0.05)
	_check(not m.peas[0].visible and close.armor == close.max_armor, "A delayed shot moved too early")
	m._update_peas(0.8)
	_check(close.armor == close.max_armor - 50 and close.frozen == 0 and far.armor == far.max_armor,
		"Sweep missed a torch or chose the wrong enemy")
	m.fire_pea(origin, 0, 25.0, false, 0.0, 3.0)
	m._update_peas(1.0)
	_check(close.armor == close.max_armor - 50 and m.peas[-1].dead, "Limited shot exceeded its range")
	m.fire_pea(origin, 0, 25.0, false, 0.0, 4.5)
	m._update_peas(1.0)
	_check(close.armor == close.max_armor - 100, "Last segment at maximum range was discarded")
	var edge := _enemy(m, 8, 1, 0.78)
	m.fire_pea(m.cell_center(Vector2i(8, 1)) + Vector3.LEFT * m.dir * 0.42, 1, 25.0, false, 0.0)
	m._update_peas(0.15)
	_check(edge.armor == edge.max_armor - 25, "Outer column shot vanished at the muzzle")
	var defender := Vector2i(3, 4)
	m.plant_at(defender, "tallnut")
	m.plant_at(defender, "pumpkin")
	var z := _enemy(m, 3, 4)
	for facing in [m.dir, -m.dir]:
		z.dir = facing
		for gap in [-0.1, -0.04, 0.3, 0.79, 0.82]:
			z.position.x = m.cell_center(defender).x - gap * facing
			var expected: PlantUnit = m.shells[defender] if gap >= -0.05 and gap <= 0.8 else null
			_check(m.plant_in_front(z) == expected, "Wrong bite reach for direction %s at %s" % [facing, gap])
	_check(m.vault_blocked(m.shells[defender]), "Pumpkin concealed a vault blocker")
	m.mowers[0].launch()
	m._update_mowers(1.4)
	_check(close.dying > 0 and far.dying > 0 and edge.dying == 0, "Mower skipped a target or hit the adjacent row")
	m._cleanup()
