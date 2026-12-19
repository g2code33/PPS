extends CanvasLayer
## HUD — the persistent, glanceable layer only.
##
## What it shows: the current objective (one line, top-centre) and a Menu
## button (top-right, ≥44 px, word not icon). Everything else — transcript,
## panels, prompts, crosshair — lives in its own scene per the design bible's
## "one panel visible at a time" rule.
##
## Not handled here: input. The HUD never grabs keys.

signal menu_requested()
signal perspective_requested()

const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _objective_panel: PanelContainer = $Root/ObjectivePanel
@onready var _objective_text: Label = $Root/ObjectivePanel/ObjectiveRow/ObjectiveText
@onready var _banner: Control = $Root/FeedbackBanner
@onready var _perspective_button: Button = $Root/PerspectiveButton
@onready var _controls_panel: PanelContainer = $Root/ControlsPanel


func _ready() -> void:
	_style_menu_button()
	_style_controls()


func _style_menu_button() -> void:
	MenuStyle.style_button($Root/MenuButton as Button)
	MenuStyle.style_button(_perspective_button)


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


func set_perspective(first_person: bool) -> void:
	_perspective_button.text = "1st person" if first_person else "3rd person"
	_perspective_button.tooltip_text = "Switch to %s person view" % ("third" if first_person else "first")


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
