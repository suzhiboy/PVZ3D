class_name Match
extends Node3D

## The match simulation: lawn grid, planting, zombies, peas, sun, mowers, waves.

signal sun_changed(value: int)
signal coins_changed(balance: int)
signal wave_banner(text: String, big: bool)
signal state_changed(state: String)
signal seed_used(index: int)
signal spare_dropped(lane: int, left: int)

const SHOVE_COOLDOWN := 2.6

var level: Dictionary
var yard: Dictionary
var yard_name := "front"
var rows := 5
var cols := 9
var dir := -1.0
var goal_x := 0.0

var sun := 150
var selected := ""
var state := "playing"
var breach_lane := -1
var time := 0.0
var wave_index := 0
var wave_label := ""
## 无尽模式：波次由 `_endless_tick()` 现算，`level["waves"]` 是空的
var endless := false
var endless_wave := 0
var next_wave_t := 0.0
var wave_interval := 24.0

var plants: Dictionary = {}
var pads: Dictionary = {}
var shells: Dictionary = {}
var craters: Dictionary = {}
var _crater_nodes: Dictionary = {}
var lobs: Array = []
var escape_x := 0.0
var _summoning := false
var zombies: Array = []
var peas: Array = []
var suns: Array = []
var coins: Array = []
var mowers: Array = []

var cooldowns: Dictionary = {}
var spawn_queue: Array = []
var sky_timer := 6.0
var shove_cd := 0.0
var shove_kills := 0

var stat_kills := 0
var stat_sun := 0
var stat_coins := 0
var purse_quarters := 0
var stat_plants := 0
var mowers_used := 0
var spares_left := 0

var player: PlayerController
var world: WorldBuilder
var seeds: Array = []

var rolling_nuts: Array[PlantUnit] = []
var _previous_seed := ""
var _specials := preload("res://scripts/garden_rules.gd").new()
var _ghost: Node3D
var _ghost_kind := ""
var _highlight: MeshInstance3D
var _grid: MeshInstance3D
var _aim := Vector2i(-1, -1)
var _aim_ok := false
var _denied_seed := ""
var _denied_until := 0.0
var _shake_cb: Callable
var _burst_mesh: SphereMesh
var _burst_materials: Dictionary = {}


func setup(p_level: Dictionary, p_player: PlayerController, p_world: WorldBuilder,
		shake_cb: Callable = Callable(), p_seeds: Array = []) -> void:
	level = p_level
	seeds = _normalise_seeds(level, p_seeds)
	yard = Data.yard(str(level["yard"]))
	yard_name = str(yard["id"])
	rows = int(yard["rows"])
	cols = int(yard["cols"])
	dir = float(Data.zombie_dir(yard))
	goal_x = float(yard["goal_x"])
	escape_x = float(yard["x1"]) + 5.0 if dir < 0.0 else float(yard["x0"]) - 5.0
	purse_quarters = int(App.save.get("purse_quarters", 0))
	sun = int(level["sun"]) + App.starting_sun_bonus()
	player = p_player
	world = p_world
	_shake_cb = shake_cb

	endless = bool(level.get("endless", false))
	_build_mowers()
	_build_queue()
	_build_helpers()

	var water_rows: Array = yard["water_rows"]
	var pool := Rect2()
	if water_rows.size() > 0:
		var wz0: float = Data.row_z(yard, int(water_rows[0])) - Data.TILE * 0.5
		var wz1: float = Data.row_z(yard, int(water_rows[water_rows.size() - 1])) + Data.TILE * 0.5
		pool = Rect2(Vector2(float(yard["x0"]), wz0), Vector2(float(yard["x1"]) - float(yard["x0"]), wz1 - wz0))
	player.set_water_bounds(pool)

	sun_changed.emit(sun)


func _normalise_seeds(p_level: Dictionary, requested: Array) -> Array:
	var slot_cap := clampi(int(p_level.get("slots", 9)), 1, 9)
	var source: Array = requested if requested.size() > 0 else Array(p_level.get("seeds", []))
	var out: Array = []
	for kind in source:
		var key := str(kind)
		if Data.PLANTS.has(key) and not out.has(key) and out.size() < slot_cap:
			out.append(key)
	if out.is_empty():
		for kind in Array(p_level.get("seeds", [])):
			var key := str(kind)
			if Data.PLANTS.has(key) and not out.has(key) and out.size() < slot_cap:
				out.append(key)
	return out.slice(0, slot_cap)


# --- setup -----------------------------------------------------------------

func _build_mowers() -> void:
	for r in range(rows):
		var m := LawnMower.new()
		m.setup(r, Vector3(float(yard["mower_x"]), _mower_y(r), Data.row_z(yard, r)), -dir)
		add_child(m)
		mowers.append(m)
	# spare mowers bought in the store are held back, then spent on the first
	# lane that would otherwise be overrun
	spares_left = App.spare_mowers()


func _build_queue() -> void:
	if endless:
		# no scripted queue — waves are generated while the match runs
		spawn_queue = []
		next_wave_t = float(level.get("first_wave", 18.0))
		wave_interval = next_wave_t
		return
	var q: Array = []
	for wi in range(level["waves"].size()):
		var w: Dictionary = level["waves"][wi]
		var slot := 0
		for sp in w["spawns"]:
			var count := int(sp.get("count", 1))
			var gap := float(sp.get("gap", 2.5))
			for i in range(count):
				var lane := int(sp.get("lane", -1))
				if lane < 0:
					lane = randi() % rows
					slot += 1
				q.append({
					"t": float(w["at"]) + i * gap + (0.0 if sp.has("lane") else slot * 0.35),
					"kind": str(sp["kind"]),
					"lane": lane,
					"wave": wi,
				})
	q.sort_custom(func(a, b): return float(a["t"]) < float(b["t"]))
	spawn_queue = q


func _build_helpers() -> void:
	var hl_mat := ShaderMaterial.new()
	hl_mat.shader = preload("res://shaders/highlight.gdshader")
	_highlight = Art.quad(self, Vector2(Data.TILE * 0.94, Data.TILE * 0.94), hl_mat,
		Vector3(0, 0.055, 0), Vector3(-PI * 0.5, 0, 0))
	_highlight.visible = false

	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/grid.gdshader")
	gm.set_shader_parameter("grid_origin", Vector2(float(yard["x0"]), float(yard["z0"])))
	gm.set_shader_parameter("cell_size", Data.TILE)
	gm.set_shader_parameter("cell_count", Vector2(cols, rows))
	_grid = Art.quad(self, Vector2(cols * Data.TILE, rows * Data.TILE), gm,
		Vector3((float(yard["x0"]) + float(yard["x1"])) * 0.5, 0.045,
			(float(yard["z0"]) + float(yard["z1"])) * 0.5), Vector3(-PI * 0.5, 0, 0))
	_grid.visible = false


# --- aiming ----------------------------------------------------------------

func aim_cell() -> Vector2i:
	var cam := player.camera
	var origin := cam.global_position
	var forward := -cam.global_transform.basis.z
	if forward.y > -0.06:
		return Vector2i(-1, -1)
	var t := (0.02 - origin.y) / forward.y
	if t <= 0.0 or t > 18.0:
		return Vector2i(-1, -1)
	var p := origin + forward * t
	if not Data.inside(yard, p.x, p.z, -0.02):
		return Vector2i(-1, -1)
	var c := Data.col_at(yard, p.x)
	var r := Data.row_at(yard, p.z)
	if c < 0 or c >= cols or r < 0 or r >= rows:
		return Vector2i(-1, -1)
	return Vector2i(c, r)


func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(Data.col_x(yard, cell.x), 0.0, Data.row_z(yard, cell.y))


func is_water_cell(cell: Vector2i) -> bool:
	return Data.is_water(yard, cell.y)


func plant_y(cell: Vector2i) -> float:
	if not is_water_cell(cell):
		return Data.PLANT_Y + (0.337 if pads.has(cell) else 0.0)
	var base := float(Data.POOL["surface_y"])
	return base + (0.07 if pads.has(cell) else 0.02)


func can_plant(cell: Vector2i, kind: String) -> bool:
	return _plant_issue(cell, kind).is_empty()


## Keep the preview, click validation and HUD on the same placement rules.
func _seed_issue(packet: String) -> String:
	if not Data.PLANTS.has(packet):
		return "先选择植物"
	var kind := _previous_seed if packet == "imitater" else packet
	if kind.is_empty():
		return "先种下一株植物，模仿者才能复制"
	var cd := float(cooldowns.get(packet, 0.0))
	if cd > 0.01:
		return "%s还需冷却 %d 秒" % [Data.plant(packet).name, ceili(cd)]
	var missing := int(Data.plant(kind).cost) - sun
	if missing > 0:
		return "种%s还差 %d 阳光" % [Data.plant(kind).name, missing]
	return ""


func _plant_issue(cell: Vector2i, packet: String) -> String:
	var issue := _seed_issue(packet)
	if not issue.is_empty():
		return issue
	if cell.x < 0 or cell.x >= cols or cell.y < 0 or cell.y >= rows:
		return "看向草坪选一格"
	var kind := _previous_seed if packet == "imitater" else packet
	if craters.has(cell) and kind != "gravebuster":
		return "地面受阻，还剩 %d 秒 · 可用墓碑吞噬者清理" % ceili(craters[cell])
	if not craters.has(cell) and kind == "gravebuster":
		return "请对准弹坑或冰道"
	var def := Data.plant(kind)
	var water := is_water_cell(cell)
	if kind == "flowerpot":
		if water or pads.has(cell) or plants.has(cell) or shells.has(cell):
			return "花盆需要一格空地"
	elif bool(def.get("aquatic", false)) or bool(def.get("water", false)):
		if not water or pads.has(cell) or plants.has(cell) or shells.has(cell):
			return "%s需要一格空旷的水面" % def.name
	elif kind == "pumpkin":
		if shells.has(cell):
			return "这一格已经有南瓜头了"
		if water and (not pads.has(cell) or not plants.has(cell)):
			return "请先在睡莲上种一株陆生植物"
	elif plants.has(cell):
		return "这一格已经有植物了 · 按 Q 铲除"
	elif water and not pads.has(cell) and kind != "gravebuster":
		return "水面上需要先种睡莲"
	return ""


func select_seed(kind: String) -> void:
	if kind != "" and not seeds.has(kind):
		return
	_denied_seed = ""
	if kind == "" or selected == kind:
		selected = ""
		_clear_ghost()
		App.sfx("click", -6.0)
		return
	if not _seed_issue(kind).is_empty():
		_denied_seed = kind
		_denied_until = time + 1.5
		App.sfx("deny", -8.0)
		return
	selected = kind
	_make_ghost(kind)
	App.sfx("select", -6.0)


func _make_ghost(kind: String) -> void:
	_clear_ghost()
	if kind == "imitater" and _previous_seed != "":
		kind = _previous_seed
	var rig := Art.plant_model(kind)
	_ghost = rig.root
	_ghost_kind = kind
	_ghost.rotation.y = PlantUnit.visual_yaw(kind, -dir)
	for mi in rig.parts:
		if mi.material_override:
			var dup: Material = mi.material_override.duplicate()
			if dup is ShaderMaterial:
				(dup as ShaderMaterial).next_pass = null
				(dup as ShaderMaterial).shader = Art.TOON_ALPHA
				(dup as ShaderMaterial).set_shader_parameter("alpha", 0.55)
			mi.material_override = dup
	_ghost.scale = Vector3.ONE * PlantUnit.PLANT_SCALE
	_ghost.visible = false
	add_child(_ghost)


func _clear_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.hide()
		_ghost.queue_free()
	_ghost = null
	_ghost_kind = ""
	_aim_ok = false
	_highlight.hide()


# --- planting --------------------------------------------------------------

func plant_here() -> bool:
	if selected.is_empty():
		return false
	# A mouse motion and a click can both arrive between simulation steps.
	_aim = aim_cell()
	_denied_seed = ""
	if not plant_at(_aim, selected):
		return false
	var slot := seeds.find(selected)
	selected = ""
	_clear_ghost()
	seed_used.emit(slot)
	return true


func plant_at(cell: Vector2i, kind: String) -> bool:
	if not can_plant(cell, kind):
		App.sfx("deny", -8.0)
		return false
	var packet := kind
	if packet == "imitater":
		kind = _previous_seed
	else:
		_previous_seed = kind
	var def := Data.plant(kind)
	sun -= int(def["cost"])
	cooldowns[packet] = float(Data.plant(packet)["recharge"])
	stat_plants += 1
	sun_changed.emit(sun)

	var pos := cell_center(cell)
	pos.y = plant_y(cell)
	var unit := PlantUnit.new()
	unit.setup(kind, cell.x, cell.y, pos, -dir, is_water_cell(cell))
	add_child(unit)
	_specials.planted(self, unit, packet)
	if kind in ["boomwallnut", "hugewallnut"]:
		rolling_nuts.append(unit)
	elif kind == "pumpkin":
		shells[cell] = unit
	elif kind == "flowerpot" or bool(def.get("water", false)):
		pads[cell] = unit
	else:
		plants[cell] = unit

	_burst(pos + Vector3(0, 0.08, 0), Color("#7a5c3c"), 14, 2.2, 0.09)
	App.sfx_at("plant", pos, -3.0, randf_range(0.92, 1.06))
	player.play_trowel(false)
	App.mark_seen(kind)
	if kind == "cherrybomb" or kind == "jalapeno":
		App.sfx_at("groan3", pos, -10.0, 0.7)
	return true


func dig_here(cell: Vector2i = _aim) -> bool:
	if cell.x < 0:
		return false
	_aim = cell
	_denied_seed = ""
	for layer in [plants, shells, pads]:
		var p: PlantUnit = layer.get(cell)
		if not is_instance_valid(p) or p.dead:
			continue
		layer.erase(cell)
		_refund_shovel(p)
		p.die("dug")
		App.sfx_at("dig", p.global_position, -3.0)
		player.play_trowel(false)
		var tint := Color("#c98a44") if p.kind == "pumpkin" else Color("#8a6a44")
		_burst(p.global_position + Vector3(0, 0.2, 0), tint, 10, 1.8, 0.08)
		return true
	App.sfx("deny", -10.0)
	return false


func _refund_shovel(p: PlantUnit) -> void:
	var back := int(round(float(Data.plant(p.kind)["cost"]) * App.shovel_refund()))
	if back <= 0:
		return
	sun += back
	stat_sun += back
	sun_changed.emit(sun)


func _mower_y(lane: int) -> float:
	return float(Data.POOL["surface_y"]) + 0.08 if Data.is_water(yard, lane) else 0.02


## The HUD and E use the same cone. A direct aim wins over a nearer object
## at the edge, with distance breaking ties along a single line of sight.
func _pickup_target() -> Node3D:
	if suns.is_empty() and coins.is_empty():
		return null
	var eye := player.camera.global_position
	var forward := player.look_dir()
	var best: Node3D
	var alignment := 0.86
	var best_distance := INF
	for group in [suns, coins]:
		for orb in group:
			if not is_instance_valid(orb) or orb.collected or orb.expired:
				continue
			var offset: Vector3 = orb.global_position - eye
			var distance := offset.length()
			if distance <= 0.001 or distance > 9.0:
				continue
			var dot := offset.dot(forward) / distance
			if dot < 0.86 or (dot < alignment and not is_equal_approx(dot, alignment)):
				continue
			if is_equal_approx(dot, alignment) and distance >= best_distance:
				continue
			alignment = dot
			best_distance = distance
			best = orb
	return best


func collect_nearby() -> bool:
	var target := _pickup_target()
	if target is SunOrb:
		_collect(target)
	elif target is CoinOrb:
		_collect_coin(target)
	else:
		return false
	return true


func _collect(s: SunOrb) -> void:
	if s.collected:
		return
	s.collected = true
	sun += s.value
	stat_sun += s.value
	sun_changed.emit(sun)
	App.sfx("sun", -5.0, randf_range(0.96, 1.06))
	_burst(s.global_position, Color("#ffd94a"), 10, 1.8, 0.07)
	s.pop()


# --- combat ----------------------------------------------------------------

func lane_has_zombie(row: int, from_x: float, reach := 99.0, backward := false) -> bool:
	var attack := dir if backward else -dir
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed or z.flying > 0.0 or z.lane != row:
			continue
		var ahead: float = (z.global_position.x - from_x) * attack
		if ahead > -0.25 and ahead <= reach:
			return true
	return false


## Closest zombie ahead of `origin_x` in `lane`, ignoring charmed ones.
func frontmost_zombie(lane_i: int, origin_x: float, max_range := 99.0, hits_air := true) -> ZombieUnit:
	var attack := -dir
	var best: ZombieUnit = null
	var best_d := max_range
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed or z.lane != lane_i:
			continue
		if not hits_air and z.flying > 0.0:
			continue
		var ahead: float = (z.global_position.x - origin_x) * attack
		if ahead < -0.25:
			continue
		if ahead < best_d:
			best_d = ahead
			best = z
	return best


## A hostile zombie right next to a charmed one — used by hypno-shroom thralls.
func zombie_foe_near(z: ZombieUnit, radius: float) -> ZombieUnit:
	var best: ZombieUnit = null
	var best_d := radius
	for o in zombies:
		if o == z or not is_instance_valid(o) or o.dead or o.dying > 0.0 or o.charmed:
			continue
		if o.lane != z.lane or o.flying > 0.0:
			continue
		var d: float = absf(o.global_position.x - z.global_position.x)
		if d <= best_d:
			best_d = d
			best = o
	return best


func plant_in_front(z: ZombieUnit) -> PlantUnit:
	# The bite interval is narrower than Data.TILE. Its midpoint always lies
	# in the cell of the only plant center that can be in reach.
	const NEAR := -0.05
	const FAR := 0.8
	var x := z.global_position.x
	var cell := Vector2i(Data.col_at(yard, x + z.dir * (NEAR + FAR) * 0.5), z.lane)
	var target: PlantUnit = shells.get(cell)
	if not is_instance_valid(target) or target.dead:
		target = plants.get(cell, pads.get(cell))
	if not is_instance_valid(target) or target.dead or target.has_meta("ladder"):
		return null
	if target.kind in ["spikeweed", "spikerock"]:
		return null
	var ahead := (target.global_position.x - x) * z.dir
	return target if ahead >= NEAR and ahead <= FAR else null


func vault_blocked(target: PlantUnit) -> bool:
	if target == null:
		return false
	if target.kind == "tallnut":
		return true
	if target.kind == "pumpkin":
		var inner: PlantUnit = plants.get(Vector2i(target.col, target.row))
		return inner != null and is_instance_valid(inner) and not inner.dead and inner.kind == "tallnut"
	return false


func zombie_near(pos: Vector3, radius: float) -> ZombieUnit:
	var best: ZombieUnit = null
	var best_d := radius
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed:
			continue
		if z.flying > 0.0 or abs(z.global_position.z - pos.z) > 0.95:
			continue
		var d: float = abs(z.global_position.x - pos.x)
		if d <= best_d:
			best_d = d
			best = z
	return best


func zombies_in_radius(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed:
			continue
		if Vector2(z.global_position.x - pos.x, z.global_position.z - pos.z).length() <= radius:
			out.append(z)
	return out


func fire_pea(pos: Vector3, lane: int, dmg: float, freeze: bool, delay: float, dist := 99.0, backward := false) -> void:
	var p := PeaShot.new()
	p.setup(Vector3(pos.x, 0.86, Data.row_z(yard, lane)), lane, dmg, freeze, dir if backward else -dir, dist)
	add_child(p)
	p.delay = delay
	p.visible = delay <= 0.0
	peas.append(p)


# --- lobbed shots ----------------------------------------------------------

func lob_at(pos: Vector3, lane: int, target_x: float, dmg: float, kind: String, butter := false) -> void:
	var target := Vector3(target_x, 0.9, Data.row_z(yard, lane) + randf_range(-0.08, 0.08))
	var p := LobShot.new()
	p.setup(pos, lane, target, dmg, kind, butter)
	p.landed.connect(_on_lob_landed)
	add_child(p)
	lobs.append(p)


func _update_lobs(delta: float) -> void:
	var alive: Array = []
	for p in lobs:
		if not is_instance_valid(p):
			continue
		if p.done:
			continue
		p.advance(delta)
		alive.append(p)
	lobs = alive


func _on_lob_landed(pos: Vector3, lane: int, dmg: float, kind: String, butter: bool) -> void:
	if kind == "cobcannon":
		explode(pos, 2.65, dmg)
		return
	var tint := Color("#f6dd8a") if kind == "kernelpult" else Color("#7fc45a")
	_burst(pos, Color("#7adaff") if kind == "wintermelon" else tint, 12, 2.4, 0.08)
	App.sfx_at("hit", pos, -6.0, 0.8 if kind == "melonpult" else 1.2)
	# All lobbed attacks resolve at the landing point, regardless of spawn order.
	var direct: ZombieUnit
	var best := 0.8
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed or z.lane != lane:
			continue
		var d: float = absf(z.global_position.x - pos.x)
		if d <= best:
			best = d
			direct = z
	if direct != null:
		direct.damage(dmg, false, true)
		if butter:
			direct.butter(4.5)
			_burst(direct.global_position + Vector3(0, 1.1, 0), Color("#fff3b0"), 14, 2.2, 0.09)
			App.sfx_at("freeze", direct.global_position + Vector3(0, 1.1, 0), -8.0, 0.7)
	if kind in ["melonpult", "wintermelon"]:
		var def := Data.plant(kind)
		var radius := float(def.get("splash_radius", 1.5))
		var splash := float(def.get("splash", 40))
		if direct != null and kind == "wintermelon":
			direct.frozen = maxf(direct.frozen, def["freeze"])
		for z in zombies_in_radius(pos, radius):
			if z == direct:
				continue
			z.damage(splash)
			if kind == "wintermelon":
				z.frozen = maxf(z.frozen, def["freeze"])
		player.add_shake(0.12)


# --- mushroom tricks -------------------------------------------------------

## Radial spore burst. The damage resolves once per pulse.
func gloom_pulse(pos: Vector3, radius: float, damage: float) -> void:
	for z in zombies_in_radius(pos, radius):
		if z.flying <= 0.0:
			z.damage(damage, false, true)
	for i in range(8):
		var a := TAU * i / 8
		var mist := Art.puff(Color("#b489fb"))
		add_child(mist)
		mist.position = pos + Vector3.UP * 0.54
		mist.scale = Vector3.ONE * 0.22
		var t := mist.create_tween().set_parallel()
		t.tween_property(mist, "position", pos + Vector3(cos(a) * radius, 0.82, sin(a) * radius), 0.41)
		t.tween_property(mist, "scale", Vector3.ONE * 0.95, 0.24)
		t.tween_property(mist.get_child(0), "transparency", 1.0, 0.42)
		t.chain().tween_callback(mist.queue_free)


func fume_cone(pos: Vector3, lane: int, radius: float, damage: float) -> void:
	var attack := -dir
	var hit := 0
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed or z.flying > 0.0 or z.lane != lane:
			continue
		var ahead: float = (z.global_position.x - pos.x) * attack
		if ahead < 0.0 or ahead > radius:
			continue
		z.damage(damage, false, true)
		_burst(z.global_position + Vector3(0, 0.9, 0), Color("#b9a8d0"), 6, 1.4, 0.05)
		hit += 1
	# a puff drifting down the lane, so the hit reads on screen
	for i in range(3):
		var p := Art.puff(Color(0.78, 0.72, 0.88))
		var at := pos + Vector3(attack * (0.35 + i * radius * 0.34), 0.62 + i * 0.08, 0)
		p.position = at
		p.scale = Vector3.ONE * 0.35
		add_child(p)
		var tw := create_tween()
		tw.tween_property(p, "scale", Vector3.ONE * (1.05 + i * 0.15), 0.42)
		tw.parallel().tween_property(p, "scale", Vector3.ZERO, 0.5)
		tw.tween_callback(p.queue_free)
	if hit > 0:
		App.sfx_at("hit", pos, -14.0, 0.7)


## 火龙草：短距离扇形火焰，同时覆盖本行和相邻两行。
func flame_cone(pos: Vector3, lane: int, radius: float, damage: float) -> int:
	var attack := -dir
	var hit := 0
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed or z.flying > 0.0 or absi(z.lane - lane) > 1:
			continue
		var ahead: float = (z.global_position.x - pos.x) * attack
		if ahead < 0.0 or ahead > radius:
			continue
		z.damage(damage)
		_burst(z.global_position + Vector3(0, 0.85, 0), Color("#ffab54"), 7, 1.8, 0.06)
		hit += 1
	if hit == 0:
		return 0
	for rr in range(maxi(0, lane - 1), mini(rows, lane + 2)):
		var puff := Art.puff(Color(1.0, 0.45, 0.18, 0.82))
		puff.position = pos + Vector3(attack * (0.35 + radius * 0.22), 0.72, (rr - lane) * Data.TILE * 0.42)
		puff.scale = Vector3(0.22, 0.22, 0.22)
		add_child(puff)
		var tw := create_tween()
		tw.tween_property(puff, "scale", Vector3.ONE * 0.68, 0.28)
		tw.parallel().tween_property(puff, "scale", Vector3.ZERO, 0.34)
		tw.tween_callback(puff.queue_free)
	App.sfx_at("hit", pos, -10.0, 1.15)
	if player != null:
		player.add_shake(0.08)
	return hit


## 激光豆：整行贯穿，直接命中所有前方僵尸。
func laser_row(pos: Vector3, lane: int, damage: float) -> int:
	var attack := -dir
	var hit := 0
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed or z.lane != lane:
			continue
		var ahead: float = (z.global_position.x - pos.x) * attack
		if ahead < -0.2:
			continue
		z.damage(damage)
		_burst(z.global_position + Vector3(0, 0.85, 0), Color("#b7f4e5"), 5, 1.2, 0.04)
		hit += 1
	var edge_x := float(yard["x1"]) if attack > 0.0 else float(yard["x0"])
	var beam_len: float = maxf(absf(edge_x - pos.x), Data.TILE)
	var beam_x: float = pos.x + (edge_x - pos.x) * 0.5
	var beam := Art.box(self, Vector3(beam_len, 0.09, 0.09),
		Vector3(beam_x, 0.9, Data.row_z(yard, lane)),
		Art.additive(Color(0.35, 1.0, 0.82, 0.9)))
	var tw := create_tween()
	tw.tween_property(beam, "scale", Vector3(1.0, 2.5, 2.5), 0.12)
	tw.parallel().tween_property(beam, "transparency", 1.0, 0.22)
	tw.tween_callback(beam.queue_free)
	if hit > 0:
		App.sfx_at("shoot", pos, -7.0, 1.35)
		if player != null:
			player.add_shake(0.12)
	return hit


## 三叶草：一次性把所有飞行僵尸吹走。
func blow_away() -> int:
	var hit := 0
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed or z.flying <= 0.0:
			continue
		z.start_dying(true)
		_burst(z.global_position + Vector3(0, z.flying + 0.65, 0), Color("#b9ecb7"), 14, 3.4, 0.09)
		hit += 1
	var wind := Art.quad(self, Vector2(float(yard["x1"]) - float(yard["x0"]), Data.TILE * 0.72),
		Art.additive(Color(0.55, 1.0, 0.68, 0.26)),
		Vector3((float(yard["x0"]) + float(yard["x1"])) * 0.5, 0.78, float(yard["z0"]) + Data.TILE * 0.5),
		Vector3(-PI * 0.5, 0, 0))
	var tw := create_tween()
	tw.tween_property(wind, "scale", Vector3(1.0, 1.0, 1.8), 0.4)
	tw.parallel().tween_property(wind, "transparency", 1.0, 0.48)
	tw.tween_callback(wind.queue_free)
	App.sfx_at("wind", player.eye_position() if player != null else global_position, -2.0, 1.2)
	if player != null:
		player.add_shake(0.16 if hit > 0 else 0.05)
	return hit


func melee_fx(pos: Vector3, color: Color) -> void:
	_burst(pos + Vector3(0, 0.78, 0), color, 8, 1.7, 0.05)
	if player != null:
		player.add_shake(0.07)


func freeze_all(duration: float) -> void:
	for z in zombies:
		if is_instance_valid(z) and not z.dead and z.dying <= 0.0 and not z.charmed:
			z.chill(duration)
			_burst(z.global_position + Vector3(0, 0.9, 0), Color("#bfe9f5"), 8, 2.0, 0.07)
	player.add_shake(0.2)
	App.sfx_at("freeze", player.eye_position(), 0.0, 0.7)


func charm_eater(z: ZombieUnit) -> void:
	z.charm(14.0)
	_burst(z.global_position + Vector3(0, 1.0, 0), Color("#d98ad6"), 16, 2.6, 0.1)


func strip_metal_near(pos: Vector3, radius: float) -> int:
	var hit := 0
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed:
			continue
		if absf(z.global_position.z - pos.z) > 1.0:
			continue
		if absf(z.global_position.x - pos.x) > radius:
			continue
		if z.strip_metal():
			hit += 1
			_burst(z.global_position + Vector3(0, 1.6, 0), Color("#cfd6da"), 10, 2.6, 0.07)
			App.sfx_at("hit", z.global_position + Vector3(0, 1.5, 0), -5.0, 1.5)
	return hit


## Doom-shroom: a huge blast that also poisons the cell for a minute.
func doom(pos: Vector3, cell: Vector2i) -> void:
	explode(pos, float(Data.plant("doomshroom").get("blast", 5.2)), 3000.0)
	player.add_shake(1.4)
	craters[cell] = 60.0
	var c := cell_center(cell)
	if _crater_nodes.has(cell) and is_instance_valid(_crater_nodes[cell]):
		_crater_nodes[cell].queue_free()
	var dark := Art.cyl(self, Data.TILE * 0.44, 0.02, Vector3(c.x, 0.035, c.z),
		Art.toon(Color("#2c241d"), {"bands": 1.0, "outline": false}), Vector3.ZERO, 18)
	var rim := Art.torus(self, Data.TILE * 0.34, Data.TILE * 0.46, Vector3(c.x, 0.04, c.z),
		Art.toon(Color("#4a3a2a"), {"bands": 1.0}))
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var group := Node3D.new()
	add_child(group)
	dark.reparent(group)
	rim.reparent(group)
	_crater_nodes[cell] = group
	group.scale = Vector3.ONE * 0.2
	var tw := create_tween()
	tw.tween_property(group, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_craters(delta: float) -> void:
	for key in craters.keys():
		var t: float = float(craters[key]) - delta
		if t > 0.0:
			craters[key] = t
			continue
		craters.erase(key)
		if _crater_nodes.has(key) and is_instance_valid(_crater_nodes[key]):
			_crater_nodes[key].queue_free()
		_crater_nodes.erase(key)


func explode(pos: Vector3, radius: float, damage: float) -> void:
	App.sfx_at("explode", pos, 0.0, randf_range(0.94, 1.05))
	player.add_shake(0.85)
	var hit := zombies_in_radius(pos, radius)
	for z in hit:
		z.damage(damage)
	# flash sphere
	var ring := Art.ball(self, radius * 0.75, pos + Vector3(0, 0.55, 0),
		Art.toon(Color("#ffca55"), {"bands": 1.0, "glow": 2.2, "alpha": 0.55, "rim": 0.0, "outline": false}), Vector3.ONE, 12, 8)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector3.ONE * 1.7, 0.3).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "transparency", 1.0, 0.32)
	tw.tween_callback(ring.queue_free)
	_burst(pos + Vector3(0, 0.4, 0), Color("#ffb347"), 26, 5.5, 0.13)


func burn_row(row: int) -> void:
	for cell in craters:
		if cell.y == row and _crater_nodes[cell].has_meta("ice"):
			craters[cell] = 0.0
	var z_fire: float = Data.row_z(yard, row)
	var cx: float = (float(yard["x0"]) + float(yard["x1"])) * 0.5
	var w: float = float(yard["x1"]) - float(yard["x0"])
	for z in zombies:
		if is_instance_valid(z) and not z.dead and not z.charmed and z.lane == row:
			z.damage(3000.0)
	App.sfx_at("explode", Vector3(cx, 0.4, z_fire), -2.0, 1.15)
	player.add_shake(0.7)
	var fire := Art.quad(self, Vector2(w, Data.TILE * 0.95),
		Art.additive(Color(1.0, 0.45, 0.15, 0.85)), Vector3(cx, 0.35, z_fire), Vector3(-PI * 0.5, 0, 0))
	var tw := create_tween()
	tw.tween_property(fire, "scale", Vector3(1.0, 1.0, 2.0), 0.55)
	tw.parallel().tween_property(fire, "transparency", 1.0, 0.7)
	tw.tween_callback(fire.queue_free)
	_burst(Vector3(cx, 0.4, z_fire), Color("#ff8a3d"), 40, 4.0, 0.16)


## 巨人一棒子把植物砸成木屑
func smash_fx(pos: Vector3) -> void:
	_burst(pos + Vector3(0, 0.4, 0), Color("#b08a52"), 20, 3.4, 0.11)
	player.add_shake(0.45)


func devour(z: ZombieUnit) -> void:
	if not is_instance_valid(z):
		return
	_burst(z.global_position + Vector3(0, 0.8, 0), Color("#a06fd0"), 18, 3.0, 0.11)
	z.start_dying(true)


func shove() -> bool:
	if shove_cd > 0.0 or state != "playing":
		return false
	shove_cd = SHOVE_COOLDOWN
	player.play_trowel(true)
	App.sfx("shove", -3.0, randf_range(0.95, 1.05))
	player.add_shake(0.2)
	var eye := player.eye_position()
	var fwd := player.look_dir()
	var flat := Vector3(fwd.x, 0, fwd.z).normalized()
	var hit := 0
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed:
			continue
		var to: Vector3 = z.global_position + Vector3(0, 0.9, 0) - eye
		var dist := to.length()
		if dist > 2.6:
			continue
		var flat_to := Vector3(to.x, 0, to.z).normalized()
		if flat_to.dot(flat) < 0.55:
			continue
		z.shove(0.62)
		hit += 1
		_burst(z.global_position + Vector3(0, 1.0, 0), Color("#cfe08a"), 8, 2.0, 0.07)
	if hit > 0:
		player.add_shake(0.35)
	return hit > 0


func spawn_sun(pos: Vector3, from_plant: bool, value := 25) -> void:
	var orb := SunOrb.new()
	add_child(orb)
	orb.setup(pos, from_plant, value)
	suns.append(orb)


# --- coins ------------------------------------------------------------------

func spawn_coin(pos: Vector3, n := 1) -> void:
	for i in range(n):
		var c := CoinOrb.new()
		# add first: setup() writes a global transform, which needs the node
		# in the tree or Godot reports "!is_inside_tree()" and drops it at origin
		add_child(c)
		c.setup(pos + Vector3(randf_range(-0.12, 0.12), i * 0.14, randf_range(-0.12, 0.12)), 1)
		coins.append(c)


## 击杀掉落：按 Data.COIN_TABLE 掷骰子；死在小推车或魅惑倒计时手里一样给钱。
func _drop_coins(z: ZombieUnit) -> void:
	if not is_instance_valid(z):
		return
	var drop := Data.coin_drop(z.kind)
	if randf() >= float(drop["chance"]):
		return
	spawn_coin(z.global_position + Vector3(0, 0.9, 0), int(drop["n"]))


func _update_coins(delta: float) -> void:
	var feet: Vector3 = player.global_position
	for c in coins:
		if not is_instance_valid(c) or c.collected or c.expired:
			continue
		if c.advance(delta, feet):
			_collect_coin(c)


func _collect_coin(c: CoinOrb) -> void:
	if c.collected:
		return
	# Integer quarters avoid rounding every single coin back down to one.
	purse_quarters += c.value * roundi(4.0 * (App.coin_multiplier() - 1.0))
	stat_coins += c.value + (purse_quarters >> 2)
	purse_quarters %= 4
	coins_changed.emit(App.wallet() + stat_coins)
	App.sfx_at("coin", c.global_position, -7.0, randf_range(0.92, 1.14))
	_burst(c.global_position, Color("#ffdf7a"), 6, 1.4, 0.06)
	c.pop()


func breach(z: ZombieUnit) -> void:
	var m := _mower_for(z.lane)
	if m != null:
		if not m.active:
			m.launch()
			mowers_used += 1
		# the mower is right here — it takes the zombie out before it can pass
		z.start_dying(true)
		_burst(z.global_position + Vector3(0, 0.8, 0), Color("#c9d6a0"), 14, 3.2, 0.1)
		return
	if spares_left > 0:
		# a store-bought spare drops in on this lane and clears it
		spares_left -= 1
		var spare := LawnMower.new()
		spare.setup(z.lane, Vector3(float(yard["mower_x"]), _mower_y(z.lane), Data.row_z(yard, z.lane)), -dir)
		add_child(spare)
		mowers.append(spare)
		spare.launch()
		mowers_used += 1
		spare_dropped.emit(z.lane, spares_left)
		z.start_dying(true)
		_burst(z.global_position + Vector3(0, 0.8, 0), Color("#f2d38a"), 18, 3.6, 0.11)
		return
	if state == "playing":
		breach_lane = z.lane
		state = "lost"
		App.sfx("lose", -1.0)
		state_changed.emit(state)


func _mower_for(lane: int) -> LawnMower:
	for m in mowers:
		if is_instance_valid(m) and m.lane == lane and not m.spent:
			return m
	return null


# --- wave spawning ---------------------------------------------------------

func spawn_zombie(kind: String, lane: int, x_offset := 0.0) -> void:
	var z := ZombieUnit.new()
	var sub_lane: int = clampi(lane, 0, rows - 1)
	var jitter := randf_range(-0.18, 0.18)
	z.setup(kind, sub_lane, Vector3(float(yard["spawn_x"]) + x_offset, 0.02,
		Data.row_z(yard, sub_lane) + jitter), dir)
	App.mark_seen(kind)
	add_child(z)
	z.died.connect(func() -> void:
		stat_kills += 1
		_drop_coins(z))
	zombies.append(z)
	var summon := int(Data.zombie(kind).get("summon", 0))
	if summon > 0 and not _summoning:
		_summoning = true
		for i in range(summon):
			var off := (i - (summon - 1) * 0.5)
			var l2: int = clampi(lane + int(signf(off)) * (1 if absf(off) > 0.6 else 0), 0, rows - 1)
			spawn_zombie("backup", l2, -dir * (0.75 + i * 0.42))
		_summoning = false
		App.sfx_at("groan2", z.global_position + Vector3(0, 1.3, 0), -3.0, 0.85)
	App.sfx_at("groan1", z.global_position + Vector3(0, 1.2, 0), -6.0, randf_range(0.85, 1.1))


func _spawn_waves() -> void:
	while spawn_queue.size() > 0 and float(spawn_queue[0]["t"]) <= time:
		var s: Dictionary = spawn_queue.pop_front()
		spawn_zombie(str(s["kind"]), int(s["lane"]))
		if endless:
			continue
		var wi := int(s["wave"])
		if wi >= wave_index:
			wave_index = wi + 1
			var w: Dictionary = level["waves"][wi]
			wave_label = str(w["label"])
			var big := bool(w.get("big", false))
			wave_banner.emit(wave_label, big)
			if big:
				App.sfx("wave", -2.0)
			else:
				App.sfx("select", -12.0, 0.8)


# --- endless waves ---------------------------------------------------------



func _endless_step() -> void:
	if not endless or state != "playing":
		return
	if time < next_wave_t:
		return
	_spawn_endless_wave()


## One wave: turn a growing budget into zombies, then schedule the next one.
func _spawn_endless_wave() -> void:
	endless_wave += 1
	wave_index = endless_wave
	var w := endless_wave
	var roster := Data.endless_roster(w)
	# At higher waves the previous wave can still have many pending arrivals.
	var overlaps := not spawn_queue.is_empty()
	var budget := 2.5 + w * 1.15 + pow(w, 1.32) * 0.25
	var at := time + 0.15
	var placed := 0
	while budget > 0.6 and placed < 44:
		var entry: Dictionary = _pick_endless_kind(roster)
		budget -= float(entry["cost"])
		# An early giant may appear in any slot. Remove it from the local
		# roster after purchase instead of charging for discarded spawns.
		if entry.kind == "gargantuar" and w < 18:
			roster.erase(entry)
		spawn_queue.append({
			"t": at,
			"kind": str(entry["kind"]),
			"lane": randi() % rows,
			"wave": w - 1,
		})
		placed += 1
		at += randf_range(0.4, 1.15)
	if overlaps:
		spawn_queue.sort_custom(func(a, b): return a.t < b.t)
	wave_interval = maxf(8.5, 24.0 - w * 0.46)
	next_wave_t = time + wave_interval
	wave_label = "第 %d 波" % w
	var big := w % 5 == 0
	wave_banner.emit(wave_label, big)
	App.sfx("wave" if big else "select", -2.0 if big else -12.0, 1.0 if big else 0.8)


func _pick_endless_kind(roster: Array) -> Dictionary:
	var total := 0.0
	for e in roster:
		total += float(e["weight"])
	var r := randf() * total
	for e in roster:
		r -= float(e["weight"])
		if r <= 0.0:
			return e
	return roster[roster.size() - 1]


# --- tick ------------------------------------------------------------------

## Only a quiet field can be sped up. Keep the final warning at normal speed
## and use ordinary simulation steps so timers and production stay in sync.
func can_hurry() -> bool:
	if state != "playing" or not zombies.is_empty() or player.climbing:
		return false
	if not spawn_queue.is_empty():
		return float(spawn_queue[0].t) - time > 3.0
	return endless and next_wave_t - time > 3.0


func advance_frame(delta: float, hurry: bool) -> void:
	update(delta)
	if hurry:
		for i in 2:
			if not can_hurry():
				break
			update(delta)


func update(delta: float) -> void:
	if state != "playing":
		return
	shove_cd = maxf(0.0, shove_cd - delta)
	time += delta

	for k in cooldowns.keys():
		var v: float = cooldowns[k] - delta
		if v <= 0.0:
			cooldowns.erase(k)
		else:
			cooldowns[k] = v

	_spawn_waves()
	_endless_step()

	for key in plants.keys():
		var p = plants[key]
		if is_instance_valid(p) and not p.dead:
			var step := delta * (1.65 if float(p.get_meta("boost_until", 0.0)) > time else 1.0)
			p.tick(step, self)
			if not p.dead:
				_specials.plant_tick(self, p, step)
	for key in pads.keys():
		var p = pads[key]
		if is_instance_valid(p) and not p.dead:
			p.tick(delta, self)
	for key in shells.keys():
		var p = shells[key]
		if is_instance_valid(p) and not p.dead:
			p.tick(delta, self)

	# New arrivals (thrown imps and reinforcements) move on the next step.
	for i in range(zombies.size()):
		var z: ZombieUnit = zombies[i]
		if is_instance_valid(z) and not z.dead:
			_specials.zombie_tick(self, z, delta)
			# Breach signals synchronously bank the result and freeze the HUD.
			if state != "playing":
				return
	_specials.roll(self, delta)
	_update_zombie_wading(delta)

	_update_peas(delta)
	_update_lobs(delta)
	_update_craters(delta)
	_update_mowers(delta)
	_update_suns(delta)
	_update_coins(delta)
	_cleanup()
	_update_aim()
	_check_end()


## Zombies entering the pool push real water too. Keep the cadence lower than
## the player's so a full wave does not drown the mix or the frame budget.
func _update_zombie_wading(delta: float) -> void:
	if world == null or not is_instance_valid(world) or world.water_fx == null:
		return
	for z in zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.flying > 0.0:
			continue
		if not Data.is_water(yard, z.lane):
			continue
		var in_pool: bool = z.global_position.x >= float(yard["x0"]) and z.global_position.x <= float(yard["x1"])
		var was_wet: bool = bool(z.get_meta("water_wet", false))
		if in_pool and not was_wet:
			z.set_meta("water_wet", true)
			z.set_meta("water_step", 0.52)
			world.water_fx.splash(z.global_position, 0.62, false)
			App.sfx_at("step_water", z.global_position, -9.0, randf_range(0.68, 0.82))
		elif in_pool:
			var water_step := float(z.get_meta("water_step", 0.0)) - delta
			if water_step <= 0.0:
				water_step = 0.62
				world.water_fx.splash(z.global_position, 0.25, true)
				if randf() < 0.32:
					App.sfx_at("step_water", z.global_position, -17.0, randf_range(0.64, 0.78))
			z.set_meta("water_step", water_step)
		elif was_wet:
			z.set_meta("water_wet", false)
			world.water_fx.splash(z.global_position, 0.34, false)


func _update_peas(delta: float) -> void:
	# Outer-column muzzle offsets reach 0.54 m past the tile center.
	var left := float(yard["x0"])
	var right := float(yard["x1"])
	for p in peas:
		if not is_instance_valid(p) or p.dead:
			continue
		var start: float = p.global_position.x
		if not p.advance(delta) or p.delay > 0.0:
			continue
		if start < left or start > right:
			p.hit()
			continue
		var finish := clampf(p.global_position.x, left, right)
		var travel: float = (finish - start) * p.dir
		var first: ZombieUnit
		var nearest := INF
		# Sweep the entire segment so a hitch cannot skip the first zombie.
		for z in zombies:
			if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed or z.flying > 0.0 or z.lane != p.lane:
				continue
			var ahead: float = (z.global_position.x - start) * p.dir
			if ahead < -0.42 or ahead > travel + 0.42 or ahead >= nearest or _specials.hidden_from_peas(self, z):
				continue
			first = z
			nearest = ahead
		if first != null:
			finish = start + maxf(0.0, nearest - 0.42) * p.dir
		# Apply only the torches crossed before impact, in travel order.
		var from_col := Data.col_at(yard, start)
		var to_col := Data.col_at(yard, finish)
		var step := 1 if to_col >= from_col else -1
		for col in range(from_col, to_col + step, step):
			var tree: PlantUnit = plants.get(Vector2i(col, p.lane))
			if tree != null and not tree.dead and tree.kind == "torchwood":
				p.ignite(col)
		if first == null:
			if p.reached_limit or p.global_position.x != finish:
				p.hit()
			continue
		p.global_position.x = finish
		first.damage(p.damage)
		if p.freeze:
			first.frozen = maxf(first.frozen, float(Data.plant("snowpea").get("freeze", 3.2)))
			App.sfx_at("freeze", first.global_position + Vector3(0, 1.0, 0), -10.0, randf_range(1.0, 1.2))
		else:
			App.sfx_at("hit", first.global_position + Vector3(0, 1.0, 0), -12.0, randf_range(0.9, 1.15))
		p.hit()
		_burst(p.global_position, Color("#a8e070") if not p.freeze else Color("#bfe9f5"), 5, 1.6, 0.05)


func _update_mowers(delta: float) -> void:
	for m in mowers:
		if not is_instance_valid(m) or not m.active or m.spent:
			continue
		var start: float = m.global_position.x
		m.advance(delta)
		var left := minf(start, m.global_position.x) - 0.95
		var right := maxf(start, m.global_position.x) + 0.95
		for z in zombies:
			if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed:
				continue
			if z.lane != m.lane:
				continue
			if z.global_position.x > left and z.global_position.x < right:
				z.start_dying(true)
				_burst(z.global_position + Vector3(0, 0.8, 0), Color("#c9d6a0"), 16, 3.4, 0.1)
		if m.global_position.x > float(yard["x1"]) + 3.0 or m.global_position.x < float(yard["x0"]) - 3.0:
			m.spent = true
			m.visible = false


func _update_suns(delta: float) -> void:
	sky_timer -= delta
	if sky_timer <= 0.0:
		sky_timer = float(level["sky_sun"]) + randf_range(0.0, 4.0)
		var c := randi() % cols
		var dry_rows: Array = []
		for candidate in range(rows):
			if not Data.is_water(yard, candidate):
				dry_rows.append(candidate)
		if dry_rows.is_empty():
			return
		var r: int = int(dry_rows[randi() % dry_rows.size()])
		spawn_sun(Vector3(Data.col_x(yard, c), 9.0, Data.row_z(yard, r)), false)

	var eye := player.eye_position()
	for s in suns:
		if not is_instance_valid(s) or s.collected or s.expired:
			continue
		if s.advance(delta, eye, true):
			_collect(s)


func _update_aim() -> void:
	_aim = aim_cell()
	_aim_ok = false
	if is_instance_valid(_grid):
		_grid.visible = selected != "" or Input.is_action_pressed("grid")
	if selected != "" and _aim.x >= 0:
		_aim_ok = can_plant(_aim, selected)
		var pos := cell_center(_aim)
		_highlight.visible = true
		_highlight.position = Vector3(pos.x, 0.06, pos.z)
		var col := Color("#8dff6a") if _aim_ok else Color("#ff6a5a")
		(_highlight.material_override as ShaderMaterial).set_shader_parameter("fill_color", Color(col.r, col.g, col.b, 0.3))
		(_highlight.material_override as ShaderMaterial).set_shader_parameter("rim_color", Color(col.r, col.g, col.b, 0.95))
		if is_instance_valid(_ghost):
			_ghost.visible = true
			_ghost.position = Vector3(pos.x, plant_y(_aim) + (0.0 if _aim_ok else 0.03), pos.z)
	else:
		_highlight.visible = false
		if is_instance_valid(_ghost):
			_ghost.visible = false


func _cleanup() -> void:
	var alive_z: Array = []
	for z in zombies:
		if is_instance_valid(z) and not z.dead:
			alive_z.append(z)
		elif is_instance_valid(z) and z.dead:
			pass
	zombies = alive_z
	var alive_p: Array = []
	for p in peas:
		if is_instance_valid(p) and not p.dead:
			alive_p.append(p)
	peas = alive_p
	var alive_s: Array = []
	for s in suns:
		if is_instance_valid(s) and not s.collected and not s.expired:
			alive_s.append(s)
	suns = alive_s
	var alive_c: Array = []
	for c in coins:
		if is_instance_valid(c) and not c.collected and not c.expired:
			alive_c.append(c)
	coins = alive_c
	for key in plants.keys():
		var p = plants[key]
		if not is_instance_valid(p) or p.dead:
			plants.erase(key)
	for key in pads.keys():
		var p = pads[key]
		if not is_instance_valid(p) or p.dead:
			pads.erase(key)
	for key in shells.keys():
		var p = shells[key]
		if not is_instance_valid(p) or p.dead:
			shells.erase(key)


func _check_end() -> void:
	if state != "playing" or endless or not spawn_queue.is_empty() or time <= 5.0:
		return
	for z in zombies:
		if is_instance_valid(z) and not z.dead and not z.charmed:
			return
	state = "won"
	state_changed.emit(state)


# --- fx --------------------------------------------------------------------

func _burst_material(color: Color, speed: float, size: float) -> ParticleProcessMaterial:
	# All bursts use a fixed palette and presets. Share the immutable GPU
	# resources while keeping position, particle count and lifetime per hit.
	var key := Vector3i(color.to_rgba32(), roundi(speed * 100), roundi(size * 1000))
	if _burst_materials.has(key):
		return _burst_materials[key]
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 75.0
	pm.initial_velocity_min = speed * 0.45
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -8.5, 0)
	pm.scale_min = size
	pm.scale_max = size * 1.7
	pm.color = color
	pm.damping_min = 1.0
	pm.damping_max = 3.0
	_burst_materials[key] = pm
	return pm


func _burst(pos: Vector3, color: Color, amount: int, speed: float, size: float) -> void:
	if _burst_mesh == null:
		_burst_mesh = SphereMesh.new()
		_burst_mesh.radial_segments = 5
		_burst_mesh.rings = 3
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		_burst_mesh.material = mat
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.75
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.position = pos
	p.process_material = _burst_material(color, speed, size)
	p.draw_pass_1 = _burst_mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free, CONNECT_ONE_SHOT)


# --- hud -------------------------------------------------------------------

func progress() -> float:
	if endless:
		# in endless the bar becomes a "next wave incoming" gauge
		var left := next_wave_t - time
		return 1.0 - clampf(left / maxf(wave_interval, 0.001), 0.0, 1.0)
	var total: int = level["waves"].size()
	if total == 0:
		return 0.0
	return clamp(float(wave_index) / float(total), 0.0, 1.0)


func seed_slots() -> Array:
	var out: Array = []
	for kind in seeds:
		var def := Data.plant(kind)
		var cd := float(cooldowns.get(kind, 0.0))
		var cost := int(def["cost"])
		if kind == "imitater" and _previous_seed != "":
			cost = int(Data.plant(_previous_seed)["cost"])
		out.append({
			"kind": kind,
			"name": str(def["name"]),
			"cost": cost,
			"ready": cd <= 0.01,
			"cooldown01": clamp(cd / max(0.01, float(def["recharge"])), 0.0, 1.0),
			"affordable": sun >= cost and (kind != "imitater" or _previous_seed != ""),
			"selected": selected == kind,
			"hint": str(def["hint"]),
			"tags": str(def.get("tags", "")),
		})
	return out


func hint_text(allow_pickup := true) -> String:
	if state == "won":
		return "草坪安全了"
	if state == "lost":
		return "僵尸进屋了……"
	if not _denied_seed.is_empty() and time < _denied_until:
		var denied := _seed_issue(_denied_seed)
		if not denied.is_empty():
			return denied
	if selected != "":
		var issue := _plant_issue(_aim, selected)
		if not issue.is_empty():
			return issue
		var kind := _previous_seed if selected == "imitater" else selected
		return "左键或 R 种下%s · 再按 %d 取消" % [Data.plant(kind).name, seeds.find(selected) + 1]
	if allow_pickup and not player.climbing:
		var target := _pickup_target()
		if target is SunOrb:
			return "E 收取 %d 阳光 · 走近也能自动收取" % target.value
		if target is CoinOrb:
			return "E 拾取金币 · 走近也能自动收取"
	var plant: PlantUnit = plants.get(_aim, shells.get(_aim, pads.get(_aim)))
	if is_instance_valid(plant) and not plant.dead:
		return "%s  %d / %d · Q 铲除" % [plant.def.name, ceili(plant.hp), plant.max_hp]
	if level.id == "front-1" and App.stars_for("front-1") == 0 and allow_pickup:
		if stat_plants == 0 and time >= 0.1 and time < 16.0 and seeds.has("sunflower") and _seed_issue("sunflower").is_empty():
			return "按 %d 选向日葵，瞄准近处草坪，左键种下" % (seeds.find("sunflower") + 1)
		if stat_plants == 1 and time < 27.0 and seeds.has("peashooter") and _seed_issue("peashooter").is_empty():
			return "留意小地图的来敌方向，按 %d 在对应路线上种豌豆射手" % (seeds.find("peashooter") + 1)
	var slots := "1-%d" % seeds.size() if seeds.size() > 1 else "1"
	return "%s 选植物 · 按住 Tab 查看网格 · F 推开僵尸" % slots


func snapshot() -> Dictionary:
	return {
		"state": state,
		"sun": sun,
		"plants": plants.size() + pads.size() + shells.size(),
		"coins": stat_coins,
		"zombies": zombies.size(),
		"queued": spawn_queue.size(),
		"time": snappedf(time, 0.1),
		"wave": wave_index,
		"mowers": mowers.filter(func(m): return is_instance_valid(m) and not m.spent).size(),
		"level": level["id"],
		"endless": endless,
		"endless_wave": endless_wave,
	}
