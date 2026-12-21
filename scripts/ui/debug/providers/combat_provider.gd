class_name CombatProvider
extends DebugProvider

# État du temps de combat et compteurs agrégés par l'autoload Debug.

func get_id() -> StringName:
	return &"combat"


func get_title() -> String:
	return "COMBAT"


func collect() -> Array[DebugRow]:
	var rows: Array[DebugRow] = []
	var counters := Debug.get_counters()
	rows.append(DebugRow.make("TIME SCALE", "%.2f" % Engine.time_scale,
		DebugRow.Tone.WARN if Engine.time_scale < 1.0 else DebugRow.Tone.NORMAL))
	rows.append(DebugRow.make("BULLET FACTOR", "%.2f" % TimeDirector.bullet_factor))
	rows.append(DebugRow.make("HITSTOP", "ON" if TimeDirector.hitstop_active else "OFF"))
	rows.append(DebugRow.make("HITS / PERFECT",
		"%d / %d" % [counters[&"hits"], counters[&"perfect_dodges"]]))
	return rows
