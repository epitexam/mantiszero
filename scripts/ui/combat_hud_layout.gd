class_name CombatHudLayout
extends RefCounted

# Géométrie pure du HUD de combat, dérivée de la taille logique disponible.
# Les cartes de vie restent prioritaires ; les indices secondaires se
# déplacent entre les cartes ou sont masqués quand la place manque.

const CARD_WIDTH := 304.0
const CARD_HEIGHT := 84.0
const CARD_NARROW_WIDTH := 248.0
const CHIP_HEIGHT := 36.0
const CRITICAL_HEIGHT := 26.0
const COMBO_BAR_WIDTH := 120.0
const COMBO_BAR_HEIGHT := 3.0
const TENSION_BAR_MAX_WIDTH := 212.0
const FPS_SIZE := Vector2(104.0, 28.0)
const PERFECT_MAX_WIDTH := 440.0
const PERFECT_HEIGHT := 60.0
const CENTER_MIN_WIDTH := 96.0
const SECTOR_MIN_WIDTH := 320.0
const DODGE_MIN_WIDTH := 140.0
const DAMAGE_PADDING := 28.0
const CARD_TO_DAMAGE := 42.0

var size: Vector2
var level: StringName
var margin: float
var spacing: float
var card_width: float
var narrow_cards: bool
var left_card: Rect2
var right_card: Rect2
var center_hint: Rect2
var dodge: Rect2
var critical: Rect2
var combo: Rect2
var combo_bar: Rect2
var style: Rect2
var tension_bar: Rect2
var finish: Rect2
var help: Rect2
var fps: Rect2
var perfect: Rect2
var damage_min: Vector2
var damage_max: Vector2
var show_center_hint: bool
var show_sector: bool
var show_dodge: bool
var show_combo: bool
var show_style: bool
var show_finish: bool
var show_help: bool


class CardMetrics extends RefCounted:
	var narrow: bool
	var padding: float
	var inner_width: float
	var title_pos: Vector2
	var title_width: float
	var title_size: int
	var hp_pos: Vector2
	var hp_width: float
	var hp_size: int
	var hp_align_right: bool
	var rule_y: float
	var rule_width: float
	var segments: Rect2
	var segment_gap: float
	var caption_pos: Vector2
	var caption_width: float
	var status_pos: Vector2
	var status_width: float
	var text_size: int


func _init(surface_size: Vector2 = Vector2.ZERO) -> void:
	size = surface_size.max(Vector2.ZERO)
	level = UiLayout.level_for_size(size)
	margin = UiLayout.page_margin_for_size(size)
	spacing = UiLayout.spacing_for_size(size)
	var available := maxf(0.0, size.x - margin * 2.0)
	var gap := spacing
	card_width = minf(CARD_WIDTH, maxf(0.0, (available - gap) * 0.5))
	narrow_cards = card_width < CARD_NARROW_WIDTH
	left_card = Rect2(margin, margin, card_width, CARD_HEIGHT)
	right_card = Rect2(size.x - margin - card_width, margin, card_width, CARD_HEIGHT)

	var center_x := left_card.end.x + gap
	var center_width := maxf(0.0, right_card.position.x - gap - center_x)
	center_hint = Rect2(center_x, margin, center_width, CHIP_HEIGHT)
	show_center_hint = center_width >= CENTER_MIN_WIDTH
	show_sector = center_width >= SECTOR_MIN_WIDTH
	dodge = Rect2(center_x, margin + CHIP_HEIGHT + spacing * 0.5,
		center_width, CHIP_HEIGHT)
	show_dodge = center_width >= DODGE_MIN_WIDTH

	critical = Rect2(margin, left_card.end.y, card_width, CRITICAL_HEIGHT)
	var stack_y := critical.end.y + spacing
	combo = Rect2(margin, stack_y, card_width, CHIP_HEIGHT)
	combo_bar = Rect2(margin, combo.end.y, COMBO_BAR_WIDTH, COMBO_BAR_HEIGHT)
	style = Rect2(margin, combo_bar.end.y + spacing, card_width, CHIP_HEIGHT)
	tension_bar = Rect2(margin, style.end.y,
		minf(TENSION_BAR_MAX_WIDTH, card_width), COMBO_BAR_HEIGHT)
	finish = Rect2(margin, style.end.y + spacing, card_width, CHIP_HEIGHT)
	help = Rect2(margin, maxf(margin, size.y - margin - CHIP_HEIGHT),
		available, CHIP_HEIGHT)
	show_combo = combo.end.y <= help.position.y - spacing
	show_style = style.end.y <= help.position.y - spacing
	show_finish = finish.end.y <= help.position.y - spacing
	show_help = level == UiLayout.LEVEL_REGULAR and available > 0.0

	fps = Rect2(size.x - margin - FPS_SIZE.x, right_card.end.y + 4.0,
		FPS_SIZE.x, FPS_SIZE.y)
	var perfect_width := minf(PERFECT_MAX_WIDTH, available)
	var perfect_top := maxf(left_card.end.y, fps.end.y) + spacing * 0.5
	perfect = Rect2((size.x - perfect_width) * 0.5, perfect_top,
		perfect_width, PERFECT_HEIGHT)

	var damage_top := maxf(left_card.end.y, right_card.end.y) + CARD_TO_DAMAGE
	damage_min = Vector2(margin + DAMAGE_PADDING, damage_top)
	damage_max = Vector2(
		maxf(damage_min.x, size.x - margin - DAMAGE_PADDING),
		maxf(damage_min.y, size.y - margin - DAMAGE_PADDING))


func card_metrics(rect: Rect2) -> CardMetrics:
	var metrics := CardMetrics.new()
	metrics.narrow = rect.size.x < CARD_NARROW_WIDTH
	metrics.padding = 8.0 if metrics.narrow else 12.0
	metrics.inner_width = maxf(0.0, rect.size.x - metrics.padding * 2.0)
	metrics.title_pos = Vector2(rect.position.x + metrics.padding,
		rect.position.y + (15.0 if metrics.narrow else 21.0))
	metrics.title_width = metrics.inner_width * (1.0 if metrics.narrow else 0.58)
	metrics.title_size = 10 if metrics.narrow else 12
	if metrics.narrow:
		metrics.hp_pos = Vector2(rect.position.x + metrics.padding,
			rect.position.y + 30.0)
		metrics.hp_width = metrics.inner_width
		metrics.hp_size = 12
		metrics.hp_align_right = false
	else:
		metrics.hp_pos = Vector2(rect.position.x + metrics.padding,
			rect.position.y + 21.0)
		metrics.hp_width = metrics.inner_width
		metrics.hp_size = 14
		metrics.hp_align_right = true
	metrics.rule_y = rect.position.y + (36.0 if metrics.narrow else 30.0)
	metrics.rule_width = maxf(0.0, rect.size.x - 2.0)
	var segment_height := 9.0 if metrics.narrow else 11.0
	var segment_y := rect.position.y + (43.0 if metrics.narrow else 39.0)
	metrics.segments = Rect2(rect.position.x + metrics.padding + 1.0,
		segment_y, maxf(0.0, metrics.inner_width - 2.0), segment_height)
	metrics.segment_gap = 2.0
	var caption_baseline := rect.position.y + (70.0 if metrics.narrow else 72.0)
	metrics.caption_pos = Vector2(rect.position.x + metrics.padding,
		caption_baseline)
	metrics.caption_width = metrics.inner_width * 0.5
	metrics.status_pos = Vector2(rect.position.x + metrics.padding
		+ metrics.inner_width * 0.5, caption_baseline)
	metrics.status_width = metrics.inner_width * 0.5
	metrics.text_size = 10 if metrics.narrow else 13
	return metrics


static func segment_rect(segments: Rect2, gap: float, index: int,
		count := 10) -> Rect2:
	var width := (segments.size.x - gap * float(count - 1)) / float(count)
	return Rect2(segments.position.x + float(index) * (width + gap),
		segments.position.y, maxf(0.0, width), segments.size.y)
