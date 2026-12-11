class_name RagdollPart
extends RigidBody3D
## One limb of an NPC ragdoll. Reports impacts (falls, walls, thrown objects)
## and weapon hits back to its NPC.

var npc: Node = null
var bone := ""
var region := ""
var _last_vel := Vector3.ZERO
var _cd := 0.0

func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	_cd -= delta
	if freeze:
		_last_vel = Vector3.ZERO
		return
	var dv := (_last_vel - linear_velocity).length()
	if dv > 5.5 and _cd <= 0.0 and is_instance_valid(npc):
		_cd = 0.2
		npc.on_ragdoll_impact(self, dv)
	_last_vel = linear_velocity

func _on_body_entered(body: Node) -> void:
	var sp := _last_vel.length()
	if sp > 4.0 and body.has_method("prop_hit") and not body.is_in_group("npc"):
		body.prop_hit(self, _last_vel, 0.5 * mass * sp * sp)

## A heavy object (prop, pendulum) struck this limb.
func external_hit(vel: Vector3, energy: float, from_pos: Vector3) -> void:
	if is_instance_valid(npc):
		npc.on_external_hit(bone, vel, energy, from_pos)

func apply_hit(point: Vector3, dir: Vector3, impulse: float, damage: float, kind: String = "bullet") -> void:
	if is_instance_valid(npc):
		npc.on_hit(bone, point, dir, impulse, damage, kind)
