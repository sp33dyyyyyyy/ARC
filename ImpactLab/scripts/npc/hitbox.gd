class_name Hitbox
extends Area3D
## Limb hit area on an animated NPC. Weapons ray-cast against these.

var npc: Node = null
var bone := ""
var region := ""

func apply_hit(point: Vector3, dir: Vector3, impulse: float, damage: float, kind: String = "bullet") -> void:
	if is_instance_valid(npc):
		npc.on_hit(bone, point, dir, impulse, damage, kind)
