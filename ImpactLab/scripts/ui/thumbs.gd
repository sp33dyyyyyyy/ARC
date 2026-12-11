class_name Thumbs
extends Node
## Renders small preview images of every sandbox item. Items are rendered one at a time
## in a private transparent SubViewport the first time a menu asks for them, then cached.

signal ready_id(id: String)

const SIZE := 192

var _cache: Dictionary = {}
var _queue: Array[String] = []
var _busy := false
var _vp: SubViewport
var _stage: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE, SIZE)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.audio_listener_enable_3d = false
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.76)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 35, 0)
	key.light_energy = 1.3
	_vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -140, 0)
	fill.light_energy = 0.5
	_vp.add_child(fill)
	_stage = Node3D.new()
	_vp.add_child(_stage)

func has_texture(id: String) -> bool:
	return _cache.has(id)

## Returns the cached thumbnail or null; the first call queues the render.
func get_texture(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	if not (id in _queue):
		_queue.append(id)
		_pump.call_deferred()
	return null

func _pump() -> void:
	if _busy or _queue.is_empty():
		return
	_busy = true
	while not _queue.is_empty():
		var id: String = _queue.pop_front()
		await _render(id)
	_busy = false

func _render(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		_cache[id] = null
		return
	var node := _make(id)
	if node == null:
		_cache[id] = null
		return
	for c in _stage.get_children():
		c.queue_free()
	_stage.add_child(node)
	var box := _bounds(node)
	var centre := box.get_center()
	var radius := maxf(box.size.length() * 0.5, 0.05)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.01
	cam.far = 100.0
	_vp.add_child(cam)
	cam.current = true
	var dir := Vector3(0.75, 0.5, 1.0).normalized()
	var dist := radius / sin(deg_to_rad(cam.fov * 0.5)) * 0.92
	cam.position = centre + dir * dist
	cam.look_at(centre, Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	if img:
		_cache[id] = ImageTexture.create_from_image(img)
	else:
		_cache[id] = null
	cam.queue_free()
	node.queue_free()
	ready_id.emit(id)

func _make(id: String) -> Node3D:
	var def := ItemDB.get_def(id)
	match str(def.get("kind", "")):
		"prop":
			var p := Prop.create(id)
			p.freeze = true
			p.collision_layer = 0
			p.collision_mask = 0
			p.set_physics_process(false)
			for g in ["sim_body", "spawnable", "prop"]:
				p.remove_from_group(g)
			return p
		"target":
			var t := RangeTarget.create_spawned(id, str(def.get("target", "paper")))
			t.collision_layer = 0
			t.set_physics_process(false)
			return t
		"npc":
			var holder := Node3D.new()
			var rig := NpcRig.new()
			holder.add_child(rig)
			var app: Dictionary = {"female": id == "npc_passive", "skin": Color(0.87, 0.68, 0.55), "shirt": Color(0.2, 0.3, 0.5), "pants": Color(0.15, 0.15, 0.2),
				"hair": Color(0.15, 0.1, 0.07), "height": 1.0, "build": 1.0}
			if str(def.get("npc_kind", "")) == "hostile":
				app["shirt"] = Color(0.12, 0.12, 0.12)
			if str(def.get("npc_kind", "")) == "dummy":
				app["dummy"] = true
			rig.build(app, null)
			return holder
		"rope", "weapon", "medical", "tool":
			var m := Models.build(id)
			if m == null:
				return null
			if str(def.get("kind", "")) in ["weapon"] and id == "pistol":
				m.rotation_degrees = Vector3(0, 90, 0)
			elif id == "knife" or id == "bat":
				m.rotation_degrees = Vector3(0, 90, 0)
			return m
	return null

func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh:
			var mi := cur as MeshInstance3D
			var a := _to_stage(mi) * mi.mesh.get_aabb()
			out = a if first else out.merge(a)
			first = false
		for c in cur.get_children():
			stack.append(c)
	return out if not first else AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))

func _to_stage(mi: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = mi
	while cur != null and cur != _stage:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
