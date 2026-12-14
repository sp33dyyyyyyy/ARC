extends Node
## In VR only the hands exist: there is no body model near the camera, and the headset
## environment has no post effects that misbehave with the stereo renderer.
## Run: godot --headless --path . -- --test=vrbody --vrsim

var fails := 0
var total := 0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func _ready() -> void:
	_go.call_deferred()

func _count_meshes(n: Node) -> int:
	var c := 1 if (n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree()) else 0
	for k in n.get_children():
		c += _count_meshes(k)
	return c

func _go() -> void:
	for i in 40:
		await get_tree().physics_frame
	var pl: PlayerController = Game.player
	check("the player body model is gone in VR", pl.body_rig == null)
	check("no node called BodyRig is left under the player", pl.get_node_or_null("BodyRig") == null)
	# no small object (a body part, a prop) sits within 40 cm of the head except the hands/controllers;
	# the large merged map meshes are floors and walls whose boxes contain the point by size
	var head: Vector3 = Vr.rig.head_pos()
	var near: Array = []
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if not m.is_visible_in_tree():
			continue
		var aabb := m.global_transform * m.get_aabb()
		if aabb.size.length() < 4.0 and aabb.grow(0.4).has_point(head) and not Vr.rig.is_ancestor_of(m):
			near.append(str(m.get_path()))
	check("no world mesh surrounds the head (%d found)" % near.size(), near.is_empty(), str(near.slice(0, 4)))
	# item swaps still work with no body
	Game.add_to_hotbar("pistol")
	pl.equip("pistol")
	for i in 20:
		await get_tree().physics_frame
	check("drawing an item with no body model does not fail", pl.item == "pistol")
	var env: Environment = Game.facility.env.environment if Game.facility != null else null
	if env != null:
		check("headset environment: no glow, no fog, no colour correction", not env.glow_enabled and not env.fog_enabled and not env.adjustment_enabled)
	check("occlusion culling is off while in VR", not get_tree().root.use_occlusion_culling)
	print("SUMMARY vrbody %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
