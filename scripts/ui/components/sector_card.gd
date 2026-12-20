class_name SectorCard
extends Button

# Carte de secteur de N05 : index, nom, statut, verrou.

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

@onready var _index: Label = %Index
@onready var _title: Label = %Title
@onready var _meta: Label = %Meta
@onready var _arrow: TextureRect = %Arrow
@onready var _lock: TextureRect = %Lock


func _ready() -> void:
	_index.text = index_text
	_title.text = title_text
	_meta.text = meta_text
	_refresh_lock()


func _refresh_lock() -> void:
	disabled = locked
	_arrow.visible = not locked
	_lock.visible = locked
	_meta.modulate.a = 0.6 if locked else 1.0
