class_name PauseMenu
extends Control
## Pause overlay. Freezes the whole tree (the UI keeps running), offers resume,
## sandbox menu, settings, button layout, quick save/load and quit.

signal resumed
signal menu_requested
signal settings_requested
signal layout_requested

var _open := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var p := UIKit.panel(Color(0.045, 0.05, 0.055, 0.96))
	p.custom_minimum_size = Vector2(360, 0)
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UIKit.heading("Paused", 30))
	v.add_child(UIKit.button("Resume", close))
	v.add_child(UIKit.button("Sandbox menu", func():
		close()
		menu_requested.emit()))
	v.add_child(UIKit.button("Settings", func():
		close()
		settings_requested.emit()))
	v.add_child(UIKit.button("Edit button layout", func():
		close()
		layout_requested.emit()))
	var qs := HBoxContainer.new()
	v.add_child(qs)
	var b1 := UIKit.button("Quick save", func():
		Game.snap_world()
		SaveSystem.save_slot(1))
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qs.add_child(b1)
	var b2 := UIKit.button("Quick load", func():
		close()
		SaveSystem.load_slot(1))
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qs.add_child(b2)
	v.add_child(UIKit.button("Quit game", func(): UIKit.confirm(self, "Quit?", "Unsaved changes will be lost.", "Quit", func(): get_tree().quit())))

func is_open() -> bool:
	return _open

func open() -> void:
	if _open:
		return
	Game.snap_world()
	_open = true
	visible = true
	Game.push_ui(self)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	get_tree().paused = false
	Game.pop_ui(self)
	resumed.emit()
