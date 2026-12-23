class_name TabShiftsView
extends Control
## Data-driven, full-page rotation desk. The catalog only references checked-in
## learning, clinical and dialogue records; its radar values are explicitly
## illustrative presentation weights, not clinical risk or competency scores.

signal launch_shift_requested(configuration: Dictionary)
signal exit_requested

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")
const ShiftPayoutRules := preload("res://scripts/gameplay/shift_payout.gd")
const ShiftSummaryScript := preload("res://scripts/ui/shift_summary_overlay.gd")

const DECK_PATH := "res://data/learning/rotation_deck.json"
const LEARNING_DIR := "res://data/learning/scenarios"
const CLINICAL_DIR := "res://data/clinical/scenarios"
const DIALOGUE_DIR := "res://data/scenarios/records"
const GOLD := Color(0.878431, 0.729412, 0.258824, 1.0)
const EMERALD := Color(0.129412, 0.721569, 0.45098, 1.0)
const TEXT_PRIMARY := Color(0.96, 0.97, 0.97, 1.0)
const TEXT_MUTED := Color(0.66, 0.72, 0.70, 1.0)
const DARK_SCRIM := Color(0.02, 0.04, 0.03, 0.88)
const AXES := [
	{"id": "allergy_screening", "label": "ALLERGY"},
	{"id": "drug_interactions", "label": "INTERACTIONS"},
	{"id": "dosing_accuracy", "label": "DOSING"},
	{"id": "patient_counseling", "label": "COUNSEL"},
]


class FocusGauge extends Control:
	var values: Array[float] = [0.25, 0.25, 0.25, 0.25]
	var accent := Color(0.878431, 0.729412, 0.258824, 1.0)

	func configure(axis_values: Dictionary, next_accent: Color) -> void:
		values.clear()
		for axis in ["allergy_screening", "drug_interactions", "dosing_accuracy", "patient_counseling"]:
			values.append(clampf(float(axis_values.get(axis, 0.0)), 0.0, 1.0))
		accent = next_accent
		queue_redraw()

	func _draw() -> void:
		if size.x < 40.0 or size.y < 40.0:
			return
		var center := size * 0.5
		var radius := minf(size.x * 0.31, size.y * 0.31)
		for ring in [0.25, 0.5, 0.75, 1.0]:
			var ring_points := PackedVector2Array()
			for index in 4:
				var angle := -PI * 0.5 + TAU * float(index) / 4.0
				ring_points.append(center + Vector2(cos(angle), sin(angle)) * radius * ring)
			ring_points.append(ring_points[0])
			draw_polyline(ring_points, Color(0.82, 0.90, 0.86, 0.18), 1.0, true)
		for index in 4:
			var angle := -PI * 0.5 + TAU * float(index) / 4.0
			draw_line(center, center + Vector2(cos(angle), sin(angle)) * radius,
				Color(0.82, 0.90, 0.86, 0.20), 1.0, true)
		var data_points := PackedVector2Array()
		for index in 4:
			var angle := -PI * 0.5 + TAU * float(index) / 4.0
			data_points.append(center + Vector2(cos(angle), sin(angle)) * radius * values[index])
		var closed_points := data_points.duplicate()
		closed_points.append(data_points[0])
		draw_colored_polygon(data_points, Color(accent.r, accent.g, accent.b, 0.18))
		draw_polyline(closed_points, accent, 2.0, true)
		for point in data_points:
			draw_circle(point, 3.0, accent)
		var font := get_theme_default_font()
		if font == null:
			return
		var label_color := Color(0.78, 0.84, 0.80, 0.86)
		draw_string(font, Vector2(center.x - 24.0, 9.0), "ALLERGY", HORIZONTAL_ALIGNMENT_CENTER, 48.0, 8, label_color)
		draw_string(font, Vector2(center.x + radius + 5.0, center.y + 3.0), "DRUGS", HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, size.x - center.x - radius - 6.0), 7, label_color)
		draw_string(font, Vector2(center.x - 24.0, size.y - 2.0), "DOSING", HORIZONTAL_ALIGNMENT_CENTER, 48.0, 8, label_color)
		draw_string(font, Vector2(0.0, center.y + 3.0), "COUNSEL", HORIZONTAL_ALIGNMENT_RIGHT, maxf(1.0, center.x - radius - 5.0), 8, label_color)


class GradeSeal extends Control:
	var grade := "NEW"
	var accent := Color(0.878431, 0.729412, 0.258824, 1.0)

	func configure(next_grade: String, next_accent: Color) -> void:
		grade = next_grade
		accent = next_accent
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.43
		draw_circle(center, radius, Color(accent.r, accent.g, accent.b, 0.10))
		draw_arc(center, radius, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.86), 1.5, true)
		draw_arc(center, radius - 4.0, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.34), 1.0, true)
		var font := get_theme_default_font()
		if font == null:
			return
		var font_size := 14 if grade.length() <= 1 else 8
		var text_width := font.get_string_size(grade, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		draw_string(font, center + Vector2(-text_width * 0.5, 4.0), grade,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, accent)


var _save_manager: Node
var _career_progression: RefCounted
var _profile: Dictionary = {}
var _shift_history: Array[Dictionary] = []
var _catalog: Array[Dictionary] = []
var _modifiers: Array[Dictionary] = []
var _pre_duty_definitions: Array[Dictionary] = []
var _payout_model: Dictionary = {}
var _selected_rotation_id := ""
var _selected_filter := "all"
var _selected_modifier_id := "standard"
var _sandbox_override := false
var _pre_duty_state: Dictionary = {}
var _filter_group: ButtonGroup
var _filter_buttons: Dictionary = {}
var _rotation_rows: Dictionary = {}
var _modifier_indices: Dictionary = {}
var _profile_connection: Callable
var _career_connection: Callable

var _scrim: ColorRect
var _ribbon: PanelContainer
var _dispatch_label: Label
var _filter_count_label: Label
var _sandbox_check: CheckButton
var _sandbox_badge: PanelContainer
var _sandbox_badge_label: Label
var _catalog_panel: PanelContainer
var _catalog_heading: Label
var _catalog_count: Label
var _catalog_scroll: ScrollContainer
var _catalog_rows: VBoxContainer
var _briefing_panel: PanelContainer
var _briefing_scroll: ScrollContainer
var _briefing_content: VBoxContainer
var _briefing_title: Label
var _briefing_meta: Label
var _briefing_objective: Label
var _review_notice: Label
var _focus_gauge: FocusGauge
var _gate_label: Label
var _gate_badge: PanelContainer
var _gate_badge_label: Label
var _grade_seal: GradeSeal
var _grade_caption: Label
var _payout_label: Label
var _payout_detail: Label
var _payout_box: PanelContainer
var _modifier_option: OptionButton
var _pre_duty_row: HBoxContainer
var _pre_duty_checks: Dictionary = {}
var _launch_button: Button
var _empty_catalog_label: Label


static func load_rotation_catalog() -> Array[Dictionary]:
	var deck := _read_json(DECK_PATH)
	var raw_rotations: Variant = deck.get("rotations", [])
	var result: Array[Dictionary] = []
	if not raw_rotations is Array:
		return result
	for raw_value in raw_rotations as Array:
		if not raw_value is Dictionary:
			continue
		var raw := raw_value as Dictionary
		var scenario_id := str(raw.get("scenario_id", ""))
		var scenario := _read_json("%s/%s.json" % [LEARNING_DIR, scenario_id])
		if scenario.is_empty():
			continue
		var references: Dictionary = scenario.get("clinical_reference_data", {}) as Dictionary
		var clinical_id := str(references.get("clinical_scenario_id", ""))
		var clinical_record := _read_json("%s/%s.json" % [CLINICAL_DIR, clinical_id]) \
			if not clinical_id.is_empty() else {}
		var dialogue_id := str(references.get("dialogue_scenario_id", ""))
		var dialogue_record := _read_json("%s/%s.json" % [DIALOGUE_DIR, dialogue_id]) \
			if not dialogue_id.is_empty() else {}
		var patient_records: Array[Dictionary] = []
		var patient_ids: Array[String] = []
		var raw_patient_ids: Variant = raw.get("patient_scenario_ids", [])
		if raw_patient_ids is Array:
			for patient_id_value in raw_patient_ids as Array:
				var patient_id := str(patient_id_value)
				var patient_record := _read_json("%s/%s.json" % [DIALOGUE_DIR, patient_id])
				if not patient_record.is_empty():
					patient_ids.append(patient_id)
					patient_records.append(patient_record)
		var scenario_is_backed := not clinical_id.is_empty() and not clinical_record.is_empty() \
			or not dialogue_id.is_empty() and not dialogue_record.is_empty()
		if not scenario_is_backed:
			continue
		var objectives: Array = scenario.get("learning_objectives", []) as Array
		var profile: Dictionary = scenario.get("patient_profile", {}) as Dictionary
		var axes: Dictionary = raw.get("focus_axes", {}) as Dictionary
		var item: Dictionary = raw.duplicate(true)
		item["title"] = str(scenario.get("title", scenario_id))
		item["mode"] = str(scenario.get("mode", "guided"))
		item["level"] = str(scenario.get("student_level", "foundation"))
		item["scenario_record"] = scenario
		item["clinical_scenario_id"] = clinical_id
		item["clinical_case_title"] = str(clinical_record.get("title", ""))
		item["dialogue_scenario_id"] = dialogue_id
		item["dialogue_record"] = dialogue_record
		item["patient_scenario_ids"] = patient_ids
		item["patient_records"] = patient_records
		item["patient_count"] = patient_ids.size() if str(raw.get("kind", "")) == "career_day" \
			and not patient_ids.is_empty() else maxi(1, int(raw.get("patient_count", 1)))
		item["objectives"] = objectives.duplicate(true)
		item["patient_summary"] = str(profile.get("summary", ""))
		item["focus_axes"] = axes.duplicate(true)
		item["needs_review"] = bool(scenario.get("needs_review", false))
		result.append(item)
	return result


static func _read_json(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


func configure_data(save_manager: Node, career_progression: RefCounted) -> void:
	_disconnect_data_sources()
	_save_manager = save_manager
	_career_progression = career_progression
	if is_inside_tree():
		_connect_data_sources()
		_refresh_data()


func configure_layout(screen_size: Vector2, workspace_top: float,
		workspace_bottom: float, horizontal_margin: float) -> void:
	if screen_size.x <= 0.0 or screen_size.y <= 0.0 or not is_instance_valid(_ribbon):
		return
	var top := clampf(workspace_top, 72.0, screen_size.y)
	var bottom := clampf(workspace_bottom, top, screen_size.y)
	var margin := clampf(horizontal_margin, 18.0, 42.0)
	var content_width := maxf(0.0, screen_size.x - margin * 2.0)
	_ribbon.position = Vector2(margin, top)
	_ribbon.size = Vector2(content_width, 62.0)
	var zone_top := top + 72.0
	var zone_height := maxf(0.0, bottom - zone_top)
	var gap := 12.0 if content_width >= 900.0 else 8.0
	var usable_width := maxf(0.0, content_width - gap)
	var catalog_width := usable_width * 0.60
	_catalog_panel.position = Vector2(margin, zone_top)
	_catalog_panel.size = Vector2(catalog_width, zone_height)
	_briefing_panel.position = Vector2(margin + catalog_width + gap, zone_top)
	_briefing_panel.size = Vector2(usable_width - catalog_width, zone_height)
	var compact := content_width < 940.0 or zone_height < 440.0
	_catalog_heading.add_theme_font_size_override("font_size", 12 if compact else 14)
	_catalog_count.add_theme_font_size_override("font_size", 8 if compact else 9)
	_filter_count_label.add_theme_font_size_override("font_size", 8 if compact else 9)
	_briefing_title.add_theme_font_size_override("font_size", 14 if compact else 17)
	_briefing_objective.add_theme_font_size_override("font_size", 10 if compact else 11)
	_focus_gauge.custom_minimum_size = Vector2(132.0 if not compact else 106.0, 134.0 if not compact else 120.0)
	_payout_box.custom_minimum_size.x = 126.0 if not compact else 108.0
	_grade_seal.custom_minimum_size = Vector2(42.0, 42.0) if not compact else Vector2(36.0, 36.0)
	for option_check_value in _pre_duty_checks.values():
		var option_check := option_check_value as Button
		option_check.custom_minimum_size.x = 112.0 if not compact else 94.0
		option_check.add_theme_font_size_override("font_size", 7 if not compact else 6)
	_catalog_scroll.queue_sort()
	_briefing_scroll.queue_sort()


func get_rotation_catalog() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for rotation in _catalog:
		copy.append(rotation.duplicate(true))
	return copy


func get_selected_rotation() -> Dictionary:
	var rotation := _find_rotation(_selected_rotation_id)
	return rotation.duplicate(true)


func get_sandbox_override() -> bool:
	return _sandbox_override


func set_sandbox_override(enabled: bool) -> void:
	_sandbox_override = enabled
	if is_instance_valid(_sandbox_check):
		_sandbox_check.set_pressed_no_signal(enabled)
	_update_sandbox_badge()
	_refresh_catalog_rows()
	_refresh_selected_rotation()


func set_duty_modifier(modifier_id: String) -> bool:
	for modifier_index in _modifiers.size():
		if str(_modifiers[modifier_index].get("modifier_id", "")) != modifier_id:
			continue
		_selected_modifier_id = modifier_id
		if is_instance_valid(_modifier_option):
			_modifier_option.select(modifier_index)
		_update_payout_preview()
		return true
	return false


func set_pre_duty_option(option_id: String, enabled: bool) -> bool:
	if not _pre_duty_state.has(option_id):
		return false
	_pre_duty_state[option_id] = enabled
	if _pre_duty_checks.has(option_id):
		var option_button := _pre_duty_checks[option_id] as Button
		option_button.set_pressed_no_signal(enabled)
	return true


func select_rotation(rotation_id: String) -> bool:
	if _find_rotation(rotation_id).is_empty():
		return false
	_selected_rotation_id = rotation_id
	_refresh_catalog_rows()
	_refresh_selected_rotation()
	return true


func build_launch_configuration() -> Dictionary:
	var rotation := _find_rotation(_selected_rotation_id)
	if rotation.is_empty() or (not _sandbox_override and not _rotation_is_accessible(rotation)):
		return {}
	var modifier := _selected_modifier()
	var pre_duty := _pre_duty_state.duplicate(true)
	return {
		"scenario_id": str(rotation.get("scenario_id", "")),
		"mode": str(rotation.get("mode", "guided")),
		"level": str(rotation.get("level", "foundation")),
		"rotation_id": str(rotation.get("rotation_id", "")),
		"rotation_kind": str(rotation.get("kind", "clinical_challenge")),
		"shift_modifier": str(modifier.get("modifier_id", "standard")),
		"projected_multiplier": ShiftPayoutRules.normalize_multiplier(
			float(modifier.get("multiplier", 1.0))),
		"sandbox_override": _sandbox_override,
		"pre_duty_options": pre_duty,
		"rotation_patient_scenario_ids": (rotation.get("patient_scenario_ids", []) as Array).duplicate(),
	}


func _ready() -> void:
	name = "TabShiftsView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_catalog = load_rotation_catalog()
	var deck := _read_json(DECK_PATH)
	_payout_model = deck.get("payout_model", {}) as Dictionary
	var modifier_values: Variant = deck.get("duty_modifiers", [])
	if modifier_values is Array:
		for value in modifier_values as Array:
			if value is Dictionary:
				_modifiers.append((value as Dictionary).duplicate(true))
	var option_values: Variant = deck.get("pre_duty_options", [])
	if option_values is Array:
		for value in option_values as Array:
			if value is Dictionary:
				_pre_duty_definitions.append((value as Dictionary).duplicate(true))
				_pre_duty_state[str((value as Dictionary).get("option_id", ""))] = true
	if not _catalog.is_empty():
		_selected_rotation_id = str(_catalog[0].get("rotation_id", ""))
	_selected_modifier_id = str(_modifiers[0].get("modifier_id", "standard")) \
		if not _modifiers.is_empty() else "standard"
	_build_workspace()
	_connect_data_sources()
	_refresh_data()


func _exit_tree() -> void:
	_disconnect_data_sources()


func _build_workspace() -> void:
	_scrim = ColorRect.new()
	_scrim.name = "ShiftsScrim"
	_scrim.color = DARK_SCRIM
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.focus_mode = Control.FOCUS_NONE
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scrim)
	_build_ribbon()
	_build_catalog_panel()
	_build_briefing_panel()


func reapply_styles() -> void:
	if not is_instance_valid(_ribbon):
		return
	_ribbon.add_theme_stylebox_override("panel", _make_ribbon_style())
	_catalog_panel.add_theme_stylebox_override("panel", ThemeFactory.create_pharmacy_glass_panel("subtle", 10))
	_briefing_panel.add_theme_stylebox_override("panel", ThemeFactory.create_pharmacy_glass_panel("gold", 10))
	_sandbox_badge.add_theme_stylebox_override("panel", _badge_style(GOLD))
	for label_value in find_children("*", "Label", true, false):
		var label := label_value as Label
		if label.has_meta("pps_base_font_color"):
			label.add_theme_color_override("font_color", label.get_meta("pps_base_font_color"))
	for filter_id in _filter_buttons:
		var filter_button := _filter_buttons[filter_id] as Button
		var active := str(filter_id) == _selected_filter
		filter_button.add_theme_font_size_override("font_size", 8)
		filter_button.add_theme_color_override("font_color", TEXT_MUTED)
		filter_button.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
		filter_button.add_theme_color_override("font_pressed_color", GOLD)
		filter_button.add_theme_stylebox_override("normal", _button_style(active, false))
		filter_button.add_theme_stylebox_override("hover", _button_style(active, true))
		filter_button.add_theme_stylebox_override("pressed", _button_style(active, true))
		filter_button.add_theme_stylebox_override("hover_pressed", _button_style(active, true))
	_sandbox_check.add_theme_font_size_override("font_size", 9)
	_sandbox_check.add_theme_color_override("font_color", TEXT_MUTED)
	_sandbox_check.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	_sandbox_check.add_theme_color_override("font_pressed_color", GOLD)
	_sandbox_check.add_theme_stylebox_override("normal", _button_style(false, false))
	_sandbox_check.add_theme_stylebox_override("hover", _button_style(false, true))
	_sandbox_check.add_theme_stylebox_override("pressed", _button_style(true, false))
	_sandbox_check.add_theme_stylebox_override("hover_pressed", _button_style(true, true))
	_modifier_option.add_theme_font_size_override("font_size", 9)
	_modifier_option.add_theme_color_override("font_color", TEXT_PRIMARY)
	_modifier_option.add_theme_color_override("font_hover_color", GOLD)
	_modifier_option.add_theme_color_override("font_pressed_color", GOLD)
	_modifier_option.add_theme_stylebox_override("normal", _button_style(false, false))
	_modifier_option.add_theme_stylebox_override("hover", _button_style(false, true))
	_modifier_option.add_theme_stylebox_override("pressed", _button_style(true, false))
	for option_id in _pre_duty_checks:
		var option_button := _pre_duty_checks[option_id] as Button
		option_button.add_theme_font_size_override("font_size", 7)
		option_button.add_theme_color_override("font_color", TEXT_MUTED)
		option_button.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
		option_button.add_theme_color_override("font_pressed_color", GOLD)
		option_button.add_theme_stylebox_override("normal", _button_style(false, false))
		option_button.add_theme_stylebox_override("hover", _button_style(false, true))
		option_button.add_theme_stylebox_override("pressed", _button_style(true, false))
		option_button.add_theme_stylebox_override("hover_pressed", _button_style(true, true))
	_launch_button.add_theme_font_size_override("font_size", 11)
	_launch_button.add_theme_color_override("font_color", TEXT_PRIMARY)
	_launch_button.add_theme_color_override("font_hover_color", GOLD)
	_launch_button.add_theme_color_override("font_pressed_color", GOLD)
	_launch_button.add_theme_stylebox_override("normal", _launch_style(false))
	_launch_button.add_theme_stylebox_override("hover", _launch_style(true))
	_launch_button.add_theme_stylebox_override("focus", _launch_style(true))
	_launch_button.add_theme_stylebox_override("pressed", _launch_style(true))
	_refresh_catalog_rows()
	_refresh_selected_rotation()
	_update_sandbox_badge()


func _make_ribbon_style() -> StyleBoxFlat:
	var style := ThemeFactory.create_pharmacy_glass_panel("emerald", 10)
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	return style


func _build_ribbon() -> void:
	_ribbon = PanelContainer.new()
	_ribbon.name = "DispatchRibbon"
	_ribbon.mouse_filter = Control.MOUSE_FILTER_STOP
	_ribbon.add_theme_stylebox_override("panel", _make_ribbon_style())
	add_child(_ribbon)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 2)
	_ribbon.add_child(margin)
	var row := HBoxContainer.new()
	row.name = "DispatchControls"
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)
	var dispatch := VBoxContainer.new()
	dispatch.custom_minimum_size = Vector2(144.0, 42.0)
	dispatch.add_theme_constant_override("separation", 1)
	row.add_child(dispatch)
	dispatch.add_child(_make_label("DispatchEyebrow", "TODAY'S DISPATCH", 8, GOLD, false))
	_dispatch_label = _make_label("DispatchDay", "CAREER DAY · 01", 11, TEXT_PRIMARY, false)
	dispatch.add_child(_dispatch_label)
	var separator := VSeparator.new()
	separator.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.18))
	row.add_child(separator)
	_filter_group = ButtonGroup.new()
	_filter_buttons["all"] = _make_filter_button("all", "ALL ROTATIONS")
	_filter_buttons["career_day"] = _make_filter_button("career_day", "CAREER DAY")
	_filter_buttons["clinical_challenge"] = _make_filter_button("clinical_challenge", "CLINICAL CASES")
	for filter_id in ["all", "career_day", "clinical_challenge"]:
		row.add_child(_filter_buttons[filter_id])
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_sandbox_check = CheckButton.new()
	_sandbox_check.name = "SandboxOverride"
	_sandbox_check.text = "SANDBOX OVERRIDE"
	_sandbox_check.custom_minimum_size = Vector2(164.0, 40.0)
	_sandbox_check.focus_mode = Control.FOCUS_ALL
	_sandbox_check.add_theme_font_size_override("font_size", 9)
	_sandbox_check.add_theme_color_override("font_color", TEXT_MUTED)
	_sandbox_check.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	_sandbox_check.add_theme_color_override("font_pressed_color", GOLD)
	_sandbox_check.add_theme_color_override("font_hover_pressed_color", GOLD)
	_sandbox_check.add_theme_stylebox_override("normal", _button_style(false, false))
	_sandbox_check.add_theme_stylebox_override("hover", _button_style(false, true))
	_sandbox_check.add_theme_stylebox_override("pressed", _button_style(true, false))
	_sandbox_check.add_theme_stylebox_override("hover_pressed", _button_style(true, true))
	_sandbox_check.toggled.connect(_on_sandbox_toggled)
	row.add_child(_sandbox_check)
	_sandbox_badge = PanelContainer.new()
	_sandbox_badge.name = "SandboxBadge"
	_sandbox_badge.custom_minimum_size = Vector2(132.0, 30.0)
	_sandbox_badge.add_theme_stylebox_override("panel", _badge_style(GOLD))
	_sandbox_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_label := _make_label("SandboxBadgeText", "SANDBOX · ACTIVE", 8, GOLD, false)
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.custom_minimum_size.x = 124.0
	_sandbox_badge.add_child(badge_label)
	_sandbox_badge_label = badge_label
	_sandbox_badge.hide()
	row.add_child(_sandbox_badge)
	_filter_count_label = _make_label("RotationCount", "0 ROTATIONS", 8, TEXT_MUTED, false)
	_filter_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_filter_count_label.custom_minimum_size.x = 74.0
	row.add_child(_filter_count_label)
	_update_sandbox_badge()


func _make_filter_button(filter_id: String, label_text: String) -> Button:
	var button := Button.new()
	button.name = "Filter_" + filter_id
	button.text = label_text
	button.toggle_mode = true
	button.button_group = _filter_group
	button.custom_minimum_size = Vector2(103.0, 38.0)
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 8)
	button.add_theme_color_override("font_color", TEXT_MUTED)
	button.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_stylebox_override("normal", _button_style(false, false))
	button.add_theme_stylebox_override("hover", _button_style(false, true))
	button.add_theme_stylebox_override("pressed", _button_style(true, false))
	button.add_theme_stylebox_override("hover_pressed", _button_style(true, true))
	button.pressed.connect(_on_filter_pressed.bind(filter_id))
	button.set_meta("filter_id", filter_id)
	return button


func _build_catalog_panel() -> void:
	_catalog_panel = PanelContainer.new()
	_catalog_panel.name = "RotationCatalogPanel"
	_catalog_panel.add_theme_stylebox_override("panel", ThemeFactory.create_pharmacy_glass_panel("subtle", 10))
	_catalog_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_catalog_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 11)
	margin.add_theme_constant_override("margin_bottom", 11)
	_catalog_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	column.add_child(heading)
	_catalog_heading = _make_label("RotationCatalogHeading", "ROTATION CATALOG", 14, TEXT_PRIMARY, false)
	_catalog_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_catalog_heading)
	_catalog_count = _make_label("RotationCatalogCount", "0 AVAILABLE", 9, GOLD, false)
	_catalog_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_catalog_count.custom_minimum_size.x = 96.0
	heading.add_child(_catalog_count)
	var subheading := _make_label("RotationCatalogSubheading", "SELECT A CASE TO REVIEW THE BRIEFING AND CAREER GATE", 8, TEXT_MUTED, false)
	column.add_child(subheading)
	_catalog_scroll = ScrollContainer.new()
	_catalog_scroll.name = "RotationListScroll"
	_catalog_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_catalog_scroll.add_theme_constant_override("scroll_deadzone", 8)
	column.add_child(_catalog_scroll)
	_catalog_rows = VBoxContainer.new()
	_catalog_rows.name = "RotationRows"
	_catalog_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalog_rows.add_theme_constant_override("separation", 7)
	_catalog_scroll.add_child(_catalog_rows)
	_empty_catalog_label = _make_label("EmptyRotationState", "NO ROTATIONS MATCH THIS FILTER.", 10, TEXT_MUTED, false)
	_empty_catalog_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_catalog_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_catalog_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty_catalog_label.hide()
	column.add_child(_empty_catalog_label)


func _build_briefing_panel() -> void:
	_briefing_panel = PanelContainer.new()
	_briefing_panel.name = "TacticalBriefingPanel"
	_briefing_panel.add_theme_stylebox_override("panel", ThemeFactory.create_pharmacy_glass_panel("gold", 10))
	_briefing_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_briefing_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 13)
	margin.add_theme_constant_override("margin_right", 13)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_briefing_panel.add_child(margin)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 8)
	margin.add_child(shell)
	_briefing_scroll = ScrollContainer.new()
	_briefing_scroll.name = "BriefingScroll"
	_briefing_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_briefing_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell.add_child(_briefing_scroll)
	_briefing_content = VBoxContainer.new()
	_briefing_content.name = "BriefingContent"
	_briefing_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_briefing_content.add_theme_constant_override("separation", 7)
	_briefing_scroll.add_child(_briefing_content)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	_briefing_content.add_child(header)
	var header_label := _make_label("BriefingHeader", "TACTICAL BRIEFING", 9, GOLD, false)
	header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_label)
	_review_notice = _make_label("ContentReviewBadge", "CONTENT UNDER REVIEW", 8, GOLD, false)
	_review_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_review_notice.custom_minimum_size.x = 126.0
	header.add_child(_review_notice)
	_briefing_title = _make_label("BriefingTitle", "Select a rotation", 17, TEXT_PRIMARY, true)
	_briefing_title.custom_minimum_size = Vector2(180.0, 42.0)
	_briefing_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_briefing_content.add_child(_briefing_title)
	_briefing_meta = _make_label("BriefingMeta", "CASE RECORD · TRAINING ROTATION", 8, TEXT_MUTED, false)
	_briefing_content.add_child(_briefing_meta)
	_briefing_objective = _make_label("BriefingObjective", "Choose a rotation to preview its source-backed learning objective.", 11, TEXT_PRIMARY, true)
	_briefing_objective.custom_minimum_size.y = 38.0
	_briefing_objective.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_briefing_content.add_child(_briefing_objective)
	var analysis := HBoxContainer.new()
	analysis.name = "AnalysisRow"
	analysis.custom_minimum_size.y = 145.0
	analysis.add_theme_constant_override("separation", 7)
	_briefing_content.add_child(analysis)
	_focus_gauge = FocusGauge.new()
	_focus_gauge.name = "FourAxisFocusGauge"
	_focus_gauge.tooltip_text = "Four illustrative rotation axes: allergy screening, drug interactions, dosing accuracy and patient counselling. Not a clinical score."
	_focus_gauge.custom_minimum_size = Vector2(132.0, 134.0)
	_focus_gauge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	analysis.add_child(_focus_gauge)
	var info := VBoxContainer.new()
	info.name = "GateRewardColumn"
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	analysis.add_child(info)
	info.add_child(_make_label("RankGateHeading", "CAREER RANK GATE", 8, TEXT_MUTED, false))
	_gate_badge = PanelContainer.new()
	_gate_badge.name = "RankGateBadge"
	_gate_badge.custom_minimum_size = Vector2(110.0, 24.0)
	_gate_badge.add_theme_stylebox_override("panel", _badge_style(EMERALD))
	_gate_badge_label = _make_label("RankGateBadgeText", "AVAILABLE", 8, EMERALD, false)
	_gate_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gate_badge_label.custom_minimum_size.x = 102.0
	_gate_badge.add_child(_gate_badge_label)
	info.add_child(_gate_badge)
	_gate_label = _make_label("RankGateDetail", "Foundation access is available.", 9, TEXT_MUTED, true)
	_gate_label.custom_minimum_size.y = 28.0
	_gate_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_gate_label)
	var grade_row := HBoxContainer.new()
	grade_row.add_theme_constant_override("separation", 6)
	grade_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(grade_row)
	_grade_seal = GradeSeal.new()
	_grade_seal.name = "RotationGradeSeal"
	_grade_seal.custom_minimum_size = Vector2(42.0, 42.0)
	grade_row.add_child(_grade_seal)
	var grade_text_column := VBoxContainer.new()
	grade_text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grade_text_column.add_theme_constant_override("separation", 0)
	grade_row.add_child(grade_text_column)
	grade_text_column.add_child(_make_label("GradeHeading", "BEST GRADE", 8, TEXT_MUTED, false))
	_grade_caption = _make_label("GradeCaption", "NEW ROTATION", 9, GOLD, false)
	_grade_caption.custom_minimum_size.x = 82.0
	grade_text_column.add_child(_grade_caption)
	_payout_box = PanelContainer.new()
	_payout_box.name = "ProjectedPayout"
	_payout_box.custom_minimum_size = Vector2(126.0, 48.0)
	_payout_box.add_theme_stylebox_override("panel", _badge_style(EMERALD))
	var payout_column := VBoxContainer.new()
	payout_column.add_theme_constant_override("separation", 0)
	_payout_box.add_child(payout_column)
	payout_column.add_child(_make_label("PayoutHeading", "PROJECTED PAYOUT", 7, TEXT_MUTED, false))
	_payout_label = _make_label("PayoutValue", "250 CR", 13, EMERALD, false)
	payout_column.add_child(_payout_label)
	_payout_detail = _make_label("PayoutDetail", "×1.00 STANDARD", 7, TEXT_MUTED, false)
	payout_column.add_child(_payout_detail)
	grade_row.add_child(_payout_box)
	var modifier_row := HBoxContainer.new()
	modifier_row.add_theme_constant_override("separation", 8)
	var modifier_title := _make_label("ModifierHeading", "DUTY MODIFIER", 8, TEXT_MUTED, false)
	modifier_title.custom_minimum_size.x = 102.0
	modifier_row.add_child(modifier_title)
	_modifier_option = OptionButton.new()
	_modifier_option.name = "DutyModifierOption"
	_modifier_option.custom_minimum_size = Vector2(170.0, 34.0)
	_modifier_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modifier_option.add_theme_font_size_override("font_size", 9)
	_modifier_option.add_theme_stylebox_override("normal", _button_style(false, false))
	_modifier_option.add_theme_stylebox_override("hover", _button_style(false, true))
	_modifier_option.add_theme_stylebox_override("pressed", _button_style(true, false))
	_modifier_option.add_theme_color_override("font_color", TEXT_PRIMARY)
	_modifier_option.add_theme_color_override("font_hover_color", GOLD)
	_modifier_option.add_theme_color_override("font_pressed_color", GOLD)
	for modifier in _modifiers:
		var modifier_id := str(modifier.get("modifier_id", ""))
		var modifier_label := "%s  ·  ×%.2f" % [str(modifier.get("label", "STANDARD")), float(modifier.get("multiplier", 1.0))]
		var option_index := _modifier_option.item_count
		_modifier_option.add_item(modifier_label)
		_modifier_option.set_item_metadata(option_index, modifier_id)
		_modifier_indices[modifier_id] = option_index
	_modifier_option.item_selected.connect(_on_modifier_selected)
	modifier_row.add_child(_modifier_option)
	_briefing_content.add_child(modifier_row)
	var preflight_header := HBoxContainer.new()
	var preflight_label := _make_label("PreDutyHeading", "PRE-DUTY CHECKLIST", 8, TEXT_MUTED, false)
	preflight_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preflight_header.add_child(preflight_label)
	preflight_header.add_child(_make_label("PreDutyNote", "SAVED WITH LAUNCH", 7, TEXT_MUTED, false))
	_briefing_content.add_child(preflight_header)
	_pre_duty_row = HBoxContainer.new()
	_pre_duty_row.name = "PreDutyOptions"
	_pre_duty_row.add_theme_constant_override("separation", 2)
	_briefing_content.add_child(_pre_duty_row)
	for option in _pre_duty_definitions:
		var option_id := str(option.get("option_id", ""))
		var label_text := str(option.get("label", option_id)).to_upper()
		var check := Button.new()
		check.name = "PreDuty_" + option_id
		check.text = label_text
		check.toggle_mode = true
		check.custom_minimum_size = Vector2(112.0, 30.0)
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		check.button_pressed = bool(_pre_duty_state.get(option_id, true))
		check.add_theme_font_size_override("font_size", 7)
		check.add_theme_color_override("font_color", TEXT_MUTED)
		check.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
		check.add_theme_color_override("font_pressed_color", GOLD)
		check.add_theme_stylebox_override("normal", _button_style(false, false))
		check.add_theme_stylebox_override("hover", _button_style(false, true))
		check.add_theme_stylebox_override("pressed", _button_style(true, false))
		check.add_theme_stylebox_override("hover_pressed", _button_style(true, true))
		check.toggled.connect(_on_pre_duty_toggled.bind(option_id))
		_pre_duty_checks[option_id] = check
		_pre_duty_row.add_child(check)
	var focus_note := _make_label("FocusProfileNote", "FOCUS PROFILE IS ILLUSTRATIVE, NOT A CLINICAL SCORE. DUTY MODIFIERS AFFECT CREDITS ONLY; CLINICAL XP AND SAFETY THRESHOLDS DO NOT CHANGE.", 7, TEXT_MUTED, true)
	focus_note.custom_minimum_size = Vector2(180.0, 22.0)
	_briefing_content.add_child(focus_note)
	_launch_button = Button.new()
	_launch_button.name = "LaunchRotation"
	_launch_button.text = "START ROTATION  >"
	_launch_button.custom_minimum_size = Vector2(0.0, 46.0)
	_launch_button.size_flags_horizontal = Control.SIZE_FILL
	_launch_button.focus_mode = Control.FOCUS_ALL
	_launch_button.add_theme_font_size_override("font_size", 11)
	_launch_button.add_theme_color_override("font_color", TEXT_PRIMARY)
	_launch_button.add_theme_color_override("font_hover_color", GOLD)
	_launch_button.add_theme_color_override("font_pressed_color", GOLD)
	_launch_button.add_theme_stylebox_override("normal", _launch_style(false))
	_launch_button.add_theme_stylebox_override("hover", _launch_style(true))
	_launch_button.add_theme_stylebox_override("focus", _launch_style(true))
	_launch_button.add_theme_stylebox_override("pressed", _launch_style(true))
	_launch_button.pressed.connect(_on_launch_pressed)
	shell.add_child(_launch_button)
	var footer := _make_label("LaunchFooter", "Q / E SWITCH TABS  ·  ESC BACK TO HOME", 7, TEXT_MUTED, false)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shell.add_child(footer)
	_update_modifier_option()


func _make_label(node_name: String, value: String, font_size: int,
		color: Color, allow_word_wrap: bool) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.set_meta("pps_base_font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if allow_word_wrap else TextServer.AUTOWRAP_OFF
	label.clip_text = not allow_word_wrap
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button_style(active: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.19, 0.15, 0.96) if active else \
		Color(0.08, 0.12, 0.10, 0.78) if hovered else Color(0.04, 0.07, 0.06, 0.62)
	style.set_corner_radius_all(8)
	style.set_border_width_all(1 if active or hovered else 0)
	style.border_color = GOLD if active else Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.72) if hovered else Color(0.0, 0.0, 0.0, 0.0)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style


func _badge_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.08)
	style.set_border_width_all(1)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.72)
	style.set_corner_radius_all(10)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	return style


func _launch_style(hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.24, 0.16, 0.96) if hovered else Color(0.06, 0.16, 0.11, 0.94)
	style.set_border_width_all(1)
	style.border_color = GOLD if hovered else EMERALD
	style.set_corner_radius_all(9)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


func _on_filter_pressed(filter_id: String) -> void:
	_selected_filter = filter_id
	for key_value in _filter_buttons:
		var button := _filter_buttons[key_value] as Button
		var active := str(key_value) == filter_id
		button.button_pressed = active
		button.add_theme_stylebox_override("normal", _button_style(active, false))
		button.add_theme_stylebox_override("pressed", _button_style(active, true))
	_refresh_catalog_rows()


func _on_sandbox_toggled(enabled: bool) -> void:
	_sandbox_override = enabled
	_update_sandbox_badge()
	_refresh_catalog_rows()
	_refresh_selected_rotation()


func _on_modifier_selected(index: int) -> void:
	if index < 0 or index >= _modifiers.size():
		return
	_selected_modifier_id = str(_modifiers[index].get("modifier_id", "standard"))
	_update_payout_preview()


func _on_pre_duty_toggled(enabled: bool, option_id: String) -> void:
	_pre_duty_state[option_id] = enabled


func _on_rotation_pressed(rotation_id: String) -> void:
	select_rotation(rotation_id)


func _on_launch_pressed() -> void:
	var configuration := build_launch_configuration()
	if configuration.is_empty():
		return
	launch_shift_requested.emit(configuration)


func _refresh_data() -> void:
	_profile = {}
	if _save_manager != null and _save_manager.has_method("get_profile"):
		var value: Variant = _save_manager.call("get_profile")
		if value is Dictionary:
			_profile = (value as Dictionary).duplicate(true)
	_shift_history.clear()
	if _save_manager != null and _save_manager.has_method("get_shift_history"):
		var value: Variant = _save_manager.call("get_shift_history")
		if value is Array:
			for entry in value as Array:
				if entry is Dictionary:
					_shift_history.append((entry as Dictionary).duplicate(true))
	if _catalog.is_empty():
		_catalog = load_rotation_catalog()
	if _selected_rotation_id.is_empty() and not _catalog.is_empty():
		_selected_rotation_id = str(_catalog[0].get("rotation_id", ""))
	var day := maxi(1, int(_profile.get("shift_day", 1)))
	_dispatch_label.text = "CAREER DAY · %02d" % day
	var filter_button: Button = _filter_buttons.get(_selected_filter) as Button
	if filter_button != null:
		filter_button.button_pressed = true
	_catalog_count.text = "%d AVAILABLE" % _catalog.size()
	_refresh_catalog_rows()
	_refresh_selected_rotation()
	_update_sandbox_badge()
	_update_modifier_option()


func _refresh_catalog_rows() -> void:
	if not is_instance_valid(_catalog_rows):
		return
	for child in _catalog_rows.get_children():
		child.queue_free()
	_rotation_rows.clear()
	var visible_rotations: Array[Dictionary] = []
	for rotation in _catalog:
		if _selected_filter == "all" or str(rotation.get("kind", "")) == _selected_filter:
			visible_rotations.append(rotation)
	for index in visible_rotations.size():
		var rotation := visible_rotations[index]
		var row := _build_rotation_row(rotation, index)
		_catalog_rows.add_child(row)
		_rotation_rows[str(rotation.get("rotation_id", ""))] = row
	_empty_catalog_label.visible = visible_rotations.is_empty()
	_catalog_scroll.visible = not visible_rotations.is_empty()
	_filter_count_label.text = "%d ROTATIONS" % visible_rotations.size()
	_catalog_count.text = "%d AVAILABLE" % _catalog.size()


func _build_rotation_row(rotation: Dictionary, index: int) -> Button:
	var rotation_id := str(rotation.get("rotation_id", ""))
	var is_selected := rotation_id == _selected_rotation_id
	var normally_accessible := _rotation_is_accessible(rotation, false)
	var accessible := normally_accessible or _sandbox_override
	var button := Button.new()
	button.name = "Rotation_" + rotation_id
	button.custom_minimum_size = Vector2(0.0, 64.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", _rotation_row_style(is_selected, false))
	button.add_theme_stylebox_override("hover", _rotation_row_style(is_selected, true))
	button.add_theme_stylebox_override("focus", _rotation_row_style(true, true))
	button.add_theme_stylebox_override("pressed", _rotation_row_style(true, true))
	button.pressed.connect(_on_rotation_pressed.bind(rotation_id))
	var content := HBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 9.0
	content.offset_right = -8.0
	content.offset_top = 4.0
	content.offset_bottom = -4.0
	content.add_theme_constant_override("separation", 9)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)
	var number := _make_label("RotationIndex", "%02d" % (index + 1), 12, GOLD if is_selected else TEXT_MUTED, false)
	number.custom_minimum_size = Vector2(28.0, 0.0)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(number)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 2)
	content.add_child(copy)
	var short_title := _short_title(str(rotation.get("title", rotation_id)))
	var title_label := _make_label("RotationTitle", short_title, 10, TEXT_PRIMARY, false)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_child(title_label)
	var level := str(rotation.get("level", "foundation")).to_upper()
	var mode := str(rotation.get("mode", "guided")).to_upper()
	var case_count := maxi(1, int(rotation.get("patient_count", 1)))
	var subcopy := "%s · %s · %d %s" % [mode, level, case_count, "CASES" if case_count != 1 else "CASE"]
	var meta := _make_label("RotationMeta", subcopy, 8, TEXT_MUTED, false)
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_child(meta)
	var status_style_color := GOLD if _sandbox_override and not accessible else EMERALD if accessible else Color(0.94, 0.58, 0.32, 1.0)
	var status := PanelContainer.new()
	status.name = "RotationGateBadge"
	status.custom_minimum_size = Vector2(74.0, 24.0)
	status.add_theme_stylebox_override("panel", _badge_style(status_style_color))
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var status_text := _make_label("GateText", "SANDBOX" if _sandbox_override and not normally_accessible else "OPEN" if accessible else "LOCKED", 7, status_style_color, false)
	status_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_text.custom_minimum_size.x = 66.0
	status.add_child(status_text)
	content.add_child(status)
	return button


func _rotation_row_style(selected: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.18, 0.14, 0.88) if selected else \
		Color(0.09, 0.13, 0.11, 0.84) if hovered else Color(0.04, 0.07, 0.06, 0.53)
	style.set_corner_radius_all(8)
	style.set_border_width_all(1 if selected or hovered else 0)
	style.border_color = GOLD if selected else Color(EMERALD.r, EMERALD.g, EMERALD.b, 0.7) if hovered else Color(0.0, 0.0, 0.0, 0.0)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	return style


func _refresh_selected_rotation() -> void:
	if not is_instance_valid(_briefing_title):
		return
	var rotation := _find_rotation(_selected_rotation_id)
	if rotation.is_empty():
		_briefing_title.text = "No rotation selected"
		_briefing_meta.text = "NO SOURCE-BACKED CASES MATCH THE CURRENT FILTER"
		_briefing_objective.text = "Select another rotation filter or review the data catalog."
		_launch_button.disabled = true
		return
	var kind := str(rotation.get("kind", "clinical_challenge"))
	var title := str(rotation.get("title", rotation.get("scenario_id", "")))
	var clinical_title := str(rotation.get("clinical_case_title", ""))
	var case_count := maxi(1, int(rotation.get("patient_count", 1)))
	var case_label := "CAREER DAY · %d PATIENT RECORDS" % case_count if kind == "career_day" \
		else "CLINICAL CASE · %s" % str(rotation.get("level", "foundation")).to_upper()
	_briefing_title.text = title
	_briefing_meta.text = "%s  ·  %s MODE  ·  %s" % [case_label,
		str(rotation.get("mode", "guided")).to_upper(), str(rotation.get("scenario_id", ""))]
	var objectives: Array = rotation.get("objectives", []) as Array
	if not objectives.is_empty():
		_briefing_objective.text = str(objectives[0])
	elif not str(rotation.get("patient_summary", "")).is_empty():
		_briefing_objective.text = str(rotation.get("patient_summary", ""))
	else:
		_briefing_objective.text = "Open the source-linked clinical case record and follow its assessment objectives."
	if not clinical_title.is_empty() and kind != "career_day":
		_briefing_objective.text = "%s  ·  SOURCE CASE: %s" % [_briefing_objective.text, clinical_title]
	_review_notice.visible = bool(rotation.get("needs_review", false))
	_review_notice.text = "CONTENT UNDER REVIEW" if _review_notice.visible else "SOURCE-LINKED CASE"
	var focus_axes: Dictionary = rotation.get("focus_axes", {}) as Dictionary
	_focus_gauge.configure(focus_axes, GOLD if kind == "career_day" else EMERALD)
	_update_gate_and_grade(rotation)
	_update_payout_preview()
	var can_launch := _sandbox_override or _rotation_is_accessible(rotation)
	_launch_button.disabled = not can_launch
	_launch_button.text = "START ROTATION  >" if can_launch else "SANDBOX OVERRIDE TO UNLOCK"
	for row_id in _rotation_rows:
		var row := _rotation_rows[row_id] as Button
		var active := str(row_id) == _selected_rotation_id
		row.add_theme_stylebox_override("normal", _rotation_row_style(active, false))
		row.add_theme_stylebox_override("hover", _rotation_row_style(active, true))
		row.add_theme_stylebox_override("focus", _rotation_row_style(true, true))
		row.add_theme_stylebox_override("pressed", _rotation_row_style(true, true))


func _update_gate_and_grade(rotation: Dictionary) -> void:
	var normal_access := _rotation_is_accessible(rotation, false)
	var gate_color := EMERALD if normal_access else GOLD if _sandbox_override else Color(0.94, 0.58, 0.32, 1.0)
	var badge_text := "AVAILABLE" if normal_access else "SANDBOX" if _sandbox_override else "LOCKED"
	_gate_badge.add_theme_stylebox_override("panel", _badge_style(gate_color))
	_gate_badge_label.text = badge_text
	_gate_badge_label.add_theme_color_override("font_color", gate_color)
	if _sandbox_override and not normal_access:
		_gate_label.text = "Sandbox bypass is temporary; the selected case stays locked in Career mode and sandbox attempts do not award Clinical XP."
	elif _sandbox_override:
		_gate_label.text = "Sandbox mode is active. Sandbox attempts do not award Clinical XP or change the Career rank record."
	elif normal_access:
		_gate_label.text = "Open to %s. Career rank and case progress use the existing progression record." % _current_rank_label()
	elif _career_progression != null and _career_progression.has_method("access_requirement"):
		_gate_label.text = str(_career_progression.call("access_requirement", str(rotation.get("scenario_id", ""))))
	else:
		_gate_label.text = "This learning level is gated by the current career rank."
	_gate_label.add_theme_color_override("font_color", gate_color if not normal_access else TEXT_MUTED)
	var grade := _best_grade_for_rotation(str(rotation.get("rotation_id", "")))
	var grade_accent := GOLD if grade in ["S", "A", "NEW"] else EMERALD if grade == "B" else \
		Color(0.94, 0.58, 0.32, 1.0) if grade == "C" else TEXT_MUTED
	_grade_seal.configure(grade, grade_accent)
	_grade_caption.text = "NEW ROTATION" if grade == "NEW" else "BEST RECORDED"
	_grade_caption.add_theme_color_override("font_color", grade_accent)


func _update_payout_preview() -> void:
	if not is_instance_valid(_payout_label):
		return
	var modifier := _selected_modifier()
	var multiplier := ShiftPayoutRules.normalize_multiplier(float(modifier.get("multiplier", 1.0)))
	var base_cases := maxi(1, int(_payout_model.get("base_station_cases", 5)))
	var credits_per_case := maxi(0, int(_payout_model.get("credits_per_resolved_case", 50)))
	var base_payout := base_cases * credits_per_case
	var projected := ShiftPayoutRules.calculate_payout(base_payout, multiplier)
	_payout_label.text = "%d CR" % projected
	_payout_detail.text = "%d × %d  ·  ×%.2f" % [base_cases, credits_per_case, multiplier]
	_payout_label.add_theme_color_override("font_color", GOLD if multiplier > 1.0 else EMERALD)
	_payout_box.add_theme_stylebox_override("panel", _badge_style(GOLD if multiplier > 1.0 else EMERALD))


func _update_modifier_option() -> void:
	if not is_instance_valid(_modifier_option):
		return
	for index in _modifiers.size():
		if str(_modifiers[index].get("modifier_id", "")) == _selected_modifier_id:
			_modifier_option.select(index)
			break
	_update_payout_preview()


func _update_sandbox_badge() -> void:
	if not is_instance_valid(_sandbox_badge):
		return
	_sandbox_badge.visible = _sandbox_override
	_sandbox_badge_label.text = "SANDBOX · ACTIVE" if _sandbox_override else ""
	if is_instance_valid(_sandbox_check):
		_sandbox_check.set_pressed_no_signal(_sandbox_override)


func _connect_data_sources() -> void:
	if _save_manager != null and _save_manager.has_signal("profile_updated"):
		_profile_connection = Callable(self, "_on_profile_updated")
		if not _save_manager.is_connected("profile_updated", _profile_connection):
			_save_manager.connect("profile_updated", _profile_connection)
	if _career_progression != null and _career_progression.has_signal("state_changed"):
		_career_connection = Callable(self, "_on_career_state_changed")
		if not _career_progression.is_connected("state_changed", _career_connection):
			_career_progression.connect("state_changed", _career_connection)


func _disconnect_data_sources() -> void:
	if _save_manager != null and is_instance_valid(_save_manager) and _save_manager.has_signal("profile_updated") \
			and _profile_connection.is_valid() and _save_manager.is_connected("profile_updated", _profile_connection):
		_save_manager.disconnect("profile_updated", _profile_connection)
	if _career_progression != null and _career_connection.is_valid() \
			and _career_progression.has_signal("state_changed") \
			and _career_progression.is_connected("state_changed", _career_connection):
		_career_progression.disconnect("state_changed", _career_connection)


func _on_profile_updated(profile: Dictionary) -> void:
	_profile = profile.duplicate(true)
	_refresh_data()


func _on_career_state_changed(_state: Dictionary) -> void:
	_refresh_data()


func _find_rotation(rotation_id: String) -> Dictionary:
	for rotation in _catalog:
		if str(rotation.get("rotation_id", "")) == rotation_id:
			return rotation
	return {}


func _selected_modifier() -> Dictionary:
	for modifier in _modifiers:
		if str(modifier.get("modifier_id", "")) == _selected_modifier_id:
			return modifier
	return _modifiers[0] if not _modifiers.is_empty() else {"modifier_id": "standard", "multiplier": 1.0}


func _rotation_is_accessible(rotation: Dictionary, sandbox: bool = false) -> bool:
	var scenario_id := str(rotation.get("scenario_id", ""))
	if _career_progression != null and _career_progression.has_method("can_access"):
		return bool(_career_progression.call("can_access", scenario_id, sandbox))
	return str(rotation.get("level", "foundation")) == "foundation" or sandbox


func _current_rank_label() -> String:
	if _career_progression != null and _career_progression.has_method("current_rank_definition"):
		var rank: Variant = _career_progression.call("current_rank_definition")
		if rank is Dictionary:
			return str((rank as Dictionary).get("label", "current career rank"))
	return "current career rank"


func _best_grade_for_rotation(rotation_id: String) -> String:
	var best_grade := "NEW"
	var rank_order := {"S": 5, "A": 4, "B": 3, "C": 2, "D": 1}
	for entry in _shift_history:
		if str(entry.get("rotation_id", "")) != rotation_id:
			continue
		var errors := 0
		var case_log: Variant = entry.get("case_log", [])
		if case_log is Array:
			for case_value in case_log as Array:
				if case_value is Dictionary and str((case_value as Dictionary).get("status", "")) == "ERROR":
					errors += 1
		var accuracy := float(entry.get("accuracy", 0.0))
		if accuracy <= 1.0:
			accuracy *= 100.0
		var grade := ShiftSummaryScript.grade_for_accuracy(accuracy, errors)
		if best_grade == "NEW" or int(rank_order.get(grade, 0)) > int(rank_order.get(best_grade, 0)):
			best_grade = grade
	return best_grade


func _short_title(title: String) -> String:
	var parts := title.split(" — ", false, 1)
	if parts.size() > 1:
		return str(parts[0]).strip_edges()
	return title
