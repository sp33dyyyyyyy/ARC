class_name Crown
extends RefCounted
## The leafy top of a tree: a visual mesh, a convex hull and some mass that ride along with whichever piece of the
## trunk holds it up. Cutting the trunk moves the crown to the piece it is nearest to.

static func make(mesh: Mesh, points: PackedVector3Array, centre_local: Vector3, mass: float, mat: Material) -> Dictionary:
	return {"mesh": mesh, "points": points, "centre": centre_local, "mass": mass, "mat": mat}

## Puts the crown on `body` at `local_xf` (the crown's own space -> the body's local space).
static func attach(body: Grabbable, data: Dictionary, local_xf: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Crown"
	mi.mesh = data["mesh"]
	mi.material_override = data["mat"]
	mi.transform = local_xf
	body.add_child(mi)
	var pts := PackedVector3Array()
	for p in data["points"]:
		pts.append(local_xf * p)
	var cs := CollisionShape3D.new()
	cs.name = "CrownShape"
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	cs.shape = shape
	body.add_child(cs)
	body.mass += float(data["mass"])
	body.set_meta("crown", data)

## World position of the crown's middle, given the transform it sits at.
static func centre_world(data: Dictionary, world_xf: Transform3D) -> Vector3:
	return world_xf * (data["centre"] as Vector3)
