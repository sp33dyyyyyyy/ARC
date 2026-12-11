class_name RangeTarget
extends StaticBody3D
## Artificial shooting-range target. Reacts to bullets, bats and thrown props.
## kinds: "paper" (silhouette board, collects bullet holes), "steel" (swings and
## rings), "popper" (falls over, stands back up), "plate" (round steel plate)

var kind := "paper"
var item_id := ""
var hits := 0
var _pivot: Node3D
var _hit_t := 0.0
var _swing := 0.0
var _swing_v := 0.0
var _fallen := false
var _reset_t := 0.0
var _home_rot := 0.0

static func create(k: String) -> RangeTarget:
	var t := RangeTarget.new()
	t.kind = k
	t.collision_layer = Layers.WORLD
	t.collision_mask = 0
	t.set_meta("surface", "metal" if k != "paper" else "wood")
	t.add_to_group("map_fixture")
	t.add_to_group("range_target")
	t._build()
	return t

## A target the player placed from the sandbox menu (removable, saved).
static func create_spawned(item: String, k: String) -> RangeTarget:
	var t := create(k)
	t.item_id = item
	t.remove_from_group("map_fixture")
	t.add_to_group("spawnable")
	return t

func _build() -> void:
	var steel := Mats.paint(Color(0.55, 0.56, 0.58), 0.4, 0.9)
	var dark := Mats.paint(Color(0.12, 0.12, 0.13), 0.6, 0.5)
	var post_mat := Mats.paint(Color(0.2, 0.21, 0.22), 0.5, 0.8)
	# stand: two posts and a base
	MeshKit.add(self, MeshKit.box(Vector3(0.9, 0.06, 0.5)), post_mat, Vector3(0, 0.03, 0))
	var base_shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.9, 0.06, 0.5)
	base_shape.shape = bs
	base_shape.position = Vector3(0, 0.03, 0)
	add_child(base_shape)
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	match kind:
		"paper":
			MeshKit.add(self, MeshKit.box(Vector3(0.05, 1.5, 0.05)), post_mat, Vector3(0, 0.75, -0.03))
			_pivot.position = Vector3(0, 0, 0)
			var poly := PackedVector2Array([Vector2(-0.2, 0.0), Vector2(-0.23, 0.55), Vector2(-0.3, 0.62), Vector2(-0.31, 0.95),
				Vector2(-0.16, 1.0), Vector2(-0.12, 1.1), Vector2(-0.14, 1.38), Vector2(-0.07, 1.5), Vector2(0.07, 1.5),
				Vector2(0.14, 1.38), Vector2(0.12, 1.1), Vector2(0.16, 1.0), Vector2(0.31, 0.95), Vector2(0.3, 0.62), Vector2(0.23, 0.55), Vector2(0.2, 0.0)])
			poly.reverse()
			var mesh := MeshKit.extrude(poly, 0.02)
			var board := MeshKit.add(_pivot, mesh, Mats.paint(Color(0.82, 0.8, 0.74), 0.9, 0.0), Vector3(0, 0.1, 0.0))
			# scoring rings
			for r in [0.09, 0.17, 0.25]:
				MeshKit.add(_pivot, MeshKit.torus(r - 0.006, r, 20), dark, Vector3(0, 1.0, 0.012), Vector3(90, 0, 0))
			MeshKit.add(_pivot, MeshKit.cyl(0.03, 0.03, 0.01, 12), dark, Vector3(0, 1.0, 0.012), Vector3(90, 0, 0))
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(0.55, 1.45, 0.05)
			cs.shape = bx
			cs.position = Vector3(0, 0.82, 0)
			add_child(cs)
			board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"steel", "plate":
			var r := 0.22 if kind == "plate" else 0.3
			MeshKit.add(self, MeshKit.box(Vector3(0.06, 1.7, 0.06)), post_mat, Vector3(-0.0, 0.85, -0.12))
			MeshKit.add(self, MeshKit.box(Vector3(0.5, 0.06, 0.2)), post_mat, Vector3(0, 1.7, -0.06))
			_pivot.position = Vector3(0, 1.68, 0)
			MeshKit.add(_pivot, MeshKit.cyl(r, r, 0.03, 28), steel, Vector3(0, -r - 0.03, 0), Vector3(90, 0, 0))
			MeshKit.add(_pivot, MeshKit.cyl(r * 0.5, r * 0.5, 0.032, 20), Mats.paint(Color(0.75, 0.15, 0.1), 0.6, 0.2), Vector3(0, -r - 0.03, 0.001), Vector3(90, 0, 0))
			var cs2 := CollisionShape3D.new()
			var cy := CylinderShape3D.new()
			cy.radius = r
			cy.height = 0.05
			cs2.shape = cy
			cs2.position = Vector3(0, 1.68 - r - 0.03, 0)
			cs2.rotation_degrees = Vector3(90, 0, 0)
			add_child(cs2)
		"popper":
			MeshKit.add(self, MeshKit.box(Vector3(0.12, 0.12, 0.3)), post_mat, Vector3(0, 0.1, -0.1))
			_pivot.position = Vector3(0, 0.12, 0)
			MeshKit.add(_pivot, MeshKit.cyl(0.2, 0.2, 0.03, 24), steel, Vector3(0, 0.65, 0), Vector3(90, 0, 0))
			MeshKit.add(_pivot, MeshKit.box(Vector3(0.28, 0.45, 0.03)), steel, Vector3(0, 0.25, 0))
			MeshKit.add(_pivot, MeshKit.box(Vector3(0.08, 0.2, 0.034)), Mats.paint(Color(0.75, 0.15, 0.1), 0.6, 0.2), Vector3(0, 0.6, 0.001))
			var cs3 := CollisionShape3D.new()
			var b3 := BoxShape3D.new()
			b3.size = Vector3(0.36, 0.9, 0.05)
			cs3.shape = b3
			cs3.position = Vector3(0, 0.57, 0)
			add_child(cs3)
	_home_rot = 0.0

func apply_hit(point: Vector3, dir: Vector3, impulse: float, _damage: float, hit_kind: String = "bullet") -> void:
	hits += 1
	var local_dir := global_basis.inverse() * dir
	var push := clampf(impulse * 0.08, 0.2, 1.4)
	match kind:
		"paper":
			if hit_kind == "bullet" and Game.blood:
				Game.blood.bullet_hole(point, -dir.normalized(), self)
			Sfx.impact("wood", point, 5.0)
			_swing_v += local_dir.z * push * 0.6
		"steel", "plate":
			Sfx.play3d("impact_metal", point, 4.0, 1.6 + randf() * 0.4)
			_swing_v += signf(local_dir.z) * push * 5.0
			if Game.fx:
				Game.fx.sparks(point, -dir.normalized())
		"popper":
			Sfx.play3d("impact_metal", point, 3.0, 1.3)
			if not _fallen:
				_fallen = true
				_reset_t = 3.0
				_swing_v = signf(local_dir.z) * 9.0
	_hit_t = 0.4

func prop_hit(_p: Node, vel: Vector3, energy: float) -> void:
	if energy > 25.0:
		apply_hit(global_position + Vector3(0, 1, 0), vel.normalized(), energy * 0.05, 0.0, "blunt")

func _physics_process(delta: float) -> void:
	var rd := Game.real_delta(delta)
	if kind == "popper":
		var target := -1.45 if _fallen else 0.0
		if _fallen:
			_reset_t -= rd
			if _reset_t <= 0.0:
				_fallen = false
		_swing = lerpf(_swing, target * signf(_swing_v if _swing_v != 0.0 else 1.0) if _fallen else 0.0, clampf(rd * 9.0, 0.0, 1.0))
		_pivot.rotation.x = _swing
		return
	if absf(_swing) < 0.001 and absf(_swing_v) < 0.001:
		return
	_swing_v += -_swing * 38.0 * rd
	_swing_v *= pow(0.12, rd)
	_swing += _swing_v * rd
	_swing = clampf(_swing, -1.2, 1.2)
	_pivot.rotation.x = _swing
