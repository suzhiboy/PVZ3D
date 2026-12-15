class_name Hud
extends CanvasLayer

## All in-game UI: sun counter, seed packets, wave meter, reticle, banners,
## pause menu and the end-of-level screen.

signal resume_pressed
signal restart_pressed
signal menu_pressed
signal next_pressed
signal reselect_pressed
signal settings_changed

const UI := preload("res://scripts/ui/garden_ui.gd")

var match_ref
var player_ref

var root: Control
var _sun: SunPanel
var _coin: CoinBadge
var _wave: WavePanel
var _pace: Label
var _condition: ConditionBars
var _lanes: LaneMap
var _seed_wrap: Panel
var _cards: Array = []
var _hint: Label
var _hint_panel: PanelContainer
var _deltas: Array[Label] = []
var _amounts := [0, 0]
var _gain_until := [0.0, 0.0]
var _reticle: Reticle
var _stamina: StaminaBar
var _prompt: Label
var _banner: Label
var _vignette: ColorRect
var _pause: Control
var _end: Control
var _end_title: Label
var _end_goals: HBoxContainer
var _end_note: Label
var _end_kicker: Label
var _end_metrics: Array[Label] = []
var _end_targets: Array[Label] = []
var _end_tween: Tween
var _end_stars: Array = []
var _next_btn: Button
var _retry_btn: Button
var _banner_tween: Tween
var _next_scan := 0.0
var _next_cooldown := INF
var _last_choice := ""
var _last_sun := -1
var _last_plant_count := -1


# ===========================================================================
# custom drawn widgets
# ===========================================================================

class SunPanel extends Control:
	var shown := 150
	var _pulse := 0.0
	var _bg: StyleBoxFlat

	func _ready() -> void:
		custom_minimum_size = Vector2(176, 68)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bg = UI.box(UI.DEEP, UI.BRASS, 18, 2, 9)
		set_process(false)

	func set_balance(value: int) -> void:
		# Keep the number in sync with affordability, animate the icon only.
		_pulse = 0.14 if value > shown else -0.08
		shown = value
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		_pulse = move_toward(_pulse, 0.0, delta * 0.55)
		if _pulse == 0.0:
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(_bg, Rect2(Vector2.ZERO, size))
		draw_line(Vector2(18, 1.5), Vector2(size.x - 18, 1.5), Color(1.0, 0.88, 0.6, 0.24), 1.0, true)
		var c := Vector2(38, 34)
		UI.sun(self, c, 27.0 * (1.0 + _pulse), _pulse * 1.5)
		var f: Font = App.font_bold
		draw_string(f, Vector2(68, 44), str(shown), HORIZONTAL_ALIGNMENT_LEFT, 100, 30, Color("#ffe6a1"))
		draw_string(App.font_body, Vector2(70, 58), "阳光", HORIZONTAL_ALIGNMENT_LEFT, 60, 11, UI.MINT)


class CoinBadge extends Control:
	var shown := 0:
		set(value):
			if shown != value:
				shown = value
				queue_redraw()
	var _bg: StyleBoxFlat

	func _ready() -> void:
		custom_minimum_size = Vector2(176, 42)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bg = UI.box(UI.DEEP, UI.BRASS, 14, 1, 6)

	func _draw() -> void:
		draw_style_box(_bg, Rect2(Vector2.ZERO, size))
		# 一枚立着的金币：外圈 + 内芯 + 一道高光弧
		var c := Vector2(30, 21)
		draw_circle(c, 13.5, Color("#e7b94e"))
		draw_circle(c, 9.5, Color("#f6d377"))
		draw_arc(c, 13.5, -0.6, PI + 0.6, 22, Color(1.0, 0.92, 0.62, 0.7), 1.4, true)
		draw_circle(c, 3.0, Color(1.0, 0.95, 0.75, 0.45))
		draw_string(App.font_bold, Vector2(52, 28), str(shown), HORIZONTAL_ALIGNMENT_LEFT, 86, 20, Color("#ffe6a1"))
		draw_string(App.font_body, Vector2(136, 28), "金币", HORIZONTAL_ALIGNMENT_LEFT, 40, 12, UI.MINT)


class WavePanel extends Control:
	var level_name := ""
	var progress := 0.0
	var waves := 0
	var wave_num := 0
	var seconds := -1
	var _bg: StyleBoxFlat

	func _ready() -> void:
		custom_minimum_size = Vector2(470, 62)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bg = UI.box(UI.DEEP, UI.BRASS, 16, 2, 8)

	func refresh(m: Match) -> void:
		# Campaign spawns have a per-group delay beyond the nominal wave time.
		# Don't mistake a late member of this wave for the next wave.
		var next := -1
		if m.endless:
			next = ceili(maxf(0.0, m.next_wave_t - m.time))
		else:
			for spawn in m.spawn_queue:
				if int(spawn.wave) >= m.wave_index:
					next = ceili(maxf(0.0, float(spawn.t) - m.time))
					break
		var fill := m.progress()
		var count: int = m.level.waves.size()
		if seconds == next and wave_num == m.wave_index and level_name == m.level.name and waves == count and progress == fill:
			return
		level_name = m.level.name
		waves = count
		wave_num = m.wave_index
		seconds = next
		progress = fill
		queue_redraw()

	func _draw() -> void:
		draw_style_box(_bg, Rect2(Vector2.ZERO, size))
		draw_line(Vector2(18, 1.5), Vector2(size.x - 18, 1.5), Color(1.0, 0.9, 0.66, 0.2), 1.0, true)
		var f: Font = App.font_bold
		var stage := "准备布防" if wave_num == 0 else "第 %d 波" % wave_num
		if waves > 0 and wave_num > 0:
			stage = "第 %d / %d 波" % [wave_num, waves]
		var countdown := "最后一波" if seconds < 0 else ("首波 %d 秒" if wave_num == 0 else "下一波 %d 秒") % seconds
		draw_string(f, Vector2(18, 25), level_name, HORIZONTAL_ALIGNMENT_LEFT, 157, 16, UI.PAPER)
		draw_string(f, Vector2(175, 25), stage, HORIZONTAL_ALIGNMENT_CENTER, 120, 16, UI.MINT)
		draw_string(f, Vector2(295, 25), countdown, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 313, 16,
			Color("#ffa48d") if seconds <= 5 else UI.GOLD)

		var bar := Rect2(18, 36, size.x - 36, 11)
		draw_rect(bar, Color(0.025, 0.05, 0.04, 0.82), true)
		var fill_w: float = bar.size.x * clamp(progress, 0.0, 1.0)
		if fill_w > 0.5:
			draw_rect(Rect2(bar.position, Vector2(fill_w, bar.size.y)), Color("#69bd7c"), true)
			draw_rect(Rect2(bar.position, Vector2(fill_w, bar.size.y * 0.45)), Color(1, 0.98, 0.88, 0.18), true)
			draw_line(Vector2(bar.position.x + fill_w, bar.position.y),
				Vector2(bar.position.x + fill_w, bar.position.y + bar.size.y),
				Color("#e6c378"), 1.5, true)
		if waves > 0:
			for i in range(waves + 1):
				var x := bar.position.x + bar.size.x * float(i) / float(waves)
				draw_line(Vector2(x, bar.position.y - 2), Vector2(x, bar.position.y + bar.size.y + 2),
					Color(1, 1, 1, 0.22), 1.0)
			# the flag for each wave that has started
			var started := int(round(progress * waves))
			for i in range(started):
				var x2 := bar.position.x + bar.size.x * float(i) / float(waves) + 3.0
				draw_line(Vector2(x2, bar.position.y - 5), Vector2(x2, bar.position.y + bar.size.y + 4), Color("#f2c14e"), 2.0)


## View from the house, even when the player goes inside or turns around.
## The back lawn faces the opposite direction, so both axes are reversed.
class LaneMap extends Control:
	const TOP := 54.0
	const BASE := 158.0
	const ENEMY := Color("#ff927d")
	var _bg: StyleBoxFlat
	var _game: Match
	var _step := 0.0
	var _enemies := PackedVector2Array()
	var _danger := 0
	var _incoming := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bg = UI.box(UI.DEEP, UI.BRASS, 16, 2, 8)

	func _lane_x(row: int) -> float:
		var index := row if _game.dir < 0.0 else _game.rows - 1 - row
		return 12.0 + (index + 0.5) * _step

	func _cell_center(cell: Vector2i) -> Vector2:
		return Vector2(_lane_x(cell.y), lerpf(BASE, TOP, (cell.x + 0.5) / _game.cols))

	func _depth(x: float) -> float:
		var edge := Data.col_x(_game.yard, 0) + _game.dir * 0.5 * Data.TILE
		var cells := (edge - x) * _game.dir / Data.TILE
		# Reserve the top strip for enemies still outside the planting grid.
		if cells > _game.cols:
			var approach := absf(float(_game.yard.spawn_x) - edge) / Data.TILE - _game.cols
			return TOP - 12.0 * clampf((cells - _game.cols) / maxf(approach, 0.01), 0.0, 1.0)
		return lerpf(BASE, TOP, maxf(0.0, cells) / _game.cols)

	# Reuse the nearest enemy distance for the existing vignette.
	func scan(m: Match, eye: Vector3) -> float:
		_game = m
		_step = (size.x - 24.0) / m.rows
		_enemies.clear()
		_danger = 0
		_incoming = 0
		for entry in m.spawn_queue:
			if entry.t > m.time + 6.0:
				break
			if entry.has("lane"):
				_incoming |= 1 << int(entry.lane)
		var nearest := 49.0
		for z: ZombieUnit in m.zombies:
			if not is_instance_valid(z) or z.dead or z.dying > 0.0 or z.charmed:
				continue
			_enemies.append(Vector2(_lane_x(z.lane), _depth(z.body_x)))
			if not z.retreating and z.kind != "digger" and (m.goal_x - z.body_x) * m.dir <= 2.0 * Data.TILE:
				_danger |= 1 << z.lane
			var distance := Vector2(z.body_x - eye.x, z.global_position.z - eye.z)
			nearest = minf(nearest, distance.length_squared())
		queue_redraw()
		return 1.0 - sqrt(nearest) / 7.0

	func _draw() -> void:
		if not is_instance_valid(_game):
			return
		draw_style_box(_bg, Rect2(Vector2.ZERO, size))
		var ready := 0
		for row in _game.rows:
			var x := _lane_x(row)
			var danger := (_danger & (1 << row)) != 0
			var tint := Color("#215869") if Data.is_water(_game.yard, row) else Color("#235046")
			draw_rect(Rect2(x - _step * 0.5 + 1, TOP - 18, _step - 2, BASE - TOP + 18), Color("#79362d") if danger else tint)
			var lane := row + 1 if _game.dir < 0.0 else _game.rows - row
			draw_string(App.font_bold, Vector2(x - 12, 188), str(lane), HORIZONTAL_ALIGNMENT_CENTER, 24, 14, UI.PAPER if danger else UI.MINT)
			if _incoming & (1 << row):
				var y := TOP - 21.0 + 1.6 * sin(_game.time * 6.0)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 6, y), Vector2(x + 6, y), Vector2(x, y + 7)]), UI.GOLD)
			var mower := _game._mower_for(row)
			if mower == null:
				draw_line(Vector2(x - 5, 168), Vector2(x + 5, 168), Color("#829c90"), 2)
			elif mower.active:
				draw_rect(Rect2(x - 7, _depth(mower.position.x) - 3, 14, 6), UI.GOLD)
			else:
				ready += 1
				draw_rect(Rect2(x - 7, 165, 14, 6), UI.GOLD)
		draw_line(Vector2(13, TOP), Vector2(size.x - 13, TOP), Color("#ecffe035"), 1)
		for cell: Vector2i in _game.pads:
			draw_rect(Rect2(_cell_center(cell) + Vector2(-6, 3), Vector2(12, 2)), UI.MINT)
		for cell: Vector2i in _game.plants:
			draw_rect(Rect2(_cell_center(cell) - Vector2(4, 3), Vector2(8, 6)), Color("#a4e987"))
		for cell: Vector2i in _game.shells:
			draw_rect(Rect2(_cell_center(cell) - Vector2(6, 4), Vector2(12, 8)), UI.GOLD, false, 1.0)
		for sun in _game.suns:
			if not is_instance_valid(sun) or sun.expired or sun.collected:
				continue
			var spot := Vector2(size.x * 0.5 - _game.dir * sun.position.z * _step / Data.TILE, _depth(sun.position.x))
			var r := 4.3 if sun.life > 3.0 else 4.3 + sin(_game.time * 10.0)
			draw_circle(spot, r + 1.0, UI.DEEP, true, -1.0, true)
			draw_circle(spot, r, UI.GOLD, true, -1.0, true)
		if not _game.selected.is_empty() and _game._aim.x >= 0:
			draw_rect(Rect2(_cell_center(_game._aim) - Vector2(9, 5), Vector2(18, 10)), Color.WHITE, false, 2.0)
		for pos in _enemies:
			draw_circle(pos, 5.6, UI.DEEP, true, -1.0, true)
			draw_circle(pos, 4.0, ENEMY, true, -1.0, true)
		if is_instance_valid(_game.player):
			var p := _game.player.global_position
			var look := _game.player.look_dir()
			var heading := Vector2(-look.z, look.x).normalized() * _game.dir
			var center := Vector2(size.x * 0.5 - _game.dir * p.z * _step / Data.TILE, _depth(p.x))
			center.x = clampf(center.x, 13, size.x - 13)
			var side := heading.orthogonal() * 5.0
			var tail := center - heading * 4.0
			draw_circle(center, 7.5, Color("#14342cbd"), true, -1.0, true)
			draw_colored_polygon(PackedVector2Array([center + heading * 7.0, tail + side, tail - side]), Color.WHITE)
		draw_circle(Vector2(17, 18), 4.0, ENEMY, true, -1.0, true)
		draw_string(App.font_bold, Vector2(27, 23), "僵尸 %d" % _enemies.size(), HORIZONTAL_ALIGNMENT_LEFT, 65, 14, UI.PAPER)
		var count := str(ready) if _game.spares_left == 0 else "%d+%d" % [ready, _game.spares_left]
		draw_string(App.font_bold, Vector2(89, 23), "推车 " + count, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 102, 14, UI.GOLD)


## Hold Tab to check damaged units. Projection uses the live camera, even
## if the gardener is looking back towards the house from the opposite gate.
class ConditionBars extends Control:
	var game: Match
	var _occupied: Array[Rect2] = []

	func _bar(pos: Vector3, hp: float, armor: float, friendly: bool) -> void:
		var camera := game.player.camera
		if camera.is_position_behind(pos):
			return
		var point := camera.unproject_position(pos).round()
		if point.x < 34 or point.x > size.x - 34 or point.y < 112 or point.y > size.y - 243:
			return
		if (point.x > size.x - 268 and point.y < 236) or (point.x < 238 and point.y < 159):
			return
		var bounds := Rect2(point - Vector2(31, 6), Vector2(62, 12))
		for other in _occupied:
			if bounds.intersects(other):
				return
		_occupied.append(bounds)
		draw_rect(bounds, Color("#081d1cef"))
		var tint := Color("#97e18d") if friendly else Color("#ff9076")
		var fill := Vector2(58.0 * clampf(hp, 0.0, 1.0), 5 if armor > 0.0 else 8)
		draw_rect(Rect2(bounds.position + Vector2(2, 2), fill), tint)
		if armor > 0.0:
			draw_rect(Rect2(bounds.position + Vector2(2, 8), Vector2(58.0 * armor, 2)), UI.GOLD)

	func _draw() -> void:
		if not is_instance_valid(game) or not is_instance_valid(game.player):
			return
		_occupied.clear()
		for z: ZombieUnit in game.zombies:
			if not is_instance_valid(z) or z.dead or z.dying > 0 or z.submerged:
				continue
			var armor := z.armor / z.max_armor if z.max_armor > 0 else 0.0
			_bar(z.global_position + Vector3.UP * (2.12 * z._scale + z.flying), z.hp / z.max_hp, armor, z.charmed)
		for group in [game.shells, game.plants, game.pads]:
			for p: PlantUnit in group.values():
				if is_instance_valid(p) and not p.dead and p.hp < p.max_hp:
					_bar(p.global_position + Vector3.UP * 1.55, p.hp / p.max_hp, 0, true)


class Reticle extends Control:
	var valid := false
	var aiming := false
	var recovery := 0.0
	var _t := 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(54, 54)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if not visible or not (aiming and valid):
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var col := Color(1, 1, 1, 0.82)
		if aiming:
			col = Color("#9bff7a") if valid else Color("#ff7a68")
		var gap := 6.0
		var ln := 7.0
		var w := 2.0
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(c + d * gap, c + d * (gap + ln), Color("#102620a0"), w + 2.0, true)
			draw_line(c + d * gap, c + d * (gap + ln), col, w, true)
		draw_circle(c, 1.8, col)
		if recovery > 0.0:
			draw_arc(c, 22, -PI * 0.5, PI * 1.5, 42, UI.DEEP, 4.0, true)
			draw_arc(c, 22, -PI * 0.5, TAU * (1.0 - recovery) - PI * 0.5, 42, UI.GOLD, 2.5, true)
		if aiming and valid:
			var r := 15.0 + sin(_t * 5.0) * 1.2
			draw_arc(c, r, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.5), 1.6, true)


class StaminaBar extends Control:
	var ratio := 1.0

	func _ready() -> void:
		custom_minimum_size = Vector2(190, 12)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_ratio(r: float) -> void:
		if ratio == r and visible == (r < 0.995):
			return
		ratio = clamp(r, 0.0, 1.0)
		visible = ratio < 0.995
		queue_redraw()

	func _draw() -> void:
		var bg := Rect2(Vector2.ZERO, size)
		draw_rect(bg, Color(0.03, 0.06, 0.05, 0.7), true)
		var col := Color("#9ad46a") if ratio > 0.3 else Color("#e0a13a")
		draw_rect(Rect2(bg.position + Vector2(2, 2), Vector2((size.x - 4) * ratio, size.y - 4)), col, true)


class SeedCard extends Control:
	signal picked(kind: String)

	var kind := ""
	var display_name := ""
	var cost := 0
	var usable := true
	var cd01 := 0.0
	var cd_left := 0.0
	var affordable := true
	var is_selected := false
	var index := 0
	var _hover := false
	var _bg: StyleBoxFlat
	var _bg_sel: StyleBoxFlat
	var _icon: PlantIcon
	var _overlay := Control.new()

	func _ready() -> void:
		custom_minimum_size = Vector2(98, 126)
		mouse_filter = Control.MOUSE_FILTER_STOP
		_bg = UI.box(Color("#245749"), Color("#558e74"), 11, 1, 4)
		_bg_sel = UI.box(Color("#437850"), UI.GOLD, 11, 3, 6)
		mouse_entered.connect(func() -> void:
			_hover = true
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hover = false
			queue_redraw()
		)

	func setup_icon(icon_kind: String) -> void:
		_icon = PlantIcon.new()
		_icon.kind = icon_kind
		_icon.spin = 0.0
		_icon.position = Vector2(7, 24)
		_icon.size = Vector2(84, 74)
		add_child(_icon)
		# Keep cooldown text above opaque model pixels.
		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_overlay.draw.connect(_cooldown)
		add_child(_overlay)

	func refresh(slot: Dictionary) -> void:
		var seconds := float(slot["cooldown01"]) * float(Data.plant(kind)["recharge"])
		if usable == slot["ready"] and is_selected == slot["selected"] and affordable == slot["affordable"] and cost == slot["cost"] and is_equal_approx(seconds, cd_left):
			return
		usable = slot["ready"]
		cost = slot["cost"]
		cd01 = slot["cooldown01"]
		cd_left = seconds
		affordable = slot["affordable"]
		if is_selected != slot["selected"]:
			is_selected = slot["selected"]
			var tween := create_tween()
			tween.tween_property(self, "position:y", -4.0 if is_selected else 8.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_icon.modulate = Color.WHITE if affordable and usable else Color("#b1bfba99")
		_overlay.queue_redraw()
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				picked.emit(kind)
				accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(_bg_sel if is_selected else _bg, r)
		var txt := UI.PAPER if affordable else Color("#bfd7c8")
		if _hover and affordable:
			draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), Color(1.0, 0.95, 0.78, 0.055))
		UI.sun(self, Vector2(16, 16), 10)
		var price := "?" if kind == "imitater" and cost == 0 and not affordable else str(cost)
		draw_string(App.font_bold, Vector2(28, 22), price, HORIZONTAL_ALIGNMENT_LEFT, 48, 16,
			UI.GOLD if affordable else Color("#ffab98"))
		draw_circle(Vector2(81, 16), 10.5, UI.GOLD if is_selected else UI.DEEP, true, -1.0, true)
		draw_string(App.font_bold, Vector2(71, 21), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, 14,
			UI.INK if is_selected else UI.PAPER)
		draw_line(Vector2(10, 99), Vector2(88, 99), Color("#eeffdc50"), 1)
		draw_string(App.font_bold, Vector2(0, 118), display_name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, txt)

	func _cooldown() -> void:
		if usable:
			return
		var h := 70.0 * clampf(cd01, 0.0, 1.0)
		var countdown := "%.1f" % (ceilf(cd_left * 10.0) / 10.0)
		_overlay.draw_rect(Rect2(8, 26, 82, h), Color("#081d1a9c"))
		_overlay.draw_string_outline(App.font_bold, Vector2(0, 72), countdown, HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, 7, UI.DEEP)
		_overlay.draw_string(App.font_bold, Vector2(0, 72), countdown, HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, UI.PAPER)


# ===========================================================================
# setup
# ===========================================================================

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = App.theme
	add_child(root)

	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = preload("res://shaders/vignette.gdshader")
	_vignette.material = vm
	_vignette.color = Color(1, 1, 1, 0.0)
	root.add_child(_vignette)
	_condition = ConditionBars.new()
	_condition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_condition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_condition.hide()
	root.add_child(_condition)

	_sun = SunPanel.new()
	_sun.position = Vector2(24, 20)
	_sun.size = Vector2(176, 68)
	root.add_child(_sun)

	_coin = CoinBadge.new()
	_coin.position = Vector2(24, 96)
	_coin.size = Vector2(176, 42)
	root.add_child(_coin)

	_wave = WavePanel.new()
	_wave.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wave.position = Vector2(-235, 18)
	_wave.size = Vector2(470, 62)
	root.add_child(_wave)
	_pace = App.title("", 17, UI.PAPER)
	_pace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pace.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pace.position = Vector2(-115, 86)
	_pace.size = Vector2(230, 32)
	_pace.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pace.add_theme_stylebox_override("normal", UI.box(Color("#102e2be0"), UI.BRASS, 13))
	_pace.hide()
	root.add_child(_pace)

	_lanes = LaneMap.new()
	_lanes.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lanes.position = Vector2(-238, 20)
	_lanes.size = Vector2(214, 200)
	root.add_child(_lanes)

	_reticle = Reticle.new()
	_reticle.set_anchors_preset(Control.PRESET_CENTER)
	_reticle.position = Vector2(-27, -27)
	_reticle.size = Vector2(54, 54)
	root.add_child(_reticle)

	var hint_anchor := CenterContainer.new()
	hint_anchor.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_anchor.position = Vector2(-540, -212)
	hint_anchor.size = Vector2(1080, 40)
	hint_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_anchor)
	_hint_panel = PanelContainer.new()
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint_style := UI.box(Color("#0e2925dc"), Color("#b4d6a854"), 16)
	hint_style.content_margin_left = 18
	hint_style.content_margin_right = 18
	hint_style.content_margin_top = 4
	hint_style.content_margin_bottom = 4
	_hint_panel.add_theme_stylebox_override("panel", hint_style)
	hint_anchor.add_child(_hint_panel)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", UI.PAPER)
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.add_theme_color_override("font_outline_color", UI.DEEP)
	_hint_panel.add_child(_hint)
	for idx in 2:
		var gain := App.title("", 24, UI.GOLD)
		gain.add_theme_constant_override("outline_size", 6)
		gain.visible = false
		root.add_child(gain)
		_deltas.append(gain)

	_seed_wrap = Panel.new()
	_seed_wrap.add_theme_stylebox_override("panel", _panel_style())
	_seed_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_seed_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_seed_wrap)

	_stamina = StaminaBar.new()
	_stamina.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_stamina.position = Vector2(-95, -232)
	_stamina.size = Vector2(190, 12)
	root.add_child(_stamina)

	_prompt = Label.new()
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.position = Vector2(-260, 42)
	_prompt.size = Vector2(520, 30)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_override("font", App.font_bold)
	_prompt.add_theme_font_size_override("font_size", 17)
	_prompt.add_theme_color_override("font_color", Color("#f3d58e"))
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.03, 0.9))
	_prompt.text = ""
	root.add_child(_prompt)

	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.position = Vector2(-500, 150)
	_banner.size = Vector2(1000, 70)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_override("font", App.font_bold)
	_banner.add_theme_font_size_override("font_size", 44)
	_banner.add_theme_color_override("font_color", Color("#f2d17e"))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.add_theme_color_override("font_outline_color", Color(0.16, 0.06, 0.02, 0.9))
	_banner.modulate.a = 0.0
	root.add_child(_banner)

	_build_pause()
	_build_end()


func _panel_style() -> StyleBoxFlat:
	return UI.box(UI.DEEP, UI.BRASS, 18, 2, 12)


func bind(m, p) -> void:
	match_ref = m
	player_ref = p
	_condition.game = m
	_condition.hide()
	_pace.hide()
	_next_scan = 0.0
	_next_cooldown = 0.0
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 0.0
	for delta_label in _deltas:
		delta_label.hide()
	_gain_until = [0.0, 0.0]
	_prompt.text = ""
	(_vignette.material as ShaderMaterial).set_shader_parameter("tint", Color.TRANSPARENT)
	_stamina.set_ratio(p.stamina / PlayerController.STAMINA_MAX)
	p.sprint_changed.connect(_stamina.set_ratio)
	_sun.set_balance(m.sun)
	m.sun_changed.connect(_on_sun_changed)
	_coin.shown = App.wallet() + m.stat_coins
	m.coins_changed.connect(_on_coins_changed)
	_build_cards(m)
	m.wave_banner.connect(banner)
	m.state_changed.connect(_on_state)
	_hint.text = m.hint_text()


func _gain(index: int, amount: int) -> void:
	if amount <= 0:
		return
	var label := _deltas[index]
	_amounts[index] = amount + (_amounts[index] if _gain_until[index] > match_ref.time + 0.65 else 0)
	_gain_until[index] = match_ref.time + 1.1
	label.text = "+%d" % _amounts[index]
	label.show()


func _on_sun_changed(balance: int) -> void:
	_gain(0, balance - _sun.shown)
	_sun.set_balance(balance)


func _on_coins_changed(balance: int) -> void:
	_gain(1, balance - _coin.shown)
	_coin.shown = balance


func _build_cards(m) -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	var slots: Array = m.seed_slots()
	var w: int = slots.size() * 104 + 20
	_seed_wrap.size = Vector2(w, 142)
	_seed_wrap.set_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 10)
	var i := 0
	for slot in slots:
		var card := SeedCard.new()
		card.kind = str(slot["kind"])
		card.display_name = str(slot["name"])
		card.cost = int(slot["cost"])
		card.index = i
		card.setup_icon(card.kind)
		card.picked.connect(_on_card)
		_seed_wrap.add_child(card)
		card.position = Vector2(10 + i * 104, 8)
		card.size = Vector2(98, 126)
		_cards.append(card)
		i += 1


func _on_card(kind: String) -> void:
	if match_ref == null:
		return
	match_ref.select_seed(kind)


func _on_state(s: String) -> void:
	if s == "won" or s == "lost":
		_reticle.visible = false


# ===========================================================================
# per-frame refresh
# ===========================================================================

func _context_hint(m: Match) -> String:
	if m.player.climbing:
		return "正在攀爬"
	if Input.is_action_pressed("grid"):
		var goal := "无尽模式" if m.endless else "限时 %s" % fmt_time(m.level.par)
		return "用时 %s    ·    %s    ·    已用推车 %d    ·    击退 %d" % [fmt_time(m.time), goal, m.mowers_used, m.stat_kills]
	return m.hint_text(_prompt.text.is_empty())


func _process(delta: float) -> void:
	if not visible or _pause.visible or _end.visible or not is_instance_valid(match_ref):
		return
	_hint.text = _context_hint(match_ref)
	_condition.visible = Input.is_action_pressed("grid") and not player_ref.climbing
	if _condition.visible:
		_condition.queue_redraw()
	for i in 2:
		var label := _deltas[i]
		if label.visible:
			var left: float = _gain_until[i] - match_ref.time
			label.visible = left > 0.0
			label.modulate.a = clampf(left * 3.0, 0.0, 1.0)
			label.position = Vector2(211, (26 if i == 0 else 89) + 15.0 * left * left)

	# The full slot snapshot contains a dictionary per packet. Rebuild only on
	# actions and while a displayed cooldown is ticking in tenths of a second.
	if (_last_choice != match_ref.selected or _last_sun != match_ref.sun
			or _last_plant_count != match_ref.stat_plants or match_ref.time >= _next_cooldown):
		_last_choice = match_ref.selected
		_last_sun = match_ref.sun
		_last_plant_count = match_ref.stat_plants
		var slots: Array = match_ref.seed_slots()
		_next_cooldown = INF
		for i in mini(_cards.size(), slots.size()):
			var card: SeedCard = _cards[i]
			card.refresh(slots[i])
			if not card.usable:
				_next_cooldown = minf(_next_cooldown, match_ref.time + minf(0.1, card.cd_left))

	var aiming: bool = match_ref.selected != ""
	var recovery: float = match_ref.shove_cd / Match.SHOVE_COOLDOWN
	if _reticle.aiming != aiming or _reticle.valid != match_ref._aim_ok or _reticle.recovery != recovery:
		_reticle.recovery = recovery
		_reticle.aiming = aiming
		_reticle.valid = match_ref._aim_ok
		_reticle.queue_redraw()
	_reticle.visible = match_ref.state == "playing"

	if not is_instance_valid(player_ref):
		return
	_next_scan -= delta
	if _next_scan <= 0.0:
		_next_scan = 1.0 / 15.0
		_wave.refresh(match_ref)
		_pace.visible = match_ref.can_hurry() and (match_ref.stat_plants > 0 or match_ref.wave_index > 0)
		if _pace.visible:
			_pace.text = "布防加速中   ×3" if Input.is_action_pressed("hurry") else "按住 T   加速等待   ×3"
		var danger := _lanes.scan(match_ref, player_ref.global_position)
		var mat := _vignette.material as ShaderMaterial
		mat.set_shader_parameter("tint", Color(0.55, 0.04, 0.02, 0.5 * danger))


func banner(text: String, big: bool) -> void:
	_banner.text = text
	_banner.add_theme_font_size_override("font_size", 52 if big else 34)
	_banner.add_theme_color_override("font_color", Color("#ffd06a") if big else Color("#f2e7cf"))
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2(0.86, 0.86)
	_banner.modulate.a = 0.0
	if _banner_tween and _banner_tween.is_running():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.16)
	_banner_tween.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(1.35 if big else 0.9)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.4)


# ===========================================================================
# pause menu
# ===========================================================================

var _preferences := preload("res://scripts/ui/preferences.gd").new()
var _resume_btn: Button
var _pause_name: Label
var _pause_stats: Label
var _pause_warning: Label
var _confirm: Button
var _confirm_text := ""


func _dialog(layer_root: Control, extent: Vector2) -> Panel:
	layer_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer_root.visible = false
	root.add_child(layer_root)
	var dim := ColorRect.new()
	dim.color = Color("#041515b0")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer_root.add_child(dim)
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = -extent * 0.5
	panel.size = extent
	panel.add_theme_stylebox_override("panel", UI.sheet())
	layer_root.add_child(panel)
	return panel


func _text(parent: Control, caption: String, fs: int, tint: Color, centered := false) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", fs)
	label.add_theme_color_override("font_color", tint)
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _column(parent: Control, pos: Vector2, extent: Vector2, gap: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.position = pos
	v.size = extent
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", gap)
	parent.add_child(v)
	return v


func _button(caption: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(0, 48)
	UI.button(b, primary)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _build_pause() -> void:
	_pause = Control.new()
	var panel := _dialog(_pause, Vector2(880, 502))
	var left := _column(panel, Vector2(36, 22), Vector2(300, 344), 12)
	_pause_name = _text(left, "", 18, UI.GOLD, true)
	var title := App.title("已暂停", 38)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(title)
	_pause_stats = _text(left, "", 17, UI.MINT, true)
	_resume_btn = _button("继续游戏", func() -> void: resume_pressed.emit(), true)
	left.add_child(_resume_btn)
	for caption in ["重新开始本关", "返回关卡选择"]:
		var action := _button(caption, Callable())
		action.pressed.connect(_abandon.bind(action, caption == "重新开始本关"))
		left.add_child(action)
	_pause_warning = _text(left, "", 15, UI.GOLD, true)
	var line := ColorRect.new()
	line.color = Color("#729e8070")
	line.position = Vector2(366, 40)
	line.size = Vector2(1, 298)
	panel.add_child(line)
	var right := _column(panel, Vector2(396, 22), Vector2(448, 336), 14)
	right.add_child(App.title("操作与设置", 23))
	right.add_child(_preferences)
	_preferences.changed.connect(func() -> void: settings_changed.emit())
	var footer := Panel.new()
	footer.position = Vector2(32, 376)
	footer.size = Vector2(816, 94)
	footer.add_theme_stylebox_override("panel", UI.box(Color("#193e36"), Color("#41624e"), 14))
	panel.add_child(footer)
	var instructions := _column(footer, Vector2(8, 4), Vector2(800, 86), 4)
	_text(instructions, "WASD  移动     Shift  冲刺     空格  跳跃     E  拾取或互动     Tab  战况     按住 T  空场加速", 17, UI.PAPER, true)
	_text(instructions, "数字键或滚轮  选卡      左键或 R  种植      Q  铲除      右键或 F  推开      Esc  继续", 17, UI.PAPER, true)


func _reset_confirm() -> void:
	if _confirm:
		_confirm.text = _confirm_text
		_confirm = null
	_pause_warning.text = ""


func _abandon(action: Button, restart: bool) -> void:
	if action != _confirm and (match_ref.stat_plants > 0 or match_ref.stat_coins > 0 or match_ref.wave_index > 0):
		_reset_confirm()
		_confirm = action
		_confirm_text = action.text
		action.text = "确认重新开始" if restart else "确认返回选关"
		_pause_warning.text = "将放弃本局进度和 %d 枚金币" % match_ref.stat_coins if match_ref.stat_coins > 0 else "将放弃本局进度"
		return
	_reset_confirm()
	if restart:
		restart_pressed.emit()
	else:
		menu_pressed.emit()


func set_prompt(text: String) -> void:
	if _prompt.text != text:
		_prompt.text = text


func set_paused(on: bool) -> void:
	_reset_confirm()
	_pause.visible = on
	_hint_panel.visible = not on
	_pace.hide()
	_condition.hide()
	if on:
		_resume_btn.grab_focus()
		_preferences.sync()
		_pause_name.text = match_ref.level.name
		_pause_stats.text = "第 %d 波    ·    %s" % [match_ref.wave_index, fmt_time(match_ref.time)] if match_ref.wave_index > 0 else "准备布防    ·    " + fmt_time(match_ref.time)
		_reticle.visible = false
	elif is_instance_valid(match_ref) and match_ref.state == "playing":
		_reticle.visible = true


# --- Results -------------------------------------------------------------

func _build_end() -> void:
	_end = Control.new()
	var panel := _dialog(_end, Vector2(750, 482))
	var v := _column(panel, Vector2(32, 18), Vector2(686, 440), 14)
	_end_kicker = _text(v, "", 18, UI.MINT, true)
	_end_title = App.title("", 40)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_end_title)
	_end_goals = HBoxContainer.new()
	_end_goals.alignment = BoxContainer.ALIGNMENT_CENTER
	_end_goals.add_theme_constant_override("separation", 8)
	v.add_child(_end_goals)
	for i in 3:
		var reward := VBoxContainer.new()
		reward.custom_minimum_size.x = 196
		reward.add_theme_constant_override("separation", 0)
		_end_goals.add_child(reward)
		_end_stars.append(_text(reward, "★", 43, UI.GOLD, true))
		_end_targets.append(_text(reward, "", 17, UI.PAPER, true))
	var stats := PanelContainer.new()
	var inset := UI.box(Color("#1d453a"), Color("#46725a"), 16)
	inset.content_margin_top = 10
	inset.content_margin_bottom = 10
	stats.add_theme_stylebox_override("panel", inset)
	v.add_child(stats)
	var table := HBoxContainer.new()
	table.add_theme_constant_override("separation", 0)
	stats.add_child(table)
	for caption in ["用时", "击退", "种植", "阳光收入", "金币收入"]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 0)
		table.add_child(cell)
		_text(cell, caption, 16, UI.MINT, true)
		var metric := _text(cell, "", 26, UI.GOLD if caption == "金币收入" else UI.PAPER, true)
		metric.add_theme_font_override("font", App.font_bold)
		_end_metrics.append(metric)
	_end_note = _text(v, "", 18, UI.MINT, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_retry_btn = _button("重玩本关", func() -> void: restart_pressed.emit())
	_next_btn = _button("下一关", func() -> void: next_pressed.emit(), true)
	var reselect := _button("调整卡组", func() -> void: reselect_pressed.emit())
	var back := _button("关卡选择", func() -> void: menu_pressed.emit())
	for button in [back, reselect, _retry_btn, _next_btn]:
		button.custom_minimum_size.x = 154
		row.add_child(button)


func show_end(won: bool, stats: Dictionary) -> void:
	_end.visible = true
	_condition.hide()
	_pace.hide()
	for item in [_wave, _lanes, _stamina, _banner, _seed_wrap, _hint_panel, _reticle, _prompt, _vignette, _sun, _coin]:
		item.hide()
	for label in _deltas:
		label.hide()
	var endless := bool(stats.get("endless", false))
	var waves := int(stats.get("wave", 0))
	var seconds := float(stats.get("time", 0.0))
	var par := float(match_ref.level.par)
	var lane := int(stats.get("lane", 0))
	var record := bool(stats.get("new_record", false))
	var breach := "从左数第 %d 路失守" % lane if lane > 0 else "防线失守"
	var used := int(stats.get("mowers_used", 0))
	_end_kicker.text = match_ref.level.name
	_retry_btn.text = "再来一局" if endless else "重玩本关"
	_end_title.add_theme_color_override("font_color", UI.GOLD if won or endless else Color("#ffa98c"))
	_end_title.text = "草坪安全了！" if won else breach
	if endless:
		_end_title.text = "守到了第 %d 波" % waves if waves > 0 else "防守结束"
		_end_kicker.text += "    ·    " + ("刷新纪录" if record else "本局战报")
		_end_note.text = "最佳纪录  %d 波" % int(stats.get("best", waves))
		if lane > 0:
			_end_note.text += "    ·    " + breach
	elif won:
		var best := float(stats.get("best", seconds))
		_end_note.text = ("刷新最快纪录  " if record else "个人最佳  ") + fmt_time(ceilf(best))
		_end_note.text += "    ·    " + ("全部推车完好" if used == 0 else "已用推车 %d 辆" % used)
	else:
		_end_note.text = "第 %d 波    ·    留意小地图上的红色路线，靠近后按 F 推开敌人" % waves
	var objectives := ["守住庭院", "未使用推车", "%s 内通关" % fmt_time(par)]
	var achieved := [won, won and used == 0, won and seconds <= par]
	if _end_tween:
		_end_tween.kill()
	_end.modulate.a = 0.0
	_end_tween = create_tween().set_parallel()
	_end_tween.tween_property(_end, "modulate:a", 1.0, 0.22)
	_end_goals.visible = won
	for i in 3:
		var star: Label = _end_stars[i]
		star.text = "★" if achieved[i] else "☆"
		star.add_theme_color_override("font_color", UI.GOLD if achieved[i] else UI.MINT)
		_end_targets[i].text = objectives[i]
		_end_targets[i].add_theme_color_override("font_color", UI.PAPER if achieved[i] else UI.MINT)
		star.modulate.a = 1.0
		if achieved[i] and not App.settings.steady:
			star.modulate.a = 0.0
			_end_tween.tween_property(star, "modulate:a", 1.0, 0.18).set_delay(0.12 + 0.12 * i)
	var totals := [fmt_time(ceilf(seconds)), str(stats.get("kills", 0)), str(stats.get("plants", 0)), str(stats.get("sun", 0)), "+%d" % int(stats.get("coins", 0))]
	for i in totals.size():
		_end_metrics[i].text = totals[i]
	_next_btn.visible = bool(stats.get("has_next", false)) and won
	UI.button(_retry_btn, not _next_btn.visible)
	if _next_btn.visible:
		_next_btn.grab_focus()
	else:
		_retry_btn.grab_focus()


func hide_end() -> void:
	_end.visible = false
	for item in [_wave, _lanes, _banner, _seed_wrap, _hint_panel, _reticle, _prompt, _vignette, _sun, _coin]:
		item.show()


func fmt_time(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]
