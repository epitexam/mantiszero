extends RefCounted

# Enregistreur de trace de frames, historique de performance et compteurs
# d'événements de combat observés par le debug.

const Trace := preload("res://scripts/autoload/trace_contracts.gd")

var history: Trace.Frames
var performance_history: Trace.PerformanceLog
var recording := false
var _hit_count := 0
var _perfect_dodge_count := 0


func setup(history_script: GDScript, performance_script: GDScript) -> void:
	history = history_script.new()
	performance_history = performance_script.new()


func clear() -> void:
	if performance_history != null:
		performance_history.clear()
	if history != null:
		history.clear()


func record_hit() -> void:
	_hit_count += 1


func record_perfect_dodge() -> void:
	_perfect_dodge_count += 1


func counters() -> Dictionary[StringName, int]:
	return {&"hits": _hit_count, &"perfect_dodges": _perfect_dodge_count}
