class_name SavesPanel
extends VBoxContainer
## Save slots: save, load, rename, duplicate and delete, with thumbnails. Loading closes the menu.

signal loaded

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_constant_override("separation", 8)
	refresh()

func _host() -> Control:
	return (Game.hud.get_parent() as Control) if Game.hud else self

func refresh() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var note := UIKit.label("Saves stay on this device. They keep objects, NPCs and their condition, ropes, blood, hotbar, gravity, speed, time of day and your position.", 15, UIKit.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(note)
	for i in range(1, SaveSystem.SLOTS + 1):
		add_child(_slot_row(i))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	add_child(h)
	h.add_child(UIKit.button("Delete all saves", func():
		UIKit.confirm(_host(), "Delete all saves?", "All %d slots will be erased. This cannot be undone." % SaveSystem.SLOTS, "Delete all", func():
			SaveSystem.delete_all()
			refresh()), 180))

func _slot_row(i: int) -> Control:
	var info: Dictionary = SaveSystem.slot_info(i)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UIKit.flat(Color(1, 1, 1, 0.045), UIKit.R, UIKit.LINE, 1, 8))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pc.add_child(h)
	var thumb := TextureRect.new()
	thumb.custom_minimum_size = Vector2(112, 63)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var tex: Texture2D = SaveSystem.thumbnail(i) if not info.is_empty() else null
	if tex:
		thumb.texture = tex
	h.add_child(thumb)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	h.add_child(col)
	if info.is_empty():
		col.add_child(UIKit.label("Slot %d  ·  empty" % i, 18, UIKit.DIM))
	else:
		col.add_child(UIKit.label("%s" % info.get("name", "Slot %d" % i), 18))
		col.add_child(UIKit.label("%s  ·  %d objects  ·  %d NPCs" % [info.get("date", ""), info.get("props", 0), info.get("npcs", 0)], 14, UIKit.DIM))
	var btns := HFlowContainer.new()
	btns.custom_minimum_size = Vector2(260, 0)
	btns.add_theme_constant_override("h_separation", 6)
	btns.add_theme_constant_override("v_separation", 6)
	h.add_child(btns)
	btns.add_child(UIKit.button("Save", func():
		if info.is_empty():
			SaveSystem.save_slot(i)
			refresh()
		else:
			UIKit.confirm(_host(), "Overwrite slot %d?" % i, "The existing save will be replaced.", "Overwrite", func():
				SaveSystem.save_slot(i)
				refresh()), 70))
	if not info.is_empty():
		btns.add_child(UIKit.button("Load", func():
			SaveSystem.load_slot(i)
			loaded.emit(), 70))
		btns.add_child(UIKit.button("Rename", func(): _rename(i, String(info.get("name", ""))), 84))
		btns.add_child(UIKit.button("Copy", func():
			var free := 0
			for k in range(1, SaveSystem.SLOTS + 1):
				if SaveSystem.slot_info(k).is_empty():
					free = k
					break
			if free == 0:
				Game.say("No free slot to copy to")
			else:
				SaveSystem.copy_slot(i, free)
				refresh(), 70))
		btns.add_child(UIKit.button("Delete", func():
			UIKit.confirm(_host(), "Delete slot %d?" % i, "This save will be erased.", "Delete", func():
				SaveSystem.delete_slot(i)
				refresh()), 76))
	return pc

func _rename(i: int, current: String) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.process_mode = Node.PROCESS_MODE_ALWAYS
	_host().add_child(dim)
	var p := UIKit.panel(UIKit.BG_SOLID)
	p.custom_minimum_size = Vector2(420, 0)
	dim.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(UIKit.heading("Rename slot %d" % i))
	var le := LineEdit.new()
	le.text = current
	le.max_length = 28
	le.custom_minimum_size = Vector2(380, 42)
	v.add_child(le)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(h)
	h.add_child(UIKit.button("Cancel", func(): dim.queue_free(), 100))
	h.add_child(UIKit.button("OK", func():
		SaveSystem.rename_slot(i, le.text)
		dim.queue_free()
		refresh(), 100))
	var fit := func(): p.position = (dim.size - p.size) * 0.5
	p.resized.connect(fit)
	dim.resized.connect(fit)
	le.grab_focus()
