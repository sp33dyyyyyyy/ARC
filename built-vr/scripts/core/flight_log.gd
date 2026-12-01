class_name FlightLog
extends RefCounted
## A small ring buffer of what just happened (cuts, joint failures, beam snaps, kickback, bolts, stress tests,
## frame-rate level changes), so a bug report can come with "the last 200 things": the Settings page's
## "Save debug log" writes it to user://flight_log.txt along with a snapshot of the world.

const MAX_ENTRIES := 200
const PATH := "user://flight_log.txt"

static var entries: Array = []      # [seconds since start, text]
static var _start_ms := Time.get_ticks_msec()

static func log(text: String) -> void:
	entries.append([float(Time.get_ticks_msec() - _start_ms) / 1000.0, text])
	if entries.size() > MAX_ENTRIES:
		entries.pop_front()

static var _last_note := {}

## Like log(), but the same key is written at most once every `min_gap` seconds (for things that repeat every frame).
static func note(key: String, text: String, min_gap := 2.0) -> void:
	var now := float(Time.get_ticks_msec() - _start_ms) / 1000.0
	if _last_note.has(key) and now - float(_last_note[key]) < min_gap:
		return
	_last_note[key] = now
	FlightLog.log(text)

## The last `n` entries as short lines, newest last (for showing on the tablet).
static func recent(n := 10) -> String:
	var lines: Array = []
	for e in entries.slice(maxi(entries.size() - n, 0)):
		lines.append("%.0fs  %s" % [e[0], e[1]])
	return "\n".join(lines) if not lines.is_empty() else "(nothing logged yet)"

static func clear() -> void:
	entries.clear()

## The log as text, oldest first, with a header.
static func dump(extra := "") -> String:
	var lines: Array = ["BUILT VR flight log (%d entries)" % entries.size()]
	if extra != "":
		lines.append(extra)
	for e in entries:
		lines.append("%8.2f  %s" % [e[0], e[1]])
	return "\n".join(lines) + "\n"

## A short description of the world right now for the top of a saved log.
static func snapshot() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var parts: Array = []
	parts.append("fps %d" % int(Engine.get_frames_per_second()))
	parts.append("objects %d/%d" % [ObjectBudget.active(), ObjectBudget.limit])
	parts.append("joints %d" % (StructureManager.instance.connection_count() if StructureManager.instance != null else 0))
	parts.append("fasteners %d" % Embedded.registry.size())
	parts.append("sawdust %.2f" % Sawdust.total())
	if tree != null:
		parts.append("bodies %d" % tree.get_nodes_in_group("cuttable").size())
	return "snapshot: " + ", ".join(parts)

static func save(path := PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(dump(snapshot()))
	f.close()
	return true
