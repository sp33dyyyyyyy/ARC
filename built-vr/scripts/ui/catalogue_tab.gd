class_name CatalogueTab
extends VBoxContainer
## Spawner catalogue. Timber and sheets are picked with material and size buttons; tools, favourites,
## recents and search results are shown as two-line cards. Detail pane has a spinning 3D preview,
## length and quantity, and a big Spawn button. Bottom bar: undo, redo, delete mode, clear, in-hand.

const MAX_QUANTITY := 50
const LENGTH_PRESETS := [600.0, 1200.0, 2400.0, 3600.0, 6000.0]
const MODE_CATEGORY := {"timber": "Timber", "sheets": "Sheet materials", "tools": "Tools", "fasteners": "Fasteners", "power": "Power tools", "equipment": "Equipment", "access": "Access", "concrete": "Concrete", "safety": "Safety"}
const TIMBER_GRADES := ["cls", "c16", "c24"]
const SHEET_GRADES := ["plywood", "osb", "mdf", "plasterboard", "pir", "wool", "tile", "felt"]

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
var _mode := "timber"
var _category := "Timber"
var _grade := "c16"
var _query := ""
var _selected := ""
var _length_mm := 2400.0
var _quantity := 1
var _fav_only := false
var _recent_only := false

var _grade_row: HFlowContainer
var _chip_grid: GridContainer
var _search_box: VBoxContainer
var _search_label: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _preview: ItemPreview
var _name_label: Label
var _info: Label
var _length_box: VBoxContainer
var _length_label: Label
var _qty_label: Label
var _status: Label
var _confirm_row: HBoxContainer
var _chip_ids: Array[String] = []

func setup(spawner: Spawner, parent: Node3D, spawn_point: Callable) -> void:
	_spawner = spawner
	_parent = parent
	_spawn_point = spawn_point
	_build()
	set_mode("timber")
	select_entry("timber:c16:4x2")

# ------------------------------------------------------------------ public API
func select_entry(id: String) -> void:
	var e := ItemDB.catalogue_entry(id)
	if e.is_empty():
		return
	_selected = id
	if e["kind"] == "tool" or e["kind"] == "fastener":
		_length_mm = 0.0
	elif e["kind"] == "timber":
		_length_mm = clampf(float(e["default_length_mm"]), TimberFactory.MIN_LENGTH_MM, TimberFactory.MAX_LENGTH_MM)
	else:
		_length_mm = float(e["default_length_mm"])
	if e["kind"] == "timber":
		_grade = e["grade"]
	elif e["kind"] == "sheet":
		_grade = e["sheet_id"]
	_update_info()
	_highlight()
	_preview.show_entry(e, _length_mm)

func selected_id() -> String: return _selected
func length_mm() -> float: return _length_mm
func quantity() -> int: return _quantity
func mode() -> String: return _mode
func confirm_visible() -> bool: return _confirm_row.visible
func info_text() -> String: return _info.text
func length_row_visible() -> bool: return _length_box.visible
func size_chip_ids() -> Array[String]: return _chip_ids
func set_preview_active(on: bool) -> void: _preview.set_active(on)

func set_length(mm: float) -> void:
	_length_mm = clampf(mm, TimberFactory.MIN_LENGTH_MM, TimberFactory.MAX_LENGTH_MM)
	_update_info()
	var e := ItemDB.catalogue_entry(_selected)
	if not e.is_empty():
		_preview.show_entry(e, _length_mm)

func set_quantity(n: int) -> void:
	_quantity = clampi(n, 1, MAX_QUANTITY)
	_update_info()

func set_mode(m: String) -> void:
	_mode = m
	_fav_only = m == "favourites"
	_recent_only = m == "recents"
	_category = MODE_CATEGORY.get(m, "All")
	if m != "search":
		_query = ""
	if m == "timber" and not (_grade in TIMBER_GRADES):
		_grade = "c16"
	if m == "sheets" and not (_grade in SHEET_GRADES):
		_grade = "plywood"
	_refresh()

func set_search(text: String) -> void:
	_query = text
	_mode = "search"
	_category = "All"
	_fav_only = false
	_recent_only = false
	_refresh()

func set_category(cat: String) -> void:
	for m in MODE_CATEGORY:
		if MODE_CATEGORY[m] == cat:
			set_mode(m)
			return
	set_mode("search")

func show_favourites() -> void: set_mode("favourites")
func show_recents() -> void: set_mode("recents")

func select_grade(grade: String) -> void:
	var e := ItemDB.catalogue_entry(_selected)
	var keep := ""
	if not e.is_empty():
		keep = e.get("nominal", str(int(e.get("thickness_mm", 0))))
	_grade = grade
	_refresh()
	for id in _chip_ids:
		var c := ItemDB.catalogue_entry(id)
		if c.get("nominal", str(int(c.get("thickness_mm", 0)))) == keep:
			select_entry(id)
			return
	if not _chip_ids.is_empty():
		select_entry(_chip_ids[0])

func visible_entries() -> Array:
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
	var out: Array = []
	for e in source:
		if _category == "All" or e["category"] == _category:
			out.append(e)
	return out

# ------------------------------------------------------------------ building
func _build() -> void:
	add_theme_constant_override("separation", 10)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)

	var browse := VBoxContainer.new()
	browse.custom_minimum_size = Vector2(450, 0)
	browse.size_flags_vertical = Control.SIZE_EXPAND_FILL
	browse.add_theme_constant_override("separation", 8)
	body.add_child(browse)
	_grade_row = HFlowContainer.new()
	_grade_row.add_theme_constant_override("separation", 6)
	browse.add_child(_grade_row)
	_chip_grid = GridContainer.new()
	_chip_grid.columns = 4
	_chip_grid.add_theme_constant_override("h_separation", 6)
	_chip_grid.add_theme_constant_override("v_separation", 6)
	browse.add_child(_chip_grid)
	_search_box = VBoxContainer.new()
	_search_label = Label.new()
	_search_box.add_child(_search_label)
	_search_box.add_child(_make_keyboard())
	browse.add_child(_search_box)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	browse.add_child(_scroll)

	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 8)
	body.add_child(detail)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	_preview = ItemPreview.new()
	top.add_child(_preview)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label = Label.new()
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.add_theme_font_size_override("font_size", 34)
	_name_label.add_theme_color_override("font_color", UITheme.ORANGE)
	names.add_child(_name_label)
	favourite_button = UITheme.button("Add to favourites")
	favourite_button.pressed.connect(func():
		_spawner.toggle_favourite(_selected)
		_update_info())
	names.add_child(favourite_button)
	top.add_child(names)
	detail.add_child(top)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_font_size_override("font_size", 26)
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(_info)

	_length_box = VBoxContainer.new()
	var len_row := HBoxContainer.new()
	var len_minus := UITheme.button("-100", 110)
	len_minus.pressed.connect(func(): set_length(_length_mm - 100.0))
	var len_plus := UITheme.button("+100", 110)
	len_plus.pressed.connect(func(): set_length(_length_mm + 100.0))
	_length_label = Label.new()
	_length_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_length_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	len_row.add_child(len_minus)
	len_row.add_child(_length_label)
	len_row.add_child(len_plus)
	_length_box.add_child(len_row)
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 6)
	for p in LENGTH_PRESETS:
		var pb := UITheme.button("%.1f m" % (p / 1000.0))
		pb.custom_minimum_size.y = 52
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.pressed.connect(set_length.bind(p))
		presets.add_child(pb)
	_length_box.add_child(presets)
	detail.add_child(_length_box)

	var qty_row := HBoxContainer.new()
	var q_minus := UITheme.button("-", 110)
	q_minus.pressed.connect(func(): set_quantity(_quantity - 1))
	var q_plus := UITheme.button("+", 110)
	q_plus.pressed.connect(func(): set_quantity(_quantity + 1))
	_qty_label = Label.new()
	_qty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qty_row.add_child(q_minus)
	qty_row.add_child(_qty_label)
	qty_row.add_child(q_plus)
	detail.add_child(qty_row)
	spawn_button = UITheme.button("Spawn")
	spawn_button.custom_minimum_size.y = 84
	spawn_button.add_theme_font_size_override("font_size", 38)
	spawn_button.pressed.connect(_on_spawn)
	detail.add_child(spawn_button)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	undo_button = UITheme.button("Undo")
	undo_button.pressed.connect(func(): _spawner.undo(); _update_status())
	redo_button = UITheme.button("Redo")
	redo_button.pressed.connect(func(): _spawner.redo(); _update_status())
	delete_button = UITheme.button("Delete: off")
	delete_button.pressed.connect(func():
		delete_mode = not delete_mode
		delete_button.text = "Delete: " + ("ON" if delete_mode else "off")
		delete_mode_changed.emit(delete_mode))
	hand_button = UITheme.button("In hand: off")
	hand_button.pressed.connect(func():
		spawn_in_hand = not spawn_in_hand
		hand_button.text = "In hand: " + ("on" if spawn_in_hand else "off"))
	clear_button = UITheme.button("Clear all")
	clear_button.pressed.connect(func(): _confirm_row.visible = true)
	for b in [undo_button, redo_button, delete_button, hand_button, clear_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(b)
	add_child(bottom)
	_confirm_row = HBoxContainer.new()
	_confirm_row.visible = false
	var warn := Label.new()
	warn.text = "Delete EVERYTHING you have spawned?"
	warn.modulate = UITheme.ORANGE
	warn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_button = UITheme.button("Yes, clear", 220)
	confirm_button.pressed.connect(func():
		_spawner.clear_all()
		_confirm_row.visible = false
		_update_status())
	cancel_button = UITheme.button("Cancel", 180)
	cancel_button.pressed.connect(func(): _confirm_row.visible = false)
	_confirm_row.add_child(warn)
	_confirm_row.add_child(confirm_button)
	_confirm_row.add_child(cancel_button)
	add_child(_confirm_row)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 24)
	_status.modulate = Color(0.8, 0.8, 0.8)
	add_child(_status)
	_update_status()

func _make_keyboard() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 10
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	for ch in "1234567890qwertyuiopasdfghjklzxcvbnm":
		var b := UITheme.button(ch, 40)
		b.custom_minimum_size.y = 56
		b.pressed.connect(func(): set_search(_query + ch))
		g.add_child(b)
	var x := UITheme.button("space", 40)
	x.custom_minimum_size.y = 56
	x.pressed.connect(func(): set_search(_query + " "))
	g.add_child(x)
	var back := UITheme.button("del", 40)
	back.custom_minimum_size.y = 56
	back.pressed.connect(func(): set_search(_query.substr(0, _query.length() - 1)))
	g.add_child(back)
	var clr := UITheme.button("clr", 40)
	clr.custom_minimum_size.y = 56
	clr.pressed.connect(func(): set_search(""))
	g.add_child(clr)
	return g

# ------------------------------------------------------------------ refreshing
func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func _refresh() -> void:
	var chips := _mode == "timber" or _mode == "sheets"
	_grade_row.visible = chips
	_chip_grid.visible = chips
	_scroll.visible = not chips
	_search_box.visible = _mode == "search"
	_search_label.text = "Search: " + (_query if _query != "" else "(type below)")
	_clear(_grade_row)
	_clear(_chip_grid)
	_clear(_list)
	_chip_ids.clear()
	if chips:
		_build_chips()
	else:
		var shown := visible_entries()
		for e in shown.slice(0, 80):
			_list.add_child(_make_card(e))
		if shown.is_empty():
			var l := Label.new()
			l.text = "Nothing here yet." if _mode != "search" else "No matches."
			_list.add_child(l)
	_highlight()

func _build_chips() -> void:
	var grades: Array = TIMBER_GRADES if _mode == "timber" else SHEET_GRADES
	for g in grades:
		var b := UITheme.button(g.to_upper() if _mode == "timber" else g.capitalize())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("grade", g)
		b.pressed.connect(select_grade.bind(g))
		_grade_row.add_child(b)
	for e in ItemDB.catalogue():
		var match_grade: bool = (e["kind"] == "timber" and e["grade"] == _grade) or (e["kind"] == "sheet" and e["sheet_id"] == _grade)
		if not match_grade or e["category"] != _category:
			continue
		var text: String = e["nominal"] if e["kind"] == "timber" else "%d mm" % int(e["thickness_mm"])
		var b := UITheme.button(text, 100)
		b.set_meta("id", e["id"])
		b.pressed.connect(select_entry.bind(e["id"]))
		_chip_grid.add_child(b)
		_chip_ids.append(e["id"])

func _make_card(e: Dictionary) -> Button:
	var b := UITheme.button("")
	b.custom_minimum_size.y = 92
	b.set_meta("id", e["id"])
	b.pressed.connect(select_entry.bind(e["id"]))
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 14
	box.offset_right = -14
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var n := Label.new()
	n.text = e["name"]
	n.add_theme_font_size_override("font_size", _fit_size(n.text.length(), 34, [[24, 30], [28, 26], [32, 23]]))
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # never a hard cut-off: "..." shows it continues
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := Label.new()
	s.text = _subtitle(e)
	s.add_theme_font_size_override("font_size", _fit_size(s.text.length(), 22, [[34, 20], [40, 18], [46, 16]]))
	s.modulate = Color(0.75, 0.75, 0.75)
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(n)
	box.add_child(s)
	b.add_child(box)
	return b

## Font size for a card line `chars` long: `base`, or the size of the first [max_chars, size] step it exceeds, so long
## names shrink to fit the card instead of running off the right edge.
static func _fit_size(chars: int, base: int, steps: Array) -> int:
	var out := base
	for st in steps:
		if chars > int(st[0]):
			out = int(st[1])
	return out

func _subtitle(e: Dictionary) -> String:
	if e["kind"] == "tool" and e.get("category", "") == "Equipment":
		return "%s  |  %.0f kg" % [e["size_text"].split(",")[0], float(e["mass_kg"])]
	match e["kind"]:
		"timber":
			var tw := ItemDB.timber_actual_mm(e["grade"], e["nominal"])
			return "%s  |  %.1f kg per 2.4 m" % [e["size_text"].split(",")[0], ItemDB.piece_mass_kg(e["material"], Vector3(tw.x, tw.y, 2400.0))]
		"sheet":
			var sz := ItemDB.sheet_size_mm(e["sheet_id"])
			return "%d x %d  |  %.0f kg per sheet" % [int(sz.x), int(sz.y), ItemDB.piece_mass_kg(e["material"], Vector3(sz.x, sz.y, e["thickness_mm"]))]
	return e["size_text"]

func _highlight() -> void:
	for box in [_chip_grid, _list, _grade_row]:
		for c in box.get_children():
			if c is Button:
				var on: bool = (c.has_meta("id") and c.get_meta("id") == _selected) or (c.has_meta("grade") and c.get_meta("grade") == _grade)
				c.modulate = UITheme.ORANGE if on else Color.WHITE

func _update_info() -> void:
	if _info == null:
		return
	var e := ItemDB.catalogue_entry(_selected)
	if e.is_empty():
		_info.text = "Select an item"
		return
	_name_label.text = e["name"]
	favourite_button.text = "Remove favourite" if _selected in _spawner.favourites() else "Add to favourites"
	_length_box.visible = e["kind"] == "timber" or e["kind"] == "sheet"
	if e["kind"] == "tool" or e["kind"] == "fastener":
		_info.text = "%s\n%s\n%s\nMass: %.1f kg" % [e["name"], e["size_text"], e["description"], float(e["mass_kg"])]
	else:
		var m := MaterialDB.get_material(e["material"])
		var size_mm := _piece_size_mm(e)
		var mass := ItemDB.piece_mass_kg(e["material"], size_mm)
		_info.text = "%s\n%s\nMaterial: %s  %d kg/m3\nPiece: %d x %d x %d mm\nMass: %.1f kg%s" % [
			e["name"], e["size_text"], m.get("name", e["material"]), int(m.get("density_kg_m3", 0)),
			int(size_mm.x), int(size_mm.y), int(size_mm.z), mass,
			"\nGrain runs along the length" if m.get("grain_axis", "") == "length" else ""]
	_length_label.text = "Length %d mm" % int(_length_mm)
	_qty_label.text = "Quantity %d" % _quantity
	spawn_button.text = "Spawn  x%d" % _quantity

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
	var made := _spawner.spawn(e, _length_mm, _quantity, _parent, _spawn_point.call(), true, not spawn_in_hand)     # (into a hand: exactly there)
	_update_status(made.size())
	spawned.emit(made)

func _update_status(just_made := -1) -> void:
	if _status == null:
		return
	var s := "Objects: %d / %d" % [ObjectBudget.active(), ObjectBudget.limit]
	if just_made >= 0 and just_made < _quantity:
		s += "   (limit reached: spawned %d)" % just_made
	_status.text = s
