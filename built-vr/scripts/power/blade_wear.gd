class_name BladeWear
extends RefCounted
## How worn a saw blade or drill bit is: 0 = new, 1 = finished. A worn edge cuts more slowly (never below 30% of
## full speed). Powered saws take a fresh spare blade (touch a held spare to the saw's blade to swap, the old one
## becomes a spare); hand saws and drill bits are sharpened with a sharpening stone.

const MIN_SHARP := 0.3
const SWAP_REACH := 0.11
const SWAP_COOLDOWN := 1.0
const DULL_AT := 0.7

var wear := 0.0
var _cool := 0.0

static func sharpness_of(w: float) -> float:
	return lerpf(1.0, MIN_SHARP, clampf(w, 0.0, 1.0))

func sharpness() -> float:
	return sharpness_of(wear)

func use(amount: float) -> void:
	wear = clampf(wear + amount, 0.0, 1.0)

func restore(amount: float) -> void:
	wear = clampf(wear - amount, 0.0, 1.0)

func percent() -> int:
	return roundi((1.0 - wear) * 100.0)

func is_dull() -> bool:
	return wear >= DULL_AT

func label() -> String:
	return "Blade %d%%%s" % [percent(), " - dull" if is_dull() else ""]

## Call every frame on a powered saw: a held spare blade of `kind` touching the blade swaps wear values.
## Returns a message when a swap happened.
func update(owner: Node3D, port_local: Vector3, kind: String, dt: float) -> String:
	_cool = maxf(_cool - dt, 0.0)
	if _cool > 0.0:
		return ""
	var port := owner.to_global(port_local)
	for n in owner.get_tree().get_nodes_in_group("spare_blades"):
		var b := n as SpareBlade
		if b == null or not is_instance_valid(b) or not b.is_held() or b.kind != kind:
			continue
		if port.distance_to(b.global_position) <= SWAP_REACH:
			var old := wear
			wear = b.wear
			b.set_wear(old)
			Sfx.play_at(&"clunk", port, 0.8, 1.4)
			_cool = SWAP_COOLDOWN
			return "Blade swapped: now %d%%" % percent()
	return ""
