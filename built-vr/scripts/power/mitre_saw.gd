class_name MitreSaw
extends Grabbable
## Mains mitre (chop) saw. Stand it on the bench, lay the timber on its table against the fence, and with your hand on
## the handle (without gripping) pull the trigger: the blade spins up, comes down and cuts the wood on the table at the
## angle the saw is set to. B / Y steps the angle through 0, 15, 22.5, 30, 45 and the same the other way (left and right).
## It cuts wood up to about 24 cm wide and 11 cm deep. Local frame: the fence is along X at the back (-Z), the table's top is Y = 0.06.

const ANGLES := [0.0, 15.0, 22.5, 30.0, 45.0, -15.0, -22.5, -30.0, -45.0]
const TABLE_TOP := 0.06
const TABLE_HALF := Vector2(0.32, 0.22)     # x, z half sizes of the table
const HANDLE_LOCAL := Vector3(0.0, 0.34, 0.12)
const HANDLE_REACH := 0.13
const BLADE_LOCAL := Vector3(0.0, TABLE_TOP, 0.0)
const MAX_WIDTH := 0.24
const MAX_DEPTH := 0.11
const SPIN_UP_S := 0.7
const CHOP_S := 1.1
const WEAR_PER_CUT := 0.012      # a cut through a 4x2; wider and deeper cuts wear it more

var angle_index := 0
var spin := 0.0
var blade := BladeWear.new()
var chop := 0.0            # 0 = blade up, 1 = all the way down
var last_status := ""
var _cut_done := false
var _blade: Node3D
var _head: Node3D
var _label: Label3D
var _snd: AudioStreamPlayer3D
var _btn_prev := false

func _init() -> void:
	super._init()
	add_to_group("noisy")
	mass = 14.0
	smooth_hold = true
	impact_kind = &"tool"
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	var green := ToolModels.material(Color(0.1, 0.45, 0.35), 0.1, 0.5)
	var grey := ToolModels.material(Color(0.28, 0.29, 0.32), 0.4, 0.5)
	var steel := ToolModels.material(Color(0.78, 0.8, 0.83), 0.9, 0.3)
	var black := ToolModels.material(Color(0.1, 0.1, 0.11), 0.1, 0.6)
	ToolModels.box(self, Vector3(0.7, TABLE_TOP, 0.5), Vector3(0, TABLE_TOP * 0.5, 0.0), grey)                 # base and table
	ToolModels.box(self, Vector3(0.7, 0.1, 0.03), Vector3(0, TABLE_TOP + 0.05, -0.235), grey)                  # fence
	ToolModels.box(self, Vector3(0.1, 0.22, 0.1), Vector3(0, 0.17, -0.27), green)                              # column behind
	_head = Node3D.new()
	_head.position = Vector3(0, 0.28, -0.2)
	add_child(_head)
	ToolModels.box(_head, Vector3(0.12, 0.1, 0.34), Vector3(0, 0.04, 0.17), green)                             # motor and arm
	ToolModels.box(_head, Vector3(0.03, 0.06, 0.1), Vector3(0, 0.1, 0.34), black)                              # handle
	ToolModels.box(self, Vector3(0.02, 0.02, 0.02), HANDLE_LOCAL, black)
	_blade = Node3D.new()
	_blade.position = Vector3(0, -0.02, 0.2)
	_head.add_child(_blade)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.125
	cm.bottom_radius = 0.125
	cm.height = 0.003
	disc.mesh = cm
	disc.material_override = steel
	disc.rotation_degrees = Vector3(0, 0, 90)
	_blade.add_child(disc)
	for i in 6:
		var m := ToolModels.box(_blade, Vector3(0.004, 0.02, 0.03), Vector3.ZERO, black)
		var a := i * PI / 3.0
		m.position = Vector3(0, cos(a) * 0.09, sin(a) * 0.09)
		m.rotation.x = -a
	ToolModels.collider_box(self, Vector3(0.7, TABLE_TOP, 0.5), Vector3(0, TABLE_TOP * 0.5, 0))
	ToolModels.collider_box(self, Vector3(0.7, 0.1, 0.03), Vector3(0, TABLE_TOP + 0.05, -0.235))
	ToolModels.collider_box(self, Vector3(0.1, 0.22, 0.1), Vector3(0, 0.17, -0.27))
	_label = ToolModels.status_label(self, Vector3(0, 0.55, 0))
	_label.visible = true
	_snd = Sfx.make_loop(self, &"circ")
	add_to_group("mitre_saws")
	_set_pose()

func angle_deg() -> float:
	return float(ANGLES[angle_index])

func cycle_angle() -> void:
	angle_index = (angle_index + 1) % ANGLES.size()
	_set_pose()

func angle_label() -> String:
	var a := angle_deg()
	if a == 0.0:
		return "0 (square)"
	return "%s%s" % [("%.1f" % absf(a)).trim_suffix(".0"), " left" if a < 0.0 else " right"]

# The blade plane's normal in world space: square cut = along the fence (X), turned about the vertical by the angle.
func plane_normal_world() -> Vector3:
	var a := deg_to_rad(angle_deg())
	return (global_basis * Vector3(cos(a), 0.0, sin(a))).normalized()

func blade_point_world() -> Vector3:
	return to_global(BLADE_LOCAL)

func _set_pose() -> void:
	_head.rotation.y = 0.0
	_head.position.y = lerpf(0.28, 0.1, chop)
	_blade.rotation.x = 0.0
	if _label != null:
		_label.text = "Mitre saw  %s%s" % [angle_label(), ("\n" + last_status) if last_status != "" else ""]

## Pieces on the table that the blade plane passes through.
func pieces_in_cut() -> Array:
	var out: Array = []
	var n := plane_normal_world()
	var p0 := blade_point_world()
	for node in get_tree().get_nodes_in_group("cuttable"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree() or g.is_held():
			continue
		var local := to_local(g.global_position)
		if absf(local.x) > TABLE_HALF.x + 0.5 or absf(local.z) > TABLE_HALF.y + 0.3 or local.y < TABLE_TOP - 0.05 or local.y > TABLE_TOP + 0.4:
			continue
		var n_l := (g.global_basis.transposed() * n).normalized()
		var d_l := n_l.dot(g.global_transform.affine_inverse() * p0)
		var sec := Cutter.solid_of(g).section(n_l, d_l)
		if sec.size() < 3:
			continue
		# the cut must be over the table
		var mid := Vector3.ZERO
		for v in sec:
			mid += g.global_transform * v
		mid /= sec.size()
		var ml := to_local(mid)
		if absf(ml.x) > TABLE_HALF.x or absf(ml.z) > TABLE_HALF.y:
			continue
		out.append(g)
	return out

## Brings the blade through whatever is on the table. Returns the pieces made.
func do_cut() -> Array:
	var made: Array = []
	var n := plane_normal_world()
	var p0 := blade_point_world()
	var any := false
	for item in pieces_in_cut():
		var g: Grabbable = item
		var n_l: Vector3 = (g.global_basis.transposed() * n).normalized()
		var d_l: float = n_l.dot(g.global_transform.affine_inverse() * p0)
		var sec := Cutter.solid_of(g).section(n_l, d_l)
		var width := 0.0
		var top := -INF
		for i in sec.size():
			var wi: Vector3 = g.global_transform * sec[i]
			top = maxf(top, to_local(wi).y - TABLE_TOP)
			for j in range(i + 1, sec.size()):
				width = maxf(width, wi.distance_to(g.global_transform * sec[j]))
		if width > MAX_WIDTH:
			last_status = "Too wide for the blade"
			continue
		if top > MAX_DEPTH:
			last_status = "Too deep for the blade"
			continue
		var pieces := Cutter.cut(g, n, p0)
		if pieces.size() > 0:
			made.append_array(pieces)
			any = true
	if any:
		blade.use(WEAR_PER_CUT * float(made.size() / 2))
		last_status = "Cut %d  (%s)" % [made.size() / 2, blade.label()]
		Sfx.play_at(&"snap", p0, 1.0)
	elif last_status == "":
		last_status = "Nothing on the table under the blade"
	return made

# Is a hand on the handle, pulling the trigger? (the saw can also be held and its holder's trigger used)
func _trigger_down() -> bool:
	if is_held():
		var h := holders[0]
		return h.has_method("trigger_value") and h.trigger_value() > 0.6
	for n in get_tree().get_nodes_in_group("hands"):
		var h := n as Node3D
		if h != null and h.has_method("trigger_value") and h.has_method("held") and h.held() == null \
				and h.global_position.distance_to(to_global(HANDLE_LOCAL)) <= HANDLE_REACH and h.trigger_value() > 0.6:
			return true
	return false

func _reverse_down() -> bool:
	if is_held():
		var h := holders[0]
		return h.has_method("reverse_pressed") and h.reverse_pressed()
	for n in get_tree().get_nodes_in_group("hands"):
		var h2 := n as Node3D
		if h2 != null and h2.has_method("reverse_pressed") and h2.global_position.distance_to(to_global(HANDLE_LOCAL)) <= HANDLE_REACH and h2.reverse_pressed():
			return true
	return false

## Advances the saw by `dt` with the trigger pulled or not (also used directly by tests).
func run(trigger: bool, dt: float) -> Array:
	var made: Array = []
	spin = move_toward(spin, 1.0 if trigger else 0.0, dt / SPIN_UP_S)
	if trigger and spin >= 0.9:
		chop = minf(chop + dt * blade.sharpness() / CHOP_S, 1.0)      # a dull blade takes longer to chop
		if chop >= 1.0 and not _cut_done:
			_cut_done = true
			last_status = ""
			made = do_cut()
	else:
		chop = maxf(chop - dt / (CHOP_S * 0.6), 0.0)
		if chop <= 0.0:
			_cut_done = false
			if not trigger:
				last_status = ""
	_set_pose()
	return made

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	var bmsg := blade.update(self, Vector3(0, TABLE_TOP + 0.08, 0.05), "mitre", dt)
	if bmsg != "":
		last_status = bmsg
	var rev := _reverse_down()
	if rev and not _btn_prev and spin < 0.1:
		cycle_angle()
	_btn_prev = rev
	run(_trigger_down(), dt)
	_blade.rotate_x(spin * 60.0 * dt)
	Sfx.drive(_snd, spin > 0.05, 0.3 + 0.5 * spin, 0.55 + 0.5 * spin)

## How loud it is right now, 0..1 (read by the safety system for hearing muffling).
func noise_now() -> float:
	return spin
