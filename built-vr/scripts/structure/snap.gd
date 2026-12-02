class_name Snap
extends RefCounted
## Scaffold locking: a section let go above another one, or a deck let go over a ledger, snaps into place and
## is held by a rigid joint. Picking either piece up removes its joints again.

const SECTION_REACH := 0.3
const DECK_REACH := 0.25
const MIN_UPRIGHT := 0.9

static func try_lock(g: Grabbable) -> bool:
	if not is_instance_valid(g) or not g.is_inside_tree() or g.is_held():
		return false
	match g.snap_kind:
		"section":
			return _lock_section(g)
		"deck":
			return _lock_deck(g)
	return false

static func _lock_section(g: Grabbable) -> bool:
	if g.global_basis.y.y < MIN_UPRIGHT:
		return false
	var best: Grabbable = null
	var best_target := Vector3.ZERO
	var best_d := SECTION_REACH
	for n in g.get_tree().get_nodes_in_group("scaffold_sections"):
		var s := n as Grabbable
		if s == null or s == g or not is_instance_valid(s) or s.global_basis.y.y < MIN_UPRIGHT:
			continue
		var target := s.to_global(Vector3(0, ScaffoldSection.HEIGHT, 0))
		var d := g.global_position.distance_to(target)
		if d < best_d and not _occupied(s, target, g, "scaffold_sections"):
			best_d = d
			best = s
			best_target = target
	if best == null:
		return false
	g.global_transform = Transform3D(best.global_basis, best_target)
	_join(best, g)
	return true

static func _lock_deck(g: Grabbable) -> bool:
	if g.global_basis.y.y < MIN_UPRIGHT:
		return false
	var best: Grabbable = null
	var best_target := Vector3.ZERO
	var best_d := DECK_REACH
	for n in g.get_tree().get_nodes_in_group("scaffold_sections"):
		var s := n as Grabbable
		if s == null or not is_instance_valid(s) or s.global_basis.y.y < MIN_UPRIGHT:
			continue
		for lv in ScaffoldSection.LEDGER_LEVELS:
			var target := s.to_global(ScaffoldSection.deck_seat(lv))
			var d := g.global_position.distance_to(target)
			if d < best_d and not _occupied(s, target, g, "scaffold_decks"):
				best_d = d
				best = s
				best_target = target
	if best == null:
		return false
	g.global_transform = Transform3D(best.global_basis, best_target)
	_join(best, g)
	return true

static func _occupied(_owner: Grabbable, target: Vector3, except: Grabbable, group: String) -> bool:
	for n in except.get_tree().get_nodes_in_group(group):
		if n != except and is_instance_valid(n) and (n as Node3D).global_position.distance_to(target) < 0.08:
			return true
	return false

static func _join(a: Grabbable, b: Grabbable) -> void:
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	var j := Generic6DOFJoint3D.new()
	a.add_child(j)
	j.global_transform = b.global_transform
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
	for ax in ["x", "y", "z"]:
		j.call("set_flag_" + ax, Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
		j.call("set_flag_" + ax, Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	_remember(a, b, j)
	_remember(b, a, j)
	Sfx.play_at(&"clunk", b.global_position, 0.7, 0.9)
	if not b.has_meta("snap_hooked"):
		b.set_meta("snap_hooked", true)
		b.tree_exiting.connect(unlock.bind(b))

static func _remember(owner: Grabbable, other: Grabbable, j: Joint3D) -> void:
	var list: Array = owner.get_meta("snap_joints", [])
	list.append({"joint": j, "other": other})
	owner.set_meta("snap_joints", list)

## Removes every locking joint of `g` (it is being picked up, or deleted).
static func unlock(g: Grabbable) -> void:
	if not is_instance_valid(g):
		return
	var list: Array = g.get_meta("snap_joints", [])
	g.set_meta("snap_joints", [])
	for e in list:
		var other = e["other"]
		if is_instance_valid(other):
			var theirs: Array = other.get_meta("snap_joints", [])
			theirs = theirs.filter(func(x): return x["joint"] != e["joint"])
			other.set_meta("snap_joints", theirs)
		if is_instance_valid(e["joint"]):
			e["joint"].queue_free()

## Removes the temporary tacks between two pieces (a real nail or screw joint has taken over).
static func unlock_pair(a: Grabbable, b: Grabbable) -> void:
	for pair in [[a, b], [b, a]]:
		var owner: Grabbable = pair[0]
		var other: Grabbable = pair[1]
		var keep: Array = []
		for e in owner.get_meta("snap_joints", []):
			if e["other"] == other:
				if is_instance_valid(e["joint"]):
					e["joint"].queue_free()
			else:
				keep.append(e)
		owner.set_meta("snap_joints", keep)

static func locked_count(g: Grabbable) -> int:
	return (g.get_meta("snap_joints", []) as Array).size()
