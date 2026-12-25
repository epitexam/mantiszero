class_name UIModals
extends RefCounted

signal blocking_changed(blocked: bool)
signal load_completed(scene: PackedScene)
signal load_failed(message: String)

const Signals := preload("res://scripts/components/signal_link.gd")

const CONFIRM_SCENE := "res://scenes/ui/modals/confirm_modal.tscn"
const TOAST_SCENE := "res://scenes/ui/modals/toast_banner.tscn"
const LOADING_SCENE := "res://scenes/ui/modals/loading_screen.tscn"
const LOADING_CODE := "N05 // SECTOR"

var _layer: CanvasLayer
var _confirm: ConfirmModal
var _toast: ToastBanner
var _loading: LoadingScreen
var _confirm_callback: Callable
var _cancel_callback: Callable


func _init(layer: CanvasLayer) -> void:
	_layer = layer


func confirm(title: String, message: String, on_confirm: Callable,
		on_cancel := Callable()) -> void:
	if _confirm == null or not is_instance_valid(_confirm):
		var scene := load(CONFIRM_SCENE) as PackedScene
		if scene == null:
			return
		_confirm = scene.instantiate() as ConfirmModal
		_layer.add_child(_confirm)
		Signals.attach(_confirm.confirmed, _on_confirm_accepted)
		Signals.attach(_confirm.cancelled, _on_confirm_cancelled)
	_confirm_callback = on_confirm
	_cancel_callback = on_cancel
	blocking_changed.emit(true)
	_confirm.open(title, message)


func _on_confirm_accepted() -> void:
	blocking_changed.emit(false)
	if _confirm_callback.is_valid():
		_confirm_callback.call()
	_confirm_callback = Callable()
	_cancel_callback = Callable()


func _on_confirm_cancelled() -> void:
	blocking_changed.emit(false)
	if _cancel_callback.is_valid():
		_cancel_callback.call()
	_confirm_callback = Callable()
	_cancel_callback = Callable()


func toast(message: String) -> void:
	if _toast == null or not is_instance_valid(_toast):
		var scene := load(TOAST_SCENE) as PackedScene
		if scene == null:
			return
		_toast = scene.instantiate() as ToastBanner
		_layer.add_child(_toast)
	_toast.show_message(message)


func show_loading(path: String, title := "LOADING", cached: PackedScene = null,
		loader := Callable()) -> void:
	if _loading != null and is_instance_valid(_loading):
		return
	var scene := load(LOADING_SCENE) as PackedScene
	if scene == null:
		return
	_loading = scene.instantiate() as LoadingScreen
	_layer.add_child(_loading)
	Signals.attach(_loading.load_completed, _on_load_completed)
	Signals.attach(_loading.load_failed, _on_load_failed)
	blocking_changed.emit(true)
	_loading.start(path, title, LOADING_CODE, cached, loader)


func _on_load_completed(scene: PackedScene) -> void:
	_free_loading()
	blocking_changed.emit(false)
	load_completed.emit(scene)


func _on_load_failed(message: String) -> void:
	_free_loading()
	blocking_changed.emit(false)
	load_failed.emit(message)


func _free_loading() -> void:
	if _loading == null or not is_instance_valid(_loading):
		_loading = null
		return
	var parent := _loading.get_parent()
	if parent != null:
		parent.remove_child(_loading)
	_loading.queue_free()
	_loading = null


func has_loading() -> bool:
	return _loading != null and is_instance_valid(_loading)


func confirm_modal() -> ConfirmModal:
	return _confirm


func modal_state() -> String:
	if _loading != null and is_instance_valid(_loading) and _loading.visible:
		return "LOADING"
	if _confirm != null and is_instance_valid(_confirm) and _confirm.visible:
		return "CONFIRM"
	return "NONE"


func is_blocking() -> bool:
	var loading_open := _loading != null and is_instance_valid(_loading) and _loading.visible
	var confirm_open := _confirm != null and is_instance_valid(_confirm) and _confirm.visible
	return loading_open or confirm_open


func dismiss() -> void:
	if is_instance_valid(_toast):
		_toast.hide()
	if is_instance_valid(_confirm) and _confirm.visible:
		_confirm.close()
		_cancel_callback = Callable()
		_confirm_callback = Callable()
		blocking_changed.emit(false)
