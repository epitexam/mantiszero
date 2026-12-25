extends "res://tests/test_runner.gd"


func _initialize() -> void:
	launch("res://tests/suites/low_tps_probe.gd")
