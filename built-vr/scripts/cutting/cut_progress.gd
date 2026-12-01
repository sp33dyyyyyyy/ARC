class_name CutProgress
extends RefCounted
## One saw kerf in a piece, in the piece's local space: the plane being cut, how deep it has got,
## and how deep it has to go before the piece parts. Pure bookkeeping, no nodes.

const KERF_RATE := 0.012          # metres of depth per metre of stroke, divided by cutting resistance
const BACK_STROKE_FACTOR := 0.25  # a hand saw cuts on the push stroke; the pull barely cuts
const ALIGN_OK_DEG := 4.0
const ALIGN_BIND_DEG := 10.0
const BIND_FACTOR := 0.4
const OFFSET_TOL_M := 0.012
const RIP_FACTOR := 0.6
const KERF_WIDTH := 0.0025

var n: Vector3
var d: float
var dir: Vector3        # cutting direction (blade teeth direction), local space
var s0: float           # position of the entry point along dir
var extent: float       # total depth needed to cut through
var depth := 0.0
var binding := false
var through := true        # false when a circular saw is set too shallow to part the piece
var back_gap := 0.0        # uncut length behind where a travelling cut started
var lead_offset := NAN    # how far ahead of the cut the saw sat when it began (circular saw: keeps it from outrunning the cut)
var drawn_depth := -1.0   # depth last shown by the kerf preview mesh
var q_sum := 0.0          # cut quality so far, weighted by the depth cut (see CutQuality)
var q_w := 0.0
var burn_sum := 0.0
var pinched := false      # the offcut is hanging unsupported and has sagged onto the blade
var tear := false         # it will tear out the end of the cut
var on_line := false      # the kerf was snapped onto a pencil line
var support_ms := -100000 # when the supports under the wood were last looked at

static func create(solid: ConvexSolid, plane_n: Vector3, plane_d: float, cut_dir: Vector3, entry: Vector3) -> CutProgress:
	var k := CutProgress.new()
	k.n = plane_n.normalized()
	k.d = plane_d
	k.dir = cut_dir.normalized()
	k.s0 = entry.dot(k.dir)
	var far := -INF
	for v in cut_points(solid, k.n, k.d):
		far = maxf(far, v.dot(k.dir))
	k.extent = maxf(far - k.s0, 0.001)
	return k

## The points that bound where the cut plane goes through the solid. A cut at an angle crosses only part of a long
## board, so the length to cut (and how much lies behind where it began) must come from this crossing, not from
## the whole piece.
static func cut_points(solid: ConvexSolid, plane_n: Vector3, plane_d: float) -> PackedVector3Array:
	var section := solid.section(plane_n, plane_d)
	return section if section.size() >= 3 else solid.vertices()

## 0 = different kerf, 1 = same plane, well aligned, 2 = same plane but the blade is twisted (binding).
func matches(n_in: Vector3, d_in: float) -> int:
	var nn := n_in.normalized()
	var dotn := n.dot(nn)
	var angle := rad_to_deg(acos(clampf(absf(dotn), 0.0, 1.0)))
	var offset := absf(d - (1.0 if dotn >= 0.0 else -1.0) * d_in)
	if angle > ALIGN_BIND_DEG or offset > OFFSET_TOL_M:
		return 0
	return 1 if angle <= ALIGN_OK_DEG else 2

## Crosscuts (plane perpendicular to the grain) are full speed; rip cuts (plane along the grain) slower.
static func grain_factor(plane_n: Vector3, grain: Vector3) -> float:
	if grain.length() < 0.001:
		return 1.0
	var a := absf(plane_n.normalized().dot(grain.normalized()))
	return RIP_FACTOR + (1.0 - RIP_FACTOR) * a

## Adds depth for a stroke (positive = push, negative = pull). Returns the depth gained.
func advance(stroke_m: float, resistance: float, sharpness: float, alignment_deg: float, grain: float) -> float:
	binding = false
	if alignment_deg >= ALIGN_BIND_DEG or stroke_m == 0.0:
		return 0.0
	var factor := 1.0 if stroke_m > 0.0 else BACK_STROKE_FACTOR
	if alignment_deg > ALIGN_OK_DEG:
		factor *= BIND_FACTOR
		binding = true
	var gain := absf(stroke_m) * factor * KERF_RATE * sharpness * grain / maxf(resistance, 0.05)
	var before := depth
	depth = minf(depth + gain, extent)
	return depth - before

## Records how well the last bit of cut went: `sharpness` of the blade, `feed_ratio` (how fast it was pushed against
## how fast it can cut: 1 is right), and how many degrees the blade was twisted.
func note(gained: float, sharpness: float, feed_ratio: float, align_deg: float) -> void:
	if gained <= 0.0:
		return
	var q := pow(clampf(sharpness, 0.0, 1.0), 1.2)
	q *= 1.0 - 0.5 * clampf((feed_ratio - 1.2) / 1.0, 0.0, 1.0)
	q *= 1.0 - 0.6 * clampf((align_deg - ALIGN_OK_DEG) / 6.0, 0.0, 1.0)
	var b := (1.0 - clampf(sharpness, 0.0, 1.0)) * clampf(1.2 - feed_ratio, 0.0, 1.0)
	q_sum += q * gained
	burn_sum += b * gained
	q_w += gained

func quality() -> float:
	return q_sum / q_w if q_w > 0.0 else 1.0

func burn() -> float:
	return burn_sum / q_w if q_w > 0.0 else 0.0

func is_complete() -> bool:
	return depth >= extent - 0.0005
