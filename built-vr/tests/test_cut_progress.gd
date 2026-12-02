extends RefCounted

func _kerf() -> CutProgress:
	var solid := ConvexSolid.from_box(Vector3(0.038, 0.089, 2.4))
	return CutProgress.create(solid, Vector3(0, 0, 1), 0.0, Vector3(0, -1, 0), Vector3(0, 0.0415, 0))

func _strokes_to_finish(k: CutProgress, stroke: float, resistance: float, align_deg: float, grain: float) -> float:
	var total := 0.0
	var guard := 0
	while not k.is_complete() and guard < 100000:
		k.advance(stroke, resistance, 1.0, align_deg, grain)
		total += absf(stroke)
		guard += 1
	return total

func run() -> void:
	var k := _kerf()
	T.near(k.extent, 0.086, 1e-6, "extent = thickness below the entry point")
	T.eq(k.is_complete(), false, "new kerf is not complete")
	T.eq(k.advance(0.0, 0.45, 1.0, 0.0, 1.0), 0.0, "no stroke, no progress")

	var push := _strokes_to_finish(_kerf(), 0.01, 0.45, 0.0, 1.0)
	T.truthy(push > 2.8 and push < 3.8, "push strokes finish a 2x4 in about 3.2 m of sawing, got %f" % push)
	var pull := _strokes_to_finish(_kerf(), -0.01, 0.45, 0.0, 1.0)
	T.truthy(pull > push * 3.5 and pull < push * 4.5, "pull strokes are about 4x slower, got %f vs %f" % [pull, push])
	var hard := _strokes_to_finish(_kerf(), 0.01, 0.6, 0.0, 1.0)
	T.truthy(hard > push, "harder material takes longer")
	var bind := _strokes_to_finish(_kerf(), 0.01, 0.45, 7.0, 1.0)
	T.truthy(bind > push * 2.0, "binding (twisted blade) is much slower, got %f vs %f" % [bind, push])
	var rip := _strokes_to_finish(_kerf(), 0.01, 0.45, 0.0, 0.6)
	T.truthy(rip > push * 1.5, "ripping along the grain is slower than crosscutting")

	var twisted := _kerf()
	T.eq(twisted.advance(0.1, 0.45, 1.0, 12.0, 1.0), 0.0, "blade twisted beyond 10 degrees does not cut")
	T.eq(twisted.binding, false, "no binding flag when not cutting")
	var b := _kerf()
	b.advance(0.1, 0.45, 1.0, 7.0, 1.0)
	T.eq(b.binding, true, "binding flag set when slightly twisted")

	var r := _kerf()
	r.advance(1.0, 0.45, 1.0, 0.0, 1.0)
	var half := r.depth
	T.truthy(half > 0.02 and half < 0.03, "1 m of push gives about 27 mm of depth")
	r.advance(0.0, 0.45, 1.0, 0.0, 1.0)
	T.near(r.depth, half, 1e-9, "partial cut keeps its depth when you stop (resumable)")
	r.advance(100.0, 0.45, 1.0, 0.0, 1.0)
	T.near(r.depth, r.extent, 1e-9, "depth never exceeds the extent")
	T.eq(r.is_complete(), true, "kerf complete at full depth")

	var m := _kerf()
	T.eq(m.matches(Vector3(0, 0, 1), 0.0), 1, "same plane is aligned")
	T.eq(m.matches(Vector3(0, 0, -1), 0.0), 1, "flipped normal is the same plane")
	var tilt3 := Vector3(0, sin(deg_to_rad(3.0)), cos(deg_to_rad(3.0)))
	T.eq(m.matches(tilt3, 0.0), 1, "3 degrees off still counts as aligned (hands wobble)")
	var tilt7 := Vector3(0, sin(deg_to_rad(7.0)), cos(deg_to_rad(7.0)))
	T.eq(m.matches(tilt7, 0.0), 2, "7 degrees off binds")
	var tilt14 := Vector3(0, sin(deg_to_rad(14.0)), cos(deg_to_rad(14.0)))
	T.eq(m.matches(tilt14, 0.0), 0, "14 degrees off is a new kerf")
	T.eq(m.matches(Vector3(0, 0, 1), 0.03), 0, "30 mm sideways is a new kerf")
	T.eq(m.matches(Vector3(0, 0, 1), 0.01), 1, "10 mm sideways is still the same kerf")

	T.near(CutProgress.grain_factor(Vector3(0, 0, 1), Vector3(0, 0, 1)), 1.0, 1e-6, "crosscut is full speed")
	T.near(CutProgress.grain_factor(Vector3(1, 0, 0), Vector3(0, 0, 1)), 0.6, 1e-6, "rip cut is 60% speed")
	T.eq(CutProgress.grain_factor(Vector3(1, 0, 0), Vector3.ZERO), 1.0, "no grain means no penalty")
