extends CanvasLayer
## CinematicOverlay — letterbox bars, subtitle panel and the skip hint.
##
## Presentation only: CutsceneManager decides when this layer is up, what the
## subtitle says and whether skipping is offered. The overlay never reads
## input, never grabs focus and ignores the mouse on every control, so it can
## sit at layer 9 (above the HUD at 5 and the modal cards at 8, below
## Settings 10 / Pause 11 / Results 12) without stealing clicks from the
## screens that outrank it.
##
## Colours come from the shared CinematicMenuStyle constants, which mirror
## the `theme/tokens.tres` design tokens (glass ink, PPS gold, paper) — the
## same values the HUD styles its panels with. Bar animation honours the
## reduced-motion setting by snapping instead of tweening.

const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

## Letterbox bar height in pixels at 720p. Anchors keep it proportional on
## taller viewports because the bars are anchored to the screen edges and the
## offsets below are re-applied from this constant.
const BAR_HEIGHT := 84.0
const BAR_SECONDS := 0.6

var _bar_tween: Tween

@onready var _top_bar: ColorRect = $Root/TopBar
@onready var _bottom_bar: ColorRect = $Root/BottomBar
@onready var _subtitle_panel: PanelContainer = $Root/SubtitlePanel
@onready var _speaker_label: Label = $Root/SubtitlePanel/Column/SpeakerLabel
@onready var _subtitle_label: Label = $Root/SubtitlePanel/Column/SubtitleLabel
@onready var _skip_label: Label = $Root/SkipLabel


func _ready() -> void:
	visible = false
	_style_overlay()
	_set_bars(0.0)
	_subtitle_panel.visible = false


## Raise the letterbox and clear any previous subtitle. Called by the manager
## at cutscene start; safe to call again if a new sequence begins immediately.
func begin(skippable: bool) -> void:
	visible = true
	_skip_label.visible = skippable
	set_subtitle("", "")
	_animate_bars(BAR_HEIGHT)


## Retract the letterbox. The layer hides itself when the tween finishes, or
## immediately when reduced motion is on or a new `begin()` intervenes.
func end() -> void:
	_subtitle_panel.visible = false
	if UiSettings.reduced_motion():
		_set_bars(0.0)
		visible = false
		return
	_animate_bars(0.0, true)


## Show one beat's line. Empty text hides the panel but leaves the bars up,
## which is how a wordless establishing shot reads.
func set_subtitle(speaker: String, text: String) -> void:
	var trimmed := text.strip_edges()
	_subtitle_panel.visible = trimmed != ""
	if trimmed == "":
		return
	_speaker_label.text = speaker.strip_edges().to_upper()
	_speaker_label.visible = _speaker_label.text != ""
	_subtitle_label.text = trimmed


## True between `begin()` and the bar-retract completing.
func is_active() -> bool:
	return visible


## The skip hint is an affordance, not a button: the manager owns the input.
func set_skip_hint_visible(value: bool) -> void:
	_skip_label.visible = value and visible


func _style_overlay() -> void:
	for bar in [_top_bar, _bottom_bar]:
		bar.color = Color(MenuStyle.INK.r, MenuStyle.INK.g, MenuStyle.INK.b, 1.0)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(MenuStyle.GLASS.r, MenuStyle.GLASS.g, MenuStyle.GLASS.b, 0.92)
	style.border_color = Color(MenuStyle.GOLD.r, MenuStyle.GOLD.g, MenuStyle.GOLD.b, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.shadow_size = 0
	_subtitle_panel.add_theme_stylebox_override("panel", style)
	_speaker_label.add_theme_color_override("font_color", MenuStyle.GOLD)
	_speaker_label.add_theme_font_size_override("font_size", 13)
	_subtitle_label.add_theme_color_override("font_color", MenuStyle.PAPER)
	_subtitle_label.add_theme_font_size_override("font_size", 17)
	_skip_label.add_theme_color_override("font_color", MenuStyle.MUTED)
	_skip_label.add_theme_font_size_override("font_size", 13)
	_skip_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	_skip_label.add_theme_constant_override("shadow_offset_x", 1)
	_skip_label.add_theme_constant_override("shadow_offset_y", 1)


func _set_bars(height: float) -> void:
	_top_bar.offset_bottom = height
	_bottom_bar.offset_top = -height


func _animate_bars(height: float, hide_after: bool = false) -> void:
	if _bar_tween != null and _bar_tween.is_valid():
		_bar_tween.kill()
	if UiSettings.reduced_motion():
		_set_bars(height)
		if hide_after:
			visible = false
		return
	_bar_tween = create_tween()
	_bar_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_bar_tween.tween_property(_top_bar, "offset_bottom", height, BAR_SECONDS)
	_bar_tween.parallel().tween_property(_bottom_bar, "offset_top", -height, BAR_SECONDS)
	if hide_after:
		_bar_tween.tween_callback(func() -> void: visible = false)
