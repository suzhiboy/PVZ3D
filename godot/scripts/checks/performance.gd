extends RefCounted

## Real-time render benchmark. Counts submitted primitives including other scene geometry.
static func run(game) -> void:
	seed(1337)
	var begin := Time.get_ticks_usec()
	ZombieUnit.warm_hd_scene()
	var request_ms := (Time.get_ticks_usec() - begin) / 1000.0
	game._start_level("front-1")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var m: Match = game.match_ref
	m.spawn_queue = [{"t": 9999.0, "kind": "basic", "lane": 0, "wave": 0}]
	var tree: SceneTree = game.get_tree()
	while ZombieUnit.hd_loading():
		await tree.process_frame
	print("[performance] request_ms=%.2f ready_by_ms=%.2f" % [request_ms, (Time.get_ticks_usec() - begin) / 1000.0])
	for count in [0, 1, 10, 20]:
		var start := Time.get_ticks_usec()
		for index in range(m.zombies.size(), count):
			m.spawn_zombie("basic", index % 5)
			var z: ZombieUnit = m.zombies[-1]
			z.body_x = -0.5 + floorf(index / 5.0) * 1.9
			z.global_position.x = z.body_x
			z.speed = 0.0
			if z.hd_anim == null:
				push_error("HD model missing")
				tree.quit(1)
				return
		var setup_ms := (Time.get_ticks_usec() - start) / 1000.0
		for i in range(30):
			await tree.process_frame
		var times: Array[float] = []
		for i in range(120):
			var before := Time.get_ticks_usec()
			await tree.process_frame
			times.append((Time.get_ticks_usec() - before) / 1000.0)
		times.sort()
		print("[performance] count=%d setup_ms=%.2f median_ms=%.2f p95_ms=%.2f primitives=%d calls=%d" % [
			count, setup_ms, times[60], times[113], Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	tree.quit()
