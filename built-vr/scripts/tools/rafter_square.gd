class_name RafterSquare
extends Grabbable
## A speed (rafter) square. Lay it flat on a rafter with the FENCE (the long straight edge, local +Z) along the
## rafter's lower edge and its other leg (local +Y) pointing up across the board; the corner marks the spot. B / Y picks
## the roof pitch. Trigger:
##  - with the corner at the END of the board: draws the PLUMB CUT line across the board (the cut that sits against
##    the ridge board)
##  - anywhere else: draws the BIRDSMOUTH: the plumb line up from the corner to the notch, then the level seat line
##    back down to the edge, notch depth about a third of the board at most.
## Then cut along the pencil lines with the saw.

const PITCHES := [15.0, 20.0, 25.0, 30.0, 35.0, 40.0, 45.0]
const SEAT_MAX := 0.09          # the seat is no longer than a plate is wide
const NOTCH_MAX_FRACTION := 0.33
const END_REACH := 0.04
const FENCE_TOLERANCE := 0.1    # how far off the board's length the fence may lie (sin of the angle)

var pitch_index := 3
var last_status := ""
var marks_made := 0
var _label: Label3D
var _btn_prev := false
var _trig_prev := false

func _init() -> void:
	super._init()
	mass = 0.25
	impact_kind = &"metal"
	ToolLooks.rafter_square(self)
	ToolModels.collider_box(self, Vector3(0.006, 0.2, 0.2), Vector3(0, 0.1, 0.1))
	_label = ToolModels.label(self, Vector3(0.0021, 0.055, 0.075), Vector3(0, 90, 0), 0.00045, 40)
	_refresh_label()

func pitch_deg() -> float:
	return float(PITCHES[pitch_index])

func cycle_pitch() -> void:
	pitch_index = (pitch_index + 1) % PITCHES.size()
	_refresh_label()
	Sfx.play_at(&"click", global_position, 0.4, 1.2)

func _refresh_label() -> void:
	if _label != null:
		_label.text = "%d°  (%d/12)" % [roundi(pitch_deg()), roundi(tan(deg_to_rad(pitch_deg())) * 12.0)]

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if not is_held():
		_btn_prev = false
		_trig_prev = false
		return
	var h := holders[0]
	var btn: bool = h.has_method("reverse_pressed") and h.reverse_pressed()
	if btn and not _btn_prev:
		cycle_pitch()
	_btn_prev = btn
	var trig: bool = h.has_method("trigger_value") and h.trigger_value() > 0.6
	if trig and not _trig_prev:
		var r := mark()
		last_status = String(r["why"])
		if bool(r["ok"]) and h.has_method("pulse"):
			h.pulse(0.3, 0.05)
	_trig_prev = trig

## Where the square's corner and legs are in world space: [corner, fence direction, across direction].
func frame_world() -> Array:
	return [global_position, global_basis.z.normalized(), global_basis.y.normalized()]

## Draws the marks for the current pitch on the board the square lies on. Returns {ok, why, kind}.
func mark() -> Dictionary:
	var f := frame_world()
	var corner: Vector3 = f[0]
	var a: Vector3 = f[1]
	var b: Vector3 = f[2]
	var normal_w := global_basis.x.normalized()
	# the board under the square: a point just inside its face, beside the corner
	var board: Grabbable = null
	var inside_dir := 0.0
	for node in get_tree().get_nodes_in_group("cuttable"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree() or g.global_position.distance_to(corner) > 3.0:
			continue
		var solid := Cutter.solid_of(g)
		var inv := g.global_transform.affine_inverse()
		for s in [1.0, -1.0]:
			# the board's face may be a few millimetres under the square (resting) or up to 3.5 cm off it (hovering in a hand)
			for depth in [0.007, 0.02, 0.035]:
				var probe := corner + b * 0.02 - normal_w * float(s) * float(depth)
				if solid.contains(inv * probe):
					board = g
					inside_dir = float(s)
					break
			if board != null:
				break
		if board != null:
			break
	if board == null:
		return {"ok": false, "why": "Lay the square flat on a board", "kind": ""}
	var d := FramingSnap.dims(board)
	var L: int = d["L"]
	var ext: Vector3 = d["ext"]
	var long_w := FramingSnap.col(board.global_basis, L).normalized()
	if absf(long_w.dot(a)) < 1.0 - FENCE_TOLERANCE * FENCE_TOLERANCE * 0.5 and absf(long_w.cross(a).length()) > FENCE_TOLERANCE:
		return {"ok": false, "why": "Put the fence along the edge of the board", "kind": ""}
	var th := deg_to_rad(pitch_deg())
	var up_w := a * sin(th) + b * cos(th)                  # straight up, drawn in the square's plane
	var seat_w := a * cos(th) - b * sin(th)                # level
	var inv_b := board.global_transform.affine_inverse()
	var corner_l := inv_b * corner
	var end_gap: float = minf(absf(corner_l[L] - (d["c"] as Vector3)[L] - ext[L] * 0.5), absf(corner_l[L] - (d["c"] as Vector3)[L] + ext[L] * 0.5))
	var pts_w: Array = []
	var kind := ""
	var width := ext[d["W"]] if absf(b.dot(FramingSnap.col(board.global_basis, d["W"]))) >= absf(b.dot(FramingSnap.col(board.global_basis, d["T"]))) else ext[d["T"]]
	if end_gap < END_REACH:
		kind = "plumb"
		pts_w = [corner, corner + up_w * (width / cos(th))]
	else:
		kind = "birdsmouth"
		var depth := minf(width * NOTCH_MAX_FRACTION, SEAT_MAX * sin(th))
		var c_pt := corner + up_w * (depth / cos(th))
		var e_pt := c_pt + seat_w * (depth / sin(th))
		pts_w = [corner, c_pt, e_pt]
	var solid2 := Cutter.solid_of(board)
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for v in solid2.vertices():
		lo = lo.min(v)
		hi = hi.max(v)
	var first := true
	for pw in pts_w:
		var pl := inv_b * (pw as Vector3)
		pl = pl.clamp(lo - Vector3.ONE * 0.002, hi + Vector3.ONE * 0.002)
		pl = _onto_face(solid2, pl)
		Marks.add_point(board, pl, first)
		first = false
	Marks.rebuild(board)
	marks_made += 1
	Sfx.play_at(&"scrape", corner, 0.3, 1.7)
	return {"ok": true, "why": "Marked a %s at %d degrees" % ["plumb cut" if kind == "plumb" else "birdsmouth", roundi(pitch_deg())], "kind": kind, "points": pts_w, "board": board}

## Moves a point onto the nearest face of the board.
static func _onto_face(solid: ConvexSolid, p: Vector3) -> Vector3:
	var best := p
	var best_d := INF
	for f in solid.faces:
		var n := ConvexSolid._normal(f)
		var dist := n.dot(p - f[0])
		if absf(dist) < best_d:
			best_d = absf(dist)
			best = p - n * dist
	return best
