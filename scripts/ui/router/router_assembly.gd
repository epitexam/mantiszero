extends RefCounted

# Assemblage interne du routeur : crée les flux, injecte leurs dépendances et
# orchestre les transitions qui traversent plusieurs services. UIRouter reste
# la façade publique ; aucun autre script n'utilise cette classe directement.

signal screen_pushed(id: StringName)
signal screen_popped(id: StringName)

const Signals := preload("res://scripts/components/signal_link.gd")
const ActionRouter := preload("res://scripts/ui/router/action_router.gd")
const CampaignFlow := preload("res://scripts/ui/router/campaign_flow.gd")
const ResultFlow := preload("res://scripts/ui/router/result_flow.gd")
const TransitionGate := preload("res://scripts/ui/router/transition_gate.gd")
const RouterView := preload("res://scripts/ui/router/router_view.gd")
const RouterVisibility := preload("res://scripts/ui/router/router_visibility.gd")
const NavigationFlow := preload("res://scripts/ui/router/navigation_flow.gd")
const PauseFlow := preload("res://scripts/ui/router/pause_flow.gd")
const RouterInput := preload("res://scripts/ui/router/router_input.gd")
const RouterActions := preload("res://scripts/ui/router/router_actions.gd")
const RouterEvents := preload("res://scripts/ui/router/router_events.gd")
const RouterInspector := preload("res://scripts/ui/router/router_inspector.gd")

var actions := ActionRouter.new()
var campaign := CampaignFlow.new()
var results := ResultFlow.new()
var view := RouterView.new()
var visibility := RouterVisibility.new()
var navigation := NavigationFlow.new()
var pause := PauseFlow.new()
var input := RouterInput.new()
var actions_binder := RouterActions.new()
var event_handlers := RouterEvents.new()
var inspector := RouterInspector.new()
var transition: TransitionGate
var tree: SceneTree


func setup(host: Node, scene_tree: SceneTree) -> void:
	tree = scene_tree
	view.setup(host, func() -> bool: return not results.is_ending())
	visibility.setup(view.menu, view.modals, view.menu_layer)
	navigation.setup(view.menu, actions)
	pause.setup(view.menu, results, view.modals, tree)
	transition = TransitionGate.new(view.modals, tree)
	_actions_setup()
	input.setup(host, tree, view.menu, view.modals, navigation, pause, transition)
	event_handlers.setup(view.menu, view.modals, pause, results, transition)
	inspector.setup(host, view.menu, view.modals)
	_wire_flows()
	Signals.attach(tree.scene_changed, navigation.sync_boot_screen)
	navigation.sync_boot_screen.call_deferred()


func _actions_setup() -> void:
	actions_binder.setup(actions, navigation, pause, campaign, transition, view.modals, tree)


func _wire_flows() -> void:
	Signals.attach(view.menu.screen_pushed, screen_pushed.emit)
	Signals.attach(view.menu.screen_popped, screen_popped.emit)
	Signals.attach(navigation.title_requested, transition.return_to_title)
	Signals.attach(navigation.confirm_requested, view.modals.confirm)
	Signals.attach(navigation.toast_requested, view.modals.toast)
	Signals.attach(campaign.travel_requested, transition.request_travel)
	Signals.attach(campaign.screen_requested, navigation.open_screen)
	Signals.attach(campaign.confirm_requested, view.modals.confirm)
	Signals.attach(campaign.toast_requested, view.modals.toast)
	Signals.attach(campaign.quit_requested, func() -> void: tree.quit())
	Signals.attach(campaign.reload_requested, _reload_scene)
	Signals.attach(results.show_requested, _show_result)
	Signals.attach(event_handlers.finish_requested, _finish_run)
	Signals.attach(transition.scene_committed, clear_stack)
	Signals.attach(transition.toast_requested, view.modals.toast)


func clear_stack(keep_paused := false) -> void:
	if navigation.showing_result():
		EventBus.result_closed.emit()
	navigation.clear()
	visibility.sync_debug_layer()
	if not keep_paused:
		pause.release()


func _reload_scene() -> void:
	if transition.reload_scene():
		clear_stack()


func _finish_run(id: StringName) -> void:
	if not results.finish(id, navigation.showing_result(),
			view.modals.has_loading()):
		return
	pause.acquire()


func _show_result(id: StringName) -> void:
	results.prepare_result()
	view.modals.dismiss()
	clear_stack(true)
	results.complete_result()
	navigation.open_screen(id)
