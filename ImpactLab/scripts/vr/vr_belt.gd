class_name VrBelt
extends Node3D
## A virtual waist belt, as in Hot Dogs, Horseshoes & Hand Grenades: every hotbar entry hangs
## in a holster around your hips. Reach a hand to a holster and squeeze the grip to draw the
## item into that hand; squeeze the grip of the hand holding it near any holster to put it
## back. The belt follows your head's height and turns with your body (with a dead zone, so
## looking around does not drag it).
##
## The stowed models are scaled-down copies so a rifle fits in a pouch; the item you draw is
## the full-size one.

## Slot angles in degrees from straight ahead (positive = your right).
const ANGLES := [75.0, -75.0, 45.0, -45.0, 105.0, -105.0, 15.0, -15.0]
const RADIUS := 0.21
const REACH := 0.17          # how close a hand must be to a holster
const FIT := 0.30            # the longest side of a stowed item
const DEADZONE := deg_to_rad(28.0)

var rig: VrRig
var yaw := 0.0
var _slots: Array[Dictionary] = []     # {holder: Node3D, pouch: MeshInstance3D, id: String, pos: Vector3 (local)}
var _ids: Array[String] = []
var _label: Label3D
var _hot := {"left": -1, "right": -1}
var _belt_mat: StandardMaterial3D
var _pouch_mat: StandardMaterial3D
var _hot_mat: StandardMaterial3D
var _inited := false

func build(r: VrRig) -> void:
	rig = r
	name = "VrBelt"
	top_level = true
	process_priority = -90
	_belt_mat = Mats.paint(Color(0.1, 0.085, 0.07), 0.8, 0.0)
	_pouch_mat = Mats.paint(Color(0.14, 0.12, 0.1), 0.85, 0.0)
	_hot_mat = Mats.emissive(Color(0.35, 0.85, 1.0), 1.4)
	# strap and buckle
	var band := MeshKit.add(self, MeshKit.torus(RADIUS - 0.017, RADIUS + 0.017, 40), _belt_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.6, 1.0))
	band.name = "Strap"
	MeshKit.add(self, MeshKit.box(Vector3(0.06, 0.05, 0.012)), Mats.m("steel"), Vector3(0, 0, -RADIUS - 0.012))
	_label = Label3D.new()
	_label.name = "Label"
	_label.font_size = 40
	_label.pixel_size = 0.0007
	_label.outline_size = 10
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.modulate = Color(0.85, 0.95, 1.0)
	_label.visible = false
	add_child(_label)
	Game.hotbar_changed.connect(_on_hotbar_changed)
	_rebuild()
	snap()

## Jump straight to the correct place (start-up, recentre).
func snap() -> void:
	if rig == null or rig.head == null:
		return
	yaw = _head_yaw()
	_place(1.0)

func slot_count() -> int:
	return _slots.size()

## Local slot offsets are exposed for tests: the world position of slot i.
func slot_world(i: int) -> Vector3:
	return global_transform * (_slots[i]["pos"] as Vector3)

func slot_id(i: int) -> String:
	return str(_slots[i]["id"])

func _head_yaw() -> float:
	var f := -rig.head.global_basis.z
	f.y = 0.0
	if f.length() < 0.25:
		f = rig.head.global_basis.y
		f.y = 0.0
		if f.length() < 0.05:
			return yaw
	f = f.normalized()
	return atan2(-f.x, -f.z)

func _process(delta: float) -> void:
	if rig == null or not is_instance_valid(rig.head):
		return
	var rd := Game.real_delta(delta)
	_place(rd)
	_update_hover()
	# the drawn item is out of its holster
	for i in _slots.size():
		(_slots[i]["holder"] as Node3D).visible = not (not Game.holstered and i == Game.hotbar_index)

func _place(rd: float) -> void:
	var hp := rig.head.global_position
	var floor_y := rig.origin.global_position.y
	var h := clampf(rig.head.position.y, 0.5, 2.2)
	var diff := angle_difference(yaw, _head_yaw())
	if absf(diff) > DEADZONE:
		yaw += diff * clampf(rd * 3.5, 0.0, 1.0)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(hp.x, floor_y + h * 0.58, hp.z))

# ------------------------------------------------------------------ holsters

func _on_hotbar_changed() -> void:
	if Game.hotbar != _ids:
		_rebuild()

func _rebuild() -> void:
	for s in _slots:
		var old := s["holder"] as Node3D
		remove_child(old)       # so the new slots can reuse the names
		old.queue_free()
	_slots.clear()
	_ids = Game.hotbar.duplicate()
	for i in mini(_ids.size(), ANGLES.size()):
		var a := deg_to_rad(float(ANGLES[i]))
		var dir := Vector3(sin(a), 0.0, -cos(a))
		var holder := Node3D.new()
		holder.name = "Slot%d" % i
		holder.position = dir * RADIUS
		holder.rotation.y = -a      # the pouch faces outwards
		add_child(holder)
		var pouch := MeshKit.add(holder, MeshKit.box(Vector3(0.06, 0.09, 0.035)), _pouch_mat, Vector3(0, -0.02, -0.0))
		var item := Models.build(_ids[i])
		item.name = "Item"
		var box := _extent(item)
		var big := maxf(box.size.x, maxf(box.size.y, box.size.z))
		var sc := minf(1.0, FIT / maxf(big, 0.001))
		item.scale = Vector3.ONE * sc
		item.rotation_degrees = Vector3(-90, 0, 0)      # barrels and blades hang down
		item.position = Vector3(0, 0.03, -0.03)
		_strip(item)
		holder.add_child(item)
		_slots.append({"holder": holder, "pouch": pouch, "id": _ids[i], "pos": holder.position})

## Combined bounds of all meshes under n, in n's own space.
static func _extent(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [[n, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var node: Node = e[0]
		var xf: Transform3D = e[1]
		if node is MeshInstance3D and (node as MeshInstance3D).mesh:
			var bb := xf * (node as MeshInstance3D).mesh.get_aabb()
			out = bb if first else out.merge(bb)
			first = false
		for c in node.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	return out

## Stowed models are decoration: no shadows, no lights.
func _strip(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is Light3D:
		(n as Light3D).visible = false
	for c in n.get_children():
		_strip(c)

# ------------------------------------------------------------------ hands

## Closest holster within reach of `hand`, or -1.
func nearest_slot(hand: String) -> int:
	if rig == null or not rig.hands.has(hand):
		return -1
	var hp := (rig.hands[hand] as Node3D).global_position
	var best := -1
	var bd := REACH
	for i in _slots.size():
		var d := hp.distance_to(slot_world(i))
		if d < bd:
			bd = d
			best = i
	return best

func _update_hover() -> void:
	var show_label := -1
	var label_hand := ""
	for h in ["left", "right"]:
		var i := -1 if Game.ui_blocking else nearest_slot(h)
		if i != int(_hot[h]):
			if i >= 0:
				rig.pulse(h, 0.3, 0.04)
			_hot[h] = i
		if i >= 0:
			show_label = i
			label_hand = h
	for i in _slots.size():
		var lit: bool = int(_hot["left"]) == i or int(_hot["right"]) == i
		(_slots[i]["pouch"] as MeshInstance3D).material_override = _hot_mat if lit else _pouch_mat
	_label.visible = show_label >= 0
	if show_label >= 0:
		var holding := not Game.holstered and rig.item_hand == label_hand
		var shown := Game.current_item() if holding else _ids[show_label]
		var nm := str(ItemDB.get_def(shown).get("name", shown))
		_label.text = ("HOLSTER " if holding else "DRAW ") + nm.to_upper()
		_label.global_position = slot_world(show_label) + Vector3(0, 0.16, 0)

## A grip squeeze: draws from, or holsters into, the holster under the hand.
## Returns true when the squeeze was used by the belt.
func try_grip(hand: String) -> bool:
	var i := nearest_slot(hand)
	if i < 0:
		return false
	var holding := not Game.holstered and rig.item_hand == hand
	if holding:
		Game.holster()
		rig.pulse(hand, 0.4, 0.06)
		Sfx.play2d("ui_click", -10.0, 0.8)
		return true
	rig.item_hand = hand
	Game.select_slot(i)
	rig.pulse(hand, 0.55, 0.08)
	Sfx.play2d("ui_click", -8.0, 1.2)
	return true
