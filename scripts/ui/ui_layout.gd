class_name UiLayout
extends RefCounted

# Métriques uniques de l'interface : taille logique réellement disponible
# après étirement fenêtre et échelle UI, paliers responsive et marges.
# L'échelle UI ne touche jamais le monde ; elle s'applique aux surfaces UI.

const LEVEL_REGULAR := &"regular"
const LEVEL_COMPACT := &"compact"
const LEVEL_TIGHT := &"tight"

const BREAKPOINT_COMPACT_WIDTH := 960.0
const BREAKPOINT_COMPACT_HEIGHT := 680.0
const BREAKPOINT_TIGHT_WIDTH := 600.0
const BREAKPOINT_TIGHT_HEIGHT := 420.0

const MARGIN_REGULAR := 24.0
const MARGIN_COMPACT := 16.0
const MARGIN_TIGHT := 12.0

const SPACING_REGULAR := 16.0
const SPACING_COMPACT := 12.0
const SPACING_TIGHT := 8.0

const PANEL_PADDING_REGULAR := 16.0
const PANEL_PADDING_COMPACT := 12.0
const PANEL_PADDING_TIGHT := 8.0

const MIN_UI_SCALE := 1.0
const MAX_UI_SCALE := 2.0

const PANEL_MAX_WIDTH := 640.0
const PANEL_MAX_WIDTH_WIDE := 768.0


static func scale_factor() -> float:
	return clampf(SettingsManager.ui_scale, MIN_UI_SCALE, MAX_UI_SCALE)


static func viewport_size(tree: SceneTree) -> Vector2:
	if tree == null or tree.root == null:
		return Vector2(1280, 720)
	return tree.root.get_visible_rect().size


static func logical_size(tree: SceneTree) -> Vector2:
	var scale := maxf(scale_factor(), 0.01)
	return (viewport_size(tree) / scale).max(Vector2.ZERO)


static func level_for_size(size: Vector2) -> StringName:
	if size.x < BREAKPOINT_TIGHT_WIDTH or size.y < BREAKPOINT_TIGHT_HEIGHT:
		return LEVEL_TIGHT
	if size.x < BREAKPOINT_COMPACT_WIDTH or size.y < BREAKPOINT_COMPACT_HEIGHT:
		return LEVEL_COMPACT
	return LEVEL_REGULAR


static func level(tree: SceneTree) -> StringName:
	return level_for_size(logical_size(tree))


static func is_compact(tree: SceneTree) -> bool:
	return level(tree) != LEVEL_REGULAR


static func is_tight(tree: SceneTree) -> bool:
	return level(tree) == LEVEL_TIGHT


static func page_margin(tree: SceneTree) -> float:
	return page_margin_for_size(logical_size(tree))


static func page_margin_for_size(size: Vector2) -> float:
	match level_for_size(size):
		LEVEL_TIGHT:
			return MARGIN_TIGHT
		LEVEL_COMPACT:
			return MARGIN_COMPACT
		_:
			return MARGIN_REGULAR


static func spacing_for_size(size: Vector2) -> float:
	match level_for_size(size):
		LEVEL_TIGHT:
			return SPACING_TIGHT
		LEVEL_COMPACT:
			return SPACING_COMPACT
		_:
			return SPACING_REGULAR


static func spacing(tree: SceneTree) -> float:
	return spacing_for_size(logical_size(tree))


static func padding_for_size(size: Vector2) -> float:
	match level_for_size(size):
		LEVEL_TIGHT:
			return PANEL_PADDING_TIGHT
		LEVEL_COMPACT:
			return PANEL_PADDING_COMPACT
		_:
			return PANEL_PADDING_REGULAR


static func padding(tree: SceneTree) -> float:
	return padding_for_size(logical_size(tree))


## Zone utile d'une surface après application des marges de page.
static func content_size(tree: SceneTree) -> Vector2:
	var margin := page_margin(tree)
	return (logical_size(tree) - Vector2.ONE * margin * 2.0).max(Vector2.ZERO)


## Aligne une boîte en ligne ou en colonne selon le palier, sans réallouer
## les overrides lorsqu'ils sont déjà corrects.
static func configure_box(box: BoxContainer, vertical: bool, separation: int) -> void:
	if box == null:
		return
	if box.vertical != vertical:
		box.vertical = vertical
	if box.get_theme_constant(&"separation") != separation:
		box.add_theme_constant_override(&"separation", separation)


## Applique une même marge sur les quatre côtés d'un conteneur.
static func set_margins(container: MarginContainer, margin: int) -> void:
	set_margins_xy(container, margin, margin)


## Applique des marges horizontales et verticales distinctes.
static func set_margins_xy(container: MarginContainer,
		horizontal: int, vertical: int) -> void:
	if container == null:
		return
	for side: StringName in [&"margin_left", &"margin_right"]:
		if container.get_theme_constant(side) != horizontal:
			container.add_theme_constant_override(side, horizontal)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		if container.get_theme_constant(side) != vertical:
			container.add_theme_constant_override(side, vertical)


## Applique la surface racine d'un écran ou d'une modale : elle occupe la zone
## logique (viewport / échelle UI) puis est mise à l'échelle physique.
static func apply_surface(surface: Control, tree: SceneTree) -> void:
	if surface == null:
		return
	var scale := scale_factor()
	surface.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	surface.position = Vector2.ZERO
	surface.scale = Vector2(scale, scale)
	surface.size = logical_size(tree)


## Insère (une seule fois) l'hôte de mise à l'échelle sous une surface racine.
static func mount_surface(surface: Control) -> UiScaleHost:
	var existing := surface.get_node_or_null("UiScaleHost") as UiScaleHost
	if existing != null:
		return existing
	var host := UiScaleHost.new()
	host.name = "UiScaleHost"
	surface.add_child(host)
	return host
