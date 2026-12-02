class_name BoardFlex
extends Node
## A long board or sheet that bends while you carry it and springs back when you let go. It lives as a child of the piece
## and only runs while the piece is held or still vibrating.
##
## How: the board is a beam held at your hands (one hand grips it rigidly, two hands hold it at two points). Gravity and
## the board's own acceleration (swinging it, starting and stopping, the hand's turn) load it along its length; the
## deflection shape for a uniform load and for a load that grows along the board comes from a small finite-difference
## beam solve for the actual grip positions. Each load is passed through a damped spring at the board's own bending
## frequency, so the bend follows with a little lag, overshoots and rings down: that is the springback.
## The bend is drawn by bending the mesh, EXAGGERATION times the true amount (real timber is much stiffer than a
## headset can show), and is limited so the real bending stress never goes past what the wood can take.
## The collision shape stays straight.

const EXAGGERATION := 1.0           # the true amount: boards are as stiff as the timber is (the bend you see is the bend there would be)
const N := 20                      # segments along the board for the beam solve
const ZETA_FREE := 0.02            # a board in the air: timber barely damps itself (a clean ring)
const ZETA_RESTING := 0.6          # a board lying on something: the supports soak the ring up at once
const ZETA := 0.12                 # damping of ringing (timber rings down in about a second)
const MIN_LONG := 0.9              # shorter pieces are too stiff to see
const MIN_OMEGA := 8.0
const MAX_OMEGA := 140.0            # real timber rings far too fast to see (tens of Hz); this is about 8 Hz
const SAFE_STRESS := 0.8           # fraction of the bending strength the visible bend is held to
const MAX_SLOPE := 30.0            # the bend never exceeds length / this (8 cm on a 2.4 m board)
const REST_M := 0.0004
const G := 9.81
const SUBDIVISIONS := 20

var piece: Grabbable
var strain := 0.0                  # 0..1 of the allowed bending (what the controller buzzes about)

var _mi: MeshInstance3D
var _src: BoxMesh
var _size := Vector3.ONE
var _li := 2
var _t := [0, 1]                   # the two transverse axes
var _length := 1.0
var _rho_a := 1.0                  # kg per metre
var _ei := [1.0, 1.0]              # bending stiffness E*I for a bend along each transverse axis
var _half := [0.01, 0.01]          # half the section depth along each transverse axis
var _e_pa := 8.0e9
var _fb_pa := 16.0e6
var _phi_c := PackedFloat64Array()
var _phi_l := PackedFloat64Array()
var _grip_key := ""
var _omega := 30.0
var _c := [0.0, 0.0]               # uniform-load state per transverse axis (an acceleration, m/s^2)
var _cv := [0.0, 0.0]
var _d := [0.0, 0.0]               # load-ramp state (m/s^2 per metre from the middle)
var _dv := [0.0, 0.0]
var _prev_v := Vector3.ZERO
var _prev_w := Vector3.ZERO
var _a_f := Vector3.ZERO
var _alpha_f := Vector3.ZERO
var _y: Array = [PackedFloat64Array(), PackedFloat64Array()]
var _drawn: Array = [PackedFloat64Array(), PackedFloat64Array()]
var _rest_time := 0.0
var _buzz_cool := 0.0
var _arrays: Array
var _bent := false

# ---------------------------------------------------------------- setting up
## Whether this piece can flex: a long, plain wooden box that is not soft insulation.
static func eligible(g: Grabbable) -> bool:
	if g == null or not g.is_in_group("cuttable"):
		return false
	var material_id := String(g.get_meta("material_id", ""))
	if material_id in Beams.SOFT or material_id == "":
		return false
	var mi := Beams._mesh_of(g)
	if mi == null:
		return false
	if not (mi.mesh is BoxMesh or g.has_meta("sag_orig")):
		return false
	var size := Beams.dims_of(g)
	if maxf(size.x, maxf(size.y, size.z)) < MIN_LONG:
		return false
	var m := MaterialDB.get_material(material_id)
	return float(m.get("stiffness_mpa", 0.0)) > 0.0 and float(m.get("bending_strength_mpa", 0.0)) > 0.0

## Gives the piece a flexer (once) and wakes it. Returns it, or null for a piece that does not flex.
static func attach(g: Grabbable) -> BoardFlex:
	var existing := g.get_node_or_null("BoardFlex") as BoardFlex
	if existing != null:
		existing.wake()
		return existing
	if not eligible(g):
		return null
	var f := BoardFlex.new()
	f.name = "BoardFlex"
	f.piece = g
	g.add_child(f)
	f.wake()
	return f

static func of(g: Grabbable) -> BoardFlex:
	return g.get_node_or_null("BoardFlex") as BoardFlex

## A knock to a piece that is not held (it hit something): sets it ringing.
static func kick(g: Grabbable, dv: Vector3) -> void:
	var f := of(g)
	if f == null:
		f = attach(g)
	if f != null:
		f.ring(dv)

func _ready() -> void:
	if piece == null:
		piece = get_parent() as Grabbable
	_setup()
	set_physics_process(false)

func _setup() -> void:
	_mi = Beams._mesh_of(piece)
	if piece.has_meta("sag_orig"):
		_src = piece.get_meta("sag_orig") as BoxMesh
	else:
		_src = _mi.mesh as BoxMesh
	_size = _src.size
	_li = 0
	for i in 3:
		if _size[i] > _size[_li]:
			_li = i
	_t = []
	for i in 3:
		if i != _li:
			_t.append(i)
	_length = _size[_li]
	var material_id := String(piece.get_meta("material_id", ""))
	var m := MaterialDB.get_material(material_id)
	_e_pa = float(m.get("stiffness_mpa", 8000.0)) * 1.0e6
	_fb_pa = float(m.get("bending_strength_mpa", 16.0)) * 1.0e6
	_rho_a = piece.mass / _length
	for k in 2:
		var depth: float = _size[_t[k]]
		var width: float = _size[_t[1 - k]]
		_ei[k] = _e_pa * width * pow(depth, 3.0) / 12.0
		_half[k] = depth * 0.5
	# the bending frequency from the self-weight sag of a simply supported span (clamped to something the frame rate can show)
	var sag := 5.0 * _rho_a * G * pow(_length, 4.0) / (384.0 * minf(_ei[0], _ei[1]))
	_omega = clampf(sqrt(G / maxf(sag, 1.0e-5)), MIN_OMEGA, MAX_OMEGA)
	for k in 2:
		_y[k] = PackedFloat64Array()
		_y[k].resize(N + 1)
		_drawn[k] = PackedFloat64Array()
		_drawn[k].resize(N + 1)

func wake() -> void:
	if _src == null:
		_setup()
	# take the mesh over from the resting-sag code
	if piece.has_meta("sag_orig"):
		_mi.mesh = piece.get_meta("sag_orig")
		piece.remove_meta("sag_orig")
		piece.remove_meta("sag_arrays")
		piece.remove_meta("sag_long_len")
		piece.set_meta("sag", 0.0)
	_prev_v = piece.linear_velocity
	_prev_w = piece.angular_velocity
	_rest_time = 0.0
	set_physics_process(true)

## Sets the board ringing from a change of velocity `dv` (m/s).
func ring(dv: Vector3) -> void:
	var gain := 0.5 * _omega * _omega
	for k in 2:
		var e: Vector3 = (piece.global_basis * _axis(_t[k])).normalized()
		_cv[k] += gain * dv.dot(e)
	wake()

# ---------------------------------------------------------------- the beam solve
## Shapes of a beam of unit stiffness and unit mass per length under a unit uniform load and under a load that grows
## linearly from the middle, for `supports` = [{s: metres along the beam, clamped: bool}]. Returns [uniform, ramp] (n+1 values each).
static func solve_shapes(length: float, supports: Array, n := N) -> Array:
	var h := length / float(n)
	var size := n + 1
	var k := []
	for i in size:
		var row := PackedFloat64Array()
		row.resize(size)
		k.append(row)
	for i in range(1, n):          # bending energy: (w[i-1] - 2 w[i] + w[i+1])^2 / h^3
		var idx := [i - 1, i, i + 1]
		var co := [1.0, -2.0, 1.0]
		for a in 3:
			for b in 3:
				k[idx[a]][idx[b]] += co[a] * co[b] / (h * h * h)
	var big := 0.0
	for i in size:
		big = maxf(big, k[i][i])
	var penalty := big * 1.0e8
	for s in supports:
		var j := clampi(roundi(float(s["s"]) / h), 0, n)
		k[j][j] += penalty
		if bool(s.get("clamped", false)):
			# a grip holds the slope as well as the position. At the end of the board that is a mirror ghost node past the
			# end (its bending energy joins the rest); inside it is a penalty on the slope across the gripped node.
			if j == 0 or j == n:
				var near := 1 if j == 0 else n - 1
				var ends := [j, near]
				var cf := [-2.0, 2.0]
				for a in 2:
					for b in 2:
						k[ends[a]][ends[b]] += cf[a] * cf[b] / (h * h * h)
			else:
				var idx := [j - 1, j + 1]
				var co := [-0.5 / h, 0.5 / h]
				for a in 2:
					for b in 2:
						k[idx[a]][idx[b]] += penalty * co[a] * co[b]
	var fc := PackedFloat64Array()
	var fl := PackedFloat64Array()
	fc.resize(size)
	fl.resize(size)
	for i in size:
		var w := h * (0.5 if (i == 0 or i == n) else 1.0)
		fc[i] = w
		fl[i] = w * (float(i) * h - length * 0.5)
	return [_gauss(k, fc, size), _gauss(k, fl, size)]

static func _gauss(k: Array, f: PackedFloat64Array, size: int) -> PackedFloat64Array:
	var a := []
	for i in size:
		var row := PackedFloat64Array((k[i] as PackedFloat64Array))
		row.append(f[i])
		a.append(row)
	for col in size:
		var piv := col
		for r in range(col + 1, size):
			if absf(a[r][col]) > absf(a[piv][col]):
				piv = r
		if piv != col:
			var tmp = a[col]
			a[col] = a[piv]
			a[piv] = tmp
		var d: float = a[col][col]
		if absf(d) < 1.0e-30:
			continue
		for r in range(col + 1, size):
			var fct: float = a[r][col] / d
			if fct == 0.0:
				continue
			for cc in range(col, size + 1):
				a[r][cc] -= fct * a[col][cc]
	var w := PackedFloat64Array()
	w.resize(size)
	for i in range(size - 1, -1, -1):
		var s: float = a[i][size]
		for cc in range(i + 1, size):
			s -= a[i][cc] * w[cc]
		w[i] = s / a[i][i] if absf(a[i][i]) > 1.0e-30 else 0.0
	return w

static func _axis(i: int) -> Vector3:
	return [Vector3.RIGHT, Vector3.UP, Vector3.BACK][i]

func _grips() -> Array:
	var out: Array = []
	var clamped := piece.holders.size() == 1
	for h in piece.holders:
		var off: Transform3D = piece._grip_offsets.get(h, Transform3D.IDENTITY)
		var local := off.affine_inverse().origin
		out.append({"s": clampf(local[_li] + _length * 0.5, 0.0, _length), "clamped": clamped})
	return out

func _refresh_shapes() -> void:
	var grips := _grips()
	if grips.is_empty():
		return
	var key := ""
	for g in grips:
		key += "%d:%d|" % [roundi(float(g["s"]) * 50.0), int(bool(g["clamped"]))]
	if key == _grip_key and _phi_c.size() == N + 1:
		return
	_grip_key = key
	var shapes := solve_shapes(_length, grips)
	_phi_c = shapes[0]
	_phi_l = shapes[1]

# ---------------------------------------------------------------- each frame
func _physics_process(dt: float) -> void:
	if piece == null or not is_instance_valid(piece) or not piece.is_inside_tree():
		return
	var held := not piece.holders.is_empty()
	var v := piece.linear_velocity
	var w := piece.angular_velocity
	var inv := 1.0 / maxf(dt, 0.001)
	_a_f = _a_f.lerp((v - _prev_v) * inv, 0.6)
	_alpha_f = _alpha_f.lerp((w - _prev_w) * inv, 0.6)
	_prev_v = v
	_prev_w = w
	var a0 := [0.0, 0.0]
	var a1 := [0.0, 0.0]
	if held:
		_refresh_shapes()
		var g_eff := Vector3(0, -G, 0) - _a_f
		var e_l := (piece.global_basis * _axis(_li)).normalized()
		for k in 2:
			var e := (piece.global_basis * _axis(_t[k])).normalized()
			a0[k] = g_eff.dot(e)
			a1[k] = -(_alpha_f.cross(e_l).dot(e) + w.dot(e_l) * w.dot(e))
	if _phi_c.size() != N + 1:
		# never held: a knocked board rings in its free-free mode, which looks like a beam pinned at 22% and 78% of its length
		var shapes := solve_shapes(_length, [{"s": 0.224 * _length, "clamped": false}, {"s": 0.776 * _length, "clamped": false}])
		_phi_c = shapes[0]
		_phi_l = shapes[1]
	# damped springs towards the loads, stepped in small pieces so any frame rate is stable
	var o2 := _omega * _omega
	var zeta := ZETA if held else (ZETA_RESTING if not piece.support_bodies.is_empty() else ZETA_FREE)
	var steps := clampi(ceili(_omega * dt / 0.4), 1, 12)
	var h := dt / float(steps)
	for step in steps:
		for k in 2:
			_cv[k] += h * (o2 * (a0[k] - _c[k]) - 2.0 * zeta * _omega * _cv[k])
			_c[k] += h * _cv[k]
			_dv[k] += h * (o2 * (a1[k] - _d[k]) - 2.0 * zeta * _omega * _dv[k])
			_d[k] += h * _dv[k]
	# the bend, limited by what the wood can take
	var peak_strain := 0.0
	var h_step := _length / float(N)
	for k in 2:
		var scale: float = _rho_a / float(_ei[k])
		var y: PackedFloat64Array = _y[k]
		var kappa_max := 0.0
		for i in N + 1:
			y[i] = scale * (_c[k] * _phi_c[i] + _d[k] * _phi_l[i])
		for i in range(1, N):
			kappa_max = maxf(kappa_max, absf(y[i - 1] - 2.0 * y[i] + y[i + 1]) / (h_step * h_step))
		var stress_ratio: float = _e_pa * float(_half[k]) * kappa_max / (SAFE_STRESS * _fb_pa)
		var peak := 0.0
		for i in N + 1:
			peak = maxf(peak, absf(y[i]))
		var cap := _length / MAX_SLOPE / EXAGGERATION
		var limit := maxf(stress_ratio, peak / cap)
		peak_strain = maxf(peak_strain, limit)
		if limit > 1.0:
			for i in N + 1:
				y[i] /= limit
			_c[k] /= limit
			_cv[k] /= limit
			_d[k] /= limit
			_dv[k] /= limit
	strain = clampf(peak_strain, 0.0, 1.0)
	_draw()
	_feel(dt, held)
	# at rest again: put the plain box back and stop running
	var amp := 0.0
	for k in 2:
		for i in N + 1:
			amp = maxf(amp, absf(_y[k][i]))
	amp *= EXAGGERATION
	if not held and amp < REST_M and (absf(_cv[0]) + absf(_cv[1])) / _omega < 2.0:
		_rest_time += dt
		if _rest_time > 0.25:
			_restore()
	else:
		_rest_time = 0.0

func _draw() -> void:
	var diff := 0.0
	for k in 2:
		for i in N + 1:
			diff = maxf(diff, absf(_y[k][i] - _drawn[k][i]) * EXAGGERATION)
	if diff < 0.0003 and _bent:
		return
	if _arrays.is_empty():
		var bm := BoxMesh.new()
		bm.size = _size
		match _li:
			0:
				bm.subdivide_width = SUBDIVISIONS
			1:
				bm.subdivide_height = SUBDIVISIONS
			2:
				bm.subdivide_depth = SUBDIVISIONS
		_arrays = bm.get_mesh_arrays()
	var verts: PackedVector3Array = (_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	for idx in verts.size():
		var p := verts[idx]
		var s := clampf((p[_li] + _length * 0.5) / _length, 0.0, 1.0) * float(N)
		var i0 := mini(int(s), N - 1)
		var f := s - float(i0)
		for k in 2:
			var y: PackedFloat64Array = _y[k]
			p[_t[k]] += (y[i0] * (1.0 - f) + y[i0 + 1] * f) * EXAGGERATION
		verts[idx] = p
	var bent := _arrays.duplicate()
	bent[Mesh.ARRAY_VERTEX] = verts
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bent)
	_mi.mesh = am
	for k in 2:
		_drawn[k] = (_y[k] as PackedFloat64Array).duplicate()
	_bent = true
	piece.set_meta("flex_active", true)

func _restore() -> void:
	_mi.mesh = _src
	_bent = false
	piece.set_meta("flex_active", false)
	for k in 2:
		_c[k] = 0.0
		_cv[k] = 0.0
		_d[k] = 0.0
		_dv[k] = 0.0
		for i in N + 1:
			_y[k][i] = 0.0
			_drawn[k][i] = 0.0
	set_physics_process(false)

## The controller feels a board that is being bent hard: a creak and a buzz that grows towards the limit.
func _feel(dt: float, held: bool) -> void:
	_buzz_cool = maxf(_buzz_cool - dt, 0.0)
	if not held or strain < 0.5 or _buzz_cool > 0.0:
		return
	_buzz_cool = 0.12
	var amp := 0.1 + 0.5 * (strain - 0.5) * 2.0
	for h in piece.holders:
		if is_instance_valid(h) and h.has_method("pulse"):
			h.pulse(amp, 0.05)
	if strain > 0.85 and Time.get_ticks_msec() - int(piece.get_meta("creak_ms", 0)) > 1200:
		piece.set_meta("creak_ms", Time.get_ticks_msec())
		Sfx.play_at(&"creak", piece.global_position, 0.35 + 0.4 * strain, clampf(1.25 - 0.18 * _length, 0.6, 1.1) + randf_range(-0.05, 0.05))      # a longer board groans lower

## How far the middle of the board is out of line right now, in metres (what you would see).
func deflection_m() -> float:
	var peak := 0.0
	for k in 2:
		for i in N + 1:
			peak = maxf(peak, absf(_y[k][i]))
	return peak * EXAGGERATION

func is_bent() -> bool:
	return _bent

## The drawn bend at node `i` (0..N) along transverse axis `k` (0 or 1), metres, after exaggeration.
func bend_at(k: int, i: int) -> float:
	return _y[k][i] * EXAGGERATION
