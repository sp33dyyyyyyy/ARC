class_name Rope
extends Grabbable
## A 3 m rope: twelve 25 cm segments joined end to end with pin joints, so it hangs, drapes and takes a load. This
## object is the first segment (it carries the rope's budget slot); the other eleven are added next to it in the
## world when it enters the scene and removed with it. Grab any segment. Hold an END of the rope and pull the
## trigger with it touching something to **tie** it there (a pin joint to that object, a small knot shows); pull the
## trigger again on a tied end to untie it. Use it to hang a weight from a scaffold, sling a load, or tie two
## things together.

const SEGMENTS := 12
const SEG_LEN := 0.25
const SEG_R := 0.012
const SEG_MASS := 0.5          # 6 kg of thick rope: heavy links stretch far less under a load than light ones
const TIE_REACH := 0.12

var index := 0
var segments: Array = []        # all of them, in order, including this one when it is the head
var tie_joint: PinJoint3D
var tied_to: PhysicsBody3D
var _knot: MeshInstance3D
var _trig_prev := false
var _links: Array = []          # the pin joints between segments (owned by the head only)
var _is_head := true

func _init() -> void:
	super._init()
	mass = SEG_MASS
	linear_damp = 0.4
	angular_damp = 2.0
	impact_kind = &"soft"
	smooth_hold = false
	physics_material_override = _rope_material()
	add_to_group("rope_segments")
	_build_visual()

static var _phys_mat: PhysicsMaterial
static var _tex: ImageTexture

## Rope grips (it does not slide off a beam) and does not bounce.
static func _rope_material() -> PhysicsMaterial:
	if _phys_mat == null:
		_phys_mat = PhysicsMaterial.new()
		_phys_mat.friction = 0.95
		_phys_mat.bounce = 0.0
		_phys_mat.absorbent = true
	return _phys_mat

## Twisted three-strand look: diagonal bands of alternating light and dark fibre, wrapped round the segment.
static func _rope_texture() -> ImageTexture:
	if _tex == null:
		var img := Image.create(32, 64, false, Image.FORMAT_RGB8)
		for y in 64:
			for x in 32:
				var u := fmod(float(x) / 32.0 * 3.0 + float(y) / 64.0 * 1.0, 1.0)      # three strands, one twist per 64 px
				var band := 0.5 + 0.5 * sin(u * TAU)
				var fibre := 0.92 + 0.08 * sin(float(y) * 1.9 + float(x) * 0.7)
				var c := Color(0.52, 0.4, 0.24).lerp(Color(0.86, 0.74, 0.5), band) * fibre
				img.set_pixel(x, y, Color(c.r, c.g, c.b))
		_tex = ImageTexture.create_from_image(img)
	return _tex

func _build_visual() -> void:
	var m := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = SEG_R
	cm.height = SEG_LEN + SEG_R * 0.5
	m.mesh = cm
	var rm := StandardMaterial3D.new()
	rm.albedo_texture = _rope_texture()
	rm.uv1_scale = Vector3(1.0, 2.0, 1.0)
	rm.roughness = 1.0
	m.material_override = rm
	m.rotation_degrees = Vector3(0, 0, 90)       # the capsule's length along local X
	add_child(m)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = SEG_R
	cap.height = SEG_LEN + SEG_R * 0.5
	cs.shape = cap
	cs.rotation_degrees = Vector3(0, 0, 90)
	add_child(cs)

func _ready() -> void:
	super._ready()
	if _is_head and segments.is_empty() and not freeze and process_mode != Node.PROCESS_MODE_DISABLED:     # (not in the catalogue preview)
		call_deferred("_grow")

## Creates the rest of the rope in the world beside this segment (laid along +X from here).
func _grow() -> void:
	if not is_inside_tree() or not segments.is_empty():
		return
	segments = [self]
	var parent := get_parent()
	var origin := global_transform
	for i in range(1, SEGMENTS):
		var s := Rope.new()
		s._is_head = false
		s.index = i
		s.head_rope = self
		parent.add_child(s)
		s.global_transform = Transform3D(origin.basis, origin.origin + origin.basis.x * SEG_LEN * i)
		segments.append(s)
	for i in range(SEGMENTS - 1):
		var j := PinJoint3D.new()
		parent.add_child(j)
		j.global_position = origin.origin + origin.basis.x * (SEG_LEN * (i + 0.5))
		j.node_a = j.get_path_to(segments[i])
		j.node_b = j.get_path_to(segments[i + 1])
		_links.append(j)
	for s in segments:
		(s as Rope).segments = segments
	tree_exiting.connect(_free_rest, CONNECT_ONE_SHOT)

var head_rope: Rope

func _free_rest() -> void:
	for j in _links:
		if is_instance_valid(j):
			j.queue_free()
	for s in segments:
		if is_instance_valid(s) and s != self:
			s.queue_free()
	for s in segments:
		if is_instance_valid(s) and (s as Rope).tie_joint != null:
			(s as Rope).untie()
	_links.clear()

func is_end() -> bool:
	return index == 0 or index == SEGMENTS - 1

## World position of the free tip of an end segment.
func tip_world() -> Vector3:
	return to_global(Vector3(-SEG_LEN * 0.5 if index == 0 else SEG_LEN * 0.5, 0, 0))

## Total length of the rope as laid out now (sum of gaps between segment centres plus half a segment each end).
func laid_length() -> float:
	var total := SEG_LEN
	for i in range(segments.size() - 1):
		total += (segments[i] as Node3D).global_position.distance_to((segments[i + 1] as Node3D).global_position)
	return total

## Ties this end to `body` at its tip. Returns true if a joint was made.
func tie_to(body: PhysicsBody3D) -> bool:
	if not is_end() or tie_joint != null or body == null or body == self or body is Rope:
		return false
	var j := PinJoint3D.new()
	get_parent().add_child(j)
	j.global_position = tip_world()
	j.node_a = j.get_path_to(self)
	j.node_b = j.get_path_to(body)
	tie_joint = j
	tied_to = body
	_knot = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.022
	sm.height = 0.044
	_knot.mesh = sm
	_knot.material_override = ToolModels.material(Color(0.6, 0.48, 0.28), 0.0, 1.0)
	_knot.position = Vector3(-SEG_LEN * 0.5 if index == 0 else SEG_LEN * 0.5, 0, 0)
	add_child(_knot)
	Sfx.play_at(&"clunk", tip_world(), 0.5, 1.6)
	return true

func untie() -> void:
	if tie_joint != null and is_instance_valid(tie_joint):
		tie_joint.queue_free()
	tie_joint = null
	tied_to = null
	if _knot != null and is_instance_valid(_knot):
		_knot.queue_free()
	_knot = null

func is_tied() -> bool:
	return tie_joint != null and is_instance_valid(tie_joint)

## The nearest thing at the tip that a rope can be tied to: another piece first, otherwise fixed scenery.
func find_tie_target() -> PhysicsBody3D:
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = TIE_REACH
	q.shape = sph
	q.transform = Transform3D(Basis.IDENTITY, tip_world())
	q.collision_mask = 0xFFFFF
	q.exclude = [get_rid()]
	var best_static: PhysicsBody3D = null
	for h in get_world_3d().direct_space_state.intersect_shape(q, 12):
		var c = h["collider"]
		if c is Rope:
			continue
		if c is Grabbable:
			return c
		if c is StaticBody3D and best_static == null:
			best_static = c
	return best_static

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if not is_end():
		return
	var pressed := false
	if is_held():
		var h := holders[0]
		pressed = h.has_method("trigger_value") and h.trigger_value() > 0.8
	if pressed and not _trig_prev:
		if is_tied():
			untie()
		else:
			var target := find_tie_target()
			if target != null:
				tie_to(target)
	_trig_prev = pressed
