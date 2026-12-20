class_name PerformanceProvider
extends DebugProvider

# Métriques moteur : FPS, frame, physique, draw calls, objets.

func get_id() -> StringName:
	return &"performance"


func get_title() -> String:
	return "PERFORMANCE"


func collect() -> Array[DebugRow]:
	var rows: Array[DebugRow] = []
	var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var fps := Engine.get_frames_per_second()
	rows.append(DebugRow.make("FPS / FRAME",
		"%.1f / %.1fms" % [fps, process_ms],
		DebugRow.Tone.WARN if fps < 50.0 or process_ms > 20.0 else DebugRow.Tone.NORMAL))
	rows.append(DebugRow.make("PHYSICS", "%.2fms" % physics_ms,
		DebugRow.Tone.WARN if physics_ms > 8.0 else DebugRow.Tone.NORMAL))
	rows.append(DebugRow.make("DRAW CALLS", str(draw_calls)))
	rows.append(DebugRow.make("NODES / ORPHANS", "%d / %d" % [nodes, orphans],
		DebugRow.Tone.WARN if orphans > 0 else DebugRow.Tone.NORMAL))
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		rows.append(DebugRow.make("WINDOW", "%d×%d" % [tree.root.size.x, tree.root.size.y]))
		rows.append(DebugRow.make("SCALE / CONTENT",
			"%.2f / %.2f" % [DisplayServer.screen_get_scale(),
			tree.root.content_scale_factor]))
	return rows
