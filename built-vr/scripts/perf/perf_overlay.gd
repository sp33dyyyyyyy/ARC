class_name PerfOverlay
extends Label3D
## Developer stats panel floating in front of the head. Toggle: click both thumbsticks (F3 on desktop).

static func format_stats(fps: float, frame_ms: float, draw_calls: int, objects: int, mem_bytes: int) -> String:
	return "%d FPS\n%.1f ms\ndraws %d\nobjects %d\nmem %.1f MB" % [int(fps), frame_ms, draw_calls, objects, mem_bytes / 1048576.0]

func _ready() -> void:
	font_size = 48
	pixel_size = 0.0006
	outline_size = 8
	modulate = Color(1.0, 0.55, 0.15)
	no_depth_test = true
	position = Vector3(0.0, -0.18, -0.7)
	visible = false

func _process(_dt: float) -> void:
	if not visible:
		return
	text = format_stats(
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		ObjectBudget.active(),
		OS.get_static_memory_usage())
