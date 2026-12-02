class_name FastenerDriver
extends RefCounted
## Geometry for driving fasteners: where a fastener tip touches timber.

const REACH := 0.006

## Finds the timber a tip at `tip_world`, pointing along `dir_world`, is touching (or just inside).
## Returns {} or {host, entry_local, normal_local}.
static func find_host(tip_world: Vector3, dir_world: Vector3, tree: SceneTree) -> Dictionary:
	var best := {}
	var best_d := INF
	for node in tree.get_nodes_in_group("cuttable") + tree.get_nodes_in_group("connectors"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree():
			continue
		if g.global_position.distance_to(tip_world) > 3.6:
			continue
		var solid := Cutter.solid_of(g)
		var inv := g.global_transform.affine_inverse()
		var p := inv * tip_world
		var q := inv * (tip_world + dir_world.normalized() * REACH)
		var entry := Vector3.ZERO
		if solid.contains(p):
			var dir_l := (g.global_transform.basis.transposed() * dir_world).normalized()
			entry = p - dir_l * solid.ray_exit(p, -dir_l)   # back to the surface it came through
		elif solid.contains(q):
			var lo := 0.0
			var hi := 1.0
			for i in 20:
				var mid := (lo + hi) * 0.5
				if solid.contains(p.lerp(q, mid)):
					hi = mid
				else:
					lo = mid
			entry = p.lerp(q, hi)
		else:
			continue
		var d := p.distance_to(entry)
		if d < best_d:
			best_d = d
			best = {"host": g, "entry_local": entry, "normal_local": _surface_normal(solid, entry)}
	return best

static func _surface_normal(solid: ConvexSolid, p: Vector3) -> Vector3:
	var best := Vector3.UP
	var best_d := INF
	for f in solid.faces:
		var n := ConvexSolid._normal(f)
		var dist := absf(n.dot(p - f[0]))
		if dist < best_d:
			best_d = dist
			best = n
	return best

## Angle in degrees between the way a fastener points and straight into the surface.
static func angle_to_surface(dir_local: Vector3, normal_local: Vector3) -> float:
	return rad_to_deg(acos(clampf(dir_local.normalized().dot(-normal_local.normalized()), -1.0, 1.0)))

static func resistance_of(g: Grabbable) -> float:
	return float(MaterialDB.get_material(g.get_meta("material_id", "")).get("cutting_resistance", 0.5))

## Wood holding factor for fasteners in this piece.
static func wood_factor(g: Grabbable) -> float:
	return float(MaterialDB.get_material(g.get_meta("material_id", "")).get("fastener_factor", 1.0))
