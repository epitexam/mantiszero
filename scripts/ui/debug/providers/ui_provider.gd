extends DebugProvider


func get_id() -> StringName:
	return &"ui"


func get_title() -> String:
	return "UI INSPECTOR"


func collect() -> Array[DebugRow]:
	var ui := UIRouter.inspect_ui()
	var rows: Array[DebugRow] = []
	rows.append(DebugRow.make("SCENE", ui.scene))
	rows.append(DebugRow.make("STACK", " > ".join(ui.stack) if ui.stack else "-"))
	rows.append(DebugRow.make("MODAL / PAUSE", ui.modal + " / " + ui.pause))
	for field: String in ["focus", "hover"]:
		var path: String = ui[field]
		rows.append(DebugRow.make(field.to_upper(), path.get_base_dir().get_file() + "/" + path.get_file() if path else "-"))
	rows.append(DebugRow.make("DEVICE", ui.device + " / " + ui.locale))
	rows.append(DebugRow.make("LAST ACTION", ui.last_action))
	return rows
