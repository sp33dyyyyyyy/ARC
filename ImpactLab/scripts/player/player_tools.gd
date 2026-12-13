class_name PlayerTools
extends RefCounted
## Physics tool (grab, carry, rotate, set distance, throw, freeze / unfreeze), removal
## tool, rope tool (two taps with a live preview) and hanging rope, plus the highlight
## outline that shows what a tool is aimed at. Everything works while moving.

var p: PlayerController
var held: RigidBody3D = null
var rotate_mode := false
var hold_dist := 3.0
var _held_local := Vector3.ZERO
var _beam: MeshInstance3D
var _preview: MeshInstance3D
var _rope_a: Dictionary = {}
var _outline_target: Node3D = null
var _outline_mat: StandardMaterial3D
var _outlined: Array[MeshInstance3D] = []
var _hover_color := Color(0.75, 0.9, 1.0)

func _init(player: PlayerController) -> void:
	p = player
	_beam = MeshKit.add(p, MeshKit.cyl(0.006, 0.006, 1.0, 6), null)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.7, 0.85, 1.0, 0.7)
	bm.emission_enabled = true
	bm.emission = Color(0.6, 0.8, 1.0)
	bm.emission_energy_multiplier = 3.0
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam.material_override = bm
	_beam.top_level = true
	_beam.visible = false
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview = MeshKit.add(p, MeshKit.cyl(0.004, 0.004, 1.0, 5), null)
	_preview.material_override = bm
	_preview.top_level = true
	_preview.visible = false
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outline_mat = StandardMaterial3D.new()
	_outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outline_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_outline_mat.grow = true
	_outline_mat.grow_amount = 0.012
	_outline_mat.albedo_color = _hover_color

# ------------------------------------------------------------------ equip / state

func on_equip(_id: String) -> void:
	release(false)
	_rope_a = {}
	rotate_mode = false
	_preview.visible = false
	_set_outline(null)

func is_tool_item() -> bool:
	return p.item in ["physgun", "remover", "ropetool", "rope"]

## Context actions the HUD shows for the current tool state.
func context_actions() -> Array:
	var out: Array = []
	match p.item:
		"physgun":
			if held:
				out.append({"id": "rotate", "label": "Rotate", "active": rotate_mode})
				out.append({"id": "dist_minus", "label": "Closer"})
				out.append({"id": "dist_plus", "label": "Farther"})
				out.append({"id": "freeze", "label": "Freeze"})
				out.append({"id": "throw", "label": "Throw"})
			elif p.aim_target and Game.owner_root(p.aim_target) is Prop and p.aim_dist < 16.0:
				out.append({"id": "freeze", "label": "Unfreeze" if _aimed_frozen() else "Freeze"})
		"ropetool":
			if not _rope_a.is_empty():
				out.append({"id": "cancel", "label": "Cancel rope"})
	return out

func context_button(id: String) -> void:
	match id:
		"rotate":
			if held:
				rotate_mode = not rotate_mode
		"dist_plus":
			hold_dist = clampf(hold_dist + 0.75, min_hold(), 14.0)
		"dist_minus":
			hold_dist = clampf(hold_dist - 0.75, min_hold(), 14.0)
		"freeze":
			toggle_freeze()
		"throw":
			release(true)
		"cancel":
			_rope_a = {}
			_preview.visible = false
			Game.say("Rope cancelled")

func hint() -> String:
	match p.item:
		"physgun":
			return "Hold fire to grab" if not held else ("Drag to rotate" if rotate_mode else "Move to carry")
		"remover":
			return "Tap fire to remove"
		"ropetool":
			return "Tap the second point" if not _rope_a.is_empty() else "Tap the first point"
	return ""

# ------------------------------------------------------------------ input

func attack_pressed() -> void:
	match p.item:
		"physgun":
			grab()
		"remover":
			remove_target()
		"ropetool":
			rope_click()
		"rope":
			spawn_rope()

func attack_released() -> void:
	if p.item == "physgun" and held:
		release(false)

func wheel(dir: int) -> void:
	hold_dist = clampf(hold_dist + 0.5 * dir, min_hold(), 14.0)

## Look input while rotating a held object. Returns true when consumed.
func consume_look(look: Vector2) -> bool:
	if not (rotate_mode and held and is_instance_valid(held)):
		return false
	var axis_x := p.cam.global_basis.x
	held.angular_velocity = (Vector3.UP * look.x + axis_x * look.y) * 0.6
	return true

# ------------------------------------------------------------------ per frame

func update(rd: float) -> void:
	_update_held()
	_update_highlight()
	_update_rope_preview()

func _update_highlight() -> void:
	var target: Node3D = null
	var col := _hover_color
	if held and is_instance_valid(held):
		target = Game.owner_root(held) as Node3D
		col = Color(0.55, 1.0, 0.7)
	elif is_tool_item() and p.aim_target and p.aim_dist < (30.0 if p.item == "remover" else 16.0):
		var root := Game.owner_root(p.aim_target) as Node3D
		if root and not root.is_in_group("map_fixture"):
			target = root
			if p.item == "remover":
				col = Color(1.0, 0.45, 0.4)
			elif _is_frozen(root):
				col = Color(0.5, 0.7, 1.0)
	_outline_mat.albedo_color = col
	_set_outline(target)

func _is_frozen(n: Node) -> bool:
	return n is RigidBody3D and (n as RigidBody3D).freeze

func _aimed_frozen() -> bool:
	var root := Game.owner_root(p.aim_target) if p.aim_target else null
	return _is_frozen(root)

func _set_outline(n: Node3D) -> void:
	if n == _outline_target:
		return
	for m in _outlined:
		if is_instance_valid(m):
			m.material_overlay = null
	_outlined.clear()
	_outline_target = n
	if n == null or not is_instance_valid(n):
		return
	_collect(n, 0)

func _collect(n: Node, depth: int) -> void:
	if _outlined.size() > 40 or depth > 8:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).visible and not (n is MeshInstance3D and n.get_meta("no_outline", false)):
		var mi := n as MeshInstance3D
		if mi.mesh and mi.mesh.get_surface_count() > 0:
			mi.material_overlay = _outline_mat
			_outlined.append(mi)
	for c in n.get_children():
		if c is Node3D:
			_collect(c, depth + 1)

# ------------------------------------------------------------------ physics tool

## Closest an object can be held to the hand: in VR it can sit in your hand, on a flat screen it floats out front.
func min_hold() -> float:
	return 0.12 if p.vr else 1.2

## Hand velocity (VR) of the hand that holds things, else zero.
func hand_velocity() -> Vector3:
	if p.vr and Vr.rig:
		return Vr.rig.hand_velocity(Vr.rig.aim_hand())
	return Vector3.ZERO

func grab() -> void:
	var hit := p.ray(16.0, Layers.GRAB_MASK | Layers.WORLD)
	if hit.is_empty():
		return
	var col: Object = hit["collider"]
	var body: RigidBody3D = null
	if col is Hitbox:
		var hb := col as Hitbox
		var npc := hb.npc as Npc
		if npc:
			npc.go_ragdoll(Vector3.ZERO)
			body = npc.get_part(hb.bone)
	elif col is RigidBody3D:
		body = col as RigidBody3D
	if body == null:
		return
	if body.freeze:
		body.freeze = false
		body.remove_meta("fz")
		Game.say("Unfrozen")
	held = body
	_held_local = body.to_local(hit["position"])
	hold_dist = clampf((hit["from"] as Vector3).distance_to(hit["position"]), min_hold(), 14.0)
	body.set_meta("grabbed", true)
	body.sleeping = false
	Game.selected = Game.owner_root(body) as Node3D
	Sfx.play3d("spawn", hit["position"], -14.0, 1.6)
	p.haptic(15 if not p.vr else 30, 0.2 if not p.vr else 0.5)

func release(throw: bool) -> void:
	if held and is_instance_valid(held):
		held.remove_meta("grabbed")
		var hv := hand_velocity()
		if p.vr and hv.length() > 1.2:
			# VR: it leaves your hand at the speed of your hand (heavy things lose some of it)
			var keep := clampf(30.0 / maxf(held.mass, 1.0), 0.3, 1.0)
			held.linear_velocity = hv.limit_length(16.0) * keep
			if hv.length() > 3.0:
				Sfx.play3d("swing", held.global_position, -6.0, 0.8)
		elif throw:
			var power := clampf(held.mass * 14.0, 5.0, 650.0)
			held.apply_central_impulse(p.cam_forward() * power)
			Sfx.play3d("swing", held.global_position, -4.0, 0.7)
		if Game.frozen:
			held.set_meta("fz", true)
			held.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			held.freeze = true
	held = null
	rotate_mode = false
	_beam.visible = false

func toggle_freeze() -> void:
	if held and is_instance_valid(held):
		var b := held
		release(false)
		b.remove_meta("fz")
		b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		b.freeze = true
		Game.say("Object frozen in place. Grab it again to unfreeze.")
		return
	var root := Game.owner_root(p.aim_target) if p.aim_target else null
	if root is RigidBody3D:
		var rb := root as RigidBody3D
		if rb.freeze:
			rb.freeze = false
			rb.remove_meta("fz")
			rb.sleeping = false
			Game.say("Object unfrozen")
		else:
			rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			rb.freeze = true
			Game.say("Object frozen")

func _update_held() -> void:
	if held == null:
		_beam.visible = false
		return
	if not is_instance_valid(held):
		held = null
		_beam.visible = false
		return
	var target := p.cam_origin() + p.cam_forward() * hold_dist
	var current := held.to_global(_held_local)
	var err := target - current
	var heavy := clampf(80.0 / maxf(held.mass, 1.0), 0.3, 1.0)
	var desired := err * 14.0 * heavy
	if desired.length() > 30.0:
		desired = desired.normalized() * 30.0
	var ts := maxf(Engine.time_scale, 0.05)
	held.linear_velocity = held.linear_velocity.lerp(desired / ts, 0.5)
	if not rotate_mode:
		held.angular_velocity *= 0.85
	held.sleeping = false
	var from := p.muzzle_pos()
	var d := current - from
	var ln := d.length()
	if ln > 0.05:
		_beam.visible = true
		var y := d / ln
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		var z := x.cross(y)
		_beam.global_transform = Transform3D(Basis(x, y * ln, z), from + d * 0.5)

# ------------------------------------------------------------------ removal tool

func remove_target() -> void:
	var hit := p.ray(30.0, Layers.GRAB_MASK)
	if hit.is_empty():
		return
	var root := Game.owner_root(hit["collider"])
	if root:
		Game.remove_object(root)
		p.haptic(20, 0.3)

# ------------------------------------------------------------------ rope tools

func spawn_rope() -> void:
	var hit := p.ray(12.0, Layers.WORLD | Layers.PROP)
	var pt: Vector3 = hit["position"] if not hit.is_empty() else p.cam_origin() + p.cam_forward() * 3.0
	var r := Game.spawn("rope", Transform3D(Basis.IDENTITY, pt))
	if r:
		Game.say("Rope hung from the point you aimed at")

func rope_click() -> void:
	var hit := p.ray(14.0, Layers.WORLD | Layers.PROP | Layers.RAGDOLL | Layers.HITBOX | Layers.DEBRIS)
	if hit.is_empty():
		Game.say("Aim at a surface or object")
		return
	var col: Object = hit["collider"]
	var body: Node3D = null
	if col is Hitbox:
		var npc := (col as Hitbox).npc as Npc
		npc.go_ragdoll(Vector3.ZERO)
		body = npc.get_part((col as Hitbox).bone)
	elif col is RigidBody3D:
		body = col as Node3D
	if _rope_a.is_empty():
		_rope_a = {"body": body, "point": hit["position"]}
		Game.say("Rope start set. Aim at the second point and tap again.")
		Sfx.play2d("ui_click")
		return
	var a_body = _rope_a["body"]
	if a_body != null and not is_instance_valid(a_body):
		a_body = null
	var rope := Rope.create_between(a_body, _rope_a["point"], body, hit["position"])
	Game.props_root.add_child(rope)
	Game.record_spawn(rope)
	_rope_a = {}
	_preview.visible = false
	Game.say("Rope tied")

func _update_rope_preview() -> void:
	if p.item != "ropetool" or _rope_a.is_empty():
		_preview.visible = false
		return
	var a: Vector3 = _rope_a["point"]
	var to: Vector3 = p.aim_point if p.aim_target else p.cam_origin() + p.cam_forward() * 6.0
	var d := to - a
	var ln := d.length()
	if ln < 0.05:
		_preview.visible = false
		return
	_preview.visible = true
	var y := d / ln
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	_preview.global_transform = Transform3D(Basis(x, y * ln, z), a + d * 0.5)
