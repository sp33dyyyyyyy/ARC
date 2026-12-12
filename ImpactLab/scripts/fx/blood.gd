class_name BloodSystem
extends Node3D
## Blood effects: gravity-driven droplets, pooled surface decals (splats, wall
## streaks that run downward, growing floor pools), bullet holes, and
## surface-dependent appearance (absorbent concrete vs glossy metal/glass).
## Everything is pooled and capped by Settings (max decals, blood amount).
## Wounds are shown as small dark marks only; no anatomy is ever shown.

const MAX_DROPS_BY_QUALITY := [90, 200, 320]

var _decals: Array[MeshInstance3D] = []
var _decal_info: Array = []          # parallel: Dictionary per decal
var _next := 0
var _quad := QuadMesh.new()
var _mats: Dictionary = {}

var _mm: MultiMeshInstance3D
var _drops_p := PackedVector3Array()
var _drops_v := PackedVector3Array()
var _drops_s := PackedFloat32Array()
var _drops_alive := PackedByteArray()
var _max_drops := 150
var _streaks: Array = []   # [decal, grow_time_left, target_len]
var _pools: Array = []     # [decal, size, target]
var _sound_cd := 0.0
var _spurts: Array = []    # arterial wounds: [node, strength, time_left, phase]
var _clock := 0.0

func _ready() -> void:
	name = "Blood"
	_quad.size = Vector2(1, 1)
	_build_materials()
	_max_drops = MAX_DROPS_BY_QUALITY[clampi(int(Settings.g("physics_quality", 1)), 0, 2)]
	_drops_p.resize(_max_drops)
	_drops_v.resize(_max_drops)
	_drops_s.resize(_max_drops)
	_drops_alive.resize(_max_drops)
	_mm = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _max_drops
	mm.visible_instance_count = 0
	var sphere := MeshKit.sphere(1.0, 6, 3)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.45, 0.02, 0.03)
	dm.roughness = 0.15
	dm.metallic = 0.2
	sphere.material = dm
	mm.mesh = sphere
	_mm.multimesh = mm
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm)

# ------------------------------------------------------------------ textures

func _make_splat(seed_v: int, kind: String) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var w := 128
	var h := 128 if kind != "streak" else 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 0.06
	var blobs: Array = []
	match kind:
		"splat":
			blobs.append([Vector2(64, 64), rng.randf_range(22, 30)])
			for i in rng.randi_range(6, 12):
				var a := rng.randf() * TAU
				var d := rng.randf_range(26, 56)
				blobs.append([Vector2(64, 64) + Vector2(cos(a), sin(a)) * d, rng.randf_range(2.5, 8.0)])
			for i in rng.randi_range(2, 4):
				var a2 := rng.randf() * TAU
				for k in 5:
					blobs.append([Vector2(64, 64) + Vector2(cos(a2), sin(a2)) * (20 + k * 7), 6.0 - k])
		"pool":
			blobs.append([Vector2(64, 64), 44.0])
			for i in 6:
				var a3 := rng.randf() * TAU
				blobs.append([Vector2(64, 64) + Vector2(cos(a3), sin(a3)) * rng.randf_range(18, 30), rng.randf_range(16, 24)])
		"streak":
			blobs.append([Vector2(64, 22), 18.0])
			var x := 64.0
			for yy in range(24, 236, 4):
				x += rng.randf_range(-0.8, 0.8)
				var r := lerpf(9.0, 3.0, float(yy) / 236.0)
				blobs.append([Vector2(x, yy), r])
			blobs.append([Vector2(x, 236), 6.5])
		"hole":
			blobs.append([Vector2(64, 64), 10.0])
	# Rasterise blobs into an alpha buffer, touching only each blob's bounding box.
	var alpha := PackedFloat32Array()
	alpha.resize(w * h)
	for b in blobs:
		var c: Vector2 = b[0]
		var r: float = b[1]
		var ext := r * 1.25
		var x0 := clampi(int(c.x - ext), 0, w - 1)
		var x1 := clampi(int(c.x + ext) + 1, 0, w - 1)
		var y0 := clampi(int(c.y - ext), 0, h - 1)
		var y1 := clampi(int(c.y + ext) + 1, 0, h - 1)
		for yy2 in range(y0, y1 + 1):
			for xx in range(x0, x1 + 1):
				var dd := Vector2(xx, yy2).distance_to(c) / r
				if dd < 1.25:
					var v := clampf((1.25 - dd) * 3.0, 0.0, 1.0)
					var idx := yy2 * w + xx
					if v > alpha[idx]:
						alpha[idx] = v
	for y in h:
		for x2 in w:
			var a4 := alpha[y * w + x2]
			if a4 > 0.0:
				var n := noise.get_noise_2d(x2, y) * 0.5 + 0.5
				var shade := 0.75 + 0.25 * n
				if kind == "hole":
					img.set_pixel(x2, y, Color(0.05, 0.05, 0.05, a4))
				else:
					img.set_pixel(x2, y, Color(shade, shade, shade, clampf(a4 * (0.8 + 0.4 * n), 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _mat(tex: Texture2D, color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = color
	m.roughness = rough
	m.metallic = 0.1
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _build_materials() -> void:
	var dark := Color(0.3, 0.01, 0.015)
	var wet := Color(0.45, 0.02, 0.03)
	for i in 4:
		var t := _make_splat(100 + i * 17, "splat")
		_mats["splat_%d_dull" % i] = _mat(t, dark, 0.85)
		_mats["splat_%d_gloss" % i] = _mat(t, wet, 0.12)
	var st := _make_splat(7, "streak")
	_mats["streak_dull"] = _mat(st, dark, 0.8)
	_mats["streak_gloss"] = _mat(st, wet, 0.1)
	var pt := _make_splat(9, "pool")
	_mats["pool_dull"] = _mat(pt, dark.darkened(0.2), 0.5)
	_mats["pool_gloss"] = _mat(pt, wet, 0.05)
	_mats["hole"] = _mat(_make_splat(3, "hole"), Color(1, 1, 1), 0.9)

# ------------------------------------------------------------------ decals

func _surface_of(col: Object) -> String:
	if col == null:
		return "concrete"
	return str(col.get_meta("surface", "concrete"))

func _finish_for(surface: String) -> String:
	return "gloss" if surface in ["metal", "glass", "plastic"] else "dull"

func _get_decal() -> MeshInstance3D:
	var max_d := int(Settings.g("max_decals", 250))
	if _decals.size() < max_d:
		var mi := MeshInstance3D.new()
		mi.mesh = _quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_decals.append(mi)
		_decal_info.append({})
		return mi
	_next = _next % _decals.size()
	var d := _decals[_next]
	if not is_instance_valid(d):
		d = MeshInstance3D.new()
		d.mesh = _quad
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(d)
		_decals[_next] = d
	elif d.get_parent() != self:
		d.reparent(self)
	_streaks = _streaks.filter(func(s): return s[0] != d)
	_pools = _pools.filter(func(p): return p[0] != d)
	_next += 1
	d.visible = true
	return d

func _index_of(d: MeshInstance3D) -> int:
	return _decals.find(d)

## Places a decal. kind: splat, streak, pool, hole. Returns the decal.
func place(point: Vector3, normal: Vector3, size: float, kind: String, collider: Object = null, record: bool = true) -> MeshInstance3D:
	var surface := _surface_of(collider)
	var fin := _finish_for(surface)
	var d := _get_decal()
	var n := normal.normalized()
	if n.length() < 0.5:
		n = Vector3.UP
	var mat_key := ""
	match kind:
		"splat": mat_key = "splat_%d_%s" % [randi() % 4, fin]
		"streak": mat_key = "streak_" + fin
		"pool": mat_key = "pool_" + fin
		"hole": mat_key = "hole"
	d.material_override = _mats[mat_key]
	# Basis: Z = normal. For streaks Y runs "up the wall" so the drip runs down.
	var up_hint := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var y := (up_hint - n * up_hint.dot(n)).normalized()
	if kind != "streak":
		y = y.rotated(n, randf() * TAU)
	var x := y.cross(n).normalized()
	var b := Basis(x, y, n)
	var spread := 1.15 if fin == "gloss" else 0.85
	if surface == "grass":
		spread = 0.6
	var s := size * spread
	var sc := Vector3(s, s, 1.0)
	var origin := point + n * (0.004 + randf() * 0.004)
	if kind == "streak":
		sc = Vector3(s * 0.5, 0.01, 1.0)
	d.global_transform = Transform3D(Basis(b.x * sc.x, b.y * sc.y, b.z * sc.z), origin)
	# Stick to moving props
	if collider is RigidBody3D and is_instance_valid(collider):
		d.reparent(collider as Node, true)
	var idx := _index_of(d)
	if idx >= 0:
		_decal_info[idx] = {"p": point, "n": n, "s": s, "k": kind, "sf": surface, "saved": record and not (collider is RigidBody3D)}
	if kind == "streak":
		_streaks.append([d, randf_range(1.5, 3.5), s * randf_range(1.2, 2.4), s * 0.5, origin, b])
	return d

func _physics_process(delta: float) -> void:
	_sound_cd -= delta
	if Game.frozen:
		return
	_clock += delta
	_update_drops(delta)
	_update_spurts(delta)
	# Streaks grow downward over time
	for st in _streaks:
		var d: MeshInstance3D = st[0]
		if not is_instance_valid(d):
			continue
		if st[1] <= 0.0:
			continue
		st[1] -= delta
		var bb: Basis = st[5]
		var target: float = st[2]
		var cur: float = d.global_transform.basis.y.length()
		var nl := move_toward(cur, target, delta * 0.25)
		var origin: Vector3 = st[4]
		var bsc := Basis(bb.x * float(st[3]), bb.y * nl, bb.z)
		d.global_transform = Transform3D(bsc, origin - bb.y.normalized() * nl * 0.5)
	_streaks = _streaks.filter(func(s): return is_instance_valid(s[0]) and s[1] > 0.0)
	# Pools spread
	for p in _pools:
		var d2: MeshInstance3D = p[0]
		if not is_instance_valid(d2):
			continue
		var cur2: float = p[1]
		var tgt: float = p[2]
		if cur2 < tgt:
			cur2 = move_toward(cur2, tgt, delta * 0.08)
			p[1] = cur2
			var t := d2.global_transform
			d2.global_transform = Transform3D(Basis(t.basis.x.normalized() * cur2, t.basis.y.normalized() * cur2, t.basis.z.normalized()), t.origin)
			var idx := _index_of(d2)
			if idx >= 0 and not _decal_info[idx].is_empty():
				_decal_info[idx]["s"] = cur2

# ------------------------------------------------------------------ droplets

func _spawn_drop(pos: Vector3, vel: Vector3, size: float) -> void:
	for i in _max_drops:
		if _drops_alive[i] == 0:
			_drops_alive[i] = 1
			_drops_p[i] = pos
			_drops_v[i] = vel
			_drops_s[i] = size
			return

func _update_drops(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var mm := _mm.multimesh
	var visible_n := 0
	var g := Vector3(0, -Game.gravity, 0)
	for i in _max_drops:
		if _drops_alive[i] == 0:
			continue
		var p := _drops_p[i]
		var v := _drops_v[i] + g * delta
		v *= (1.0 - 0.4 * delta)
		var np := p + v * delta
		var q := PhysicsRayQueryParameters3D.create(p, np, Layers.BLOOD_MASK)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() or np.y < -30.0:
			_drops_alive[i] = 0
			if not hit.is_empty():
				var n: Vector3 = hit["normal"]
				var size := _drops_s[i] * (6.0 + clampf(v.length(), 0.0, 8.0) * 1.6)
				if absf(n.y) < 0.45 and randf() < 0.55:
					place(hit["position"], n, size * 1.4, "streak", hit["collider"])
				else:
					place(hit["position"], n, size, "splat", hit["collider"])
					_satellites(hit["position"], n, size, hit["collider"], v.length())
				if _sound_cd <= 0.0:
					_sound_cd = 0.08
					Sfx.play3d("drip", hit["position"], -18.0)
			continue
		_drops_p[i] = np
		_drops_v[i] = v
		var s := _drops_s[i]
		var stretch := clampf(v.length() * 0.06, 1.0, 3.0)
		var db := Basis(Vector3(s, 0, 0), Vector3(0, s * stretch, 0), Vector3(0, 0, s))
		if v.length() > 0.5:
			var y := v.normalized()
			var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
			var z := x.cross(y)
			db = Basis(x * s, y * s * stretch, z * s)
		mm.set_instance_transform(visible_n, Transform3D(db, np))
		visible_n += 1
	mm.visible_instance_count = visible_n

# ------------------------------------------------------------------ public API

func _amount() -> float:
	return float(Settings.g("blood_amount", 1.0))

## Spray from a wound. dir = direction of the hit.
func spray(point: Vector3, dir: Vector3, kind: String, amount: float) -> void:
	var a := _amount()
	if a <= 0.0:
		return
	var d := dir.normalized()
	var count := int(clampf(amount * 0.35, 3.0, 22.0) * clampf(a, 0.3, 2.0))
	match kind:
		"bullet":
			# fine mist at the entry, bigger exit spray in the direction of travel
			for i in int(count * 0.8):
				var mv := (-d + Vector3(randf_range(-0.8, 0.8), randf_range(-0.4, 0.8), randf_range(-0.8, 0.8))).normalized() * randf_range(0.8, 2.2)
				_spawn_drop(point, mv, randf_range(0.003, 0.007))
			for i in count:
				var forward := i < count * 0.65
				var base := d if forward else -d
				var v := (base + Vector3(randf_range(-0.35, 0.35), randf_range(-0.2, 0.4), randf_range(-0.35, 0.35))).normalized() * randf_range(2.5, 7.0 if forward else 3.0)
				_spawn_drop(point, v, randf_range(0.008, 0.02))
		"slash":
			var side := d.cross(Vector3.UP).normalized()
			for i in count:
				var v2 := (side * randf_range(-1.0, 1.0) + Vector3(0, randf_range(0.2, 0.8), 0) + d * 0.3).normalized() * randf_range(1.5, 4.0)
				_spawn_drop(point, v2, randf_range(0.007, 0.016))
		"blunt", "impact":
			for i in maxi(2, count / 3):
				var v3 := (d * 0.5 + Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 0.8), randf_range(-0.6, 0.6))).normalized() * randf_range(1.0, 3.0)
				_spawn_drop(point, v3, randf_range(0.007, 0.014))
	if _sound_cd <= 0.0:
		_sound_cd = 0.1
		Sfx.play3d("splat", point, -10.0)

## A hard drop landing leaves a few tiny secondary spots around the main splat.
func _satellites(pos: Vector3, n: Vector3, size: float, col: Object, speed: float) -> void:
	if size < 0.07 or speed < 3.0:
		return
	var tang := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var bit := n.cross(tang)
	var k := int(clampf(size * 14.0, 1.0, 4.0))
	for i in k:
		var a := randf() * TAU
		var r := size * randf_range(0.5, 1.1)
		var p2 := pos + (tang * cos(a) + bit * sin(a)) * r
		place(p2, n, size * randf_range(0.12, 0.25), "splat", col)

## Arterial wound: a pulsing jet in time with the heart for a few seconds.
## `node` is followed (so a moving character keeps spurting); pos is used when node is null.
func spurt(node: Node3D, local_pos: Vector3, dir: Vector3, strength: float, seconds: float) -> void:
	if _amount() <= 0.0 or _spurts.size() >= 6:
		return
	_spurts.append({"n": node, "lp": local_pos, "d": dir.normalized(), "s": strength, "t": seconds, "ph": 0.55})

func _update_spurts(delta: float) -> void:
	for sp in _spurts:
		sp["t"] = float(sp["t"]) - delta
		sp["ph"] = float(sp["ph"]) + delta
		var raw: Variant = sp["n"]
		if not is_instance_valid(raw):
			sp["t"] = -1.0
			continue
		var node := raw as Node3D
		# one pulse about every 0.55 s, fading as the time runs out
		if float(sp["ph"]) >= 0.55:
			sp["ph"] = 0.0
			var fade := clampf(float(sp["t"]) / 2.0, 0.2, 1.0)
			var pos := node.to_global(sp["lp"])
			var d: Vector3 = sp["d"]
			var cnt := int(8.0 * float(sp["s"]) * fade * clampf(_amount(), 0.3, 2.0))
			for i in cnt:
				var v := (d + Vector3(randf_range(-0.12, 0.12), randf_range(0.05, 0.25), randf_range(-0.12, 0.12))).normalized() * randf_range(2.5, 5.5) * float(sp["s"])
				_spawn_drop(pos, v, randf_range(0.007, 0.014))
			if _sound_cd <= 0.0:
				_sound_cd = 0.1
				Sfx.play3d("wound_squelch", pos, -12.0)
	_spurts = _spurts.filter(func(sp): return float(sp["t"]) > 0.0)

## Single drip from a bleeding wound.
func drip(pos: Vector3, vel: Vector3) -> void:
	if _amount() <= 0.0:
		return
	_spawn_drop(pos, vel + Vector3(randf_range(-0.1, 0.1), -0.2, randf_range(-0.1, 0.1)), randf_range(0.006, 0.012))

## Blood mark directly under a point (ragdoll impacts).
func splat_down(pos: Vector3, size: float) -> void:
	if _amount() <= 0.0:
		return
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.2, pos + Vector3.DOWN * 1.5, Layers.WORLD_ALL)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		place(hit["position"], hit["normal"], size * _amount(), "splat", hit["collider"])

## Growing pool under a lying, bleeding body.
func pool(pos: Vector3, grow: float) -> void:
	if _amount() <= 0.0:
		return
	for p in _pools:
		var d: MeshInstance3D = p[0]
		if is_instance_valid(d) and d.global_position.distance_to(pos) < 0.7 + float(p[1]) * 0.3:
			p[2] = minf(float(p[2]) + grow, 1.6 * clampf(_amount(), 0.5, 1.5))
			return
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.1, pos + Vector3.DOWN * 1.2, Layers.WORLD_ALL)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.6:
		return
	var d2 := place(hit["position"], hit["normal"], 0.15, "pool", hit["collider"])
	_pools.append([d2, 0.15, 0.3])

func bullet_hole(point: Vector3, normal: Vector3, collider: Object) -> void:
	place(point, normal, randf_range(0.035, 0.05), "hole", collider)

func clear_all() -> void:
	for d in _decals:
		if is_instance_valid(d):
			if d.get_parent() != self:
				d.reparent(self)
			d.visible = false
	for i in _decal_info.size():
		_decal_info[i] = {}
	_streaks.clear()
	_pools.clear()
	for i in _max_drops:
		_drops_alive[i] = 0
	_mm.multimesh.visible_instance_count = 0
	_next = 0

func serialize() -> Array:
	var out: Array = []
	for i in _decals.size():
		var info: Dictionary = _decal_info[i]
		if info.is_empty() or not info.get("saved", false):
			continue
		if not is_instance_valid(_decals[i]) or not _decals[i].visible:
			continue
		out.append({"p": SaveSystem.a3(info["p"]), "n": SaveSystem.a3(info["n"]), "s": snappedf(float(info["s"]), 0.001), "k": info["k"]})
		if out.size() >= 300:
			break
	return out

func deserialize(arr: Array) -> void:
	var space := get_world_3d().direct_space_state
	for e in arr:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var p := SaveSystem.v3(e.get("p"))
		var n := SaveSystem.v3(e.get("n"), Vector3.UP)
		var q := PhysicsRayQueryParameters3D.create(p + n * 0.1, p - n * 0.1, Layers.WORLD_ALL)
		var hit := space.intersect_ray(q)
		var col: Object = hit["collider"] if not hit.is_empty() else null
		var k: String = str(e.get("k", "splat"))
		var d := place(p, n, float(e.get("s", 0.2)), k, col)
		if k == "streak":
			# Saved streaks are already full length
			_streaks = _streaks.filter(func(s): return s[0] != d)
