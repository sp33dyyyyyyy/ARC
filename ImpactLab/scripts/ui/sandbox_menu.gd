class_name SandboxMenu
extends Control
## Expandable sandbox menu: spawn catalogue (searchable, by category), sandbox
## controls (time, gravity, lighting, cleanup), settings, save slots and help.

signal closed
signal edit_layout

var _tabs: TabContainer
var _search: LineEdit
var _grid: GridContainer
var _category := "all"
var _cat_buttons: Dictionary = {}
var _hotbar_row: HBoxContainer
var _settings_box: VBoxContainer
var _saves_box: VBoxContainer
var _save_name: LineEdit
var _npc_label: Label
var _freeze_btn: Button
var _slow_slider: HSlider
var _grav_slider: HSlider

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 36
	panel.offset_right = -36
	panel.offset_top = 24
	panel.offset_bottom = -24
	add_child(panel)
	var root := VBoxContainer.new()
	panel.add_child(root)
	# Header
	var header := HBoxContainer.new()
	var title := UIKit.label("IMPACT LAB", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_npc_label = UIKit.label("", 16, Color(1, 1, 1, 0.6))
	header.add_child(_npc_label)
	header.add_child(UIKit.button("Close", close, 110))
	root.add_child(header)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_font_size_override("font_size", 18)
	root.add_child(_tabs)
	_build_spawn_tab()
	_build_sandbox_tab()
	_settings_box = _scroll_tab("Settings")
	_build_settings()
	_saves_box = _scroll_tab("Saves")
	_build_saves()
	_build_help_tab()
	Game.npc_count_changed.connect(func(_c): _update_header())
	Game.hotbar_changed.connect(_refresh_hotbar)
	Game.frozen_changed.connect(func(_f): _sync_sandbox())

func open() -> void:
	visible = true
	Game.ui_blocking = true
	if Game.hud:
		Game.hud.release_all()
	if Game.player:
		Game.player.set_move(Vector2.ZERO)
		Game.player.attack_held = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_header()
	_refresh_hotbar()
	_sync_sandbox()
	_build_saves()

func close() -> void:
	visible = false
	Game.ui_blocking = false
	if _search:
		_search.release_focus()
	closed.emit()

func _update_header() -> void:
	_npc_label.text = "NPCs %d / %d    " % [Game.npc_count(), int(Settings.g("max_npcs", 10))]

func _scroll_tab(title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(sc)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	return box

func _section(box: Container, text: String) -> void:
	var l := UIKit.label(text.to_upper(), 15, Color(1, 1, 1, 0.5))
	box.add_child(l)

func _clear(c: Node) -> void:
	for ch in c.get_children():
		ch.queue_free()

# ------------------------------------------------------------------ spawn tab

func _build_spawn_tab() -> void:
	var box := VBoxContainer.new()
	box.name = "Spawn"
	_tabs.add_child(box)
	var top := HBoxContainer.new()
	_search = LineEdit.new()
	_search.placeholder_text = "Search items, NPCs, objects..."
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.custom_minimum_size = Vector2(0, 48)
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t): _refresh_grid())
	top.add_child(_search)
	box.add_child(top)
	var cats := HBoxContainer.new()
	for c in ["all"] + ItemDB.CATEGORIES:
		var nm: String = "All" if c == "all" else str(ItemDB.CATEGORY_NAMES[c])
		var b := UIKit.button(nm, _set_category.bind(c), 100)
		b.toggle_mode = true
		_cat_buttons[c] = b
		cats.add_child(b)
	box.add_child(cats)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_grid)
	var hb := HBoxContainer.new()
	hb.add_child(UIKit.label("Hotbar (tap to remove):", 15, Color(1, 1, 1, 0.6)))
	_hotbar_row = HBoxContainer.new()
	hb.add_child(_hotbar_row)
	box.add_child(hb)
	_refresh_grid()
	resized.connect(func(): _grid.columns = clampi(int(size.x / 260.0), 2, 6))

func _refresh_grid() -> void:
	for c in _cat_buttons:
		(_cat_buttons[c] as Button).set_pressed_no_signal(c == _category)
	_clear(_grid)
	var ids := ItemDB.search(_search.text)
	for id in ids:
		var d := ItemDB.get_def(id)
		if _category != "all" and d["category"] != _category:
			continue
		var b := Button.new()
		b.custom_minimum_size = Vector2(220, 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var tag := "EQUIP" if ItemDB.is_equipment(id) else "SPAWN"
		b.text = "%s\n%s · %s" % [d["name"], tag, str(ItemDB.CATEGORY_NAMES[d["category"]])]
		b.tooltip_text = str(d["desc"])
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var item_id: String = id
		b.pressed.connect(func(): _choose(item_id))
		_grid.add_child(b)
	if _grid.get_child_count() == 0:
		_grid.add_child(UIKit.label("Nothing matches that search.", 17, Color(1, 1, 1, 0.6)))

func _choose(id: String) -> void:
	Sfx.play2d("ui_click", -8.0)
	if ItemDB.is_equipment(id):
		Game.add_to_hotbar(id)
		Game.say("%s added to hotbar" % ItemDB.get_def(id)["name"])
		close()
		return
	if Game.player:
		var n: Node3D = Game.player.spawn_in_front(id)
		if n:
			close()

func _refresh_hotbar() -> void:
	if _hotbar_row == null:
		return
	_clear(_hotbar_row)
	for i in Game.hotbar.size():
		var id: String = Game.hotbar[i]
		var idx := i
		var b := UIKit.button(str(ItemDB.get_def(id).get("name", id)), func(): Game.remove_from_hotbar(idx))
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_size_override("font_size", 14)
		_hotbar_row.add_child(b)

# ------------------------------------------------------------------ sandbox tab

func _build_sandbox_tab() -> void:
	var box := _scroll_tab("Sandbox")
	_section(box, "Objects")
	var g1 := GridContainer.new()
	g1.columns = 3
	box.add_child(g1)
	g1.add_child(UIKit.button("Delete selected", func(): Game.delete_selected(), 220))
	g1.add_child(UIKit.button("Undo last spawn", func(): Game.undo_spawn(), 220))
	g1.add_child(UIKit.button("Remove all NPCs", func(): Game.remove_all_npcs(), 220))
	g1.add_child(UIKit.button("Clear blood", func(): Game.clear_blood(), 220))
	g1.add_child(UIKit.button("Clear debris", func(): Game.clear_debris(), 220))
	g1.add_child(UIKit.button("Reset environment", _reset_env, 220))
	_section(box, "Time and physics")
	var g2 := GridContainer.new()
	g2.columns = 3
	box.add_child(g2)
	_freeze_btn = UIKit.button("Freeze time", func(): Game.set_frozen(not Game.frozen), 220)
	g2.add_child(_freeze_btn)
	g2.add_child(UIKit.button("Normal speed", _normal_speed, 220))
	g2.add_child(UIKit.button("Switch camera", _toggle_cam, 220))
	var slow := UIKit.slider_row("Simulation speed", 0.05, 1.0, 0.05, Game.time_scale, func(v): Game.set_time_scale(v), "%.2fx")
	_slow_slider = slow.get_child(1) as HSlider
	box.add_child(slow)
	var grav := UIKit.slider_row("Gravity", 0.0, 2.5, 0.05, Game.gravity / Game.DEFAULT_GRAVITY, func(v): Game.set_gravity(v * Game.DEFAULT_GRAVITY), "%.2fg")
	_grav_slider = grav.get_child(1) as HSlider
	box.add_child(grav)
	var g3 := HBoxContainer.new()
	box.add_child(g3)
	g3.add_child(UIKit.button("Zero-G", func(): _set_grav(0.0), 140))
	g3.add_child(UIKit.button("Moon", func(): _set_grav(0.165), 140))
	g3.add_child(UIKit.button("Earth", func(): _set_grav(1.0), 140))
	g3.add_child(UIKit.button("Heavy", func(): _set_grav(2.0), 140))
	_section(box, "Lighting")
	box.add_child(UIKit.slider_row("Indoor lights", 0.0, 2.0, 0.05, 1.0, _set_lights, "%.2f"))
	box.add_child(UIKit.slider_row("Daylight", 0.0, 1.5, 0.05, 1.0, _set_sun, "%.2f"))
	_section(box, "Controls")
	box.add_child(UIKit.button("Move on-screen buttons", _start_edit_layout, 0))

func _set_grav(mult: float) -> void:
	Game.set_gravity(mult * Game.DEFAULT_GRAVITY)
	_sync_sandbox()

func _sync_sandbox() -> void:
	if _freeze_btn:
		_freeze_btn.text = "Unfreeze time" if Game.frozen else "Freeze time"
	if _slow_slider:
		_slow_slider.set_value_no_signal(Game.time_scale)
		(_slow_slider.get_parent().get_child(2) as Label).text = "%.2fx" % Game.time_scale
	if _grav_slider:
		_grav_slider.set_value_no_signal(Game.gravity / Game.DEFAULT_GRAVITY)
		(_grav_slider.get_parent().get_child(2) as Label).text = "%.2fg" % (Game.gravity / Game.DEFAULT_GRAVITY)

# ------------------------------------------------------------------ settings tab

func _build_settings() -> void:
	_clear(_settings_box)
	var box := _settings_box
	var S = Settings
	_section(box, "Graphics")
	var presets := ["low", "medium", "high", "custom"]
	var cur := presets.find(str(S.g("preset", "medium")))
	box.add_child(UIKit.option_row("Quality preset", ["Low", "Medium", "High", "Custom"], maxi(cur, 0), _on_preset))
	box.add_child(UIKit.button("Auto-detect for this device", _auto_detect))
	box.add_child(UIKit.slider_row("Render scale", 0.4, 1.0, 0.05, float(S.g("render_scale")), func(v): S.set_value("render_scale", v, true), "%.2f"))
	box.add_child(UIKit.check_row("Dynamic resolution", bool(S.g("dynamic_resolution")), func(v): S.set_value("dynamic_resolution", v)))
	box.add_child(UIKit.option_row("Frame rate target", ["30 FPS", "60 FPS"], 0 if int(S.g("target_fps")) <= 30 else 1, func(i): S.set_value("target_fps", 30 if i == 0 else 60, true)))
	box.add_child(UIKit.option_row("Shadows", ["Off", "Low", "High"], int(S.g("shadows")), _on_shadows))
	box.add_child(UIKit.check_row("Anti-aliasing (MSAA)", int(S.g("msaa")) > 0, func(v): S.set_value("msaa", 1 if v else 0, true)))
	box.add_child(UIKit.slider_row("Detail distance (LOD)", 0.5, 2.0, 0.1, float(S.g("lod_bias")), func(v): S.set_value("lod_bias", v, true), "%.1f"))
	_section(box, "Performance limits")
	box.add_child(UIKit.slider_row("Max NPCs", 2, 24, 1, float(S.g("max_npcs")), func(v): S.set_value("max_npcs", int(v), true), "%d"))
	box.add_child(UIKit.slider_row("Max blood decals", 50, 800, 25, float(S.g("max_decals")), func(v): S.set_value("max_decals", int(v), true), "%d"))
	box.add_child(UIKit.option_row("Physics quality", ["Low (30 Hz)", "Medium", "High"], int(S.g("physics_quality")), func(i): S.set_value("physics_quality", i, true)))
	box.add_child(UIKit.check_row("Battery saver (30 FPS, lower resolution)", bool(S.g("battery_saver")), func(v): S.set_value("battery_saver", v)))
	box.add_child(UIKit.check_row("Show FPS counter", bool(S.g("show_fps")), func(v): S.set_value("show_fps", v)))
	_section(box, "Content and visual effects")
	box.add_child(UIKit.slider_row("Blood amount (0 = off)", 0.0, 2.0, 0.1, float(S.g("blood_amount")), func(v): S.set_value("blood_amount", v), "%.1f"))
	box.add_child(UIKit.check_row("Reduce flashes (muzzle flash, hurt flash)", bool(S.g("reduce_flashes")), func(v): S.set_value("reduce_flashes", v)))
	box.add_child(UIKit.check_row("Screen shake", bool(S.g("screen_shake")), func(v): S.set_value("screen_shake", v)))
	box.add_child(UIKit.check_row("NPC speech subtitles", bool(S.g("subtitles")), func(v): S.set_value("subtitles", v)))
	box.add_child(UIKit.button("Show content warning again", _show_warning))
	_section(box, "Controls")
	box.add_child(UIKit.slider_row("Look sensitivity", 0.2, 3.0, 0.05, float(S.g("look_sensitivity")), func(v): S.set_value("look_sensitivity", v), "%.2f"))
	box.add_child(UIKit.check_row("Invert vertical look", bool(S.g("invert_y")), func(v): S.set_value("invert_y", v)))
	box.add_child(UIKit.slider_row("Field of view", 60, 100, 1, float(S.g("fov")), func(v): S.set_value("fov", v), "%d°"))
	box.add_child(UIKit.slider_row("Button size", 0.6, 1.6, 0.05, float(S.g("button_scale")), func(v): S.set_value("button_scale", v), "%.2f"))
	box.add_child(UIKit.slider_row("Button opacity", 0.15, 1.0, 0.05, float(S.g("button_opacity")), func(v): S.set_value("button_opacity", v), "%.2f"))
	var row := HBoxContainer.new()
	row.add_child(UIKit.button("Move buttons", _start_edit_layout, 200))
	row.add_child(UIKit.button("Reset button layout", _reset_layout, 220))
	row.add_child(UIKit.button("Reset all controls", _reset_controls, 200))
	box.add_child(row)
	box.add_child(UIKit.label("Bluetooth controller: left stick move, right stick look, RT attack, A jump, B crouch, X reload, Y interact, LB/RB switch item, Start menu.", 15, Color(1, 1, 1, 0.55)))
	_section(box, "Audio")
	for pair in [["Master", "vol_master"], ["Effects", "vol_sfx"], ["Weapons", "vol_weapons"], ["Voices", "vol_voices"], ["Ambience", "vol_ambient"], ["Interface", "vol_ui"]]:
		var key: String = pair[1]
		box.add_child(UIKit.slider_row(pair[0], 0.0, 1.0, 0.05, float(S.g(key)), func(v): S.set_value(key, v), "%.2f"))
	var last := label_spacer()
	box.add_child(last)

func label_spacer() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 30)
	return c

func _rebuild_settings_later() -> void:
	_build_settings.call_deferred()

# ------------------------------------------------------------------ saves tab

func _build_saves() -> void:
	if _saves_box == null:
		return
	_clear(_saves_box)
	var top := HBoxContainer.new()
	top.add_child(UIKit.label("Save name", 17))
	_save_name = LineEdit.new()
	_save_name.placeholder_text = "Optional name for the next save"
	_save_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_name.custom_minimum_size = Vector2(0, 46)
	top.add_child(_save_name)
	_saves_box.add_child(top)
	_saves_box.add_child(UIKit.label("Saves are stored only on this device. They keep objects, NPCs and their condition, ropes, blood, hotbar, gravity and speed.", 15, Color(1, 1, 1, 0.55)))
	for i in SaveSystem.SLOTS:
		var info := SaveSystem.slot_info(i)
		var row := HBoxContainer.new()
		var txt := "Slot %d  —  empty" % (i + 1)
		if not info.is_empty():
			txt = "Slot %d  —  %s\n%s · %d objects · %d NPCs" % [i + 1, info["name"], info["date"], info["props"], info["npcs"]]
		var l := UIKit.label(txt, 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var slot := i
		row.add_child(UIKit.button("Save", _save_to.bind(slot), 100))
		var lb := UIKit.button("Load", _load_from.bind(slot), 100)
		lb.disabled = info.is_empty() or info.get("broken", false)
		row.add_child(lb)
		var db := UIKit.button("Delete", _delete_slot.bind(slot), 100)
		db.disabled = info.is_empty()
		row.add_child(db)
		_saves_box.add_child(row)
	_saves_box.add_child(UIKit.button("Reset sandbox to default (does not delete saves)", _reset_env))

# ------------------------------------------------------------------ help tab

func _build_help_tab() -> void:
	var box := _scroll_tab("Help")
	var lines := [
		["Touch controls", "Left side: drag to walk (floating joystick). Right side: swipe to look. Big button: attack / use item. Tap hotbar slots to switch items. Drag off the attack button to aim while firing."],
		["Physics tool", "Hold attack on an object, NPC or limb to grab it. Use + and - to push/pull, the rotate button then swipe to rotate, the snowflake to freeze it in place, and reload (arrow) to throw it."],
		["Medical items", "Aim at an NPC and press attack, or use the context button. Aim at nothing to treat yourself. Bandages stop bleeding, the medkit treats everything, the recovery injection wakes or revives, the stabilisation injection stops blood loss."],
		["NPCs", "Passive NPCs flee, neutral NPCs defend themselves, hostile ones attack you. NPCs help each other when it is safe. Aim at an NPC to see its condition. Use the context button to reassure, help up or carry them."],
		["Sandbox", "Menu > Sandbox: freeze time, slow motion, gravity, lighting, clean up blood and debris, undo spawns and reset the facility."],
		["Desktop / controller", "Click the game to capture the mouse. WASD move, mouse look, left click attack, right click interact, R reload, Space jump, C crouch, Shift sprint, V camera, Tab menu, P freeze, 1-9 hotbar, Esc release mouse."],
		["Adding your own models", "Put .glb models into assets/models (pistol.glb, knife.glb, bat.glb ...) and .ogg sounds into assets/audio. They replace the built-in versions automatically. See ASSET_LICENCES.md."],
	]
	for l in lines:
		_section(box, l[0])
		var t := UIKit.label(l[1], 17, Color(1, 1, 1, 0.85))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size = Vector2(400, 0)
		box.add_child(t)

# ------------------------------------------------------------------ callbacks

func _set_category(c: String) -> void:
	_category = c
	_refresh_grid()

func _reset_env() -> void:
	Game.reset_environment()
	_sync_sandbox()
	close()

func _normal_speed() -> void:
	Game.set_time_scale(1.0)
	_sync_sandbox()

func _toggle_cam() -> void:
	if Game.player:
		Game.player.toggle_camera()

func _set_lights(v: float) -> void:
	if Game.facility:
		Game.facility.set_light_level(v)

func _set_sun(v: float) -> void:
	if Game.facility:
		Game.facility.set_sun_level(v)

func _start_edit_layout() -> void:
	close()
	edit_layout.emit()

func _on_preset(i: int) -> void:
	var presets := ["low", "medium", "high"]
	if i < 3:
		Settings.apply_preset(presets[i])
		Settings.apply()
		Settings.save_settings()
	_rebuild_settings_later()

func _auto_detect() -> void:
	Settings.apply_preset(Settings.detect_preset())
	Settings.apply()
	Settings.save_settings()
	Game.say("Preset: " + str(Settings.g("preset")))
	_rebuild_settings_later()

func _on_shadows(i: int) -> void:
	Settings.set_value("shadows", i, true)

func _show_warning() -> void:
	Settings.set_value("first_run", true)
	close()
	if Game.main and Game.main.has_method("show_content_warning"):
		Game.main.call("show_content_warning")

func _reset_layout() -> void:
	Settings.data["hud_layout"] = {}
	Settings.save_settings()
	Game.say("Button layout reset")

func _reset_controls() -> void:
	Settings.reset_controls()
	_rebuild_settings_later()

func _save_to(slot: int) -> void:
	if SaveSystem.save_slot(slot, _save_name.text.strip_edges()):
		Game.say("Saved to slot %d" % (slot + 1))
	else:
		Game.say("Could not save")
	_build_saves.call_deferred()

func _load_from(slot: int) -> void:
	close()
	SaveSystem.load_slot(slot)

func _delete_slot(slot: int) -> void:
	SaveSystem.delete_slot(slot)
	Game.say("Slot %d deleted" % (slot + 1))
	_build_saves.call_deferred()
