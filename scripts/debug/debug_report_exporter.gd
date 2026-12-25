extends RefCounted

# Construit et écrit le rapport JSON de diagnostic (état UI, combat, perf,
# trace de frames, post-mortem).

const Trace := preload("res://scripts/autoload/trace_contracts.gd")


static func export(history: Trace.Frames, performance_history: Trace.PerformanceLog,
		counters: Dictionary[StringName, int], postmortem: bool,
		ui_snapshot: Dictionary) -> String:
	var frames: Array = []
	for age in range(history.count - 1, -1, -1):
		frames.append(history.at(age))
	var report := {
		"version": 1, "utc": Time.get_datetime_string_from_system(true),
		"godot": Engine.get_version_info().string, "level": GameState.level_id,
		"room": [GameState.room_cell.x, GameState.room_cell.y],
		"ui": ui_snapshot, "combat": counters,
		"performance": performance_history.snapshot(), "physics_frames": frames,
		"selected_age": history.offset, "postmortem": postmortem,
		"fps": Engine.get_frames_per_second(),
		"physics_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
	}
	var path := "user://diagnostic_%d_%d.json" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify(report, "  ")):
		return ""
	file.close()
	return path
