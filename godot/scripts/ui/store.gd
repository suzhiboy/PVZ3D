class_name StoreScreen
extends CanvasLayer

## 疯狂戴夫的商店：用对局里捡到的金币买永久升级。
## 每一项都在 match 开局时生效（见 App.UPGRADES 与 App.buy_upgrade），
## 所以买东西真的会改变下一局的玩法，而不是只加一个数字。

signal closed
signal purse_changed(value: int)

const UI := preload("res://scripts/ui/garden_ui.gd")


class Emblem extends Control:
	var kind: String

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 36, UI.DEEP, true, -1.0, true)
		draw_arc(c, 35, 0, TAU, 48, UI.BRASS, 1.7, true)
		match kind:
			"sun_bank":
				UI.sun(self, c, 26.0)
			"spare_mower":
				draw_line(c + Vector2(8, -2), c + Vector2(20, -18), UI.MINT, 4, true)
				draw_line(c + Vector2(15, -18), c + Vector2(24, -18), UI.GOLD, 6, true)
				draw_rect(Rect2(c + Vector2(-14, -14), Vector2(17, 11)), Color("#ffa07a"))
				draw_rect(Rect2(c + Vector2(-22, -6), Vector2(40, 14)), Color("#e45e47"))
				for x in [-13, 10]:
					var hub := c + Vector2(x, 10)
					draw_circle(hub, 8, Color("#102120"), true, -1, true)
					draw_circle(hub, 5, UI.PAPER, true, -1, true)
					draw_circle(hub, 2, UI.BRASS, true, -1, true)
			"shovel":
				draw_line(c + Vector2(-9, 9), c + Vector2(13, -13), UI.BRASS, 6, true)
				draw_circle(c + Vector2(13, -13), 7, UI.GOLD, false, 4, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -2), c + Vector2(2, 15), c + Vector2(-6, 22), c + Vector2(-22, 22), c + Vector2(-22, 6)]), UI.MINT)
				draw_line(c + Vector2(-7, 7), c + Vector2(-16, 16), UI.PAPER, 3, true)
			"purse":
				draw_circle(c + Vector2(0, 6), 18, UI.BRASS, true, -1.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -23), c + Vector2(12, -23), c + Vector2(0, -2)]), UI.GOLD)
				draw_line(c + Vector2(-11, -10), c + Vector2(11, -10), Color("#eb7152"), 5, true)
				draw_string(App.font_bold, c + Vector2(-12, 14), "$", HORIZONTAL_ALIGNMENT_CENTER, 24, 21, UI.PAPER)


## A single spinning coin, so the shop shows real art instead of a flat number.
class CoinPreview extends SubViewportContainer:
	var viewport: SubViewport
	var model: Node3D
	var _t := 0.0

	func _ready() -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		viewport = SubViewport.new()
		viewport.transparent_bg = true
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var cam := Camera3D.new()
		cam.fov = 34.0
		cam.position = Vector3(0, 0, 1.35)
		viewport.add_child(cam)
		var key := DirectionalLight3D.new()
		key.light_energy = 1.6
		key.rotation_degrees = Vector3(-28, 36, 0)
		viewport.add_child(key)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#cfd8e6")
		env.ambient_light_energy = 1.0
		var we := WorldEnvironment.new()
		we.environment = env
		viewport.add_child(we)
		model = Art.coin_model()
		viewport.add_child(model)

	func _process(delta: float) -> void:
		_t += delta
		if model != null and is_instance_valid(model):
			model.rotation.y = _t * 1.4

var root: Control
var _panel: Panel
var _list: VBoxContainer
var _purse: Label
var _rows: Dictionary = {}
var _coin := CoinPreview.new()
var _back := Button.new()
var _status := App.title("", 17, UI.MINT)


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
	_panel.size = Vector2(1044, 692)
	_panel.position = -_panel.size * 0.5
	_panel.add_theme_stylebox_override("panel", UI.sheet())
	root.add_child(_panel)

	var title := App.title("戴夫的商店", 40)
	title.position = Vector2(36, 26)
	_panel.add_child(title)

	var sub := Label.new()
	sub.text = "用对局中收集的金币购买永久升级，下一局生效"
	sub.position = Vector2(38, 84)
	sub.add_theme_font_size_override("font_size", 17)
	sub.add_theme_color_override("font_color", UI.MINT)
	_panel.add_child(sub)

	_purse = Label.new()
	_purse.position = Vector2(644, 49)
	_purse.add_theme_font_size_override("font_size", 21)
	_purse.add_theme_color_override("font_color", App.C["gold_hi"])
	_panel.add_child(_purse)

	_coin.position = Vector2(561, 25)
	_coin.size = Vector2(80, 80)
	_panel.add_child(_coin)
	root.visibility_changed.connect(func() -> void:
		_coin.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if root.visible else SubViewport.UPDATE_DISABLED
		_coin.set_process(root.visible)
	)

	_back.text = "关闭"
	_back.position = Vector2(890, 40)
	_back.size = Vector2(116, 44)
	_back.pressed.connect(_close)
	UI.button(_back)
	_panel.add_child(_back)

	_list = VBoxContainer.new()
	_list.position = Vector2(34, 131)
	_list.size = Vector2(976, 480)
	_list.add_theme_constant_override("separation", 12)
	_panel.add_child(_list)

	for id in App.UPGRADES.keys():
		_list.add_child(_build_row(str(id)))
	_status.position = Vector2(38, 634)
	_panel.add_child(_status)
	var guide := App.title("上下选择    回车确认    Esc 返回", 17, UI.MINT)
	guide.position = Vector2(748, 634)
	_panel.add_child(guide)

	root.visible = false


func _build_row(id: String) -> Control:
	var def: Dictionary = App.UPGRADES[id]
	var row := Panel.new()
	row.custom_minimum_size = Vector2(976, 110)
	row.add_theme_stylebox_override("panel", UI.box(UI.LEAF, Color("#487461"), 14, 1, 5))
	var medal := Emblem.new()
	medal.kind = id
	medal.position = Vector2(18, 15)
	medal.size = Vector2(80, 80)
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(medal)
	var name_lbl := Label.new()
	name_lbl.text = str(def["name"])
	name_lbl.position = Vector2(116, 19)
	name_lbl.add_theme_font_size_override("font_size", 21)
	name_lbl.add_theme_color_override("font_color", App.C["cream"])
	row.add_child(name_lbl)

	var desc := Label.new()
	desc.text = str(def["desc"])
	desc.position = Vector2(116, 58)
	desc.add_theme_font_size_override("font_size", 17)
	desc.add_theme_color_override("font_color", UI.MINT)
	row.add_child(desc)

	var lvl := Label.new()
	lvl.position = Vector2(564, 22)
	lvl.size = Vector2(174, 26)
	lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvl.add_theme_font_size_override("font_size", 17)
	lvl.add_theme_color_override("font_color", Color(0.85, 0.9, 0.6, 0.9))
	row.add_child(lvl)
	var segments := HBoxContainer.new()
	segments.position = Vector2(573, 62)
	segments.size = Vector2(156, 10)
	segments.add_theme_constant_override("separation", 5)
	row.add_child(segments)
	for i in App.upgrade_max(id):
		var bar := Panel.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_theme_stylebox_override("panel", UI.box(Color.WHITE, Color.TRANSPARENT, 4, 0))
		segments.add_child(bar)

	var buy := Button.new()
	buy.position = Vector2(783, 29)
	buy.size = Vector2(168, 52)
	buy.pressed.connect(_buy.bind(id))
	UI.button(buy, true)
	row.add_child(buy)

	_rows[id] = {"lvl": lvl, "buy": buy, "segments": segments, "desc": desc}
	return row


func open() -> void:
	root.visible = true
	refresh()
	_back.grab_focus()


func close() -> void:
	root.visible = false
	closed.emit()


## Hides without telling the caller — used when the whole menu is reset.
func force_hide() -> void:
	root.visible = false


func _close() -> void:
	App.sfx("click", -4.0)
	close()


func refresh() -> void:
	_purse.text = "钱袋   %d 金币" % App.wallet()
	var lowest := -1
	var previous := _back
	for id in App.UPGRADES.keys():
		var refs: Dictionary = _rows.get(id, {})
		if refs.is_empty():
			continue
		var lv := App.upgrade_level(id)
		var cap := App.upgrade_max(id)
		(refs["lvl"] as Label).text = "已满级" if lv == cap else "等级   %d / %d" % [lv, cap]
		for i in cap:
			var bar := refs["segments"].get_child(i) as Panel
			bar.self_modulate = UI.GOLD if i < lv else Color("#427464")
		var description: Label = refs["desc"]
		match id:
			"sun_bank":
				description.text = "开局额外阳光   +%d" % App.starting_sun_bonus()
				if lv < cap:
					description.text += "    →    +%d" % ((lv + 1) * 25)
			"spare_mower":
				description.text = "每局应急小推车   %d 辆" % App.spare_mowers()
				if lv < cap:
					description.text += "    →    %d 辆" % (lv + 1)
			"shovel":
				description.text = "铲除植物返还阳光   %d%%" % roundi(App.shovel_refund() * 100)
				if lv < cap:
					description.text += "    →    %d%%" % ((lv + 1) * 25)
		var buy := refs["buy"] as Button
		var cost := App.upgrade_cost(id)
		if cost < 0:
			buy.text = "已生效"
			buy.disabled = true
		else:
			lowest = cost if lowest == -1 else mini(lowest, cost)
			buy.disabled = App.wallet() < cost
			buy.text = "%d 金币" % cost
			if buy.disabled:
				buy.text += "\n还差 %d" % (cost - App.wallet())
			else:
				previous.focus_neighbor_bottom = previous.get_path_to(buy)
				buy.focus_neighbor_top = buy.get_path_to(previous)
				previous = buy
		buy.add_theme_font_size_override("font_size", 15 if buy.disabled and cost >= 0 else 19)
		buy.focus_mode = Control.FOCUS_NONE if buy.disabled else Control.FOCUS_ALL
		buy.mouse_default_cursor_shape = Control.CURSOR_ARROW if buy.disabled else Control.CURSOR_POINTING_HAND
	previous.focus_neighbor_bottom = previous.get_path_to(_back)
	_back.focus_neighbor_top = _back.get_path_to(previous)
	if lowest == -1:
		_status.text = "全部升级已满级"
	elif lowest > App.wallet():
		_status.text = "再收集 %d 枚金币就能购买升级" % (lowest - App.wallet())
	else:
		_status.text = "选择金色按钮即可购买"


func _buy(id: String) -> void:
	if App.buy_upgrade(id):
		App.sfx("plant", -3.0)
		_purse_changed()
		refresh()
		var refs: Dictionary = _rows.get(id, {})
		var buy := refs.get("buy") as Button
		_status.text = "%s已升至 %d 级" % [App.UPGRADES[id]["name"], App.upgrade_level(id)]
		if buy != null:
			if buy.disabled:
				_back.grab_focus()
			# a short pop so the purchase lands instead of just changing text
			buy.pivot_offset = buy.size * 0.5
			buy.scale = Vector2(0.92, 0.92)
			var tw := create_tween()
			tw.tween_property(buy, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		App.sfx("deny", -6.0)


func _purse_changed() -> void:
	purse_changed.emit(App.wallet())
