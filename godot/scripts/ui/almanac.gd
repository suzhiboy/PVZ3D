class_name AlmanacScreen
extends CanvasLayer

## The catalog fits the full collection on two tabs. Only the selected model
## is live. Stats and tactics unlock after the first encounter.

signal closed

const UI := preload("res://scripts/ui/garden_ui.gd")
const COLS := 4

var root: Control
var _panel: Panel
var _grid: GridContainer
var _scroll: ScrollContainer
var _icon: PlantIcon
var _name: Label
var _tags: Label
var _body: Label
var _hint: Label
var _count: Label
var _tab_plants: Button
var _tab_zombies: Button
var _last_kind := {}
var tab := "plants"
var selected := "sunflower"


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = App.theme
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.03, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	_panel = Panel.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.size = Vector2(1456, 816)
	_panel.position = -_panel.size * 0.5
	_panel.add_theme_stylebox_override("panel", UI.sheet())
	root.add_child(_panel)
	var title := App.title("庭院图鉴", 36, UI.PAPER)
	title.position = Vector2(38, 20)
	_panel.add_child(title)
	_count = App.title("", 17, UI.GOLD)
	_count.position = Vector2(40, 75)
	_panel.add_child(_count)
	_tab_plants = _tab("植物", Vector2(422, 42), func() -> void: _switch("plants"))
	_tab_zombies = _tab("僵尸", Vector2(572, 42), func() -> void: _switch("zombies"))
	var guide := App.title("方向键浏览    Q / E 切换分类    Esc 返回", 17, UI.MINT)
	guide.position = Vector2(838, 54)
	_panel.add_child(guide)
	var close := _tab("关闭", Vector2(1282, 42), _close)
	UI.button(close)

	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(34, 120)
	_scroll.size = Vector2(776, 665)
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	var inset := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		inset.add_theme_constant_override("margin_" + side, 4)
	_scroll.add_child(inset)
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 7)
	inset.add_child(_grid)

	var page := Panel.new()
	page.position = Vector2(836, 120)
	page.size = Vector2(584, 663)
	page.add_theme_stylebox_override("panel", UI.box(UI.LEAF, UI.BRASS, 18, 1, 8))
	_panel.add_child(page)
	UI.medallion(page, Rect2(109, 15, 366, 366))
	_icon = PlantIcon.new()
	_icon.kind = ""
	_icon.position = Vector2(94, 26)
	_icon.size = Vector2(396, 349)
	_icon.spin = 0.75
	page.add_child(_icon)
	_name = _line(page, 383, 30, UI.PAPER)
	_tags = _line(page, 432, 17, UI.GOLD)
	_body = _line(page, 475, 17, Color("#edffe3"))
	_hint = _line(page, 578, 18, UI.MINT)
	root.visible = false


func _line(parent: Control, y: int, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = Vector2(27, y)
	label.size.x = parent.size.x - 54.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", App.font_bold if font_size > 20 else App.font_body)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label


func _tab(text: String, pos: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(138, 48)
	b.pressed.connect(cb)
	_panel.add_child(b)
	return b


func open(which := "plants") -> void:
	_icon.viewport.msaa_3d = Viewport.MSAA_DISABLED if App.settings.lightweight else Viewport.MSAA_2X
	root.visible = true
	_switch(which)
	set_live(true)


func close() -> void:
	set_live(false)
	root.visible = false
	closed.emit()


## Hides without telling the caller — used when the whole menu is reset.
func force_hide() -> void:
	set_live(false)
	root.visible = false


func _close() -> void:
	App.sfx("click", -4.0)
	close()


func _switch(which: String) -> void:
	tab = which
	App.sfx("click", -4.0)
	UI.button(_tab_plants, which == "plants")
	UI.button(_tab_zombies, which == "zombies")
	_tab_plants.text = "植物  %d" % Data.PLANTS.size()
	_tab_zombies.text = "僵尸  %d" % Data.zombie_kinds().size()
	var kinds := kinds_in_tab()
	_rebuild_grid(kinds)
	var index := maxi(0, kinds.find(_last_kind.get(which, "")))
	(_grid.get_child(index) as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if not root.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_Q, KEY_E:
			_switch("plants" if tab == "zombies" else "zombies")
		KEY_HOME, KEY_END:
			(_grid.get_child(0 if event.keycode == KEY_HOME else -1) as Button).grab_focus()
		_:
			return
	get_viewport().set_input_as_handled()


func kinds_in_tab() -> Array:
	if tab == "zombies":
		return Data.zombie_kinds()
	var order: Array = []
	for k in Data.SEED_ORDER:
		if Data.PLANTS.has(k):
			order.append(k)
	for k in Data.PLANTS.keys():
		if not order.has(k):
			order.append(k)
	return order


func _rebuild_grid(kinds: Array) -> void:
	for c in _grid.get_children():
		c.free()
	var group := ButtonGroup.new()
	_grid.columns = COLS if tab == "plants" else 3
	var i := 0
	for k in kinds:
		i += 1
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(182, 40) if tab == "plants" else Vector2(246, 66)
		btn.toggle_mode = true
		btn.button_group = group
		btn.set_meta("kind", k)
		btn.text = "%02d   %s" % [i, Data.plant(k)["name"] if tab == "plants" else Data.zombie(k)["name"]]
		UI.button(btn)
		btn.add_theme_font_size_override("font_size", 17)
		if not App.seen(str(k)):
			btn.add_theme_stylebox_override("normal", UI.box(Color("#183d36"), Color("#366254"), 12))
			btn.add_theme_color_override("font_color", Color("#b4cec0"))
		btn.focus_entered.connect(_select.bind(str(k)))
		btn.pressed.connect(_select.bind(str(k)))
		_grid.add_child(btn)
		# Keep navigation deterministic even before a new tab's first layout pass.
		if (i - 1) % _grid.columns != 0:
			var left := _grid.get_child(i - 2) as Button
			left.focus_neighbor_right = left.get_path_to(btn)
			btn.focus_neighbor_left = btn.get_path_to(left)
		if i > _grid.columns:
			var above := _grid.get_child(i - 1 - _grid.columns) as Button
			above.focus_neighbor_bottom = above.get_path_to(btn)
			btn.focus_neighbor_top = btn.get_path_to(above)
	_scroll.scroll_vertical = 0
	_count.text = "已记录  %d / %d 种" % [App.seen_count(), App.species_total()]


func _select(kind: String) -> void:
	for item in _grid.get_children():
		if item.get_meta("kind") == kind:
			(item as Button).button_pressed = true
			break
	selected = kind
	_last_kind[tab] = kind
	var known := App.seen(kind)
	var is_zombie := tab == "zombies"
	if _icon.zombie != is_zombie:
		_icon.kind = ""
	_icon.zombie = is_zombie
	_icon.set_kind(kind)
	_icon.set_live(root.visible)
	if not is_zombie:
		var d: Dictionary = Data.plant(kind)
		_name.text = str(d["name"])
		_tags.text = str(d.get("tags", "")) if known else "未遇见"
		var lines: Array[String] = []
		if known:
			lines.append("阳光 %s · 冷却 %s 秒 · 生命 %d" % ["随复制对象" if kind == "imitater" else str(d["cost"]), float(d["recharge"]), int(d["hp"])])
			if d.has("shot"):
				var hits := " × %d" % d["shots"] if int(d.get("shots", 1)) > 1 else ""
				lines.append("伤害 %d%s · 间隔 %.2f 秒" % [int(d["shot"]), hits, float(d.get("cadence", 1.4))])
			if d.has("fume"):
				lines.append("孢子伤害 %d · 间隔 %.2f 秒" % [int(d["fume"]), float(d["cadence"])])
			if d.has("lob"):
				lines.append("抛射伤害 %d · 节奏 %.2f 秒" % [int(d["lob"]), float(d["cadence"])])
			if d.has("melee"):
				lines.append("近战伤害 %d · 节奏 %.2f 秒" % [int(d["melee"]), float(d["cadence"])])
			if d.has("flame"):
				lines.append("火焰伤害 %d · 覆盖三行" % int(d["flame"]))
			if d.has("beam"):
				lines.append("贯穿伤害 %d · 整行命中" % int(d["beam"]))
			if bool(d.get("one_shot", false)):
				lines.append("一次性植物")
			if d.has("freeze"):
				lines.append("减速 %.1f 秒" % float(d["freeze"]))
		_body.text = "\n".join(lines)
		_hint.text = str(d["hint"]) if known else "在关卡里种下它之后，这里会解锁它的数值与心得。"
	else:
		var z: Dictionary = Data.zombie(kind)
		_name.text = str(z["name"])
		var feats: Array[String] = []
		if z.has("armor"):
			feats.append("护甲 %d" % int(z["armor"]))
		if z.has("fly"):
			feats.append("飞行")
		if z.has("vault"):
			feats.append("跳跃")
		if z.has("smash"):
			feats.append("砸击")
		if z.has("summon"):
			feats.append("召唤伴舞")
		if z.has("rage_speed"):
			feats.append("狂暴加速")
		_tags.text = (" · ".join(feats) if feats else "已遇见") if known else "未遇见"
		var lines2: Array[String] = []
		if known:
			lines2.append("生命 %d · 速度 %.2f" % [int(z["hp"]), float(z["speed"])])
			if z["dps"] > 0:
				lines2.append("啃食伤害 %d / 秒" % int(z["dps"]))
		_body.text = "\n".join(lines2)
		_hint.text = Data.zombie_hint(kind) if known else "它在关卡里出现过之后，这里会解锁它的应对方式。"


func set_live(on: bool) -> void:
	if _icon == null:
		return
	_icon.set_live(on and root.visible)
