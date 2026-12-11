class_name IndustrialDoor
extends AnimatableBody3D
## Heavy industrial door (sliding gate or roller shutter). Opens automatically
## when a character comes close, or can be held open with the Interact button.

var size := Vector3(3.0, 3.0, 0.2)
var kind := "slide"            # "slide" (sideways) or "roller" (upwards)
var open_amount := 0.0
var held_open := false
var auto_open := true
var _present := 0
var _linger := 0.0
var _home := Vector3.ZERO
var _travel := Vector3.ZERO
var _sound_cd := 0.0
var _sensor: Area3D

static func create(sz: Vector3, k: String = "slide", yaw_deg: float = 0.0) -> IndustrialDoor:
	var d := IndustrialDoor.new()
	d.size = sz
	d.kind = k
	d.rotation_degrees = Vector3(0, yaw_deg, 0)
	d.collision_layer = Layers.WORLD
	d.collision_mask = 0
	d.sync_to_physics = true
	d.set_meta("surface", "metal")
	d.add_to_group("map_fixture")
	d.add_to_group("door")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	d.add_child(cs)
	var steel := Mats.pbr("shutter" if k == "roller" else "corrugated")
	var panel := MeshKit.box(sz)
	var mi := MeshKit.add(d, panel, steel)
	# ribs / frame strips for readability
	var frame := Mats.paint(Color(0.14, 0.15, 0.16), 0.5, 0.8)
	MeshKit.add(d, MeshKit.box(Vector3(sz.x + 0.02, 0.14, sz.z + 0.06)), frame, Vector3(0, sz.y * 0.5 - 0.07, 0))
	MeshKit.add(d, MeshKit.box(Vector3(sz.x + 0.02, 0.14, sz.z + 0.06)), frame, Vector3(0, -sz.y * 0.5 + 0.07, 0))
	if k == "slide":
		MeshKit.add(d, MeshKit.box(Vector3(0.14, sz.y, sz.z + 0.06)), frame, Vector3(sz.x * 0.5 - 0.07, 0, 0))
		MeshKit.add(d, MeshKit.box(Vector3(0.14, sz.y, sz.z + 0.06)), frame, Vector3(-sz.x * 0.5 + 0.07, 0, 0))
		# hazard stripe along the leading edge
		var haz := Mats.m("hazard")
		MeshKit.add(d, MeshKit.box(Vector3(0.22, sz.y * 0.9, sz.z + 0.07)), haz, Vector3(sz.x * 0.5 - 0.3, 0, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	d._sensor = Area3D.new()
	d._sensor.collision_layer = 0
	d._sensor.collision_mask = Layers.PLAYER | Layers.NPC
	d._sensor.monitorable = false
	var sc := CollisionShape3D.new()
	var ss := BoxShape3D.new()
	ss.size = Vector3(sz.x + 1.2, minf(sz.y, 3.2), 5.0)
	sc.shape = ss
	d._sensor.add_child(sc)
	d.add_child(d._sensor)
	d._sensor.body_entered.connect(func(_b):
		d._present += 1
		d.set_physics_process(true))
	d._sensor.body_exited.connect(func(_b): d._present = maxi(d._present - 1, 0))
	return d

func _ready() -> void:
	_home = position
	if kind == "roller":
		_travel = Vector3(0, size.y - 0.1, 0)
	else:
		_travel = basis.x * (size.x - 0.15)
	# The sensor must stay put while the door moves
	var par := get_parent()
	if par and _sensor:
		var sensor_xf := transform
		remove_child(_sensor)
		par.add_child(_sensor)
		_sensor.transform = sensor_xf

func is_open() -> bool:
	return open_amount > 0.5

func interact_label() -> String:
	return "Close door" if held_open else "Hold open"

func interact() -> String:
	held_open = not held_open
	set_physics_process(true)
	return "Door held open" if held_open else "Door set to automatic"

func _physics_process(delta: float) -> void:
	var rd := Game.real_delta(delta)
	if _present > 0 and auto_open:
		_linger = 2.5
	_linger = maxf(_linger - rd, 0.0)
	var want := 1.0 if (held_open or _linger > 0.0) else 0.0
	var speed := (1.9 if kind == "slide" else 1.5) / maxf(_travel.length(), 0.5)
	var prev := open_amount
	open_amount = move_toward(open_amount, want, speed * rd)
	if absf(open_amount - prev) > 0.0001:
		position = _home + _travel * open_amount
		_sound_cd -= rd
		if _sound_cd <= 0.0:
			_sound_cd = 0.45
			Sfx.play3d("door_slide", global_position, -8.0, 1.0)
	elif prev != open_amount:
		position = _home + _travel * open_amount
	# a closed (or fully open) door with nobody near it sleeps until the sensor or the player wakes it
	if open_amount == want and _present == 0 and _linger <= 0.0 and not held_open:
		set_physics_process(false)
