class_name VrUi
extends Node3D
## The 2D interface in VR. Menus are drawn into a SubViewport and shown on a large flat panel
## floating in front of you; the laser from a controller turns into mouse movement and clicks
## on that panel. The HUD (health, hotbar, medical readings) lives on a small panel above
## your left controller; it appears when you look at it, and pops out in front of you while a
## medical reading is up. Toasts and the interact prompt are floating text in the world.

const MENU_PX := Vector2i(1280, 720)
const MENU_SIZE := Vector2(1.9, 1.069)
const HUD_PX := Vector2i(960, 540)
const HUD_SIZE := Vector2(0.30, 0.169)
const MENU_DIST := 1.35

var menu_vp: SubViewport
var menu_root: Control
var hud_vp: SubViewport
var hud_root: Control
var menu_quad: MeshInstance3D
var hud_quad: MeshInstance3D
var toast_label: Label3D
var prompt_label: Label3D
var perf_label: Label3D
var status_label: Label3D
var _age := 0.0
var rig: VrRig
var hud_alpha := 0.0
var popped := false

var _placed := false
var _menu_frames := 0
const MENU_WARMUP_FRAMES := 3
var _down := false
var _over := false
var _last_px := Vector2(-1, -1)
var _toast_t := 0.0
var _hud_mat: StandardMaterial3D
var _menu_mat: StandardMaterial3D
var _hud_hand := ""

func build(r: VrRig) -> void:
	rig = r
	name = "VrUi"
	menu_vp = _viewport(MENU_PX)
	menu_vp.transparent_bg = false      # the menu panel is opaque: no alpha blending of a render target
	menu_root = _root(menu_vp)
	hud_vp = _viewport(HUD_PX)
	hud_root = _root(hud_vp)
	_menu_mat = _material(menu_vp, true)
	_menu_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	_hud_mat = _material(hud_vp, false)
	menu_quad = _quad(MENU_SIZE, _menu_mat)
	menu_quad.name = "MenuPanel"
	menu_quad.visible = false
	add_child(menu_quad)
	hud_quad = _quad(HUD_SIZE, _hud_mat)
	hud_quad.name = "HudPanel"
	hud_quad.visible = false
	add_child(hud_quad)
	toast_label = _label(46, 0.0009)
	add_child(toast_label)
	prompt_label = _label(54, 0.0009)
	add_child(prompt_label)
	perf_label = _label(40, 0.0007)
	perf_label.name = "PerfReadout"
	perf_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(perf_label)
	status_label = _label(36, 0.0007)
	status_label.name = "StatusReadout"
	add_child(status_label)
	Game.toast.connect(_on_toast)
	Game.ui_state_changed.connect(_on_ui_state)
	_mount_hud(Settings.g("vr_lefty", false))

func _viewport(px: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = px
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_DISABLED
	vp.gui_snap_controls_to_pixels = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(vp)
	return vp

func _root(vp: SubViewport) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.theme = UIKit.theme()
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	vp.add_child(c)
	return c

func _material(vp: SubViewport, on_top: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = vp.get_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.disable_receive_shadows = true
	if on_top:
		m.no_depth_test = true
		m.render_priority = 60
	return m

func _quad(size: Vector2, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _label(font_size: int, pixel: float) -> Label3D:
	var l := Label3D.new()
	l.font_size = font_size
	l.pixel_size = pixel
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.shaded = false
	l.outline_size = 14
	l.modulate = Color(1, 1, 1, 1)
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.render_priority = 40
	l.visible = false
	return l

## The HUD panel rides on the left hand (right for left-handed play).
func _mount_hud(lefty: Variant) -> void:
	var hand := "right" if bool(lefty) else "left"
	if _hud_hand == hand:
		return
	_hud_hand = hand
	hud_quad.reparent(rig.hands[hand] as Node3D, false)
	_wrist_pose()

func _wrist_pose() -> void:
	hud_quad.top_level = false
	hud_quad.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.10, -0.03))
	hud_quad.scale = Vector3.ONE
	popped = false

# ------------------------------------------------------------------ menus

func _on_ui_state(blocking: bool) -> void:
	if blocking:
		show_menu()
	else:
		_over = false
		_down = false

## Places the menu panel in front of where you are looking.
func show_menu() -> void:
	recentre_menu()

func recentre_menu() -> void:
	var h := rig.head_pos()
	var f := rig.head_forward()
	var pos := h + f * MENU_DIST
	pos.y = h.y - 0.05
	menu_quad.global_position = pos
	menu_quad.global_basis = Basis.looking_at(f, Vector3.UP)
	_placed = true

## Converts a controller ray into a position on the menu panel.
## Returns {} when the ray misses, otherwise {px, dist, point}.
func pointer_hit(xf: Transform3D) -> Dictionary:
	var q := menu_quad.global_transform
	var n := q.basis.z
	var d := -xf.basis.z
	var denom := n.dot(d)
	if absf(denom) < 0.0001:
		return {}
	var t := n.dot(q.origin - xf.origin) / denom
	if t < 0.02:
		return {}
	var p := xf.origin + d * t
	var l := q.affine_inverse() * p
	if absf(l.x) > MENU_SIZE.x * 0.5 or absf(l.y) > MENU_SIZE.y * 0.5:
		return {}
	var px := Vector2((l.x / MENU_SIZE.x + 0.5) * MENU_PX.x, (0.5 - l.y / MENU_SIZE.y) * MENU_PX.y)
	return {"px": px, "dist": t, "point": p}

## Feeds the controller ray into the menu viewport as mouse input. `wheel` is -1/0/+1.
func update_pointer(xf: Transform3D, pressed: bool, wheel: float) -> Dictionary:
	var info := pointer_hit(xf)
	if info.is_empty():
		if _over:
			_over = false
			var mm := InputEventMouseMotion.new()
			mm.position = Vector2(-4000, -4000)
			mm.global_position = mm.position
			menu_vp.push_input(mm)
		if _down and not pressed:
			_send_button(_last_px, false)
		return info
	var px: Vector2 = info["px"]
	var mm2 := InputEventMouseMotion.new()
	mm2.position = px
	mm2.global_position = px
	mm2.relative = px - _last_px if _over else Vector2.ZERO
	mm2.button_mask = MOUSE_BUTTON_MASK_LEFT if _down else 0
	menu_vp.push_input(mm2)
	_over = true
	_last_px = px
	if pressed and not _down:
		_send_button(px, true)
	elif _down and not pressed:
		_send_button(px, false)
	if wheel != 0.0:
		for p2 in [true, false]:
			var w := InputEventMouseButton.new()
			w.button_index = MOUSE_BUTTON_WHEEL_UP if wheel > 0.0 else MOUSE_BUTTON_WHEEL_DOWN
			w.pressed = p2
			w.position = px
			w.global_position = px
			menu_vp.push_input(w)
	return info

func _send_button(px: Vector2, down: bool) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = down
	b.position = px
	b.global_position = px
	b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	menu_vp.push_input(b)
	_down = down

# ------------------------------------------------------------------ per frame

func _on_toast(t: String) -> void:
	toast_label.text = t
	_toast_t = 3.2

func _process(delta: float) -> void:
	if rig == null or rig.player == null:
		return
	var rd := Game.real_delta(delta)
	var ui_mode := Game.ui_blocking
	# The panel is only shown once its viewport has drawn a few frames, so an undrawn texture
	# can never appear as a blank (white) sheet in front of the eyes.
	_menu_frames = _menu_frames + 1 if ui_mode else 0
	menu_quad.visible = ui_mode and _menu_frames > MENU_WARMUP_FRAMES
	menu_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if ui_mode else SubViewport.UPDATE_DISABLED
	_update_hud(rd, ui_mode)
	_update_texts(rd, ui_mode)
	_mount_hud(Settings.g("vr_lefty", false))

func _update_hud(rd: float, ui_mode: bool) -> void:
	var want_pop := Game.hud != null and Game.hud.has_reading() and not ui_mode
	if want_pop and not popped:
		var xf := hud_quad.global_transform
		hud_quad.top_level = true
		hud_quad.global_transform = xf
		popped = true
	elif not want_pop and popped:
		_wrist_pose()
	var head := rig.head_pos()
	if popped:
		var f := rig.head_forward()
		var r := f.cross(Vector3.UP).normalized()
		var target := head + f * 1.0 + r * 0.38 + Vector3(0, -0.28, 0)
		hud_quad.global_position = hud_quad.global_position.lerp(target, clampf(rd * 5.0, 0.0, 1.0))
		hud_quad.global_basis = Basis.looking_at(f, Vector3.UP)
		hud_quad.scale = Vector3.ONE * 2.0
		hud_alpha = 1.0
	else:
		var to_head := head - hud_quad.global_position
		var dist := maxf(to_head.length(), 0.01)
		var facing := hud_quad.global_basis.z.dot(to_head / dist)
		hud_alpha = clampf((facing - 0.4) / 0.3, 0.0, 1.0) * clampf((1.0 - dist) / 0.3, 0.0, 1.0)
	if ui_mode:
		hud_alpha = 0.0
	hud_quad.visible = hud_alpha > 0.01
	_hud_mat.albedo_color = Color(1, 1, 1, hud_alpha)
	hud_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if hud_quad.visible else SubViewport.UPDATE_DISABLED

func _update_texts(rd: float, ui_mode: bool) -> void:
	var head := rig.head_pos()
	var f := rig.head_forward()
	# toast: small caption low in the view
	_toast_t -= rd
	toast_label.visible = _toast_t > 0.0 and not ui_mode
	if toast_label.visible:
		var tp := head + f * 1.2 + Vector3(0, -0.36, 0)
		toast_label.global_position = toast_label.global_position.lerp(tp, clampf(rd * 8.0, 0.0, 1.0)) if toast_label.global_position.distance_to(tp) < 1.0 else tp
		toast_label.modulate.a = clampf(_toast_t, 0.0, 1.0)
		toast_label.outline_modulate.a = 0.85 * clampf(_toast_t, 0.0, 1.0)
	# start-up status line: version, frame rate, whether a menu is open and what the controllers report
	_age += rd
	status_label.visible = _age < 120.0
	if status_label.visible:
		status_label.text = rig.status_text()
		var up := 0.62 if ui_mode else -0.33
		status_label.global_position = head + f * (1.35 if ui_mode else 1.0) + Vector3(0, up, 0)
	# performance readout (Settings > Developer performance overlay): top-left of the view, off in menus
	var ov: PerfOverlay = Game.main.overlay if Game.main != null else null
	perf_label.visible = ov != null and bool(Settings.g("perf_overlay", false)) and not ui_mode
	if perf_label.visible:
		perf_label.text = ov.short_text()
		var right := f.cross(Vector3.UP).normalized()
		perf_label.global_position = head + f * 1.3 + right * -0.42 + Vector3(0, 0.30, 0)
	# interact prompt floats above whatever the dominant hand points at
	var p := rig.player
	var txt := ""
	if not ui_mode and not p.knocked_out:
		var il := p.interact_label()
		if il != "":
			txt = ("[Y] " if bool(Settings.g("vr_lefty", false)) else "[B] ") + il
		elif p.tools:
			txt = p.tools.hint()
	prompt_label.visible = txt != ""
	if prompt_label.visible:
		prompt_label.text = txt
		var at: Vector3 = p.aim_point if p.aim_target != null else p.cam_origin() + p.cam_forward() * 1.6
		var d := clampf(head.distance_to(at), 0.7, 6.0)
		prompt_label.global_position = at + Vector3(0, 0.12 + d * 0.03, 0)
		prompt_label.pixel_size = 0.0005 * d
