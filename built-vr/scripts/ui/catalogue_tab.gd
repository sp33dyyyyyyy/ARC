class_name CatalogueTab
extends VBoxContainer
## Spawner catalogue: category filter, search, scrolling list, item info, length, quantity, spawn,
## favourite, undo/redo, delete mode, and clear-world with confirmation.

const MAX_QUANTITY := 50
const LENGTH_PRESETS := [600.0, 1200.0, 2400.0, 3600.0, 6000.0]
const CATEGORIES := ["All", "Timber", "Sheet materials"]

signal delete_mode_changed(on: bool)
signal spawned(objects: Array)

var spawn_button: Button
var favourite_button: Button
var undo_button: Button
var redo_button: Button
var clear_button: Button
var confirm_button: Button
var cancel_button: Button
var delete_button: Button
var hand_button: Button
var spawn_in_hand := false
var delete_mode := false

var _spawner: Spawner
var _parent: Node3D
var _spawn_point: Callable
var _category := "All"
var _query := ""
var _selected := ""
var _length_mm := 2400.0
var _quantity := 1
var _list: VBoxContainer
var _info: Label
var _length_label: Label
var _qty_label: Label
var _status: Label
var _confirm_row: HBoxContainer
var _keyboard: GridContainer
var _search_label: Label
var _fav_only := false
var _recent_only := false

func setup(spawner: Spawner, parent: Node3D, spawn_point: Callable) -> void:
	_spawner = spawner
	_parent = parent
	_spawn_point = spawn_point
	_build()
	_refresh_list()
	var all := ItemDB.catalogue()
	if not all.is_empty():
		select_entry(all[0]["id"])

# --- public API (also used by tests) ---
func select_entry(id: String) -> void:
	if ItemDB.catalogue_entry(id).is_empty():
		return
	_selected = id
	var e := ItemDB.catalogue_entry(id)
	_length_mm = clampf(float(e["default_length_mm"]), TimberFactory.MIN_LENGTH_MM, TimberFactory.MAX_LENGTH_MM) if e["kind"] == "timber" else float(e["default_length_mm"])
	_update_info()

func selected_id() -> String: return _selected
func length_mm() -> float: return _length_mm
func quantity() -> int: return _quantity
func confirm_visible() -> bool: return _confirm_row.visible
func info_text() -> String: return _info.text

func set_length(mm: float) -> void:
	_length_mm = clampf(mm, TimberFactory.MIN_LENGTH_MM, TimberFactory.MAX_LENGTH_MM)
	_update_info()

func set_quantity(n: int) -> void:
	_quantity = clampi(n, 1, MAX_QUANTITY)
	_update_info()

func set_search(text: String) -> void:
	_query = text
	_search_label.text = "Search: " + (text if not text.is_empty() else "(none)")
	_refresh_list()

func set_category(cat: String) -> void:
	_category = cat
	_fav_only = false
	_recent_only = false
	_refresh_list()

func show_favourites() -> void:
	_fav_only = true
	_recent_only = false
	_refresh_list()

func show_recents() -> void:
	_recent_only = true
	_fav_only = false
	_refresh_list()

func visible_entries() -> Array:
	var out: Array = []
	var source: Array = _spawner.search(_query)
	if _fav_only:
		source = source.filter(func(e): return e["id"] in _spawner.favourites())
	elif _recent_only:
		var by_id := {}
		for e in source:
			by_id[e["id"]] = e
		source = []
		for id in _spawner.recents():
			if by_id.has(id):
				source.append(by_id[id])
	for e in source:
		if _category == "All" or e["category"] == _category:
			out.append(e)
	return out

# --- building the UI ---
func _build() -> void:
	add_theme_constant_override("separation", 10)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	add_child(body)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(470, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var cats := HBoxContainer.new()
	for c in CATEGORIES:
		var b := UITheme.button(c if c != "Sheet materials" else "Sheets")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(set_category.bind(c))
		cats.add_child(b)
	var fav := UITheme.button("Fav")
	fav.pressed.connect(show_favourites)
	cats.add_child(fav)
	var rec := UITheme.button("Recent")
	rec.pressed.connect(show_recents)
	cats.add_child(rec)
	left.add_child(cats)
	var search_row := HBoxContainer.new()
	_search_label = Label.new()
	_search_label.text = "Search: (none)"
	_search_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_row.add_child(_search_label)
	var kb_btn := UITheme.button("Keys")
	kb_btn.pressed.connect(func(): _keyboard.visible = not _keyboard.visible)
	search_row.add_child(kb_btn)
	left.add_child(search_row)
	_keyboard = _make_keyboard()
	_keyboard.visible = false
	left.add_child(_keyboard)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	left.add_child(scroll)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_info)
	var len_row := HBoxContainer.new()
	var len_minus := UITheme.button("-100", 90)
	len_minus.pressed.connect(func(): set_length(_length_mm - 100.0))
	var len_plus := UITheme.button("+100", 90)
	len_plus.pressed.connect(func(): set_length(_length_mm + 100.0))
	_length_label = Label.new()
	_length_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_length_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	len_row.add_child(len_minus)
	len_row.add_child(_length_label)
	len_row.add_child(len_plus)
	right.add_child(len_row)
	var presets := HBoxContainer.new()
	for p in LENGTH_PRESETS:
		var pb := UITheme.button("%.1f" % (p / 1000.0))
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.pressed.connect(set_length.bind(p))
		presets.add_child(pb)
	right.add_child(presets)
	var qty_row := HBoxContainer.new()
	var q_minus := UITheme.button("-", 90)
	q_minus.pressed.connect(func(): set_quantity(_quantity - 1))
	var q_plus := UITheme.button("+", 90)
	q_plus.pressed.connect(func(): set_quantity(_quantity + 1))
	_qty_label = Label.new()
	_qty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qty_row.add_child(q_minus)
	qty_row.add_child(_qty_label)
	qty_row.add_child(q_plus)
	right.add_child(qty_row)
	var act := HBoxContainer.new()
	spawn_button = UITheme.button("Spawn")
	spawn_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spawn_button.pressed.connect(_on_spawn)
	favourite_button = UITheme.button("Star")
	favourite_button.pressed.connect(func(): _spawner.toggle_favourite(_selected))
	hand_button = UITheme.button("In hand: off")
	hand_button.pressed.connect(func():
		spawn_in_hand = not spawn_in_hand
		hand_button.text = "In hand: " + ("on" if spawn_in_hand else "off"))
	act.add_child(spawn_button)
	act.add_child(favourite_button)
	act.add_child(hand_button)
	right.add_child(act)

	var bottom := HBoxContainer.new()
	undo_button = UITheme.button("Undo")
	undo_button.pressed.connect(func(): _spawner.undo(); _update_status())
	redo_button = UITheme.button("Redo")
	redo_button.pressed.connect(func(): _spawner.redo(); _update_status())
	delete_button = UITheme.button("Delete: off")
	delete_button.pressed.connect(func():
		delete_mode = not delete_mode
		delete_button.text = "Delete: " + ("ON" if delete_mode else "off")
		delete_mode_changed.emit(delete_mode))
	clear_button = UITheme.button("Clear all")
	clear_button.pressed.connect(func(): _confirm_row.visible = true)
	for b in [undo_button, redo_button, delete_button, clear_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(b)
	add_child(bottom)
	_confirm_row = HBoxContainer.new()
	_confirm_row.visible = false
	var warn := Label.new()
	warn.text = "Delete EVERYTHING?"
	warn.modulate = UITheme.ORANGE
	warn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_button = UITheme.button("Yes, clear")
	confirm_button.pressed.connect(func():
		_spawner.clear_all()
		_confirm_row.visible = false
		_update_status())
	cancel_button = UITheme.button("Cancel")
	cancel_button.pressed.connect(func(): _confirm_row.visible = false)
	_confirm_row.add_child(warn)
	_confirm_row.add_child(confirm_button)
	_confirm_row.add_child(cancel_button)
	add_child(_confirm_row)
	_status = Label.new()
	add_child(_status)
	_update_status()

func _make_keyboard() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 10
	for ch in "1234567890qwertyuiopasdfghjklzxcvbnm":
		var b := UITheme.button(ch, 44)
		b.custom_minimum_size.y = 52
		b.pressed.connect(func(): set_search(_query + ch))
		g.add_child(b)
	var x := UITheme.button("space", 44)
	x.pressed.connect(func(): set_search(_query + " "))
	g.add_child(x)
	var back := UITheme.button("del", 44)
	back.pressed.connect(func(): set_search(_query.substr(0, _query.length() - 1)))
	g.add_child(back)
	var clr := UITheme.button("clr", 44)
	clr.pressed.connect(func(): set_search(""))
	g.add_child(clr)
	return g

func _refresh_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	var shown := visible_entries()
	for e in shown.slice(0, 60):
		var b := UITheme.button(e["name"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.pressed.connect(select_entry.bind(e["id"]))
		_list.add_child(b)

func _update_info() -> void:
	if _info == null:
		return
	var e := ItemDB.catalogue_entry(_selected)
	if e.is_empty():
		_info.text = "Select an item"
		return
	var m := MaterialDB.get_material(e["material"])
	var size_mm := _piece_size_mm(e)
	var mass := ItemDB.piece_mass_kg(e["material"], size_mm)
	_info.text = "%s\n%s\nMaterial: %s  %d kg/m3\nPiece: %d x %d x %d mm\nMass: %.1f kg%s" % [
		e["name"], e["size_text"], m.get("name", e["material"]), int(m.get("density_kg_m3", 0)),
		int(size_mm.x), int(size_mm.y), int(size_mm.z), mass,
		"\nGrain runs along the length" if m.get("grain_axis", "") == "length" else ""]
	_length_label.text = "Length %d mm" % int(_length_mm)
	_qty_label.text = "Quantity %d" % _quantity

func _piece_size_mm(e: Dictionary) -> Vector3:
	if e["kind"] == "timber":
		var tw := ItemDB.timber_actual_mm(e["grade"], e["nominal"])
		return Vector3(tw.x, tw.y, _length_mm)
	var full := ItemDB.sheet_size_mm(e["sheet_id"])
	return Vector3(clampf(_length_mm, 100.0, full.x), e["thickness_mm"], full.y)

func _on_spawn() -> void:
	var e := ItemDB.catalogue_entry(_selected)
	if e.is_empty():
		return
	var made := _spawner.spawn(e, _length_mm, _quantity, _parent, _spawn_point.call())
	_update_status(made.size())
	spawned.emit(made)

func _update_status(just_made := -1) -> void:
	if _status == null:
		return
	var s := "Objects: %d / %d" % [ObjectBudget.active(), ObjectBudget.limit]
	if just_made >= 0 and just_made < _quantity:
		s += "   (limit reached: spawned %d)" % just_made
	_status.text = s
