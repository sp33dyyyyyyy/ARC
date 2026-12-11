class_name ModelLib
extends RefCounted
## Loads premade glTF models (Poly Haven, CC0 - see ASSET_LICENCES.md), caches
## the scenes, and fits them to a target size so they match physics shapes.

const DIR := "res://assets/models/"
static var _cache: Dictionary = {}

static func exists(id: String) -> bool:
	return ResourceLoader.exists("%s%s/%s.gltf" % [DIR, id, id])

static func scene(id: String) -> PackedScene:
	if _cache.has(id):
		return _cache[id]
	var path := "%s%s/%s.gltf" % [DIR, id, id]
	var ps: PackedScene = load(path) if ResourceLoader.exists(path) else null
	_cache[id] = ps
	return ps

## Instantiates the model. If `fit` is non-zero the model is uniformly scaled so
## it fits inside that size, and centred on `align` (Vector3 anchor in 0..1 of the box).
static func make(id: String, fit: Vector3 = Vector3.ZERO, align: Vector3 = Vector3(0.5, 0.5, 0.5)) -> Node3D:
	var ps := scene(id)
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	var holder := Node3D.new()
	holder.name = id
	holder.add_child(inst)
	for mi in _meshes(inst):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if fit != Vector3.ZERO:
		var box := aabb_of(inst)
		if box.size.x > 0.0001 and box.size.y > 0.0001 and box.size.z > 0.0001:
			var s := minf(fit.x / box.size.x, minf(fit.y / box.size.y, fit.z / box.size.z))
			inst.scale = Vector3.ONE * s
			var a := box.position + box.size * align
			inst.position = -a * s
	return holder

static func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out

static func aabb_of(root: Node3D) -> AABB:
	var first := true
	var box := AABB()
	for mi in _meshes(root):
		var local := _to_root(mi, root)
		var b := local * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

static func _to_root(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t
