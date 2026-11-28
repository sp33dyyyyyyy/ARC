class_name UITheme
extends RefCounted
## Industrial look: black, white, grey, construction orange. Large targets for VR pointing.

const BLACK := Color("#141414")
const GREY := Color("#3a3a3a")
const GREY_LIGHT := Color("#555555")
const WHITE := Color("#f2f2f2")
const ORANGE := Color("#ff7a1a")
const FONT_SIZE := 30
const BUTTON_HEIGHT := 64.0

static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	t.set_color("font_color", "Label", WHITE)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(10)
		match state:
			"normal": sb.bg_color = GREY
			"hover": sb.bg_color = GREY_LIGHT
			"pressed": sb.bg_color = ORANGE
			"disabled": sb.bg_color = BLACK
			"focus": sb.bg_color = GREY; sb.set_border_width_all(3); sb.border_color = ORANGE
		t.set_stylebox(state, "Button", sb)
	t.set_color("font_color", "Button", WHITE)
	t.set_color("font_pressed_color", "Button", BLACK)
	t.set_color("font_hover_color", "Button", WHITE)
	return t

static func button(text: String, min_w := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, BUTTON_HEIGHT)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Sfx.ui(&"click"))
	return b

static func panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = BLACK
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(4)
	sb.border_color = ORANGE
	return sb
