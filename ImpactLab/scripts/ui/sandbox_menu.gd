class_name SandboxMenu
extends Control
## Sandbox menu: category list, search, favourites, recents, thumbnails and one
## spawn / equip button per item. Placeable items start the placement preview;
## weapons, medical items and tools go to the hotbar. The Environment page embeds
## the environment controls and the Saved setups page the save slots.

signal closed
signal settings_requested

const CARD_W := 150.0

var _cat := "recent"
var _query := ""
var _content: VBoxContainer
var _scroll: ScrollContainer
var _search: LineEdit
var _cats: VBoxContainer
var _cat_buttons: Dictionary = {}
var _hotbar_row: HBoxContainer
var _title: Label
var _open := false
var _cards: Dictionary = {}     # id -> Control (thumb) for redraw when its thumbnail arrives

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()
	Game.hotbar_changed.connect(_refresh_hotbar)
	if Game.thumbs:
		Game.thumbs.ready_id.connect(_on_thumb)

func is_open() -> bool:
	return _open

func open(page: String = "") -> void:
	if _open:
		return
	Game.snap_world()
	_open = true
	visible = true
	Game.push_ui(self)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if page != "" and page in _cat_buttons:
		_cat = page
	elif _cat == "recent" and (Settings.g("recent", []) as Array).is_empty():
		_cat = "weapons"
	_refresh_cats()
	_show_category()
	_refresh_hotbar()

func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	Game.pop_ui(self)
	closed.emit()

# ------------------------------------------------------------------ layout

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var frame := UIKit.panel(Color(0.045, 0.05, 0.055, 0.94))
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.anchor_left = 0.03
	frame.anchor_right = 0.97
	frame.anchor_top = 0.04
	frame.anchor_bottom = 0.96
	frame.offset_left = 0
	frame.offset_right = 0
	frame.offset_top = 0
	frame.offset_bottom = 0
	add_child(frame)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	frame.add_child(root)

	# header
	var head := HBoxContainer.new()
	root.add_child(head)
	_title = UIKit.heading("Sandbox", 28)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(UIKit.icon_button("undo", func(): Game.undo()))
	head.add_child(UIKit.icon_button("gear", func(): settings_requested.emit()))
	head.add_child(UIKit.icon_button("close", close))

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	# category column
	var side := ScrollContainer.new()
	side.custom_minimum_size = Vector2(190, 0)
	side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(side)
	_cats = VBoxContainer.new()
	_cats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cats.add_theme_constant_override("separation", 4)
	side.add_child(_cats)
	var order: Array = ["fav", "recent"]
	order.append_array(ItemDB.CATEGORIES)
	for c in order:
		var nm: String = "Favourites" if c == "fav" else ("Recent" if c == "recent" else str(ItemDB.CATEGORY_NAMES[c]))
		var b := Button.new()
		b.text = nm
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 42)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_pick_category.bind(c))
		_cats.add_child(b)
		_cat_buttons[c] = b

	# content column
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	body.add_child(col)
	_search = LineEdit.new()
	_search.placeholder_text = "Search items"
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(0, 40)
	_search.text_changed.connect(func(t: String):
		_query = t
		_show_category())
	col.add_child(_search)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	_scroll.add_child(_content)

	# hotbar strip
	var hb := HBoxContainer.new()
	root.add_child(hb)
	hb.add_child(UIKit.label("HOTBAR", 15, UIKit.DIM))
	_hotbar_row = HBoxContainer.new()
	_hotbar_row.add_theme_constant_override("separation", 6)
	hb.add_child(_hotbar_row)

func _pick_category(c: String) -> void:
	_cat = c
	_search.text = ""
	_query = ""
	_refresh_cats()
	_show_category()

func _refresh_cats() -> void:
	for c in _cat_buttons:
		(_cat_buttons[c] as Button).set_pressed_no_signal(c == _cat and _query == "")

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

# ------------------------------------------------------------------ pages

func _show_category() -> void:
	_clear(_content)
	_cards.clear()
	_scroll.scroll_vertical = 0
	_refresh_cats()
	if _query.strip_edges() != "":
		_title.text = "SEARCH"
		_grid(ItemDB.search(_query))
		return
	match _cat:
		"fav":
			_title.text = "FAVOURITES"
			var ids: Array = (Settings.g("favourites", []) as Array).filter(func(i): return not ItemDB.get_def(i).is_empty())
			if ids.is_empty():
				_content.add_child(_hint("Tap the star on any item to keep it here."))
			else:
				_grid(ids)
		"recent":
			_title.text = "RECENT"
			var ids2: Array = (Settings.g("recent", []) as Array).filter(func(i): return not ItemDB.get_def(i).is_empty())
			if ids2.is_empty():
				_content.add_child(_hint("Items you spawn or equip appear here."))
			else:
				_grid(ids2)
		"environment":
			_title.text = "ENVIRONMENT"
			var ep := EnvPanel.new()
			ep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_content.add_child(ep)
			_content.add_child(UIKit.section("Objects"))
			_grid(ItemDB.ids_in("environment"))
		"setups":
			_title.text = "SAVED SETUPS"
			var sp := SavesPanel.new()
			sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sp.loaded.connect(close)
			_content.add_child(sp)
		_:
			_title.text = str(ItemDB.CATEGORY_NAMES.get(_cat, _cat)).to_upper()
			_grid(ItemDB.ids_in(_cat))

func _hint(text: String) -> Label:
	var l := UIKit.label(text, 17, UIKit.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _grid(ids: Array) -> void:
	var g := GridContainer.new()
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var w := maxf(size.x * 0.94 - 190.0 - 40.0, 300.0)
	g.columns = maxi(2, int(w / (CARD_W + 8.0)))
	_content.add_child(g)
	for id in ids:
		g.add_child(_card(id))

func _card(id: String) -> Control:
	var def := ItemDB.get_def(id)
	var equip := ItemDB.is_equipment(id)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(CARD_W, 0)
	pc.add_theme_stylebox_override("panel", UIKit.flat(Color(1, 1, 1, 0.045), UIKit.R, UIKit.LINE, 1, 8))
	pc.tooltip_text = str(def.get("desc", ""))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	var thumb := Control.new()
	thumb.custom_minimum_size = Vector2(0, 92)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.draw.connect(func():
		var tex: Texture2D = Game.thumbs.get_texture(id) if Game.thumbs else null
		if tex:
			var s := minf(thumb.size.x, thumb.size.y)
			thumb.draw_texture_rect(tex, Rect2((thumb.size - Vector2(s, s)) * 0.5, Vector2(s, s)), false)
		else:
			UIKit.item_icon(thumb, id, thumb.size * 0.5, minf(thumb.size.x, thumb.size.y) * 0.34, Color(1, 1, 1, 0.7)))
	v.add_child(thumb)
	_cards[id] = thumb
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 2)
	v.add_child(top)
	var nm := UIKit.label(str(def.get("name", id)), 15)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(nm)
	var star := Button.new()
	star.custom_minimum_size = Vector2(32, 32)
	star.focus_mode = Control.FOCUS_NONE
	star.flat = true
	var ic := Control.new()
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func():
		UIKit.icon(ic, "star_fill" if Settings.is_favourite(id) else "star", ic.size * 0.5, 13.0, Color.WHITE))
	star.add_child(ic)
	star.pressed.connect(func():
		Settings.toggle_favourite(id)
		ic.queue_redraw()
		if _cat == "fav" and _query == "":
			_show_category())
	top.add_child(star)
	var label := "EQUIP" if equip else "SPAWN"
	v.add_child(UIKit.button(label, _use.bind(id)))
	return pc

func _use(id: String) -> void:
	if ItemDB.is_equipment(id):
		Game.add_to_hotbar(id)
		Settings.push_recent(id)
		Game.say("%s equipped" % ItemDB.get_def(id)["name"])
		close()
	elif Game.placement and Game.placement.begin(id):
		close()
	else:
		Game.say("Can't place that")

func _on_thumb(id: String) -> void:
	if _cards.has(id) and is_instance_valid(_cards[id]):
		(_cards[id] as Control).queue_redraw()

# ------------------------------------------------------------------ hotbar strip

func _refresh_hotbar() -> void:
	if _hotbar_row == null:
		return
	_clear(_hotbar_row)
	for i in Game.hotbar.size():
		var id: String = Game.hotbar[i]
		var idx := i
		var b := Button.new()
		b.text = "%s  ×" % str(ItemDB.get_def(id).get("name", id))
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 14)
		b.tooltip_text = "Remove from hotbar"
		b.pressed.connect(func(): Game.remove_from_hotbar(idx))
		_hotbar_row.add_child(b)
