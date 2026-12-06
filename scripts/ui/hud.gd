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

@onready var _objective_panel: PanelContainer = $Root/ObjectivePanel
@onready var _objective_text: Label = $Root/ObjectivePanel/ObjectiveRow/ObjectiveText
@onready var _banner: Control = $Root/FeedbackBanner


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
