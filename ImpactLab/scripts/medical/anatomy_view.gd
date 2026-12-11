class_name AnatomyView
extends RefCounted
## Anatomy inspection for one NPC. Builds the internal structures from AnatomyDB as batched
## meshes (one per rig bone and layer) parented to the NPC's own bone visuals, so they follow
## animation and ragdolls. Meshes only exist while an inspection is open.
##
## Two rendering modes:
##   anatomy - "enhanced anatomical visualisation": coloured tissue, optional clinical colour
##             coding of findings, per-layer visibility and opacity.
##   xray    - "realistic radiograph": greyscale additive density image of bone (and faint
##             organs); fractures are drawn as dark gaps, dislocations as displaced joints and
##             retained fragments as bright dots. Soft-tissue injury is deliberately invisible.
##
## Everything lives on render layer INSPECT_LAYER so an inspection camera can show only the
## patient against a clean backdrop.

const INSPECT_LAYER := 1 << 19
const CLR_NORMAL := Color(0.74, 0.76, 0.78)

var npc: Npc
var mode := "anatomy"            # anatomy | xray
var view := "combined"
var layers := {"skin": true, "skeleton": true, "joint": true, "muscle": true, "nerve": true, "vessel": true, "organ": true}
var opacity := 1.0
var skin_opacity := 0.12
var clinical_colours := true
var quality := 1
var selected := ""
var highlight := true            # X-ray: highlight fractures with a coloured glow

var _containers: Dictionary = {}        # bone -> Node3D
var _instances: Dictionary = {}         # "bone|layer" -> MeshInstance3D
var _marker: MeshInstance3D
var _stamp := -1
var _mats: Dictionary = {}
var _body_nodes: Array = []             # [MeshInstance3D, original layers]
var _built_mode := ""
var _t := 0.0
var _frag_left := 0
var _split_seen := 0
static var _unit: Dictionary = {}

# ------------------------------------------------------------------ attach / detach

func attach(n: Npc) -> void:
	detach()
	npc = n
	quality = clampi(int(Settings.g("anat_quality", 1)), 0, 2)
	highlight = bool(Settings.g("xray_highlight", true))
	for b in NpcRig.BONES:
		var c := Node3D.new()
		c.name = "anatomy"
		(npc.rig.vis[b] as Node3D).add_child(c)
		_containers[b] = c
	# body meshes join the inspection layer so a camera that only sees INSPECT_LAYER still shows them
	_collect_body(npc.rig)
	if _shader_s == null:
		_material("skin")
	_skin_mat = ShaderMaterial.new()
	_skin_mat.shader = _shader_s
	_skin_mat.set_shader_parameter("alpha", skin_opacity)
	for e in _body_nodes:
		var g := e[0] as GeometryInstance3D
		g.layers |= INSPECT_LAYER
		e.append(g.material_override)
		g.material_override = _skin_mat
	_marker = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 12
	sm.rings = 6
	_marker.mesh = sm
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(1, 1, 1, 0.35)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.no_depth_test = true
	_marker.material_override = mm
	_marker.layers = INSPECT_LAYER
	_marker.visible = false
	_marker.top_level = true
	npc.add_child(_marker)
	_stamp = -1
	rebuild()

func detach() -> void:
	for b in _containers:
		var c: Node3D = _containers[b]
		if is_instance_valid(c):
			c.queue_free()
	_containers.clear()
	_instances.clear()
	for e in _body_nodes:
		if is_instance_valid(e[0]):
			(e[0] as GeometryInstance3D).layers = int(e[1])
			(e[0] as GeometryInstance3D).material_override = e[2]
			(e[0] as GeometryInstance3D).visible = true
	_body_nodes.clear()
	if is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null
	npc = null

func _collect_body(rig: NpcRig) -> void:
	_body_nodes.clear()
	for b in NpcRig.BONES:
		_collect_meshes(rig.vis[b], _body_nodes)

func _collect_meshes(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Hitbox or c.name == "anatomy" or c.is_in_group("inj_vis") or c.is_queued_for_deletion():
			continue
		if c is GeometryInstance3D:
			out.append([c, (c as GeometryInstance3D).layers])
		_collect_meshes(c, out)

# ------------------------------------------------------------------ settings

func set_view(v: String) -> void:
	view = v
	var on := AnatomyDB.layers_for_view(v)
	for l in AnatomyDB.LAYERS:
		if l != "skin":
			layers[l] = l in on
	layers["skin"] = true
	if v == "external":
		skin_opacity = 1.0
	elif skin_opacity > 0.5:
		skin_opacity = 0.12
	_refresh_visibility()

func set_mode(m: String) -> void:
	mode = m
	_stamp = -1
	rebuild()

func set_layer(l: String, on: bool) -> void:
	layers[l] = on
	_refresh_visibility()

func set_opacity(v: float) -> void:
	opacity = v
	_stamp = -1
	_mats.clear()
	rebuild()

func set_skin_opacity(v: float) -> void:
	skin_opacity = v
	_refresh_visibility()

# ------------------------------------------------------------------ build

## Rebuilds meshes when the patient or settings changed (cheap check, throttled by the caller).
func update(delta: float) -> void:
	if npc == null or not is_instance_valid(npc):
		return
	_t += delta
	if _t < 0.4:
		return
	_t = 0.0
	if npc.rig.split_count != _split_seen:
		_split_seen = npc.rig.split_count
		_adopt_new_body()
	var st := _patient_stamp()
	if st != _stamp:
		rebuild()

## Limbs split lazily when a fracture first bends them: give the new meshes the inspection skin too.
func _adopt_new_body() -> void:
	var fresh: Array = []
	_collect_body(npc.rig)    # rebuilds _body_nodes with raw layers; re-apply skin below
	fresh = _body_nodes.duplicate()
	_body_nodes.clear()
	for e in fresh:
		var g := e[0] as GeometryInstance3D
		if g.material_override == _skin_mat:
			continue
		g.layers |= INSPECT_LAYER
		e.append(g.material_override)
		g.material_override = _skin_mat
		_body_nodes.append(e)
	_refresh_visibility()

func _patient_stamp() -> int:
	var p := npc.health.patient
	var h := hash([p.frac.size(), p.disloc.values(), p.integ.size(), p.fragments.size(), snappedf(p.pneumo["l"], 0.1), snappedf(p.pneumo["r"], 0.1),
		selected, mode, clinical_colours, snappedf(opacity, 0.05), view, quality])
	var tot := 0.0
	for k in p.integ:
		tot += float(p.integ[k])
	for k in p.frac_progress:
		tot += float(p.frac_progress[k]) * 3.0
	for k in p.fx:
		var r: Dictionary = p.fx[k]
		tot += (r["disp"] as Vector3).length() * 600.0 + (r["ang"] as Vector2).length() * 2.0 + absf(float(r["twist"])) * 0.5 + float(r["collapse"]) * 30.0
		tot += (7.0 if bool(r["fixed"]) else 0.0) + (3.0 if str(r["type"]) == "comminuted" else 0.0)
	return h ^ int(tot * 50.0) ^ int(Settings.g("max_fragments", 24)) ^ (1 if highlight else 0)

func rebuild() -> void:
	if npc == null:
		return
	_stamp = _patient_stamp()
	for k in _instances:
		if is_instance_valid(_instances[k]):
			(_instances[k] as Node).queue_free()
	_instances.clear()
	var p := npc.health.patient
	var hs := npc.rig.hs
	var bw := npc.rig.bw
	var sc := Vector3(bw, hs, bw)
	var buckets: Dictionary = {}       # key -> {"v","n","c","i"} accumulators
	_frag_left = int(Settings.g("max_fragments", 24))
	for d in AnatomyDB.all():
		var layer := AnatomyDB.layer_of(d)
		if layer == "skin":
			continue
		if mode == "xray" and not _xray_visible(d):
			continue
		var key := "%s|%s" % [d["bone"], layer]
		if not buckets.has(key):
			buckets[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
		_add_structure(buckets, buckets[key], d, p, sc)
	if mode == "xray":
		for f in p.fragments:
			var reg := str(f["region"])
			var bone := str(AnatomyDB.REGION_BONE.get(reg, "spine"))
			var key2 := "%s|skeleton" % bone
			if not buckets.has(key2):
				buckets[key2] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
			var rp := f.get("pos", Vector3(0.0, 0.0, 0.0)) as Vector3
			_append(buckets[key2], _prim("sph"), Transform3D(Basis.from_scale(Vector3(0.006, 0.006, 0.006)), rp), Color(1, 1, 1))
	for key in buckets:
		var parts := (key as String).split("|")
		var acc: Dictionary = buckets[key]
		if (acc["v"] as PackedVector3Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = acc["v"]
		arrays[Mesh.ARRAY_NORMAL] = acc["n"]
		arrays[Mesh.ARRAY_COLOR] = acc["c"]
		arrays[Mesh.ARRAY_INDEX] = acc["i"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = _material(parts[1])
		mi.layers = INSPECT_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(_containers[parts[0]] as Node3D).add_child(mi)
		_instances[key] = mi
	_built_mode = mode
	_refresh_visibility()

func _xray_visible(d: Dictionary) -> bool:
	return d["system"] == "skeleton" or d["id"] in ["heart", "lung_l", "lung_r"]

const SHADER_ANATOMY := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
void fragment() {
	vec3 n = normalize(NORMAL);
	float l = 0.42 + 0.58 * max(dot(n, normalize(vec3(0.35, 0.55, 0.75))), 0.0);
	float rim = pow(1.0 - clamp(abs(dot(n, normalize(VIEW))), 0.0, 1.0), 2.0) * 0.18;
	ALBEDO = COLOR.rgb * l + vec3(rim);
}
"""
const SHADER_ANATOMY_A := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, blend_mix;
uniform float alpha = 1.0;
void fragment() {
	vec3 n = normalize(NORMAL);
	float l = 0.42 + 0.58 * max(dot(n, normalize(vec3(0.35, 0.55, 0.75))), 0.0);
	float rim = pow(1.0 - clamp(abs(dot(n, normalize(VIEW))), 0.0, 1.0), 2.0) * 0.18;
	ALBEDO = COLOR.rgb * l + vec3(rim);
	ALPHA = alpha;
}
"""
const SHADER_SKIN := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
uniform float alpha = 0.12;
uniform vec3 tint = vec3(0.86, 0.66, 0.55);
void fragment() {
	float f = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	ALBEDO = tint + vec3(0.25) * f;
	ALPHA = clamp(alpha * (0.35 + 1.4 * f * f), 0.0, 1.0);
}
"""
const SHADER_HL := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
void fragment() {
	float f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.6);
	ALBEDO = COLOR.rgb * (0.12 + 0.7 * f);
	ALPHA = 1.0;
}
"""
const SHADER_XRAY := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float gain = 0.5;
void fragment() {
	float t = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 0.6) * 0.75 + 0.25;
	float sat = abs(COLOR.r - COLOR.g) + abs(COLOR.g - COLOR.b);
	vec3 base = mix(vec3(0.78, 0.9, 1.0) * COLOR.r, COLOR.rgb, step(0.05, sat));
	ALBEDO = base * t * gain;
	ALPHA = 1.0;
}
"""
static var _shader_a: Shader
static var _shader_aa: Shader
static var _shader_x: Shader
static var _shader_s: Shader
static var _shader_h: Shader
var _skin_mat: ShaderMaterial

func _material(layer: String) -> Material:
	var key := "%s|%s|%.2f" % [mode, layer, opacity]
	if _mats.has(key):
		return _mats[key]
	if _shader_a == null:
		_shader_a = Shader.new()
		_shader_a.code = SHADER_ANATOMY
		_shader_aa = Shader.new()
		_shader_aa.code = SHADER_ANATOMY_A
		_shader_s = Shader.new()
		_shader_s.code = SHADER_SKIN
		_shader_x = Shader.new()
		_shader_x.code = SHADER_XRAY
		_shader_h = Shader.new()
		_shader_h.code = SHADER_HL
	var m := ShaderMaterial.new()
	if layer == "hl":
		m.shader = _shader_h
	elif mode == "xray":
		m.shader = _shader_x
		m.set_shader_parameter("gain", 0.35 + opacity * 0.5)
	else:
		if opacity >= 0.99:
			m.shader = _shader_a
		else:
			m.shader = _shader_aa
			m.set_shader_parameter("alpha", opacity)
	_mats[key] = m
	return m

func _refresh_visibility() -> void:
	if npc == null:
		return
	for key in _instances:
		var layer: String = (key as String).split("|")[1]
		var mi: MeshInstance3D = _instances[key]
		if layer == "hl":
			mi.visible = mode == "xray" and highlight
		elif mode == "xray":
			mi.visible = true
		else:
			mi.visible = bool(layers.get(layer, false))
	var xray := mode == "xray"
	if _skin_mat:
		_skin_mat.set_shader_parameter("alpha", skin_opacity)
	for e in _body_nodes:
		if not is_instance_valid(e[0]):
			continue
		var g: GeometryInstance3D = e[0]
		if is_instance_valid(g):
			g.visible = not xray and bool(layers.get("skin", true)) and skin_opacity > 0.02

# ------------------------------------------------------------------ geometry

func _prim(shape: String) -> Dictionary:
	var key := "%s%d" % [shape, quality]
	if _unit.has(key):
		return _unit[key]
	var mesh: Mesh
	var seg: int = [6, 8, 12][quality]
	var rings: int = [3, 4, 6][quality]
	match shape:
		"cap":
			var cm := CapsuleMesh.new()
			cm.radius = 0.5
			cm.height = 2.0
			cm.radial_segments = seg
			cm.rings = rings
			mesh = cm
		"sph":
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = seg
			sm.rings = rings
			mesh = sm
		_:
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE
			mesh = bm
	var arr: Array = (mesh as PrimitiveMesh).get_mesh_arrays()
	var out := {"v": arr[Mesh.ARRAY_VERTEX], "n": arr[Mesh.ARRAY_NORMAL], "i": arr[Mesh.ARRAY_INDEX]}
	_unit[key] = out
	return out

func _append(acc: Dictionary, prim: Dictionary, xf: Transform3D, col: Color) -> void:
	var v: PackedVector3Array = prim["v"]
	var n: PackedVector3Array = prim["n"]
	var idx: PackedInt32Array = prim["i"]
	var av: PackedVector3Array = acc["v"]
	var an: PackedVector3Array = acc["n"]
	var ac: PackedColorArray = acc["c"]
	var ai: PackedInt32Array = acc["i"]
	var base := av.size()
	var nb := xf.basis.inverse().transposed()
	for i in v.size():
		av.append(xf * v[i])
		an.append((nb * n[i]).normalized())
		ac.append(col)
	for i in idx:
		ai.append(base + i)
	acc["v"] = av
	acc["n"] = an
	acc["c"] = ac
	acc["i"] = ai

func _xf_for(d: Dictionary, sc: Vector3, offset: Vector3 = Vector3.ZERO, length_scale: float = 1.0) -> Transform3D:
	var pos := (d["pos"] as Vector3) + offset
	pos = Vector3(pos.x * sc.x, pos.y * sc.y, pos.z * sc.z)
	var r := d["rot"] as Vector3
	var b := Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))
	var sz := d["size"] as Vector3
	var s: Vector3
	match str(d["shape"]):
		"cap": s = Vector3(sz.x * 2.0 * sc.x, sz.y * 0.5 * sc.y * length_scale, sz.x * 2.0 * sc.x)
		"sph": s = Vector3(sz.x * sc.x, sz.y * sc.y, sz.z * sc.x)
		_: s = Vector3(sz.x * sc.x, sz.y * sc.y, sz.z * sc.x)
	return Transform3D(b * Basis.from_scale(s), pos)

func _add_structure(buckets: Dictionary, acc: Dictionary, d: Dictionary, p: Patient, sc: Vector3) -> void:
	var id: String = d["id"]
	var st := p.structure_state(id)
	var shape: String = d["shape"]
	var col := _colour(d, st)
	if id == selected:
		col = col.lightened(0.45)
	var prim := _prim(shape)
	var fxr: Dictionary = p.fx.get(id, {}) if str(d["system"]) == "skeleton" else {}
	if not fxr.is_empty() and int(p.frac.get(id, 0)) > 0:
		_add_fracture_visual(buckets, acc, d, p, sc, col, fxr)
		if shape == "cap":
			return
	var xf := _xf_for(d, sc)
	if str(d["system"]) == "joint" and d.has("joint") and p.disloc.get(str(d["joint"]), false):
		xf.origin += Vector3(0.02 * sc.x, -0.015 * sc.y, -0.02 * sc.x)
	if mode == "xray" and shape == "sph" and (id == "lung_l" or id == "lung_r"):
		var pn := float(p.pneumo[id.substr(5, 1)])
		xf = xf.scaled_local(Vector3(1, 1 - 0.45 * pn, 1))
	_append(acc, prim, xf, col)
	if not fxr.is_empty() and int(p.frac.get(id, 0)) > 0:
		# crack across a flat, short or curved bone (ribs, skull, hand...): a thin dark slab
		var crack := Color(0.02, 0.02, 0.02) if mode == "xray" else Color(0.15, 0.0, 0.0)
		var cb := xf.basis.orthonormalized() * Basis(Vector3.BACK, deg_to_rad(float(fxr["tilt"])))
		_append(acc, _prim("box"), Transform3D(cb * Basis.from_scale(Vector3(0.05, 0.003, 0.05)), xf.origin), crack)

## A fractured bone is drawn as real pieces (BoneGeo) at their simulated displacement, plus
## a plate and screws when it has been surgically fixed and a coloured glow in X-ray highlight mode.
func _add_fracture_visual(buckets: Dictionary, acc: Dictionary, d: Dictionary, p: Patient, sc: Vector3, col: Color, fxr: Dictionary) -> void:
	var id: String = d["id"]
	var type := str(fxr["type"])
	var tcol: Color = BoneMech.TYPE_COLOURS[type]
	var pcol := col
	if mode == "anatomy" and clinical_colours:
		pcol = tcol if id != selected else tcol.lightened(0.4)
	var rr := d["rot"] as Vector3
	var sz := d["size"] as Vector3
	var pos := d["pos"] as Vector3
	var base := Transform3D(Basis.from_euler(Vector3(deg_to_rad(rr.x), deg_to_rad(rr.y), deg_to_rad(rr.z))), Vector3(pos.x * sc.x, pos.y * sc.y, pos.z * sc.z))
	var L := sz.y * sc.y
	var R := sz.x * sc.x
	var py := L * 0.5 - L * float(fxr["pos"])
	var site := base * Vector3(0.0, py, 0.0)
	if str(d["shape"]) == "cap":
		var segs: int = [6, 8, 12][quality]
		var want: int = (fxr["shards"] as Array).size()
		var use := clampi(_frag_left - 2, 0, want)
		_frag_left -= 2 + use
		for pc in BoneGeo.fractured(L, R, fxr, segs, use):
			var c := pcol if pc["key"] == "bone" else pcol.darkened(0.12)
			_append(acc, pc["prim"], base, c)
		if bool(fxr["fixed"]):
			var steel := Color(1.0, 1.0, 1.0) if mode == "xray" else Color(0.72, 0.78, 0.86)
			for pl in BoneGeo.plate(L, R, fxr):
				_append(acc, _prim("box") if pl.has("box") else _prim("sph"), base * (pl["box"] if pl.has("box") else pl["sph"]), steel)
	if mode == "xray" and highlight:
		var hkey := "%s|hl" % d["bone"]
		if not buckets.has(hkey):
			buckets[hkey] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
		var hr := maxf(R * 2.8, 0.025)
		_append(buckets[hkey], _prim("sph"), Transform3D(Basis.from_scale(Vector3(hr, hr, hr)), site), tcol)

func _colour(d: Dictionary, st: Dictionary) -> Color:
	var sev := int(st.get("severity", 0))
	var kind := str(st.get("kind", "normal"))
	if mode == "xray":
		var dens := 0.9
		var sysid: String = d["system"]
		if sysid != "skeleton":
			dens = 0.16 if d["id"] == "heart" else 0.05
		elif str(d["id"]).begins_with("ribs") or str(d["id"]) == "skull":
			dens = 0.55
		return Color(dens, dens, dens)
	if clinical_colours:
		if sev == 0:
			return _tissue_colour(d)
		match kind:
			"fracture": return Color(1.0, 0.18, 0.32)
			"dislocation": return Color(0.75, 0.25, 1.0)
		return [CLR_NORMAL, Color(1.0, 0.82, 0.2), Color(1.0, 0.5, 0.1), Color(0.95, 0.12, 0.1)][clampi(sev, 0, 3)]
	var base := _tissue_colour(d)
	if sev > 0:
		base = base.lerp(Color(0.8, 0.05, 0.05), 0.25 * sev)
	return base

func _tissue_colour(d: Dictionary) -> Color:
	var id: String = d["id"]
	match str(d["system"]):
		"skeleton": return Color(0.93, 0.9, 0.8)
		"muscle": return Color(0.62, 0.17, 0.15)
		"tendon": return Color(0.9, 0.86, 0.72)
		"nerve": return Color(0.96, 0.86, 0.25)
		"ligament": return Color(0.86, 0.86, 0.8)
		"joint": return Color(0.7, 0.78, 0.88)
		"vessel": return Color(0.82, 0.1, 0.1) if d.get("artery", false) or id == "aorta" else Color(0.2, 0.3, 0.78)
		"organ":
			if id.begins_with("lung"): return Color(0.92, 0.62, 0.64)
			if id == "heart": return Color(0.72, 0.1, 0.16)
			if id == "liver": return Color(0.42, 0.13, 0.09)
			if id.begins_with("kidney"): return Color(0.55, 0.2, 0.18)
			if id == "spleen": return Color(0.5, 0.18, 0.35)
			if id.begins_with("brain"): return Color(0.88, 0.72, 0.74)
			return Color(0.82, 0.55, 0.5)
	return Color(0.8, 0.6, 0.55)

# ------------------------------------------------------------------ selection

## World position of a structure (follows animation and ragdoll).
func world_pos(id: String) -> Vector3:
	var d := AnatomyDB.get_def(id)
	if d.is_empty() or npc == null:
		return Vector3.ZERO
	var sc := Vector3(npc.rig.bw, npc.rig.hs, npc.rig.bw)
	var pos := d["pos"] as Vector3
	return (npc.rig.vis[d["bone"]] as Node3D).to_global(Vector3(pos.x * sc.x, pos.y * sc.y, pos.z * sc.z))

## Structure under the ray (origin, direction), among the visible layers. Returns "" if none.
func pick(origin: Vector3, dir: Vector3) -> String:
	if npc == null:
		return ""
	var best := ""
	var best_score := 1e9
	var sc := Vector3(npc.rig.bw, npc.rig.hs, npc.rig.bw)
	for d in AnatomyDB.all():
		var layer := AnatomyDB.layer_of(d)
		if layer == "skin":
			continue
		if mode == "xray":
			if not _xray_visible(d):
				continue
		elif not bool(layers.get(layer, false)):
			continue
		var vis: Node3D = npc.rig.vis[d["bone"]]
		var pos := d["pos"] as Vector3
		var c := vis.to_global(Vector3(pos.x * sc.x, pos.y * sc.y, pos.z * sc.z))
		var radius := float(d["radius"]) * sc.y
		var dist := 0.0
		if str(d["shape"]) == "cap":
			var r := d["rot"] as Vector3
			var axis := vis.global_basis * (Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z))) * Vector3.UP)
			var half := (d["size"] as Vector3).y * 0.5 * sc.y
			dist = _ray_segment_dist(origin, dir, c - axis.normalized() * half, c + axis.normalized() * half)
			radius = maxf((d["size"] as Vector3).x * sc.x * 1.6, 0.012)
		else:
			var to := c - origin
			var t := maxf(to.dot(dir), 0.0)
			dist = (to - dir * t).length()
		if dist > radius * 1.25 + 0.01:
			continue
		var score := dist / maxf(radius, 0.01) + (c - origin).length() * 0.05
		if score < best_score:
			best_score = score
			best = d["id"]
	return best

static func _ray_segment_dist(o: Vector3, dir: Vector3, a: Vector3, b: Vector3) -> float:
	var u := dir
	var v := b - a
	var w := o - a
	var uu := u.dot(u)
	var uv := u.dot(v)
	var vv := v.dot(v)
	var uw := u.dot(w)
	var vw := v.dot(w)
	var den := uu * vv - uv * uv
	var s := 0.0
	var t := 0.0
	if den > 1e-8:
		s = (uv * vw - vv * uw) / den
		t = (uu * vw - uv * uw) / den
	else:
		t = vw / maxf(vv, 1e-8)
	s = maxf(s, 0.0)
	t = clampf(t, 0.0, 1.0)
	return ((o + u * s) - (a + v * t)).length()

func select(id: String) -> void:
	selected = id
	if is_instance_valid(_marker):
		if id == "":
			_marker.visible = false
		else:
			var d := AnatomyDB.get_def(id)
			_marker.visible = true
			_marker.global_position = world_pos(id)
			var r := maxf(float(d["radius"]) * npc.rig.hs, 0.03) * 1.4
			_marker.scale = Vector3.ONE * r * 2.0
	_stamp = -1

## Full-body static model for display props. `size` is the prop's physics box (centred).
static func static_figure(view_id: String, size: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var f := Node3D.new()
	f.position = Vector3(0, -size.y * 0.5 + 0.1, 0)
	root.add_child(f)
	# base plate and stand
	MeshKit.add(f, MeshKit.cyl(0.32, 0.34, 0.05, 20), Mats.paint(Color(0.12, 0.13, 0.15), 0.5, 0.3), Vector3(0, -0.075, 0))
	MeshKit.add(f, MeshKit.cyl(0.012, 0.012, 1.65, 8), Mats.m("steel"), Vector3(0, 0.82, 0.14))
	var world := static_layout()
	var layers_on := AnatomyDB.layers_for_view(view_id)
	var tmp := AnatomyView.new()
	tmp.quality = 0
	var acc: Dictionary = {}
	var any := false
	for d in AnatomyDB.all():
		var layer := AnatomyDB.layer_of(d)
		if layer == "skin" or not (layer in layers_on):
			continue
		if not acc.has("v"):
			acc = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
		var xf := tmp._xf_for(d, Vector3.ONE)
		xf.origin += world[d["bone"]]
		tmp.mode = "anatomy"
		tmp.clinical_colours = false
		tmp._append(acc, tmp._prim(str(d["shape"])), xf, tmp._tissue_colour(d))
		any = true
	if any:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = acc["v"]
		arrays[Mesh.ARRAY_NORMAL] = acc["n"]
		arrays[Mesh.ARRAY_COLOR] = acc["c"]
		arrays[Mesh.ARRAY_INDEX] = acc["i"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.6
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		f.add_child(mi)
	return root

## Bone origins of the rest-pose figure (hs = 1), shared by the display model and its picking.
static func static_layout() -> Dictionary:
	var rest := {
		"pelvis": Vector3(0, 0.98, 0), "spine": Vector3(0, 0.1, 0), "head": Vector3(0, 0.5, 0),
		"upper_arm_l": Vector3(-0.215, 0.44, 0), "lower_arm_l": Vector3(0, -0.29, 0),
		"upper_arm_r": Vector3(0.215, 0.44, 0), "lower_arm_r": Vector3(0, -0.29, 0),
		"thigh_l": Vector3(-0.1, -0.03, 0), "shin_l": Vector3(0, -0.44, 0),
		"thigh_r": Vector3(0.1, -0.03, 0), "shin_r": Vector3(0, -0.44, 0)}
	var world: Dictionary = {}
	for b in NpcRig.BONES:
		var par: String = NpcRig.PARENT[b]
		world[b] = (world[par] if par != "" else Vector3.ZERO) + rest[b]
	return world

## Picks a structure of the static figure (display models, atlas) along a ray in figure space.
static func static_pick(view_id: String, origin: Vector3, dir: Vector3) -> String:
	var world := static_layout()
	var on := AnatomyDB.layers_for_view(view_id)
	var best := ""
	var best_score := 1e9
	for d in AnatomyDB.all():
		var layer := AnatomyDB.layer_of(d)
		if layer == "skin" or not (layer in on):
			continue
		var c := (world[d["bone"]] as Vector3) + (d["pos"] as Vector3)
		var to := c - origin
		var t := maxf(to.dot(dir), 0.0)
		var dist := (to - dir * t).length()
		var radius := maxf(float(d["radius"]), 0.025)
		if dist > radius * 1.2:
			continue
		var score := dist / radius + to.length() * 0.05
		if score < best_score:
			best_score = score
			best = d["id"]
	return best
