extends "res://tests/suites/ui_tests.gd"

# Suite de tests headless.
# Lancement : godot --headless --script tests/run_tests.gd
# Code de sortie 0 si tout passe, 1 sinon.


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await tree.process_frame
	tree.root.size = Vector2i(1280, 720)
	await tree.process_frame
	print("=== TESTS MANTISZERO ===")
	var sandbox := await _setup_sandbox()
	await _test_pause_render(sandbox)
	await _test_duel()
	await _test_hitstop()
	await _test_facing()
	await _test_dodge_combat()
	var debug := Debug
	debug.toggle()
	await _test_hitbox()
	await _test_trace(debug)
	await _test_time_and_perfect_dodge()
	await _test_chained_perfects()
	debug.toggle()
	sandbox.queue_free()
	await _wait(2)
	await _test_combat_routes()
	await _test_dodge_exits()
	await _test_dodge_extensions()
	await _test_dodge_regressions()
	await _test_entity_panels()
	await _test_precise_boxes()
	await _test_level()
	await _test_ui_services()
	await _test_debug()
	await _test_debug_services()
	await _test_pause_coordinator()
	await _test_endgame_screens()
	await _test_menu_screens()
	await _test_dialogue()
	await _test_boot_screen_routing()
	_test_menu_input()
	_test_binding_swap()
	await _test_binding_capture_switch()
	await _test_physical_key_binding()
	await _test_binding_dirty()
	_test_localization()
	_test_translation_keys()
	await _test_button_states()
	await _test_scroll_follow()
	await _test_settings_journey()
	await _test_level_select()
	await _test_action_bar_norm()
	await _test_focus_rows()
	await _test_focus_looping()
	await _test_controller_navigation()
	await _test_focus_skips_invalid()
	await _test_ui_scale_isolation()
	await _test_menu_envelopes()
	await _test_dense_forms()
	await _test_combat_hud_layout()
	await _test_modals_responsive()
	await _test_resolutions()
	_print_summary()


func _print_summary() -> void:
	print("=======================")
	if failures == 0:
		print("TOUS LES TESTS PASSENT")
	else:
		print("%d test(s) en échec" % failures)
	tree.quit(0 if failures == 0 else 1)
