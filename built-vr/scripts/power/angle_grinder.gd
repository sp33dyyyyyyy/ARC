class_name AngleGrinder
extends Grabbable
## 18 V angle grinder with a cutting disc. Spin it up and touch the disc to a nail or screw sticking out of the wood:
## sparks fly and it cuts the fastener off flush (the joint it made goes with it). The disc also throws sparks off
## anything steel (scaffold, the straight ladder). It is not for timber. Local frame: the disc is in the Y-Z plane at the front.

const DISC_CENTER := Vector3(0, -0.01, -0.12)
const DISC_R := 0.057
const DISC_HALF_T := 0.008
const PORT_LOCAL := Vector3(0, 0.0, 0.17)
const SPIN_UP_S := 0.4
const MIN_SPIN := 0.9
const CUT_TIME := 0.6     # seconds of contact to cut through a nail (screws take longer)

var battery := BatteryPort.new()
var spin := 0.0
var last_status := ""
var _disc: Node3D
var _label: Label3D
var _snd: AudioStreamPlayer3D
var _sparks: CPUParticles3D
var _contact: Dictionary = {}    # Embedded -> seconds in contact

func _init() -> void:
	super._init()
	add_to_group("noisy")
	mass = 2.0
	impact_kind = &"tool"
	var orange := ToolModels.material(Color(1.0, 0.48, 0.1), 0.1, 0.5)
	var black := ToolModels.material(Color(0.1, 0.1, 0.11), 0.1, 0.6)
	var steel := ToolModels.material(Color(0.6, 0.62, 0.66), 0.9, 0.35)
	ToolModels.box(self, Vector3(0.06, 0.06, 0.16), Vector3(0, 0.02, 0.06), orange)             # motor body
	ToolModels.box(self, Vector3(0.05, 0.05, 0.07), Vector3(0, 0.02, -0.06), black)             # gear head
	ToolModels.box(self, Vector3(0.012, 0.075, 0.1), Vector3(0.008, -0.005, -0.12), black)      # guard
	ToolModels.box(self, Vector3(0.04, 0.05, 0.08), Vector3(0, 0.02, 0.17), ToolModels.material(Color(1.0, 0.8, 0.1)))   # battery
	ToolModels.box(self, Vector3(0.025, 0.08, 0.025), Vector3(0.0, 0.0, 0.0), black)            # side handle post
	ToolModels.collider_box(self, Vector3(0.06, 0.06, 0.16), Vector3(0, 0.02, 0.06))
	ToolModels.collider_box(self, Vector3(0.05, 0.05, 0.07), Vector3(0, 0.02, -0.06))
	ToolModels.collider_box(self, Vector3(0.04, 0.05, 0.08), Vector3(0, 0.02, 0.17))
	_disc = Node3D.new()
	_disc.position = DISC_CENTER
	add_child(_disc)
	var cm := CylinderMesh.new()
	cm.top_radius = DISC_R
	cm.bottom_radius = DISC_R
	cm.height = 0.003
	var dm := MeshInstance3D.new()
	dm.mesh = cm
	dm.material_override = steel
	dm.rotation_degrees = Vector3(0, 0, 90)
	_disc.add_child(dm)
	for i in 4:
		var mark := ToolModels.box(_disc, Vector3(0.0035, 0.02, 0.012), Vector3.ZERO, ToolModels.material(Color(0.2, 0.2, 0.22)))
		var a := i * PI / 2.0
		mark.position = Vector3(0, cos(a) * 0.04, sin(a) * 0.04)
		mark.rotation.x = -a
	_sparks = ToolModels.particles(self, Color(1.0, 0.75, 0.25), 60, 3.5, -9.8, 0.45, 0.005)
	_label = ToolModels.status_label(self, Vector3(0, 0.16, 0.0))
	_snd = Sfx.make_loop(self, &"grind")

func disc_world() -> Vector3:
	return to_global(DISC_CENTER)

## Is this world point inside the disc (its face area, a little thicker than the steel)?
func touches_disc(p: Vector3) -> bool:
	var l := to_local(p) - DISC_CENTER
	return absf(l.x) <= DISC_HALF_T and Vector2(l.y, l.z).length() <= DISC_R + 0.004

## One step: cuts fasteners the disc is in. Returns the fasteners cut off this step.
func grind_step(dt: float) -> Array:
	var cut: Array = []
	_sparks.emitting = false
	if spin < MIN_SPIN:
		_contact.clear()
		return cut
	var hit := false
	for rec in Embedded.registry.duplicate():
		if not is_instance_valid(rec.host):
			continue
		var head: Vector3 = rec.head_world()
		var mid: Vector3 = (head + rec.tip_world()) * 0.5
		var touching := touches_disc(head) or touches_disc(mid)
		if not touching:
			_contact.erase(rec)
			continue
		hit = true
		_contact[rec] = float(_contact.get(rec, 0.0)) + dt
		_sparks.global_position = head
		_sparks.emitting = true
		var need := CUT_TIME * (1.0 if rec.kind() == "nail" else 1.8)
		if _contact[rec] >= need:
			rec.destroy()
			_contact.erase(rec)
			cut.append(rec)
			Sfx.play_at(&"tink", head, 0.9, randf_range(0.9, 1.2))
			last_status = "Cut off flush"
	if not hit and _touches_steel():
		_sparks.global_position = disc_world()
		_sparks.emitting = true
		last_status = "Sparks"
	return cut

func _touches_steel() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = DISC_R
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, disc_world())
	q.collision_mask = 0xFFFFF
	q.exclude = [get_rid()]
	for h in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var g := h["collider"] as Grabbable
		if g != null and g.impact_kind == &"metal":
			return true
	return false

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	var msg := battery.update(self, PORT_LOCAL, dt)
	var trigger := 0.0
	if is_held():
		var hand := holders[0]
		trigger = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
	var want := trigger > 0.3 and battery.has_power()
	spin = move_toward(spin, 1.0 if want else 0.0, dt / SPIN_UP_S)
	if want:
		battery.drain(dt, trigger)
	_disc.rotate_x(spin * 90.0 * dt)
	last_status = ""
	var cut := grind_step(dt)
	if _sparks.emitting:
		Safety.spark_burst(_sparks.global_position, 2.5 * dt)    # bright sparks near your face dazzle you (goggles stop it)
	if cut.size() > 0 and is_held() and holders[0].has_method("pulse"):
		holders[0].pulse(0.8, 0.1)
	Sfx.drive(_snd, spin > 0.05, 0.3 + 0.4 * spin + (0.25 if _sparks.emitting else 0.0), 0.6 + 0.6 * spin)
	_label.visible = is_held()
	var shown := msg if msg != "" else last_status
	_label.text = "18 V  %d%%%s" % [battery.percent(), ("\n" + shown) if shown != "" else ""]

## How loud it is right now, 0..1 (read by the safety system for hearing muffling).
func noise_now() -> float:
	return spin * 0.9
