class_name Embedded
extends RefCounted
## A nail or screw driven into a piece of timber. Lives on its host piece (in the host's local space).

static var registry: Array = []

var spec: Dictionary
var host: Grabbable
var entry_local: Vector3      # where it went in, on the host's surface
var axis_local: Vector3       # direction into the wood
var depth_mm := 0.0
var bent_deg := 0.0
var spin := 0.0               # radians the screw has been turned (shown as the slot turning)
var quality := 1.0            # drops for splitting, bending, overdriving
var split := false
var other: Grabbable          # the second piece it has reached through the host (or null)
var found_at_mm := 0.0        # depth at which the shank first met `other`
var scan_mm := 0.0            # how far along the shank has already been checked for a second piece
var node: Node3D              # the visual, a child of the host
var embed_key := ""           # what the cached embed length was worked out for (depth and second piece)
var embed_cache := 0.0
var net_id := 0               # online: the number this fastener has in the shared world (0 = not shared yet)
# bolts only (see Bolts)
var inserting := false        # sliding along its hole
var limit_mm := 0.0           # how far its hole lets it go
var recheck := 0.0
var has_washer := false
var has_nut := false
var nut_turns := 0.0
var stripped := false
var stack_mm := 0.0           # thickness of the pieces the shank passes through
var nut_node: MeshInstance3D
var washer_node: MeshInstance3D

static func create(spec_in: Dictionary, host_in: Grabbable, entry: Vector3, axis: Vector3) -> Embedded:
	prune()
	var e := Embedded.new()
	e.spec = spec_in
	if spec_in.get("kind", "") == "bolt":      # a bolt's strength depends on its nut, so each record has its own numbers
		e.spec = spec_in.duplicate()
		e.spec["base_withdrawal_n"] = float(spec_in["withdrawal_n"])
		e.spec["base_shear_n"] = float(spec_in["shear_n"])
	e.host = host_in
	e.entry_local = entry
	e.axis_local = axis.normalized()
	e.node = FastenerModel.build(spec_in)
	host_in.add_child(e.node)
	var pilot := Holes.pilot_for(host_in, entry, axis, spec_in)
	if spec_in.get("kind", "") == "bolt":
		Bolts.refresh(e)         # in a drilled clearance hole: never splits
	elif not pilot.is_empty():
		e.quality *= float(pilot["factor"])   # a pilot hole: no splitting, hold depends on how well it fits
	else:
		e.split = e._near_edge() and not host_in.is_in_group("connectors")     # pre-punched plate: nothing to split
		if e.split:
			e.quality *= 0.4
	e.update_visual()
	registry.append(e)
	host_in.set_meta("fastener_count", int(host_in.get_meta("fastener_count", 0)) + 1)
	return e

static func prune() -> void:
	registry = registry.filter(func(e): return is_instance_valid(e.host))

static func all_on(g: Grabbable) -> Array:
	return registry.filter(func(e): return e.host == g)

func kind() -> String:
	return spec["kind"]

func length_m() -> float:
	return float(spec["length_mm"]) / 1000.0

func visible_mm() -> float:
	return maxf(float(spec["length_mm"]) - depth_mm, 0.0)

func tip_local() -> Vector3:
	return entry_local + axis_local * (depth_mm / 1000.0)

func head_local() -> Vector3:
	return tip_local() - axis_local * length_m()

func axis_world() -> Vector3:
	return (host.global_basis * axis_local).normalized()

func tip_world() -> Vector3:
	return host.to_global(tip_local())

func head_world() -> Vector3:
	return host.to_global(head_local())

## Nearest-edge distance below 6 mm (nails), 8 mm (screws) or 1.5 x its diameter (fat screws) splits the timber.
func _near_edge() -> bool:
	var solid := Cutter.solid_of(host)
	var limit := 0.006 if spec["kind"] == "nail" else maxf(0.008, float(spec["diameter_mm"]) * 0.0015)
	for f in solid.faces:
		var n := ConvexSolid._normal(f)
		var dist := absf(n.dot(entry_local - f[0]))
		if dist > 1e-4 and dist < limit:   # ignore the face it went in through (distance ~0)
			return true
	return false

func update_visual() -> void:
	if node == null or not is_instance_valid(node):
		return
	var up := Vector3.UP if absf(axis_local.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var basis := Basis.looking_at(axis_local, up)
	if bent_deg > 0.5:
		var side := axis_local.cross(up).normalized()
		basis = Basis(side, deg_to_rad(minf(bent_deg, 80.0))) * basis
	if spin != 0.0:
		basis = Basis(axis_local, spin) * basis
	node.transform = Transform3D(basis, (tip_local() + head_local()) * 0.5)

## Removes it for good (ground off flush): no loose fastener comes back.
func destroy() -> void:
	if spec.get("kind", "") == "bolt" and is_instance_valid(host):
		_drop_hardware()
	var manager := StructureManager.instance
	if manager != null:
		manager.remove_fastener(self)
	if is_instance_valid(node):
		node.queue_free()
	registry.erase(self)
	if is_instance_valid(host):
		var n := int(host.get_meta("fastener_count", 1)) - 1
		host.set_meta("fastener_count", maxi(n, 0))

## Takes it out of the wood and puts a loose fastener back in the world at the head position.
## A nut and washer that were on a bolt come loose as items when the bolt goes.
func _drop_hardware() -> void:
	var parent := host.get_parent()
	if parent == null:
		return
	if has_nut:
		has_nut = false
		var n := Hardware.build("nut", int(spec["diameter_mm"]))
		if n != null:
			parent.add_child(n)
			n.global_position = Bolts.point_at_mm(self, Bolts.nut_at_mm(self))
	if has_washer:
		has_washer = false
		var w := Hardware.build("washer", int(spec["diameter_mm"]))
		if w != null:
			parent.add_child(w)
			w.global_position = Bolts.point_at_mm(self, Bolts.washer_at_mm(self))

func pull_out(parent: Node) -> FastenerItem:
	if spec.get("kind", "") == "bolt":
		_drop_hardware()
	var item := FastenerItem.build(spec["id"])
	var head := head_world()
	var axis := axis_world()
	var manager := StructureManager.instance
	if manager != null:
		manager.remove_fastener(self)
	if is_instance_valid(node):
		node.queue_free()
	registry.erase(self)
	if is_instance_valid(host):
		var n := int(host.get_meta("fastener_count", 1)) - 1
		host.set_meta("fastener_count", maxi(n, 0))
	if item == null:
		return null
	parent.add_child(item)
	var up := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	item.global_transform = Transform3D(Basis.looking_at(axis, up), head + axis * length_m() * 0.5 - axis * 0.0)
	return item
