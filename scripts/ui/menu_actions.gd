class_name MenuActions
extends RefCounted

# Actions génériques émises par les écrans de menu vers l'UIRouter.
# Les écrans ne connaissent que ces identifiants, pas la navigation concrète.

const BACK := &"back"
const SETTINGS := &"screen.settings"
const VIDEO := &"screen.video"
const KEYBINDS := &"screen.keybinds"
const MENU_CONTROLS := &"screen.menu_controls"
const CREDITS := &"screen.credits"
const LEVEL_SELECT := &"screen.level_select"
const TITLE := &"screen.title"
const PAUSE_RESUME := &"pause.resume"
const GAME_RESTART := &"game.restart"
const GAME_DEPLOY := &"game.deploy"
const GAME_QUIT := &"game.quit"
const SETTINGS_APPLY := &"settings.apply"
const SETTINGS_RESET := &"settings.reset"
