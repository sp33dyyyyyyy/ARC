class_name CutQuality
extends RefCounted
## How good a cut is, and what supports the wood either side of it.
##
## Quality (0 ragged .. 1 clean) comes from the blade's sharpness, how fast the saw was pushed against how fast it
## can cut, and whether the blade was straight; a dull blade pushed slowly also burns the wood. The cut faces take on
## the look (burnt or fuzzy), the pieces are "ragged" until sanded (and bare hands get splinters from them), and a cut
## that ends with the offcut hanging unsupported tears out the end and may pinch the blade on the way.

const FAIR := 0.75
const RAGGED := 0.45
const PINCH_FROM := 0.7            # the offcut starts to sag onto the blade this far through the cut
const SUPPORT_REACH := 0.025       # something this close under the piece counts as holding it up
const OFFCUT_SHARE := 0.45         # a side shorter than this share of the board is "the offcut"

## What the finished cut tells the cutter: {quality, burn, tear}.
static func edge_of(kerf: CutProgress) -> Dictionary:
	var q := kerf.quality()
	var tear := kerf.tear
	if tear:
		q = minf(q, 0.55)
	return {"quality": q, "burn": kerf.burn(), "tear": tear}

## A word for the player.
static func describe(edge: Dictionary) -> String:
	var q := float(edge.get("quality", 1.0))
	if bool(edge.get("tear", false)):
		return "Torn end - support the offcut next time"
	if float(edge.get("burn", 0.0)) > 0.5:
		return "Burnt edge - the blade is dull"
	if q < RAGGED:
		return "Ragged cut - slow down, sharpen or swap the blade"
	if q < FAIR:
		return "Rough cut"
	return "Clean cut"

## The wood on each side of a kerf plane and whether something holds it up.
## Returns {offcut: +1 / -1 / 0 (neither side is a clear offcut), pos_supported, neg_supported, held}.
static func support_of(piece: Grabbable, kerf: CutProgress) -> Dictionary:
	var out := {"offcut": 0, "pos_supported": true, "neg_supported": true, "held": false}
	if not is_instance_valid(piece) or not piece.is_inside_tree():
		return out
	if piece.is_held():
		out["held"] = true
		return out
	var solid := Cutter.solid_of(piece)
	var lo := INF
	var hi := -INF
	for v in solid.vertices():
		var t: float = kerf.n.dot(v)
		lo = minf(lo, t)
		hi = maxf(hi, t)
	var pos_len := hi - kerf.d
	var neg_len := kerf.d - lo
	var total := maxf(pos_len + neg_len, 0.001)
	if pos_len / total < OFFCUT_SHARE:
		out["offcut"] = 1
	elif neg_len / total < OFFCUT_SHARE:
		out["offcut"] = -1
	# a side is held up if something is under it at any of several points along its length (the middle of the kerf)
	var mid_along := _across(kerf, kerf.dir * (kerf.s0 + kerf.extent * 0.5))
	out["pos_supported"] = _side_held_up(piece, solid, kerf, mid_along, 1.0, pos_len)
	out["neg_supported"] = _side_held_up(piece, solid, kerf, mid_along, -1.0, neg_len)
	return out

static func _side_held_up(piece: Grabbable, solid: ConvexSolid, kerf: CutProgress, mid_along: Vector3, sign: float, length: float) -> bool:
	for f in [0.1, 0.3, 0.5, 0.7, 0.9]:
		var p: Vector3 = kerf.n * (kerf.d + sign * length * float(f)) + mid_along
		if _held_up(piece, solid, p):
			return true
	return false

static func _across(kerf: CutProgress, along: Vector3) -> Vector3:
	return along - kerf.n * kerf.n.dot(along)

## True when something is directly under the piece at local point `p` (nearest point of the piece to it).
static func _held_up(piece: Grabbable, solid: ConvexSolid, p: Vector3) -> bool:
	var probe := _inside_point(solid, p)
	var down_l := (piece.global_basis.transposed() * Vector3.DOWN).normalized()
	var to_bottom := solid.ray_exit(probe, down_l)
	var from := piece.to_global(probe + down_l * to_bottom)
	var space := piece.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from - Vector3.DOWN * 0.003, from + Vector3.DOWN * SUPPORT_REACH)
	q.exclude = [piece.get_rid()]
	q.collision_mask = 0xFFFFF
	return not space.intersect_ray(q).is_empty()

## The nearest point of the solid to `p` (so a point in the air beside a board is moved onto the board).
static func _inside_point(solid: ConvexSolid, p: Vector3) -> Vector3:
	if solid.contains(p):
		return p
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for v in solid.vertices():
		lo = lo.min(v)
		hi = hi.max(v)
	var c := p.clamp(lo + Vector3.ONE * 0.003, hi - Vector3.ONE * 0.003)
	return c if solid.contains(c) else (lo + hi) * 0.5

## True when the offcut side is hanging in the air while the rest of the board is held up: it will sag onto the blade.
static func pinching(sup: Dictionary) -> bool:
	if bool(sup.get("held", false)):
		return false
	var side: int = sup.get("offcut", 0)
	if side == 0:
		return false
	var offcut_ok: bool = sup["pos_supported"] if side > 0 else sup["neg_supported"]
	var board_ok: bool = sup["neg_supported"] if side > 0 else sup["pos_supported"]
	return board_ok and not offcut_ok

## Looks at what holds the wood up either side of the cut once it is well on (and again every so often): an offcut
## hanging in the air sags onto the blade (pinching) and tears the end off when it parts. Sets `pinched` and `tear`.
static func refresh(piece: Grabbable, kerf: CutProgress) -> void:
	if kerf.depth < PINCH_FROM * kerf.extent or Time.get_ticks_msec() - kerf.support_ms < 400:
		return
	kerf.support_ms = Time.get_ticks_msec()
	var sup := support_of(piece, kerf)
	kerf.pinched = pinching(sup)
	var side: int = sup["offcut"]
	kerf.tear = side != 0 and not bool(sup["held"]) and not (sup["pos_supported"] if side > 0 else sup["neg_supported"])

## A puff of splinters where a cut tore out.
static func tear_burst(at: Vector3, tree: SceneTree) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 24
	p.lifetime = 0.7
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 80.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, -6.0, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.004)
	var m := ToolModels.material(Color(0.86, 0.7, 0.45))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	p.mesh = q
	tree.root.add_child(p)
	p.global_position = at
	p.emitting = true
	tree.create_timer(1.2).timeout.connect(p.queue_free)
