class_name Explosion
extends RefCounted
## Grenade blast. Everything in range is hurt by line of sight: a pressure wave pushes and
## injures bodies (falling off with distance) and a ring of fragments is cast out from the
## centre, so cover really does stop shrapnel. Props are shoved, glass and crates break,
## ragdolls fly, the player takes damage. Values are game balance, not ballistics.

const FRAGMENTS := 160

static func detonate(pos: Vector3, radius: float = 7.0, power: float = 1.0) -> Dictionary:
	var result := {"npcs": 0, "props": 0, "frags": 0, "player_damage": 0.0}
	var tree := Game.get_tree()
	if tree == null:
		return result
	var space: PhysicsDirectSpaceState3D = Game.get_viewport().world_3d.direct_space_state
	Sfx.play3d("explosion", pos, 6.0, 1.0, "Weapons")
	_effects(pos, radius)
	Game.emit_noise(pos, 70.0, "explosion", null)
	# pressure wave on NPCs
	if Game.npcs_root:
		for n in Game.npcs_root.get_children():
			if not (n is Npc):
				continue
			var npc := n as Npc
			var centre := npc.global_position + Vector3(0, 0.95, 0)
			var d := centre.distance_to(pos)
			if d > radius or not _line_clear(space, pos, centre):
				continue
			var f := 1.0 - d / radius
			var dir := (centre - pos).normalized() if d > 0.05 else Vector3.UP
			dir = (dir + Vector3(0, 0.35, 0)).normalized()
			npc.on_hit("spine", centre, dir, (5.0 + 16.0 * f) * power, 70.0 * f * power, "blunt")
			result["npcs"] += 1
	# pressure wave on props
	if Game.props_root:
		for pr in Game.props_root.get_children():
			if not (pr is RigidBody3D) or pr is Grenade:
				continue
			var rb := pr as RigidBody3D
			var d2 := rb.global_position.distance_to(pos)
			if d2 > radius or not _line_clear(space, pos, rb.global_position, rb):
				continue
			var f2 := 1.0 - d2 / radius
			var dir2 := ((rb.global_position - pos).normalized() + Vector3(0, 0.4, 0)).normalized()
			if rb.has_method("apply_hit"):
				rb.call("apply_hit", rb.global_position, dir2, rb.mass * 11.0 * f2 * power, 90.0 * f2 * power, "blast")
			else:
				rb.apply_central_impulse(dir2 * rb.mass * 11.0 * f2 * power)
			result["props"] += 1
	# fragments
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var roll := rng.randf() * TAU
	for i in FRAGMENTS:
		# an evenly spread ring pattern (golden-angle spiral over the sphere), spun by a random roll
		var yy := 1.0 - 2.0 * (float(i) + 0.5) / float(FRAGMENTS)
		var rr := sqrt(maxf(0.0, 1.0 - yy * yy))
		var az := roll + float(i) * 2.399963
		var dir3 := Vector3(cos(az) * rr, yy, sin(az) * rr)
		var q := PhysicsRayQueryParameters3D.create(pos, pos + dir3 * radius * 1.3, Layers.SHOT_MASK)
		q.collide_with_areas = true
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var col: Object = hit["collider"]
		var dist: float = pos.distance_to(hit["position"])
		var ff := clampf(1.0 - dist / (radius * 1.3), 0.0, 1.0)
		if col != null and col.has_method("apply_hit") and (col is Hitbox or col is RagdollPart):
			col.call("apply_hit", hit["position"], dir3, 2.0, 24.0 * ff * power, "bullet")
			result["frags"] += 1
		elif Game.fx and rng.randf() < 0.25:
			Game.fx.sparks(hit["position"], hit.get("normal", Vector3.UP))
	# the player
	var pl: PlayerController = Game.player
	if pl:
		var pc := pl.global_position + Vector3(0, 1.0, 0)
		var dp := pc.distance_to(pos)
		if dp <= radius and _line_clear(space, pos, pc, pl):
			var fp := 1.0 - dp / radius
			var dmg := 90.0 * fp * fp * power
			pl.take_damage(dmg, (pc - pos).normalized())
			result["player_damage"] = dmg
		pl.add_trauma(clampf(1.2 - dp / (radius * 2.0), 0.0, 1.0))
	return result

## True when nothing solid sits between the blast and the target.
static func _line_clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, ignore: Object = null) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD_ALL)
	var hit := space.intersect_ray(q)
	return hit.is_empty()

static func _effects(pos: Vector3, radius: float) -> void:
	if Game.fx:
		Game.fx.dust(pos, 2.4)
		for i in 6:
			Game.fx.sparks(pos + Vector3(randf_range(-0.3, 0.3), 0.2, randf_range(-0.3, 0.3)), Vector3(randf_range(-1, 1), 1, randf_range(-1, 1)))
	var root: Node = Game.props_root
	if root == null:
		return
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.3)
	light.light_energy = 12.0
	light.omni_range = radius * 1.6
	light.shadow_enabled = false
	root.add_child(light)
	light.global_position = pos + Vector3(0, 0.4, 0)
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.35)
	tw.tween_callback(light.queue_free)
	var fire := CPUParticles3D.new()
	fire.one_shot = true
	fire.amount = 20 if Vr.active else 40   # headset: half the particles
	fire.lifetime = 0.7
	fire.explosiveness = 1.0
	fire.direction = Vector3.UP
	fire.spread = 180.0
	fire.initial_velocity_min = 3.0
	fire.initial_velocity_max = 9.0
	fire.gravity = Vector3(0, 1.5, 0)
	fire.damping_min = 2.0
	fire.damping_max = 4.0
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	sm.radial_segments = 8
	sm.rings = 4
	fire.mesh = sm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.55, 0.15, 0.9)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire.material_override = fm
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.8
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
	grad.set_color(1, Color(0.2, 0.18, 0.16, 0.0))
	fire.color_ramp = grad
	root.add_child(fire)
	fire.global_position = pos + Vector3(0, 0.3, 0)
	fire.emitting = true
	var t := Game.get_tree().create_timer(1.6)
	t.timeout.connect(fire.queue_free)
