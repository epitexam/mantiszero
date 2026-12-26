extends RefCounted

# Table des actions de menu : traduit MenuActions en appels aux flux sans
# mettre de logique de navigation dans la façade UIRouter.

const ActionRouter := preload("res://scripts/ui/router/action_router.gd")
const CampaignFlow := preload("res://scripts/ui/router/campaign_flow.gd")
const NavigationFlow := preload("res://scripts/ui/router/navigation_flow.gd")
const PauseFlow := preload("res://scripts/ui/router/pause_flow.gd")
const TransitionGate := preload("res://scripts/ui/router/transition_gate.gd")

var _actions: ActionRouter
var _navigation: NavigationFlow
var _pause: PauseFlow
var _campaign: CampaignFlow
var _transition: TransitionGate
var _modals: UIModals
var _tree: SceneTree


func setup(actions: ActionRouter, navigation: NavigationFlow, pause: PauseFlow,
		campaign: CampaignFlow, transition: TransitionGate, modals: UIModals,
		tree: SceneTree) -> void:
	_actions = actions
	_navigation = navigation
	_pause = pause
	_campaign = campaign
	_transition = transition
	_modals = modals
	_tree = tree
	_actions.bind(MenuActions.BACK, _navigation.pop_screen)
	_actions.bind(MenuActions.MAIN_MENU, _navigation.open_screen.bind(&"N01"))
	_actions.bind(MenuActions.SETTINGS, _navigation.open_screen.bind(&"N03"))
	_actions.bind(MenuActions.VIDEO, _navigation.open_screen.bind(&"N04"))
	_actions.bind(MenuActions.KEYBINDS, _navigation.open_screen.bind(&"N06"))
	_actions.bind(MenuActions.MENU_CONTROLS, _navigation.open_screen.bind(&"N07"))
	_actions.bind(MenuActions.CREDITS, _navigation.open_screen.bind(&"N11"))
	_actions.bind(MenuActions.LEVEL_SELECT, _navigation.open_screen.bind(&"N05"))
	_actions.bind(MenuActions.PAUSE_RESUME, _pause.close)
	_actions.bind(MenuActions.GAME_RESTART, _restart_game)
	_actions.bind(MenuActions.GAME_NEXT_SECTOR, _campaign.deploy_next_sector)
	_actions.bind(MenuActions.GAME_REPLAY, _campaign.replay_sector)
	_actions.bind_payload(MenuActions.GAME_DEPLOY, _campaign.request_deploy)
	_actions.bind(MenuActions.GAME_QUIT, _campaign.request_quit)
	_actions.bind(MenuActions.CONTINUE, _continue_game)
	_actions.bind(MenuActions.NEW_GAME, _campaign.new_game)
	_actions.bind(MenuActions.TITLE, _transition.return_to_title)
	_actions.bind(MenuActions.SETTINGS_APPLY, _apply_settings)
	_actions.bind(MenuActions.SETTINGS_RESET, _reset_settings)


func _restart_game() -> void:
	_campaign.restart_game(_tree.current_scene)


func _continue_game() -> void:
	_campaign.continue_game()


func _apply_settings() -> void:
	_modals.toast(tr("SETTINGS SAVED")
			if SettingsManager.save_settings() == OK else tr("SAVE FAILED"))


func _reset_settings() -> void:
	_modals.confirm(tr("RESET SETTINGS?"),
			tr("All settings will be restored to their defaults."),
			_confirm_reset_settings)


func _confirm_reset_settings() -> void:
	SettingsManager.reset_to_defaults()
	_modals.toast(tr("SETTINGS RESET"))
