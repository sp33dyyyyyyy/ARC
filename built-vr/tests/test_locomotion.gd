extends RefCounted

func run() -> void:
	var fwd := Locomotion.smooth_move(Vector2(0, 1), 0.0, 2.0, 0.5)
	T.near(fwd.x, 0.0, 0.001, "forward x")
	T.near(fwd.z, -1.0, 0.001, "forward is -Z, speed*dt")
	var left := Locomotion.smooth_move(Vector2(0, 1), PI / 2.0, 2.0, 0.5)
	T.near(left.x, -1.0, 0.001, "head yaw 90 deg turns forward to -X")
	T.near(left.z, 0.0, 0.001, "head yaw 90 deg z")
	T.eq(Locomotion.smooth_move(Vector2(0.1, 0.1), 0.0, 2.0, 0.5), Vector3.ZERO, "deadzone")
	T.near(Locomotion.smooth_move(Vector2(0, -1), 0.0, 2.0, 0.5).z, 1.0, 0.001, "backward")
	T.near(Locomotion.snap_turn(0.9, true, 30.0), 30.0, 0.001, "snap right")
	T.near(Locomotion.snap_turn(-0.9, true, 30.0), -30.0, 0.001, "snap left")
	T.eq(Locomotion.snap_turn(0.9, false, 30.0), 0.0, "snap needs armed")
	T.eq(Locomotion.snap_turn(0.5, true, 30.0), 0.0, "snap needs deflection > 0.7")
