class_name TableSaw
extends Grabbable
## A table saw with a rip fence. It stands on the floor (let go of it upright and it stays put). Touch the red switch
## at the front with a hand and pull the trigger to turn it on or off; B / Y with a hand by the fence moves the fence
## (25, 50, 75, 100, 150, 200, 300 mm from the blade). Lay a board on the table with its edge against the fence and push
## it straight through, from the front (+Z) to the back: the blade, which stands 75 mm up out of the table, rips it and the
## board parts when the whole length has gone past. Push it crooked, off the fence, and the blade pinches it and
## throws it back at you (KICKBACK). Keep it flat on the table; it will not cut timber thicker than 75 mm.
## Local frame: the blade plane is X = 0, the operator is at +Z, the table top is Y = TABLE_TOP.

const TABLE_TOP := 0.86
const TABLE_HALF := Vector2(0.38, 0.32)       # x, z half sizes of the table
const BLADE_R := 0.125
const BLADE_H := 0.075                        # how far the blade stands up above the table
const FENCES := [0.025, 0.05, 0.075, 0.1, 0.15, 0.2, 0.3]
const SWITCH_LOCAL := Vector3(-0.2, 0.62, 0.3)
const SWITCH_REACH := 0.12
const FENCE_REACH := 0.25
const MIN_SPIN := 0.9
const SPIN_UP_S := 0.9
const BIN := 0.01                             # the cut's progress is tracked in 1 cm steps along the board
const KERF_TOL := 0.006                       # the board may drift this far sideways before it is a new cut
const MAX_TWIST_DEG := 4.0
const KICK_SPEED := 7.0
const IDEAL_FEED := 0.25                      # m/s through 40 mm softwood
const WEAR_PER_M := 0.024

var spin := 0.0
var is_on := false
var fence_index := 3
var last_status := ""
var kickbacks := 0
var cuts := 0
var blade := BladeWear.new()
var _blade: Node3D
var _fence_vis: Node3D
var _fence_cs: CollisionShape3D
var _switch_vis: MeshInstance3D
var _label: Label3D
var _snd: AudioStreamPlayer3D
var _cut_snd: AudioStreamPlayer3D
var _dust: CPUParticles3D
var _trig_prev := false
var _rev_prev := false
var _still := 0.0

func _init() -> void:
	super._init()
	add_to_group("noisy")
	mass = 32.0
	smooth_hold = true
	impact_kind = &"tool"
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	var grey := ShapeKit.mat(Color(0.3, 0.32, 0.36), 0.4, 0.5)
	var steel := ShapeKit.steel()
	var green := ShapeKit.plastic(Color(0.1, 0.45, 0.35))
	var black := ShapeKit.rubber()
	# cabinet, cast table, and the throat plate round the blade
	ToolModels.box(self, Vector3(0.62, TABLE_TOP - 0.05, 0.52), Vector3(0, (TABLE_TOP - 0.05) * 0.5, 0), green)
	ToolModels.box(self, Vector3(TABLE_HALF.x * 2.0, 0.04, TABLE_HALF.y * 2.0), Vector3(0, TABLE_TOP - 0.02, 0), grey)
	ToolModels.box(self, Vector3(0.05, 0.002, 0.36), Vector3(0, TABLE_TOP + 0.001, 0.0), ShapeKit.rubber(Color(0.05, 0.05, 0.05)))      # the throat plate with the blade slot
	ToolModels.box(self, Vector3(0.7, 0.03, 0.04), Vector3(0, TABLE_TOP - 0.05, TABLE_HALF.y + 0.02), grey)             # front rail
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			ToolModels.box(self, Vector3(0.05, 0.05, 0.05), Vector3(sx * 0.3, 0.025, sz * 0.24), black)                  # feet
	ToolModels.collider_box(self, Vector3(0.62, TABLE_TOP - 0.05, 0.52), Vector3(0, (TABLE_TOP - 0.05) * 0.5, 0))
	ToolModels.collider_box(self, Vector3(TABLE_HALF.x * 2.0, 0.04, TABLE_HALF.y * 2.0), Vector3(0, TABLE_TOP - 0.02, 0))
	# the blade: a disc standing up through the slot; no collider (the blade is the cut, not an obstacle)
	_blade = Node3D.new()
	_blade.position = Vector3(0, TABLE_TOP + BLADE_H - BLADE_R, 0)
	add_child(_blade)
	ShapeKit.cylinder(_blade, BLADE_R, 0.0026, ShapeKit.AX, Vector3.ZERO, steel, -1.0, 36)
	for i in 14:
		var a := float(i) / 14.0 * TAU
		var tooth := ToolModels.box(_blade, Vector3(0.004, 0.012, 0.016), Vector3(0, cos(a) * (BLADE_R - 0.004), sin(a) * (BLADE_R - 0.004)), black)
		tooth.rotation.x = -a
	# the fence: a long bar along Z with a collider the boards slide against
	_fence_vis = Node3D.new()
	add_child(_fence_vis)
	ToolModels.box(_fence_vis, Vector3(0.05, 0.1, 0.9), Vector3(0.025, 0.05, 0.0), steel)
	ToolModels.box(_fence_vis, Vector3(0.012, 0.012, 0.9), Vector3(0.045, 0.106, 0.0), ShapeKit.plastic(Color(1.0, 0.45, 0.08)))
	_fence_cs = ToolModels.collider_box(self, Vector3(0.05, 0.1, 0.9), Vector3.ZERO)
	# the power switch: a red paddle at the front
	_switch_vis = ToolModels.box(self, Vector3(0.06, 0.04, 0.02), SWITCH_LOCAL, ShapeKit.plastic(Color(0.8, 0.1, 0.08)))
	_label = ToolModels.status_label(self, Vector3(0, TABLE_TOP + 0.35, 0.0))
	_dust = ToolModels.particles(self, Color(0.9, 0.78, 0.55), 40, 0.8, -2.0, 0.7, 0.006)
	_dust.direction = Vector3(0, 0.6, 0.8)
	_snd = Sfx.make_loop(self, &"circ")
	_cut_snd = Sfx.make_loop(self, &"saw")
	_apply_fence()

func fence_x() -> float:
	return FENCES[fence_index]

func cycle_fence() -> void:
	fence_index = (fence_index + 1) % FENCES.size()
	_apply_fence()

func set_fence(i: int) -> void:
	fence_index = clampi(i, 0, FENCES.size() - 1)
	_apply_fence()

func _apply_fence() -> void:
	var x := fence_x()
	_fence_vis.position = Vector3(x, TABLE_TOP, 0.0)
	_fence_cs.position = Vector3(x + 0.025, TABLE_TOP + 0.05, 0.0)

func set_power(on: bool) -> void:
	is_on = on

func blade_point() -> Vector3:
	return to_global(Vector3(0, TABLE_TOP, 0))

func switch_world() -> Vector3:
	return to_global(SWITCH_LOCAL)

func fence_world() -> Vector3:
	return to_global(Vector3(fence_x() + 0.025, TABLE_TOP + 0.05, 0.0))

# ---------------------------------------------------------------- the player's hands
func _hands() -> Array:
	return get_tree().get_nodes_in_group("hands")

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	var bmsg := blade.update(self, Vector3(0, TABLE_TOP + BLADE_H, 0.0), "circular", dt)
	if bmsg != "":
		last_status = bmsg
	# the switch and the fence adjuster
	var trig_any := false
	var rev_any := false
	for h in _hands():
		var n := h as Node3D
		if n == null or not is_instance_valid(n):
			continue
		if n.global_position.distance_to(switch_world()) <= SWITCH_REACH and n.has_method("trigger_value") and n.trigger_value() > 0.8:
			trig_any = true
		if n.global_position.distance_to(fence_world()) <= FENCE_REACH and n.has_method("reverse_pressed") and n.reverse_pressed():
			rev_any = true
	if trig_any and not _trig_prev:
		is_on = not is_on
		Sfx.play_at(&"click", switch_world(), 0.7, 0.8)
	_trig_prev = trig_any
	if rev_any and not _rev_prev and not cutting_now():
		cycle_fence()
	_rev_prev = rev_any
	spin = move_toward(spin, 1.0 if is_on else 0.0, dt / SPIN_UP_S)
	_blade.rotate_x(-spin * 90.0 * dt)
	_switch_vis.material_override = ShapeKit.plastic(Color(0.15, 0.7, 0.2) if is_on else Color(0.8, 0.1, 0.08))
	var cut_now := false
	if spin >= MIN_SPIN:
		cut_now = feed_step(dt)
	_dust.emitting = cut_now
	_dust.position = Vector3(0, TABLE_TOP + 0.01, 0.0)
	Sfx.drive(_cut_snd, cut_now, 0.35, 0.9)
	Sfx.drive(_snd, spin > 0.05, 0.3 + 0.5 * spin + (0.2 if cut_now else 0.0), 0.5 + 0.7 * spin)
	_label.visible = spin > 0.05 or _hand_near()
	_label.text = "Table saw %s   fence %d mm%s" % ["ON" if is_on else "off", roundi(fence_x() * 1000.0), ("\n" + last_status) if last_status != "" else ""]
	_settle_upright(dt)

func _hand_near() -> bool:
	for h in _hands():
		if (h as Node3D).global_position.distance_to(global_position + Vector3(0, TABLE_TOP, 0)) < 1.2:
			return true
	return false

## Left standing and upright for a moment, it stays where it is.
func _settle_upright(dt: float) -> void:
	if is_held() or anchored:
		_still = 0.0
		return
	if global_basis.y.y > 0.95 and linear_velocity.length() < 0.05 and angular_velocity.length() < 0.1:
		_still += dt
		if _still > 0.6:
			anchor_here()
	else:
		_still = 0.0

var _cutting_marker := 0

func cutting_now() -> bool:
	return _cutting_marker > 0

# ---------------------------------------------------------------- ripping
## Moves every board that the blade is in forward in its cut. Returns true while something is being cut.
func feed_step(dt: float) -> bool:
	var any := false
	last_status = ""
	for node in get_tree().get_nodes_in_group("cuttable"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree() or g.global_position.distance_to(global_position) > 2.5:
			continue
		if _feed_board(g, dt):
			any = true
	_cutting_marker = 1 if any else 0
	return any

func _feed_board(g: Grabbable, dt: float) -> bool:
	var n_w := global_basis.x.normalized()
	var p0 := blade_point()
	var inv := g.global_transform.affine_inverse()
	var n_l := (g.global_basis.transposed() * n_w).normalized()
	var d_l := n_l.dot(inv * p0)
	var solid := Cutter.solid_of(g)
	var sec := solid.section(n_l, d_l)
	if sec.size() < 3:
		if g.has_meta("ts_cover"):
			g.remove_meta("ts_cover")
		return false
	# the board has to be on the table and thin enough
	var low := INF
	var high := -INF
	for p in sec:
		var wy := (g.global_transform * p).y
		low = minf(low, wy)
		high = maxf(high, wy)
	if high < TABLE_TOP - 0.002 or low > TABLE_TOP + BLADE_H:
		return false
	if low > TABLE_TOP + 0.012:
		last_status = "Keep the board flat on the table"
		return false
	if high - TABLE_TOP > BLADE_H - 0.003:
		last_status = "Too thick for the blade (75 mm at most)"
		return false
	if int(g.get_meta("fastener_count", 0)) > 0:
		last_status = "Pull the nails and screws out first"
		return false
	# the line of the cut along the board: its longest edge in the plane
	var dir := Vector3.ZERO
	var best := 0.0
	for i in sec.size():
		var e := sec[(i + 1) % sec.size()] - sec[i]
		if e.length() > best:
			best = e.length()
			dir = e / maxf(e.length(), 0.0001)
	var lo := INF
	var hi := -INF
	var centre := Vector3.ZERO
	for p in sec:
		lo = minf(lo, p.dot(dir))
		hi = maxf(hi, p.dot(dir))
		centre += p
	centre /= float(sec.size())
	var bins := maxi(int(ceil((hi - lo) / BIN)), 1)
	var st: Dictionary = g.get_meta("ts_cover", {})
	if st.is_empty() or absf(float(st["d"]) - d_l) > KERF_TOL or absi(int(st["n"]) - bins) > 1:
		var fresh := PackedByteArray()
		fresh.resize(bins)
		st = {"d": d_l, "n": bins, "cover": fresh, "kerf": CutProgress.new(), "acc": 0.0, "t": 0.0}
	bins = mini(bins, int(st["n"]))
	var cover: PackedByteArray = st["cover"]
	var kerf: CutProgress = st["kerf"]
	var before := _count(cover)
	var s_c := centre.dot(dir)
	for k in bins:
		var s := lo + (float(k) + 0.5) * BIN
		var wp := g.to_global(centre + dir * (s - s_c))
		var q := to_local(wp)
		var dy := q.y - (TABLE_TOP + BLADE_H - BLADE_R)
		if q.y >= TABLE_TOP - 0.002 and dy * dy + q.z * q.z <= BLADE_R * BLADE_R:
			cover[k] = 1
	var after := _count(cover)
	st["cover"] = cover
	if after == 0:
		if g.has_meta("ts_cover"):
			g.remove_meta("ts_cover")
		return false
	g.set_meta("ts_cover", st)
	var fraction := float(after) / float(bins)
	var gained_m := float(after - before) * BIN
	st["acc"] = float(st["acc"]) + gained_m           # the feed is judged over a fifth of a second: bins arrive in 1 cm lumps
	st["t"] = float(st["t"]) + dt
	var feed := float(st["acc"]) / maxf(float(st["t"]), 0.001)
	if float(st["t"]) >= 0.2:
		if float(st["acc"]) > 0.0:
			kerf.note(float(st["acc"]), blade.sharpness(), feed / IDEAL_FEED, 0.0)
		st["acc"] = 0.0
		st["t"] = 0.0
	if gained_m > 0.0:
		blade.use(gained_m * WEAR_PER_M * ((high - low) / 0.04))
		for h in g.holders:
			if is_instance_valid(h) and h.has_method("pulse"):
				h.pulse(0.12 + 0.2 * clampf(feed / IDEAL_FEED, 0.0, 1.5), 0.03)
	# the long way of the board against the blade: a crooked push pinches
	var axis_w := _long_axis(g)
	var ang := rad_to_deg(acos(clampf(absf(axis_w.dot(global_basis.z)), 0.0, 1.0)))
	var rip := ang < 25.0
	if (rip and ang > MAX_TWIST_DEG or (not rip and absf(axis_w.dot(global_basis.x)) < 0.94)) and fraction > 0.03 and fraction < 0.95:
		_kickback(g)
		return false
	last_status = "Ripping %d%%" % roundi(fraction * 100.0)
	if fraction >= 0.985:
		var edge := CutQuality.edge_of(kerf)
		var pieces := Cutter.cut(g, n_w, p0, edge)
		if pieces.size() > 0:
			cuts += 1
			last_status = "Ripped. " + CutQuality.describe(edge)
			Sfx.play_at(&"snap", p0, 0.9)
		return false
	return true

func _count(a: PackedByteArray) -> int:
	var n := 0
	for v in a:
		n += int(v)
	return n

## The direction (world) of the piece's longest side.
func _long_axis(g: Grabbable) -> Vector3:
	var size := Beams.dims_of(g)
	var li := 0
	for i in 3:
		if size[i] > size[li]:
			li = i
	return (g.global_basis * [Vector3.RIGHT, Vector3.UP, Vector3.BACK][li]).normalized()

## The blade grabs a board pushed crooked: it is thrown back at the operator.
func _kickback(g: Grabbable) -> void:
	kickbacks += 1
	if g.has_meta("ts_cover"):
		g.remove_meta("ts_cover")
	var f := Safety.kickback_factor()
	for h in g.holders.duplicate():
		if is_instance_valid(h) and h.has_method("pulse"):
			h.pulse(1.0 * f, 0.25)
		g.release(h)
	g.sleeping = false
	g.linear_velocity = global_basis.z * KICK_SPEED * f + Vector3(0, 1.5, 0)
	g.angular_velocity = Vector3(0, 6.0, 0)
	last_status = "KICKBACK! Keep the board flat against the fence and push straight"
	FlightLog.log("table saw kickback")
	Sfx.play_at(&"clang", blade_point(), 0.9, 0.8)
	if Safety.instance != null:
		Safety.instance.say("Kickback! Keep the board against the fence and push it straight through")

## How loud it is right now, 0..1 (read by the safety system for hearing muffling).
func noise_now() -> float:
	return spin * (1.0 if cutting_now() else 0.8)
