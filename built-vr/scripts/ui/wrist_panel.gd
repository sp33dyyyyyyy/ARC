class_name WristPanel
extends Node3D
## Wrist-mounted tablet: a SubViewport shown on a quad, clicked with a pointer ray from the
## other controller (trigger = click, stick = scroll). Child of the wrist controller.

const SIZE_M := Vector2(0.46, 0.345)
const VP_SIZE := Vector2i(1280, 960)
const RAIL := [["timber", "Timber"], ["sheets", "Sheets"], ["fasteners", "Fasteners"], ["tools", "Tools"], ["power", "Power"], ["equipment", "Bench"], ["safety", "Safety"], ["access", "Access"], ["concrete", "Concrete"], ["worlds", "Worlds"], ["online", "Online"], ["favourites", "Saved"], ["recents", "Recent"], ["search", "Search"], ["settings", "Settings"]]

var viewport: SubViewport
var catalogue: CatalogueTab
var settings_tab: SettingsTab
var online_tab: OnlineTab
var worlds_tab: WorldsTab
var saver: Autosaver
var quick_row: HBoxContainer
var toast_label: Label
var quad: MeshInstance3D

var _spawner: Spawner
var _pointer: XRController3D
var _rig: XRRig
var _grab_fn: Callable
var _line: MeshInstance3D
var _trigger_down := false
var _scroll_cooldown := 0.0
var _open := true
var _last_uv := PanelPointer.MISS
var _last_pos := Vector2.ZERO
var _rail_buttons := {}
var _title: Label

func setup(spawner: Spawner, spawn_parent: Node3D, world: World, rig: XRRig, pointer: XRController3D, grab_fn: Callable, session: NetSession = null, autosaver: Autosaver = null) -> void:
	saver = autosaver
	_spawner = spawner
	_rig = rig
	_pointer = pointer
	_grab_fn = grab_fn

	viewport = SubViewport.new()
	viewport.size = VP_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	viewport.gui_disable_input = false
	add_child(viewport)

	var root := PanelContainer.new()
	root.theme = UITheme.make()
	root.add_theme_stylebox_override("panel", UITheme.panel_style())
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(root)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	var title := Label.new()
	title.text = "BUILT VR   -   X hides this tablet"
	title.modulate = UITheme.ORANGE
	col.add_child(title)
	_title = title
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 14)
	col.add_child(main)
	var rail := VBoxContainer.new()
	rail.custom_minimum_size = Vector2(190, 0)
	rail.add_theme_constant_override("separation", 3)
	main.add_child(rail)
	for r in RAIL:
		if r[0] in ["worlds", "favourites", "settings"]:
			var gap := Control.new()                    # a little air between the groups: things to build with | your worlds | lists | settings
			gap.custom_minimum_size.y = 7
			rail.add_child(gap)
		var b := UITheme.button(r[1])
		b.custom_minimum_size.y = 42
		b.add_theme_font_size_override("font_size", 24)        # fourteen of them have to fit the tablet's height
		b.pressed.connect(show_mode.bind(r[0]))
		rail.add_child(b)
		_rail_buttons[r[0]] = b
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(content)

	var spawn_point := func() -> Vector3:
		if _pointer == null or not _pointer.is_inside_tree():
			return Vector3(0, 0.6, -1.2)
		var p := _pointer.global_position + (-_pointer.global_basis.z) * 0.7
		if catalogue != null and catalogue.spawn_in_hand:
			p = _pointer.global_position
		p.y = maxf(p.y, 0.4)
		return p
	catalogue = CatalogueTab.new()
	catalogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	catalogue.setup(spawner, spawn_parent, spawn_point)
	catalogue.spawned.connect(_on_spawned)
	catalogue.spawned.connect(func(_o): refresh_quick_row())
	quick_row = HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 6)
	content.add_child(quick_row)
	content.move_child(quick_row, 0)
	content.add_child(catalogue)
	settings_tab = SettingsTab.new()
	settings_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_tab.setup(world, self)
	settings_tab.visible = false
	content.add_child(settings_tab)
	if session != null:
		online_tab = OnlineTab.new()
		online_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
		online_tab.setup(session)
		online_tab.visible = false
		content.add_child(online_tab)
	worlds_tab = WorldsTab.new()
	worlds_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	worlds_tab.setup(spawn_parent, spawner, saver, session)
	worlds_tab.toast.connect(show_toast)
	worlds_tab.visible = false
	content.add_child(worlds_tab)
	toast_label = Label.new()
	toast_label.add_theme_font_size_override("font_size", 26)
	toast_label.modulate = UITheme.ORANGE
	toast_label.visible = false
	col.add_child(toast_label)
	refresh_quick_row()
	_mark_rail("timber")

	quad = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = SIZE_M
	quad.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = viewport.get_texture()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material_override = mat
	add_child(quad)

	_line = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.002
	cm.bottom_radius = 0.002
	cm.height = 1.0
	_line.mesh = cm
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = UITheme.ORANGE
	_line.material_override = lm
	_line.visible = false
	_line.top_level = true
	add_child(_line)

func is_open() -> bool:
	return _open

func set_open(on: bool) -> void:
	_open = on
	visible = on
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	catalogue.set_preview_active(on and catalogue.visible)
	if not on:
		_line.visible = false
		if _rig != null:
			_rig.input_blocked = false

func show_tab(name: String) -> void:
	catalogue.visible = name == "catalogue"
	settings_tab.visible = name == "settings"
	if online_tab != null:
		online_tab.visible = name == "online"
	if worlds_tab != null:
		worlds_tab.visible = name == "worlds"
		if worlds_tab.visible:
			worlds_tab.refresh()
	catalogue.set_preview_active(_open and catalogue.visible)

## Rail button: a catalogue mode (timber, sheets, tools, favourites, recents, search) or "settings".
func show_mode(m: String) -> void:
	if m == "settings":
		show_tab("settings")
	elif m == "online" and online_tab != null:
		show_tab("online")
	elif m == "worlds" and worlds_tab != null:
		show_tab("worlds")
	else:
		catalogue.set_mode(m)
		show_tab("catalogue")
	_mark_rail(m)

func _mark_rail(m: String) -> void:
	for k in _rail_buttons:
		_rail_buttons[k].modulate = UITheme.ORANGE if k == m else Color.WHITE

## The strip above every page: a "Save now" button and the last few things you spawned, one tap each to spawn again.
func refresh_quick_row() -> void:
	if quick_row == null or _spawner == null:
		return
	for c in quick_row.get_children():
		c.queue_free()
	var save := UITheme.button("Save now")
	save.custom_minimum_size.y = 50
	save.add_theme_font_size_override("font_size", 24)
	save.pressed.connect(func():
		if saver != null:
			show_toast("Saved (autosave 1)" if saver.save_now(true) else "Nothing to save"))
	quick_row.add_child(save)
	var again := Label.new()
	again.text = " Again:"
	again.add_theme_font_size_override("font_size", 22)
	again.modulate = Color(0.8, 0.8, 0.8)
	quick_row.add_child(again)
	var n := 0
	for id in _spawner.recents():
		if n >= 4:
			break
		var e := ItemDB.catalogue_entry(id)
		if e.is_empty():
			continue
		var b := UITheme.button(_short(String(e["name"])))
		b.custom_minimum_size.y = 50
		b.add_theme_font_size_override("font_size", 22)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(spawn_again.bind(id))
		quick_row.add_child(b)
		n += 1

func spawn_again(id: String) -> void:
	catalogue.select_entry(id)
	catalogue.spawn_button.pressed.emit()
	show_toast("Spawned " + String(ItemDB.catalogue_entry(id).get("name", id)))

static func _short(text: String) -> String:
	var t := text.split(" (")[0]
	return t if t.length() <= 16 else t.substr(0, 15) + "."

## A line along the bottom of the tablet that says what just happened, for a few seconds.
func show_toast(text: String) -> void:
	if toast_label == null:
		return
	toast_label.text = text
	toast_label.visible = true
	var mine := text
	get_tree().create_timer(4.0).timeout.connect(func():
		if is_instance_valid(toast_label) and toast_label.text == mine:
			toast_label.visible = false)

func _on_spawned(objects: Array) -> void:
	if catalogue.spawn_in_hand and not objects.is_empty() and _grab_fn.is_valid():
		_grab_fn.call(objects[0])

## Title line: how to hide the tablet, plus the safety kit being worn and any message from the safety system.
func title_text() -> String:
	var t := "BUILT VR   -   X hides this tablet"
	if saver != null and saver.last_unix > 0.0:
		t += "   |   Saved " + WorldStore.ago(saver.last_unix)
	var sf := Safety.instance
	if sf != null:
		t += "   |   Wearing: %s" % sf.worn_text()
		if sf.message != "":
			t += "   |   " + sf.message
	return t

func _physics_process(dt: float) -> void:
	if _title != null:
		var want := title_text()
		if _title.text != want:
			_title.text = want
	if not _open or _pointer == null or not _pointer.get_is_active():
		_line.visible = false
		return
	var origin := _pointer.global_position
	var dir := -_pointer.global_basis.z
	var uv := PanelPointer.hit_uv(origin, dir, quad.global_transform, SIZE_M)
	var trigger := _pointer.get_float("trigger") > 0.7
	var pressed_now := trigger and not _trigger_down
	var released_now := (not trigger) and _trigger_down
	_trigger_down = trigger
	if _rig != null:
		_rig.input_blocked = uv != PanelPointer.MISS
	if uv == PanelPointer.MISS:
		_line.visible = false
		if _last_uv != PanelPointer.MISS:
			_send_motion(Vector2(-10, -10))  # leave the panel: clear hover
		_last_uv = uv
		if pressed_now and catalogue.delete_mode:
			_delete_at(origin, dir)
		return
	var pos := Vector2(uv.x * VP_SIZE.x, uv.y * VP_SIZE.y)
	_send_motion(pos)
	if pressed_now or released_now:
		var ev := InputEventMouseButton.new()
		ev.position = pos
		ev.global_position = pos
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed_now
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed_now else 0
		viewport.push_input(ev, true)
		if pressed_now:
			_pointer.trigger_haptic_pulse("haptic", 0.0, 0.3 * float(Settings.get_value("haptics")), 0.03, 0.0)
	_scroll_cooldown -= dt
	var sy := _pointer.get_vector2("primary").y
	if absf(sy) > 0.5 and _scroll_cooldown <= 0.0:
		_scroll_cooldown = 0.08
		var w := InputEventMouseButton.new()
		w.position = pos
		w.button_index = MOUSE_BUTTON_WHEEL_UP if sy > 0 else MOUSE_BUTTON_WHEEL_DOWN
		w.pressed = true
		viewport.push_input(w, true)
	_last_uv = uv
	var hit_world := quad.global_transform * Vector3((uv.x - 0.5) * SIZE_M.x, (0.5 - uv.y) * SIZE_M.y, 0.0)
	var length := origin.distance_to(hit_world)
	_line.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, PI / 2.0), origin + dir * length * 0.5)
	_line.scale = Vector3(1, length, 1)
	_line.visible = true

func _send_motion(pos: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	m.relative = pos - _last_pos
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if _trigger_down else 0
	_last_pos = pos
	viewport.push_input(m, true)

func _delete_at(origin: Vector3, dir: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 5.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit["collider"] is Grabbable:
		_spawner.delete(hit["collider"])
		_pointer.trigger_haptic_pulse("haptic", 0.0, 0.6 * float(Settings.get_value("haptics")), 0.08, 0.0)
