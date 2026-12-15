extends VBoxContainer

## Shared by the title screen and pause menu. Opening either is read-only.
signal changed
const UI := preload("res://scripts/ui/garden_ui.gd")
var fields := {}
var values := {}


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_slider("sensitivity", "鼠标灵敏度", 0.0006, 0.006, 0.0001)
	_slider("fov", "视野角度", 65, 95, 1)
	_slider("volume", "音效与环境", 0, 1, 0.01)
	_slider("music", "背景音乐", 0, 1, 0.01)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 4)
	add_child(grid)
	_toggle(grid, "shake", "冲击震动", "受到冲击或落水时轻微震动")
	_toggle(grid, "invert_y", "反转纵轴", "上下移动鼠标时反转视角")
	_toggle(grid, "steady", "平稳镜头", "关闭走路起伏、侧倾、冲刺变焦和冲击震动")
	_toggle(grid, "lightweight", "轻量画质", "降低阴影精度，关闭环境光遮蔽、辉光与多重采样")
	sync()


func _slider(key: String, caption: String, lo: float, hi: float, step_size: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var title := Label.new()
	title.text = caption
	title.custom_minimum_size.x = 104
	row.add_child(title)
	var bar := HSlider.new()
	bar.min_value = lo
	bar.max_value = hi
	bar.step = step_size
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size.y = 28
	bar.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, UI.GOLD, 6, 2))
	row.add_child(bar)
	var value := Label.new()
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size.x = 54
	value.add_theme_color_override("font_color", UI.GOLD)
	row.add_child(value)
	fields[key] = bar
	values[key] = value
	bar.value_changed.connect(_change.bind(key))


func _toggle(grid: GridContainer, key: String, caption: String, hint: String) -> void:
	var box := CheckBox.new()
	box.text = caption
	box.accessibility_description = hint
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size.y = 36
	box.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, UI.GOLD, 6, 2))
	grid.add_child(box)
	fields[key] = box
	box.toggled.connect(_change.bind(key))


func _change(value: Variant, key: String) -> void:
	App.settings[key] = value
	if key == "music":
		App.refresh_music_volume()
	elif key == "volume":
		App.refresh_effects_volume()
	_refresh()
	changed.emit()


func _refresh() -> void:
	values.sensitivity.text = "%.1f" % (float(App.settings.sensitivity) * 1000.0)
	values.fov.text = "%d°" % int(App.settings.fov)
	for key in ["music", "volume"]:
		values[key].text = "%d%%" % roundi(float(App.settings[key]) * 100)
	fields.shake.disabled = App.settings.steady


func sync() -> void:
	for key in fields:
		if fields[key] is HSlider:
			fields[key].set_value_no_signal(App.settings[key])
		else:
			fields[key].set_pressed_no_signal(App.settings[key])
	_refresh()
