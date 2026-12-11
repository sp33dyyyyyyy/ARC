class_name UIKit
extends RefCounted
## Minimal black-and-white UI theme with transparent panels and rounded controls,
## plus vector icons drawn in code (no image assets needed).

static func flat(bg: Color, radius: int = 14, border: Color = Color(1, 1, 1, 0.14), bw: int = 1, margin: float = 12.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.6
	s.content_margin_bottom = margin * 0.6
	s.anti_aliasing = true
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 19
	var white := Color(1, 1, 1)
	var dim := Color(1, 1, 1, 0.6)
	t.set_stylebox("panel", "Panel", flat(Color(0, 0, 0, 0.66), 20, Color(1, 1, 1, 0.12), 1, 16))
	t.set_stylebox("panel", "PanelContainer", flat(Color(0, 0, 0, 0.66), 20, Color(1, 1, 1, 0.12), 1, 16))
	for state in ["normal", "focus"]:
		t.set_stylebox(state, "Button", flat(Color(1, 1, 1, 0.07), 12))
	t.set_stylebox("hover", "Button", flat(Color(1, 1, 1, 0.15), 12, Color(1, 1, 1, 0.3)))
	t.set_stylebox("pressed", "Button", flat(Color(1, 1, 1, 0.9), 12, Color(1, 1, 1, 1)))
	t.set_stylebox("disabled", "Button", flat(Color(1, 1, 1, 0.03), 12, Color(1, 1, 1, 0.06)))
	t.set_color("font_color", "Button", white)
	t.set_color("font_hover_color", "Button", white)
	t.set_color("font_focus_color", "Button", white)
	t.set_color("font_pressed_color", "Button", Color(0, 0, 0))
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	for cls in ["OptionButton", "CheckButton", "CheckBox"]:
		t.set_stylebox("normal", cls, flat(Color(1, 1, 1, 0.07), 12))
		t.set_stylebox("hover", cls, flat(Color(1, 1, 1, 0.15), 12))
		t.set_stylebox("pressed", cls, flat(Color(1, 1, 1, 0.2), 12))
		t.set_stylebox("focus", cls, flat(Color(1, 1, 1, 0.07), 12))
		t.set_color("font_color", cls, white)
		t.set_color("font_pressed_color", cls, white)
		t.set_color("font_hover_color", cls, white)
	t.set_stylebox("normal", "LineEdit", flat(Color(1, 1, 1, 0.08), 12, Color(1, 1, 1, 0.2)))
	t.set_stylebox("focus", "LineEdit", flat(Color(1, 1, 1, 0.12), 12, Color(1, 1, 1, 0.6)))
	t.set_color("font_color", "LineEdit", white)
	t.set_color("font_placeholder_color", "LineEdit", dim)
	t.set_color("caret_color", "LineEdit", white)
	t.set_color("font_color", "Label", white)
	var slider := StyleBoxFlat.new()
	slider.bg_color = Color(1, 1, 1, 0.18)
	slider.set_corner_radius_all(4)
	slider.content_margin_top = 3
	slider.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", slider)
	var area := slider.duplicate() as StyleBoxFlat
	area.bg_color = Color(1, 1, 1, 0.85)
	t.set_stylebox("grabber_area", "HSlider", area)
	t.set_stylebox("grabber_area_highlight", "HSlider", area)
	t.set_icon("grabber", "HSlider", circle_texture(22, Color(1, 1, 1)))
	t.set_icon("grabber_highlight", "HSlider", circle_texture(26, Color(1, 1, 1)))
	t.set_stylebox("tab_selected", "TabContainer", flat(Color(1, 1, 1, 0.9), 12, Color(1, 1, 1, 1), 0, 14))
	t.set_stylebox("tab_unselected", "TabContainer", flat(Color(1, 1, 1, 0.06), 12, Color(1, 1, 1, 0.1), 1, 14))
	t.set_stylebox("tab_hovered", "TabContainer", flat(Color(1, 1, 1, 0.15), 12, Color(1, 1, 1, 0.2), 1, 14))
	t.set_stylebox("panel", "TabContainer", flat(Color(0, 0, 0, 0.0), 0, Color(0, 0, 0, 0), 0, 8))
	t.set_color("font_selected_color", "TabContainer", Color(0, 0, 0))
	t.set_color("font_unselected_color", "TabContainer", white)
	t.set_color("font_hovered_color", "TabContainer", white)
	t.set_stylebox("panel", "PopupMenu", flat(Color(0.05, 0.05, 0.06, 0.96), 12, Color(1, 1, 1, 0.2), 1, 10))
	t.set_color("font_color", "PopupMenu", white)
	t.set_color("font_hover_color", "PopupMenu", Color(0, 0, 0))
	t.set_stylebox("hover", "PopupMenu", flat(Color(1, 1, 1, 0.9), 8))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("h_separation", "GridContainer", 10)
	t.set_constant("v_separation", "GridContainer", 10)
	return t

static func circle_texture(size: int, color: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(size * 0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(color, a))
	return ImageTexture.create_from_image(img)

static func label(text: String, size: int = 19, color: Color = Color(1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func button(text: String, cb: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		Sfx.play2d("ui_click", -8.0)
		cb.call())
	return b

## A labelled slider row. Returns the HBox; the slider is its last child.
static func slider_row(text: String, min_v: float, max_v: float, step: float, value: float, cb: Callable, fmt: String = "%.2f") -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := label(text)
	l.custom_minimum_size = Vector2(230, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(200, 40)
	s.focus_mode = Control.FOCUS_NONE
	var val := label(fmt % value, 17, Color(1, 1, 1, 0.7))
	val.custom_minimum_size = Vector2(70, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v):
		val.text = fmt % v
		cb.call(v))
	row.add_child(s)
	row.add_child(val)
	return row

static func check_row(text: String, value: bool, cb: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := label(text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var c := CheckButton.new()
	c.button_pressed = value
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(v): cb.call(v))
	row.add_child(c)
	return row

static func option_row(text: String, options: Array, selected: int, cb: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := label(text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var o := OptionButton.new()
	for opt in options:
		o.add_item(str(opt))
	o.selected = selected
	o.custom_minimum_size = Vector2(200, 44)
	o.focus_mode = Control.FOCUS_NONE
	o.item_selected.connect(func(i): cb.call(i))
	row.add_child(o)
	return row

# ------------------------------------------------------------------ vector icons

static func icon(ci: CanvasItem, name: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(2.0, r * 0.12)
	match name:
		"attack":
			ci.draw_arc(c, r * 0.55, 0, TAU, 28, col, w, true)
			for a in 4:
				var d := Vector2.from_angle(a * PI / 2.0)
				ci.draw_line(c + d * r * 0.3, c + d * r * 0.85, col, w, true)
			ci.draw_circle(c, w * 0.8, col)
		"jump":
			ci.draw_line(c + Vector2(0, r * 0.55), c + Vector2(0, -r * 0.45), col, w, true)
			ci.draw_line(c + Vector2(-r * 0.4, -r * 0.05), c + Vector2(0, -r * 0.5), col, w, true)
			ci.draw_line(c + Vector2(r * 0.4, -r * 0.05), c + Vector2(0, -r * 0.5), col, w, true)
		"crouch":
			ci.draw_line(c + Vector2(-r * 0.4, -r * 0.25), c + Vector2(0, r * 0.2), col, w, true)
			ci.draw_line(c + Vector2(r * 0.4, -r * 0.25), c + Vector2(0, r * 0.2), col, w, true)
			ci.draw_line(c + Vector2(-r * 0.45, r * 0.5), c + Vector2(r * 0.45, r * 0.5), col, w, true)
		"reload":
			ci.draw_arc(c, r * 0.48, -PI * 0.3, PI * 1.45, 24, col, w, true)
			var tip := c + Vector2.from_angle(-PI * 0.3) * r * 0.48
			ci.draw_line(tip, tip + Vector2(-r * 0.3, -r * 0.08), col, w, true)
			ci.draw_line(tip, tip + Vector2(-r * 0.02, r * 0.3), col, w, true)
		"interact":
			ci.draw_arc(c, r * 0.5, 0, TAU, 24, col, w, true)
			ci.draw_circle(c, r * 0.16, col)
		"menu":
			for yy in 3:
				for xx in 3:
					ci.draw_rect(Rect2(c + Vector2((xx - 1) * r * 0.42 - r * 0.12, (yy - 1) * r * 0.42 - r * 0.12), Vector2(r * 0.24, r * 0.24)), col)
		"camera":
			ci.draw_rect(Rect2(c - Vector2(r * 0.55, r * 0.35), Vector2(r * 0.8, r * 0.7)), col, false, w)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.3, 0), c + Vector2(r * 0.65, -r * 0.3), c + Vector2(r * 0.65, r * 0.3)]), col)
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.35, -r * 0.4), Vector2(r * 0.22, r * 0.8)), col)
			ci.draw_rect(Rect2(c + Vector2(r * 0.13, -r * 0.4), Vector2(r * 0.22, r * 0.8)), col)
		"play":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.3, -r * 0.42), c + Vector2(r * 0.45, 0), c + Vector2(-r * 0.3, r * 0.42)]), col)
		"slowmo":
			ci.draw_arc(c, r * 0.5, 0, TAU, 24, col, w, true)
			ci.draw_line(c, c + Vector2(0, -r * 0.32), col, w, true)
			ci.draw_line(c, c + Vector2(r * 0.25, r * 0.1), col, w, true)
		"plus":
			ci.draw_line(c + Vector2(-r * 0.4, 0), c + Vector2(r * 0.4, 0), col, w, true)
			ci.draw_line(c + Vector2(0, -r * 0.4), c + Vector2(0, r * 0.4), col, w, true)
		"minus":
			ci.draw_line(c + Vector2(-r * 0.4, 0), c + Vector2(r * 0.4, 0), col, w, true)
		"rotate":
			ci.draw_arc(c, r * 0.45, 0.3, TAU - 0.6, 24, col, w, true)
			var t2 := c + Vector2.from_angle(TAU - 0.6) * r * 0.45
			ci.draw_line(t2, t2 + Vector2(-r * 0.05, -r * 0.3), col, w, true)
		"freeze":
			for a in 3:
				var d2 := Vector2.from_angle(a * PI / 3.0)
				ci.draw_line(c - d2 * r * 0.5, c + d2 * r * 0.5, col, w, true)
		"throw":
			ci.draw_line(c + Vector2(-r * 0.4, r * 0.4), c + Vector2(r * 0.4, -r * 0.4), col, w, true)
			ci.draw_line(c + Vector2(r * 0.4, -r * 0.4), c + Vector2(0.0, -r * 0.4), col, w, true)
			ci.draw_line(c + Vector2(r * 0.4, -r * 0.4), c + Vector2(r * 0.4, 0.0), col, w, true)
		"close":
			ci.draw_line(c + Vector2(-r * 0.35, -r * 0.35), c + Vector2(r * 0.35, r * 0.35), col, w, true)
			ci.draw_line(c + Vector2(r * 0.35, -r * 0.35), c + Vector2(-r * 0.35, r * 0.35), col, w, true)
		_:
			ci.draw_circle(c, r * 0.2, col)
