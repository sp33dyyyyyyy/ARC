class_name Hud
extends Control
## Touch HUD and in-game overlay.
##
## Multi-touch: every finger gets its own record (role, last position). Roles are
## joystick, look, button, slot and none. A finger's role is decided on touch-down and
## never changes, so touching a second finger can never stop the first one, the camera
## only ever follows the finger that owns it (per-finger deltas, no snapping), and a
## finger that lands on any UI element never rotates the camera. Opening a menu releases
## every finger; fingers that were down while a menu was open are ignored afterwards.
## Layout (position, size, opacity, joystick size/mode, sensitivity) comes from Settings
## and can be changed in the layout editor (`editing`).

signal open_menu
signal open_pause

const BTN := {
	"attack": {"pos": Vector2(0.885, 0.64), "r": 54.0, "icon": "attack", "name": "Fire"},
	"aim": {"pos": Vector2(0.775, 0.50), "r": 36.0, "icon": "aim", "name": "Aim"},
	"jump": {"pos": Vector2(0.955, 0.43), "r": 34.0, "icon": "jump", "name": "Jump"},
	"crouch": {"pos": Vector2(0.805, 0.86), "r": 32.0, "icon": "crouch", "name": "Crouch"},
	"reload": {"pos": Vector2(0.955, 0.83), "r": 32.0, "icon": "reload", "name": "Reload"},
	"interact": {"pos": Vector2(0.715, 0.66), "r": 32.0, "icon": "interact", "name": "Use"},
	"sprint": {"pos": Vector2(0.285, 0.55), "r": 32.0, "icon": "sprint", "name": "Sprint"},
	"rotate": {"pos": Vector2(0.745, 0.84), "r": 28.0, "icon": "rotate", "name": "Rotate"},
	"dist_plus": {"pos": Vector2(0.70, 0.46), "r": 26.0, "icon": "plus", "name": "Farther"},
	"dist_minus": {"pos": Vector2(0.70, 0.31), "r": 26.0, "icon": "minus", "name": "Closer"},
	"freeze": {"pos": Vector2(0.65, 0.84), "r": 28.0, "icon": "snow", "name": "Freeze"},
	"throw": {"pos": Vector2(0.65, 0.68), "r": 28.0, "icon": "throw", "name": "Throw"},
	"cancel": {"pos": Vector2(0.65, 0.52), "r": 26.0, "icon": "close", "name": "Cancel"},
	"place_ok": {"pos": Vector2(0.885, 0.64), "r": 54.0, "icon": "check", "name": "Place"},
	"place_cancel": {"pos": Vector2(0.955, 0.43), "r": 34.0, "icon": "close", "name": "Cancel"},
	"place_rl": {"pos": Vector2(0.805, 0.86), "r": 32.0, "icon": "rotate_l", "name": "Turn left"},
	"place_rr": {"pos": Vector2(0.955, 0.83), "r": 32.0, "icon": "rotate", "name": "Turn right"},
	"menu": {"pos": Vector2(0.965, 0.075), "r": 24.0, "icon": "grid", "name": "Menu"},
	"pause": {"pos": Vector2(0.91, 0.075), "r": 22.0, "icon": "pause", "name": "Pause"},
	"cam": {"pos": Vector2(0.855, 0.075), "r": 22.0, "icon": "camera", "name": "Camera"},
	"slowmo": {"pos": Vector2(0.80, 0.075), "r": 22.0, "icon": "slowmo", "name": "Slow-mo"},
	"freeze_sim": {"pos": Vector2(0.745, 0.075), "r": 22.0, "icon": "snow", "name": "Freeze all"},
	"undo": {"pos": Vector2(0.69, 0.075), "r": 22.0, "icon": "undo", "name": "Undo"},
}
## Placement buttons reuse the layout slot of the gameplay button they replace.
const ALIAS := {"place_ok": "attack", "place_cancel": "jump", "place_rl": "crouch", "place_rr": "reload"}
const JOY := {"pos": Vector2(0.14, 0.72), "r": 74.0}
const PLACE_IDS := ["place_ok", "place_cancel", "place_rl", "place_rr"]
const CTX_IDS := ["rotate", "dist_plus", "dist_minus", "freeze", "throw", "cancel"]
const HOLD_BUTTONS := ["attack", "aim", "jump", "crouch", "sprint", "reload", "interact"]
const LEFT_ZONE := 0.42

var player: PlayerController
var editing := false
var _fingers: Dictionary = {}      # index -> {"role", "pos", "btn", "slot"}
var _joy_center := Vector2.ZERO
var _joy_vec := Vector2.ZERO
var _joy_finger := -1
var _toasts: Array = []
var _reading: Dictionary = {}
var _reading_t := 0.0
var _font: Font
var _fps := 0.0
var _slot_rects: Array[Rect2] = []
var _ctx: Dictionary = {}
var _edit_sel := ""
var _edit_rects: Dictionary = {}
var _spread := 0.0
var _hit_flash := 0.0
var _hint_t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = UIKit.font()
	Game.reading.connect(func(r):
		_reading = r
		_reading_t = 9.0)
	Game.toast.connect(func(t):
		_toasts.append([t, 3.0])
		if _toasts.size() > 3:
			_toasts.pop_front())
	Game.ui_state_changed.connect(func(blocking):
		if blocking and not editing:
			release_all())

# ------------------------------------------------------------------ layout

func _layout_of(id: String) -> Array:
	id = ALIAS.get(id, id)
	var layout: Dictionary = Settings.g("hud_layout", {})
	var d: Vector2 = BTN[id]["pos"] if BTN.has(id) else JOY["pos"]
	var sc := 1.0
	if layout.has(id):
		var a = layout[id]
		if typeof(a) == TYPE_ARRAY and a.size() >= 2:
			d = Vector2(float(a[0]), float(a[1]))
			if a.size() >= 3:
				sc = float(a[2])
	return [d, sc]

func btn_center(id: String) -> Vector2:
	return (_layout_of(id)[0] as Vector2) * size

func btn_radius(id: String) -> float:
	var base := float(BTN[id]["r"]) if BTN.has(id) else float(JOY["r"])
	return base * float(Settings.g("button_scale", 1.0)) * float(_layout_of(id)[1])

func joy_radius() -> float:
	return float(JOY["r"]) * float(Settings.g("joystick_size", 1.0)) * float(_layout_of("joystick")[1])

func _placing() -> bool:
	return Game.placement != null and Game.placement.active

func _visible_btn(id: String) -> bool:
	if editing:
		return not ALIAS.has(id)
	if player == null or player.knocked_out:
		return false
	var placing := _placing()
	if id in PLACE_IDS:
		return placing
	match id:
		"menu", "pause", "cam", "slowmo", "freeze_sim":
			return true
		"undo":
			return Game.can_undo()
		"sprint":
			return true
		"interact":
			return not placing and (player.interact_label() != "")
		"reload":
			return not placing and _ctx.has("reload")
		"aim":
			return not placing and player.combat.is_gun()
		"attack":
			return not placing
		"jump", "crouch":
			return not placing
	if id in CTX_IDS:
		return not placing and _ctx.has(id)
	return true

func _hit_button(p: Vector2) -> String:
	var best := ""
	var best_d := INF
	for id in BTN:
		if not _visible_btn(id):
			continue
		var d := p.distance_to(btn_center(id))
		var r := btn_radius(id)
		if d < r * 1.18 and d < best_d:
			best = id
			best_d = d
	return best

func _hit_slot(p: Vector2) -> int:
	for i in _slot_rects.size():
		if _slot_rects[i].grow(4).has_point(p):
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
			_touch_up(e.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := make_input_local(event) as InputEventScreenDrag
		_touch_drag(d.index, d.position, d.relative)
		get_viewport().set_input_as_handled()

func _touch_down(idx: int, p: Vector2) -> void:
	if _fingers.has(idx):
		_touch_up(idx)
	if editing:
		_edit_touch_down(idx, p)
		return
	var btn := _hit_button(p)
	if btn != "":
		_fingers[idx] = {"role": "button", "btn": btn, "pos": p}
		_press(btn, true)
		return
	var slot := _hit_slot(p)
	if slot >= 0:
		Game.select_slot(slot)
		Sfx.play2d("ui_click", -14.0)
		_fingers[idx] = {"role": "none", "pos": p}
		return
	if _in_top_bar(p):
		_fingers[idx] = {"role": "none", "pos": p}
		return
	# left side: joystick (only one finger owns it); extra left fingers look around
	var jmode := int(Settings.g("joystick_mode", 0))
	if p.x < size.x * LEFT_ZONE and _joy_finger == -1 and p.y > size.y * 0.18:
		if jmode == 0 or p.distance_to(btn_center("joystick")) < joy_radius() * 1.6:
			_joy_finger = idx
			_joy_center = p if jmode == 0 else btn_center("joystick")
			_joy_vec = Vector2.ZERO
			_fingers[idx] = {"role": "joy", "pos": p}
			_joy_update(p)
			return
	_fingers[idx] = {"role": "look", "pos": p}

func _in_top_bar(p: Vector2) -> bool:
	return p.y < size.y * 0.14 and p.x > size.x * 0.62

func _joy_update(p: Vector2) -> void:
	var r := joy_radius()
	var v := (p - _joy_center) / r
	if v.length() > 1.0:
		if int(Settings.g("joystick_mode", 0)) == 0:
			_joy_center = p - v.normalized() * r      # floating stick follows the thumb
		v = v.normalized()
	var dz := 0.08
	var out := v
	if v.length() < dz:
		out = Vector2.ZERO
	else:
		out = v.normalized() * ((v.length() - dz) / (1.0 - dz))
	_joy_vec = v
	if player:
		player.set_move(out)

func _touch_drag(idx: int, p: Vector2, rel: Vector2) -> void:
	if not _fingers.has(idx):
		return
	var f: Dictionary = _fingers[idx]
	f["pos"] = p
	match f["role"]:
		"joy":
			_joy_update(p)
		"look":
			if player and not Game.ui_blocking:
				player.add_look(rel * 1.15)
		"button":
			# A finger that began on fire keeps aiming the camera (fire + look with one thumb)
			if f["btn"] in ["attack", "place_ok"] and player and not Game.ui_blocking:
				player.add_look(rel)
		"edit":
			var n := Vector2(clampf(p.x / size.x, 0.03, 0.97), clampf(p.y / size.y, 0.05, 0.95))
			var layout: Dictionary = Settings.g("hud_layout", {})
			var cur := _layout_of(f["btn"])
			layout[f["btn"]] = [n.x, n.y, cur[1]]
			Settings.data["hud_layout"] = layout

func _touch_up(idx: int) -> void:
	if not _fingers.has(idx):
		return
	var f: Dictionary = _fingers[idx]
	match f["role"]:
		"joy":
			_joy_finger = -1
			_joy_vec = Vector2.ZERO
			if player:
				player.set_move(Vector2.ZERO)
		"button":
			_press(f["btn"], false)
	_fingers.erase(idx)

func release_all() -> void:
	for idx in _fingers.keys():
		_touch_up(idx)
	_fingers.clear()
	_joy_finger = -1
	_joy_vec = Vector2.ZERO
	if player:
		player.set_move(Vector2.ZERO)
		player.release_inputs()

func _press(btn: String, down: bool) -> void:
	if player == null:
		return
	if down:
		Sfx.play2d("ui_click", -14.0)
		player.haptic(8, 0.15)
	match btn:
		"menu":
			if down:
				open_menu.emit()
		"pause":
			if down:
				open_pause.emit()
		"freeze_sim":
			if down:
				Game.set_frozen(not Game.frozen)
		"slowmo":
			if down:
				Game.set_time_scale(1.0 if Game.time_scale < 0.99 else 0.25)
				Game.say("Slow motion %s" % ("on (25%)" if Game.time_scale < 0.99 else "off"))
		"undo":
			if down:
				Game.undo()
		"place_ok", "place_cancel", "place_rl", "place_rr":
			if down and Game.placement:
				Game.placement.button(btn)
		"cam":
			if down:
				player.toggle_camera()
		_:
			player.press(btn, down)

# ------------------------------------------------------------------ layout editor

func start_editing() -> void:
	editing = true
	_edit_sel = "attack"
	release_all()
	Game.push_ui(self)

func _stop_editing() -> void:
	editing = false
	Game.pop_ui(self)
	Settings.save_settings()
	Game.say("Layout saved")

func _edit_touch_down(idx: int, p: Vector2) -> void:
	for k in _edit_rects:
		if (_edit_rects[k] as Rect2).has_point(p):
			Sfx.play2d("ui_click", -10.0)
			match k:
				"done":
					_stop_editing()
				"bigger", "smaller":
					_edit_scale(1.12 if k == "bigger" else 0.89)
				"reset":
					var layout: Dictionary = Settings.g("hud_layout", {})
					layout.erase(_edit_sel)
					Settings.data["hud_layout"] = layout
				"reset_all":
					Settings.reset_layout()
				"op_minus":
					Settings.data["button_opacity"] = clampf(float(Settings.g("button_opacity", 0.75)) - 0.1, 0.2, 1.0)
				"op_plus":
					Settings.data["button_opacity"] = clampf(float(Settings.g("button_opacity", 0.75)) + 0.1, 0.2, 1.0)
			_fingers[idx] = {"role": "none", "pos": p}
			return
	var best := ""
	var best_d := INF
	var ids: Array = BTN.keys()
	ids.append("joystick")
	for id in ids:
		var c := btn_center(id)
		var r := btn_radius(id) if id != "joystick" else joy_radius()
		var d := p.distance_to(c)
		if d < r * 1.25 and d < best_d:
			best = id
			best_d = d
	if best != "":
		_edit_sel = best
		_fingers[idx] = {"role": "edit", "btn": best, "pos": p}
	else:
		_fingers[idx] = {"role": "none", "pos": p}

func _edit_scale(f: float) -> void:
	var layout: Dictionary = Settings.g("hud_layout", {})
	var cur := _layout_of(_edit_sel)
	var c: Vector2 = cur[0]
	layout[_edit_sel] = [c.x, c.y, clampf(float(cur[1]) * f, 0.5, 2.2)]
	Settings.data["hud_layout"] = layout

# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
	var rd := Game.real_delta(delta)
	_reading_t -= rd
	for t in _toasts:
		t[1] -= rd
	_toasts = _toasts.filter(func(t): return t[1] > 0.0)
	_fps = Engine.get_frames_per_second()
	if player:
		_ctx.clear()
		for a in player.context_actions():
			_ctx[a["id"]] = a
		var target := clampf(player.horizontal_speed() / 6.0, 0.0, 1.0) * 6.0 + (4.0 if not player.is_on_floor() else 0.0)
		_spread = lerpf(_spread, target + player.combat.recent_fire() * 5.0, clampf(rd * 14.0, 0.0, 1.0))
	queue_redraw()

# ------------------------------------------------------------------ drawing

func _draw() -> void:
	if player == null:
		return
	var op := float(Settings.g("button_opacity", 0.75))
	var white := Color(1, 1, 1, clampf(op + 0.1, 0.0, 1.0))
	var fill := Color(0, 0, 0, 0.32 * op + 0.1)
	if player.hurt_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.55, 0.0, 0.0, player.hurt_flash * 0.3))
	if player.knocked_out:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.85))
		_text_center("KNOCKED OUT", size * 0.5, 34, Color.WHITE, true)
		return
	_draw_crosshair()
	# touch buttons and joystick: only on touch devices (or while editing the layout)
	var tui := touch_ui() or editing
	if tui:
		for id in BTN:
			if not _visible_btn(id):
				continue
			_draw_button(id, op, white, fill)
		_draw_joystick(op)
	else:
		_draw_pc_prompts()
	_draw_hotbar(op)
	_draw_status(white)
	_draw_context_text(white)
	_draw_toasts()
	_draw_reading()
	if bool(Settings.g("show_fps", false)):
		_text(Vector2(size.x - 100, size.y - 12), "%d FPS" % int(_fps), 14, Color(1, 1, 1, 0.7))
	if editing:
		_draw_editor()

func _pressed(id: String) -> bool:
	for f in _fingers.values():
		if f["role"] == "button" and f["btn"] == id:
			return true
	return false

func _draw_button(id: String, op: float, white: Color, fill: Color) -> void:
	var bc := btn_center(id)
	var r := btn_radius(id)
	var pressed := _pressed(id)
	var active := false
	var icon_name: String = BTN[id]["icon"]
	match id:
		"freeze_sim":
			active = Game.frozen
			if Game.frozen:
				icon_name = "play"
		"slowmo":
			active = Game.time_scale < 0.99
		"rotate":
			active = player.rotate_mode
		"aim":
			active = player.ads > 0.5
		"sprint":
			active = player.sprinting
		"crouch":
			active = player.crouching
		"attack":
			var it := player.item
			icon_name = "attack"
			if it in ["physgun", "remover", "ropetool", "rope"]:
				icon_name = it if it != "rope" else "rope"
	var bg := Color(1, 1, 1, 0.88) if (pressed or active) else fill
	draw_circle(bc, r, bg)
	draw_arc(bc, r, 0, TAU, 40, Color(1, 1, 1, 0.5 * op + 0.1), 1.5, true)
	var ic := Color(0, 0, 0, 0.95) if (pressed or active) else white
	if icon_name in ["pistol", "knife", "bat", "physgun", "remover", "ropetool", "rope"]:
		UIKit.item_icon(self, icon_name, bc, r * 0.62, ic)
	else:
		UIKit.icon(self, icon_name, bc, r * 0.95, ic)
	if id == "interact" and not editing:
		_text_center(player.interact_label().to_upper(), bc + Vector2(0, r + 13), 14, white, true)
	elif id in ["reload", "rotate", "freeze", "throw", "dist_plus", "dist_minus", "cancel"] and _ctx.has(id) and id != "reload":
		_text_center(str(_ctx[id]["label"]).to_upper(), bc + Vector2(0, r + 12), 12, Color(1, 1, 1, 0.7 * op + 0.2), true)
	if id == "reload" and not editing and player.combat.reloading():
		draw_arc(bc, r + 4, -PI * 0.5, -PI * 0.5 + TAU * 0.6, 24, Color.WHITE, 2.5, true)
	if editing:
		_text_center(str(BTN[id]["name"]).to_upper(), bc + Vector2(0, r + 12), 12, Color(1, 1, 1, 0.8), true)
		if id == _edit_sel:
			draw_arc(bc, r + 6, 0, TAU, 40, Color.WHITE, 2.5, true)

func _draw_joystick(op: float) -> void:
	var jr := joy_radius()
	var active := _joy_finger != -1
	if active or editing or int(Settings.g("joystick_mode", 0)) == 1:
		var c := _joy_center if active else btn_center("joystick")
		draw_circle(c, jr, Color(0, 0, 0, 0.18 * op + 0.05))
		draw_arc(c, jr, 0, TAU, 48, Color(1, 1, 1, 0.35 * op + 0.1), 1.5, true)
		if bool(Settings.g("auto_sprint", true)):
			draw_arc(c, jr * 0.96, -PI * 0.5 - 0.7, -PI * 0.5 + 0.7, 14, Color(1, 1, 1, 0.5 * op), 2.5, true)
		var knob := c + (_joy_vec * jr if active else Vector2.ZERO)
		draw_circle(knob, jr * 0.38, Color(1, 1, 1, 0.38 * op + 0.1))
		draw_arc(knob, jr * 0.38, 0, TAU, 28, Color(1, 1, 1, 0.6 * op), 1.5, true)
		if editing:
			_text_center("MOVE", c + Vector2(0, jr + 14), 12, Color(1, 1, 1, 0.8), true)
			if _edit_sel == "joystick":
				draw_arc(c, jr + 6, 0, TAU, 40, Color.WHITE, 2.5, true)
	else:
		var hint := Vector2(size.x * 0.14, size.y * 0.74)
		draw_arc(hint, 54, 0, TAU, 40, Color(1, 1, 1, 0.09 * op), 1.5, true)

func _draw_crosshair() -> void:
	if Vr.active or not bool(Settings.g("show_crosshair", true)):
		return
	var c := size * 0.5
	var target_npc := player.aimed_npc(40.0)
	var col := Color(1, 0.4, 0.4, 0.9) if target_npc and target_npc.kind != "dummy" else Color(1, 1, 1, 0.85)
	if player.held:
		draw_arc(c, 9, 0, TAU, 24, Color(0.7, 0.9, 1.0, 0.9), 1.5, true)
		return
	var fade := 1.0 - player.ads * 0.85
	col.a *= fade
	draw_circle(c, 1.6, col)
	if player.ads < 0.6:
		var g := 4.0 + _spread
		for a in 4:
			var d := Vector2.from_angle(a * PI / 2.0)
			draw_line(c + d * g, c + d * (g + 5.0), col, 1.5, true)

func _draw_status(white: Color) -> void:
	# compact health: thin bar and number, top-left
	var hp_rect := Rect2(Vector2(20, 20), Vector2(120, 4))
	draw_rect(hp_rect, Color(1, 1, 1, 0.16), true)
	var low := player.hp <= 30.0
	draw_rect(Rect2(hp_rect.position, Vector2(hp_rect.size.x * player.hp / 100.0, hp_rect.size.y)), Color(1, 0.35, 0.3, 0.95) if low else Color(1, 1, 1, 0.9), true)
	_text(Vector2(20, 42), "%d" % int(ceil(player.hp)), 18, Color(1, 1, 1, 0.9))
	# state badges
	var badges := []
	if Game.frozen:
		badges.append("FROZEN")
	if Game.time_scale < 0.99:
		badges.append("SLOW %d%%" % int(Game.time_scale * 100.0))
	if absf(Game.gravity - Game.DEFAULT_GRAVITY) > 0.05:
		badges.append("G %.1f" % (Game.gravity / Game.DEFAULT_GRAVITY))
	var bx := 20.0
	for b in badges:
		var w := _font.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14
		draw_style_box(UIKit.flat(Color(1, 1, 1, 0.9), 2, Color.WHITE, 0, 0), Rect2(Vector2(bx, 52), Vector2(w, 20)))
		_text(Vector2(bx + 7, 67), b, 13, Color.BLACK)
		bx += w + 6
	# ammo near the fire button, only for guns
	if player.combat.is_gun() and not _placing():
		var ac := btn_center("attack") + Vector2(-btn_radius("attack") - 16, -btn_radius("attack") * 0.7)
		var txt := "RELOADING" if player.combat.reloading() else "%d / %d" % [player.ammo, player.combat.mag_size()]
		var col := Color(1, 0.4, 0.35) if player.ammo == 0 and not player.combat.reloading() else white
		_text_right(ac, txt, 22, col)
	# NPC card
	var info_npc := player.aimed_npc(12.0)
	var c := size * 0.5
	if info_npc:
		var lines := info_npc.status_text().split("\n")
		var w2 := 0.0
		for l in lines:
			w2 = maxf(w2, _font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
		var rect := Rect2(Vector2(c.x - (w2 + 28) * 0.5, c.y + 30), Vector2(w2 + 28, 20 * lines.size() + 14))
		draw_style_box(UIKit.flat(Color(0, 0, 0, 0.55), 3, Color(1, 1, 1, 0.14), 1, 0), rect)
		for i in lines.size():
			_text(rect.position + Vector2(14, 23 + i * 20), lines[i], 15, Color(1, 1, 1, 1.0 if i == 0 else 0.78))
	elif Game.selected and is_instance_valid(Game.selected) and player.aim_dist < 15.0 and player.aim_target and Game.owner_root(player.aim_target) == Game.selected:
		var nm: String = str(Game.selected.get("item_id")) if Game.selected.get("item_id") != null else str(Game.selected.name)
		_text_center(str(ItemDB.get_def(nm).get("name", nm)), c + Vector2(0, 38), 14, Color(1, 1, 1, 0.65))

## True while a medical reading is on screen (VR pops the HUD panel out for it).
func has_reading() -> bool:
	return _reading_t > 0.0 and not _reading.is_empty()

## True when the on-screen touch controls should be shown.
func touch_ui() -> bool:
	if Vr.active:
		return false
	match int(Settings.g("touch_ui", 0)):
		1:
			return true
		2:
			return false
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or not OS.has_feature("pc")

## Keyboard / mouse / controller prompts (replaces the touch buttons on desktop).
func _draw_pc_prompts() -> void:
	if Vr.active:
		return      # prompts float in the world (VrUi), the wrist panel stays uncluttered
	var cx := size.x * 0.5
	var il := player.interact_label()
	if il != "" and not _placing():
		_text_center("[%s] %s" % [Settings.binding_text("interact").split(" / ")[0], il], Vector2(cx, size.y * 0.5 + 44), 17, Color(1, 1, 1, 0.92), true)
	var held := player.tools.held != null
	if held:
		_text_center("[%s] release   ·   wheel: distance   ·   [%s] reset object" % [Settings.binding_text("grab").split(" / ")[0], Settings.binding_text("reset_object").split(" / ")[0]], Vector2(cx, size.y * 0.5 + 90), 14, Color(1, 1, 1, 0.7))
	var tips := "%s spawn menu   ·   %s pause   ·   %s tool   ·   %s grab   ·   %s reset object   ·   %s stats" % [
		Settings.binding_text("menu").split(" / ")[0], Settings.binding_text("pause").split(" / ")[0], Settings.binding_text("tool_select").split(" / ")[0],
		Settings.binding_text("grab").split(" / ")[0], Settings.binding_text("reset_object").split(" / ")[0], Settings.binding_text("perf_overlay").split(" / ")[0]]
	_text(Vector2(14, size.y - 12), tips, 13, Color(1, 1, 1, 0.38))

func _draw_context_text(white: Color) -> void:
	var h := player.tools.hint() if not _placing() else ""
	if h != "":
		_text_center(h, Vector2(size.x * 0.5, size.y * 0.5 + 68), 15, Color(1, 1, 1, 0.65))
	if _placing() and Game.placement:
		var info: String = Game.placement.info_text()
		_text_center(info, Vector2(size.x * 0.5, size.y * 0.5 + 68), 16, Color(1, 1, 1, 0.9) if Game.placement.valid else Color(1, 0.45, 0.4, 0.95))

func _draw_reading() -> void:
	if _reading_t <= 0.0 or _reading.is_empty():
		return
	var a := clampf(_reading_t, 0.0, 1.0)
	var lines: Array = _reading.get("lines", [])
	var w := 330.0
	var h := 40.0 + 21.0 * lines.size()
	var r := Rect2(Vector2(size.x * 0.5 - w * 0.5, size.y * 0.5 + 90.0), Vector2(w, h))
	if Vr.active:
		r = Rect2(Vector2(size.x - w - 16.0, 64.0), Vector2(w, h))
	draw_style_box(UIKit.flat(Color(0.03, 0.04, 0.045, 0.82 * a), 3, Color(0.6, 1.0, 0.7, 0.45 * a), 1, 0), r)
	var ok := bool(_reading.get("ok", true))
	_text(r.position + Vector2(12, 22), str(_reading.get("title", "Reading")).to_upper(), 14, Color(0.6, 1.0, 0.7, a) if ok else Color(1.0, 0.65, 0.5, a))
	var y := 44.0
	for l in lines:
		_text(r.position + Vector2(12, y), str(l), 14, Color(1, 1, 1, a))
		y += 21.0

func _draw_toasts() -> void:
	var ty := 74.0
	for t in _toasts:
		var a := clampf(float(t[1]), 0.0, 1.0)
		var tw := _font.get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28
		var tr := Rect2(Vector2(size.x * 0.5 - tw * 0.5, ty), Vector2(tw, 30))
		draw_style_box(UIKit.flat(Color(0, 0, 0, 0.62 * a), 3, Color(1, 1, 1, 0.14 * a), 1, 0), tr)
		_text_center(t[0], tr.get_center(), 16, Color(1, 1, 1, a))
		ty += 36

func _draw_hotbar(op: float) -> void:
	_slot_rects.clear()
	var n := Game.hotbar.size()
	if n == 0:
		return
	var sw := 50.0 * float(Settings.g("button_scale", 1.0))
	var gap := 6.0
	var total := n * sw + (n - 1) * gap
	var x0 := size.x * 0.5 - total * 0.5
	var y := size.y - sw - 10.0
	for i in n:
		var r := Rect2(Vector2(x0 + i * (sw + gap), y), Vector2(sw, sw))
		_slot_rects.append(r)
		var sel := i == Game.hotbar_index and not Game.holstered
		draw_style_box(UIKit.flat(Color(1, 1, 1, 0.9) if sel else Color(0, 0, 0, 0.36 * op + 0.08), 3, Color(1, 1, 1, 0.3 * op + 0.1), 1, 0), r)
		var id: String = Game.hotbar[i]
		UIKit.item_icon(self, id, r.get_center() + Vector2(0, 2), sw * 0.32, Color(0, 0, 0, 0.9) if sel else Color(1, 1, 1, 0.9))
		_text(r.position + Vector2(5, 13), str(i + 1), 11, Color(0, 0, 0, 0.6) if sel else Color(1, 1, 1, 0.4))
	var nm := str(ItemDB.get_def(Game.current_item()).get("name", ""))
	_text_center(nm.to_upper(), Vector2(size.x * 0.5, y - 10), 14, Color(1, 1, 1, 0.75), true)

func _draw_editor() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
	_text_center("LAYOUT EDITOR", Vector2(size.x * 0.5, 40), 26, Color.WHITE, true)
	_text_center("Drag a control to move it. Tap to select, then use the size buttons.", Vector2(size.x * 0.5, 68), 15, Color(1, 1, 1, 0.7))
	_edit_rects.clear()
	var labels := [["smaller", "SMALLER"], ["bigger", "BIGGER"], ["op_minus", "FADE"], ["op_plus", "SOLID"], ["reset", "RESET ONE"], ["reset_all", "RESET ALL"], ["done", "DONE"]]
	var bw := 110.0
	var total := labels.size() * bw + (labels.size() - 1) * 8.0
	var x := size.x * 0.5 - total * 0.5
	var y := 96.0
	for l in labels:
		var rr := Rect2(Vector2(x, y), Vector2(bw, 44))
		_edit_rects[l[0]] = rr
		var done: bool = l[0] == "done"
		draw_style_box(UIKit.flat(Color(1, 1, 1, 0.92) if done else Color(0.05, 0.05, 0.06, 0.92), 3, Color(1, 1, 1, 0.5), 1, 0), rr)
		_text_center(l[1], rr.get_center(), 15, Color.BLACK if done else Color.WHITE, true)
		x += bw + 8.0
	_text_center("Selected: %s" % (str(BTN[_edit_sel]["name"]) if BTN.has(_edit_sel) else "Move stick"), Vector2(size.x * 0.5, y + 62), 16, Color(1, 1, 1, 0.8))

# ------------------------------------------------------------------ text helpers

func _text(p: Vector2, s: String, sz: int, col: Color) -> void:
	draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _text_center(s: String, center: Vector2, sz: int, col: Color, head: bool = false) -> void:
	if s == "":
		return
	var f := UIKit.font_head() if head else _font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(f, center + Vector2(-w * 0.5, sz * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _text_right(p: Vector2, s: String, sz: int, col: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(_font, p + Vector2(-w, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
