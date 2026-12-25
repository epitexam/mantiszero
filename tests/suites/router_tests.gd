extends TestCase

# Suite dédiée au routeur : flux, porte de transition et services extraits.

const Signals := preload("res://scripts/components/signal_link.gd")
const ActionRouter := preload("res://scripts/ui/router/action_router.gd")
const TransitionGate := preload("res://scripts/ui/router/transition_gate.gd")


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	_test_action_router()
	await _test_title_load_failure()
	print("ROUTER ", failures)
	tree.quit(1 if failures else 0)


func _test_action_router() -> void:
	var router := ActionRouter.new()
	var calls: Array[String] = []
	var payloads: Array[Variant] = []
	router.bind(&"simple", func() -> void: calls.append("simple"))
	router.bind_payload(&"payload", func(value: Variant) -> void:
		calls.append("payload")
		payloads.append(value))
	check("ActionRouter : action simple", router.dispatch(&"simple", null))
	check("ActionRouter : handler simple appelé", calls == ["simple"])
	var data := {"level_id": "level_01"}
	check("ActionRouter : action avec payload", router.dispatch(&"payload", data))
	check("ActionRouter : payload transmis", calls == ["simple", "payload"]
			and payloads.size() == 1 and str(payloads[0]) == str(data))


func _test_title_load_failure() -> void:
	var layer := CanvasLayer.new()
	tree.root.add_child(layer)
	var modals := UIModals.new(layer)
	var gate := TransitionGate.new(modals, tree,
			TransitionGate.TITLE_SCENE, TransitionGate.GAMEPLAY_SCENE,
			func(_path: String) -> PackedScene: return null)
	var toasts: Array[String] = []
	Signals.attach(gate.toast_requested, func(message: String) -> void: toasts.append(message))
	GameState.pending_travel = {"level_id": "level_01", "room_cell": Vector2i.ZERO}
	gate.return_to_title()
	check("Titre : chargement ouvert", modals.has_loading() and modals.is_blocking())
	var settled := await wait_until(func() -> bool: return not modals.has_loading(), 120)
	check("Titre : échec libère la modale", settled and not modals.is_blocking())
	check("Titre : échec vide le voyage en attente", GameState.pending_travel.is_empty())
	check("Titre : échec signalé par toast",
			toasts.size() == 1 and toasts[0].contains("title_screen.tscn"))
	layer.queue_free()
	await ticks(2)
