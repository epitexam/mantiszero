extends DebugProvider


func get_id() -> StringName:
	return &"ui"


func get_title() -> String:
	return "UI INSPECTOR"


func collect() -> Array[DebugRow]:
	var ui := UIRouter.inspect_ui()
	var stack: PackedStringArray = ui.stack
	var rows: Array[DebugRow] = []
	rows.append(DebugRow.make("SCENE", str(ui.scene)))
	rows.append(DebugRow.make("STACK", " > ".join(stack) if stack else "-"))
	rows.append(DebugRow.make("MODAL / PAUSE", "%s / %s" % [ui.modal, ui.pause]))
	for field: String in ["focus", "hover"]:
		var path: String = ui[field]
		rows.append(DebugRow.make(field.to_upper(), path.get_base_dir().get_file() + "/" + path.get_file() if path else "-"))
	rows.append(DebugRow.make("DEVICE", "%s / %s" % [ui.device, ui.locale]))
	rows.append(DebugRow.make("LAST ACTION", str(ui.last_action)))
	return rows
