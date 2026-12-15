extends RefCounted

## Deterministic campaign smoke test. A stationary player takes one action per
## half second. Uses normal sun, reach, slots and cooldowns, with no upgrades.
## Pass --default to measure the recommended decks, --level=front-1 for one yard.
## Does not simulate human aim, movement, or menu navigation.
const TICKS := 60
const DECK := ["sunflower", "laserbean", "scaredyshroom", "sunshroom", "jalapeno"]

var m: Match
var player: PlayerController
var pool := false
var defaults := false


func run(game) -> void:
	if not App.transient_profile:
		push_error("Campaign probe needs a temporary profile")
		game.get_tree().quit(2)
		return
	var options := {}
	for arg in OS.get_cmdline_user_args():
		options[arg.trim_prefix("--").get_slice("=", 0)] = arg.get_slice("=", 1)
	defaults = options.has("default")
	var tested := 0
	var passed := 0
	var wins := 0
	for level in Data.LEVELS:
		if options.has("level") and level.id != options.level:
			continue
		tested += 1
		seed(int(options.get("seed", 1337)))
		pool = level.yard == "back"
		player = PlayerController.new()
		game.add_child(player)
		player.spawn(Vector3(-22.25, 0.0, 2.6) if pool else Vector3(-5.6, 0.0, -0.10), 0.0)
		m = Match.new()
		game.add_child(m)
		var deck := DECK + ["cattail", "seashroom"] if pool else DECK
		m.setup(level, player, null, Callable(), [] if defaults else deck)
		for tick in range(TICKS * 420):
			if tick % (TICKS >> 1) == 0:
				_action()
			m.update(1.0 / TICKS)
			if m.state != "playing":
				break
		if m.state == "won":
			wins += 1
			if m.mowers_used == 0 and m.time <= level.par:
				passed += 1
		print("[campaign_probe] %s %s time=%.1f/%d mowers=%d planted=%d earned=%d sun=%d" % [
			level.id, m.state, m.time, level.par, m.mowers_used, m.stat_plants, m.stat_sun, m.sun])
		m.queue_free()
		player.queue_free()
		await game.get_tree().process_frame
	if tested == 0:
		push_error("No matching campaign level")
	print("[campaign_probe] won=%d/%d three_stars=%d/%d" % [wins, tested, passed, tested])
	game.get_tree().quit(0 if tested > 0 and wins == tested and (defaults or passed == tested) else 1)


func _plant(col: int, row: int, kind: String) -> bool:
	if kind not in m.seeds:
		return false
	var cell := Vector2i(col, row)
	if not m.can_plant(cell, kind):
		return false
	player.camera.look_at(m.cell_center(cell))
	return m.aim_cell() == cell and m.plant_at(cell, kind)


func _action() -> void:
	for sun in m.suns:
		var offset: Vector3 = sun.position - player.camera.global_position
		if sun.position.y > 2.4 or offset.length() > 9.0 or absf(offset.normalized().y) >= sin(1.45):
			continue
		player.camera.look_at(sun.position)
		if m.collect_nearby():
			return
	# Respond to the heaviest lane first, then build up the empty ones.
	var dry := [1, 4, 0, 5] if pool else [1, 3, 0, 4, 2]
	var lanes := []
	var enemies := {}
	for z in m.zombies:
		if z.dead or z.dying > 0 or z.charmed:
			continue
		if not enemies.has(z.lane):
			enemies[z.lane] = 0
			lanes.append(z.lane)
		enemies[z.lane] += z.hp + z.armor
	lanes.sort_custom(func(a, b): return enemies[a] > enemies[b])
	for r in dry:
		if r not in lanes:
			lanes.append(r)
	if defaults and "blover" in m.seeds:
		for z in m.zombies:
			if z.flying > 0 and z.dying <= 0 and (z.body_x - m.goal_x) * -m.dir < 11:
				for r in dry:
					if _plant(8, r, "blover"): return
	if enemies.get(lanes[0], 0) > 1100:
		for c in range(7, 4, -1):
			if _plant(c, lanes[0], "jalapeno"): return
	if defaults:
		for z in m.zombies:
			if z.dead or z.dying > 0 or z.charmed or z.flying > 0: continue
			var col := Data.col_at(m.yard, z.body_x)
			if col < 0 or col > 8: continue
			var r: int = z.lane
			if enemies[r] >= 800 and _plant(col, r, "cherrybomb"): return
			if col > 4 and enemies[r] >= 600 and _plant(col, r, "doomshroom"): return
			if col <= 6 and _plant(col - 1, r, "squash"): return
			if col <= 5 and (_plant(col - 1, r, "wallnut") or _plant(col - 1, r, "tallnut")): return
	if defaults and "repeater" in m.seeds:
		for r in lanes:
			if enemies.has(r) and not m.plants.has(Vector2i(2, r)):
				if _plant(2, r, "peashooter"): return
				if _plant(7, r, "wallnut"): return
	if pool and m.time > 12.0:
		for r in [2, 3]:
			if _plant(6, r, "seashroom"): return
	if m.time < 88.0:
		for r in dry:
			if _plant(0, r, "sunflower") or _plant(1, r, "sunshroom"): return
		if defaults:
			for r in dry:
				if _plant(1, r, "sunflower"): return
	if defaults:
		_default_defense(lanes, dry, enemies)
		return
	if pool and m.time > 28.0:
		for r in [2, 3]:
			if _plant(0, r, "cattail"): return
	for r in lanes:
		if r in dry and _plant(2, r, "scaredyshroom"): return
	for c in range(3, 8):
		for r in lanes:
			if r not in dry: continue
			if _plant(c, r, "laserbean"): return
	if pool:
		for c in range(1, 5):
			for r in [2, 3]:
				if _plant(c, r, "cattail"): return


func _default_defense(lanes: Array, dry: Array, enemies: Dictionary) -> void:
	if "puffshroom" in m.seeds:
		for c in [7, 6, 5, 4]:
			for r in lanes:
				if _plant(c, r, "puffshroom"): return
	if pool:
		for c in [2, 3, 4, 5, 6]:
			for r in lanes:
				if r in dry: continue
				if _plant(c, r, "lilypad"): return
				if c == 2 and (_plant(c, r, "peashooter") or _plant(c, r, "splitpea")): return
	for r in lanes:
		if not enemies.has(r): continue
		if _plant(2, r, "peashooter") or _plant(2, r, "splitpea"): return
	if pool and m.time > 60.0:
		for c in range(2, 5):
			for r in [1, 4]:
				if _plant(c, r, "threepeater"): return
	if "fumeshroom" in m.seeds:
		for c in [3, 2]:
			for r in lanes:
				if _plant(c, r, "fumeshroom"): return
	var order := ["laserbean", "repeater", "melonpult", "threepeater", "snowpea",
		"peashooter", "splitpea", "snapdragon", "magnetshroom"]
	for c in range(3, 8):
		for r in lanes:
			for kind in order:
				if _plant(c, r, kind): return
