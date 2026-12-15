extends RefCounted

## Enamel panels, printed seed labels and brass fixtures shared by the garden UI.
const PAPER := Color("#fff1c5")
const INK := Color("#203d35")
const GOLD := Color("#ffd373")
const MINT := Color("#b7dac5")
const BRASS := Color("#bc985a")
const LEAF := Color("#174337")
const DEEP := Color("#102e2b")


static func box(fill: Color, edge: Color, radius := 14, border := 1, depth := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border)
	sb.border_color = edge
	if depth > 0:
		sb.shadow_color = Color("#05151388")
		sb.shadow_size = depth
		sb.shadow_offset = Vector2(0, 3)
	return sb


static func sheet() -> StyleBoxFlat:
	var sb := box(DEEP, BRASS, 24, 2, 20)
	sb.border_width_bottom = 5
	return sb


static func button(b: Button, primary := false) -> void:
	var normal := box(GOLD if primary else Color("#265447"), Color("#bd873e") if primary else Color("#61917c"), 12, 1, 4)
	normal.border_width_bottom = 4
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#ffe797") if primary else Color("#37775e")
	hover.border_color = GOLD
	var down := box(Color("#ecb75f"), Color("#fff3c9"), 12, 2)
	var focus := box(Color.TRANSPARENT, PAPER, 12, 2)
	focus.set_expand_margin_all(2)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("hover_pressed", down)
	b.add_theme_stylebox_override("disabled", box(Color("#263e38"), Color("#49675d"), 12))
	b.add_theme_color_override("font_color", INK if primary else PAPER)
	b.add_theme_color_override("font_hover_color", INK if primary else Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("#adbfac"))
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_hover_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", INK if primary else PAPER)
	b.add_theme_font_override("font", App.font_bold)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func sun(c: Control, pos: Vector2, radius: float, phase := 0.0) -> void:
	var rays := PackedVector2Array()
	for i in range(20):
		rays.append(pos + Vector2.from_angle(phase + i * PI / 10) * radius * (1.0 if i % 2 == 0 else 0.68))
	c.draw_colored_polygon(rays, Color("#ec9c28"))
	c.draw_circle(pos, radius * 0.66, Color("#ffc142"), true, -1.0, true)
	c.draw_circle(pos - Vector2.ONE * radius * 0.09, radius * 0.51, Color("#ffec8a"), true, -1.0, true)
	c.draw_arc(pos, radius * 0.4, 3.5, 4.9, 10, Color("#fffad4"), maxf(radius * 0.08, 1.0), true)


class Medallion extends Control:
	var tint := Color("#6fb998")

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(c.x, c.y) * 0.95
		for i in 12:
			draw_circle(c, r * (1.0 - i * 0.057), Color(tint, 0.085), true, -1.0, true)
		for side in [-1.0, 1.0]:
			var a: float = PI * 0.5 * side
			draw_arc(c, r, a - 1.46, a + 1.46, 64, Color("#d1bb7766"), 1.4, true)
			var p := c + Vector2(r * side, 0)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 0), p + Vector2(0, -9), p + Vector2(4, 0), p + Vector2(0, 9)]), Color("#ffe098"))


static func medallion(parent: Control, area: Rect2) -> void:
	var disc := Medallion.new()
	disc.position = area.position
	disc.size = area.size
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(disc)
