extends RefCounted

## Exercise the actual seed bank, catalog, actor rigs and combat paths without
## touching the player's progress. Run with --test=roster.
var checks := 0
var failures := 0
var m: Match


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)


func run(game) -> void:
	if not App.transient_profile:
		push_error("Roster checks require a temporary profile")
		game.get_tree().quit(1)
		return
	seed(57)
	game._open_menu()
	game.chooser.open("front-1")
	var bank: SeedChooser = game.chooser
	_check(bank._tiles.size() == Data.PLANTS.size(), "Seed bank size")
	for k in Data.PLANTS:
		var index := Data.SEED_ORDER.find(k)
		_check(index >= 0 and bank._tiles[index].kind == k and bank._tiles[index].icon.model != null, "Missing packet " + k)
	bank.close()
	game._open_almanac()
	var book: AlmanacScreen = game.almanac
	for tab in ["plants", "zombies"]:
		book._switch(tab)
		var kinds := book.kinds_in_tab()
		_check(kinds.size() == book._grid.get_child_count(), "Missing almanac entries on " + tab)
		for i in range(kinds.size()):
			var button := book._grid.get_child(i) as Button
			button.pressed.emit()
			var expected: String = kinds[i]
			_check(book.selected == expected and book._icon.kind == expected and button.button_pressed and Art.model_aabb(book._icon.model).has_volume(), "Preview " + expected)
	book.close()
	await game.get_tree().process_frame
	game._start_level("front-1", ["imitater", "twinsunflower"])
	m = game.match_ref
	m.sun = 50000
	_economy()
	_projectiles()
	_status_effects()
	_traps()
	_bowling()
	_attackers()
	game._start_level("back-1")
	m = game.match_ref
	m.sun = 50000
	_water()
	game._start_level("endless")
	m = game.match_ref
	_wave_timing()
	print("[roster] checks=", checks, " failures=", failures)
	game.get_tree().quit(1 if failures else 0)


func _plant(kind: String, col: int, row: int) -> PlantUnit:
	var cell := Vector2i(col, row)
	m.cooldowns.erase(kind)
	_check(m.plant_at(cell, kind), "Plant %s at %s" % [kind, cell])
	return m.plants.get(cell, m.pads.get(cell))


func _spawn(kind: String, col: int, row: int, offset := 0.0) -> ZombieUnit:
	m.spawn_zombie(kind, row)
	var z: ZombieUnit = m.zombies[-1]
	z.body_x = Data.col_x(m.yard, col) - m.dir * offset
	z.position.x = z.body_x
	z.position.z = Data.row_z(m.yard, row)
	return z


func _fire(p: PlantUnit) -> void:
	p.timer = 0.0
	p.tick(0.04, m)
	if not p.dead:
		m._specials.plant_tick(m, p, 0.04)


func _clear() -> void:
	# Isolate targeting cases, leaving the same real yard and player in place.
	for group in [m.zombies, m.peas, m.lobs, m.suns, m.coins]:
		for unit in group:
			if is_instance_valid(unit): unit.queue_free()
		group.clear()
	for layer in [m.plants, m.shells, m.pads]:
		for actor in layer.values(): actor.queue_free()
		layer.clear()
	m.cooldowns.clear()


func _economy() -> void:
	var cell := Vector2i(4, 1)
	_check(not m.can_plant(cell, "imitater"), "Copy without source")
	var twin := _plant("twinsunflower", 2, 1)
	var before := m.sun
	_check(m.seed_slots()[0].cost == 150 and m.plant_at(cell, "imitater"), "Copy target and cost")
	_check(m.sun == before - 150 and m.plants[cell].kind == twin.kind and App.seen("imitater"), "Copy payment and catalog")
	_check(m.cooldowns["imitater"] > m.cooldowns[twin.kind] and not m.can_plant(Vector2i.ZERO, "imitater"), "Copy cooldown")
	_fire(twin)
	_check(m.suns.size() == 2, "Double harvest")
	var bean := _plant("coffeebean", 1, 1)
	bean.age = 0.9
	m.update(0.01)
	_check(bean.dead and twin.has_meta("boost_until") and not m.plants[cell].has_meta("boost_until"), "Coffee radius")
	var old := twin.timer
	m.update(0.1)
	_check(old - twin.timer > 0.15, "Coffee must accelerate production")
	_fire(_plant("marigold", 1, 0))
	_check(m.coins.size() == 1, "Marigold coin")
	_fire(_plant("goldmagnet", 1, 2))
	_check(m.stat_coins == 1 and m.coins[0].collected, "Magnet collection")
	_plant("flowerpot", 0, 2)
	_plant("peashooter", 0, 2)
	_check(m.pads.size() == 1, "Flowerpot base lost")
	_clear()


func _projectiles() -> void:
	_spawn("cone", 6, 0)
	_spawn("cone", 0, 0)
	_fire(_plant("splitpea", 3, 0))
	_check(m.peas.size() == 3 and m.peas[0].dir == -m.dir and m.peas[1].dir == m.dir and m.peas[2].delay > 0, "Split shot directions")
	_fire(_plant("gatlingpea", 1, 0))
	_check(m.peas.size() == 7 and m.peas[-1].delay > m.peas[-2].delay, "Four-shot volley")
	_clear()
	var torch := _plant("torchwood", 3, 0)
	for cold in [true, false]:
		m.fire_pea(torch.position, 0, 25, cold, 0)
	m._update_peas(0.02)
	m._update_peas(0.02)
	_check(not m.peas[0].freeze and m.peas[0].damage == 25 and m.peas[1].damage == 50, "Torchwood must affect each pea once")
	var door := _spawn("screendoor", 5, 1)
	var other := _spawn("cone", 5, 2)
	_fire(_plant("cabbagepult", 1, 1))
	m._update_lobs(1.2)
	_check(door.hp == door.max_hp - 50 and door.armor == door.max_armor, "Cabbage bypass")
	_fire(_plant("wintermelon", 2, 1))
	m._update_lobs(1.2)
	_check(door.frozen > 0 and other.frozen > 0 and other.hp == other.max_hp - 40, "Winter melon splash")
	var remote := _spawn("cone", 1, 4)
	_fire(_plant("cobcannon", 0, 4))
	m._update_lobs(1.2)
	_check(door.dying > 0 and other.dying > 0 and remote.hp == remote.max_hp, "Cannon must prefer the cluster")
	_clear()
	var close := _spawn("cone", 4, 2)
	var behind := _spawn("cone", 2, 2)
	var shroom := _plant("scaredyshroom", 3, 2)
	_fire(shroom)
	_check(m.peas.is_empty() and shroom.rig.head.scale.y < 1.0, "Scaredy must hide")
	_fire(_plant("gloomshroom", 3, 3))
	_check(close.hp < close.max_hp and behind.hp < behind.max_hp, "Gloom radius")
	_fire(_plant("starfruit", 3, 1))
	_check(close.hp == close.max_hp - 100 and behind.hp == behind.max_hp - 100, "Star sectors")
	var air := _spawn("balloon", 6, 2)
	_fire(_plant("cactus", 1, 2))
	_check(air.flying == 0 and air.dps > 0, "Cactus priority")
	_clear()
	var edge := _spawn("cone", 4, 1, 0.74)
	var center := _spawn("basic", 4, 1)
	m._on_lob_landed(center.position, 1, 20.0, "kernelpult", true)
	_check(center.stun > 0.0 and edge.hp == edge.max_hp, "Butter hit a bystander before the landing point")
	var door_guard := _spawn("screendoor", 5, 3)
	door_guard.damage(door_guard.max_hp * 0.6, false, true)
	_check(not door_guard._gear_lost and door_guard.strip_metal(), "Bypassing a shield removed its visual and blocked magnetism")
	_clear()
	var flame := _plant("snapdragon", 2, 2)
	var before := m.get_child_count()
	_fire(flame)
	_check(m.get_child_count() == before, "Idle plant spawned flame effects with no target")
	var adjacent := _spawn("basic", 3, 1)
	_fire(flame)
	_check(adjacent.hp == adjacent.max_hp - flame.def.flame and m.get_child_count() > before + 1, "Adjacent lane flame missing")
	m._burst(Vector3.ZERO, Color("#ffab54"), 7, 1.8, 0.06)
	var effect := m.get_child(-1) as GPUParticles3D
	m._burst(Vector3.ONE, Color("#ffab54"), 12, 1.8, 0.06)
	var other_effect := m.get_child(-1) as GPUParticles3D
	_check(effect.draw_pass_1 == other_effect.draw_pass_1 and effect.process_material == other_effect.process_material
		and effect.amount == 7 and other_effect.amount == 12, "Identical hit effects should share immutable resources")
	_clear()


func _status_effects() -> void:
	var plant := _plant("hypnoshroom", 2, 2)
	plant.tick(0.01, m)
	plant.hp = 1.0
	var neighbor := _spawn("basic", 2, 2, 0.1)
	var eater := _spawn("cone", 2, 2, 0.64)
	eater.tick(0.1, m)
	_check(plant.dead and eater.charmed and not neighbor.charmed, "Charm must follow the final bite")
	_clear()
	plant = _plant("hypnoshroom", 2, 2)
	plant.tick(0.01, m)
	var giant := _spawn("gargantuar", 2, 2, 0.4)
	giant.tick(0.48, m)
	_check(plant.dead and not giant.charmed, "Smashing a mushroom counted as eating it")
	giant.chill(5.0)
	giant.shove(0.62)
	_check(giant.stun >= 5.0, "Shove shortened a longer stun")
	giant.butter(4.5)
	_check(giant.freezing(), "Butter cleared an active chill")
	_clear()


func _wave_timing() -> void:
	m.time = m.next_wave_t * 0.5
	_check(is_equal_approx(m.progress(), 0.5), "First countdown disagrees with the progress bar")
	seed(83)
	m.endless_wave = 59
	m.time = m.next_wave_t
	m._endless_step()
	m.time = m.next_wave_t
	# Keep only outstanding spawns to model two overlapping late waves.
	m.spawn_queue = m.spawn_queue.filter(func(s): return s.t > m.time)
	var remaining := m.spawn_queue.size()
	m._endless_step()
	var ordered := true
	for i in range(1, m.spawn_queue.size()):
		if m.spawn_queue[i - 1].t > m.spawn_queue[i].t:
			ordered = false
	_check(remaining > 0 and ordered, "Overlapping waves blocked scheduled arrivals")
	m.time += 0.16
	m._spawn_waves()
	_check(not m.zombies.is_empty() and m.spawn_queue[0].t > m.time, "Due arrivals stalled behind a later wave")
	var costs := {}
	for entry in Data.ENDLESS_ROSTER:
		costs[entry.kind] = entry.cost
	for wave in range(14, 18):
		for trial in 12:
			m.endless_wave = wave - 1
			m.spawn_queue.clear()
			m._spawn_endless_wave()
			var budget := 2.5 + wave * 1.15 + pow(wave, 1.32) * 0.25
			var giants := 0
			for arrival in m.spawn_queue:
				budget -= costs[arrival.kind]
				if arrival.kind == "gargantuar": giants += 1
			_check(giants <= 1 and budget <= 0.601, "Charged for a skipped spawn in wave %d" % wave)


func _traps() -> void:
	var ice := _spawn("zomboni", 5, 0)
	m._specials.zombie_tick(m, ice, 0.01)
	var cell := Vector2i(5, 0)
	_check(m.craters.has(cell) and not m.can_plant(cell, "wallnut"), "Ice should block placement")
	var sled := _spawn("bobsled", 5, 0)
	m._specials.zombie_tick(m, sled, 0.01)
	_check(sled.speed > sled.def.speed, "Sled acceleration on ice")
	var cleaner := _plant("gravebuster", 5, 0)
	cleaner.age = 1.7
	m.update(0.01)
	_check(cleaner.dead and not m.craters.has(cell) and m.can_plant(cell, "wallnut"), "Ice removal")
	for kind in ["spikerock", "spikeweed"]:
		var row := 1 if kind == "spikerock" else 2
		var trap := _plant(kind, 4, row)
		var car := _spawn("zomboni", 4, row)
		_check(m.plant_in_front(car) == null, "Should not eat " + kind)
		_fire(trap)
		_check(car.dying > 0 and trap.dead == (kind == "spikeweed"), "Tire puncture " + kind)
	_clear()


func _attackers() -> void:
	var rear := _plant("sunflower", 1, 1)
	var guard := _plant("umbrellaleaf", 2, 0)
	var cat := _spawn("catapult", 7, 1)
	m._specials.zombie_tick(m, cat, 0.1)
	m._specials.zombie_tick(m, _spawn("bungee", 2, 1), 1.9)
	_check(not rear.dead and rear.hp == rear.max_hp, "Umbrella shield")
	guard.die()
	m._specials.zombie_tick(m, cat, 3.2)
	_check(rear.hp == rear.max_hp - 105, "Basketball")
	m._specials.zombie_tick(m, _spawn("bungee", 6, 1), 1.9)
	_check(rear.dead, "Unshielded bungee")
	var wall := _plant("tallnut", 3, 3)
	var pogo := _spawn("pogo", 3, 3, 0.4)
	m._specials.zombie_tick(m, pogo, 0.01)
	_check(pogo.eating and pogo.vault_left == 99, "Pogo must stop at tall nut")
	var ladder := _spawn("ladder", 3, 3, 0.4)
	m._specials.zombie_tick(m, ladder, 0.01)
	_check(wall.has_meta("ladder") and m.plant_in_front(pogo) == null, "Ladder crossing")
	_plant("garlic", 2, 2)
	var eater := _spawn("cone", 2, 2, 0.4)
	m._specials.zombie_tick(m, eater, 0.05)
	_check(eater.lane == 3 and not eater.eating, "Garlic redirection")
	var box := _spawn("jackbox", 2, 2, 0.3)
	m._specials.zombie_tick(m, box, 0.05)
	_check(box.dying > 0 and m.plants[Vector2i(2, 2)].dead, "Jackbox explosion")
	_clear()
	for kind in ["pogo", "digger", "ladder", "jackbox"]:
		var metal := _spawn(kind, 6, 3)
		_check(metal.strip_metal() and metal.armor == 0 and not metal.submerged and metal.vault_left == 0 and not metal.strip_metal(), "Metal removal " + kind)
	var digger := _spawn("digger", 0, 1)
	m._specials.zombie_tick(m, digger, 1.1)
	_check(digger.retreating and not digger.submerged and digger.dir == -m.dir, "Digger turn")
	var yeti := _spawn("yeti", 6, 1)
	m._specials.zombie_tick(m, yeti, 13.1)
	_check(yeti.retreating and yeti.dir == -m.dir, "Yeti retreat")
	var giant := _spawn("gargantuar", 7, 2)
	giant.hp = 1000
	var count := m.zombies.size()
	for i in 2: m._specials.zombie_tick(m, giant, 0.1)
	_check(m.zombies.size() == count + 1 and m.zombies[-1].kind == "imp" and m.zombies[-1].body_x < giant.body_x, "Single imp throw")
	var boss := _spawn("dr", 7, 2)
	m._specials.zombie_tick(m, boss, 5.1)
	_check(m.zombies[-2].kind == "imp" and m.zombies[-1].kind == "cone", "Boss reinforcements")


func _water() -> void:
	for k in ["seashroom", "cattail", "tanglekelp"]:
		_check(not m.can_plant(Vector2i.ZERO, k) and m.can_plant(Vector2i(2, 2), k), "Aquatic placement " + k)
	_check(not m.can_plant(Vector2i(2, 2), "flowerpot"), "No pots in water")
	var diver := _spawn("snorkel", 4, 2)
	m._specials.zombie_tick(m, diver, 0.1)
	_check(m._specials.hidden_from_peas(m, diver), "Snorkel should submerge")
	_plant("plantern", 4, 1)
	_check(not m._specials.hidden_from_peas(m, diver), "Lamp must reveal snorkel")
	_fire(_plant("seashroom", 3, 2))
	_check(m.peas.size() == 1 and m.peas[0].dir == -m.dir, "Sea shroom reversed yard direction")
	var duck := _spawn("ducky", 3, 3)
	_fire(_plant("tanglekelp", 3, 3))
	_check(duck.dying > 0 and m.plants[Vector2i(3, 3)].dead, "Kelp grab")
	var air := _spawn("balloon", 6, 5)
	_fire(_plant("cattail", 1, 2))
	_check(air.flying == 0 and air.hp < air.max_hp, "Cattail cross-lane priority")
	var dolphin := _spawn("dolphin", 1, 2, 0.47)
	m._specials.zombie_tick(m, dolphin, 0.04)
	_check(dolphin.vault_left == 0 and not dolphin.eating, "Dolphin vault")



func _bowling() -> void:
	for kind in ["boomwallnut", "hugewallnut"]:
		var close := _spawn("cone",3,1)
		var far := _spawn("cone",6,1)
		_check(m.plant_at(Vector2i(1,1),kind),"Place " + kind)
		for i in range(180):
			m._specials.roll(m,0.02)
		_check(m.rolling_nuts.is_empty() and close.dying > 0.0, "Roll " + kind)
		_check((far.dying > 0.0) == (kind == "hugewallnut"), "Rolling range " + kind)
		_clear()
