extends PanelContainer
## Inline mode and scenario selector for the title menu.
##
## This is a normal Control in the menu tree, not a popup. It reads the same
## learning scenario records and encounter preferences as character_select.gd,
## then hands the selected case back to the existing career/setup flow.

signal learning_started(mode: String, level: String, scenario_id: String)
signal guide_requested()
signal close_requested()

const SCENARIOS_DIR := "res://data/learning/scenarios/"
const ENCOUNTER_CONFIG := "user://pps_encounter.cfg"
const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

const MODES := ["guided", "independent"]
const LEVELS := ["foundation", "intermediate", "advanced"]

var _scenarios: Array[Dictionary] = []
var _scenario_buttons: Dictionary = {}
var _mode_buttons: Dictionary = {}
var _level_buttons: Dictionary = {}
var _mode_group: ButtonGroup
var _level_group: ButtonGroup
var _scenario_group: ButtonGroup
var _mode := "guided"
var _level := "intermediate"
var _selected_scenario_id := ""

var _mode_row: HBoxContainer
var _level_row: HBoxContainer
var _scenario_list: VBoxContainer
var _scenario_viewport: Control
var _scenario_count: Label
var _selection_summary: Label
var _start_button: Button
var _guide_button: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_scenarios = _read_scenarios()
	_load_preferences()
	_build_interface()
	_refresh_selection()


func open_panel() -> void:
	visible = true
	var selected := _scenario_buttons.get(_selected_scenario_id) as Button
	if selected != null:
		selected.call_deferred("grab_focus")
	elif not _mode_buttons.is_empty():
		(_mode_buttons.get(_mode) as Button).call_deferred("grab_focus")


func close_panel() -> void:
	visible = false
	close_requested.emit()


func is_open() -> bool:
	return visible


func configure_viewport(viewport_size: Vector2) -> void:
	if _scenario_viewport == null or _selection_summary == null:
		return
	if viewport_size.y < 400.0:
		_scenario_viewport.custom_minimum_size.y = 50.0
		_selection_summary.visible = false
	elif viewport_size.y < 480.0:
		_scenario_viewport.custom_minimum_size.y = 76.0
		_selection_summary.visible = true
	elif viewport_size.y < 580.0:
		_scenario_viewport.custom_minimum_size.y = 96.0
		_selection_summary.visible = true
	else:
		_scenario_viewport.custom_minimum_size.y = 158.0
		_selection_summary.visible = true
	_scenario_viewport.update_minimum_size()
	update_minimum_size()


func _build_interface() -> void:
	var panel_style := ThemeFactory.create_pharmacy_glass_panel("emerald", 10)
	add_theme_stylebox_override("panel", panel_style)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)

	var heading := VBoxContainer.new()
	heading.name = "Heading"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", 1)
	header.add_child(heading)

	var eyebrow := _make_label("PRACTICE SETUP", 9, ThemeFactory.COL_EMERALD)
	eyebrow.name = "Eyebrow"
	heading.add_child(eyebrow)
	var title := _make_label("LEARNING MODES", 17, ThemeFactory.COL_TEXT_PRIMARY)
	title.name = "Title"
	heading.add_child(title)

	var close_button := _make_button("×", "CloseLearningPanel")
	close_button.custom_minimum_size = Vector2(44, 44)
	close_button.tooltip_text = "Close learning mode selection"
	close_button.pressed.connect(close_panel)
	header.add_child(close_button)

	_mode_row = HBoxContainer.new()
	_mode_row.name = "ModeOptions"
	_mode_row.add_theme_constant_override("separation", 6)
	column.add_child(_mode_row)
	_mode_group = ButtonGroup.new()
	_mode_group.allow_unpress = false
	for mode in MODES:
		var mode_button := _make_button(mode.to_upper(), "Mode_" + mode.capitalize())
		mode_button.toggle_mode = true
		mode_button.button_group = _mode_group
		mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mode_button.add_theme_font_size_override("font_size", 11)
		mode_button.pressed.connect(_on_mode_pressed.bind(mode))
		_mode_row.add_child(mode_button)
		_mode_buttons[mode] = mode_button

	_level_row = HBoxContainer.new()
	_level_row.name = "ChallengeOptions"
	_level_row.add_theme_constant_override("separation", 6)
	column.add_child(_level_row)
	_level_group = ButtonGroup.new()
	_level_group.allow_unpress = false
	for level in LEVELS:
		var level_button := _make_button(level.to_upper(), "Level_" + level.capitalize())
		level_button.toggle_mode = true
		level_button.button_group = _level_group
		level_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		level_button.add_theme_font_size_override("font_size", 9)
		level_button.pressed.connect(_on_level_pressed.bind(level))
		_level_row.add_child(level_button)
		_level_buttons[level] = level_button

	var case_heading := HBoxContainer.new()
	case_heading.name = "CaseHeading"
	column.add_child(case_heading)
	var case_label := _make_label("CHOOSE A SCENARIO", 10, ThemeFactory.COL_TEXT_PRIMARY)
	case_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	case_heading.add_child(case_label)
	_scenario_count = _make_label("", 9, ThemeFactory.COL_TEXT_MUTED)
	_scenario_count.name = "ScenarioCount"
	case_heading.add_child(_scenario_count)

	# Keep the scroll viewport's minimum independent of the full scenario list.
	# Without this wrapper, PanelContainer inherits every row's height and the
	# menu panel grows far beyond its intended responsive bounds while hidden.
	_scenario_viewport = Control.new()
	_scenario_viewport.name = "ScenarioViewport"
	_scenario_viewport.custom_minimum_size = Vector2(0, 158)
	_scenario_viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scenario_viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scenario_viewport.clip_contents = true
	column.add_child(_scenario_viewport)

	var scroll := ScrollContainer.new()
	scroll.name = "ScenarioScroll"
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scenario_viewport.add_child(scroll)

	_scenario_list = VBoxContainer.new()
	_scenario_list.name = "ScenarioList"
	_scenario_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scenario_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_scenario_list)
	_scenario_group = ButtonGroup.new()
	_scenario_group.allow_unpress = false
	_build_scenario_buttons()

	var action_row := HBoxContainer.new()
	action_row.name = "ActionRow"
	action_row.add_theme_constant_override("separation", 6)
	column.add_child(action_row)

	_start_button = _make_button("SET UP SELECTED PRACTICE", "StartSelectedPractice")
	_start_button.custom_minimum_size = Vector2(0, 48)
	_start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_button.add_theme_font_size_override("font_size", 11)
	_start_button.pressed.connect(_on_start_pressed)
	action_row.add_child(_start_button)

	_guide_button = _make_button("GUIDE", "PracticeGuide")
	_guide_button.custom_minimum_size = Vector2(82, 48)
	_guide_button.tooltip_text = "Read the practice guide and educational disclaimer"
	_guide_button.add_theme_font_size_override("font_size", 9)
	_guide_button.pressed.connect(func() -> void: guide_requested.emit())
	action_row.add_child(_guide_button)

	_selection_summary = _make_label("", 9, ThemeFactory.COL_TEXT_MUTED)
	_selection_summary.name = "SelectionSummary"
	_selection_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_selection_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selection_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_selection_summary)


func _build_scenario_buttons() -> void:
	for scenario in _scenarios:
		var scenario_id := str(scenario.get("scenario_id", ""))
		if scenario_id.is_empty():
			continue
		var title := str(scenario.get("title", scenario_id)).get_slice("—", 0).strip_edges()
		var mode := str(scenario.get("mode", "")).to_upper()
		var level := str(scenario.get("student_level", "")).to_upper()
		var button := _make_button("%s\n%s  ·  %s" % [title, mode, level],
			"Scenario_" + scenario_id)
		button.toggle_mode = true
		button.button_group = _scenario_group
		button.custom_minimum_size = Vector2(0, 50)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 10)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = str(scenario.get("title", scenario_id))
		button.pressed.connect(_on_scenario_pressed.bind(scenario_id))
		_scenario_list.add_child(button)
		_scenario_buttons[scenario_id] = button


func _make_button(label: String, node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label
	button.custom_minimum_size = Vector2(0, 44)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	MenuStyle.style_button(button)
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_GOLD)
	button.add_theme_font_size_override("font_size", 12)
	button.custom_minimum_size.y = 44.0
	return button


## Called by CinematicMenuStyle after its broad accessibility pass so this
## embedded selector keeps the pharmacy-specific palette and lightweight glass.
func apply_pharmacy_style() -> void:
	add_theme_stylebox_override("panel",
		ThemeFactory.create_pharmacy_glass_panel("emerald", 10))
	for node in find_children("*", "Button", true, false):
		var button := node as Button
		if button.name.begins_with("Mode_"):
			button.add_theme_font_size_override("font_size", 11)
			button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
			continue
		if button.name.begins_with("Level_"):
			button.add_theme_font_size_override("font_size", 9)
			button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
			continue
		if button.name.begins_with("Scenario_"):
			button.add_theme_font_size_override("font_size", 10)
			button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
			continue
		var normal := _style_box(ThemeFactory.COL_BG_GLASS, ThemeFactory.COL_BORDER_SUBTLE)
		var hover := _style_box(Color(ThemeFactory.COL_EMERALD.r,
			ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.30),
			ThemeFactory.COL_EMERALD)
		var focus := _style_box(ThemeFactory.COL_BG_GLASS, ThemeFactory.COL_GOLD)
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", focus)
		button.add_theme_stylebox_override("focus", focus)
		button.add_theme_stylebox_override("disabled", normal)
		button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
		button.add_theme_color_override("font_hover_color", ThemeFactory.COL_GOLD)
		button.add_theme_color_override("font_focus_color", ThemeFactory.COL_GOLD)
		button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_GOLD)
		if button.name == "CloseLearningPanel":
			button.add_theme_font_size_override("font_size", 20)
		else:
			button.add_theme_font_size_override("font_size", 11 if button == _start_button else 9)
		button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
	_refresh_selection()


func _make_label(label_text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = label_text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _on_mode_pressed(mode: String) -> void:
	_mode = mode
	_select_matching_scenario()
	_refresh_selection()


func _on_level_pressed(level: String) -> void:
	_level = level
	_select_matching_scenario()
	_refresh_selection()


func _on_scenario_pressed(scenario_id: String) -> void:
	var scenario := _scenario_by_id(scenario_id)
	if scenario.is_empty():
		return
	_selected_scenario_id = scenario_id
	_mode = str(scenario.get("mode", _mode))
	_level = str(scenario.get("student_level", _level))
	_refresh_selection()


func _on_start_pressed() -> void:
	if _selected_scenario_id.is_empty():
		return
	learning_started.emit(_mode, _level, _selected_scenario_id)


func _refresh_selection() -> void:
	if _scenario_count == null:
		return
	for mode in MODES:
		var button := _mode_buttons.get(mode) as Button
		button.button_pressed = mode == _mode
		_apply_choice_style(button, mode == _mode)
	for level in LEVELS:
		var button := _level_buttons.get(level) as Button
		button.button_pressed = level == _level
		_apply_choice_style(button, level == _level)
	for scenario_id in _scenario_buttons.keys():
		var selected := str(scenario_id) == _selected_scenario_id
		var button := _scenario_buttons[scenario_id] as Button
		button.button_pressed = selected
		_apply_choice_style(button, selected)
	_scenario_count.text = "%d CASES" % _scenarios.size()
	_start_button.disabled = _selected_scenario_id.is_empty()
	_start_button.focus_mode = Control.FOCUS_ALL
	var selected_scenario := _scenario_by_id(_selected_scenario_id)
	if selected_scenario.is_empty():
		_selection_summary.text = "No learning scenarios are available."
	else:
		_selection_summary.text = "Selected: %s / %s" % [
			_mode.to_upper(), _level.to_upper()]


func _apply_choice_style(button: Button, selected: bool) -> void:
	var base_fill := ThemeFactory.COL_BG_GLASS
	var selected_fill := Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.22)
	var normal := _style_box(selected_fill if selected else base_fill,
		ThemeFactory.COL_GOLD if selected else ThemeFactory.COL_BORDER_SUBTLE)
	var hover := _style_box(Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.30),
		ThemeFactory.COL_EMERALD)
	var focus := _style_box(selected_fill, ThemeFactory.COL_GOLD)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", focus)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_GOLD)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_GOLD)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_GOLD)


func _style_box(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(1)
	style.border_color = border
	style.set_corner_radius_all(6)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	style.shadow_size = 0
	style.shadow_color = Color(0, 0, 0, 0)
	style.anti_aliasing = true
	return style


func _select_matching_scenario() -> void:
	var selected := _scenario_by_id(_selected_scenario_id)
	if not selected.is_empty() and str(selected.get("mode", "")) == _mode \
			and str(selected.get("student_level", "")) == _level:
		return
	for scenario in _scenarios:
		if str(scenario.get("mode", "")) == _mode \
				and str(scenario.get("student_level", "")) == _level:
			_selected_scenario_id = str(scenario.get("scenario_id", ""))
			return
	_selected_scenario_id = str(_scenarios[0].get("scenario_id", "")) \
		if not _scenarios.is_empty() else ""


func _scenario_by_id(scenario_id: String) -> Dictionary:
	for scenario in _scenarios:
		if str(scenario.get("scenario_id", "")) == scenario_id:
			return scenario
	return {}


func _load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(ENCOUNTER_CONFIG) == OK:
		_mode = str(config.get_value("encounter", "mode", _mode))
		_level = str(config.get_value("encounter", "level", _level))
		_selected_scenario_id = str(config.get_value("encounter", "scenario_id", ""))
	if _mode not in MODES:
		_mode = "guided"
	if _level not in LEVELS:
		_level = "intermediate"
	var preferred := _scenario_by_id(_selected_scenario_id)
	if not preferred.is_empty():
		_mode = str(preferred.get("mode", _mode))
		_level = str(preferred.get("student_level", _level))
	_select_matching_scenario()


func _read_scenarios() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var directory := DirAccess.open(SCENARIOS_DIR)
	if directory == null:
		push_warning("LearningModesPanel: cannot open %s" % SCENARIOS_DIR)
		return result
	var files := directory.get_files()
	files.sort()
	for file_name in files:
		if not file_name.begins_with("lern_") or not file_name.ends_with(".json"):
			continue
		var file := FileAccess.open(SCENARIOS_DIR + file_name, FileAccess.READ)
		if file == null:
			continue
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if parsed is Dictionary:
			result.append(parsed as Dictionary)
	return result
