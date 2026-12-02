class_name Spawner
extends RefCounted
## Spawn logic: batches, undo/redo, delete, clear, search, favourites, recents.
## Spawned pieces are never attached to anything.

const MAX_RECENTS := 8
const STACK_HEIGHT := 4
const GAP_M := 0.02
const MAX_LIFT_M := 3.0
const CLEAR_STEP_M := 0.25

var _history: Array = []   # {entry, length_mm, at, parent, objects}
var _redo: Array = []
var _live: Array = []
var _favourites: Array[String] = []
var _recents: Array[String] = []

static func piece_size(g: Grabbable) -> Vector3:
	for c in g.get_children():
		if c is CollisionShape3D:
			return c.shape.size
	return Vector3.ZERO

static func stack_positions(count: int, size_m: Vector3, origin: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in count:
		var column := i / STACK_HEIGHT
		var layer := i % STACK_HEIGHT
		out.append(origin + Vector3(column * (size_m.x + GAP_M), layer * (size_m.y + GAP_M), 0.0))
	return out

func spawn(entry: Dictionary, length_mm: float, quantity: int, parent: Node, at: Vector3, record := true, clear_space := true) -> Array[Grabbable]:
	var pieces: Array[Grabbable] = []
	for i in maxi(quantity, 0):
		var g := _build(entry, length_mm)
		if g == null:
			break
		pieces.append(g)
	if pieces.is_empty():
		return pieces
	var positions: Array[Vector3] = []
	if entry.get("kind", "") in ["tool", "fastener"] and not entry.get("stack", false):
		# tools, equipment and fasteners spread out sideways instead of stacking
		var spacing := float(entry.get("spacing_m", 0.35))
		var origin_at := at
		if entry.get("ground", false):
			origin_at.y = 0.02   # stands on the ground
		for i in pieces.size():
			positions.append(origin_at + Vector3(i * spacing, 0.0, 0.0))
	else:
		positions = stack_positions(pieces.size(), piece_size(pieces[0]), at)
	var lift := _clear_height(pieces, positions, parent) if clear_space else 0.0
	for i in pieces.size():
		pieces[i].position = positions[i] + Vector3(0, lift, 0)
		parent.add_child(pieces[i])
		_live.append(pieces[i])
	Sfx.play_at(&"pop", at, 0.5)
	if record:
		_history.append({"entry": entry, "length_mm": length_mm, "quantity": quantity, "at": at, "parent": parent, "objects": pieces.duplicate()})
		_redo.clear()
		_remember(entry["id"])
	return pieces

## How far (m) the batch has to be lifted so that none of it starts inside something that is already there (pieces
## spawned inside each other are pushed apart hard enough to fling them across the yard).
func _clear_height(pieces: Array[Grabbable], positions: Array[Vector3], parent: Node) -> float:
	if not (parent is Node3D) or not (parent as Node3D).is_inside_tree():
		return 0.0
	var space := (parent as Node3D).get_world_3d().direct_space_state
	var base := (parent as Node3D).global_transform
	var boxes: Array = []
	for g in pieces:
		boxes.append(_local_box(g))
	var lift := 0.0
	while lift <= MAX_LIFT_M:
		var free := true
		for i in pieces.size():
			var b: AABB = boxes[i]
			var q := PhysicsShapeQueryParameters3D.new()
			var shape := BoxShape3D.new()
			shape.size = b.size + Vector3.ONE * 0.02
			q.shape = shape
			q.transform = Transform3D(base.basis, base * (positions[i] + Vector3(0, lift, 0) + b.get_center()))
			q.collision_mask = 0xFFFFF
			if not space.intersect_shape(q, 1).is_empty():
				free = false
				break
		if free:
			return lift
		lift += CLEAR_STEP_M
	return 0.0               # nowhere clear within reach: spawn it where it was asked for

## The box that holds a piece's collision shapes, in the piece's own frame.
static func _local_box(g: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c in g.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape != null:
			var cs := c as CollisionShape3D
			var a: AABB = cs.shape.get_debug_mesh().get_aabb()
			var t := cs.transform
			var corners := [a.position, a.end, Vector3(a.position.x, a.end.y, a.position.z), Vector3(a.end.x, a.position.y, a.end.z)]
			var box := AABB()
			var f2 := true
			for v in corners:
				var w: Vector3 = t * (v as Vector3)
				box = AABB(w, Vector3.ZERO) if f2 else box.expand(w)
				f2 = false
			out = box if first else out.merge(box)
			first = false
	return out if not first else AABB(Vector3(-0.15, -0.15, -0.15), Vector3(0.3, 0.3, 0.3))

func undo() -> bool:
	if _history.is_empty():
		return false
	var batch: Dictionary = _history.pop_back()
	for g in batch["objects"]:
		_free(g)
	_redo.append(batch)
	return true

func redo() -> bool:
	if _redo.is_empty():
		return false
	var b: Dictionary = _redo.pop_back()
	if not is_instance_valid(b["parent"]):
		return false
	spawn(b["entry"], b["length_mm"], b["quantity"], b["parent"], b["at"])
	return true

func delete(obj: Grabbable) -> void:
	_free(obj)

func clear_all() -> int:
	var n := 0
	for g in _live.duplicate():
		if is_instance_valid(g):
			n += 1
		_free(g)
	_live.clear()
	# pieces made by saw cuts, beam snaps, dropped hardware and the like were never "spawned": clear them too
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for node in tree.get_nodes_in_group("grabbables"):
			if is_instance_valid(node) and node.is_inside_tree():
				_free(node)
	Sawdust.reset()
	_history.clear()
	_redo.clear()
	return n

func search(query: String) -> Array:
	var q := query.strip_edges().to_lower()
	if q.is_empty():
		return ItemDB.catalogue()
	var out: Array = []
	for e in ItemDB.catalogue():
		if (e["name"] + " " + e["category"] + " " + e["material"]).to_lower().contains(q):
			out.append(e)
	return out

func toggle_favourite(id: String) -> void:
	if id in _favourites:
		_favourites.erase(id)
	else:
		_favourites.append(id)

func favourites() -> Array[String]:
	return _favourites

func recents() -> Array[String]:
	return _recents

func _remember(id: String) -> void:
	_recents.erase(id)
	_recents.push_front(id)
	if _recents.size() > MAX_RECENTS:
		_recents.resize(MAX_RECENTS)

func _build(entry: Dictionary, length_mm: float) -> Grabbable:
	var g := build_entry(entry, length_mm)
	if g != null:
		g.set_meta("net_recipe", {"entry_id": String(entry["id"]), "length_mm": length_mm})      # how another headset makes the same piece
	return g

## Makes the piece a catalogue entry describes (no placement, no bookkeeping). Used by the spawner and by online play.
static func build_entry(entry: Dictionary, length_mm: float) -> Grabbable:
	if entry.get("kind", "") == "timber":
		return TimberFactory.build(entry["grade"], entry["nominal"], length_mm)
	if entry.get("kind", "") == "sheet":
		var full := ItemDB.sheet_size_mm(entry["sheet_id"])
		return TimberFactory.sheet(entry["sheet_id"], entry["thickness_mm"], Vector2(clampf(length_mm, 100.0, full.x), full.y))
	if entry.get("kind", "") == "tool":
		return ToolFactory.build(entry["tool_id"])
	if entry.get("kind", "") == "fastener":
		return FastenerItem.build(entry["fastener_id"])
	return null

func _free(g) -> void:
	_live.erase(g)
	if not is_instance_valid(g):
		return
	if g.is_inside_tree():
		g.get_parent().remove_child(g)  # emits tree_exiting now so the budget slot frees immediately
	g.free()
