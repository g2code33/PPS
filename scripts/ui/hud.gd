extends CanvasLayer
## HUD — the persistent, glanceable gameplay layer.
##
## The scene owns presentation only. PlaySession supplies encounter/shift state
## and patient availability; this node never reads clinical data or moves the
## player. All regions are anchored in hud.tscn and receive a small viewport
## layout pass for narrow screens and UI scaling.

signal menu_requested()
signal perspective_requested()
signal patient_prompt_requested()

const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _root: Control = $Root
@onready var _objective_panel: PanelContainer = $Root/ObjectivePanel
@onready var _objective_tag: Label = $Root/ObjectivePanel/ObjectiveRow/ObjectiveTag
@onready var _objective_text: Label = $Root/ObjectivePanel/ObjectiveRow/ObjectiveText
@onready var _banner: Control = $Root/FeedbackBanner
@onready var _menu_button: Button = $Root/MenuButton
@onready var _perspective_button: Button = $Root/PerspectiveButton
@onready var _controls_panel: PanelContainer = $Root/ControlsPanel
@onready var _location_panel: HBoxContainer = $Root/LocationPanel
@onready var _shift_label: Label = $Root/ShiftPanel/ShiftLabel
@onready var _shift_progress: ProgressBar = $Root/ShiftPanel/ShiftProgress
@onready var _patient_prompt: Button = $Root/PatientPrompt
@onready var _quick_controls: Label = $Root/QuickControls

var _patient_available := false


func _ready() -> void:
	_style_menu_button()
	_style_controls()
	_style_shift()
	_style_patient_prompt()
	_root.resized.connect(_layout_for_viewport)
	call_deferred("_layout_for_viewport")


func _style_menu_button() -> void:
	MenuStyle.style_button(_menu_button)
	MenuStyle.style_button(_perspective_button)
	_menu_button.add_theme_font_size_override("font_size", 14)
	_perspective_button.add_theme_font_size_override("font_size", 14)
	_menu_button.custom_minimum_size.y = 48.0
	_perspective_button.custom_minimum_size.y = 48.0


func _style_controls() -> void:
	MenuStyle.style_panel(_objective_panel)
	MenuStyle.style_panel(_controls_panel)
	# The objective is a compact glass card, not a transparent block of text over
	# a pale shelf. A single hairline and a small shadow preserve room visibility.
	var encounter_style := _objective_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if encounter_style != null:
		encounter_style.bg_color = MenuStyle.GLASS
		encounter_style.border_color = MenuStyle.BORDER
		encounter_style.set_border_width_all(1)
		encounter_style.set_corner_radius_all(6)
		encounter_style.content_margin_left = 12
		encounter_style.content_margin_right = 12
		encounter_style.content_margin_top = 10
		encounter_style.content_margin_bottom = 10
		encounter_style.shadow_size = 0
	_objective_text.add_theme_color_override("font_color", MenuStyle.PAPER)
	_objective_tag.add_theme_color_override("font_color", MenuStyle.GOLD)
	for label in [_objective_tag, _objective_text]:
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
	for row in _controls_panel.find_children("*", "Label", true, false):
		(row as Label).add_theme_color_override("font_color", MenuStyle.PAPER)
	_quick_controls.add_theme_color_override("font_color", MenuStyle.MUTED)
	_quick_controls.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	_quick_controls.add_theme_constant_override("shadow_offset_x", 1)
	_quick_controls.add_theme_constant_override("shadow_offset_y", 1)


func _style_shift() -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = MenuStyle.GLASS
	background.border_color = MenuStyle.BORDER
	background.set_border_width_all(1)
	background.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = MenuStyle.GOLD
	fill.set_corner_radius_all(4)
	_shift_progress.add_theme_stylebox_override("background", background)
	_shift_progress.add_theme_stylebox_override("fill", fill)
	_shift_progress.custom_minimum_size.y = 8.0
	_shift_label.add_theme_color_override("font_color", MenuStyle.PAPER)
	_shift_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	_shift_label.add_theme_constant_override("shadow_offset_x", 1)
	_shift_label.add_theme_constant_override("shadow_offset_y", 1)


func _style_patient_prompt() -> void:
	MenuStyle.style_button(_patient_prompt)
	var normal := StyleBoxFlat.new()
	normal.bg_color = MenuStyle.GLASS
	normal.border_color = Color(MenuStyle.GOLD.r, MenuStyle.GOLD.g, MenuStyle.GOLD.b, 0.62)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = MenuStyle.TEAL
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = MenuStyle.GOLD
	_patient_prompt.add_theme_stylebox_override("normal", normal)
	_patient_prompt.add_theme_stylebox_override("hover", hover)
	_patient_prompt.add_theme_stylebox_override("focus", focus)
	_patient_prompt.add_theme_stylebox_override("pressed", focus)
	_patient_prompt.add_theme_color_override("font_color", MenuStyle.PAPER)
	_patient_prompt.add_theme_color_override("font_hover_color", MenuStyle.TEAL)
	_patient_prompt.add_theme_color_override("font_focus_color", MenuStyle.GOLD)
	_patient_prompt.add_theme_font_size_override("font_size", 15)
	_patient_prompt.custom_minimum_size.y = maxf(_patient_prompt.custom_minimum_size.y, 48.0)


func _layout_for_viewport() -> void:
	var viewport := _root.size
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		return
	var margin := clampf(viewport.x * 0.03125, 20.0, 56.0)
	var content_width := maxf(120.0, viewport.x - margin * 2.0)

	# Top-right actions have a stable 48 px target and a 12 px gap.
	_place_right_button(_menu_button, margin, 96.0, margin)
	_perspective_button.visible = viewport.x >= 800.0
	if _perspective_button.visible:
		_place_right_button(_perspective_button, margin + 108.0, 120.0, margin)

	# The location strip sits below the top actions, never underneath them.
	_location_panel.offset_top = margin + 64.0
	_location_panel.offset_bottom = margin + 82.0
	_location_panel.visible = viewport.x >= 700.0

	var objective_width := minf(360.0, content_width)
	var objective_top := maxf(margin + 104.0, viewport.y * 0.135)
	_objective_panel.offset_left = margin
	_objective_panel.offset_top = objective_top
	_objective_panel.offset_right = margin + objective_width
	_objective_panel.offset_bottom = objective_top + 62.0
	_objective_text.custom_minimum_size.x = maxf(120.0, objective_width - 24.0)

	var shift_panel := _shift_progress.get_parent() as Control
	shift_panel.offset_left = margin
	shift_panel.offset_top = -78.0
	shift_panel.offset_right = margin + minf(220.0, content_width)
	shift_panel.offset_bottom = -24.0
	_shift_progress.custom_minimum_size = Vector2(minf(200.0, content_width), 8.0)

	# Keep the patient action inside the right safe area. Its width grows with the
	# patient's name instead of truncating the action label.
	_patient_prompt.anchor_left = 1.0
	_patient_prompt.anchor_right = 1.0
	_patient_prompt.anchor_top = 0.58
	_patient_prompt.anchor_bottom = 0.58
	var prompt_width := minf(maxf(180.0, _patient_prompt.get_combined_minimum_size().x), content_width)
	_patient_prompt.offset_left = -margin - prompt_width
	_patient_prompt.offset_right = -margin
	_patient_prompt.offset_top = -24.0
	_patient_prompt.offset_bottom = 24.0
	_patient_prompt.visible = _patient_available and viewport.x >= 600.0

	var banner_panel := _banner.get_node_or_null("Panel") as Control
	if banner_panel != null:
		var banner_width := minf(680.0, content_width)
		banner_panel.offset_left = -banner_width * 0.5
		banner_panel.offset_right = banner_width * 0.5
		banner_panel.offset_top = -144.0
		banner_panel.offset_bottom = -84.0

	_quick_controls.visible = viewport.x >= 760.0
	_quick_controls.offset_left = -minf(430.0, content_width)
	_quick_controls.offset_right = -margin
	_quick_controls.offset_top = -42.0
	_quick_controls.offset_bottom = -18.0
	call_deferred("_fit_objective_height")


func _place_right_button(button: Button, right_offset: float, width: float, top: float) -> void:
	button.offset_left = -right_offset - width
	button.offset_right = -right_offset
	button.offset_top = top
	button.offset_bottom = top + 48.0


func _fit_objective_height() -> void:
	if not is_instance_valid(_objective_panel) or not _objective_panel.visible:
		return
	var desired := _objective_panel.get_combined_minimum_size().y
	_objective_panel.offset_bottom = _objective_panel.offset_top + maxf(62.0, desired)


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
	call_deferred("_layout_for_viewport")


func set_objective(text: String) -> void:
	var trimmed := text.strip_edges()
	_objective_text.text = trimmed
	_objective_panel.visible = trimmed != ""
	call_deferred("_layout_for_viewport")


func clear_objective() -> void:
	set_objective("")


## Progress is a 0–1 value supplied by the encounter queue, never a timer.
func set_shift(index: int, progress: float) -> void:
	_shift_label.text = "SHIFT %02d" % maxi(1, index)
	_shift_progress.value = clampf(progress, 0.0, 1.0) * 100.0


func _on_shift_progress_changed(value: float) -> void:
	_shift_progress.tooltip_text = "Encounter progress: %d%%" % roundi(value)


func set_patient_prompt(available: bool, patient_name: String = "") -> void:
	_patient_available = available
	_patient_prompt.visible = available
	if not available:
		return
	var subject := patient_name.strip_edges()
	_patient_prompt.text = "E   SPEAK TO " + (subject.to_upper() if subject != "" else "PATIENT")
	call_deferred("_layout_for_viewport")


func clear_patient_prompt() -> void:
	set_patient_prompt(false)


func _on_menu_button_pressed() -> void:
	menu_requested.emit()


func _on_perspective_button_pressed() -> void:
	perspective_requested.emit()


func _on_patient_prompt_pressed() -> void:
	patient_prompt_requested.emit()
