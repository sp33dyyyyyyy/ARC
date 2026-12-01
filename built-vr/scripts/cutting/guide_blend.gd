class_name GuideBlend
extends RefCounted
## Eases a saw out of its guide. While a saw is in its cut the guide holds it on the kerf plane even if your hand is
## tilted or off to one side; when the cut finishes (or you pull out) the guide lets go, and without this the saw
## would snap from the guided pose to your hand's pose in one frame: a sudden swing through up to 28 degrees. This
## remembers the last guided pose and fades from it to the hand's pose over a quarter of a second.

const SECONDS := 0.25
const CAPTURE_S := 0.12          # the other way round: easing into the guide when a cut starts

var _last := Transform3D.IDENTITY
var _have := false
var _from := Transform3D.IDENTITY
var _left := 0.0
var _on := false
var _cap := 0.0

## Call each frame the guide is holding the tool at `guided` (the hand wants it at `raw`). Returns where it should be:
## the guided pose, eased in from the hand's pose over the first moments so the saw does not jump into the groove
## (`ease_in` false for a limit that only stops the tool going somewhere, such as the jigsaw's no-skating rule).
func constrained(guided: Transform3D, raw: Transform3D, dt: float, ease_in := true) -> Transform3D:
	if not _on:
		_on = true
		_cap = CAPTURE_S if ease_in else 0.0
	var out := guided
	if _cap > 0.0:
		_cap = maxf(_cap - dt, 0.0)
		var t := _cap / CAPTURE_S
		out = guided.interpolate_with(raw, t * t * (3.0 - 2.0 * t))
	_last = out
	_have = true
	_left = 0.0
	return out

## Call each frame the guide is not holding the tool: `raw` is where the hand wants it. Returns where it should be.
func unguided(raw: Transform3D, dt: float) -> Transform3D:
	_on = false
	if _have:
		_have = false
		_from = _last
		_left = SECONDS
	if _left <= 0.0:
		return raw
	_left = maxf(_left - dt, 0.0)
	var t := _left / SECONDS
	var w := t * t * (3.0 - 2.0 * t)          # how much of the old guided pose is still in
	return raw.interpolate_with(_from, w)

func active() -> bool:
	return _have or _left > 0.0

func reset() -> void:
	_have = false
	_left = 0.0
	_on = false
	_cap = 0.0
