class_name DebugRow
extends RefCounted

# Une ligne clé / valeur du panneau N08.

var label := ""
var value := ""


static func make(label_text: String, value_text: String) -> DebugRow:
	var row := DebugRow.new()
	row.label = label_text
	row.value = value_text
	return row
