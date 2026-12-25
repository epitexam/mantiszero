extends "res://tests/test_runner.gd"


func _initialize() -> void:
	launch("res://tests/suites/router_tests.gd")
