class_name LevelPreview
extends CanvasLayer

## A single, isolated showroom. Only the currently selected actor is instantiated.
signal plants_pressed(level_id: String)
signal cancelled

const UI := preload("res://scripts/ui/garden_ui.gd")
const GOLD := UI.GOLD
const MUTED := UI.MINT
var root: Control
var level_id := ""
var _zombie_kinds: Array[String] = []
var _stage := Node3D.new()
var _viewport := SubViewport.new()
var _camera := Camera3D.new()
var _model: ZombieUnit
var _model_kind := ""
var _spin := 0.0
var _manual := false
var _span := 2.0
var _closeup := Button.new()
var _motion := Button.new()
var _rotate := Button.new()
var _waiting_for_hd := false
var _list := GridContainer.new()
var _scroll := ScrollContainer.new()
var _name_label := App.title("", 38)
var _meta_label := App.title("", 18, GOLD)
var _goal_label := App.title("", 20, MUTED)
var _brief := App.title("", 18, UI.PAPER)
var _count_label := App.title("", 17, GOLD)
var _wave_title := App.title("", 17, GOLD)
var _wave_row := HBoxContainer.new()
var _title := App.title("", 28)
var _stats := App.title("", 17, GOLD)
var _ability := App.title("", 18, MUTED)
var _plants_button := Button.new()
var _zombies_button := Button.new()


func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = CenterContainer.new()
	root.theme = App.theme
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.hide()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.035, 0.022, 0.77)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The shade is a sibling so the centering container never resizes it.
	add_child(dim)
	move_child(dim, 0)
	dim.hide()
	root.visibility_changed.connect(func() -> void: dim.visible = root.visible)
	var sheet := PanelContainer.new()
	sheet.custom_minimum_size = Vector2(1380, 778)
	var style := UI.sheet()
	style.set_content_margin_all(32)
	sheet.add_theme_stylebox_override("panel", style)
	root.add_child(sheet)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 34)
	sheet.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	columns.add_child(left)
	left.add_child(_meta_label)
	left.add_child(_name_label)
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_goal_label)
	left.add_child(_brief)
	left.add_child(HSeparator.new())
	left.add_child(_count_label)
	_list.columns = 4
	_list.add_theme_constant_override("h_separation", 12)
	_list.add_theme_constant_override("v_separation", 8)
	_scroll.follow_focus = true
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(_scroll)
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["top", "bottom", "left", "right"]:
		inset.add_theme_constant_override("margin_" + side, 4)
	_scroll.add_child(inset)
	inset.add_child(_list)
	left.add_child(_wave_title)
	_wave_row.add_theme_constant_override("separation", 8)
	left.add_child(_wave_row)
	left.add_child(App.title("上键查看僵尸    方向键切换    回车确认    Esc 返回", 16, MUTED))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	left.add_child(actions)
	var back := Button.new()
	back.text = "返回墓碑"
	back.pressed.connect(func() -> void: cancelled.emit())
	_zombies_button.text = "下一种僵尸"
	_zombies_button.tooltip_text = "切换到下一种僵尸，方向键浏览列表"
	_zombies_button.pressed.connect(_browse)
	_plants_button.text = "选择植物  ›"
	_plants_button.pressed.connect(func() -> void: plants_pressed.emit(level_id))
	for button in [back, _zombies_button, _plants_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.button(button, button == _plants_button)
		button.custom_minimum_size.y = 58
		actions.add_child(button)
	_build_stage(columns)
	close()


func _panel(fill: Color, padding: int, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_corner_radius_all(18)
	style.set_border_width_all(1)
	style.set_content_margin_all(padding)
	return style


func _build_stage(parent: Control) -> void:
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 512
	card.add_theme_stylebox_override("panel", _panel(UI.LEAF, 22, UI.BRASS))
	parent.add_child(card)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 8)
	card.add_child(details)
	var stage := Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size.y = 360
	details.add_child(stage)
	UI.medallion(stage, Rect2(4, 10, 460, 440))
	var display := SubViewportContainer.new()
	display.stretch = true
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	display.custom_minimum_size.y = 360
	stage.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var drag := Control.new()
	drag.mouse_default_cursor_shape = Control.CURSOR_DRAG
	drag.tooltip_text = "按住左键拖动旋转，滚轮切换特写与全身"
	drag.gui_input.connect(_inspect)
	stage.add_child(drag)
	drag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport.name = "ZombiePreviewViewport"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	display.add_child(_viewport)
	_stage.name = "ZombiePreviewStage"
	_viewport.add_child(_stage)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.far = 50
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d6e3ed")
	env.ambient_light_energy = 0.70
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_camera.environment = env
	_viewport.add_child(_camera)
	_camera.current = true
	for angle in [32, -124]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-34, angle, 0)
		light.light_energy = 1.18 if angle > 0 else 0.72
		light.light_color = Color("#fff0d6") if angle > 0 else Color("#b1e0ed")
		_viewport.add_child(light)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	details.add_child(tools)
	for button in [_closeup, _motion, _rotate]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 38
		UI.button(button)
		button.add_theme_font_size_override("font_size", 16)
		tools.add_child(button)
	_closeup.toggle_mode = true
	_closeup.text = "头部特写"
	_closeup.toggled.connect(_zoom)
	_motion.toggle_mode = true
	_motion.text = "动作演示"
	_motion.toggled.connect(_demonstrate)
	_rotate.text = "拖动旋转"
	_rotate.tooltip_text = "点击回到正面，再点恢复自动转动"
	_rotate.pressed.connect(_reset_view)
	for label in [_title, _stats, _ability]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		details.add_child(label)
	_ability.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ability.custom_minimum_size.y = 70


static func preview_zombie_kinds(level: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var waves: Array = level.get("waves", [])
	if level.get("endless", false):
		waves = [{"spawns": Data.ENDLESS_ROSTER}]
	for wave in waves:
		for entry in wave.get("spawns", []):
			var kind := str(entry.get("kind", ""))
			if Data.ZOMBIES.has(kind) and not Data.ZOMBIES[kind].get("hidden", false) and not result.has(kind):
				result.append(kind)
	return result


func open(id: String) -> void:
	_viewport.msaa_3d = Viewport.MSAA_DISABLED if App.settings.lightweight else Viewport.MSAA_2X
	var previous := _model_kind if level_id == id else ""
	level_id = id
	var level := Data.level(id)
	var endless := bool(level.get("endless", false))
	_name_label.text = level["name"]
	var yard := "后院泳池" if level["yard"] == "back" else "前院草坪"
	if endless:
		_meta_label.text = "%s    ·    最佳 %d 波" % [yard, App.endless_best()]
	else:
		_meta_label.text = "第 %d 章    ·    %s    ·    %d 波    ·    难度 %d" % [
			level["chapter"], yard, level["waves"].size(), level["difficulty"]]
	_goal_label.text = str(level.get("goal", level["subtitle"]))
	var waves: Array = level["waves"]
	var first := float(level.get("first_wave", 0.0)) if waves.is_empty() else float(waves[0]["at"])
	_brief.text = "初始阳光  %d      ·      首波  %d 秒后      ·      可带  %d 张卡" % [
		int(level["sun"]) + App.starting_sun_bonus(), roundi(first), int(level["slots"])]
	if not endless:
		var par := int(level.par)
		_brief.text += "      ·      时限星  %d:%02d" % [par / 60, par % 60]
	_zombie_kinds = preview_zombie_kinds(level)
	_count_label.text = ("无尽模式可能出现" if endless else "本关会出现") + "    %d 种僵尸" % _zombie_kinds.size()
	for child in _list.get_children():
		child.free()
	_scroll.scroll_vertical = 0
	_list.columns = clampi(_zombie_kinds.size(), 2, 4)
	var group := ButtonGroup.new()
	for kind in _zombie_kinds:
		var button := Button.new()
		button.text = Data.zombie(kind)["name"]
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.button(button)
		button.add_theme_font_size_override("font_size", 17)
		button.custom_minimum_size.y = 48
		button.focus_entered.connect(_select_zombie.bind(kind))
		button.pressed.connect(_select_zombie.bind(kind))
		_list.add_child(button)
		var index := button.get_index()
		if index % _list.columns != 0:
			var left := _list.get_child(index - 1) as Button
			left.focus_neighbor_right = left.get_path_to(button)
			button.focus_neighbor_left = button.get_path_to(left)
		if index >= _list.columns:
			var above := _list.get_child(index - _list.columns) as Button
			above.focus_neighbor_bottom = above.get_path_to(button)
			button.focus_neighbor_top = button.get_path_to(above)
		if index + _list.columns >= _zombie_kinds.size():
			button.focus_neighbor_bottom = button.get_path_to(_plants_button)
		if (index + 1) % _list.columns == 0 or kind == _zombie_kinds.back():
			button.focus_neighbor_right = button.get_path_to(_closeup)
	root.show()
	_zombies_button.disabled = _zombie_kinds.size() < 2
	_wave_title.visible = not _zombie_kinds.is_empty()
	_wave_row.visible = not endless and not _zombie_kinds.is_empty()
	for action in [_closeup, _motion, _rotate]:
		action.disabled = _zombie_kinds.is_empty()
	if _zombie_kinds.is_empty():
		_clear_model()
		_plants_button.focus_neighbor_top = NodePath()
		_title.text = "暂无情报"
		_stats.text = ""
		_ability.text = ""
	else:
		_select_zombie(previous if previous in _zombie_kinds else _zombie_kinds[0])
		_reveal_selection.call_deferred()
	_plants_button.grab_focus()


func _reveal_selection() -> void:
	# A quick cancel and reopen may already have replaced every button.
	var index := _zombie_kinds.find(_model_kind)
	if root.visible and index >= 0:
		_scroll.ensure_control_visible(_list.get_child(index))


func _browse() -> void:
	var i := _zombie_kinds.find(_model_kind)
	if i >= 0:
		var next := (i + 1) % _zombie_kinds.size()
		_select_zombie(_zombie_kinds[next])
		(_list.get_child(next) as Button).grab_focus()


func _select_zombie(kind: String) -> void:
	var i := _zombie_kinds.find(kind)
	if i < 0:
		return
	var selected := _list.get_child(i) as Button
	selected.button_pressed = true
	_plants_button.focus_neighbor_top = _plants_button.get_path_to(selected)
	_closeup.focus_neighbor_left = _closeup.get_path_to(selected)
	if is_instance_valid(_model) and _model_kind == kind:
		return
	_clear_model()
	_model_kind = kind
	var data := Data.zombie(kind)
	_title.text = data["name"]
	_stats.text = "生命 %d     护甲 %d     速度 %.2f" % [data["hp"], data.get("armor", 0), data["speed"]]
	_ability.text = Data.zombie_hint(kind)
	_show_waves(kind)
	_model = ZombieUnit.preview_actor(kind)
	_waiting_for_hd = ZombieUnit.hd_requested()
	_stage.add_child(_model)
	var box := Art.model_aabb(_model)
	var center := box.get_center()
	_model.position = -center
	_span = maxf(box.size.y, Vector2(box.size.x, box.size.z).length()) * 1.13
	_camera.size = _span
	_camera.position = Vector3(0, 0.25, 10)
	_camera.look_at(Vector3.ZERO)
	_spin = 0.0
	_manual = false
	_rotate.text = "正面视角"
	_model.demonstrate(_motion.button_pressed)
	_stage.rotation.y = -PI * 0.5 + 0.32
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_process(true)


func _show_waves(kind: String) -> void:
	for child in _wave_row.get_children():
		child.free()
	var level := Data.level(level_id)
	if level.get("endless", false):
		for entry in Data.ENDLESS_ROSTER:
			if entry["kind"] == kind:
				_wave_title.text = "%s    ·    从第 %d 波起随机出现" % [_title.text, entry["from"]]
				break
		return
	var waves: Array = level["waves"]
	var total := 0
	for i in waves.size():
		var count := 0
		var wave_total := 0
		for entry in waves[i]["spawns"]:
			wave_total += int(entry.get("count", 1))
			if entry["kind"] == kind:
				count += int(entry.get("count", 1))
		total += count
		var seconds := roundi(waves[i]["at"])
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size.y = 102
		cell.tooltip_text = "%s    ·    共 %d 只僵尸" % [waves[i].get("label", "来袭"), wave_total]
		var style := UI.box(UI.LEAF, UI.BRASS if count > 0 else Color("#356054"), 10)
		style.border_width_bottom = 3 if count > 0 else 1
		cell.add_theme_stylebox_override("panel", style)
		_wave_row.add_child(cell)
		var stack := VBoxContainer.new()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", 1)
		cell.add_child(stack)
		var wave := App.title("第 %d 波" % (i + 1), 16, UI.PAPER)
		var at := App.title("%d:%02d" % [seconds / 60, seconds % 60], 16, MUTED)
		var amount := App.title("%d 只" % count if count > 0 else "—", 22, GOLD if count > 0 else MUTED)
		for label in [wave, at, amount]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			stack.add_child(label)
	_wave_title.text = "%s    ·    共 %d 只    ·    各波来袭时间" % [_title.text, total]


func _inspect(event: InputEvent) -> void:
	if not is_instance_valid(_model):
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_manual = true
		_rotate.text = "正面视角"
		_stage.rotation.y += event.relative.x * 0.012
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_closeup.button_pressed = true
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_closeup.button_pressed = false


func _reset_view() -> void:
	_manual = not (_manual and is_equal_approx(_stage.rotation.y, -PI * 0.5))
	_rotate.text = "恢复转动" if _manual else "正面视角"
	_stage.rotation.y = -PI * 0.5
	_spin = -0.86


func _zoom(on: bool) -> void:
	_closeup.text = "查看全身" if on else "头部特写"


func _demonstrate(on: bool) -> void:
	_motion.text = "恢复待机" if on else "动作演示"
	if is_instance_valid(_model):
		_model.demonstrate(on)


func _process(delta: float) -> void:
	if _waiting_for_hd and not ZombieUnit.hd_loading():
		_clear_model()
		_select_zombie(_model_kind)
	if not _manual:
		_spin += delta
		_stage.rotation.y = -PI * 0.5 + 0.32 + 0.56 * sin(_spin * 0.7)
	var center := Vector3.ZERO
	var span := _span
	if _closeup.button_pressed:
		var head := _model.rig.head
		center = head.to_global(Vector3(0.0, 0.06, 0))
		span = head.global_basis.get_scale().y * 0.99
	elif _motion.button_pressed:
		if _model_kind in ["pole", "pogo", "ladder", "dolphin"]:
			center.y = 0.27
			span += 0.63
		elif _model_kind == "gargantuar":
			span *= 1.26
	var weight := 1.0 - exp(-13.0 * delta)
	_camera.size = lerpf(_camera.size, span, weight)
	_camera.position = _camera.position.lerp(center + Vector3(0, 0.25, 10), weight)


func _clear_model() -> void:
	set_process(false)
	_waiting_for_hd = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(_model):
		_model.free()
	_model = null
	_stage.rotation.y = 0.0


func close() -> void:
	root.hide()
	_clear_model()
	_closeup.button_pressed = false
	_motion.button_pressed = false


func _input(event: InputEvent) -> void:
	if not root.visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		cancelled.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and _list.is_ancestor_of(focus):
			plants_pressed.emit(level_id)
			get_viewport().set_input_as_handled()
