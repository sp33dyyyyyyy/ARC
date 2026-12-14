class_name UIKit
extends RefCounted
## Industrial black / white / dark-grey UI kit: thin 1 px borders, small corner
## radius, semi-transparent dark panels, Barlow typography, thin monochrome vector
## icons drawn in code, and a few ready-made widgets (rows, sections, confirmation).
## Controls honour Settings "ui_scale" and "high_contrast".

const BG := Color(0.045, 0.05, 0.055, 0.88)
const BG_SOLID := Color(0.06, 0.065, 0.07, 0.98)
const LINE := Color(1, 1, 1, 0.16)
const LINE_HI := Color(1, 1, 1, 0.45)
const TEXT := Color(0.94, 0.94, 0.93)
const DIM := Color(1, 1, 1, 0.55)
const R := 3          # corner radius

static var _font: Font
static var _font_head: Font

static func font() -> Font:
	if _font == null:
		_font = load("res://assets/fonts/Barlow-Regular.ttf")
	return _font

static func font_head() -> Font:
	if _font_head == null:
		_font_head = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	return _font_head

static func flat(bg: Color, radius: int = R, border: Color = LINE, bw: int = 1, margin: float = 10.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.5
	s.content_margin_bottom = margin * 0.5
	s.anti_aliasing = true
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	var hc := bool(Settings.g("high_contrast", false))
	var line := Color(1, 1, 1, 0.5) if hc else LINE
	var white := Color(1, 1, 1) if hc else TEXT
	t.default_font_size = int(round(18.0 * float(Settings.g("ui_scale", 1.0))))
	var bg := Color(0, 0, 0, 0.96) if hc else BG
	t.set_stylebox("panel", "Panel", flat(bg, R, line, 1, 12))
	t.set_stylebox("panel", "PanelContainer", flat(bg, R, line, 1, 12))
	for state in ["normal", "focus"]:
		t.set_stylebox(state, "Button", flat(Color(1, 1, 1, 0.06), R, line))
	t.set_stylebox("hover", "Button", flat(Color(1, 1, 1, 0.13), R, LINE_HI))
	t.set_stylebox("pressed", "Button", flat(Color(1, 1, 1, 0.92), R, Color(1, 1, 1, 1)))
	t.set_stylebox("disabled", "Button", flat(Color(1, 1, 1, 0.025), R, Color(1, 1, 1, 0.06)))
	t.set_color("font_color", "Button", white)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", white)
	t.set_color("font_pressed_color", "Button", Color(0, 0, 0))
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.28))
	for cls in ["OptionButton", "CheckButton", "CheckBox"]:
		t.set_stylebox("normal", cls, flat(Color(1, 1, 1, 0.06), R, line))
		t.set_stylebox("hover", cls, flat(Color(1, 1, 1, 0.13), R, LINE_HI))
		t.set_stylebox("pressed", cls, flat(Color(1, 1, 1, 0.16), R, LINE_HI))
		t.set_stylebox("focus", cls, flat(Color(1, 1, 1, 0.06), R, line))
		t.set_color("font_color", cls, white)
		t.set_color("font_pressed_color", cls, white)
		t.set_color("font_hover_color", cls, Color.WHITE)
	t.set_stylebox("normal", "LineEdit", flat(Color(1, 1, 1, 0.07), R, line))
	t.set_stylebox("focus", "LineEdit", flat(Color(1, 1, 1, 0.1), R, LINE_HI))
	t.set_color("font_color", "LineEdit", white)
	t.set_color("font_placeholder_color", "LineEdit", DIM)
	t.set_color("caret_color", "LineEdit", Color.WHITE)
	t.set_color("font_color", "Label", white)
	var slider := StyleBoxFlat.new()
	slider.bg_color = Color(1, 1, 1, 0.16)
	slider.set_corner_radius_all(1)
	slider.content_margin_top = 2
	slider.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", slider)
	var area := slider.duplicate() as StyleBoxFlat
	area.bg_color = Color(1, 1, 1, 0.85)
	t.set_stylebox("grabber_area", "HSlider", area)
	t.set_stylebox("grabber_area_highlight", "HSlider", area)
	t.set_icon("grabber", "HSlider", rect_texture(14, 26, Color.WHITE))
	t.set_icon("grabber_highlight", "HSlider", rect_texture(16, 30, Color.WHITE))
	t.set_stylebox("tab_selected", "TabContainer", flat(Color(1, 1, 1, 0.92), R, Color.WHITE, 0, 14))
	t.set_stylebox("tab_unselected", "TabContainer", flat(Color(1, 1, 1, 0.05), R, LINE, 1, 14))
	t.set_stylebox("tab_hovered", "TabContainer", flat(Color(1, 1, 1, 0.13), R, LINE_HI, 1, 14))
	t.set_stylebox("panel", "TabContainer", flat(Color(0, 0, 0, 0.0), 0, Color(0, 0, 0, 0), 0, 8))
	t.set_color("font_selected_color", "TabContainer", Color(0, 0, 0))
	t.set_color("font_unselected_color", "TabContainer", white)
	t.set_color("font_hovered_color", "TabContainer", Color.WHITE)
	t.set_stylebox("panel", "PopupMenu", flat(BG_SOLID, R, LINE_HI, 1, 8))
	t.set_color("font_color", "PopupMenu", white)
	t.set_color("font_hover_color", "PopupMenu", Color(0, 0, 0))
	t.set_stylebox("hover", "PopupMenu", flat(Color(1, 1, 1, 0.9), 2))
	var scroll := StyleBoxFlat.new()
	scroll.bg_color = Color(1, 1, 1, 0.0)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(1, 1, 1, 0.3)
	grab.set_corner_radius_all(2)
	t.set_stylebox("scroll", "VScrollBar", scroll)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 8)
	t.set_constant("h_separation", "GridContainer", 8)
	t.set_constant("v_separation", "GridContainer", 8)
	return t

static func rect_texture(w: int, h: int, color: Color) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return ImageTexture.create_from_image(img)

static func circle_texture(size: int, color: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(size * 0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(color, a))
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------------------ widgets

static func label(text: String, size: int = 18, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func heading(text: String, size: int = 22) -> Label:
	var l := label(text.to_upper(), size, Color.WHITE)
	l.add_theme_font_override("font", font_head())
	return l

## Small caption above a group of rows.
static func section(text: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var l := label(text.to_upper(), 15, DIM)
	l.add_theme_font_override("font", font_head())
	box.add_child(l)
	var line := ColorRect.new()
	line.color = LINE
	line.custom_minimum_size = Vector2(0, 1)
	box.add_child(line)
	return box

static func panel(bg: Color = BG) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(bg, R, LINE, 1, 12))
	return p

static func _press_feedback(b: Control) -> void:
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	if b is BaseButton:
		(b as BaseButton).button_down.connect(func(): b.scale = Vector2(0.97, 0.97))
		(b as BaseButton).button_up.connect(func(): b.scale = Vector2.ONE)

static func button(text: String, cb: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		Sfx.play2d("ui_click", -8.0)
		cb.call())
	_press_feedback(b)
	return b

## Square button with a thin vector icon (and an optional tooltip-like caption).
static func icon_button(icon_name: String, cb: Callable, size: float = 44.0) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		Sfx.play2d("ui_click", -8.0)
		cb.call())
	var ic := Control.new()
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func():
		var col: Color = Color.BLACK if b.button_pressed or b.get_draw_mode() == BaseButton.DRAW_PRESSED else Color.WHITE
		icon(ic, icon_name, ic.size * 0.5, minf(ic.size.x, ic.size.y) * 0.5, col))
	b.add_child(ic)
	b.button_down.connect(func(): ic.queue_redraw())
	b.button_up.connect(func(): ic.queue_redraw())
	_press_feedback(b)
	return b

## A labelled slider row. The slider is the row's middle child.
static func slider_row(text: String, min_v: float, max_v: float, step: float, value: float, cb: Callable, fmt: String = "%.2f") -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := label(text)
	l.custom_minimum_size = Vector2(210, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(180, 38)
	s.focus_mode = Control.FOCUS_NONE
	var val := label(fmt % value, 16, DIM)
	val.custom_minimum_size = Vector2(64, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	var o := OptionButton.new()
	for opt in options:
		o.add_item(str(opt))
	o.selected = selected
	o.custom_minimum_size = Vector2(190, 40)
	o.focus_mode = Control.FOCUS_NONE
	o.item_selected.connect(func(i): cb.call(i))
	row.add_child(o)
	return row

## Modal confirmation. `host` is any Control in the UI tree; the dialog frees itself.
static func confirm(host: Control, title: String, text: String, yes_label: String, on_yes: Callable) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(dim)
	var p := panel(BG_SOLID)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(400, 0)
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(heading(title))
	var t := label(text, 17, DIM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(370, 0)
	v.add_child(t)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(h)
	h.add_child(button("Cancel", func(): dim.queue_free(), 110))
	h.add_child(button(yes_label, func():
		dim.queue_free()
		on_yes.call(), 140))
	# centre after layout
	p.resized.connect(func(): p.position = (dim.size - p.size) * 0.5)
	dim.resized.connect(func(): p.position = (dim.size - p.size) * 0.5)

# ------------------------------------------------------------------ vector icons (thin line style)

static func icon(ci: CanvasItem, name: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(1.6, r * 0.075)
	match name:
		"attack":
			ci.draw_arc(c, r * 0.58, 0, TAU, 28, col, w, true)
			ci.draw_circle(c, r * 0.26, col)
		"aim":
			ci.draw_arc(c, r * 0.5, 0, TAU, 28, col, w, true)
			ci.draw_line(c + Vector2(-r * 0.8, 0), c + Vector2(-r * 0.25, 0), col, w, true)
			ci.draw_line(c + Vector2(r * 0.25, 0), c + Vector2(r * 0.8, 0), col, w, true)
			ci.draw_line(c + Vector2(0, -r * 0.8), c + Vector2(0, -r * 0.25), col, w, true)
			ci.draw_line(c + Vector2(0, r * 0.25), c + Vector2(0, r * 0.8), col, w, true)
		"sprint":
			ci.draw_line(c + Vector2(-r * 0.4, -r * 0.45), c + Vector2(r * 0.1, 0), col, w, true)
			ci.draw_line(c + Vector2(-r * 0.4, r * 0.45), c + Vector2(r * 0.1, 0), col, w, true)
			ci.draw_line(c + Vector2(0, -r * 0.45), c + Vector2(r * 0.5, 0), col, w, true)
			ci.draw_line(c + Vector2(0, r * 0.45), c + Vector2(r * 0.5, 0), col, w, true)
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
			ci.draw_circle(c, r * 0.14, col)
		"menu":
			for yy in 3:
				ci.draw_line(c + Vector2(-r * 0.45, (yy - 1) * r * 0.38), c + Vector2(r * 0.45, (yy - 1) * r * 0.38), col, w, true)
		"grid":
			for yy in 2:
				for xx in 2:
					ci.draw_rect(Rect2(c + Vector2((xx - 1) * r * 0.5 + r * 0.06, (yy - 1) * r * 0.5 + r * 0.06), Vector2(r * 0.38, r * 0.38)), col, false, w)
		"camera":
			ci.draw_rect(Rect2(c - Vector2(r * 0.55, r * 0.35), Vector2(r * 0.8, r * 0.7)), col, false, w)
			ci.draw_polyline(PackedVector2Array([c + Vector2(r * 0.25, -r * 0.1), c + Vector2(r * 0.62, -r * 0.3), c + Vector2(r * 0.62, r * 0.3), c + Vector2(r * 0.25, r * 0.1)]), col, w, true)
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.32, -r * 0.4), Vector2(r * 0.2, r * 0.8)), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(r * 0.12, -r * 0.4), Vector2(r * 0.2, r * 0.8)), col, false, w)
		"play":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.3, -r * 0.42), c + Vector2(r * 0.45, 0), c + Vector2(-r * 0.3, r * 0.42), c + Vector2(-r * 0.3, -r * 0.42)]), col, w, true)
		"slowmo":
			ci.draw_arc(c, r * 0.5, 0, TAU, 24, col, w, true)
			ci.draw_line(c, c + Vector2(0, -r * 0.32), col, w, true)
			ci.draw_line(c, c + Vector2(r * 0.25, r * 0.1), col, w, true)
		"snow":
			for a in 3:
				var d2 := Vector2.from_angle(a * PI / 3.0)
				ci.draw_line(c - d2 * r * 0.5, c + d2 * r * 0.5, col, w, true)
		"freeze":
			for a in 3:
				var d2 := Vector2.from_angle(a * PI / 3.0)
				ci.draw_line(c - d2 * r * 0.5, c + d2 * r * 0.5, col, w, true)
		"plus":
			ci.draw_line(c + Vector2(-r * 0.4, 0), c + Vector2(r * 0.4, 0), col, w, true)
			ci.draw_line(c + Vector2(0, -r * 0.4), c + Vector2(0, r * 0.4), col, w, true)
		"minus":
			ci.draw_line(c + Vector2(-r * 0.4, 0), c + Vector2(r * 0.4, 0), col, w, true)
		"rotate":
			ci.draw_arc(c, r * 0.45, 0.3, TAU - 0.6, 24, col, w, true)
			var t2 := c + Vector2.from_angle(TAU - 0.6) * r * 0.45
			ci.draw_line(t2, t2 + Vector2(-r * 0.05, -r * 0.3), col, w, true)
			ci.draw_line(t2, t2 + Vector2(-r * 0.3, -r * 0.05), col, w, true)
		"rotate_l":
			ci.draw_arc(c, r * 0.45, PI + 0.3, TAU + PI - 0.6, 24, col, w, true)
			var t3 := c + Vector2.from_angle(PI + 0.3) * r * 0.45
			ci.draw_line(t3, t3 + Vector2(r * 0.05, -r * 0.3), col, w, true)
			ci.draw_line(t3, t3 + Vector2(r * 0.3, -r * 0.05), col, w, true)
		"throw":
			ci.draw_line(c + Vector2(-r * 0.4, r * 0.4), c + Vector2(r * 0.4, -r * 0.4), col, w, true)
			ci.draw_line(c + Vector2(r * 0.4, -r * 0.4), c + Vector2(0.0, -r * 0.4), col, w, true)
			ci.draw_line(c + Vector2(r * 0.4, -r * 0.4), c + Vector2(r * 0.4, 0.0), col, w, true)
		"close":
			ci.draw_line(c + Vector2(-r * 0.35, -r * 0.35), c + Vector2(r * 0.35, r * 0.35), col, w, true)
			ci.draw_line(c + Vector2(r * 0.35, -r * 0.35), c + Vector2(-r * 0.35, r * 0.35), col, w, true)
		"check":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.4, 0), c + Vector2(-r * 0.1, r * 0.3), c + Vector2(r * 0.45, -r * 0.35)]), col, w, true)
		"undo":
			ci.draw_arc(c + Vector2(0, r * 0.05), r * 0.4, PI, TAU + PI * 0.5, 20, col, w, true)
			ci.draw_line(c + Vector2(-r * 0.4, r * 0.05), c + Vector2(-r * 0.6, -r * 0.25), col, w, true)
			ci.draw_line(c + Vector2(-r * 0.4, r * 0.05), c + Vector2(-r * 0.12, -r * 0.2), col, w, true)
		"search":
			ci.draw_arc(c + Vector2(-r * 0.1, -r * 0.1), r * 0.32, 0, TAU, 20, col, w, true)
			ci.draw_line(c + Vector2(r * 0.12, r * 0.12), c + Vector2(r * 0.5, r * 0.5), col, w, true)
		"star":
			var pts := PackedVector2Array()
			for i in 11:
				var rr := r * (0.5 if i % 2 == 0 else 0.22)
				pts.append(c + Vector2.from_angle(-PI * 0.5 + i * PI / 5.0) * rr)
			ci.draw_polyline(pts, col, w, true)
		"star_fill":
			var pts2 := PackedVector2Array()
			for i in 10:
				var rr2 := r * (0.5 if i % 2 == 0 else 0.22)
				pts2.append(c + Vector2.from_angle(-PI * 0.5 + i * PI / 5.0) * rr2)
			ci.draw_colored_polygon(pts2, col)
		"clock":
			ci.draw_arc(c, r * 0.5, 0, TAU, 24, col, w, true)
			ci.draw_line(c, c + Vector2(0, -r * 0.32), col, w, true)
			ci.draw_line(c, c + Vector2(r * 0.22, 0), col, w, true)
		"gear":
			ci.draw_arc(c, r * 0.22, 0, TAU, 20, col, w, true)
			ci.draw_arc(c, r * 0.46, 0, TAU, 28, col, w, true)
			for a in 8:
				var d3 := Vector2.from_angle(a * PI / 4.0)
				ci.draw_line(c + d3 * r * 0.46, c + d3 * r * 0.64, col, w * 1.8, true)
		"trash":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.3, -r * 0.2), Vector2(r * 0.6, r * 0.7)), col, false, w)
			ci.draw_line(c + Vector2(-r * 0.42, -r * 0.2), c + Vector2(r * 0.42, -r * 0.2), col, w, true)
			ci.draw_line(c + Vector2(-r * 0.12, -r * 0.2), c + Vector2(-r * 0.12, -r * 0.4), col, w, true)
			ci.draw_line(c + Vector2(r * 0.12, -r * 0.2), c + Vector2(r * 0.12, -r * 0.4), col, w, true)
		"save":
			ci.draw_rect(Rect2(c - Vector2(r * 0.45, r * 0.45), Vector2(r * 0.9, r * 0.9)), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.25, -r * 0.45), Vector2(r * 0.5, r * 0.28)), col, false, w)
		"layout":
			ci.draw_rect(Rect2(c - Vector2(r * 0.5, r * 0.4), Vector2(r, r * 0.8)), col, false, w)
			ci.draw_line(c + Vector2(-r * 0.5, 0), c + Vector2(r * 0.1, 0), col, w, true)
			ci.draw_line(c + Vector2(r * 0.1, -r * 0.4), c + Vector2(r * 0.1, r * 0.4), col, w, true)
		"arrow_l":
			ci.draw_polyline(PackedVector2Array([c + Vector2(r * 0.15, -r * 0.35), c + Vector2(-r * 0.2, 0), c + Vector2(r * 0.15, r * 0.35)]), col, w, true)
		"arrow_r":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.15, -r * 0.35), c + Vector2(r * 0.2, 0), c + Vector2(-r * 0.15, r * 0.35)]), col, w, true)
		_:
			ci.draw_circle(c, r * 0.2, col)

## Thin monochrome icon for an item id (hotbar).
static func item_icon(ci: CanvasItem, id: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(1.5, r * 0.07)
	match id:
		"pistol":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, -r * 0.2), c + Vector2(r * 0.65, -r * 0.2), c + Vector2(r * 0.65, r * 0.02), c + Vector2(r * 0.12, r * 0.02), c + Vector2(r * 0.12, r * 0.65), c + Vector2(-r * 0.2, r * 0.65), c + Vector2(-r * 0.2, r * 0.02), c + Vector2(-r * 0.7, r * 0.02), c + Vector2(-r * 0.7, -r * 0.2)]), col, w, true)
		"knife":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.65, r * 0.35), c + Vector2(r * 0.6, -r * 0.55), c + Vector2(r * 0.1, r * 0.05), c + Vector2(-r * 0.2, r * 0.2)]), col, w, true)
			ci.draw_line(c + Vector2(-r * 0.2, r * 0.2), c + Vector2(-r * 0.7, r * 0.55), col, w * 1.6, true)
		"bat":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, r * 0.6), c + Vector2(-r * 0.55, r * 0.7), c + Vector2(r * 0.5, -r * 0.25), c + Vector2(r * 0.7, -r * 0.5), c + Vector2(r * 0.45, -r * 0.7), c + Vector2(r * 0.15, -r * 0.45), c + Vector2(-r * 0.7, r * 0.6)]), col, w, true)
		"revolver":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, -r * 0.3), c + Vector2(r * 0.7, -r * 0.3), c + Vector2(r * 0.7, -r * 0.05), c + Vector2(r * 0.15, -r * 0.05), c + Vector2(r * 0.25, r * 0.7), c + Vector2(-r * 0.1, r * 0.7), c + Vector2(-r * 0.15, -r * 0.05), c + Vector2(-r * 0.7, -r * 0.05), c + Vector2(-r * 0.7, -r * 0.3)]), col, w, true)
			ci.draw_arc(c + Vector2(-r * 0.05, -r * 0.18), r * 0.2, 0, TAU, 14, col, w, true)
		"smg", "rifle":
			var long := id == "rifle"
			var x0 := -0.8 if long else -0.65
			ci.draw_polyline(PackedVector2Array([c + Vector2(r * x0, -r * 0.15), c + Vector2(r * 0.8, -r * 0.15), c + Vector2(r * 0.8, r * 0.05), c + Vector2(r * x0, r * 0.05), c + Vector2(r * x0, -r * 0.15)]), col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.05, r * 0.05), c + Vector2(-r * 0.15, r * 0.7), c + Vector2(r * 0.12, r * 0.7), c + Vector2(r * 0.18, r * 0.05)]), col, w, true)
			ci.draw_line(c + Vector2(-r * 0.5, r * 0.05), c + Vector2(-r * 0.55, r * 0.45), col, w, true)
		"shotgun", "sniper", "lever_rifle":
			ci.draw_line(c + Vector2(-r * 0.85, r * 0.1), c + Vector2(r * 0.85, -r * 0.25), col, w * 1.6, true)
			ci.draw_line(c + Vector2(-r * 0.85, r * 0.1), c + Vector2(-r * 0.6, r * 0.5), col, w * 1.6, true)
			ci.draw_line(c + Vector2(-r * 0.2, r * 0.0), c + Vector2(-r * 0.1, r * 0.35), col, w, true)
			if id == "sniper":
				ci.draw_rect(Rect2(c + Vector2(-r * 0.1, -r * 0.5), Vector2(r * 0.5, r * 0.18)), col, false, w)
			else:
				ci.draw_line(c + Vector2(r * 0.15, -r * 0.1), c + Vector2(r * 0.4, -r * 0.18), col, w * 2.6, true)
		"hammer":
			ci.draw_line(c + Vector2(-r * 0.6, r * 0.65), c + Vector2(r * 0.35, -r * 0.4), col, w * 1.4, true)
			ci.draw_rect(Rect2(c + Vector2(r * 0.0, -r * 0.7), Vector2(r * 0.7, r * 0.3)), col, false, w)
		"wrench":
			ci.draw_line(c + Vector2(-r * 0.65, r * 0.65), c + Vector2(r * 0.3, -r * 0.3), col, w * 1.4, true)
			ci.draw_arc(c + Vector2(r * 0.45, -r * 0.45), r * 0.28, 0.6, TAU - 0.6, 12, col, w, true)
		"pipe":
			ci.draw_line(c + Vector2(-r * 0.75, r * 0.7), c + Vector2(r * 0.7, -r * 0.7), col, w * 2.2, true)
		"crowbar":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, r * 0.65), c + Vector2(r * 0.4, -r * 0.45), c + Vector2(r * 0.7, -r * 0.4), c + Vector2(r * 0.55, -r * 0.2)]), col, w * 1.4, true)
		"machete":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.1, r * 0.1), c + Vector2(r * 0.55, -r * 0.7), c + Vector2(r * 0.7, -r * 0.1), c + Vector2(r * 0.1, r * 0.3)]), col, w, true)
			ci.draw_line(c + Vector2(-r * 0.1, r * 0.1), c + Vector2(-r * 0.65, r * 0.65), col, w * 1.6, true)
		"axe":
			ci.draw_line(c + Vector2(-r * 0.7, r * 0.7), c + Vector2(r * 0.4, -r * 0.5), col, w * 1.4, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(r * 0.1, -r * 0.8), c + Vector2(r * 0.7, -r * 0.45), c + Vector2(r * 0.55, -r * 0.1), c + Vector2(r * 0.15, -r * 0.35)]), col, w, true)
		"sledge":
			ci.draw_line(c + Vector2(-r * 0.7, r * 0.7), c + Vector2(r * 0.3, -r * 0.3), col, w * 1.4, true)
			ci.draw_rect(Rect2(c + Vector2(r * 0.0, -r * 0.75), Vector2(r * 0.8, r * 0.4)), col, false, w)
		"frag_grenade", "smoke_grenade":
			if id == "frag_grenade":
				ci.draw_arc(c + Vector2(0, r * 0.1), r * 0.5, 0, TAU, 20, col, w, true)
				ci.draw_line(c + Vector2(-r * 0.3, r * 0.1), c + Vector2(r * 0.3, r * 0.1), col, w * 0.7, true)
				ci.draw_line(c + Vector2(0, -r * 0.4), c + Vector2(0, r * 0.6), col, w * 0.7, true)
			else:
				ci.draw_rect(Rect2(c + Vector2(-r * 0.3, -r * 0.35), Vector2(r * 0.6, r * 0.9)), col, false, w)
				for dx in [-0.25, 0.0, 0.25]:
					ci.draw_arc(c + Vector2(r * dx, -r * 0.55), r * 0.14, PI, TAU, 8, col, w * 0.7, true)
			ci.draw_line(c + Vector2(r * 0.12, -r * 0.4), c + Vector2(r * 0.5, -r * 0.55), col, w, true)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.12, -r * 0.55), Vector2(r * 0.24, r * 0.16)), col, false, w)
		"flashlight":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.65, -r * 0.15), Vector2(r * 0.9, r * 0.3)), col, false, w)
			ci.draw_polyline(PackedVector2Array([c + Vector2(r * 0.25, -r * 0.3), c + Vector2(r * 0.5, -r * 0.3), c + Vector2(r * 0.5, r * 0.3), c + Vector2(r * 0.25, r * 0.3)]), col, w, true)
			for dy in [-0.35, 0.0, 0.35]:
				ci.draw_line(c + Vector2(r * 0.62, r * dy), c + Vector2(r * 0.85, r * dy * 1.5), col, w, true)
		"heal_inj", "recovery_inj", "stab_inj":
			ci.draw_line(c + Vector2(-r * 0.6, r * 0.6), c + Vector2(r * 0.25, -r * 0.25), col, w, true)
			ci.draw_line(c + Vector2(r * 0.05, -r * 0.45), c + Vector2(r * 0.45, -r * 0.05), col, w * 1.6, true)
			ci.draw_line(c + Vector2(r * 0.35, -r * 0.55), c + Vector2(r * 0.6, -r * 0.3), col, w, true)
		"medkit":
			ci.draw_rect(Rect2(c - Vector2(r * 0.6, r * 0.4), Vector2(r * 1.2, r * 0.8)), col, false, w)
			ci.draw_line(c + Vector2(0, -r * 0.2), c + Vector2(0, r * 0.2), col, w, true)
			ci.draw_line(c + Vector2(-r * 0.2, 0), c + Vector2(r * 0.2, 0), col, w, true)
			ci.draw_line(c + Vector2(-r * 0.25, -r * 0.4), c + Vector2(-r * 0.25, -r * 0.55), col, w, true)
			ci.draw_line(c + Vector2(r * 0.25, -r * 0.4), c + Vector2(r * 0.25, -r * 0.55), col, w, true)
		"bandage":
			ci.draw_arc(c, r * 0.5, 0, TAU, 22, col, w, true)
			ci.draw_arc(c, r * 0.22, 0, TAU, 16, col, w, true)
			ci.draw_line(c + Vector2(r * 0.5, 0), c + Vector2(r * 0.75, r * 0.4), col, w, true)
		"physgun":
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					ci.draw_polyline(PackedVector2Array([c + Vector2(sx * r * 0.65, sy * r * 0.3), c + Vector2(sx * r * 0.65, sy * r * 0.65), c + Vector2(sx * r * 0.3, sy * r * 0.65)]), col, w, true)
			ci.draw_circle(c, r * 0.12, col)
		"remover":
			ci.draw_arc(c, r * 0.55, 0, TAU, 24, col, w, true)
			ci.draw_line(c + Vector2(-r * 0.3, -r * 0.3), c + Vector2(r * 0.3, r * 0.3), col, w, true)
			ci.draw_line(c + Vector2(r * 0.3, -r * 0.3), c + Vector2(-r * 0.3, r * 0.3), col, w, true)
		"ropetool":
			ci.draw_circle(c + Vector2(-r * 0.55, r * 0.3), r * 0.12, col)
			ci.draw_circle(c + Vector2(r * 0.55, -r * 0.3), r * 0.12, col)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.55, r * 0.3), c + Vector2(-r * 0.1, r * 0.5), c + Vector2(r * 0.1, r * 0.0), c + Vector2(r * 0.55, -r * 0.3)]), col, w, true)
		"rope":
			ci.draw_arc(c, r * 0.5, 0, TAU, 22, col, w, true)
			ci.draw_arc(c, r * 0.28, 0, TAU, 16, col, w, true)
			ci.draw_line(c + Vector2(r * 0.5, 0), c + Vector2(r * 0.5, r * 0.7), col, w, true)
		_:
			ci.draw_rect(Rect2(c - Vector2(r * 0.5, r * 0.5), Vector2(r, r)), col, false, w)
			# medical and hospital items: a cross plus the initials of the name, so hotbar slots stay distinguishable
			var def: Dictionary = ItemDB.get_def(id)
			if def.has("med") or str(def.get("category", "")) in ["diagnostics", "supplies", "anatomy", "mannequins", "furniture", "transport", "rehab", "scenarios"]:
				var ini := ""
				for word in str(def.get("name", "")).split(" ", false):
					if ini.length() < 2:
						ini += word.substr(0, 1).to_upper()
				var f := ThemeDB.fallback_font
				var fs := int(maxf(8.0, r * 0.5))
				var ts := f.get_string_size(ini, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				ci.draw_string(f, c + Vector2(-ts.x * 0.5, ts.y * 0.28), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
				ci.draw_line(c + Vector2(0, -r * 0.5), c + Vector2(0, -r * 0.82), col, w, true)
				ci.draw_line(c + Vector2(-r * 0.16, -r * 0.66), c + Vector2(r * 0.16, -r * 0.66), col, w, true)
