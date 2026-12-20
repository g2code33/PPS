extends CanvasLayer
## HUD — the persistent, glanceable gameplay layer.
##
## The scene owns presentation only. PlaySession supplies encounter/shift state
## and patient availability; this node never reads clinical data or moves the
## player. All regions are anchored in hud.tscn and receive a small viewport
## layout pass for narrow screens.

signal menu_requested()
signal perspective_requested()
signal patient_prompt_requested()

const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _root: Control = $Root
@onready var _objective_panel: PanelContainer = $Root/ObjectivePanel
@onready var _objective_tag: Label = $Root/ObjectivePanel/ObjectiveRow/ObjectiveTag
@onready var _objective_text: Label = $Root/ObjectivePanel/ObjectiveRow/ObjectiveText
@onready var _banner: Control = $Root/FeedbackBanner
@onready var _perspective_button: Button = $Root/PerspectiveButton
@onready var _controls_panel: PanelContainer = $Root/ControlsPanel
@onready var _location_panel: HBoxContainer = $Root/LocationPanel
@onready var _shift_label: Label = $Root/ShiftPanel/ShiftLabel
@onready var _shift_progress: ProgressBar = $Root/ShiftPanel/ShiftProgress
@onready var _patient_prompt: Button = $Root/PatientPrompt
@onready var _quick_controls: Label = $Root/QuickControls


func _ready() -> void:
	_style_menu_button()
	_style_controls()
	_style_shift()
	_style_patient_prompt()
	_root.resized.connect(_layout_for_viewport)
	call_deferred("_layout_for_viewport")


func _style_menu_button() -> void:
	MenuStyle.style_button($Root/MenuButton as Button)
	MenuStyle.style_button(_perspective_button)
	$Root/MenuButton.add_theme_font_size_override("font_size", 13)
	_perspective_button.add_theme_font_size_override("font_size", 13)


func _style_controls() -> void:
	MenuStyle.style_panel(_objective_panel)
	MenuStyle.style_panel(_controls_panel)
	# The encounter heading is quiet type over the room, not another large menu
	# card. A faint scrim and text shadows preserve contrast without hiding the
	# pharmacy or the patient.
	var encounter_style := _objective_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if encounter_style != null:
		encounter_style.bg_color = Color(0.012, 0.025, 0.023, 0.12)
		encounter_style.border_color = Color(0.94, 0.76, 0.30, 0.0)
		encounter_style.border_width_left = 0
		encounter_style.border_width_top = 0
		encounter_style.border_width_right = 0
		encounter_style.border_width_bottom = 0
		encounter_style.set_corner_radius_all(0)
		encounter_style.content_margin_left = 0
		encounter_style.content_margin_right = 0
		encounter_style.content_margin_top = 0
		encounter_style.content_margin_bottom = 0
		encounter_style.shadow_size = 0
	_objective_text.add_theme_color_override("font_color", Color(0.94, 0.95, 0.91, 1))
	_objective_tag.add_theme_color_override("font_color", Color(0.94, 0.76, 0.30, 1))
	for label in [_objective_tag, _objective_text]:
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
	for row in _controls_panel.find_children("*", "Label", true, false):
		(row as Label).add_theme_color_override(
			"font_color", Color(0.91, 0.95, 0.93, 1))


func _style_shift() -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.012, 0.025, 0.023, 0.68)
	background.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.94, 0.76, 0.30, 0.95)
	fill.set_corner_radius_all(2)
	_shift_progress.add_theme_stylebox_override("background", background)
	_shift_progress.add_theme_stylebox_override("fill", fill)


func _style_patient_prompt() -> void:
	MenuStyle.style_button(_patient_prompt)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.012, 0.025, 0.023, 0.76)
	normal.border_color = Color(0.94, 0.76, 0.30, 0.52)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Color(0.94, 0.76, 0.30, 1.0)
	focus.set_border_width_all(2)
	_patient_prompt.add_theme_stylebox_override("normal", normal)
	_patient_prompt.add_theme_stylebox_override("hover", focus)
	_patient_prompt.add_theme_stylebox_override("focus", focus)
	_patient_prompt.add_theme_stylebox_override("pressed", focus)
	_patient_prompt.add_theme_color_override("font_color", Color(0.94, 0.95, 0.91, 1))
	_patient_prompt.add_theme_color_override("font_hover_color", Color(0.94, 0.76, 0.30, 1))
	_patient_prompt.add_theme_color_override("font_focus_color", Color(0.94, 0.76, 0.30, 1))


func _layout_for_viewport() -> void:
	var viewport := _root.size
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		return
	var margin := clampf(viewport.x * 0.03125, 20.0, 56.0)
	var content_width := maxf(120.0, viewport.x - margin * 2.0)
	_objective_panel.offset_left = margin
	_objective_panel.offset_top = clampf(viewport.y * 0.135, 72.0, 116.0)
	_objective_panel.offset_right = margin + minf(320.0, content_width)
	_objective_panel.offset_bottom = _objective_panel.offset_top + 62.0
	var shift_panel := _shift_progress.get_parent() as Control
	shift_panel.offset_left = margin
	shift_panel.offset_top = -70.0
	shift_panel.offset_right = margin + minf(200.0, content_width)
	shift_panel.offset_bottom = -24.0
	_shift_progress.custom_minimum_size.x = minf(180.0, content_width)
	_patient_prompt.anchor_left = 0.64
	_patient_prompt.anchor_right = 0.64
	_patient_prompt.anchor_top = 0.58
	_patient_prompt.anchor_bottom = 0.58
	_patient_prompt.offset_left = 0.0
	_patient_prompt.offset_right = minf(180.0, maxf(120.0, viewport.x * 0.14))
	_patient_prompt.offset_top = -20.0
	_patient_prompt.offset_bottom = 20.0
	_location_panel.visible = viewport.x >= 700.0
	_perspective_button.visible = viewport.x >= 800.0
	_quick_controls.visible = viewport.x >= 700.0


## kind: "info" | "success" | "warning" | "safety"
func show_feedback(text: String, kind: String = "info") -> void:
	if _banner.has_method("show_feedback"):
		_banner.call("show_feedback", text, kind)


func set_perspective(first_person: bool) -> void:
	_perspective_button.text = "1st person" if first_person else "3rd person"
	_perspective_button.tooltip_text = "Switch to %s person view" % ("third" if first_person else "first")


## Set the encounter heading without coupling the HUD to EncounterContext.
func set_encounter(index: int, title: String, objective: String) -> void:
	_objective_tag.text = "PATIENT ENCOUNTER %02d" % maxi(1, index)
	_objective_panel.tooltip_text = title
	var trimmed := objective.strip_edges()
	_objective_text.text = trimmed if trimmed != "" else title
	_objective_panel.visible = _objective_text.text != ""


func set_objective(text: String) -> void:
	var trimmed := text.strip_edges()
	_objective_text.text = trimmed
	_objective_panel.visible = trimmed != ""


func clear_objective() -> void:
	set_objective("")


## Progress is a 0–1 value supplied by the encounter queue, never a timer.
func set_shift(index: int, progress: float) -> void:
	_shift_label.text = "SHIFT %02d" % maxi(1, index)
	_shift_progress.value = clampf(progress, 0.0, 1.0) * 100.0


func _on_shift_progress_changed(value: float) -> void:
	_shift_progress.tooltip_text = "Encounter progress: %d%%" % roundi(value)


func set_patient_prompt(available: bool, patient_name: String = "") -> void:
	_patient_prompt.visible = available
	if not available:
		return
	var subject := patient_name.strip_edges()
	_patient_prompt.text = "E   SPEAK TO " + (subject.to_upper() if subject != "" else "PATIENT")


func clear_patient_prompt() -> void:
	set_patient_prompt(false)


func _on_menu_button_pressed() -> void:
	menu_requested.emit()


func _on_perspective_button_pressed() -> void:
	perspective_requested.emit()


func _on_patient_prompt_pressed() -> void:
	patient_prompt_requested.emit()
