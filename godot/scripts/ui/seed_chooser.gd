class_name SeedChooser
extends CanvasLayer

## Pre-level loadout screen: pick which seeds go into the belt.
##
## The full bank keeps Data.SEED_ORDER. Each narrower view reuses the same
## portraits, leaving room for a larger name, price and role on each card.

signal confirmed(id: String, kinds: Array)
signal cancelled

const UI := preload("res://scripts/ui/garden_ui.gd")
const SHEET := Vector2(1520, 856)
const TILE := Vector2(126, 91)
const BANK_WIDTH := 1214
const BANK_HEIGHT := 581
const SLOT := Vector2(92, 98)
const GAP := 10
const COLS := 9
const MAX_SLOTS := 9
const FILTERS := ["全部", "本关推荐", "生产", "射手", "近战与抛射", "防御", "控制与爆发", "水生", "对空", "辅助"]
const PRODUCERS := ["sunflower", "sunshroom", "twinsunflower"]
const ANTI_AIR := ["blover", "cactus", "cattail"]
const OPENERS := ["peashooter", "cabbagepult", "puffshroom", "scaredyshroom", "fumeshroom", "kernelpult"]

var level_id := ""
var slots := 6
var picks: Array = []

var root: Control
var _lv_name: Label
var _lv_sub: Label
var _counter: Label
var _start: Button
var _tiles: Array = []
var _boxes: Array = []
var _icons: Array = []
var _hero: PlantIcon
var _species: Label
var _ability: Label
var _stats: Label
var _filter_buttons: Array[Button] = []
var _filter_index := 0
var _first_match: SeedTile
var _hint: Label
var _advice: Label
var _pending := ""
var _pool := false
var _balloons := false


# --- cards -----------------------------------------------------------------

class SeedTile extends Control:
	signal tapped(kind: String)

	var kind := ""
	var display_name := ""
	var cost := 100
	var picked_index := -1
	var pending := false
	var icon: PlantIcon
	var _bg: StyleBoxFlat
	var _bg_hover: StyleBoxFlat
	var _bg_pick: StyleBoxFlat
	var _bg_pending: StyleBoxFlat

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		_bg = UI.box(Color("#34705b"), Color("#58977b"), 12, 1, 3)
		_bg_hover = UI.box(Color("#397e59"), UI.PAPER, 12, 3, 5)
		_bg_pick = UI.box(Color("#437850"), UI.GOLD, 12, 3, 4)
		_bg_pending = UI.box(Color("#76562e"), UI.GOLD, 12, 3, 5)
		icon = PlantIcon.new()
		icon.kind = kind
		icon.spin = 0.0
		# Render once at a size suitable for the larger category cards.
		icon.size = Vector2(108, 80)
		add_child(icon)

	func layout_card(cell: Vector2) -> void:
		size = cell
		if cell == TILE:
			icon.size = Vector2(84, 62)
			icon.position = Vector2(21, 1)
		elif size.y >= 240:
			icon.size = Vector2(172, 128)
			icon.position = Vector2(18, 16)
		elif size.y >= 170:
			icon.size = Vector2(110, 82)
			icon.position = Vector2(20, 6)
		else:
			icon.size = Vector2(97, 72)
			icon.position = Vector2(8, (cell.y - 72) * 0.5)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and not event.relative.is_zero_approx() and not has_focus():
			grab_focus()
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			tapped.emit(kind)
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := _bg
		if pending:
			sb = _bg_pending
		elif has_focus():
			sb = _bg_hover
		elif picked_index >= 0:
			sb = _bg_pick
		draw_style_box(sb, r)
		var chosen := picked_index >= 0
		var price := "?" if kind == "imitater" else str(cost)
		if chosen:
			draw_circle(Vector2(size.x - 16, 16), 11.0, UI.GOLD, true, -1, true)
			draw_string(App.font_bold, Vector2(size.x - 26, 21), str(picked_index + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, 15, UI.INK)
		if size.x > TILE.x:
			_draw_details(price)
			return
		var ink := UI.INK if chosen else UI.PAPER
		if chosen:
			draw_rect(Rect2(3, 64, 120, 17), UI.GOLD)
			draw_rect(Rect2(9, 76, 108, 12), UI.GOLD)
			draw_circle(Vector2(10, 81), 7, UI.GOLD)
			draw_circle(Vector2(116, 81), 7, UI.GOLD)
		else:
			draw_line(Vector2(9, 64), Vector2(117, 64), Color("#eeffdc50"), 1)
		draw_string(App.font_bold, Vector2(6, 82), display_name, HORIZONTAL_ALIGNMENT_LEFT, 73, 14 if display_name.length() >= 5 else 15, ink)
		UI.sun(self, Vector2(84, 76), 7)
		draw_string(App.font_bold, Vector2(91, 82), price, HORIZONTAL_ALIGNMENT_CENTER, 30, 15, ink if chosen else UI.GOLD)

	func _draw_details(price: String) -> void:
		var plant := Data.plant(kind)
		var tall := size.y >= 170
		var large := size.y >= 240
		var x := roundi(icon.position.x + icon.size.x) + 11
		var y := 55 if large else (40 if tall else roundi(size.y / 2.0) - 6)
		draw_string(App.font_bold, Vector2(x, y), display_name, HORIZONTAL_ALIGNMENT_LEFT, 180, 26 if large else 22, UI.PAPER)
		UI.sun(self, Vector2(x + 10, y + 25), 11)
		draw_string(App.font_bold, Vector2(x + 24, y + 31), price, HORIZONTAL_ALIGNMENT_LEFT, 38, 19, UI.GOLD)
		var detail := "冷却 %s 秒" % String.num(plant.recharge).trim_suffix(".0") if tall else str(plant.tags)
		draw_string(App.font_body, Vector2(x + 65, y + 31), detail, HORIZONTAL_ALIGNMENT_LEFT, 180, 17, UI.PAPER)
		if large:
			draw_string(App.font_body, Vector2(x, y + 62), plant.tags, HORIZONTAL_ALIGNMENT_LEFT, 180, 18, UI.PAPER)
		if tall:
			var line := 162 if large else 92
			draw_line(Vector2(20, line), Vector2(size.x - 20, line), Color("#eeffdc50"))
			draw_multiline_string(App.font_body, Vector2(20, line + (44 if large else 32)), plant.hint, HORIZONTAL_ALIGNMENT_LEFT, size.x - 40, 20 if large else 17, 2, UI.PAPER)


class SlotBox extends Control:
	signal tapped(index: int)

	var index := 0
	var kind := ""
	var swapping := false
	var display_name := ""
	var hover := false
	var pic: TextureRect
	var _bg: StyleBoxFlat
	var _bg_hover: StyleBoxFlat

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		_bg = StyleBoxFlat.new()
		_bg.bg_color = Color(0.038, 0.066, 0.05, 0.84)
		_bg.set_corner_radius_all(12)
		_bg.set_border_width_all(1)
		_bg.border_color = Color(0.66, 0.6, 0.4, 0.24)
		_bg_hover = _bg.duplicate()
		_bg_hover.bg_color = Color(0.09, 0.15, 0.1, 0.92)
		_bg_hover.border_color = UI.PAPER
		_bg_hover.set_border_width_all(3)
		pic = TextureRect.new()
		pic.position = Vector2(2, 2)
		pic.size = Vector2(size.x - 4, 72)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.visible = false
		add_child(pic)
		mouse_entered.connect(func() -> void:
			hover = true
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			hover = false
			queue_redraw()
		)

	func _gui_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			tapped.emit(index)
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(_bg_hover if hover or has_focus() else _bg, r)
		if kind == "":
			draw_string(App.font_bold, Vector2(0, size.y * 0.5 + 9), "+",
				HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, UI.MINT)
			return
		if swapping:
			draw_circle(Vector2(14, 15), 11, UI.GOLD, true, -1, true)
		draw_string(App.font_bold, Vector2(4, 20), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, 15,
			UI.INK if swapping else UI.GOLD)
		draw_string(App.font_body, Vector2(0, size.y - 8), display_name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15,
			UI.PAPER)

# --- panel -----------------------------------------------------------------

func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	root.theme = App.theme
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.03, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var sheet := Panel.new()
	sheet.set_anchors_preset(Control.PRESET_CENTER)
	sheet.position = -SHEET * 0.5
	sheet.size = SHEET
	sheet.add_theme_stylebox_override("panel", UI.sheet())
	root.add_child(sheet)
	var title := App.title("选择出战植物", 32, UI.PAPER)
	title.position = Vector2(30, 22)
	sheet.add_child(title)
	_counter = App.title("", 20, UI.GOLD)
	_counter.position = Vector2(32, 75)
	sheet.add_child(_counter)
	var x0 := SHEET.x - 28 - BANK_WIDTH
	for i in range(MAX_SLOTS):
		var box := SlotBox.new()
		box.index = i
		box.position = Vector2(x0 + i * (SLOT.x + 10), 19)
		box.size = SLOT
		box.tapped.connect(_on_slot_tapped)
		sheet.add_child(box)
		_boxes.append(box)
	var rule := ColorRect.new()
	rule.color = Color("#bf99635a")
	rule.position = Vector2(28, 130)
	rule.size = Vector2(SHEET.x - 56, 1)
	sheet.add_child(rule)
	_lv_name = _label(sheet, 151, 23, UI.GOLD)
	_lv_sub = _label(sheet, 196, 16, UI.MINT)
	var filters := HBoxContainer.new()
	filters.position = Vector2(x0, 141)
	filters.size = Vector2(SHEET.x - x0 - 28, 39)
	filters.add_theme_constant_override("separation", 8)
	sheet.add_child(filters)
	var group := ButtonGroup.new()
	for i in FILTERS.size():
		var tab := Button.new()
		tab.text = FILTERS[i]
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.toggle_mode = true
		tab.button_group = group
		tab.pressed.connect(_show_filter.bind(i))
		UI.button(tab)
		tab.add_theme_font_size_override("font_size", 17)
		filters.add_child(tab)
		_filter_buttons.append(tab)
	UI.medallion(sheet, Rect2(20, 268, 229, 229))
	_hero = PlantIcon.new()
	_hero.kind = ""
	_hero.position = Vector2(25, 273)
	_hero.size = Vector2(219, 219)
	_hero.spin = 1.2
	sheet.add_child(_hero)
	_species = _label(sheet, 515, 26, UI.PAPER)
	_stats = _label(sheet, 564, 16, UI.GOLD)
	_ability = _label(sheet, 612, 18, UI.MINT)
	_advice = _label(sheet, 697, 17, UI.GOLD)
	_advice.add_theme_font_override("font", App.font_bold)
	# Each slot reuses the card render. Only the enlarged specimen animates.
	for i in range(Data.SEED_ORDER.size()):
		var kind := str(Data.SEED_ORDER[i])
		var def := Data.plant(kind)
		var tile := SeedTile.new()
		tile.kind = kind
		tile.display_name = str(def["name"])
		tile.cost = int(def["cost"])
		tile.tapped.connect(_on_tile_tapped)
		tile.focus_entered.connect(_describe.bind(kind))
		sheet.add_child(tile)
		_tiles.append(tile)
		_icons.append(tile.icon)

	_start = Button.new()
	_start.text = "开始防守"
	_start.position = Vector2(1258, 784)
	_start.size = Vector2(236, 54)
	_start.add_theme_font_size_override("font_size", 20)
	_start.pressed.connect(_confirm)
	sheet.add_child(_start)

	var reset := Button.new()
	reset.text = "恢复默认"
	reset.position = Vector2(1220, 40)
	reset.size = Vector2(132, 54)
	reset.pressed.connect(_reset_default)
	sheet.add_child(reset)

	var rnd := Button.new()
	rnd.text = "随机"
	rnd.position = Vector2(1365, 40)
	rnd.size = Vector2(108, 54)
	rnd.pressed.connect(_randomise)
	sheet.add_child(rnd)

	var back := Button.new()
	back.text = "返回"
	back.position = Vector2(30, 784)
	back.size = Vector2(144, 54)
	back.pressed.connect(func() -> void: cancelled.emit())
	sheet.add_child(back)

	_hint = Label.new()
	_hint.position = Vector2(x0, 799)
	_hint.add_theme_font_size_override("font_size", 17)
	sheet.add_child(_hint)
	for b in [back, reset, rnd, _start]:
		UI.button(b, b == _start)

	set_live(false)


func _matches_filter(kind: String, category: String) -> bool:
	var plant := Data.plant(kind)
	match category:
		"全部": return true
		"本关推荐": return kind in Data.level(level_id).seeds
		"生产": return kind in PRODUCERS or kind in ["marigold", "goldmagnet"]
		"射手": return plant.has("shot") or plant.has("beam") or plant.has("fume")
		"近战与抛射": return plant.has("lob") or plant.has("melee") or kind in ["chomper", "snapdragon", "squash"]
		"防御": return kind in ["wallnut", "tallnut", "pumpkin", "umbrellaleaf", "garlic", "flowerpot", "spikeweed", "spikerock"]
		"控制与爆发":
			return kind in ["potatomine", "squash", "hypnoshroom", "magnetshroom", "iceshroom", "cherrybomb",
				"jalapeno", "doomshroom", "boomwallnut", "hugewallnut", "snowpea", "wintermelon", "kernelpult", "cobcannon"]
		"水生": return plant.has("water") or plant.has("aquatic")
		"对空": return kind in ANTI_AIR
		"辅助": return kind in ["plantern", "torchwood", "gravebuster", "coffeebean", "imitater", "flowerpot", "umbrellaleaf", "lilypad"]
	return false


func _show_filter(index: int) -> void:
	_filter_index = index
	_filter_buttons[index].button_pressed = true
	var results: Array[SeedTile] = []
	for tile: SeedTile in _tiles:
		tile.visible = _matches_filter(tile.kind, FILTERS[index])
		if tile.visible:
			results.append(tile)
	var cols := COLS if index == 0 else (2 if results.size() == 4 else 3)
	var rows := ceili(float(results.size()) / cols)
	var cell := TILE if index == 0 else Vector2(
		floorf(float(BANK_WIDTH + GAP) / cols) - GAP,
		minf(285, floorf(float(BANK_HEIGHT + GAP) / rows) - GAP))
	var x0 := SHEET.x - 28 - BANK_WIDTH
	var h := cell.y + (7 if index == 0 else GAP)
	for i in results.size():
		var tile := results[i]
		tile.layout_card(cell)
		tile.position = Vector2(x0 + (i % cols) * (cell.x + GAP), 193 + (i / cols) * h)
	_first_match = results.front()
	_first_match.grab_focus()
	_describe(_first_match.kind)
	_cancel_swap()


func _label(parent: Control, y: int, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = Vector2(25, y)
	label.size.x = 218
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	if font_size > 20:
		label.add_theme_font_override("font", App.font_bold)
	parent.add_child(label)
	return label


func _describe(kind: String) -> void:
	var data := Data.plant(kind)
	_hero.set_kind(kind)
	_species.text = data["name"]
	_stats.text = "阳光 %s   ·   冷却 %s 秒" % ["同原卡" if kind == "imitater" else str(data["cost"]), String.num(data.recharge).trim_suffix(".0")]
	_ability.text = data["hint"]


func _input(event: InputEvent) -> void:
	if not root.visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		App.sfx("click", -6.0)
		if _pending.is_empty():
			cancelled.emit()
		else:
			_cancel_swap()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode in [KEY_Q, KEY_E]:
			_show_filter(posmod(_filter_index + (-1 if k.keycode == KEY_Q else 1), FILTERS.size()))
			App.sfx("click", -8.0)
			get_viewport().set_input_as_handled()
		elif k.keycode >= KEY_1 and k.keycode <= KEY_9 and not _pending.is_empty():
			_on_slot_tapped(k.keycode - KEY_1)
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
			var focused := get_viewport().gui_get_focus_owner()
			if (focused is Button and focused != _start) or (focused is SlotBox and not _pending.is_empty()):
				return
			if not _start.disabled:
				_confirm()
			get_viewport().set_input_as_handled()


# --- flow ------------------------------------------------------------------

func open(id: String) -> void:
	level_id = id
	var level := Data.level(id)
	_pool = level.yard == "back"
	_balloons = "balloon" in LevelPreview.preview_zombie_kinds(level)
	slots = clampi(int(level.get("slots", 8)), 1, MAX_SLOTS)
	var loadout := App.picks_for(id)
	var tutorial := level_id == "front-1" and loadout.is_empty()
	if loadout.is_empty():
		loadout = Array(level["seeds"])
	picks = []
	for k in loadout:
		if picks.size() >= slots:
			break
		if not picks.has(str(k)):
			picks.append(str(k))

	_lv_name.text = str(level["name"])
	_lv_sub.text = str(level.get("goal", level.subtitle))
	root.visible = true
	set_live(true)
	_show_filter(FILTERS.find("本关推荐") if tutorial else 0)
	App.sfx("select", -4.0)


func close() -> void:
	root.visible = false
	set_live(false)


func set_live(on: bool) -> void:
	_hero.set_live(on)
	for ic in _icons:
		if is_instance_valid(ic):
			ic.set_live(on)


func _refresh() -> void:
	var swapping := not _pending.is_empty()
	for i in range(_boxes.size()):
		var box: SlotBox = _boxes[i]
		box.visible = i < slots
		var k: String = str(picks[i]) if i < picks.size() else ""
		box.focus_mode = Control.FOCUS_ALL if k != "" else Control.FOCUS_NONE
		box.kind = k
		box.swapping = swapping
		box.display_name = str(Data.plant(k)["name"]) if k != "" else ""
		box.pic.visible = k != ""
		if k != "":
			# Reuse each packet's viewport as the matching slot thumbnail.
			box.pic.texture = _tiles[Data.SEED_ORDER.find(k)].icon.texture
		box.queue_redraw()

	for t in _tiles:
		var tile: SeedTile = t
		tile.picked_index = picks.find(tile.kind)
		tile.pending = tile.kind == _pending
		tile.queue_redraw()

	_counter.text = "请选择要替换的卡槽" if swapping else "已选 %d / %d" % [picks.size(), slots]
	_advice.text = _loadout_advice()
	_start.disabled = picks.is_empty() or swapping
	_hint.add_theme_color_override("font_color", UI.GOLD if swapping else UI.MINT)
	if swapping:
		_hint.text = "卡槽已满，点击上方卡槽或按 1–%d，换入%s    ·    Esc 取消换卡" % [slots, Data.plant(_pending).name]
	elif level_id == "front-1" and FILTERS[_filter_index] == "本关推荐" and picks == Data.level(level_id).seeds:
		_hint.text = "已选好 4 张推荐卡，按回车即可开始    ·    点击 + 添加第五张    ·    Q / E 切换分类    ·    Esc 返回"
	else:
		_hint.text = "Q / E 切换分类    ·    方向键移动    ·    空格选卡或移除    ·    回车开始    ·    Esc 返回"


func _loadout_advice() -> String:
	if picks.is_empty():
		return "至少选择一张植物卡"
	if not _pool:
		for k in picks:
			if _matches_filter(k, "水生"):
				return "前院没有水面\n%s无法种植" % Data.plant(k).name
	if picks == ["imitater"]:
		return "模仿者需要另一张卡\n才能复制植物"
	if _pool and "lilypad" not in picks:
		return "带上睡莲，陆生植物\n也能在水上扎根"
	if _balloons and not picks.any(func(k): return k in ANTI_AIR):
		return "本关有气球僵尸\n可带三叶草或仙人掌"
	if not picks.any(_can_attack):
		return "缺少攻击植物\n可带豌豆射手或小喷菇"
	if not picks.any(func(k): return k in PRODUCERS):
		return "带上向日葵或阳光菇\n可增加阳光收入"
	return "开局阳光  %d" % [int(Data.level(level_id).sun) + App.starting_sun_bonus()]


func _can_attack(kind: String) -> bool:
	return _matches_filter(kind, "射手") or _matches_filter(kind, "近战与抛射") or kind in [
		"potatomine", "cherrybomb", "jalapeno", "doomshroom", "boomwallnut", "hugewallnut", "hypnoshroom", "tanglekelp"]


func _cancel_swap() -> void:
	_pending = ""
	_refresh()


func _on_tile_tapped(kind: String) -> void:
	var at := picks.find(kind)
	if at >= 0:
		if not _pending.is_empty():
			_on_slot_tapped(at)
			return
		picks.remove_at(at)
		App.sfx("click", -8.0)
	elif picks.size() >= slots:
		_pending = "" if kind == _pending else kind
		App.sfx("click", -8.0)
		_refresh()
		return
	else:
		picks.append(kind)
		App.sfx("select", -10.0)
	_cancel_swap()


func _on_slot_tapped(index: int) -> void:
	if index < 0 or index >= slots:
		return
	if index >= picks.size():
		_show_filter(0)
		for tile: SeedTile in _tiles:
			if tile.kind not in picks:
				tile.grab_focus()
				break
		App.sfx("click", -8.0)
		return
	var focused: bool = _boxes[index].has_focus()
	if _pending.is_empty():
		picks.remove_at(index)
	else:
		picks[index] = _pending
	App.sfx("click", -8.0)
	_cancel_swap()
	if focused and index >= picks.size():
		if picks.is_empty():
			_first_match.grab_focus()
		else:
			_boxes[picks.size() - 1].grab_focus()


func _reset_default() -> void:
	picks = Data.level(level_id).seeds.slice(0, slots)
	App.sfx("click", -6.0)
	_show_filter(FILTERS.find("本关推荐"))


func _randomise() -> void:
	# Random hands still need a way to get started and answer the level's terrain.
	picks = [["sunflower", "sunshroom"].pick_random()]
	if slots > picks.size():
		picks.append(OPENERS.pick_random())
	if _pool and slots > picks.size():
		picks.append("lilypad")
	if _balloons and slots > picks.size():
		picks.append(ANTI_AIR.pick_random() if _pool else ["blover", "cactus"].pick_random())
	var pool: Array = []
	for k in Data.SEED_ORDER:
		if k in picks or (not _pool and _matches_filter(k, "水生")):
			continue
		pool.append(str(k))
	pool.shuffle()
	while picks.size() < slots and pool.size() > 0:
		picks.append(str(pool.pop_back()))
	# keep the belt ordered like the bank so it is easy to read
	picks.sort_custom(func(a: String, b: String) -> bool:
		return Data.SEED_ORDER.find(a) < Data.SEED_ORDER.find(b)
	)
	App.sfx("select", -6.0)
	_show_filter(0)


func _confirm() -> void:
	if _start.disabled:
		return
	App.set_picks(level_id, picks)
	App.sfx("click", -4.0)
	confirmed.emit(level_id, picks)
