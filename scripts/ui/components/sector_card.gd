class_name SectorCard
extends Button

# Carte de secteur de N05 : index, nom, statut, verrou.
# Comme MenuRowButton, les libellés enfants s'inversent quand le fond clair
# du focus/hover prend le dessus.

@export var index_text := "01":
	set(value):
		index_text = value
		if is_node_ready():
			_index.text = value

@export var title_text := "SECTOR 01":
	set(value):
		title_text = value
		if is_node_ready():
			_title.text = value

@export var meta_text := "ACTIVE // 00:00:00":
	set(value):
		meta_text = value
		if is_node_ready():
			_meta.text = value

@export var locked := false:
	set(value):
		locked = value
		if is_node_ready():
			_refresh_lock()
			_refresh_tone()

@onready var _index: Label = %Index
@onready var _title: Label = %Title
@onready var _meta: Label = %Meta
@onready var _arrow: TextureRect = %Arrow
@onready var _lock: TextureRect = %Lock

var _hovered := false


func _ready() -> void:
	_index.text = index_text
	_title.text = title_text
	_meta.text = meta_text
	_refresh_lock()
	focus_entered.connect(_refresh_tone)
	focus_exited.connect(_refresh_tone)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	button_down.connect(_refresh_tone)
	button_up.connect(_refresh_tone)
	_refresh_tone()


func _on_mouse_entered() -> void:
	_hovered = true
	_refresh_tone()


func _on_mouse_exited() -> void:
	_hovered = false
	_refresh_tone()


func _refresh_lock() -> void:
	disabled = locked
	_arrow.visible = not locked
	_lock.visible = locked
	_meta.modulate.a = 0.6 if locked else 1.0


func _refresh_tone() -> void:
	if not is_node_ready():
		return
	var active := not disabled and (has_focus() or _hovered or button_pressed)
	_index.theme_type_variation = &"MonoTelemetryInverted" if active else &"MonoTelemetry"
	_title.theme_type_variation = &"HeadlineMDInverted" if active else &"HeadlineMD"
	_meta.theme_type_variation = &"MonoTelemetryInverted" if active else &"MonoTelemetry"
	_arrow.modulate = UiTokens.ON_PRIMARY if active else Color.WHITE
