extends RefCounted
## The end of a cut: the saw used to snap from the pose the guide held it in to wherever the hand was (up to 28 degrees
## and 6 cm in one frame). It now eases out over a quarter of a second.

const DT := 1.0 / 72.0

func _angle(a: Basis, b: Basis) -> float:
	return rad_to_deg(a.get_rotation_quaternion().angle_to(b.get_rotation_quaternion()))

func _board() -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", 1200.0)
	b.freeze = true
	(Engine.get_main_loop() as SceneTree).root.add_child(b)
	b.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.0235, 0))
	return b

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300

	# ---------------- the blend itself
	var gb := GuideBlend.new()
	var raw := Transform3D(Basis(Vector3.UP, 0.6), Vector3(0.3, 1.0, 0.0))
	T.truthy(gb.unguided(raw, DT).is_equal_approx(raw), "with no guide it passes the hand pose straight through")
	var held := Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.1, 1.0, 0.0))
	var eased_in := gb.constrained(held, raw, DT)
	T.truthy(_angle(eased_in.basis, raw.basis) < 8.0, "the first frame in the guide is still near the hand's pose, no jump into the groove (%.0f degrees from it)" % _angle(eased_in.basis, held.basis))
	for i in 12:
		eased_in = gb.constrained(held, raw, DT)
	T.truthy(_angle(eased_in.basis, held.basis) < 0.5, "and a moment later it is at the guided pose")
	var first := gb.unguided(raw, DT)
	T.truthy(_angle(first.basis, held.basis) < 1.0 and first.origin.distance_to(held.origin) < 0.01, "the first free frame is still at the guided pose, not the hand's")
	var prev := first
	var worst := 0.0
	var frames := 0
	while gb.active() and frames < 100:
		var nxt := gb.unguided(raw, DT)
		worst = maxf(worst, _angle(nxt.basis, prev.basis))
		prev = nxt
		frames += 1
	T.truthy(worst < 3.0, "it turns at most %.1f degrees a frame on the way" % worst)
	T.truthy(frames >= 15 and frames <= 22, "in about a quarter of a second (%d frames)" % frames)
	T.truthy(prev.is_equal_approx(raw) or (_angle(prev.basis, raw.basis) < 0.5 and prev.origin.distance_to(raw.origin) < 0.003), "and ends on the hand pose")
	gb.constrained(held, raw, DT)
	gb.reset()
	T.truthy(gb.unguided(raw, DT).is_equal_approx(raw), "a reset (the saw was put down) forgets the old pose")

	# ---------------- the hand saw finishing a cut with the hand tilted 25 degrees from the kerf
	var board := _board()
	var saw: HandSaw = ToolFactory.build("hand_saw")
	saw.freeze = true
	tree.root.add_child(saw)
	var solid := Cutter.solid_of(board)
	var n_l := Vector3(0, 0, 1)
	var kerf := CutProgress.create(solid, n_l, 0.0, Vector3.DOWN, Vector3(0, 0.0235, 0))
	kerf.depth = kerf.extent * 0.9
	saw._guide_piece = board
	saw._guide_kerf = kerf
	var hand_basis := Basis(Vector3.UP, PI * 0.5 + deg_to_rad(25.0))      # blade 25 degrees off the kerf plane
	var hand_pos := Vector3(0.0, 0.05, 0.002)
	var guided: Array = []
	for i in 14:
		guided = saw._adjust_target(hand_pos, hand_basis, DT)       # a few frames in, the guide has fully taken hold
	var tilt_guided := _angle(guided[1], hand_basis)
	T.truthy(tilt_guided > 15.0, "in the cut the guide holds the blade on the kerf, %.0f degrees away from the hand" % tilt_guided)
	saw._end_guide()                    # the cut finishes
	var after: Array = saw._adjust_target(hand_pos, hand_basis, DT)
	T.truthy(_angle(after[1], guided[1]) < 3.0, "the frame after it finishes the saw has barely moved (%.1f degrees), it does not snap" % _angle(after[1], guided[1]))
	var last: Basis = after[1]
	var biggest := 0.0
	for i in 30:
		var a: Array = saw._adjust_target(hand_pos, hand_basis, DT)
		biggest = maxf(biggest, _angle(a[1], last))
		last = a[1]
	T.truthy(biggest < 3.0, "and swings round to the hand at no more than %.1f degrees a frame" % biggest)
	T.truthy(_angle(last, hand_basis) < 0.5, "arriving on the hand pose")
	# torn out of the cut: the same easing
	saw._guide_piece = board
	saw._guide_kerf = kerf
	for i in 14:
		saw._adjust_target(hand_pos, hand_basis, DT)
	var yank_pos := Vector3(0.0, 0.05, 0.2)          # far past the lateral limit: released
	var torn: Array = saw._adjust_target(yank_pos, hand_basis, DT)
	T.truthy(not saw.is_guided(), "a hard yank releases the guide")
	T.truthy(_angle(torn[1], guided[1]) < 3.0 and (torn[0] as Vector3).distance_to(guided[0]) < 0.02, "and the saw eases from where it was rather than jumping")
	saw.free()

	# ---------------- the circular saw
	var csaw: CircularSaw = ToolFactory.build("circular_saw")
	csaw.freeze = true
	tree.root.add_child(csaw)
	var ckerf := CutProgress.create(solid, n_l, 0.0, Vector3(1, 0, 0), Vector3(0.0, 0.0235, 0))
	ckerf.depth = ckerf.extent * 0.9
	csaw._guide_piece = board
	csaw._guide_kerf = ckerf
	var chand := Basis(Vector3.UP, PI * 0.5 + deg_to_rad(18.0))      # inside the saw's 25 degree limit
	var cg: Array = []
	for i in 14:
		cg = csaw._adjust_target(hand_pos, chand, DT)
	T.truthy(_angle(cg[1], chand) > 10.0, "the circular saw is held to the kerf too (%.0f degrees from the hand)" % _angle(cg[1], chand))
	csaw._guide_piece = null
	csaw._guide_kerf = null                 # the cut parted the board
	var ca: Array = csaw._adjust_target(hand_pos, chand, DT)
	T.truthy(_angle(ca[1], cg[1]) < 3.0 and (ca[0] as Vector3).distance_to(cg[0]) < 0.01, "and eases out of it as well")
	csaw.free()
	board.free()
	ObjectBudget.reset()
