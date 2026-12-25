extends RefCounted

# Session d'enregistrement debug : trace de frames, historique de performance,
# compteurs de combat et état post-mortem. Ne pilote ni l'overlay ni la pause.

const Trace := preload("res://scripts/autoload/trace_contracts.gd")
const Recorder := preload("res://scripts/debug/debug_recorder.gd")

var _recorder := Recorder.new()
var _postmortem := false

var recording: bool:
	get:
		return _recorder.recording
	set(value):
		_recorder.recording = value

var history: Trace.Frames:
	get:
		return _recorder.history

var performance_history: Trace.PerformanceLog:
	get:
		return _recorder.performance_history


func setup(history_script: GDScript, performance_script: GDScript) -> void:
	_recorder.setup(history_script, performance_script)


func is_postmortem() -> bool:
	return _postmortem


func clear() -> void:
	_recorder.clear()


func counters() -> Dictionary[StringName, int]:
	return _recorder.counters()


func record_hit() -> void:
	_recorder.record_hit()


func record_perfect_dodge() -> void:
	_recorder.record_perfect_dodge()


func capture_player(tree: SceneTree) -> void:
	if recording:
		_recorder.history.capture(
			tree.get_first_node_in_group(GameGroups.PLAYER) as Player)


func record_performance() -> void:
	if recording:
		_recorder.performance_history.sample(Time.get_ticks_usec())


func should_close_for_scene(current_scene: Node, is_open: bool) -> bool:
	return (_postmortem or current_scene is MenuScreen) and is_open


func reset_scene(is_open: bool) -> void:
	_postmortem = false
	recording = is_open
	_recorder.clear()


func finish_run(tree: SceneTree, is_open: bool) -> bool:
	if recording:
		_recorder.history.capture(
			tree.get_first_node_in_group(GameGroups.PLAYER) as Player)
	_postmortem = true
	return is_open


func should_leave_result() -> bool:
	return _postmortem
