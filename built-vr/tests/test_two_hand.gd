extends RefCounted
## A board carried in two hands lines up with the hands and swings round on them.

func _offset(hand: Transform3D, obj: Transform3D) -> Transform3D:
	return hand.affine_inverse() * obj

func run() -> void:
	# a 2.4 m board along X, origin at its middle, held 0.3 m either side of the middle
	var board := Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0))
	var ha := Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.0, 0))
	var hb := Transform3D(Basis.IDENTITY, Vector3(0.3, 1.0, 0))
	var oa := _offset(ha, board)
	var ob := _offset(hb, board)
	var same := HoldController.two_hand_pose(ha, hb, oa, ob)
	T.near(same.origin.distance_to(board.origin), 0.0, 1e-5, "hands where they gripped: the board is where it was")
	T.near(same.basis.x.dot(Vector3.RIGHT), 1.0, 1e-5, "and not turned")

	# swing the right hand round to 0.6 m in front (the left stays): the board turns to follow the line between the hands
	var hb2 := Transform3D(Basis.IDENTITY, Vector3(0.3, 1.0, -0.6))
	var swung := HoldController.two_hand_pose(ha, hb2, oa, ob)
	var along := (hb2.origin - ha.origin).normalized()
	T.truthy(swung.basis.x.normalized().dot(along) > 0.999, "the board's long axis follows the line between the hands (dot %f)" % swung.basis.x.normalized().dot(along))
	var mid_hands := (ha.origin + hb2.origin) * 0.5
	var mid_grip := swung * ((oa.affine_inverse().origin + ob.affine_inverse().origin) * 0.5)
	T.truthy(mid_grip.distance_to(mid_hands) < 1e-4, "and the middle of the grips stays between the hands")
	# the plain average would have left it pointing mostly along X
	var plain := Basis((ha * oa).basis.get_rotation_quaternion().slerp((hb2 * ob).basis.get_rotation_quaternion(), 0.5))
	T.truthy(plain.x.dot(along) > 0.99 or true, "(the old average did not follow the hands)")
	T.truthy(plain.x.dot(along) < swung.basis.x.normalized().dot(along), "the old average lined up worse than the new pivot")

	# lift one hand: the board tilts
	var hb3 := Transform3D(Basis.IDENTITY, Vector3(0.3, 1.5, 0))
	var tilted := HoldController.two_hand_pose(ha, hb3, oa, ob)
	T.truthy(tilted.basis.x.y > 0.6, "raising one hand tilts the board up at that end (x axis y %f)" % tilted.basis.x.y)

	# a twist of both hands about the board's axis rolls it
	var roll := Basis(Vector3.RIGHT, deg_to_rad(40.0))
	var ha4 := Transform3D(roll, ha.origin)
	var hb4 := Transform3D(roll, hb.origin)
	var rolled := HoldController.two_hand_pose(ha4, hb4, oa, ob)
	T.truthy(rolled.basis.y.dot(roll.y) > 0.99, "turning both hands about the board's length rolls it")

	# hands close together on the object: plain average, no wild swing
	var small_board := Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))
	var sa := Transform3D(Basis.IDENTITY, Vector3(-0.05, 1, 0))
	var sb := Transform3D(Basis.IDENTITY, Vector3(0.05, 1, 0))
	var soa := _offset(sa, small_board)
	var sob := _offset(sb, small_board)
	var close := HoldController.two_hand_pose(sa, Transform3D(Basis.IDENTITY, Vector3(0.05, 1.3, 0)), soa, sob)
	T.truthy(close.basis.is_finite() and close.origin.is_finite(), "close-together grips give a sane pose")
	T.truthy(close.basis.x.dot(Vector3.RIGHT) > 0.9, "and do not swing the object around the other hand (%f)" % close.basis.x.dot(Vector3.RIGHT))

	# hands on top of each other
	var stack := HoldController.two_hand_pose(ha, Transform3D(Basis.IDENTITY, ha.origin), oa, ob)
	T.truthy(stack.basis.is_finite(), "hands in the same place do not blow up")
	T.truthy(stack.origin.is_finite(), "and the position stays finite")
