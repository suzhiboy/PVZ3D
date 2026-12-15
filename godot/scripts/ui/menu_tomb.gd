## 3-D start menu: a carved tombstone standing in the front lawn.
##
## The whole menu is geometry: level names are chiselled plaques, the coin bank
## is a stack on the plinth, and the secondary entries (图鉴 / 商店 / 设置 / 退出)
## are small stones set into the step in front. Everything is picked with a
## physics ray, so the menu is pointed at with the mouse instead of clicked on a
## flat card — that is what removes the "plastic UI" feel.
class_name MenuTomb
extends Node3D

signal level_chosen(id: String)
signal endless_chosen
signal continue_pressed
signal settings_pressed
signal quit_pressed
signal almanac_pressed
signal store_pressed

const STONE := Color("#799e91")
const STONE_DARK := Color("#3b605c")
const STONE_LIP := Color("#b0cdb6")
const CARVE := Color("#123734")
const MOSS := Color("#5f8746")
const MOSS_DARK := Color("#40632f")
const GOLD := Color("#ffca5e")
const DIM := Color("#6d7060")

const LAYER := 2
const LEVEL_PAGE_SIZE := 4
const NAV_HINT := "上下选择    左右翻页    回车确认"

## Shared by the menu and campaign flow tests so pagination cannot drift into
## a second, silently different implementation.
static func level_page_count(total_levels: int) -> int:
	return maxi(1, ceili(float(maxi(0, total_levels)) / float(LEVEL_PAGE_SIZE)))


static func level_page_bounds(page: int, total_levels: int) -> Vector2i:
	var total := maxi(0, total_levels)
	var page_count := level_page_count(total)
	var safe_page := clampi(page, 0, page_count - 1)
	var first := mini(safe_page * LEVEL_PAGE_SIZE, total)
	return Vector2i(first, mini(first + LEVEL_PAGE_SIZE, total))

var _root: Node3D
var _items: Array = []
var _levels: Array = []
var _page := 0
var _page_label: MeshInstance3D
var _page_info_label: MeshInstance3D
var _goal_label: MeshInstance3D
var _page_prev: Dictionary = {}
var _page_next: Dictionary = {}
var _endless: Dictionary = {}
var _continues: Dictionary = {}
var _actions: Array[Dictionary] = []
var _coin_label: MeshInstance3D
var _seen_label: MeshInstance3D
var _hover: Dictionary = {}
var _first_open := true
var _on := false
var _built := false
var _t := 0.0
var _actors: Array[Node3D] = []
var _cone: Node3D
var _dressed := false

# materials are shared so a state change never allocates during refresh()
var _stone: StandardMaterial3D
var _stone_dark: StandardMaterial3D
var _plate_off: StandardMaterial3D
var _plate_on: Material
var _plate_ready: Material
var _ink_dim: Material
var _ink_dark: Material


func _ready() -> void:
	if not _built:
		_build()
	set_process(true)
	visible = false


func _process(delta: float) -> void:
	if not _on:
		return
	_t += delta
	# Keep the menu responsive during import, then fit the finished actor once.
	if not _dressed and not ZombieUnit.hd_loading():
		_dressed = true
		_cone.get_child(0).free()
		var actor := ZombieUnit.preview_actor("cone")
		_cone.add_child(actor)
		var box := Art.model_aabb(actor, _cone.global_transform.affine_inverse())
		_cone.scale = Vector3.ONE * 2.02 / maxf(0.1, box.size.y)
	# a slow breathing drift keeps the stone from looking like a photograph
	for i in range(_actors.size()):
		_actors[i].rotation.z = sin(_t * 1.8 + i) * 0.034


# --- public API ------------------------------------------------------------

func show_menu(on: bool) -> void:
	_on = on
	visible = on
	_cone.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on:
		var first := _next_level_index()
		if _first_open:
			_page = first / LEVEL_PAGE_SIZE
			_first_open = false
		refresh()
		if _hover.is_empty() and not Data.LEVELS.is_empty():
			var bounds := level_page_bounds(_page, Data.LEVELS.size())
			_set_hover(_levels[clampi(first - bounds.x, 0, bounds.y - bounds.x - 1)], false)
			(_goal_label.mesh as TextMesh).text = NAV_HINT


func _next_level_index() -> int:
	for i in Data.LEVELS.size():
		if App.stars_for(str(Data.LEVELS[i]["id"])) == 0:
			return i
	return maxi(Data.LEVELS.size() - 1, 0)


func is_open() -> bool:
	return _on


## Park a camera in front of the face so the stone fills the frame the same way
## the old card layout used to. Called by MainGame after placing the tombstone.
func frame_camera(cam: Camera3D) -> void:
	cam.position = cam_point(Vector3.ZERO)
	cam.look_at(look_point())


## Camera eye for the menu: a fixed vantage with an optional sway offset, so the
## live camera can drift very slightly without ever leaving the stone's framing.
func cam_point(offset := Vector3.ZERO) -> Vector3:
	# Keep the stone's controls in frame on narrow displays. Give the two
	# flanking figures some breathing room on standard 4:3 and wider windows.
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	var distance := maxf(3.64, 0.38 + 5.27 / maxf(aspect, 1.28))
	distance = maxf(distance, 0.48 + 3.15 / maxf(aspect, 0.1))
	return to_global(Vector3(0.12, 1.58, distance) + offset * 0.48)


func look_point() -> Vector3:
	return to_global(Vector3(0.0, 1.34, 0.14))


func refresh() -> void:
	_refresh_levels()
	if not _endless.is_empty():
		var best := App.endless_best()
		var elabel: MeshInstance3D = _endless["label"]
		var etm := elabel.mesh as TextMesh
		etm.text = "无尽模式   最佳 %d 波" % best if best > 0 else "无 尽 模 式"
	_refresh_continue()
	if not _hover.is_empty():
		if (_hover["plate"] as Node3D).visible:
			_lift(_hover, true)
		else:
			_set_hover({})
	_update_hint()
	if _coin_label != null:
		(_coin_label.mesh as TextMesh).text = "金币  %d" % App.wallet()
	if _seen_label != null:
		(_seen_label.mesh as TextMesh).text = "图鉴  %d / %d" % [App.seen_count(), App.species_total()]


func _refresh_levels() -> void:
	var page_count := level_page_count(Data.LEVELS.size())
	# Catalogs can be extended or trimmed while the menu is alive (tests and
	# content tools do this), so never leave the current page out of range.
	_page = clampi(_page, 0, page_count - 1)
	var bounds := level_page_bounds(_page, Data.LEVELS.size())
	var unlocked := _next_level_index()
	var chapter_min := 999999
	var chapter_max := 0
	var difficulty_min := 999999
	var difficulty_max := 0
	for slot in range(_levels.size()):
		var row: Dictionary = _levels[slot]
		var index := bounds.x + slot
		var visible := index < bounds.y
		var body: StaticBody3D = row["body"]
		var plate: MeshInstance3D = row["plate"]
		var label: MeshInstance3D = row["label"]
		body.visible = visible
		body.collision_layer = LAYER if visible else 0
		plate.visible = visible
		label.visible = visible
		if not visible:
			row["id"] = ""
			continue
		var id := str(Data.LEVELS[index]["id"])
		row["id"] = id
		var page_level: Dictionary = Data.LEVELS[index]
		var page_chapter := int(page_level.get("chapter", 1))
		var page_difficulty := int(page_level.get("difficulty", 1))
		chapter_min = mini(chapter_min, page_chapter)
		chapter_max = maxi(chapter_max, page_chapter)
		difficulty_min = mini(difficulty_min, page_difficulty)
		difficulty_max = maxi(difficulty_max, page_difficulty)
		var stars := clampi(App.stars_for(id), 0, 3)
		var locked := index > unlocked
		var tm := label.mesh as TextMesh
		var lvl := Data.level(id)
		var mark := "★★★".substr(0, stars) + "☆☆☆".substr(0, 3 - stars)
		if locked:
			tm.text = "%02d  %s   未解锁" % [index + 1, str(lvl["name"])]
			label.material_override = _ink_dim
			plate.material_override = _plate_off
		else:
			tm.text = "%02d  %s   %s" % [index + 1, str(lvl["name"]), mark]
			label.material_override = _ink_dim
			plate.material_override = _plate_ready
		row["locked"] = locked
	if _page_label != null:
		(_page_label.mesh as TextMesh).text = "%d / %d" % [_page + 1, page_count]
		_page_label.visible = page_count > 1
	if _page_info_label != null:
		var chapter_text := str(chapter_min) if chapter_max == chapter_min else "%d-%d" % [chapter_min, chapter_max]
		var difficulty_text := str(difficulty_min) if difficulty_max == difficulty_min else "%d–%d" % [difficulty_min, difficulty_max]
		if bounds.x >= bounds.y:
			chapter_text = "-"
			difficulty_text = "-"
		(_page_info_label.mesh as TextMesh).text = "第 %s 章 · 难度 %s" % [chapter_text, difficulty_text]
	for nav in [_page_prev, _page_next]:
		if not nav.is_empty():
			var enabled := _page > 0 if nav["kind"] == "page_prev" else _page < page_count - 1
			(nav["body"] as StaticBody3D).visible = enabled
			(nav["body"] as StaticBody3D).collision_layer = LAYER if enabled else 0
			(nav["plate"] as MeshInstance3D).visible = page_count > 1
			(nav["label"] as MeshInstance3D).visible = page_count > 1
			(nav["label"] as MeshInstance3D).material_override = _ink_dim if enabled else _stone


func _refresh_continue() -> void:
	if _continues.is_empty():
		return
	var any := false
	for i in range(Data.LEVELS.size()):
		if App.stars_for(str(Data.LEVELS[i]["id"])) > 0:
			any = true
	var body: StaticBody3D = _continues["body"]
	var plate: MeshInstance3D = _continues["plate"]
	var label: MeshInstance3D = _continues["label"]
	body.visible = any
	body.collision_layer = LAYER if any else 0
	plate.visible = any
	label.visible = any
	var offset := 0.0 if any else -0.251
	for i in _actions.size():
		var item := _actions[i]
		var x := (i - 2) * 0.502 + offset
		for key in ["body", "label", "glow", "plate"]:
			(item[key] as Node3D).position.x = x
		item["base"].x = x
		item["label_base"].x = x


# --- input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not _on:
		return
	if event is InputEventMouseMotion:
		if event.relative != Vector2.ZERO:
			_set_hover(_pick(event.position))
		return
	if event is InputEventMouseButton:
		if not event.pressed:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var hit := _pick(event.position)
			if hit.is_empty():
				return
			_set_hover(hit, false)
			_activate(hit)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			_turn_page(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		else:
			return
	elif event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		_move_vertical(1 if event.is_action_pressed("ui_down", true) else -1)
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		var step := 1 if event.is_action_pressed("ui_right", true) else -1
		if _hover in _actions:
			var first := 0 if _continues["plate"].visible else 1
			_set_hover(_actions[clampi(_actions.find(_hover) + step, first, _actions.size() - 1)])
		else:
			_turn_page(step)
	elif event.is_action_pressed("ui_accept"):
		if _hover.is_empty():
			_move_vertical(1)
		if not _hover.is_empty():
			_activate(_hover)
	else:
		return
	get_viewport().set_input_as_handled()


func _move_vertical(step: int) -> void:
	var bounds := level_page_bounds(_page, Data.LEVELS.size())
	var rows := _levels.slice(0, bounds.y - bounds.x)
	rows.append(_endless)
	rows.append(_continues if _continues["plate"].visible else _actions[1])
	var index := rows.size() - 1 if _hover in _actions else rows.find(_hover)
	if index < 0:
		index = clampi(_next_level_index() - bounds.x, 0, maxi(bounds.y - bounds.x - 1, 0))
	elif _hover in _actions and step > 0:
		return
	else:
		index = clampi(index + step, 0, rows.size() - 1)
	_set_hover(rows[index])


func _turn_page(step: int) -> void:
	var next := clampi(_page + step, 0, level_page_count(Data.LEVELS.size()) - 1)
	if _page == next:
		return
	var row := maxi(0, _levels.find(_hover))
	_set_hover({}, false)
	_page = next
	refresh()
	var bounds := level_page_bounds(_page, Data.LEVELS.size())
	_set_hover(_levels[mini(row, bounds.y - bounds.x - 1)])


func _set_hover(hit: Dictionary, sound := true) -> void:
	if hit == _hover:
		if (_goal_label.mesh as TextMesh).text == NAV_HINT and not hit.is_empty():
			_update_hint()
		return
	if not _hover.is_empty():
		_lift(_hover, false)
	_hover = hit
	if not _hover.is_empty():
		_lift(_hover, true)
		if sound:
			App.sfx("click", -14.0)
	_update_hint()


func _update_hint() -> void:
	var hint := NAV_HINT
	match _hover.get("kind", ""):
		"level":
			var level := Data.level(str(_hover["id"]))
			hint = str(level.get("goal", "完成本关防守"))
		"endless":
			hint = "挑战无尽波次，刷新防守纪录"
		"continue":
			hint = "继续  %s" % Data.LEVELS[_next_level_index()]["name"]
		"almanac", "store", "settings", "quit":
			hint = "左右选择    回车确认    上键返回关卡"
	(_goal_label.mesh as TextMesh).text = hint


func _lift(item: Dictionary, on: bool) -> void:
	var plate: MeshInstance3D = item["plate"]
	var label: MeshInstance3D = item["label"]
	var glow: MeshInstance3D = item["glow"]
	var base: Vector3 = item["base"]
	var label_base: Vector3 = item["label_base"] if item.has("label_base") else base + Vector3(0, 0, 0.019)
	glow.visible = on
	var dz := 0.022 if on else 0.0
	glow.position.z = base.z + dz - 0.006
	plate.position = base + Vector3(0, 0, dz)
	label.position = label_base + Vector3(0, 0, dz)
	if item["kind"] == "level" and not item["locked"]:
		plate.material_override = _plate_on if on else _plate_ready
		label.material_override = _ink_dark if on else _ink_dim


func _activate(item: Dictionary) -> void:
	if bool(item.get("locked", false)):
		var first := _next_level_index()
		(_goal_label.mesh as TextMesh).text = "请先通关  %02d  %s" % [first + 1, Data.LEVELS[first]["name"]]
		App.sfx("deny", -3.0)
		return
	App.sfx("click", -3.0)
	match str(item["kind"]):
		"level":
			level_chosen.emit(str(item["id"]))
		"page_prev":
			_turn_page(-1)
		"page_next":
			_turn_page(1)
		"endless":
			endless_chosen.emit()
		"continue":
			continue_pressed.emit()
		"almanac":
			almanac_pressed.emit()
		"store":
			store_pressed.emit()
		"settings":
			settings_pressed.emit()
		"quit":
			quit_pressed.emit()


func _pick(screen: Vector2) -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return {}
	var from := cam.project_ray_origin(screen)
	var to := from + cam.project_ray_normal(screen) * 30.0
	var q := PhysicsRayQueryParameters3D.create(from, to, LAYER)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var body: Object = hit.get("collider")
	for i in range(_items.size()):
		var it: Dictionary = _items[i]
		# Collision bodies remain in the tree when a page/entry is hidden.
		# Visibility is part of the interaction contract, so hidden controls
		# must never be activated by a stale ray hit.
		if it["body"] == body and (it["body"] as Node3D).visible and (it["plate"] as Node3D).visible:
			return it
	return {}


# --- geometry --------------------------------------------------------------

func _build() -> void:
	_built = true
	_root = Node3D.new()
	_root.name = "Stone"
	add_child(_root)

	# A triplanar noise grain is what stops the slab from reading as plastic:
	# flat vertex colours pick up the sun as one smooth gradient.
	var noise := FastNoiseLite.new()
	noise.frequency = 0.032
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("#adbfba"), Color("#ffffff")])
	tex.color_ramp = ramp
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.as_normal_map = false
	_stone = Art.tex_mat(tex, STONE, {"triplanar": true, "uv": Vector3.ONE})
	_stone_dark = Art.tex_mat(tex, STONE_DARK, {"triplanar": true, "uv": Vector3.ONE})
	_plate_off = Art.tex_mat(tex, Color("#325751"), {"triplanar": true})
	_plate_on = Art.unshaded(Color("#ffca64"))
	_plate_ready = Art.unshaded(Color("#276754"))
	_ink_dim = Art.unshaded(Color("#c1d7ca"))
	_ink_dark = Art.unshaded(Color("#302c1a"))
	var brass := Art.toon(Color("#c18d48"), {"outline": false, "gloss": 0.16})
	var enamel := Art.unshaded(Color("#123732"))
	var gold := Art.unshaded(GOLD)
	var cream := Color("#fff6d5")
	var face := Vector3(PI * 0.5, 0, 0)
	var slate := _stone_dark
	# Low stepped base and a segmented arch with a recessed face.
	Art.box(_root, Vector3(2.86, 0.14, 0.92), Vector3(0, 0.07, 0.07), slate)
	Art.box(_root, Vector3(2.77, 0.046, 0.86), Vector3(0, 0.15, 0.07), _stone)
	Art.box(_root, Vector3(2.19, 0.41, 0.59), Vector3(0, 0.334, 0), _stone)
	Art.box(_root, Vector3(2.27, 0.048, 0.65), Vector3(0, 0.526, 0), slate)
	Art.box(_root, Vector3(2.30, 0.012, 0.66), Vector3(0, 0.547, 0), brass)
	for step in range(4):
		var r: float = [0.95, 0.904, 0.841, 0.828][step]
		var mat: Material = [slate, _stone, brass, enamel][step]
		var front := 0.12 + step * 0.027
		Art.box(_root, Vector3(r * 2, 1.38, front * 2), Vector3(0, 1.24, 0), mat)
		var arch := Art.cyl(_root, r, front * 2 - 0.002, Vector3(0, 1.93, 0), mat, face, 64)
		arch.scale.z = 0.84
	_text(_root, "花 园 防 线", 0.226, Vector3(0, 2.14, 0.221), GOLD, true)
	_text(_root, "G A R D E N   D E F E N S E", 0.057, Vector3(0, 1.962, 0.22), cream, true)
	var crest := Vector3(0, 2.47, 0.22)
	for i in 10:
		var a := i * TAU / 10.0
		var pos := crest + Vector3(-sin(a), cos(a), 0.0) * 0.118
		var petal := Art.ball(_root, 0.054, pos, brass, Vector3(0.53, 1.0, 0.40), 10, 4)
		petal.rotation.z = a
	Art.cyl(_root, 0.086, 0.046, crest, gold, face, 32)
	Art.cyl(_root, 0.06, 0.048, crest, Art.unshaded(cream), face, 32)
	for side in [-1, 1]:
		_sprig(side, Vector3(0.17 * side, 2.401, 0.232), 0.59)
		_sprig(side, Vector3(0.852 * side, 1.4, 0.24), -1.35)
		var column := Vector3(0.952 * side, 0.98, 0)
		Art.box(_root, Vector3(0.11, 0.85, 0.29), column, slate)
		Art.box(_root, Vector3(0.14, 0.07, 0.32), column + Vector3.UP * 0.42, brass)
		Art.ball(_root, 0.075, column + Vector3.UP * 0.49, brass)
	for i in LEVEL_PAGE_SIZE:
		_levels.append(_plate("level", "", Vector3(0, 1.783 - i * 0.198, 0.235), Vector3(1.52, 0.173, 0.051)))
	_endless = _plate("endless", "endless", Vector3(0, 0.991, 0.235), Vector3(1.52, 0.164, 0.051))
	(_endless["plate"] as MeshInstance3D).material_override = Art.unshaded(Color("#694649"))
	_page_prev = _plate("page_prev", "page_prev", Vector3(-0.625, 0.804, 0.229), Vector3(0.265, 0.133, 0.045))
	_page_next = _plate("page_next", "page_next", Vector3(0.625, 0.804, 0.229), Vector3(0.265, 0.133, 0.045))
	((_page_prev["label"] as MeshInstance3D).mesh as TextMesh).text = "上页"
	((_page_next["label"] as MeshInstance3D).mesh as TextMesh).text = "下页"
	_page_label = _text(_root, "", 0.067, Vector3(-0.34, 0.804, 0.23), GOLD, true)
	_page_info_label = _text(_root, "", 0.064, Vector3(0.115, 0.804, 0.23), cream, true)
	_goal_label = _text(_root, "", 0.067, Vector3(0, 0.645, 0.23), Color("#caebc3"), true)
	Art.box(_root, Vector3(1.93, 0.151, 0.037), Vector3(0, 0.436, 0.305), enamel)
	Art.cyl(_root, 0.046, 0.035, Vector3(-0.744, 0.436, 0.326), gold, face, 24)
	Art.cyl(_root, 0.03, 0.039, Vector3(-0.744, 0.436, 0.326), brass, face, 24)
	_coin_label = _text(_root, "", 0.073, Vector3(-0.44, 0.436, 0.33), GOLD, true)
	_seen_label = _text(_root, "", 0.073, Vector3(0.47, 0.436, 0.33), cream, true)
	for r in [["continue", "继续"], ["almanac", "图鉴"], ["store", "商店"], ["settings", "设置"], ["quit", "退出"]]:
		var key := str(r[0])
		var rx := (_actions.size() - 2) * 0.502
		var item := _plate(key, key, Vector3(rx, 0.255, 0.413), Vector3(0.469, 0.16, 0.14))
		((item["label"] as MeshInstance3D).mesh as TextMesh).text = str(r[1])
		_actions.append(item)
		if key == "continue":
			_continues = item
			(item["plate"] as MeshInstance3D).material_override = _plate_on
			(item["label"] as MeshInstance3D).material_override = _ink_dark
	_showcase("sunflower", Vector3(-1.88, 0.024, 0.18), 1.66, -1.22)
	_showcase("peashooter", Vector3(-1.37, 0.024, 0.66), 0.79, -0.54)
	_showcase("cone", Vector3(1.72, 0.02, 0.09), 2.02, -2.42, true)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-1.42, 1.52, 1.72)
	fill.light_color = Color("#ffeed1")
	fill.light_energy = 2.8
	fill.omni_range = 2.9
	_root.add_child(fill)


func _showcase(kind: String, pos: Vector3, height: float, yaw: float, zombie := false) -> void:
	var actor: Node3D = Art.zombie_model(kind).root if zombie else Art.plant_model(kind).root
	var pivot := Art.pivot(_root, pos)
	if zombie:
		_cone = pivot
	pivot.add_child(actor)
	var box := Art.model_aabb(actor, pivot.global_transform.affine_inverse())
	pivot.scale = Vector3.ONE * height / maxf(0.1, box.size.y)
	pivot.rotation.y = yaw
	_actors.append(pivot)


func _sprig(side: float, start: Vector3, angle: float) -> void:
	var stem := Art.toon(Color("#728e3d"), {"outline": false})
	var leaf := Art.toon(Color("#94c858"), {"outline": false})
	var d := Vector3(cos(angle) * side, sin(angle), 0.0)
	Art.streak(_root, start, start + d * 0.302, 0.009, stem)
	for i in range(5):
		var a := angle + (0.58 if i % 2 else -0.68)
		var pos := start + d * (0.058 + i * 0.052) + Vector3(cos(a) * side, sin(a), 0) * 0.049
		var blade := Art.ball(_root, 0.078, pos, leaf if i % 2 else stem, Vector3(1.0, 0.42, 0.24), 10, 5)
		blade.rotation.z = a * side


## Chisel a plate into the face. `depth_offset` keeps the secondary stones proud
## of the step so their front faces stay pickable.
func _plate(kind: String, id: String, pos: Vector3, size: Vector3, depth_offset := 0.0) -> Dictionary:
	var plate := Art.box(_root, size, pos, _plate_off)
	var glow := Art.box(_root, size + Vector3(0.018, 0.018, 0.0), pos + Vector3(0, 0, -0.006),
		Art.unshaded(GOLD))
	glow.visible = false
	var label := _text(_root, "", _text_size(kind), pos + Vector3(0, 0, size.z * 0.5 + 0.003),
		Color("#f2e9d2"), true)
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	body.position = pos + Vector3(0, 0, depth_offset)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x + 0.012, size.y + 0.012, size.z + 0.01)
	shape.shape = box
	body.add_child(shape)
	_root.add_child(body)

	var item := {
		"kind": kind, "id": id, "body": body, "plate": plate, "label": label,
		"glow": glow, "base": pos, "label_base": label.position, "locked": false,
	}
	_items.append(item)
	return item


static func _text_size(kind: String) -> float:
	match kind:
		"level", "endless":
			return 0.087
		"page_prev", "page_next":
			return 0.068
		_:
			return 0.085


func _text(parent: Node3D, s: String, size: float, pos: Vector3, col: Color,
		bold := false) -> MeshInstance3D:
	var tm := TextMesh.new()
	tm.text = s
	tm.font = App.font_bold if bold else App.font_body
	tm.font_size = 64
	tm.pixel_size = size / 64.0
	tm.depth = 0.002
	tm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = Art.unshaded(col)
	mi.position = pos
	parent.add_child(mi)
	return mi
