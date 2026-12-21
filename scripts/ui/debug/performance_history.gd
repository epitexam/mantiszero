extends "res://scripts/autoload/trace_contracts.gd".PerformanceLog

# Intervalles réels entre deux passages de _process, indépendants du time_scale.
const WINDOW_US := 10000000
const LIMIT := 8192
var _times := PackedInt64Array()
var _intervals := PackedFloat32Array()
var _last := 0
var _head := 0


func _init() -> void:
	if _times.resize(LIMIT) != OK or _intervals.resize(LIMIT) != OK:
		push_error("Allocation impossible pour l’historique des performances")


func clear() -> void:
	count = 0
	_last = 0
	_head = 0


func sample(now: int) -> void:
	if _last > 0 and now > _last:
		_times[_head] = now
		_intervals[_head] = (now - _last) / 1000.0
		_head = (_head + 1) % LIMIT
		count = mini(count + 1, LIMIT)
		while count > 0 and now - _times[posmod(_head - count, LIMIT)] >= WINDOW_US:
			count -= 1
	_last = now


func snapshot() -> Dictionary:
	var values := PackedFloat32Array()
	if values.resize(count) != OK:
		return {"intervals_ms": values, "p95_ms": 0.0, "peak_ms": 0.0}
	for i in count:
		values[i] = _intervals[posmod(_head - count + i, LIMIT)]
	var sorted := values.duplicate()
	sorted.sort()
	return {
		"intervals_ms": values,
		"p95_ms": sorted[ceili(count * 0.95) - 1] if count else 0.0,
		"peak_ms": sorted[-1] if count else 0.0,
	}
