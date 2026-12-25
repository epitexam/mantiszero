extends SceneTree

const DataValidator := preload("res://scripts/data/data_validator.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var errors := DataValidator.validate_all()
	_expect("Données du projet valides", errors.is_empty(), str(errors))
	var swipe := load("res://data/attacks/grunt_swipe.tres") as AttackData
	_expect("grunt_swipe déclare playable_active_time",
		swipe != null and is_equal_approx(swipe.playable_active_time, 0.12))
	if swipe != null:
		var grunt_script := load("res://scripts/enemies/grunt.gd") as GDScript
		_expect("Script Grunt disponible", grunt_script != null and grunt_script.can_instantiate())
		if grunt_script != null and grunt_script.can_instantiate():
			var created: Variant = grunt_script.new()
			if created is Node:
				var grunt: Node = created
				grunt.set("attack_data", swipe)
				_expect("Grunt joue la durée active déclarée",
					is_equal_approx(_float_value(grunt.call("active_duration")), 0.12))
				grunt.free()
			var fallback_created: Variant = grunt_script.new()
			if fallback_created is Node:
				var fallback: Node = fallback_created
				_expect("Grunt conserve la durée de repli",
					is_equal_approx(_float_value(fallback.call("active_duration")), 0.12))
				_expect("Grunt garde active_time historique à 0.12",
					is_equal_approx(_float_value(fallback.get("active_time")), 0.12))
				fallback.free()

	var bad := AttackData.new()
	bad.duration = 0.0
	bad.cancel_window = -1.0
	bad.playable_active_time = -1.0
	bad.dash_frames = Vector2i(3, 1)
	_expect("Attaque invalide : durée et fenêtres", bad.validate().size() >= 4)
	var frame := HitboxFrame.new()
	frame.frame_start = 4
	frame.frame_end = 2
	frame.rect = Rect2()
	frame.damage = 0
	frame.hitstun = -1.0
	frame.hit_group = -1
	_expect("Frame de hitbox invalide", frame.validate(10).size() >= 5)
	var motion := MotionFrame.new()
	motion.frame = 12
	motion.velocity = Vector2(INF, 0)
	_expect("Frame de mouvement invalide", motion.validate(10).size() >= 2)

	var room := Room.new()
	_expect("Salle sans marqueurs refusée", not room.validate_markers().is_empty())
	var entries := Node2D.new()
	entries.name = "Entries"
	room.add_child(entries)
	var entry := Marker2D.new()
	entry.name = "Entry_Left"
	entries.add_child(entry)
	_expect("Salle avec entrée de repli valide", room.validate_markers().is_empty())
	entry.name = "Entry_Inconnue"
	_expect("Marqueur d'entrée inconnu refusé", not room.validate_markers().is_empty())
	room.free()

	if _failures == 0:
		print("DATA OK")
		quit(0)
	else:
		print("DATA FAIL ", _failures)
		quit(1)


func _float_value(value: Variant) -> float:
	if value is float:
		var result: float = value
		return result
	return 0.0


func _expect(label: String, ok: bool, detail := "") -> void:
	if ok:
		print("PASS ", label)
	else:
		_failures += 1
		print("FAIL ", label, " ", detail)
