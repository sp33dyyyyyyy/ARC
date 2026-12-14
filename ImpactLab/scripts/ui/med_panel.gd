class_name MedPanel
extends Control
## Medical interface: patient chart with an interactive body diagram, a 3D anatomy / X-ray
## inspection viewport, vitals and live clinical monitor, injury overview, diagnostics,
## treatments, equipment picker, treatment history and recovery progress. Also serves as the
## anatomical-model atlas (no patient). Fictional game simulation.

signal closed

const REGION_SHAPES := {   # normalised rectangles in a 0..1 box (front view; patient's left is screen right)
	"head": Rect2(0.40, 0.00, 0.20, 0.12),
	"neck": Rect2(0.45, 0.12, 0.10, 0.04),
	"thorax": Rect2(0.32, 0.16, 0.36, 0.17),
	"abdomen": Rect2(0.34, 0.33, 0.32, 0.10),
	"pelvis": Rect2(0.33, 0.43, 0.34, 0.09),
	"arm_l_u": Rect2(0.69, 0.16, 0.10, 0.18), "arm_l_f": Rect2(0.71, 0.34, 0.10, 0.24),
	"arm_r_u": Rect2(0.21, 0.16, 0.10, 0.18), "arm_r_f": Rect2(0.19, 0.34, 0.10, 0.24),
	"leg_l_u": Rect2(0.51, 0.52, 0.15, 0.22), "leg_l_l": Rect2(0.52, 0.74, 0.13, 0.26),
	"leg_r_u": Rect2(0.34, 0.52, 0.15, 0.22), "leg_r_l": Rect2(0.35, 0.74, 0.13, 0.26),
}
const VIEW_LABELS := {"external": "External", "skeletal": "Skeletal", "muscular": "Muscular", "nervous": "Nervous",
	"circulatory": "Circulatory", "organs": "Organs", "joints": "Joints", "combined": "Combined"}
const LAYER_LABELS := {"skin": "Skin", "skeleton": "Bones", "joint": "Joints", "muscle": "Muscle", "nerve": "Nerves", "vessel": "Vessels", "organ": "Organs"}

var npc: Npc
var patient: Patient
var atlas_mode := false
var atlas_view := "combined"
var sel_region := ""
var sel_struct := ""
var view: AnatomyView
var vt := VitalsTrace.new()

var _open := false
var _svp: SubViewport
var _svc: SubViewportContainer
var _cam: Camera3D
var _light: DirectionalLight3D
var _atlas_root: Node3D
var _yaw := 0.0
var _pitch := 0.15
var _dist := 2.6
var _target := Vector3.ZERO
var _drag_moved := 0.0
var _pressing := false
var _touches: Dictionary = {}
var _body: BodyDiagram
var _title: Label
var _banner: Label
var _info: Label
var _vitals: Label
var _vitals_big: Label
var _recovery: ProgressBar
var _recovery_label: Label
var _tabs: TabContainer
var _find_box: VBoxContainer
var _result_label: Label
var _monitor_tex: TextureRect
var _hist_box: VBoxContainer
var _setup_box: VBoxContainer
var _view_buttons: Dictionary = {}
var _layer_checks: Dictionary = {}
var _mode_btn: Button
var _tick := 0.0
var _hist_n := -1
var _last_result: Dictionary = {}
var _preset_idx := 0
var _held_npc_hold := false

# ------------------------------------------------------------------ lifecycle

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var frame := UIKit.panel(Color(0.045, 0.05, 0.055, 0.97))
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.anchor_left = 0.015
	frame.anchor_right = 0.985
	frame.anchor_top = 0.025
	frame.anchor_bottom = 0.975
	frame.offset_left = 0
	frame.offset_right = 0
	frame.offset_top = 0
	frame.offset_bottom = 0
	add_child(frame)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	frame.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	_title = UIKit.heading("Patient chart", 26)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(UIKit.icon_button("close", close))
	var note := UIKit.label(MedActions.DISCLAIMER, 13, UIKit.DIM)
	root.add_child(note)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	root.add_child(cols)
	cols.add_child(_build_left())
	cols.add_child(_build_middle())
	cols.add_child(_build_right())

func is_open() -> bool:
	return _open

func _host() -> Control:
	return self

# ------------------------------------------------------------------ public API

## Opens the chart for an NPC. `mode` "xray" jumps straight to the radiograph view.
func open_patient(n: Npc, mode: String = "") -> void:
	if n == null or not is_instance_valid(n):
		return
	if _open:
		_release()
	atlas_mode = false
	npc = n
	patient = n.health.patient
	Game.last_patient = n
	_title.text = "Patient chart  ·  %s" % n.npc_name
	_show()
	view = AnatomyView.new()
	view.attach(n)
	_setup_world_view(false)
	if n.state in [Npc.S.IDLE, Npc.S.WANDER, Npc.S.REST] and n.kind != "mannequin":
		n.exam_hold = true
		_held_npc_hold = true
	sel_region = ""
	sel_struct = ""
	_set_view("skeletal" if mode == "xray" else "combined")
	if mode == "xray":
		_set_xray(true)
	_focus(sel_region)
	_tabs.current_tab = 0
	_refresh_all()

## Opens the equipment picker (medical bag).
func open_equipment() -> void:
	if not _open:
		var n := Game.last_patient
		if n and is_instance_valid(n):
			open_patient(n)
		else:
			open_atlas("combined")
	_tabs.current_tab = _tab_index("Gear")

## Opens an anatomical model: a static figure with no patient.
func open_atlas(v: String = "combined") -> void:
	if _open:
		_release()
	atlas_mode = true
	atlas_view = v
	npc = null
	patient = null
	_title.text = "Anatomical model"
	_show()
	_setup_world_view(true)
	_set_view(v)
	_focus("")
	_tabs.current_tab = 0
	_refresh_all()

func close() -> void:
	if not _open:
		return
	_release()
	_open = false
	visible = false
	Game.pop_ui(self)
	closed.emit()

func _show() -> void:
	_open = true
	visible = true
	Game.push_ui(self)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	vt = VitalsTrace.new()
	_hist_n = -1

func _release() -> void:
	if view:
		view.detach()
		view = null
	if _held_npc_hold and npc and is_instance_valid(npc):
		npc.exam_hold = false
	_held_npc_hold = false
	if _svp:
		_svp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _atlas_root and is_instance_valid(_atlas_root):
		_atlas_root.queue_free()
		_atlas_root = null
	if _light and is_instance_valid(_light):
		_light.queue_free()
		_light = null

# ------------------------------------------------------------------ layout

func _build_left() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(250, 0)
	col.size_flags_stretch_ratio = 0.8
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	col.add_child(UIKit.section("Body"))
	_body = BodyDiagram.new()
	_body.panel = self
	_body.custom_minimum_size = Vector2(200, 260)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.region_picked.connect(_pick_region)
	col.add_child(_body)
	_info = UIKit.label("", 15)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_info)
	col.add_child(UIKit.section("Vitals"))
	_vitals_big = UIKit.label("", 22)
	col.add_child(_vitals_big)
	_vitals = UIKit.label("", 15, UIKit.DIM)
	_vitals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_vitals)
	_recovery_label = UIKit.label("Recovery", 14, UIKit.DIM)
	col.add_child(_recovery_label)
	_recovery = ProgressBar.new()
	_recovery.custom_minimum_size = Vector2(0, 16)
	_recovery.show_percentage = false
	_recovery.max_value = 100.0
	col.add_child(_recovery)
	return col

func _build_middle() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.5
	col.add_theme_constant_override("separation", 6)
	_svc = SubViewportContainer.new()
	_svc.stretch = true
	_svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_svc.custom_minimum_size = Vector2(300, 260)
	_svc.mouse_filter = Control.MOUSE_FILTER_STOP
	_svc.gui_input.connect(_view_input)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.03)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_svc)
	_svp = SubViewport.new()
	_svp.transparent_bg = false
	_svp.msaa_3d = Viewport.MSAA_DISABLED
	_svp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_svp.handle_input_locally = false
	_svc.add_child(_svp)
	_cam = Camera3D.new()
	_cam.cull_mask = AnatomyView.INSPECT_LAYER
	_cam.fov = 40.0
	_cam.near = 0.05
	_cam.far = 40.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.85, 0.9)
	env.ambient_light_energy = 0.75
	_cam.environment = env
	_svp.add_child(_cam)
	_banner = UIKit.label("", 14, Color(1, 0.85, 0.35))
	_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_banner.offset_left = 10
	_banner.offset_top = 6
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_svc.add_child(_banner)
	# zoom buttons overlay
	var zb := VBoxContainer.new()
	zb.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	zb.offset_left = -56
	zb.offset_right = -8
	zb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	zb.add_child(UIKit.button("+", func(): _zoom(0.8), 44))
	zb.add_child(UIKit.button("−", func(): _zoom(1.25), 44))
	zb.add_child(UIKit.button("⟳", func(): _focus(sel_region), 44))
	_svc.add_child(zb)
	var views := HFlowContainer.new()
	views.add_theme_constant_override("h_separation", 4)
	views.add_theme_constant_override("v_separation", 4)
	col.add_child(views)
	for v in AnatomyDB.VIEWS:
		var b := UIKit.button(VIEW_LABELS.get(v, v), func(): _set_view(v))
		b.toggle_mode = true
		_view_buttons[v] = b
		views.add_child(b)
	var mbar := HFlowContainer.new()
	mbar.add_theme_constant_override("h_separation", 4)
	col.add_child(mbar)
	_mode_btn = UIKit.button("Mode: Anatomical", func(): _toggle_xray())
	mbar.add_child(_mode_btn)
	return col

func _build_right() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.25
	col.add_theme_constant_override("separation", 6)
	_tabs = TabContainer.new()
	_tabs.add_theme_font_size_override("font_size", 15)
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_tabs)
	_find_box = _tab("Findings")
	var d := _tab("Diagnose")
	_diagnose_page(d)
	var vw := _tab("View")
	_view_page(vw)
	var t := _tab("Treat")
	_treat_page(t)
	var m := _tab("Monitor")
	_monitor_tex = TextureRect.new()
	_monitor_tex.custom_minimum_size = Vector2(300, 190)
	_monitor_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_monitor_tex.stretch_mode = TextureRect.STRETCH_SCALE
	m.add_child(_monitor_tex)
	m.add_child(UIKit.label("ECG (green)  ·  Pleth (blue)  ·  Respiration (yellow)", 13, UIKit.DIM))
	var e := _tab("Gear")
	_equipment_page(e)
	_hist_box = _tab("Log")
	_setup_box = _tab("Setup")
	_tabs.tab_changed.connect(func(_i): _refresh_pages())
	_result_label = UIKit.label("", 15, Color(0.7, 1.0, 0.75))
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_label.custom_minimum_size = Vector2(0, 80)
	col.add_child(_result_label)
	return col

func _tab(title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)
	_tabs.add_child(sc)
	return v

func _tab_index(title: String) -> int:
	for i in _tabs.get_tab_count():
		if _tabs.get_tab_title(i) == title:
			return i
	return 0

func _grid(parent: Control) -> HFlowContainer:
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	parent.add_child(g)
	return g

func _diagnose_page(p: VBoxContainer) -> void:
	p.add_child(UIKit.label("Applies to the selected body region (tap the diagram or the model).", 14, UIKit.DIM))
	var g := _grid(p)
	for a in [["Stethoscope", "stethoscope"], ["Blood pressure", "bp"], ["Pulse oximeter", "oximeter"], ["Temperature", "thermometer"],
			["ECG", "ecg"], ["Ultrasound", "ultrasound"], ["Exam torch", "torch"], ["Neuro exam", "neuro"], ["X-ray", "xray"], ["Examine fracture", "examine"]]:
		g.add_child(UIKit.button(a[0], func(): _act(a[1])))

func _view_page(p: VBoxContainer) -> void:
	p.add_child(UIKit.label("Layers shown in the inspection model", 14, UIKit.DIM))
	var layers := HFlowContainer.new()
	layers.add_theme_constant_override("h_separation", 4)
	p.add_child(layers)
	for l in AnatomyDB.LAYERS:
		var cb := CheckBox.new()
		cb.text = LAYER_LABELS.get(l, l)
		cb.focus_mode = Control.FOCUS_NONE
		cb.custom_minimum_size = Vector2(0, 40)
		cb.button_pressed = true
		cb.toggled.connect(func(on): _layer_toggled(l, on))
		_layer_checks[l] = cb
		layers.add_child(cb)
	p.add_child(UIKit.slider_row("Structure opacity", 0.15, 1.0, 0.05, 1.0, func(v): _opacity(v), "%.2f"))
	p.add_child(UIKit.slider_row("Skin opacity", 0.0, 1.0, 0.05, 0.12, func(v): _skin_opacity(v), "%.2f"))
	p.add_child(UIKit.check_row("Clinical colours (findings)", true, func(on): _clinical(on)))
	var key := UIKit.label("Colour key: tissue colour normal · amber minor · orange moderate · red severe or fracture · violet dislocation", 13, UIKit.DIM)
	key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(key)

func _treat_page(p: VBoxContainer) -> void:
	p.add_child(UIKit.label("Applies to the selected body region unless noted.", 14, UIKit.DIM))
	var g := _grid(p)
	for a in [["Gauze", "gauze"], ["Dressing", "dressing"], ["Bandage", "bandage"], ["Splint", "splint"], ["Cast", "cast"], ["Reduce / align", "reduce"],
			["Cervical collar", "collar"], ["Spine board", "board"], ["Oxygen on/off", "oxygen"], ["IV fluids", "iv"], ["Analgesic", "analgesic"], ["Sedation", "sedation"],
			["Defibrillator", "aed"], ["CPR (2 s)", "cpr"], ["Surgery", "surgery"], ["Rehab session", "rehab"],
			["Rescue breath", "breath"], ["Epinephrine", "epi"], ["Tourniquet on/off", "tourniquet"], ["Needle decompression", "needle"], ["Blood transfusion", "blood"], ["Defibrillator pads", "pads"], ["Bag-valve mask", "bvm"], ["Check pulse", "pulse"]]:
		g.add_child(UIKit.button(a[0], func(): _act(a[1])))
	var g2 := _grid(p)
	g2.add_child(UIKit.button("Remove splint", func():
		if patient and sel_region != "":
			patient.remove_splint(sel_region)
			_say_result({"ok": true, "title": "Splint", "lines": ["Splint removed from %s." % MedActions.region_label(sel_region)]})))
	g2.add_child(UIKit.button("Remove cast", func():
		if patient and sel_region != "":
			patient.remove_cast(sel_region)
			_say_result({"ok": true, "title": "Cast", "lines": ["Cast removed from %s." % MedActions.region_label(sel_region)]})))
	g2.add_child(UIKit.button("Remove collar", func():
		if patient:
			patient.remove_collar()
			_say_result({"ok": true, "title": "Collar", "lines": ["Cervical collar removed."]})))
	g2.add_child(UIKit.button("Remove spine board", func():
		if patient:
			patient.remove_backboard()
			_say_result({"ok": true, "title": "Spine board", "lines": ["Spine board removed."]})))

func _equipment_page(p: VBoxContainer) -> void:
	p.add_child(UIKit.label("Add handheld equipment to your hotbar, then aim at a patient and use it.", 14, UIKit.DIM))
	for cat in ["diagnostics", "supplies", "rehab"]:
		p.add_child(UIKit.section(str(cat).capitalize()))
		for id in MedActions.EQUIPMENT:
			var def: Dictionary = MedActions.EQUIPMENT[id]
			if def["category"] != cat:
				continue
			var row := HBoxContainer.new()
			var l := UIKit.label("%s\n%s" % [def["name"], def["desc"]], 14)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			row.add_child(UIKit.button("Hotbar", func():
				Game.add_to_hotbar(id)
				Game.toast.emit("%s added to the hotbar" % def["name"]), 96))
			p.add_child(row)

# ------------------------------------------------------------------ 3D inspection view

func _setup_world_view(atlas: bool) -> void:
	_svp.own_world_3d = atlas
	if not atlas:
		_svp.world_3d = get_tree().root.world_3d
	_svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var q := clampi(int(Settings.g("anat_quality", 1)), 0, 2)
	_svp.scaling_3d_scale = [0.6, 0.8, 1.0][q]
	if _light and is_instance_valid(_light):
		_light.queue_free()
	_light = DirectionalLight3D.new()
	_light.light_energy = 0.7
	_light.shadow_enabled = false
	_light.light_cull_mask = AnatomyView.INSPECT_LAYER
	_cam.add_child(_light)
	_light.rotation_degrees = Vector3(-10, 20, 0)
	if _atlas_root and is_instance_valid(_atlas_root):
		_atlas_root.queue_free()
		_atlas_root = null
	if atlas:
		_rebuild_atlas()
	_banner_update()

func _rebuild_atlas() -> void:
	if _atlas_root and is_instance_valid(_atlas_root):
		_atlas_root.queue_free()
	_atlas_root = AnatomyView.static_figure(atlas_view, Vector3(1, 0.2, 1))
	_svp.add_child(_atlas_root)
	_set_layers_recursive(_atlas_root, AnatomyView.INSPECT_LAYER)

func _set_layers_recursive(n: Node, mask: int) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers = mask
	for c in n.get_children():
		_set_layers_recursive(c, mask)

func _focus(region: String) -> void:
	_yaw = 0.0
	_pitch = 0.12
	if atlas_mode:
		var wl := AnatomyView.static_layout()
		if region == "":
			_target = Vector3(0, 0.95, 0)
			_dist = 3.0
		else:
			_target = (wl[AnatomyDB.REGION_BONE[region]] as Vector3) + Vector3(0, -0.1, 0)
			_dist = 1.2
		_place_cam()
		return
	if npc and npc.posture in ["lie"]:
		_pitch = 1.0
	_dist = 3.1 if region == "" else 1.15
	_place_cam()

func _place_cam() -> void:
	if _cam == null:
		return
	var target := _target
	var fwd := Vector3(0, 0, 1)
	if not atlas_mode and npc and is_instance_valid(npc):
		var hs := npc.rig.hs
		var anchor: Node3D = npc.rig.vis["pelvis"]
		target = anchor.global_position + Vector3(0, -0.02 * hs, 0)
		if sel_region != "":
			var b: String = AnatomyDB.REGION_BONE[sel_region]
			target = (npc.rig.vis[b] as Node3D).global_position
			if sel_region in ["leg_l_u", "leg_r_u", "arm_l_u", "arm_r_u", "arm_l_f", "arm_r_f", "leg_l_l", "leg_r_l"]:
				target += (npc.rig.vis[b] as Node3D).global_basis.y * -0.15 * hs
		fwd = -npc.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3(0, 0, -1)
	elif atlas_mode:
		if sel_region != "":
			var wl := AnatomyView.static_layout()
			target = (wl[AnatomyDB.REGION_BONE[sel_region]] as Vector3)
		fwd = Vector3(0, 0, 1)
	var dir := fwd.rotated(Vector3.UP, _yaw)
	var off := dir * cos(_pitch) * _dist + Vector3(0, sin(_pitch) * _dist, 0)
	_cam.global_position = target + off
	_cam.look_at(target, Vector3.UP)

func _zoom(f: float) -> void:
	_dist = clampf(_dist * f, 0.35, 6.0)

func _view_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom(0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom(1.1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pressing = true
				_drag_moved = 0.0
			else:
				if _pressing and _drag_moved < 10.0:
					_tap(mb.position)
				_pressing = false
	elif ev is InputEventMouseMotion and _pressing:
		var mm := ev as InputEventMouseMotion
		_drag_moved += mm.relative.length()
		_yaw -= mm.relative.x * 0.01
		_pitch = clampf(_pitch + mm.relative.y * 0.008, -1.4, 1.4)
	elif ev is InputEventMagnifyGesture:
		_zoom(1.0 / maxf((ev as InputEventMagnifyGesture).factor, 0.2))

func _tap(pos: Vector2) -> void:
	if _cam == null:
		return
	var o := _cam.project_ray_origin(pos)
	var d := _cam.project_ray_normal(pos)
	var id := ""
	if atlas_mode:
		id = AnatomyView.static_pick(atlas_view, o, d)
	elif view:
		id = view.pick(o, d)
	_select_struct(id)

func _select_struct(id: String) -> void:
	sel_struct = id
	if view:
		view.select(id)
	if id != "":
		var def := AnatomyDB.get_def(id)
		sel_region = str(def.get("region", sel_region))
	_refresh_all()

func _pick_region(r: String) -> void:
	sel_region = r if r != sel_region else ""
	sel_struct = ""
	if view:
		view.select("")
	_focus(sel_region)
	_refresh_all()

func _set_view(v: String) -> void:
	atlas_view = v
	for k in _view_buttons:
		(_view_buttons[k] as Button).button_pressed = (k == v)
	var on := AnatomyDB.layers_for_view(v)
	for l in _layer_checks:
		(_layer_checks[l] as CheckBox).set_pressed_no_signal(l in on or l == "skin")
	if atlas_mode:
		_rebuild_atlas()
	elif view:
		if view.mode == "xray":
			view.mode = "anatomy"
			view.set_mode("anatomy")
			_mode_btn.text = "Mode: Anatomical"
		view.set_view(v)
	_banner_update()

func _layer_toggled(l: String, on: bool) -> void:
	if view:
		view.set_layer(l, on)

func _opacity(v: float) -> void:
	if view:
		view.set_opacity(v)

func _skin_opacity(v: float) -> void:
	if view:
		view.set_skin_opacity(v)

func _clinical(on: bool) -> void:
	if view:
		view.clinical_colours = on
		view._stamp = -1

func _set_xray(on: bool) -> void:
	if view == null:
		return
	view.set_mode("xray" if on else "anatomy")
	_mode_btn.text = "Mode: X-ray" if on else "Mode: Anatomical"
	if on:
		for k in _view_buttons:
			(_view_buttons[k] as Button).button_pressed = false
	_banner_update()

func _toggle_xray() -> void:
	if view != null:
		_set_xray(view.mode != "xray")

func _banner_update() -> void:
	if atlas_mode:
		_banner.text = "Anatomical model  ·  schematic, not to scale"
	elif view and view.mode == "xray":
		_banner.text = "Radiograph  ·  bone density only, soft-tissue injury is not visible"
	else:
		_banner.text = "Enhanced anatomical visualisation  ·  not a real radiograph"

# ------------------------------------------------------------------ actions

func _act(action: String) -> void:
	if patient == null:
		return
	var region := sel_region if sel_region != "" else "thorax"
	var opts := {"dt": 3.0}
	var res := MedActions.perform(action, patient, region, opts)
	if action == "xray" and bool(res.get("ok", false)) and view:
		_set_xray(true)
		if sel_region != "":
			_focus(sel_region)
	Sfx.play2d("monitor_beep" if bool(res.get("ok", false)) else "ui_click", -10.0, 1.0, "Medical")
	if npc and is_instance_valid(npc):
		npc.after_med_action(res)
	_say_result(res)
	_refresh_all()

func _say_result(res: Dictionary) -> void:
	_last_result = res
	var lines: Array = res.get("lines", [res.get("msg", "")])
	_result_label.text = "%s\n%s" % [str(res.get("title", "")), "\n".join(PackedStringArray(lines.map(func(x): return str(x))))]
	_result_label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.75) if bool(res.get("ok", true)) else Color(1.0, 0.65, 0.5))

# ------------------------------------------------------------------ refresh

func _process(delta: float) -> void:
	if not _open:
		return
	if npc != null and not is_instance_valid(npc):
		close()
		return
	if patient:
		vt.step(patient, delta)
	_place_cam()
	if view:
		view.update(delta)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_refresh_live()

func _refresh_all() -> void:
	_refresh_live()
	_refresh_pages()

func _refresh_live() -> void:
	if _body:
		_body.queue_redraw()
	if atlas_mode or patient == null:
		_vitals_big.text = ""
		_vitals.text = ""
		_recovery.visible = false
		_recovery_label.visible = false
		_info.text = _struct_text()
		return
	_recovery.visible = true
	_recovery_label.visible = true
	var p := patient
	_vitals_big.text = "HR %d   %d/%d   SpO₂ %d%%" % [int(p.hr), int(p.sbp), int(p.dbp), int(p.spo2)]
	var cons := "Alert" if p.consciousness > 85.0 else ("Drowsy" if p.consciousness > 55.0 else ("Responds to pain" if p.consciousness > 25.0 else "Unresponsive"))
	_vitals.text = "RR %d/min  ·  Temp %.1f °C\nConsciousness: %s (%d)\nPain %d/100  ·  Mobility %d%%\nBlood volume %d%%  ·  Triage: %s%s" % [
		int(p.rr), p.temp, cons, int(p.consciousness), int(p.pain), int(p.mobility() * 100.0), int(p.volume_fraction() * 100.0), p.triage(),
		"\nCardiac arrest" if p.arrest else ""]
	var pr := _recovery_progress()
	_recovery.value = pr * 100.0
	_recovery_label.text = "Recovery progress  %d%%" % int(pr * 100.0)
	_info.text = _struct_text()
	if _tabs.current_tab == _tab_index("Monitor"):
		var img := vt.render(300, 190)
		var tex := ImageTexture.create_from_image(img)
		_monitor_tex.texture = tex
	if _tabs.current_tab == _tab_index("Log") and patient.history.size() != _hist_n:
		_refresh_pages()

## 0..1: how far the patient is from fully healthy (fractures, tissue, vitals).
func _recovery_progress() -> float:
	var p := patient
	var worst := 0.0
	for r in AnatomyDB.REGIONS:
		worst = maxf(worst, 1.0 - p.region_condition(r))
	var acute := maxf(1.0 - p.volume_fraction() / 0.9, 0.0)
	var d := clampf(maxf(worst, acute), 0.0, 1.0)
	var frac_part := 0.0
	var nf := 0
	for b in p.frac:
		if int(p.frac[b]) > 0:
			nf += 1
			frac_part += float(p.frac_progress.get(b, 0.0))
	if nf > 0:
		return clampf(1.0 - d * 0.6 - (1.0 - frac_part / nf) * 0.4, 0.0, 1.0)
	return clampf(1.0 - d, 0.0, 1.0)

func _struct_text() -> String:
	var out := ""
	if sel_region != "":
		out += "Region: %s" % MedActions.region_label(sel_region)
		if patient:
			out += "  (%d%%)" % int(patient.region_condition(sel_region) * 100.0)
		out += "\n"
	if sel_struct != "":
		var def := AnatomyDB.get_def(sel_struct)
		out += "Selected: %s  ·  %s" % [def.get("name", sel_struct), AnatomyDB.SYSTEM_NAMES.get(def.get("system", ""), "")]
		if patient:
			var st := patient.structure_state(sel_struct)
			out += "\nCondition: %s  (%d%%)" % [st.get("status", "Normal"), int(float(st.get("integrity", 1.0)) * 100.0)]
	elif sel_region == "":
		out += "Tap a body region, or tap a structure in the model."
	return out

func _refresh_pages() -> void:
	if patient == null:
		_fill_atlas_pages()
		return
	_fill_findings()
	_fill_history()
	_fill_setup()

func _clear(box: Control) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func _fill_atlas_pages() -> void:
	_clear(_find_box)
	_find_box.add_child(UIKit.label("Anatomical model", 18))
	var t := UIKit.label("Rotate with a finger or the mouse, pinch / scroll to zoom. Tap any structure to name it. Switch views and layers below the model. Use a patient to see injuries, diagnostics and treatment.", 15, UIKit.DIM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_find_box.add_child(t)
	if sel_struct != "":
		var def := AnatomyDB.get_def(sel_struct)
		_find_box.add_child(UIKit.label("%s" % def.get("name", ""), 20))
		_find_box.add_child(UIKit.label("System: %s\nRegion: %s" % [AnatomyDB.SYSTEM_NAMES.get(def.get("system", ""), ""), MedActions.region_label(str(def.get("region", "")))], 15, UIKit.DIM))
	_clear(_hist_box)
	_clear(_setup_box)

func _fill_findings() -> void:
	_clear(_find_box)
	var p := patient
	if sel_region == "":
		_find_box.add_child(UIKit.label("Injury overview", 18))
		var any := false
		for r in AnatomyDB.REGIONS:
			var f := p.region_findings(r)
			if f.is_empty():
				continue
			any = true
			var b := UIKit.button("%s  ·  %d%%" % [MedActions.region_label(r), int(p.region_condition(r) * 100.0)], func(): _pick_region(r))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_find_box.add_child(b)
			for s in f:
				var l := UIKit.label("   %s: %s" % [s["name"], s["status"]], 14, _sev_colour(int(s["severity"])))
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				_find_box.add_child(l)
		if not any:
			_find_box.add_child(UIKit.label("No injuries found.", 15, UIKit.DIM))
		var dis := p.disabilities()
		if not dis.is_empty():
			_find_box.add_child(UIKit.label("Disabled or paralysed", 18))
			for dd in dis:
				var dl := UIKit.label("   %s: %s (%d%% function), %s" % [dd["limb"], dd["state"], int(float(dd["function"]) * 100.0), dd["cause"]], 14, Color(1.0, 0.55, 0.3))
				dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				_find_box.add_child(dl)
		_extra_findings(_find_box)
		return
	_find_box.add_child(UIKit.label(MedActions.region_label(sel_region), 20))
	_find_box.add_child(UIKit.label("Condition %d%%  ·  Motor %d%%  ·  Sensation %d%%  ·  Circulation %d%%" % [
		int(p.region_condition(sel_region) * 100.0), int(p.motor(sel_region) * 100.0), int(p.sensation(sel_region) * 100.0), int(p.circulation(sel_region) * 100.0)], 14, UIKit.DIM))
	var f2 := p.region_findings(sel_region)
	if f2.is_empty():
		_find_box.add_child(UIKit.label("No injuries found in this region.", 15, UIKit.DIM))
	for s in f2:
		var l2 := UIKit.label("%s: %s" % [s["name"], s["status"]], 15, _sev_colour(int(s["severity"])))
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_find_box.add_child(l2)
	if p.splint.get(sel_region, false):
		_find_box.add_child(UIKit.label("Splinted", 14, Color(0.6, 0.85, 1.0)))
	if p.cast.get(sel_region, false):
		_find_box.add_child(UIKit.label("In a cast", 14, Color(0.6, 0.85, 1.0)))
	if p.dressing.has(sel_region):
		_find_box.add_child(UIKit.label("Dressing: %s" % str(p.dressing[sel_region].get("type", "")), 14, Color(0.6, 0.85, 1.0)))
	_extra_findings(_find_box)

func _extra_findings(box: Control) -> void:
	var p := patient
	if p.collar:
		box.add_child(UIKit.label("Cervical collar fitted", 14, Color(0.6, 0.85, 1.0)))
	if p.backboard:
		box.add_child(UIKit.label("On a spine board", 14, Color(0.6, 0.85, 1.0)))
	elif p.spinal_unstable():
		box.add_child(UIKit.label("Unstable spine: moving the patient may injure the cord", 14, Color(1.0, 0.55, 0.3)))
	if p.oxygen_flow > 0.0:
		box.add_child(UIKit.label("Oxygen mask: %d L/min" % int(p.oxygen_flow), 14, Color(0.6, 0.85, 1.0)))
	if p.iv_active:
		box.add_child(UIKit.label("IV drip running", 14, Color(0.6, 0.85, 1.0)))
	for r in p.tourniquet:
		var mins := float(p.tourniquet[r]) / 60.0
		box.add_child(UIKit.label("Tourniquet on %s for %d min" % [MedActions.region_label(str(r)), int(mins)], 14, Color(1.0, 0.7, 0.3) if mins > 60.0 else Color(0.6, 0.85, 1.0)))
	if p.arrest and p.comp_count > 0:
		box.add_child(UIKit.label("CPR: %d compressions, %d breaths, quality %d%%" % [p.comp_count, p.breath_count, int(p.cpr_quality * 100.0)], 14, Color(0.6, 0.85, 1.0)))
	if p.epi_t > 0.0:
		box.add_child(UIKit.label("Epinephrine active (%d s left)" % int(p.epi_t), 14, Color(0.6, 0.85, 1.0)))
	if p.transfusing > 1.0:
		box.add_child(UIKit.label("Blood transfusing (%d ml to go)" % int(p.transfusing), 14, Color(0.6, 0.85, 1.0)))
	_fracture_cards(box)

## Fracture classification: type, location, displacement, fixation and healing stage per fractured bone.
func _fracture_cards(box: Control) -> void:
	var p := patient
	var shown := false
	for b in p.fx:
		var bd := AnatomyDB.get_def(b)
		if sel_region != "" and str(bd.get("region", "")) != sel_region:
			continue
		var c := BoneMech.classify(p, b)
		if c.is_empty():
			continue
		if not shown:
			shown = true
			box.add_child(UIKit.section("Fracture classification"))
		var tl := UIKit.label(str(c["title"]), 15, c["colour"])
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(tl)
		var dl := UIKit.label("   " + "\n   ".join(PackedStringArray(c["lines"].map(func(x): return str(x)))), 13, UIKit.DIM)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(dl)

func _sev_colour(sev: int) -> Color:
	return [UIKit.TEXT, Color(1.0, 0.85, 0.3), Color(1.0, 0.6, 0.25), Color(1.0, 0.35, 0.3)][clampi(sev, 0, 3)]

func _fill_history() -> void:
	_clear(_hist_box)
	var p := patient
	_hist_n = p.history.size()
	_hist_box.add_child(UIKit.label("Treatment history", 18))
	if p.history.is_empty():
		_hist_box.add_child(UIKit.label("Nothing recorded yet.", 14, UIKit.DIM))
	for i in range(p.history.size() - 1, -1, -1):
		var h: Dictionary = p.history[i]
		var m := int(float(h["t"]) / 60.0)
		var l := UIKit.label("[%02d:%02d] %s" % [m / 60, m % 60, h["text"]], 14, UIKit.DIM if i != p.history.size() - 1 else UIKit.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hist_box.add_child(l)

func _fill_setup() -> void:
	_clear(_setup_box)
	var p := patient
	_setup_box.add_child(UIKit.label("%s  ·  %d y  ·  %s  ·  %d cm  ·  %d kg" % [p.patient_name, p.age, p.sex, p.height_cm, int(p.weight_kg)], 16))
	var ids: Array = MedScenario.PRESETS.keys()
	var names: Array = []
	for k in ids:
		names.append(MedScenario.PRESETS[k])
	_setup_box.add_child(UIKit.option_row("Condition preset", names, clampi(_preset_idx, 0, names.size() - 1), func(i): _preset_idx = i))
	var g := _grid(_setup_box)
	g.add_child(UIKit.button("Apply preset", func():
		MedScenario.apply_preset(p, ids[_preset_idx])
		_after_setup("Applied: %s" % MedScenario.PRESETS[ids[_preset_idx]])))
	g.add_child(UIKit.button("Reset patient", func():
		p.fully_heal()
		_after_setup("Patient reset to healthy")))
	if npc and is_instance_valid(npc) and npc.kind != "mannequin":
		if npc.state == Npc.S.ASSIST:
			g.add_child(UIKit.button("Stop assisting", func():
				npc.end_assist()
				_refresh_all()))
		else:
			g.add_child(UIKit.button("Assist walking", func():
				if Game.player and npc.start_assist(Game.player):
					Game.toast.emit("Assisting %s" % npc.npc_name)
					close()))
		g.add_child(UIKit.button("Reassure", func():
			npc.mind.reassure(40.0)
			npc.fear = maxf(0.0, npc.fear - 40.0)
			npc.say("calm", true)
			_say_result({"ok": true, "title": "Reassure", "lines": ["%s looks calmer." % npc.npc_name]})))
		g.add_child(UIKit.button("Help up", func():
			if npc.state == Npc.S.RAGDOLL and p.is_conscious():
				npc.start_getup()
				close()
			else:
				_say_result({"ok": false, "title": "Help up", "lines": ["%s can't be helped up right now." % npc.npc_name]})))
	if npc and is_instance_valid(npc) and (npc.kind == "mannequin" or npc.state == Npc.S.POSED):
		var poses := ["stand", "sit_chair", "sit_up", "lie"]
		var pi := maxi(poses.find(npc.posture), 0)
		_setup_box.add_child(UIKit.option_row("Pose", ["Standing", "Seated", "Sitting up", "Lying"], pi, func(i):
			npc.set_pose(poses[i])))
	_setup_box.add_child(UIKit.check_row("Pause medical progression", bool(Settings.g("pause_progression", false)), func(v): Settings.set_value("pause_progression", v)))
	_setup_box.add_child(UIKit.slider_row("Recovery speed", 0.25, 4.0, 0.25, float(Settings.g("recovery_speed", 1.0)), func(v): Settings.set_value("recovery_speed", v), "%.2fx"))
	_setup_box.add_child(UIKit.check_row("Invulnerable patient", p.invulnerable, func(v): p.invulnerable = v))

func _after_setup(msg: String) -> void:
	if npc and is_instance_valid(npc):
		npc.health.sync()
	_say_result({"ok": true, "title": "Patient", "lines": [msg]})
	if view:
		view._stamp = -1
	_refresh_all()

# ------------------------------------------------------------------ body diagram

class BodyDiagram extends Control:
	signal region_picked(region: String)
	var panel: MedPanel

	func _rect_for(r: String) -> Rect2:
		var s := size
		var box := Vector2(minf(s.x, s.y * 0.62), minf(s.y, s.x / 0.62))
		var off := (s - box) * 0.5
		var u := REGION_SHAPES[r] as Rect2
		return Rect2(off + u.position * box, u.size * box)

	func _gui_input(ev: InputEvent) -> void:
		var pos := Vector2.ZERO
		var hit := false
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			pos = (ev as InputEventMouseButton).position
			hit = true
		if not hit:
			return
		var best := ""
		var best_d := 1e9
		for r in REGION_SHAPES:
			var rc := _rect_for(r).grow(6.0)
			if rc.has_point(pos):
				var d := (rc.get_center() - pos).length()
				if d < best_d:
					best_d = d
					best = r
		if best != "":
			region_picked.emit(best)
			accept_event()

	func _draw() -> void:
		for r in REGION_SHAPES:
			var rc := _rect_for(r)
			var cond := 1.0
			var tag := ""
			if panel and panel.patient:
				cond = panel.patient.region_condition(r)
				if panel.patient.fracture_grade(r) > 0:
					tag = "F"
				for j in panel.patient.disloc:
					if panel.patient.disloc[j] and AnatomyDB.JOINTS[j]["region"] == r:
						tag = "D"
			var col := Color(0.30, 0.34, 0.38)
			if cond < 0.92:
				col = Color(0.8, 0.7, 0.2) if cond > 0.7 else (Color(0.9, 0.5, 0.15) if cond > 0.4 else Color(0.85, 0.15, 0.15))
			var selected: bool = panel != null and panel.sel_region == r
			if r == "head":
				draw_circle(rc.get_center(), minf(rc.size.x, rc.size.y) * 0.55, col)
				draw_arc(rc.get_center(), minf(rc.size.x, rc.size.y) * 0.55, 0, TAU, 24, Color.WHITE if selected else Color(1, 1, 1, 0.3), 3.0 if selected else 1.0)
			else:
				draw_rect(rc, col)
				draw_rect(rc, Color.WHITE if selected else Color(1, 1, 1, 0.3), false, 3.0 if selected else 1.0)
			if tag != "":
				draw_string(UIKit.font(), rc.get_center() + Vector2(-5, 6), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		draw_string(UIKit.font(), Vector2(4, size.y * 0.5), "R", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIKit.DIM)
		draw_string(UIKit.font(), Vector2(size.x - 14, size.y * 0.5), "L", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIKit.DIM)
