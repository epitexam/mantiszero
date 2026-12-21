class_name DebugRow
extends RefCounted

# Une ligne clé / valeur du panneau N08.
# `tone` porte la hiérarchie et la sévérité : le panneau choisit la variation.

enum Tone { NORMAL, MUTED, WARN, ERROR }

var label := ""
var value := ""
var tone: Tone = Tone.NORMAL


static func make(label_text: String, value_text: String,
		tone_value: Tone = Tone.NORMAL) -> DebugRow:
	var row := DebugRow.new()
	row.label = label_text
	row.value = value_text
	row.tone = tone_value
	return row
