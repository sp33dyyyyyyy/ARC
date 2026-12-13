class_name InjuryVisuals
extends RefCounted
## Persistent, anatomically placed injury and treatment visuals for one NPC, driven only by its
## Patient state: bruising (purple fading to yellow-green), swelling, surface wounds (red, or
## neutral pink when blood is off), gauze / dressings / bandages, splints, cervical collar,
## oxygen mask and IV tape. Everything is parented to the NPC rig's bone visuals so it follows
## animation, postures and ragdolls, and is rebuilt only when the patient changes.
## Intensity follows the "Injury visual intensity" setting; wounds follow "Show surface wounds"
## and the blood setting. Visual overlays are simple solids: they signal an injury, they do
## not model tissue.

const GROUP := "inj_vis"

## region -> [bone, centre (bone-local, hs=1), radii (x, z), half-length]
const GEO := {
	"head": ["head", Vector3(0, 0.14, 0), Vector2(0.095, 0.1), 0.1],
	"neck": ["head", Vector3(0, 0.03, 0), Vector2(0.052, 0.05), 0.05],
	"thorax": ["spine", Vector3(0, 0.3, 0), Vector2(0.165, 0.11), 0.17],
	"abdomen": ["spine", Vector3(0, 0.08, 0), Vector2(0.15, 0.1), 0.1],
	"pelvis": ["pelvis", Vector3(0, -0.01, 0), Vector2(0.155, 0.1), 0.08],
	"arm_l_u": ["upper_arm_l", Vector3(0, -0.14, 0), Vector2(0.056, 0.056), 0.14],
	"arm_l_f": ["lower_arm_l", Vector3(0, -0.13, 0), Vector2(0.043, 0.043), 0.14],
	"arm_r_u": ["upper_arm_r", Vector3(0, -0.14, 0), Vector2(0.056, 0.056), 0.14],
	"arm_r_f": ["lower_arm_r", Vector3(0, -0.13, 0), Vector2(0.043, 0.043), 0.14],
	"leg_l_u": ["thigh_l", Vector3(0, -0.21, 0), Vector2(0.078, 0.078), 0.22],
	"leg_l_l": ["shin_l", Vector3(0, -0.2, 0), Vector2(0.062, 0.062), 0.2],
	"leg_r_u": ["thigh_r", Vector3(0, -0.21, 0), Vector2(0.078, 0.078), 0.22],
	"leg_r_l": ["shin_r", Vector3(0, -0.2, 0), Vector2(0.062, 0.062), 0.2],
}

static var _mat_cache: Dictionary = {}

var npc: Node
var rig: NpcRig
var _nodes: Array = []
var _stamp := 0
var _cd := 0.0

func setup(n: Node, r: NpcRig) -> void:
	npc = n
	rig = r

## Called every physics tick by the NPC; rebuilds only when the patient flagged a visual change.
func update(delta: float, patient: Patient) -> void:
	_cd -= delta
	if _cd > 0.0:
		return
	_cd = 0.5
	var s := _settings_stamp()
	if not patient._dirty_visual and s == _stamp:
		return
	patient._dirty_visual = false
	_stamp = s
	rebuild(patient)

func _settings_stamp() -> int:
	return hash([snappedf(float(Settings.g("injury_detail", 1.0)), 0.05), bool(Settings.g("show_wounds", true)), bool(Settings.g("visual_injuries", true)), snappedf(float(Settings.g("blood_amount", 1.0)), 0.1)])

func clear() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_nodes.clear()

func rebuild(p: Patient) -> void:
	clear()
	if rig == null or not is_instance_valid(rig):
		return
	var detail := clampf(float(Settings.g("injury_detail", 1.0)), 0.0, 1.0)
	var show_wounds := bool(Settings.g("show_wounds", true))
	var blood := float(Settings.g("blood_amount", 1.0)) > 0.05
	var skin_fx := bool(Settings.g("visual_injuries", true))  # bruises, swelling, dressings, casts and splints
	for region in GEO:
		if not skin_fx:
			break
		var g: Array = GEO[region]
		# bruising and swelling
		var br := float(p.bruise.get(region, 0.0)) * detail
		var sw := float(p.swell.get(region, 0.0)) * detail
		if br > 0.06:
			var col := Color(0.3, 0.1, 0.38).lerp(Color(0.52, 0.5, 0.14), clampf(1.0 - br * 1.4, 0.0, 1.0))
			col.a = clampf(br * 0.8 + 0.1, 0.0, 0.7)
			_shell(region, g, col, 1.04 + sw * 0.1, 0.8)
		elif sw > 0.12:
			var sc := Color(0.9, 0.55, 0.5, 0.3 * sw + 0.1)
			_shell(region, g, sc, 1.05 + sw * 0.13, 0.7)
		# dressings
		if p.dressing.has(region):
			var t := str(p.dressing[region].get("type", "gauze"))
			_dressing(region, g, t)
		# splint
		if p.cast.get(region, false):
			_cast(region, g)
		elif p.splint.get(region, false):
			_splint(region, g)
	# wounds
	if show_wounds and detail > 0.02:
		var n := 0
		for w in p.wounds:
			var region := str(w["region"])
			if not GEO.has(region) or n > 14:
				continue
			n += 1
			_wound(region, w, blood, detail)
	# devices
	if p.collar:
		_collar()
	if p.backboard:
		_board()
	if p.oxygen_flow > 0.0:
		_mask()
	if p.iv_active:
		_iv_tape()

# ------------------------------------------------------------------ builders

func _mat(col: Color, unshaded: bool = false) -> StandardMaterial3D:
	var key := "%s|%s" % [col.to_html(true), unshaded]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	if col.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cache[key] = m
	return m

func _attach(bone: String, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var parent: Node3D = rig.vis[bone]
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = Vector3(pos.x, pos.y * rig.hs, pos.z)
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group(GROUP)
	parent.add_child(mi)
	_nodes.append(mi)
	return mi

## Ellipsoid sleeve slightly larger than the limb / torso segment (bruising, swelling).
func _shell(region: String, g: Array, col: Color, grow: float, len_f: float) -> void:
	var bone: String = g[0]
	var c: Vector3 = g[1]
	var r: Vector2 = g[2]
	var h: float = g[3]
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 5
	var bw := rig.bw
	var sx := r.x * grow * (bw if region in ["thorax", "abdomen", "pelvis"] else 1.0)
	_attach(bone, sm, _mat(col), c, Vector3.ZERO, Vector3(sx, h * len_f * rig.hs, r.y * grow))

func _surface_point(g: Array, ang: float, along: float) -> Vector3:
	var c: Vector3 = g[1]
	var r: Vector2 = g[2]
	var h: float = g[3]
	return c + Vector3(sin(ang) * r.x, along * h, -cos(ang) * r.y)

func _wound(region: String, w: Dictionary, blood: bool, detail: float) -> void:
	var g: Array = GEO[region]
	var id := int(w["id"])
	# wounds sit on the front arc of the segment (towards -Z) so they read from the front
	var ang := fposmod(float(id) * 2.399, 2.2) - 1.1
	var along := (fposmod(float(id) * 0.37, 1.0) - 0.5) * 1.1
	var pos := _surface_point(g, ang, along)
	var kind0 := str(w.get("kind", "bullet"))
	var sk := float(w["size"])
	var base := 0.016 + sk * 0.02 + float(int(w["depth"])) * 0.004
	match kind0:
		"bullet", "vessel":
			base = 0.011 + sk * 0.012
		"stab":
			base = 0.009 + sk * 0.01
		"slash", "laceration":
			base = 0.011 + sk * 0.014
		"open_fracture":
			base = 0.022 + sk * 0.012
	var size := base * (0.6 + detail * 0.6)
	var bleeding := float(w["rate"]) > 1.0
	var kind := str(w.get("kind", "bullet"))
	var out := Vector3(sin(ang), 0.0, -cos(ang)).normalized()
	var made: Array = []
	var fresh := Color(0.55, 0.02, 0.02, 0.95) if bleeding else Color(0.32, 0.05, 0.05, 0.95)
	var dark := Color(0.16, 0.0, 0.0, 0.98) if bleeding else Color(0.2, 0.03, 0.03, 0.98)
	var rim := Color(0.62, 0.2, 0.16, 0.75)
	if not blood:
		fresh = Color(0.8, 0.45, 0.42, 0.9) if bleeding else Color(0.65, 0.42, 0.4, 0.9)
		dark = Color(0.5, 0.3, 0.28, 0.95)
		rim = Color(0.8, 0.55, 0.5, 0.6)
	match kind:
		"bullet", "vessel":
			# a reddened ring of scorched skin around a small dark hole
			made.append(_flat(str(g[0]), pos, out, rim, size * 1.9, size * 1.9, 0.25))
			made.append(_flat(str(g[0]), pos, out, dark, size * 0.75, size * 0.75, 0.4))
			if bleeding:
				made.append(_flat(str(g[0]), pos + Vector3(0, -size * 0.9, 0), out, fresh, size * 0.45, size * 1.5, 0.3))
		"slash", "laceration", "stab":
			# a slit along the limb with paler lips; slashes are long, stab wounds short
			var len_k := 1.2 if kind == "stab" else 2.6
			made.append(_flat(str(g[0]), pos, out, rim, size * 0.9, size * len_k * 1.15, 0.25))
			made.append(_flat(str(g[0]), pos, out, dark, size * 0.38, size * len_k, 0.35))
			if bleeding:
				made.append(_flat(str(g[0]), pos + Vector3(0, -size * len_k * 0.5, 0), out, fresh, size * 0.5, size * 1.2, 0.3))
		"open_fracture":
			# torn skin with the broken bone end showing through it
			made.append(_flat(str(g[0]), pos, out, rim, size * 2.2, size * 2.0, 0.3))
			made.append(_flat(str(g[0]), pos, out, dark, size * 1.25, size * 1.1, 0.4))
			var cm := CylinderMesh.new()
			cm.top_radius = size * 0.12
			cm.bottom_radius = size * 0.5
			cm.height = size * 2.3
			cm.radial_segments = 6
			cm.rings = 1
			var bone_col := Color(0.88, 0.84, 0.72) if blood else Color(0.82, 0.78, 0.7)
			var mi := _attach(str(g[0]), cm, _mat(bone_col), pos, Vector3.ZERO)
			var yb := out.normalized()
			var xb := Vector3.UP.cross(yb).normalized()
			var zb := xb.cross(yb).normalized()
			# the spur leans a little along the limb so it reads as a snapped end, not a peg
			yb = (yb + Vector3(0, 0.35, 0)).normalized()
			xb = Vector3.UP.cross(yb).normalized()
			zb = xb.cross(yb).normalized()
			mi.basis = Basis(xb, yb, zb)
			mi.position = Vector3(pos.x, pos.y * rig.hs, pos.z) + out * size * 0.7
			made.append(mi)
			if bleeding:
				made.append(_flat(str(g[0]), pos + Vector3(0, -size * 1.6, 0), out, fresh, size * 0.8, size * 1.8, 0.3))
		_:
			made.append(_flat(str(g[0]), pos, out, fresh, size, size * 0.7, 0.35))
	if bool(w.get("dressed", false)):
		for m in made:
			(m as MeshInstance3D).visible = false

## A flat blob lying on the skin (z = outwards), used for wound parts.
func _flat(bone: String, pos: Vector3, out: Vector3, col: Color, sx: float, sy: float, sz: float) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 8
	sm.rings = 4
	var mi := _attach(bone, sm, _mat(col), pos + out * 0.002)
	var xb := Vector3.UP.cross(out).normalized()
	if xb.length() < 0.5:
		xb = Vector3.RIGHT
	var yb := out.cross(xb).normalized()
	mi.basis = Basis(xb * sx, yb * sy, out.normalized() * sz * 0.35)
	return mi

func _dressing(region: String, g: Array, kind: String) -> void:
	var bone: String = g[0]
	var c: Vector3 = g[1]
	var r: Vector2 = g[2]
	var h: float = g[3]
	var white := Color(0.93, 0.92, 0.88)
	var is_limb := region.begins_with("arm") or region.begins_with("leg")
	match kind:
		"bandage":
			var cm := CylinderMesh.new()
			cm.top_radius = 1.0
			cm.bottom_radius = 1.0
			cm.height = 1.0
			cm.radial_segments = 12
			_attach(bone, cm, _mat(Color(0.9, 0.86, 0.74)), c, Vector3.ZERO, Vector3(r.x * 1.1, h * 1.3 * rig.hs, r.y * 1.1) if is_limb else Vector3(r.x * 1.05, h * 0.9 * rig.hs, r.y * 1.1))
		"dressing":
			var bm := BoxMesh.new()
			_attach(bone, bm, _mat(white), c + Vector3(0, 0, -r.y * 1.02), Vector3.ZERO, Vector3(minf(r.x * 1.1, 0.1), 0.09 * rig.hs, 0.012))
			var cm2 := CylinderMesh.new()
			cm2.top_radius = 1.0
			cm2.bottom_radius = 1.0
			cm2.height = 1.0
			cm2.radial_segments = 12
			_attach(bone, cm2, _mat(Color(0.82, 0.88, 0.95)), c, Vector3.ZERO, Vector3(r.x * 1.08, 0.025 * rig.hs, r.y * 1.08))
		_:
			var bm2 := BoxMesh.new()
			_attach(bone, bm2, _mat(white), c + Vector3(0, 0, -r.y * 1.0), Vector3.ZERO, Vector3(minf(r.x * 0.9, 0.07), 0.06 * rig.hs, 0.01))

## Plaster cast: a thick off-white sleeve around the limb segment.
func _cast(region: String, g: Array) -> void:
	var bone: String = g[0]
	var c: Vector3 = g[1]
	var r: Vector2 = g[2]
	var h: float = g[3]
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 14
	_attach(bone, cm, _mat(Color(0.93, 0.91, 0.85)), c, Vector3.ZERO, Vector3(r.x * 1.3, h * 2.1 * rig.hs, r.y * 1.3))
	for f in [-0.95, 0.95]:
		var rm := CylinderMesh.new()
		rm.top_radius = 1.0
		rm.bottom_radius = 1.0
		rm.height = 1.0
		rm.radial_segments = 14
		_attach(bone, rm, _mat(Color(0.86, 0.84, 0.78)), c + Vector3(0, f * h, 0), Vector3.ZERO, Vector3(r.x * 1.36, 0.035 * rig.hs, r.y * 1.36))

func _splint(region: String, g: Array) -> void:
	var bone: String = g[0]
	var c: Vector3 = g[1]
	var r: Vector2 = g[2]
	var h: float = g[3]
	var bm := BoxMesh.new()
	_attach(bone, bm, _mat(Color(0.28, 0.42, 0.62)), c + Vector3(0, 0, -r.y * 1.12), Vector3.ZERO, Vector3(r.x * 1.1, h * 2.2 * rig.hs, 0.014))
	for f in [-0.6, 0.0, 0.6]:
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0
		cm.bottom_radius = 1.0
		cm.height = 1.0
		cm.radial_segments = 12
		_attach(bone, cm, _mat(Color(0.1, 0.1, 0.11)), c + Vector3(0, f * h, 0), Vector3.ZERO, Vector3(r.x * 1.14, 0.02 * rig.hs, r.y * 1.14))

func _collar() -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 14
	_attach("head", cm, _mat(Color(0.86, 0.87, 0.88)), Vector3(0, 0.025, 0), Vector3.ZERO, Vector3(0.068, 0.07 * rig.hs, 0.066))
	var bm := BoxMesh.new()
	_attach("head", bm, _mat(Color(0.2, 0.4, 0.65)), Vector3(0, 0.04, -0.066), Vector3.ZERO, Vector3(0.045, 0.045, 0.012))

func _board() -> void:
	var bm := BoxMesh.new()
	# a flat orange board behind the trunk and legs, with two straps across the chest and hips
	_attach("spine", bm, _mat(Color(0.9, 0.45, 0.1)), Vector3(0, 0.18, 0.115), Vector3.ZERO, Vector3(0.36, 0.7 * rig.hs, 0.022))
	_attach("spine", bm, _mat(Color(0.12, 0.12, 0.13)), Vector3(0, 0.3, -0.005), Vector3.ZERO, Vector3(0.36, 0.05, 0.25))
	_attach("pelvis", bm, _mat(Color(0.12, 0.12, 0.13)), Vector3(0, 0.0, 0.0), Vector3.ZERO, Vector3(0.34, 0.05, 0.22))

func _mask() -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 5
	_attach("head", sm, _mat(Color(0.65, 0.88, 0.92, 0.55)), Vector3(0, 0.1, -0.1), Vector3.ZERO, Vector3(0.06, 0.055, 0.045))
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 8
	_attach("head", cm, _mat(Color(0.2, 0.7, 0.3)), Vector3(0, 0.05, -0.12), Vector3(60, 0, 0), Vector3(0.01, 0.07, 0.01))

func _iv_tape() -> void:
	var g: Array = GEO["arm_r_f"]
	var bm := BoxMesh.new()
	_attach("lower_arm_r", bm, _mat(Color(0.95, 0.95, 0.92)), (g[1] as Vector3) + Vector3(0, 0.06, -0.043), Vector3.ZERO, Vector3(0.05, 0.03 * rig.hs, 0.008))
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 6
	_attach("lower_arm_r", cm, _mat(Color(0.8, 0.9, 0.95, 0.8)), (g[1] as Vector3) + Vector3(0, 0.02, -0.06), Vector3(80, 0, 0), Vector3(0.004, 0.09, 0.004))
