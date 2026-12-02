class_name Autosaver
extends Node
## Saves the world every couple of minutes if it changed, and when the headset is taken off or the game is closed.
## `root` is the node the pieces live under.

const INTERVAL_S := 120.0

var root: Node3D
var enabled := true
var last_fingerprint := 0
var saves := 0
var last_unix := 0.0           # when the last autosave was written
var _clock := 0.0

func _process(dt: float) -> void:
	if not enabled or root == null:
		return
	_clock += dt
	if _clock >= INTERVAL_S:
		_clock = 0.0
		save_now()

## Writes an autosave unless nothing changed since the last one. Returns true when it wrote one.
func save_now(force := false) -> bool:
	if root == null or not is_instance_valid(root) or not root.is_inside_tree():
		return false
	var t_start := Time.get_ticks_usec()
	var data := WorldCodec.encode(root)
	if (data["pieces"] as Array).is_empty():
		return false
	var fp := WorldCodec.fingerprint(data)
	if fp == last_fingerprint and not force:
		return false
	if WorldStore.save_auto(data):
		last_fingerprint = fp
		last_unix = Time.get_unix_time_from_system()
		saves += 1
		FlightLog.log("autosaved: %d pieces in %.0f ms" % [(data["pieces"] as Array).size(), float(Time.get_ticks_usec() - t_start) / 1000.0])
		return true
	return false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_now()
