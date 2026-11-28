class_name Hammer
extends Grabbable
## Claw hammer. Local frame: grip at the origin, handle along +Y, striking face toward -Z, claw toward +Z.
## Swing it face-first at a nail head to drive it; hold the trigger with the claw on a nail head and lever
## it away to pull the nail. Visual: CC0 claw hammer from "Low Poly Tools" (Squareish Design), 1.6x.

const FACE_LOCAL := Vector3(0, 0.195, -0.09)
const CLAW_LOCAL := Vector3(0, 0.17, 0.10)
const REACH := 0.03
const COOLDOWN := 0.1
const MIN_SWING := 0.8

var last_status := ""
var _prev_face := Vector3.ZERO
var _prev_valid := false
var _cooldown := 0.0
var _claw_target: Embedded
var _last_claw := Vector3.ZERO

func _init() -> void:
	super._init()
	mass = 0.45
	impact_kind = &"tool"
	var model := ToolModels.load_model("res://assets/models/low_poly_tools/hammer05.gltf",
		Vector3.ZERO, Vector3(1.6, 1.6, 1.6), Vector3(0, -0.045, 0))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.03, 0.2, 0.03), Vector3(0, 0.05, 0), ToolModels.material(Color(0.5, 0.33, 0.2)))
		ToolModels.box(self, Vector3(0.04, 0.05, 0.19), Vector3(0, 0.195, 0), ToolModels.material(Color(0.6, 0.62, 0.65), 0.9, 0.4))
	ToolModels.collider_box(self, Vector3(0.04, 0.16, 0.04), Vector3(0, 0.0, 0))
	ToolModels.collider_box(self, Vector3(0.05, 0.065, 0.19), Vector3(0, 0.195, 0.005))

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_cooldown = maxf(_cooldown - dt, 0.0)
	var face := to_global(FACE_LOCAL)
	var vel := (face - _prev_face) / maxf(dt, 0.001) if _prev_valid else Vector3.ZERO
	_prev_face = face
	_prev_valid = true
	if not is_held():
		claw_step(false, to_global(CLAW_LOCAL))
		return
	var hand := holders[0]
	var face_dir := -global_basis.z
	if _cooldown <= 0.0 and vel.length() > MIN_SWING and vel.dot(face_dir) > 0.4 * vel.length():
		var r := strike_at(face, vel)
		if r["hit"]:
			_cooldown = COOLDOWN
			Sfx.play_at(&"clack", face, 0.7 + 0.3 * clampf(vel.length() / 6.0, 0.0, 1.0))
			Sfx.play_at(&"tink", face, 0.35, randf_range(0.9, 1.15))
			if hand.has_method("pulse"):
				hand.pulse(clampf(0.25 + float(r["advance_mm"]) * 0.05, 0.0, 1.0), 0.06)
	var pulling: bool = hand.has_method("trigger_value") and hand.trigger_value() > 0.6
	claw_step(pulling, to_global(CLAW_LOCAL))

## One blow with the face at `face_pos` moving at `face_vel`. Returns {hit, advance_mm, bend_deg, depth_mm, record}.
func strike_at(face_pos: Vector3, face_vel: Vector3) -> Dictionary:
	var none := {"hit": false}
	var rec := _nearest_embedded_nail(face_pos)
	if rec != null:
		return _apply(rec, face_vel)
	var loose := _nearest_loose_nail(face_pos)
	if loose == null:
		return none
	var axis := loose.axis_world()
	var found := FastenerDriver.find_host(loose.tip_world(), axis, get_tree())
	if found.is_empty():
		return none
	var host: Grabbable = found["host"]
	var axis_local := (host.global_basis.transposed() * axis).normalized()
	if FastenerDriver.angle_to_surface(axis_local, found["normal_local"]) > 40.0:
		return none   # the nail skids off the surface instead of biting
	var speed := face_vel.length()
	if speed < 0.001:
		return none
	var along := face_vel.dot(axis)
	var angle := rad_to_deg(acos(clampf(along / speed, -1.0, 1.0)))
	if along <= 0.0 or Driving.nail_advance_mm(speed, angle, FastenerDriver.resistance_of(host), float(loose.spec["length_mm"]), 0.0)["advance_mm"] <= 0.0:
		return none   # too soft a tap: the loose nail just sits there
	var embedded := Embedded.create(loose.spec, host, found["entry_local"], axis_local)
	loose.get_parent().remove_child(loose)
	loose.free()
	return _apply(embedded, face_vel)

func _apply(rec: Embedded, vel: Vector3) -> Dictionary:
	var none := {"hit": false}
	if rec.kind() != "nail" or not is_instance_valid(rec.host):
		return none
	var axis := rec.axis_world()
	var speed := vel.length()
	var along := vel.dot(axis)
	if speed < 0.001 or along <= 0.0:
		return none
	var angle := rad_to_deg(acos(clampf(along / speed, -1.0, 1.0)))
	var r := Driving.nail_advance_mm(speed, angle, FastenerDriver.resistance_of(rec.host), float(rec.spec["length_mm"]), rec.depth_mm, rec.bent_deg)
	if r["advance_mm"] <= 0.0 and r["bend_deg"] <= 0.0:
		return none
	rec.depth_mm += r["advance_mm"]
	rec.bent_deg += r["bend_deg"]
	rec.update_visual()
	if StructureManager.instance != null:
		StructureManager.instance.update_fastener(rec)
	last_status = "Bent nail - pull it with the claw" if rec.bent_deg >= Driving.STUCK_BEND_DEG else ""
	return {"hit": true, "advance_mm": r["advance_mm"], "bend_deg": r["bend_deg"], "depth_mm": rec.depth_mm, "record": rec}

func _nearest_embedded_nail(p: Vector3) -> Embedded:
	var best: Embedded = null
	var best_d := REACH
	for rec in Embedded.registry:
		if not is_instance_valid(rec.host) or rec.kind() != "nail":
			continue
		var d := p.distance_to(rec.head_world())
		if d < best_d:
			best_d = d
			best = rec
	return best

func _nearest_loose_nail(p: Vector3) -> FastenerItem:
	var best: FastenerItem = null
	var best_d := REACH
	for n in get_tree().get_nodes_in_group("fasteners_loose"):
		var f := n as FastenerItem
		if f == null or not is_instance_valid(f) or f.spec["kind"] != "nail":
			continue
		var d := p.distance_to(f.head_world())
		if d < best_d:
			best_d = d
			best = f
	return best

## Claw work: with the trigger held and the claw at a nail head, pulling the claw away along the nail draws it out.
func claw_step(trigger_down: bool, claw_pos: Vector3) -> void:
	if not trigger_down:
		_claw_target = null
		return
	if _claw_target == null:
		var best_d := REACH
		for rec in Embedded.registry:
			if not is_instance_valid(rec.host) or rec.kind() != "nail":
				continue
			var d := claw_pos.distance_to(rec.head_world())
			if d < best_d:
				best_d = d
				_claw_target = rec
		_last_claw = claw_pos
		return
	var rec := _claw_target
	if not Embedded.registry.has(rec) or not is_instance_valid(rec.host):
		_claw_target = null
		return
	var out := -rec.axis_world()
	var delta := (claw_pos - _last_claw).dot(out)
	_last_claw = claw_pos
	if delta <= 0.0:
		return
	rec.depth_mm -= delta * 1000.0
	if rec.depth_mm <= 0.5:
		rec.pull_out(get_tree().root)
		_claw_target = null
		return
	rec.update_visual()
	if StructureManager.instance != null:
		StructureManager.instance.update_fastener(rec)
