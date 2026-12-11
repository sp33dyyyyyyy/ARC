class_name Hud
extends Control
## Touch HUD: floating left joystick, right-side swipe look, context-sensitive
## buttons, hotbar, crosshair, health, ammo, NPC status card, toasts.
## Multi-touch is handled directly so the joystick, camera and buttons can be
## used at the same time. Buttons can be moved, resized and faded in Settings.

signal open_menu

const BTN := {
	"attack": {"pos": Vector2(0.885, 0.70), "r": 58.0, "icon": "attack"},
	"jump": {"pos": Vector2(0.955, 0.50), "r": 40.0, "icon": "jump"},
	"crouch": {"pos": Vector2(0.79, 0.89), "r": 36.0, "icon": "crouch"},
	"reload": {"pos": Vector2(0.955, 0.88), "r": 36.0, "icon": "reload"},
	"interact": {"pos": Vector2(0.765, 0.56), "r": 38.0, "icon": "interact"},
	"menu": {"pos": Vector2(0.965, 0.085), "r": 28.0, "icon": "menu"},
	"cam": {"pos": Vector2(0.905, 0.085), "r": 26.0, "icon": "camera"},
	"freeze_sim": {"pos": Vector2(0.845, 0.085), "r": 26.0, "icon": "pause"},
	"slowmo": {"pos": Vector2(0.785, 0.085), "r": 26.0, "icon": "slowmo"},
	"dist_plus": {"pos": Vector2(0.66, 0.60), "r": 28.0, "icon": "plus"},
	"dist_minus": {"pos": Vector2(0.66, 0.76), "r": 28.0, "icon": "minus"},
	"rotate": {"pos": Vector2(0.66, 0.92), "r": 28.0, "icon": "rotate"},
	"freeze": {"pos": Vector2(0.58, 0.92), "r": 28.0, "icon": "freeze"},
}
const TOOL_BTNS := ["dist_plus", "dist_minus", "rotate", "freeze"]

var player: PlayerController
var editing := false
var _fingers: Dictionary = {}   # index -> {"role": String, "start": Vector2, "pos": Vector2, "btn": String}
var _joy_center := Vector2.ZERO
var _joy_vec := Vector2.ZERO
var _joy_active := false
var _toasts: Array = []         # [text, time]
var _font: Font
var _fps := 0.0
var _edit_done_rect := Rect2()
var _slot_rects: Array[Rect2] = []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	Game.toast.connect(func(t):
		_toasts.append([t, 3.2])
		if _toasts.size() > 4:
			_toasts.pop_front())

# ------------------------------------------------------------------ layout

func _btn_center(id: String) -> Vector2:
	var layout: Dictionary = Settings.g("hud_layout", {})
	var p: Vector2 = BTN[id]["pos"]
	if layout.has(id):
		var a = layout[id]
		if typeof(a) == TYPE_ARRAY and a.size() >= 2:
			p = Vector2(a[0], a[1])
	return p * size

func _btn_radius(id: String) -> float:
	return float(BTN[id]["r"]) * float(Settings.g("button_scale", 1.0))

func _visible_btn(id: String) -> bool:
	if editing:
		return true
	if id in TOOL_BTNS:
		return player != null and player.held != null
	if id == "reload":
		return player != null and (player.item == "pistol" or player.held != null)
	if id == "interact":
		return player != null and player.interact_label() != ""
	return true

func _hit_button(p: Vector2) -> String:
	var best := ""
	var best_d := INF
	for id in BTN:
		if not _visible_btn(id):
			continue
		var d := p.distance_to(_btn_center(id))
		if d < _btn_radius(id) * 1.2 and d < best_d:
			best = id
			best_d = d
	return best

func _hit_slot(p: Vector2) -> int:
	for i in _slot_rects.size():
		if _slot_rects[i].has_point(p):
			return i
	return -1

# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if Game.ui_blocking and not editing:
		return
	if event is InputEventScreenTouch:
		var e := make_input_local(event) as InputEventScreenTouch
		if e.pressed:
			_touch_down(e.index, e.position)
		else:
			_touch_up(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := make_input_local(event) as InputEventScreenDrag
		_touch_drag(d.index, d.position, d.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			return
		var m := make_input_local(event) as InputEventMouseButton
		if m.pressed:
			var btn := _hit_button(m.position)
			var slot := _hit_slot(m.position)
			if btn != "" or slot >= 0 or editing:
				_touch_down(100, m.position)
			else:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			_touch_up(100, m.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and event.device != -1 and _fingers.has(100):
		var mm := make_input_local(event) as InputEventMouseMotion
		_touch_drag(100, mm.position, mm.relative)

func _touch_down(idx: int, p: Vector2) -> void:
	if editing:
		if _edit_done_rect.has_point(p):
			editing = false
			Game.ui_blocking = false
			Settings.save_settings()
			Game.say("Button layout saved")
			return
		var b := _hit_button(p)
		if b != "":
			_fingers[idx] = {"role": "edit", "btn": b, "pos": p}
		return
	var btn := _hit_button(p)
	if btn != "":
		_fingers[idx] = {"role": "button", "btn": btn, "pos": p}
		_press(btn, true)
		return
	var slot := _hit_slot(p)
	if slot >= 0:
		Game.select_slot(slot)
		_fingers[idx] = {"role": "none", "pos": p}
		return
	if p.x < size.x * 0.45 and not _joy_active:
		_joy_active = true
		_joy_center = p
		_joy_vec = Vector2.ZERO
		_fingers[idx] = {"role": "joy", "pos": p}
	else:
		_fingers[idx] = {"role": "look", "pos": p}

func _touch_drag(idx: int, p: Vector2, rel: Vector2) -> void:
	if not _fingers.has(idx):
		return
	var f: Dictionary = _fingers[idx]
	f["pos"] = p
	match f["role"]:
		"joy":
			var r := 70.0 * float(Settings.g("button_scale", 1.0))
			var v := (p - _joy_center) / r
			if v.length() > 1.0:
				# Floating joystick follows the thumb
				_joy_center = p - v.normalized() * r
				v = v.normalized()
			_joy_vec = v
			if player:
				player.set_move(v)
		"look":
			if player:
				player.add_look(rel * 1.15)
		"button":
			# Dragging off the attack button aims the camera (common mobile shooter control)
			if f["btn"] == "attack" and player:
				player.add_look(rel * 1.0)
		"edit":
			var layout: Dictionary = Settings.g("hud_layout", {})
			var n := Vector2(clampf(p.x / size.x, 0.03, 0.97), clampf(p.y / size.y, 0.05, 0.95))
			layout[f["btn"]] = [n.x, n.y]
			Settings.data["hud_layout"] = layout

func _touch_up(idx: int, _p: Vector2) -> void:
	if not _fingers.has(idx):
		return
	var f: Dictionary = _fingers[idx]
	match f["role"]:
		"joy":
			_joy_active = false
			_joy_vec = Vector2.ZERO
			if player:
				player.set_move(Vector2.ZERO)
		"button":
			_press(f["btn"], false)
	_fingers.erase(idx)

func _press(btn: String, down: bool) -> void:
	if player == null:
		return
	if down:
		Sfx.play2d("ui_click", -14.0)
	match btn:
		"menu":
			if down:
				open_menu.emit()
		"freeze_sim":
			if down:
				Game.set_frozen(not Game.frozen)
		"slowmo":
			if down:
				Game.set_time_scale(1.0 if Game.time_scale < 0.99 else 0.25)
				Game.say("Slow motion %s" % ("on (25%)" if Game.time_scale < 0.99 else "off"))
		"reload":
			player.button("reload", down)
		_:
			player.button(btn, down)

func release_all() -> void:
	for idx in _fingers.keys():
		_touch_up(idx, Vector2.ZERO)
	_fingers.clear()

# ------------------------------------------------------------------ drawing

func _process(delta: float) -> void:
	var rd := Game.real_delta(delta)
	for t in _toasts:
		t[1] -= rd
	_toasts = _toasts.filter(func(t): return t[1] > 0.0)
	_fps = Engine.get_frames_per_second()
	queue_redraw()

func _draw() -> void:
	if player == null:
		return
	var op := float(Settings.g("button_opacity", 0.75))
	var white := Color(1, 1, 1, op)
	var fill := Color(0, 0, 0, 0.35 * op)
	# Hurt / knocked out overlays
	if player.hurt_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.6, 0.0, 0.0, player.hurt_flash * 0.35))
	if player.knocked_out:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.85))
		_text_center("Knocked out", size * 0.5, 34, Color(1, 1, 1))
		return
	# Crosshair
	var c := size * 0.5
	var target_npc := player.aimed_npc(40.0)
	var ch_col := Color(1, 0.3, 0.3, 0.9) if target_npc and target_npc.kind != "dummy" else Color(1, 1, 1, 0.85)
	if player.held:
		draw_arc(c, 10, 0, TAU, 24, Color(0.5, 0.85, 1.0, 0.9), 2.0, true)
	else:
		draw_circle(c, 2.5, ch_col)
		for a in 4:
			var d := Vector2.from_angle(a * PI / 2.0)
			draw_line(c + d * 7.0, c + d * 13.0, ch_col, 2.0, true)
	# Buttons
	for id in BTN:
		if not _visible_btn(id):
			continue
		var bc := _btn_center(id)
		var r := _btn_radius(id)
		var pressed := false
		for f in _fingers.values():
			if f.get("btn", "") == id and f["role"] == "button":
				pressed = true
		var bg := Color(1, 1, 1, 0.85 * op) if pressed else fill
		draw_circle(bc, r, bg)
		draw_arc(bc, r, 0, TAU, 40, Color(1, 1, 1, 0.55 * op), 2.0, true)
		var icon_name: String = BTN[id]["icon"]
		if id == "freeze_sim" and Game.frozen:
			icon_name = "play"
		if id == "reload" and player.held:
			icon_name = "throw"
		if id == "attack":
			icon_name = _attack_icon()
		var ic := Color(0, 0, 0, 1) if pressed else white
		if (id == "slowmo" and Game.time_scale < 0.99) or (id == "rotate" and player.rotate_mode) or (id == "freeze_sim" and Game.frozen):
			draw_arc(bc, r + 4, 0, TAU, 40, Color(1, 1, 1, op), 3.0, true)
		UIKit.icon(self, icon_name, bc, r * 0.9, ic)
		if id == "interact":
			_text_center(player.interact_label(), bc + Vector2(0, r + 16), 15, white)
		if editing:
			_text_center(id, bc + Vector2(0, r + 14), 13, Color(1, 1, 1, 0.8))
	# Joystick
	if _joy_active:
		var jr := 70.0 * float(Settings.g("button_scale", 1.0))
		draw_circle(_joy_center, jr, Color(0, 0, 0, 0.25 * op))
		draw_arc(_joy_center, jr, 0, TAU, 48, Color(1, 1, 1, 0.4 * op), 2.0, true)
		draw_circle(_joy_center + _joy_vec * jr, jr * 0.42, Color(1, 1, 1, 0.55 * op))
	elif not editing:
		var hint := Vector2(size.x * 0.16, size.y * 0.74)
		draw_arc(hint, 60, 0, TAU, 40, Color(1, 1, 1, 0.12 * op), 2.0, true)
	# Hotbar
	_draw_hotbar(op)
	# Health and status (top-left)
	var hp_rect := Rect2(Vector2(24, 22), Vector2(220, 10))
	draw_rect(hp_rect, Color(1, 1, 1, 0.15), true)
	draw_rect(Rect2(hp_rect.position, Vector2(hp_rect.size.x * player.hp / 100.0, hp_rect.size.y)), Color(1, 1, 1, 0.9) if player.hp > 30.0 else Color(1, 0.3, 0.3, 0.95), true)
	_text(Vector2(24, 52), "HEALTH  %d" % int(player.hp), 14, Color(1, 1, 1, 0.75))
	var badges := []
	if Game.frozen:
		badges.append("FROZEN")
	if Game.time_scale < 0.99:
		badges.append("SLOW-MO %d%%" % int(Game.time_scale * 100.0))
	if absf(Game.gravity - Game.DEFAULT_GRAVITY) > 0.05:
		badges.append("GRAVITY %.1fg" % (Game.gravity / Game.DEFAULT_GRAVITY))
	var bx := 24.0
	for b in badges:
		var w := _font.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 20
		draw_style_box(UIKit.flat(Color(1, 1, 1, 0.88), 10, Color(1, 1, 1, 1), 0, 0), Rect2(Vector2(bx, 64), Vector2(w, 24)))
		_text(Vector2(bx + 10, 81), b, 14, Color(0, 0, 0))
		bx += w + 8
	# Ammo
	if player.item == "pistol":
		var ac := _btn_center("attack") + Vector2(-_btn_radius("attack") - 18, -_btn_radius("attack") * 0.6)
		_text_right(ac, "%d / 15" % player.ammo if not player._reloading else "RELOADING", 20, white)
	# NPC status card
	var info_npc := player.aimed_npc(12.0)
	if info_npc:
		var txt := info_npc.status_text()
		var lines := txt.split("\n")
		var w2 := 0.0
		for l in lines:
			w2 = maxf(w2, _font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
		var rect := Rect2(Vector2(size.x * 0.5 - (w2 + 32) * 0.5, size.y * 0.5 + 34), Vector2(w2 + 32, 22 * lines.size() + 16))
		draw_style_box(UIKit.flat(Color(0, 0, 0, 0.55), 12, Color(1, 1, 1, 0.15), 1, 0), rect)
		for i in lines.size():
			_text(rect.position + Vector2(16, 26 + i * 22), lines[i], 16 if i == 0 else 15, Color(1, 1, 1, 1.0 if i == 0 else 0.8))
	elif Game.selected and is_instance_valid(Game.selected) and player.aim_dist < 15.0 and player.aim_target and Game.owner_root(player.aim_target) == Game.selected:
		var nm: String = str(Game.selected.get("item_id")) if Game.selected.get("item_id") != null else str(Game.selected.name)
		var def := ItemDB.get_def(nm)
		_text_center(str(def.get("name", nm)), c + Vector2(0, 40), 15, Color(1, 1, 1, 0.7))
	# Toasts
	var ty := 110.0
	for t in _toasts:
		var a := clampf(float(t[1]), 0.0, 1.0)
		var tw := _font.get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 36
		var tr := Rect2(Vector2(size.x * 0.5 - tw * 0.5, ty), Vector2(tw, 36))
		draw_style_box(UIKit.flat(Color(0, 0, 0, 0.6 * a), 18, Color(1, 1, 1, 0.15 * a), 1, 0), tr)
		_text_center(t[0], tr.get_center() + Vector2(0, 0), 17, Color(1, 1, 1, a))
		ty += 44
	if Settings.g("show_fps", false):
		_text(Vector2(size.x - 120, size.y - 14), "%d FPS" % int(_fps), 14, Color(1, 1, 1, 0.7))
	if editing:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.25))
		_text_center("Drag buttons to move them", Vector2(size.x * 0.5, 150), 22, Color(1, 1, 1))
		_edit_done_rect = Rect2(Vector2(size.x * 0.5 - 70, 180), Vector2(140, 48))
		draw_style_box(UIKit.flat(Color(1, 1, 1, 0.92), 14, Color(1, 1, 1), 0, 0), _edit_done_rect)
		_text_center("Done", _edit_done_rect.get_center(), 20, Color(0, 0, 0))

func _attack_icon() -> String:
	return "attack"

func _draw_hotbar(op: float) -> void:
	_slot_rects.clear()
	var n := Game.hotbar.size()
	var sw := 64.0 * float(Settings.g("button_scale", 1.0))
	var total := n * sw + (n - 1) * 8.0
	var x0 := size.x * 0.5 - total * 0.5
	var y := size.y - sw - 14.0
	for i in n:
		var r := Rect2(Vector2(x0 + i * (sw + 8.0), y), Vector2(sw, sw))
		_slot_rects.append(r)
		var sel := i == Game.hotbar_index
		draw_style_box(UIKit.flat(Color(1, 1, 1, 0.9 * op) if sel else Color(0, 0, 0, 0.4 * op), 14, Color(1, 1, 1, 0.35 * op), 1, 0), r)
		var id: String = Game.hotbar[i]
		var label := _short_name(id)
		_text_center(label, r.get_center() + Vector2(0, 2), 13, Color(0, 0, 0) if sel else Color(1, 1, 1, op))
		_text(r.position + Vector2(6, 15), str(i + 1), 11, Color(0, 0, 0, 0.6) if sel else Color(1, 1, 1, 0.45 * op))
	if n > 0:
		var nm := str(ItemDB.get_def(Game.current_item()).get("name", ""))
		_text_center(nm, Vector2(size.x * 0.5, y - 14), 15, Color(1, 1, 1, 0.8 * op))

func _short_name(id: String) -> String:
	match id:
		"pistol": return "PISTOL"
		"knife": return "KNIFE"
		"bat": return "BAT"
		"heal_inj": return "HEAL"
		"recovery_inj": return "REVIVE"
		"stab_inj": return "STABIL."
		"medkit": return "MEDKIT"
		"bandage": return "BANDAGE"
		"physgun": return "PHYS"
		"remover": return "REMOVE"
		"ropetool": return "ROPE"
		"rope": return "HANG"
	return id.to_upper().left(7)

func _text(p: Vector2, s: String, sz: int, col: Color) -> void:
	draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _text_center(s: String, center: Vector2, sz: int, col: Color) -> void:
	if s == "":
		return
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(_font, center + Vector2(-w * 0.5, sz * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _text_right(p: Vector2, s: String, sz: int, col: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(_font, p + Vector2(-w, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
