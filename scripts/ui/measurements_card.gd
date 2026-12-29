extends CanvasLayer
## Clinical measurements — a dumb card.
##
## Input: set_measurements(dict) with any subset of:
##   systolic_mmhg, diastolic_mmhg, pulse_bpm, respiratory_rate,
##   temperature_c, spo2_percent, height_cm, weight_kg, pain_score_0_10
## Values are displayed as recorded. Absent keys render as "—" plus the
## footnote stays visible; the panel performs no range checking, no scoring,
## no interpretation, and no calculation (e.g. it never derives BMI).

signal closed()

const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")

const FIELDS := [
	["systolic_mmhg", "Blood pressure, systolic", "mmHg"],
	["diastolic_mmhg", "Blood pressure, diastolic", "mmHg"],
	["pulse_bpm", "Pulse", "bpm"],
	["respiratory_rate", "Respiratory rate", "breaths/min"],
	["temperature_c", "Temperature (axillary/oral)", "°C"],
	["spo2_percent", "Oxygen saturation", "%"],
	["height_cm", "Height", "cm"],
	["weight_kg", "Weight", "kg"],
	["pain_score_0_10", "Pain score (0–10)", "/ 10"],
]

@onready var _grid: GridContainer = $Panel/Margin/VBox/Grid
@onready var _panel: PanelContainer = $Panel
@onready var _scrim: ColorRect = $Scrim


func _ready() -> void:
	MenuStyle.apply(self)
	MenuStyle.style_scrim(_scrim, 0.82)
	$Panel/Margin/VBox/Disclaimer.add_theme_color_override("font_color", MenuStyle.MUTED)
	$Panel/Margin/VBox/Footnote.add_theme_color_override("font_color", MenuStyle.MUTED)
	_panel.visible = false
	_scrim.visible = false
	for field in FIELDS:
		_grid.add_child(_row(str(field[1])))
		_grid.add_child(_value_label())
	$Panel/Margin/VBox/Close.grab_focus()


func set_measurements(values: Dictionary) -> void:
	var labels := _grid.get_children()
	for i in FIELDS.size():
		var key := str(FIELDS[i][0])
		var unit := str(FIELDS[i][2])
		var value_label := labels[i * 2 + 1] as Label
		if values.has(key) and values[key] != null:
			value_label.text = "%s %s" % [str(values[key]), unit]
			value_label.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD)
		else:
			value_label.text = "—"
			value_label.add_theme_color_override("font_color", MenuStyle.MUTED)
	_panel.visible = true
	_scrim.visible = true


func _row(label_text: String) -> Label:
	var label := Label.new()
	label.text = label_text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", MenuStyle.PAPER)
	return label


func _value_label() -> Label:
	var label := Label.new()
	label.text = "—"
	label.custom_minimum_size = Vector2(110, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", MenuStyle.MUTED)
	return label


func open() -> void:
	_panel.visible = true
	_scrim.visible = true


func close() -> void:
	_panel.visible = false
	_scrim.visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	# Only while this card is on screen. Ungated, this handler read Escape
	# everywhere in the pharmacy and marked it handled before PlaySession could
	# route it to the pause menu, so Escape looked dead — and it "closed" a card
	# that was already closed.
	if _panel.visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
