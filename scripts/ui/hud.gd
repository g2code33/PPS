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

@onready var _objective_panel: PanelContainer = $Root/ObjectivePanel
@onready var _objective_text: Label = $Root/ObjectivePanel/ObjectiveRow/ObjectiveText
@onready var _banner: Control = $Root/FeedbackBanner
@onready var _perspective_button: Button = $Root/PerspectiveButton
@onready var _controls_panel: PanelContainer = $Root/ControlsPanel


func _ready() -> void:
	_style_menu_button()
	_style_controls()


func _style_menu_button() -> void:
	var button := $Root/MenuButton as Button
	button.add_theme_color_override("font_color", Color(0.06, 0.09, 0.08, 1))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.949, 0.788, 0.298, 1)
	normal.set_corner_radius_all(8)
	button.add_theme_stylebox_override("normal", normal)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1, 0.86, 0.42, 1)
	hover.set_corner_radius_all(8)
	button.add_theme_stylebox_override("hover", hover)


func _style_controls() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.075, 0.067, 0.84)
	panel_style.border_color = Color(1, 1, 1, 0.14)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 12
	panel_style.content_margin_right = 12
	panel_style.content_margin_top = 4
	panel_style.content_margin_bottom = 4
	_controls_panel.add_theme_stylebox_override("panel", panel_style)
	$Root/ControlsPanel/Controls.add_theme_color_override("font_color", Color(0.91, 0.95, 0.93, 1))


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
