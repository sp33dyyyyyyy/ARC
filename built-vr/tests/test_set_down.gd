extends RefCounted
## Things put down gently stay put: nothing bounces, a piece let go slowly on something solid has no velocity left, a
## piece let go with a throw keeps it, and a knocked board stops ringing quickly.

class StubHand extends Node3D:
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a, _b) -> void:
		pass
	func trigger_value() -> float:
		return 0.0
	func reverse_pressed() -> bool:
		return false

func _wait(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(60, 1, 60)
	cs.shape = bs
	cs.position.y = -0.5
	ground.add_child(cs)
	ground.collision_layer = 5
	tree.root.add_child(ground)

	for id in ["c16", "plywood", "steel", "tile"]:
		var b: float = PhysicsMats.for_material(id).bounce
		T.truthy(b > 0.0 and b <= 0.25, "%s gives back a realistic little (%f)" % [id, b])
	T.truthy(PhysicsMats.for_material("steel").bounce > PhysicsMats.for_material("c16").bounce and PhysicsMats.for_material("c16").bounce > PhysicsMats.for_material("plywood").bounce, "steel rings more than timber, timber more than sheet")
	T.eq(PhysicsMats.for_material("plasterboard").bounce + PhysicsMats.for_material("wool").bounce, 0.0, "plasterboard and insulation give nothing back")

	var hand := StubHand.new()
	tree.root.add_child(hand)
	# let go slowly, a centimetre above the floor
	var b := TimberFactory.build("c16", "4x2", 1200.0)
	tree.root.add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.0235 + 0.01, 0))
	hand.global_transform = b.global_transform
	b.grab(hand)
	await _wait(3)
	b.linear_velocity = Vector3(0.4, -0.2, 0.1)
	b.release(hand)
	T.near(b.linear_velocity.length(), 0.0, 1e-6, "let go slowly just above the floor, it is simply put down")
	await _wait(60)
	T.truthy(b.global_position.y < 0.0235 + 0.012, "and stays on the floor (y %f)" % b.global_position.y)

	# let go in mid air with the same slow speed: gravity takes it, nothing is cancelled
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 1.0, 0))
	hand.global_transform = b.global_transform
	b.grab(hand)
	await _wait(3)
	b.linear_velocity = Vector3(0.4, 0.0, 0.1)
	b.release(hand)
	T.truthy(b.linear_velocity.length() > 0.3, "let go in the air it keeps its speed (%f)" % b.linear_velocity.length())

	# thrown at the floor: not cancelled
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.0235 + 0.01, 0))
	b.linear_velocity = Vector3.ZERO
	await _wait(2)
	hand.global_transform = b.global_transform
	b.grab(hand)
	await _wait(3)
	b.linear_velocity = Vector3(3.0, 0.0, 0.0)
	b.release(hand)
	T.truthy(b.linear_velocity.length() > 2.0, "a throw keeps its speed even close to the floor (%f)" % b.linear_velocity.length())

	# a dropped board does not hop
	b.linear_velocity = Vector3.ZERO
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(5, 1.0, 0))
	await _wait(3)
	var peak_after := 0.0
	var hit := false
	var prev_vy := 0.0
	for i in 200:
		await _wait(1)
		var vy := b.linear_velocity.y
		if prev_vy < -0.5 and vy > 0.0:
			hit = true
		if hit:
			peak_after = maxf(peak_after, vy)
		prev_vy = vy
	T.truthy(peak_after < 0.9 and peak_after < 0.25 * 4.4, "dropped from a metre it lands with a small bounce at most (%f m/s of 4.4)" % peak_after)

	# the knocked board stops ringing quickly
	var f := BoardFlex.attach(b)
	f.ring(Vector3(0, 3.0, 0))
	var top := 0.0
	for i in 15:
		await _wait(1)
		top = maxf(top, f.deflection_m())
	var later := 0.0
	await _wait(30)
	for i in 10:
		await _wait(1)
		later = maxf(later, f.deflection_m())
	T.truthy(top > 0.00008, "a hard knock still shakes it (%f mm)" % (top * 1000.0))
	T.truthy(later < top * 0.35, "but it settles within a few tenths of a second (%f -> %f mm)" % [top * 1000.0, later * 1000.0])

	hand.free()
	b.free()
	ground.free()
