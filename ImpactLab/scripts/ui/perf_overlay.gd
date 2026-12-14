class_name PerfOverlay
extends Control
## Developer performance overlay (F3, or Settings > Graphics). Everything shown is measured
## by the engine, and labelled for what it is:
##  - FPS current / average / 1% low and frame time,
##  - "CPU": main-thread time (script + physics) per frame. Godot has no portable
##    process-CPU-percentage API, so this is the time the main thread spent, as a share
##    of the frame budget, not an operating-system CPU figure,
##  - "GPU": the GPU render time of the main viewport, when the driver reports it,
##  - RAM: engine static memory, video memory,
##  - physics objects, characters, ragdolls, bone fragments, physics processing time.

const HISTORY := 240

var _ft: PackedFloat32Array = PackedFloat32Array()   # frame times in ms (ring)
var _head := 0
var _count := 0
var _refresh := 0.0
var _stats: Dictionary = {}
var _mem_start := 0.0
var _min_ram := 1e12
var _gpu_on := false
var _log_t := 0.0
var _log_file: FileAccess = null
var _log_rows := 0
var _log_clock := 0.0
const LOG_PATH := "user://perf_log.csv"
const LOG_INTERVAL := 2.0
const LOG_MAX_ROWS := 5400          # 3 hours at one row per 2 s; the file stays under ~600 kB
const LOG_HEADER := "time_s,fps_avg,frame_avg_ms,frame_worst_ms,cpu_main_ms,gpu_ms,draw_calls,nodes,physics_objects,characters,ragdolls_awake,ram_mb,player_x,player_z"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 100
	_ft.resize(HISTORY)
	_mem_start = float(OS.get_static_memory_usage())
	Settings.changed.connect(_sync)
	_sync()

func _sync() -> void:
	visible = bool(Settings.g("perf_overlay", false))
	var logging := bool(Settings.g("perf_log", false))
	set_process(visible or logging)
	_enable_gpu(visible or logging)
	if logging:
		_open_log()
	elif _log_file != null:
		_log_file.close()
		_log_file = null

func _enable_gpu(on: bool) -> void:
	if on == _gpu_on:
		return
	_gpu_on = on
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), on)

func toggle() -> void:
	Settings.set_value("perf_overlay", not bool(Settings.g("perf_overlay", false)))

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("perf_overlay") and not (event as InputEventKey).echo:
		toggle()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	var rd := Game.real_delta(delta)
	_ft[_head] = rd * 1000.0
	_head = (_head + 1) % HISTORY
	_count = mini(_count + 1, HISTORY)
	_refresh -= rd
	if _refresh <= 0.0:
		_refresh = 0.25
		_stats = snapshot()
	if _log_file != null:
		_log_clock += rd
		_log_t -= rd
		if _log_t <= 0.0:
			_log_t = LOG_INTERVAL
			_write_log_row()
	if visible:
		queue_redraw()

func _open_log() -> void:
	if _log_file != null:
		return
	_log_file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if _log_file == null:
		push_warning("perf log: cannot open %s" % LOG_PATH)
		return
	_log_file.store_line(LOG_HEADER)
	_log_rows = 0
	_log_clock = 0.0
	_log_t = LOG_INTERVAL

func log_row() -> String:
	var s := snapshot()
	var pp := Vector3.ZERO
	if Game.player != null:
		pp = Game.player.global_position
	return "%.1f,%.1f,%.2f,%.2f,%.2f,%.2f,%d,%d,%d,%d,%d,%.0f,%.1f,%.1f" % [_log_clock, s["fps_avg"], s["frame_avg_ms"], s["frame_worst_ms"], s["cpu_main_ms"], s["gpu_ms"], s["draw_calls"], s["nodes"], s["physics_objects"], s["characters"], s["ragdolls_awake"], s["ram_mb"], pp.x, pp.z]

func _write_log_row() -> void:
	if _log_file == null or _log_rows >= LOG_MAX_ROWS:
		return
	_log_file.store_line(log_row())
	_log_file.flush()
	_log_rows += 1

## Two short lines for the in-headset readout.
func short_text() -> String:
	var s := _stats if not _stats.is_empty() else snapshot()
	var gpu := "GPU %.1f" % s["gpu_ms"] if float(s["gpu_ms"]) > 0.0 else "GPU n/a"
	return "%d fps (avg %d)  frame %.1f ms  worst %.1f\nCPU %.1f ms  %s  draws %d  bodies %d" % [int(s["fps"]), int(s["fps_avg"]), s["frame_avg_ms"], s["frame_worst_ms"], s["cpu_main_ms"], gpu, s["draw_calls"], s["physics_objects"]]

## All figures as a dictionary (used by the overlay and by tests).
func snapshot() -> Dictionary:
	var n := maxi(_count, 1)
	var sum := 0.0
	var worst := 0.0
	var sorted: Array = []
	for i in n:
		var v := _ft[(_head - 1 - i + HISTORY * 2) % HISTORY]
		sum += v
		worst = maxf(worst, v)
		sorted.append(v)
	sorted.sort()
	var avg_ms := sum / n
	var low1 := float(sorted[maxi(int(sorted.size() * 0.99) - 1, 0)]) if sorted.size() > 0 else 0.0
	var proc := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var target := float(Settings.g("target_fps", 60))
	if target <= 0.0:
		target = float(Settings.max_refresh_hz())
	var budget := 1000.0 / maxf(target, 1.0)
	var gpu_ms := 0.0
	if _gpu_on:
		gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(get_tree().root.get_viewport_rid())
	var ram := float(OS.get_static_memory_usage())
	var chars := 0
	var rag := Game.ragdoll_counts()
	var frag_total := 0
	var frag_moving := 0
	if Game.npcs_root:
		for c in Game.npcs_root.get_children():
			var npc := c as Npc
			if npc == null or npc.is_queued_for_deletion():
				continue
			chars += 1
			var fc := BoneMech.fragment_count(npc.health.patient)
			frag_total += fc.x
			frag_moving += fc.y
	return {
		"fps": Engine.get_frames_per_second(),
		"fps_avg": 1000.0 / maxf(avg_ms, 0.001),
		"frame_ms": float(_ft[(_head - 1 + HISTORY) % HISTORY]),
		"frame_avg_ms": avg_ms,
		"frame_worst_ms": worst,
		"fps_low1": 1000.0 / maxf(low1, 0.001),
		"cpu_main_ms": proc + phys,
		"cpu_script_ms": proc,
		"cpu_load": clampf((proc + phys) / budget, 0.0, 9.99),
		"gpu_ms": gpu_ms,
		"gpu_load": clampf(gpu_ms / budget, 0.0, 9.99),
		"ram_mb": ram / 1048576.0,
		"ram_growth_mb": (ram - _mem_start) / 1048576.0,
		"vram_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"physics_objects": int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
		"physics_pairs": int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)),
		"physics_ms": phys,
		"characters": chars,
		"ragdolls": rag.x,
		"ragdolls_awake": rag.y,
		"fragments": frag_total,
		"fragments_moving": frag_moving,
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"res_scale": get_tree().root.scaling_3d_scale,
		"physics_hz": Engine.physics_ticks_per_second,
	}

func _draw() -> void:
	if _stats.is_empty():
		return
	var s := _stats
	var full := int(Settings.g("overlay_detail", 1)) == 1
	var lines: Array = []
	lines.append("FPS %d   avg %d   1%% low %d" % [int(s["fps"]), int(s["fps_avg"]), int(s["fps_low1"])])
	lines.append("Frame %.1f ms   avg %.1f   worst %.1f" % [s["frame_ms"], s["frame_avg_ms"], s["frame_worst_ms"]])
	lines.append("CPU main thread %.1f ms (%d%% of frame budget)   script %.1f   physics %.1f" % [s["cpu_main_ms"], int(float(s["cpu_load"]) * 100.0), s["cpu_script_ms"], s["physics_ms"]])
	lines.append("GPU %s" % ("%.1f ms (%d%% of budget)" % [s["gpu_ms"], int(float(s["gpu_load"]) * 100.0)] if float(s["gpu_ms"]) > 0.0 else "not reported by this driver"))
	lines.append("RAM %.0f MB (%+.0f since start)   VRAM %.0f MB" % [s["ram_mb"], s["ram_growth_mb"], s["vram_mb"]])
	lines.append("Physics: %d active bodies, %d contacts, %d Hz" % [s["physics_objects"], s["physics_pairs"], s["physics_hz"]])
	lines.append("Characters %d   ragdolls %d (awake %d)   bone fragments %d (moving %d)" % [s["characters"], s["ragdolls"], s["ragdolls_awake"], s["fragments"], s["fragments_moving"]])
	if full:
		lines.append("Draw calls %d   nodes %d (orphans %d)   render scale %.2f" % [s["draw_calls"], s["nodes"], s["orphans"], s["res_scale"]])
	var font := UIKit.font()
	var fs := 14
	var w := 0.0
	for l in lines:
		w = maxf(w, font.get_string_size(str(l), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var h := lines.size() * (fs + 4) + 14
	var gh := 46.0 if full else 0.0
	var origin := Vector2(10, 62)
	draw_rect(Rect2(origin, Vector2(w + 20, h + gh)), Color(0, 0, 0, 0.62))
	for i in lines.size():
		draw_string(font, origin + Vector2(10, 18 + i * (fs + 4)), str(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.85, 1.0, 0.85) if i == 0 else Color(0.95, 0.95, 0.95))
	if full and _count > 4:
		var gx := origin.x + 10
		var gy := origin.y + h + gh - 8
		var gw := w
		var step := gw / float(HISTORY)
		var budget := 1000.0 / maxf(float(Settings.g("target_fps", 60)) if float(Settings.g("target_fps", 60)) > 0.0 else 60.0, 1.0)
		draw_line(Vector2(gx, gy - budget * 0.9), Vector2(gx + gw, gy - budget * 0.9), Color(0.4, 0.8, 0.4, 0.5), 1.0)
		for i in _count - 1:
			var a := _ft[(_head - _count + i + HISTORY * 2) % HISTORY]
			var b := _ft[(_head - _count + i + 1 + HISTORY * 2) % HISTORY]
			var col := Color(0.4, 0.9, 0.4) if b <= budget * 1.1 else (Color(1, 0.8, 0.3) if b <= budget * 2.0 else Color(1, 0.35, 0.3))
			draw_line(Vector2(gx + i * step, gy - minf(a, 40.0) * 0.9), Vector2(gx + (i + 1) * step, gy - minf(b, 40.0) * 0.9), col, 1.0)
