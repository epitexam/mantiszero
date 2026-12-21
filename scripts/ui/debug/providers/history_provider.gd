extends DebugProvider


func get_id() -> StringName:
	return &"history"


func get_title() -> String:
	return "FRAME / INPUT / COMBAT"


func collect() -> Array[DebugRow]:
	var rows: Array[DebugRow] = []
	var logbook := Debug.history
	if logbook == null or logbook.count == 0:
		rows.append(DebugRow.make("HISTORY", "WAITING"))
		return rows
	var age: int = logbook.offset
	var sample: Dictionary = logbook.at(age)
	var mode := "PAUSED" if Debug.get_tree().paused else "LIVE"
	rows.append(DebugRow.make("%s  -%d / %d" % [mode, age, logbook.count],
			"#%d   %s" % [sample.tick, "HITSTOP" if sample.hitstop else "x%.2f" % sample.scale]))
	rows.append(DebugRow.make("STATE", sample.state))
	rows.append(DebugRow.make("INPUT +/-", sample.edges))
	rows.append(DebugRow.make("HELD", sample.held))
	rows.append(DebugRow.make("BUFFER", sample.buffer))
	rows.append(DebugRow.make("CONSUMED", sample.used))
	rows.append(DebugRow.make("I-FRAMES / PERFECT", sample.windows))
	if sample.has("combat"):
		var combat: Dictionary = sample.combat
		rows.append(DebugRow.make("PARRY / CONFIRM", "%d / %d ms" % [combat.parry_ms, combat.confirm_ms]))
		rows.append(DebugRow.make("STYLE / TENSION", "%s / %d" % [combat.style, combat.tension]))
	rows.append(DebugRow.make("ATTACK", sample.attack))
	rows.append(DebugRow.make("CANCEL", sample.cancels if sample.cancels else "-"))
	rows.append(DebugRow.make("NEAREST", sample.target))
	for event: String in sample.events:
		rows.append(DebugRow.make("CONTACT", event, DebugRow.Tone.WARN))
	rows.append(DebugRow.make("F6 PAUSE  /  INS STEP", "PGUP / PGDN  /  END"))
	# Les ticks sans événement restent accessibles au curseur.
	var shown := 0
	for i in range(age, logbook.count):
		var f: Dictionary = logbook.at(i)
		var summary: String = f.edges
		if not f.used.is_empty():
			summary += " USE " + f.used
		# Les chevauchements répétés restent visibles dans CONTACT et sur la frise.
		for event: String in f.events:
			if not event.ends_with("DUPLICATE"):
				summary += " " + event
				break
		if summary.is_empty():
			continue
		rows.append(DebugRow.make("#%d" % f.tick, summary.strip_edges()))
		shown += 1
		if shown == 5:
			break
	return rows
