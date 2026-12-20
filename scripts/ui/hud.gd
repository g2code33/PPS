extends CanvasLayer
## HUD — the persistent, glanceable layer only.
##
## What it shows: which session you are in (mode, level, scenario), the current
## objective (one line, under the bar), the camera state, and a Menu button. All
## three sit in one top bar, because they answer one question — "where am I?" —
## and splitting them across corners makes the player hunt for it. Everything
## else — transcript, panels, prompts, crosshair — lives in its own scene per the
## design bible's "one panel visible at a time" rule.
##
## Not handled here: input. The HUD never grabs keys.

signal menu_requested()
signal perspective_requested()

const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
## A state reads better with a dot than with an icon: the chip is pressable, but
## what it reports is which camera you are looking through.
const STATE_DOT := "●"

@onready var _objective_panel: PanelContainer = $Root/ObjectivePanel
@onready var _objective_text: Label = $Root/ObjectivePanel/ObjectiveRow/ObjectiveText
@onready var _banner: Control = $Root/FeedbackBanner
@onready var _top_bar: PanelContainer = $Root/TopBar
@onready var _mode_value: Label = $Root/TopBar/Bar/ModeChip/ModeValue
@onready var _level_value: Label = $Root/TopBar/Bar/LevelChip/LevelValue
@onready var _scenario_value: Label = $Root/TopBar/Bar/ScenarioChip/ScenarioValue
@onready var _perspective_button: Button = $Root/TopBar/Bar/PerspectiveButton
@onready var _menu_button: Button = $Root/TopBar/Bar/MenuButton
@onready var _controls_panel: PanelContainer = $Root/ControlsPanel


func _ready() -> void:
	_style_top_bar()
	_style_controls()


func _style_top_bar() -> void:
	MenuStyle.style_panel(_top_bar)
	MenuStyle.style_button(_menu_button)
	MenuStyle.style_button(_perspective_button)
	# The bar's own type is smaller than a menu's: it is reference, not action.
	for label in [_top_bar.find_child("ModeKey", true, false),
			_top_bar.find_child("LevelKey", true, false),
			_top_bar.find_child("ScenarioKey", true, false)]:
		if label is Label:
			(label as Label).add_theme_color_override(
				"font_color", Color(0.70, 0.77, 0.72, 1))
	for label in [_mode_value, _level_value, _scenario_value]:
		label.add_theme_color_override("font_color", Color(0.94, 0.95, 0.91, 1))
	_mode_value.add_theme_color_override("font_color", Color(0.94, 0.76, 0.30, 1))
	_scenario_value.add_theme_color_override("font_color", Color(0.94, 0.95, 0.91, 1))


func _style_controls() -> void:
	MenuStyle.style_panel(_objective_panel)
	MenuStyle.style_panel(_controls_panel)
	_objective_text.add_theme_color_override("font_color", Color(0.94, 0.95, 0.91, 1))
	$Root/ObjectivePanel/ObjectiveRow/ObjectiveTag.add_theme_color_override(
		"font_color", Color(0.94, 0.76, 0.30, 1))
	# The legend is several labels now (one per row); colour them all.
	for row in _controls_panel.find_children("*", "Label", true, false):
		(row as Label).add_theme_color_override(
			"font_color", Color(0.91, 0.95, 0.93, 1))


## Fill the session bar. Called once by PlaySession after the encounter context
## is resolved, and again if the student changes mode without leaving the room.
##
## Empty strings are shown as an em dash rather than hidden: a bar that collapses
## to two chips looks like a bug, and "no level selected" is information.
func set_session(mode: String, level: String, scenario: String) -> void:
	_mode_value.text = _or_dash(mode)
	_level_value.text = _or_dash(level)
	_scenario_value.text = _or_dash(scenario)
	_scenario_value.tooltip_text = scenario


func _or_dash(value: String) -> String:
	var trimmed := value.strip_edges()
	return trimmed if trimmed != "" else "—"


func set_perspective(first_person: bool) -> void:
	_perspective_button.text = "%s %s person" % [STATE_DOT, "1st" if first_person else "3rd"]
	_perspective_button.tooltip_text = "Switch to %s person view (V)" % (
		"third" if first_person else "first")


func set_objective(text: String) -> void:
	var trimmed := text.strip_edges()
	_objective_text.text = trimmed
	_objective_panel.visible = trimmed != ""


func clear_objective() -> void:
	set_objective("")


## kind: "info" | "success" | "warning" | "safety"
func show_feedback(text: String, kind: String = "info") -> void:
	if _banner.has_method("show_feedback"):
		_banner.call("show_feedback", text, kind)


func _on_menu_button_pressed() -> void:
	menu_requested.emit()


func _on_perspective_button_pressed() -> void:
	perspective_requested.emit()
