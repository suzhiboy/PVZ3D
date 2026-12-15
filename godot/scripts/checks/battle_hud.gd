extends RefCounted

## State-driven checks for mirrored yards, wave scheduling and packet updates.
var failures := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func run(game) -> void:
	var hud: Hud = game.hud
	var map := hud._lanes
	var wave := hud._wave
	game._start_level("front-1", ["sunflower", "peashooter"])
	var m: Match = game.match_ref
	hud._process(0.1)
	_check(map._lane_x(0) < map._lane_x(1), "front lane order")
	_check(map._depth(m.goal_x) > map._depth(m.yard.spawn_x), "front approach")
	_check(wave.seconds == ceili(float(m.spawn_queue[0].t)), "first spawn timing")
	_check(m.plant_at(Vector2i(0, 1), "sunflower"), "test planting")
	_check(hud._sun.shown == m.sun, "sun balance did not update on purchase")
	hud._process(0.01)
	var card: Hud.SeedCard = hud._cards[0]
	_check(not card.usable and card.cd_left > 0, "packet did not enter cooldown immediately")
	m.time += card.cd_left
	m.cooldowns.clear()
	hud._process(0.01)
	_check(card.usable and card.cd_left == 0, "packet did not recharge")
	m.select_seed("peashooter")
	hud._process(0.01)
	_check(hud._cards[1].is_selected, "selection missed between cooldown ticks")
	m.wave_index = 1
	m.spawn_queue = [{"wave": 0, "t": m.time + 0.4}, {"wave": 1, "t": m.time + 7.5}]
	wave.refresh(m)
	_check(wave.seconds == 8, "late spawn reported as a new wave")
	m.wave_index = m.level.waves.size()
	wave.refresh(m)
	_check(wave.seconds == -1, "final wave countdown still active")

	game._start_level("back-1")
	m = game.match_ref
	var z := ZombieUnit.new()
	m.add_child(z)
	z.lane = 4
	z.body_x = m.goal_x - m.dir * Data.TILE
	m.zombies.append(z)
	map.scan(m, game.player.global_position)
	_check(map._lane_x(0) > map._lane_x(1), "backyard lane order did not mirror")
	_check(map._depth(m.goal_x) > map._depth(m.yard.spawn_x), "pool approach")
	_check(is_equal_approx(map._cell_center(Vector2i(5, 4)).y, map._depth(Data.col_x(m.yard, 5))), "pool planting grid offset")
	_check(map._danger == 1 << 4 and map._enemies.size() == 1, "missing pool warning")
	z.retreating = true
	map.scan(m, game.player.global_position)
	_check(map._danger == 0, "retreat should cancel the warning")
	z.charmed = true
	var tint := map.scan(m, game.player.global_position)
	_check(map._enemies.is_empty() and tint == 0, "ally triggered danger")
	z.charmed = false
	z.dying = 0.2
	map.scan(m, game.player.global_position)
	_check(map._enemies.is_empty(), "death animation counted as an enemy")

	game._start_level("endless")
	m = game.match_ref
	m.time = 10.0
	m.next_wave_t = 12.75
	wave.refresh(m)
	_check(wave.seconds == 3 and wave.waves == 0, "endless countdown")
	await game.get_tree().process_frame
	print("[battle_hud] checks=%d failures=%d" % [checks, failures])
	game.get_tree().quit(1 if failures > 0 else 0)
