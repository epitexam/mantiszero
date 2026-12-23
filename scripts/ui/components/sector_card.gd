class_name SectorCard
extends Button

const Signals := preload("res://scripts/components/signal_link.gd")

# Carte de secteur de N05 : index, nom, statut, verrou, état actif persistant.
# Les libellés enfants s'inversent quand le fond passe en clair (actif, focus,
# hover), sinon on obtient du blanc sur blanc.

@export var index_text := "01":
	set(value):
		index_text = value
		if is_node_ready():
			_index.text = value

@export var title_text := "SECTOR 01":
	set(value):
		title_text = value
		accessibility_name = value
		if is_node_ready():
			_title.text = value

@export var meta_text := "ACTIVE // 00:00:00":
	set(value):
		meta_text = value
		accessibility_description = value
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

var _active := false
var _hovered := false


func _ready() -> void:
	_index.text = index_text
	_title.text = title_text
	_meta.text = meta_text
	_refresh_variation()
	_refresh_lock()
	Signals.attach(focus_entered, _refresh_tone)
	Signals.attach(focus_entered, UIAudio.play_focus_tick)
	Signals.attach(pressed, UIAudio.play_confirm_clack)
	Signals.attach(focus_exited, _refresh_tone)
	Signals.attach(mouse_entered, _on_mouse_entered)
	Signals.attach(mouse_exited, _on_mouse_exited)
	Signals.attach(button_down, _refresh_tone)
	Signals.attach(button_up, _refresh_tone)
	_refresh_tone()


## État de sélection persistant (indépendant du focus).
func set_active(active: bool) -> void:
	_active = active
	if is_node_ready():
		_refresh_variation()
		_refresh_lock()
		_refresh_tone()


func is_active() -> bool:
	return _active


func _on_mouse_entered() -> void:
	_hovered = true
	_refresh_tone()


func _on_mouse_exited() -> void:
	_hovered = false
	_refresh_tone()


func _refresh_variation() -> void:
	theme_type_variation = &"SectorCardActive" if _active else &"SectorCard"


func _refresh_lock() -> void:
	disabled = locked
	_lock.visible = locked
	_arrow.visible = _active and not locked
	modulate.a = 0.6 if locked else 1.0


func _refresh_tone() -> void:
	if not is_node_ready():
		return
	var light_background := not disabled and (
		_active or has_focus() or _hovered or button_pressed)
	_index.theme_type_variation = &"MonoTelemetryInverted" if light_background else &"MonoTelemetry"
	_title.theme_type_variation = &"HeadlineMDInverted" if light_background else &"HeadlineMD"
	_meta.theme_type_variation = &"MonoTelemetryInverted" if light_background else &"MonoTelemetry"
	_arrow.modulate = UiTokens.ON_PRIMARY if light_background else Color.WHITE
