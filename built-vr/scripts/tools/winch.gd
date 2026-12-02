class_name Winch
extends Grabbable
## A frame-raising winch. Build a wall frame lying flat on the ground (the boards nailed together), carry the winch's
## hook to the TOP edge of the frame (the long edge you want to lift) and let go with the hook against the timber: it
## clips on. Reel in with the TRIGGER (the winch's motor, from anywhere within a metre of it) or by GRIPPING THE CRANK
## HANDLE and turning it round the drum (clockwise seen from the crank's side; 15 degrees of lift a turn). The trigger: the whole frame, everything nailed to the board
## the hook is on, swings up about its far long edge, 10 degrees a second (slower the heavier it is). B / Y with a
## hand on the winch pays out and lowers it again. When it reaches vertical the cable holds it there while you nail it
## and brace it. Unclip the hook (grab it) and the pieces standing on the ground are fixed (like a frame nailed to the
## floor plate) and the rest stands on its nailed joints: an unbraced frame leans over, so nail a diagonal brace on
## first. Picking a board of it up frees it.
## It lifts up to 220 kg of frame (about three sheathed walls' worth for a short wall).
##
## Simplification: the cable is drawn straight from the drum to the hook and pays out and in as the frame needs.

const CAPACITY_KG := 220.0
const RATE_DEG_S := 10.0
const CABLE_LEN := 10.0
const DRUM_LOCAL := Vector3(0, 0.17, 0)
const HAND_REACH := 1.0
const LOCK_DEG := 89.5
const FOOT_HEIGHT := 0.03             # pieces whose lowest point is this close to the ground stay fixed when the frame is up
const CRANK_LOCAL := Vector3(0.19, 0.0, 0.16)    # the crank handle, in the drum's frame
const CRANK_REACH := 0.14
const DEG_PER_TURN := 15.0             # one full turn of the crank lifts the frame this much
const MAX_LAG := 0.2                   # the frame may trail its target this far (m) before the winch waits for it

var angle_deg := 0.0
var rate_deg_s := RATE_DEG_S           # (the tests speed it up)
var raised := false
var holding := false                   # at the top, still held by the cable until the hook comes off
var last_status := ""
var hook: WinchHook
var _asm: Array = []                   # [{piece, xf, gravity}]
var _angle0 := 0.0                     # the angle the snapshot was taken at
var _pivot := Vector3.ZERO
var _axis := Vector3.RIGHT
var _engaged := false
var _cable: MeshInstance3D
var _still := 0.0
var crank_angle := 0.0                 # how far the crank has been turned (radians, for the drawing)
var _crank_prev := {}                  # hand -> its angle about the drum last frame
var _drum: Node3D
var _label: Label3D
var _snd: AudioStreamPlayer3D

func _init() -> void:
	super._init()
	mass = 26.0
	smooth_hold = true
	impact_kind = &"metal"
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	ToolLooks.winch(self)
	_drum = get_node_or_null("Drum") as Node3D
	ToolModels.collider_box(self, Vector3(0.5, 0.1, 0.34), Vector3(0, 0.05, 0))
	ToolModels.collider_box(self, Vector3(0.3, 0.2, 0.3), Vector3(0, 0.2, 0))
	_cable = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006
	cm.bottom_radius = 0.006
	cm.height = 1.0
	cm.radial_segments = 6
	_cable.mesh = cm
	_cable.material_override = ShapeKit.plastic(Color(0.95, 0.75, 0.15))
	_cable.top_level = true
	add_child(_cable)
	_label = ToolModels.status_label(self, Vector3(0, 0.55, 0.0))
	_snd = Sfx.make_loop(self, &"drill")

func _ready() -> void:
	super._ready()
	call_deferred("_make_hook")

func cable_origin() -> Vector3:
	return to_global(DRUM_LOCAL) if is_inside_tree() else global_position

func _make_hook() -> void:
	if not is_inside_tree() or (hook != null and is_instance_valid(hook)):
		return
	hook = WinchHook.new()
	hook.winch = self
	get_parent().add_child(hook)
	hook.global_position = global_position + global_basis * Vector3(0.45, 0.25, 0.0)
	tree_exiting.connect(_free_hook, CONNECT_ONE_SHOT)

func _free_hook() -> void:
	if hook != null and is_instance_valid(hook):
		hook.queue_free()

# ---------------------------------------------------------------- the assembly the hook is on
## Every piece joined to `start` by nails, screws and the like (including `start`).
static func assembly_of(start: Grabbable) -> Array:
	var seen := {start.get_instance_id(): start}
	var frontier: Array = [start]
	if StructureManager.instance == null:
		return [start]
	while not frontier.is_empty():
		var cur: Grabbable = frontier.pop_back()
		for c in StructureManager.instance.conns:
			var other: Grabbable = null
			if c.a == cur:
				other = c.b
			elif c.b == cur:
				other = c.a
			if other != null and is_instance_valid(other) and not seen.has(other.get_instance_id()):
				seen[other.get_instance_id()] = other
				frontier.append(other)
	return seen.values()

static func mass_of(pieces: Array) -> float:
	var m := 0.0
	for p in pieces:
		m += (p as Grabbable).mass
	return m

## The world bounding box of a set of pieces.
static func bounds_of(pieces: Array) -> AABB:
	var out := AABB()
	var first := true
	for p in pieces:
		var g := p as Grabbable
		for v in Cutter.solid_of(g).vertices():
			var w := g.global_transform * v
			if first:
				out = AABB(w, Vector3.ZERO)
				first = false
			else:
				out = out.expand(w)
	return out

## Works out the pivot (the far long edge, on the ground) and the lifting axis for the frame the hook is clipped to.
## Returns {ok, why, pieces, pivot, axis} (the axis turns the hook side up).
func plan() -> Dictionary:
	var out := {"ok": false, "why": "", "pieces": [], "pivot": Vector3.ZERO, "axis": Vector3.RIGHT}
	if hook == null or not is_instance_valid(hook) or not hook.is_clipped():
		out["why"] = "Clip the hook to the top edge of a frame first"
		return out
	var pieces := assembly_of(hook.clipped)
	var m := mass_of(pieces)
	if m > CAPACITY_KG:
		out["why"] = "Too heavy for this winch (%d of %d kg)" % [roundi(m), roundi(CAPACITY_KG)]
		return out
	var bb := bounds_of(pieces)
	if bb.size.y > 0.3 or bb.size.y > 0.5 * minf(bb.size.x, bb.size.z):
		out["why"] = "Lay the frame flat on the ground to raise it"
		return out
	# the pivot line runs the way the board the hook is on runs; the hook side lifts
	var size := Beams.dims_of(hook.clipped)
	var li := 0
	for i in 3:
		if size[i] > size[li]:
			li = i
	var local_axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var long_w: Vector3 = hook.clipped.global_basis * local_axes[li]
	long_w.y = 0.0
	if long_w.length() < 0.3:
		long_w = Vector3.RIGHT if bb.size.x >= bb.size.z else Vector3.BACK
	var l_dir: Vector3 = long_w.normalized()
	var w_dir: Vector3 = Vector3.UP.cross(l_dir).normalized()
	var centre := bb.get_center()
	var side := (hook.global_position - centre).dot(w_dir)
	if absf(side) < 0.1 * maxf(bb.size.x, bb.size.z):
		out["why"] = "Clip the hook near the edge you want to lift"
		return out
	if side < 0.0:
		w_dir = -w_dir
	# the pivot is the far edge of the plates (boards that run the same way as the one the hook is on); a brace's
	# overhanging end, a stray offcut or a board sticking out does not move it
	var lo := INF
	for p in pieces:
		var g := p as Grabbable
		var gd := Beams.dims_of(g)
		var gi := 0
		for i in 3:
			if gd[i] > gd[gi]:
				gi = i
		var g_long: Vector3 = g.global_basis * local_axes[gi]
		if absf(g_long.normalized().dot(l_dir)) < 0.95:
			continue
		for v in Cutter.solid_of(g).vertices():
			lo = minf(lo, (g.global_transform * v).dot(w_dir))
	if lo == INF:
		for p in pieces:
			var g2 := p as Grabbable
			for v in Cutter.solid_of(g2).vertices():
				lo = minf(lo, (g2.global_transform * v).dot(w_dir))
	var c_l := centre.dot(l_dir)
	var base: Vector3 = l_dir * c_l + w_dir * lo
	base.y = bb.position.y
	out["ok"] = true
	out["pieces"] = pieces
	out["pivot"] = base
	out["axis"] = w_dir.cross(Vector3.UP).normalized()
	return out

func _target(xf: Transform3D, deg: float) -> Transform3D:
	var r := Basis(_axis, deg_to_rad(deg - _angle0))
	return Transform3D(r * xf.basis, _pivot + r * (xf.origin - _pivot))

# ---------------------------------------------------------------- driving it
func crank_world() -> Vector3:
	return _drum.to_global(CRANK_LOCAL) if _drum != null and is_inside_tree() else global_position

## A hand reaching for the crank handle turns it instead of picking the winch up.
func can_grab(hand: Node3D) -> bool:
	if _hand_on_crank(hand):
		return false
	return super.can_grab(hand)

func _hand_on_crank(hand: Node3D) -> bool:
	return is_instance_valid(hand) and hand.global_position.distance_to(crank_world()) <= CRANK_REACH

## Frame degrees the cranking hands added this step (positive reels in: turn the crank clockwise as you look at it from
## the crank's side). Gripping the handle and moving the hand round the drum is all it takes.
func _crank_step() -> float:
	if _drum == null or not is_inside_tree():
		return 0.0
	var axis := global_basis.x.normalized()
	var b1 := global_basis.y.normalized()
	var b2 := global_basis.z.normalized()
	var centre := _drum.global_position
	var total := 0.0
	var seen := {}
	for h in _hands():
		var n := h as Node3D
		if n == null or not is_instance_valid(n) or not n.has_method("is_gripping") or not n.is_gripping():
			continue
		var id := n.get_instance_id()
		var on := _hand_on_crank(n) or _crank_prev.has(id)
		if not on:
			continue
		var v := n.global_position - centre
		v -= axis * v.dot(axis)
		if v.length() < 0.03:
			continue
		var a := atan2(v.dot(b2), v.dot(b1))
		seen[id] = true
		if _crank_prev.has(id):
			var d := wrapf(a - float(_crank_prev[id]), -PI, PI)
			total += -rad_to_deg(d) * DEG_PER_TURN / 360.0
			if absf(d) > 0.02 and n.has_method("pulse"):
				n.pulse(0.12, 0.02)
		_crank_prev[id] = a
	for id in _crank_prev.keys():
		if not seen.has(id):
			_crank_prev.erase(id)
	return total

func _hands() -> Array:
	return get_tree().get_nodes_in_group("hands")

func _input_dir() -> int:
	var dir := 0
	for h in _hands():
		var n := h as Node3D
		if n == null or not is_instance_valid(n):
			continue
		if n.global_position.distance_to(cable_origin()) > HAND_REACH and not (n in holders):
			continue
		if n.has_method("trigger_value") and n.trigger_value() > 0.6:
			return 1
		if n.has_method("reverse_pressed") and n.reverse_pressed():
			dir = -1
	return dir

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if hook == null or not is_instance_valid(hook):
		hook = null
	elif hook.winch == null:
		hook.winch = self
	var dir := _input_dir()
	var crank := _crank_step()
	run(dir, dt, crank)
	if _drum != null:
		crank_angle = -deg_to_rad(angle_deg) * 360.0 / DEG_PER_TURN        # the drum and its crank turn as the frame rises
		_drum.rotation.x = crank_angle
	_update_cable()
	_label.visible = _hand_near() or _engaged or last_status != "" or (hook != null and is_instance_valid(hook) and hook.is_held())
	_label.text = "Winch  %d deg\n%s" % [roundi(angle_deg), _hint()]
	Sfx.drive(_snd, dir != 0 and _engaged, 0.35, 0.5)
	if is_held() or anchored:
		_still = 0.0
	elif global_basis.y.y > 0.95 and linear_velocity.length() < 0.05 and angular_velocity.length() < 0.1:
		_still += dt
		if _still > 0.6:
			anchor_here()
	else:
		_still = 0.0

## What the winch label says: the last thing that happened, or what to do next.
func _hint() -> String:
	if last_status != "":
		return last_status
	if hook == null or not is_instance_valid(hook):
		return ""
	if _engaged:
		return "Trigger or crank to raise, B / Y to lower"
	if raised:
		return "B / Y lowers the frame again"
	if hook.is_clipped():
		return "Hook on. Pull the trigger (power) or turn the crank to raise"
	return "Carry the hook to the frame and let go with it touching the wood"

func _hand_near() -> bool:
	for h in _hands():
		if (h as Node3D).global_position.distance_to(cable_origin()) < 1.0:
			return true
	return false

## One step with the winch turned `dir` (+1 in, -1 out, 0 still), and `crank_deg` frame degrees from hand-cranking
## (signed). Also used directly by the tests.
func run(dir: int, dt: float, crank_deg := 0.0) -> void:
	var step := 0.0
	var burden := clampf(mass_of(_pieces()) / CAPACITY_KG, 0.0, 1.0) if _engaged else 0.0
	if dir != 0:
		step += float(dir) * rate_deg_s * (1.0 - 0.6 * burden) * dt
	step += crank_deg
	var want := 0
	if step > 0.0001:
		want = 1
	elif step < -0.0001:
		want = -1
	if _engaged:
		if hook == null or not is_instance_valid(hook) or not hook.is_clipped() or _asm.is_empty():
			if holding and not _asm.is_empty():
				_lock()                       # the frame is up and the hook is taken off: it stands on its own
			else:
				_release_all()
				last_status = "The hook came off"
			return
		if want != 0:
			if _any_held():
				last_status = "Let go of the frame"
			elif want > 0 and _lag() > MAX_LAG:
				last_status = "The frame is caught on something"
				FlightLog.note("winch_caught", "winch stalled: a piece is %.2f m behind where it should be" % _lag(), 3.0)
			else:
				angle_deg = clampf(angle_deg + step, 0.0, 90.0)
				last_status = ("Raising %d%%" % roundi(angle_deg / 90.0 * 100.0)) if want > 0 else "Lowering"
		_drive(dt)
		holding = angle_deg >= 89.999
		if holding:
			last_status = "Frame up and held. Brace it, then unclip the hook"
			FlightLog.note("winch_held", "winch holds the frame upright", 30.0)
		elif angle_deg <= 0.05 and want < 0:
			_release_all()
			last_status = "Frame down"
		return
	if want == 0:
		return
	if want < 0 and not raised:
		return
	if raised and want < 0:
		if _begin(true):
			raised = false
		return
	if want > 0:
		if raised:
			last_status = "The frame is up: unclip the hook"
			return
		_begin(false)

## Takes hold of the frame. `from_up` picks up an already raised one to lower it.
func _begin(from_up: bool) -> bool:
	if from_up:
		if _asm.is_empty() or hook == null or not hook.is_clipped():
			return false
		var live := true
		for e in _asm:
			live = live and is_instance_valid(e["piece"])
		if not live:
			_asm.clear()
			raised = false
			return false
		_angle0 = 90.0
		angle_deg = 90.0
		for e in _asm:
			var p: Grabbable = e["piece"]
			p.unanchor()
			e["xf"] = p.global_transform
		_hold_pieces()
		_engaged = true
		return true
	var pl := plan()
	if not bool(pl["ok"]):
		last_status = String(pl["why"])
		FlightLog.note("winch_refused", "winch refused to raise: " + last_status, 3.0)
		return false
	_axis = pl["axis"]
	_pivot = pl["pivot"]
	_angle0 = 0.0
	angle_deg = 0.0
	_asm.clear()
	for p in pl["pieces"]:
		_asm.append({"piece": p, "xf": (p as Grabbable).global_transform, "gravity": (p as Grabbable).gravity_scale})
	_hold_pieces()
	_engaged = true
	FlightLog.log("winch raising %d pieces, %.1f kg, pivot at x %.2f z %.2f" % [_asm.size(), mass_of(_pieces()), _pivot.x, _pivot.z])
	return true

func _pieces() -> Array:
	var out: Array = []
	for e in _asm:
		if is_instance_valid(e["piece"]):
			out.append(e["piece"])
	return out

func _hold_pieces() -> void:
	for e in _asm:
		var p: Grabbable = e["piece"]
		if not e.has("gravity"):
			e["gravity"] = p._saved_gravity_scale if p.is_held() else p.gravity_scale
		p._saved_gravity_scale = 0.0       # (an idle Grabbable puts its gravity back every frame otherwise)
		p.gravity_scale = 0.0
		p.can_sleep = false
		p.sleeping = false
		p.set_meta("winch_held", true)
		for f in _asm:
			var other: Grabbable = f["piece"]
			if other != p:
				p.add_collision_exception_with(other)     # nailed boards touch each other: do not let that shove the frame

func _return_piece(p: Grabbable, e: Dictionary) -> void:
	var g := float(e.get("gravity", 1.0))
	p._saved_gravity_scale = g
	p.gravity_scale = g if not p.is_held() else 0.0
	p.can_sleep = true
	p.remove_meta("winch_held")
	for f in _asm:
		var other: Grabbable = f["piece"]
		if is_instance_valid(other) and other != p:
			p.remove_collision_exception_with(other)

func _any_held() -> bool:
	for p in _pieces():
		if (p as Grabbable).is_held():
			return true
	return false

## The furthest any piece is from where the winch wants it (m).
func _lag() -> float:
	var worst := 0.0
	for e in _asm:
		var p: Grabbable = e["piece"]
		if is_instance_valid(p):
			worst = maxf(worst, p.global_position.distance_to(_target(e["xf"], angle_deg).origin))
	return worst

func _drive(dt: float) -> void:
	for e in _asm:
		var p: Grabbable = e["piece"]
		if not is_instance_valid(p) or p.is_held():
			continue
		var t := _target(e["xf"], angle_deg)
		p.linear_velocity = ((t.origin - p.global_position) / maxf(dt, 0.001)).limit_length(4.0)
		var q_err := t.basis.get_rotation_quaternion() * p.global_basis.get_rotation_quaternion().inverse()
		if q_err.w < 0.0:
			q_err = -q_err
		var ang := 2.0 * acos(clampf(q_err.w, -1.0, 1.0))
		var axis := Vector3(q_err.x, q_err.y, q_err.z)
		p.angular_velocity = axis.normalized() * minf(ang / maxf(dt, 0.001), 3.0) if axis.length() > 0.0001 else Vector3.ZERO

## Vertical: the pieces standing on the ground (the sole plate and the stud feet) are fixed where they stand, like a frame
## fixed to the floor plate; the rest of the frame is let go and stands on its joints. Pinned corners and no brace
## means it leans over until a diagonal brace (or sheathing) is nailed on.
func _lock() -> void:
	var foot := 0
	for e in _asm:
		var p: Grabbable = e["piece"]
		if is_instance_valid(p):
			p.global_transform = _target(e["xf"], 90.0)
			p.linear_velocity = Vector3.ZERO
			p.angular_velocity = Vector3.ZERO
	for e in _asm:
		var p: Grabbable = e["piece"]
		if not is_instance_valid(p):
			continue
		var low := INF
		for v in Cutter.solid_of(p).vertices():
			low = minf(low, (p.global_transform * v).y)
		_return_piece(p, e)
		if low < _pivot.y + FOOT_HEIGHT:
			p.anchor_here()
			foot += 1
	_engaged = false
	holding = false
	raised = true
	angle_deg = 90.0
	last_status = "Frame standing. Unbraced it leans: nail a diagonal brace on" if foot > 0 else "Frame up"
	FlightLog.log("winch let go of the frame: %d of %d pieces fixed at the foot" % [foot, _asm.size()])
	Sfx.play_at(&"clunk", _pivot, 0.9, 0.7)

## Puts the frame back under physics where it is (lowered fully, or the hook came off).
func _release_all() -> void:
	FlightLog.log("winch released the frame at %d degrees" % roundi(angle_deg))
	for e in _asm:
		var p: Grabbable = e["piece"]
		if is_instance_valid(p):
			_return_piece(p, e)
	_asm.clear()
	_engaged = false
	holding = false
	raised = false
	angle_deg = 0.0

func is_engaged() -> bool:
	return _engaged

func _update_cable() -> void:
	if hook == null or not is_instance_valid(hook):
		_cable.visible = false
		return
	var a := cable_origin()
	var b: Vector3 = hook.to_global(WinchHook.EYE)
	var d := b - a
	var len := d.length()
	if len < 0.02:
		_cable.visible = false
		return
	_cable.visible = true
	var y := d / len
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	_cable.global_transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	_cable.scale = Vector3(1, len, 1)
