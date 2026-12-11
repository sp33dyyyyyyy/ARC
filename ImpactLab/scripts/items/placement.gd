class_name Placement
extends Node3D
## Placement preview for spawnable items. A translucent ghost follows the crosshair,
## snaps onto the surface it is aimed at, can be rotated in 15 degree steps and is tinted
## green (valid) or red (invalid). Confirming spawns the real item; placement stays
## active so several copies can be dropped quickly.

signal changed

const STEP_DEG := 15.0
const MAX_RANGE := 9.0
const OK := Color(0.35, 0.9, 0.45, 0.42)
const BAD := Color(0.95, 0.3, 0.25, 0.42)

var active := false
var valid := false
var item_id := ""
var yaw_off := 0.0          # degrees, multiples of STEP_DEG
var reason := ""

var _ghost: Node3D
var _mat := StandardMaterial3D.new()
var _half := Vector3(0.25, 0.25, 0.25)
var _origin_at_feet := false
var _xf := Transform3D.IDENTITY
var _shape_cache: Dictionary = {}

func _ready() -> void:
	name = "Placement"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.no_depth_test = false
	_mat.albedo_color = BAD
	set_process(false)

## Starts placing `id` (any ItemDB item with is_placeable).
func begin(id: String) -> bool:
	if not ItemDB.is_placeable(id):
		return false
	cancel(false)
	item_id = id
	yaw_off = 0.0
	_build_ghost(id)
	active = true
	set_process(true)
	Game.say("Placing %s. Fire / tap tick to place, rotate with the arrows." % ItemDB.get_def(id).get("name", id))
	changed.emit()
	return true

func cancel(announce: bool = true) -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	var was := active
	active = false
	valid = false
	set_process(false)
	if was:
		changed.emit()
		if announce:
			Game.say("Placement cancelled")

func rotate_step(dir: int) -> void:
	yaw_off = fposmod(yaw_off + dir * STEP_DEG, 360.0)

func button(id: String) -> void:
	match id:
		"place_ok": confirm()
		"place_cancel": cancel()
		"place_rl": rotate_step(-1)
		"place_rr": rotate_step(1)

func confirm() -> bool:
	if not active:
		return false
	if not valid:
		Game.say(reason if reason != "" else "Can't place here")
		Sfx.play2d("ui_click", -4.0, 0.7)
		return false
	var node := Game.spawn(item_id, _xf)
	if node:
		Settings.push_recent(item_id)
		return true
	return false

func info_text() -> String:
	if not active:
		return ""
	var nm := str(ItemDB.get_def(item_id).get("name", item_id))
	if valid:
		return "%s   %d deg" % [nm, int(yaw_off)]
	return "%s: %s" % [nm, reason]

# ------------------------------------------------------------------ ghost

func _build_ghost(id: String) -> void:
	var def := ItemDB.get_def(id)
	match str(def.get("kind", "")):
		"prop":
			var p := Prop.create(id)
			for g in ["sim_body", "spawnable", "prop"]:
				p.remove_from_group(g)
			p.collision_layer = 0
			p.collision_mask = 0
			p.contact_monitor = false
			p.freeze = true
			p.set_physics_process(false)
			_ghost = p
			_half = p._size * 0.5
			_origin_at_feet = false
		"target":
			var t := RangeTarget.create_spawned(id, str(def.get("target", "paper")))
			t.collision_layer = 0
			t.set_physics_process(false)
			_ghost = t
			_half = Vector3(0.45, 0.8, 0.25)
			_origin_at_feet = true
		"npc", "scenario":
			var n := Node3D.new()
			MeshKit.add(n, MeshKit.capsule(0.27, 1.74), _mat, Vector3(0, 0.87, 0))
			_ghost = n
			_half = Vector3(0.3, 0.87, 0.3)
			_origin_at_feet = true
		_:
			var n2 := Node3D.new()
			MeshKit.add(n2, MeshKit.sphere(0.12), _mat)
			_ghost = n2
			_half = Vector3(0.12, 0.12, 0.12)
			_origin_at_feet = false
	_ghost.name = "Ghost"
	add_child(_ghost)
	_tint(_ghost)

func _tint(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_overlay = _mat
		(n as MeshInstance3D).material_override = null
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif n is Light3D:
		(n as Light3D).visible = false
	for c in n.get_children():
		_tint(c)

# ------------------------------------------------------------------ update

func _process(_dt: float) -> void:
	if not active or _ghost == null:
		return
	var pl: PlayerController = Game.player
	if pl == null:
		return
	if Input.is_action_just_pressed("place_rot_l"):
		rotate_step(-1)
	if Input.is_action_just_pressed("place_rot_r"):
		rotate_step(1)
	var hit := pl.ray(MAX_RANGE, Layers.SOLID_MASK | Layers.NPC | Layers.RAGDOLL, false)
	var yaw := snappedf(pl.yaw, deg_to_rad(STEP_DEG)) + deg_to_rad(yaw_off) + PI
	var basis := Basis(Vector3.UP, yaw)
	var pos: Vector3
	reason = ""
	if hit.is_empty():
		# nothing aimed at: hang the ghost in the air at max range, then find the floor below it
		var from: Vector3 = pl.cam_origin() + pl.cam_forward() * MAX_RANGE
		var down := _down(from)
		if down.is_empty():
			pos = from
			valid = false
			reason = "no surface"
			_place_ghost(pos, basis)
			return
		hit = down
	var n: Vector3 = hit["normal"]
	var p: Vector3 = hit["position"]
	if _origin_at_feet:
		if n.y < 0.6:
			# wall or steep: push out, then drop to the floor
			var out: Vector3 = p + n * 0.4
			var d := _down(out + Vector3(0, 0.3, 0))
			p = d["position"] if not d.is_empty() else out
			n = d.get("normal", Vector3.UP) if not d.is_empty() else Vector3.UP
		pos = p + Vector3(0, 0.02, 0)
	else:
		var r := 0.0
		for i in 3:
			r += absf(basis[i].dot(n)) * _half[i]
		pos = p + n * (r + 0.01)
	valid = true
	if hit.has("from") and (hit["from"] as Vector3).distance_to(p) > MAX_RANGE + 0.5:
		valid = false
		reason = "too far"
	_place_ghost(pos, basis)
	_validate()

func _down(from: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, Layers.SOLID_MASK)
	return get_world_3d().direct_space_state.intersect_ray(q)

func _place_ghost(pos: Vector3, basis: Basis) -> void:
	_xf = Transform3D(basis, pos)
	_ghost.global_transform = _xf
	_mat.albedo_color = OK if valid else BAD

func _validate() -> void:
	if not valid:
		_mat.albedo_color = BAD
		return
	var def := ItemDB.get_def(item_id)
	var kind: String = def.get("kind", "")
	if kind in ["npc", "scenario"] and Game.npc_count() >= int(Settings.g("max_npcs", 10)):
		valid = false
		reason = "NPC limit reached"
	elif not (kind in ["npc", "scenario"]) and Game.props_root.get_child_count() >= int(Settings.g("max_props", 160)):
		valid = false
		reason = "prop limit reached"
	else:
		var centre := _xf.origin + (Vector3(0, _half.y, 0) if _origin_at_feet else Vector3.ZERO)
		var shape: Shape3D
		if kind in ["npc", "scenario"]:
			var cap := CapsuleShape3D.new()
			cap.radius = 0.25
			cap.height = 1.6
			shape = cap
		else:
			var b := BoxShape3D.new()
			b.size = (_half * 2.0 - Vector3.ONE * 0.08).max(Vector3.ONE * 0.04)
			shape = b
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(_xf.basis, centre + Vector3(0, 0.04 if kind in ["npc", "scenario"] else 0.0, 0))
		q.collision_mask = Layers.WORLD_ALL | Layers.PROP | Layers.NPC | Layers.PLAYER
		q.collide_with_areas = false
		q.margin = 0.0
		q.exclude = [Game.player.get_rid()] if Game.player else []
		var res := get_world_3d().direct_space_state.intersect_shape(q, 1)
		if not res.is_empty():
			valid = false
			reason = "blocked"
	_mat.albedo_color = OK if valid else BAD
