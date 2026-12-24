extends Control
## NEW GAME — one loadout screen for the pharmacist and the complete encounter.
##
## The old practice, challenge and encounter scenes were separate steps. This
## screen keeps those choices together: selecting a case also selects its mode
## and challenge, and changing either selector chooses the matching case. The
## longer explanations live in the Help/tutorial screen, not in this menu.

const BACK := "res://scenes/ui/save_slot_create.tscn"
const PLAY := "res://scenes/gameplay/pharmacy_play.tscn"
const SLOTS_PATH := "user://pps_career_slots.json"
const ENC_CFG := "user://pps_encounter.cfg"
const SCENARIOS_DIR := "res://data/learning/scenarios/"
const CHARACTER_ID := "PPS_CHAR_PHARMACIST"
const CHARACTER_ASSET := "res://production_assets/exports/characters/PPS_CHAR_PHARMACIST.glb"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")

const GOLD := Color(0.94, 0.76, 0.30, 1.0)
const PAPER := Color(0.94, 0.95, 0.91, 1.0)
const MUTED := Color(0.70, 0.77, 0.72, 1.0)
const GREEN := Color(0.36, 0.78, 0.58, 1.0)
const INK := Color(0.012, 0.025, 0.023, 1.0)

@onready var _grid: GridContainer = $SetupGrid
@onready var _start: Button = $StartShift
@onready var _back: Button = $Back
@onready var _status: Label = $Status
@onready var _summary: Label = $SetupSummary
@onready var _career_label: Label = $CareerLabel
@onready var _preview_name: Label = $PreviewCaption/PreviewName
@onready var _preview_meta: Label = $PreviewCaption/PreviewMeta

var _pharmacist_button: Button
var _guided_button: Button
var _independent_button: Button
var _foundation_button: Button
var _intermediate_button: Button
var _advanced_button: Button
var _encounter_option: OptionButton
var _sandbox_button: CheckButton
var _career_progression = null
var _practice_meta: Label
var _challenge_meta: Label
var _case_count: Label
var _selection_meta: Label
var _pharmacist_state: Label
var _practice_state: Label
var _challenge_state: Label
var _encounter_state: Label

var _mode := "guided"
var _level := "intermediate"
var _character_id := CHARACTER_ID
var _scenarios: Array[Dictionary] = []
var _selected_scenario_id := ""
var _starting := false


func _ready() -> void:
	_career_progression = CareerProgressionScript.new()
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	_style_chrome()
	_build_setup()
	_load_preferences()
	_refresh_selection_ui()
	var career_snapshot: Dictionary = _career_progression.call("snapshot")
	_career_label.text = "%s  ·  %s  ·  %d XP" % [_career_text(), str(career_snapshot.get("rank_id", "pharmacy_student")).replace("_", " ").to_upper(), int(career_snapshot.get("clinical_xp", 0))]
	_register_font_sizes()
	resized.connect(_layout)
	_layout()
	_start.grab_focus()
	MenuStyle.fade_in(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


## Keep the old method as a small compatibility entry point for callers that
## used the former Confirm button. There is still only one start action.
func _on_confirm_pressed() -> void:
	_on_start_shift_pressed()


func _on_start_shift_pressed() -> void:
	if _starting:
		return
	if not _scenario_accessible(_selected_scenario_id):
		_status.text = str(_career_progression.call("access_requirement", _selected_scenario_id))
		_status.add_theme_color_override("font_color", GOLD)
		return
	if _selected_scenario_id.is_empty():
		_status.text = "SELECT AN ENCOUNTER"
		_status.add_theme_color_override("font_color", GOLD)
		return
	var slots := _load_slots()
	if slots.is_empty():
		_status.text = "CREATE A CAREER SLOT FIRST"
		_status.add_theme_color_override("font_color", GOLD)
		return
	var slot: Dictionary = slots.back()
	slot["character_id"] = _character_id
	slot["character_asset"] = CHARACTER_ASSET
	slot["updated_at"] = Time.get_datetime_string_from_system(true)
	slots[slots.size() - 1] = slot
	if not _save_slots(slots):
		_status.text = "COULD NOT SAVE THE LOADOUT"
		_status.add_theme_color_override("font_color", GOLD)
		return
	var cfg := ConfigFile.new()
	cfg.load(ENC_CFG)
	cfg.set_value("encounter", "mode", _mode)
	cfg.set_value("encounter", "level", _level)
	cfg.set_value("encounter", "pharmacy_id", "dadmum_pharmacy")
	cfg.set_value("encounter", "scenario_id", _selected_scenario_id)
	cfg.set_value("encounter", "sandbox_override", _sandbox_button.button_pressed)
	if cfg.save(ENC_CFG) != OK:
		_status.text = "COULD NOT SAVE THE ENCOUNTER"
		_status.add_theme_color_override("font_color", GOLD)
		return
	_starting = true
	_start.disabled = true
	_status.text = "STARTING SHIFT"
	_status.add_theme_color_override("font_color", GREEN)
	await MenuStyle.transition_to(get_tree(), PLAY)
	_starting = false
	_start.disabled = false


func _on_back_pressed() -> void:
	if _starting:
		return
	await MenuStyle.transition_to(get_tree(), BACK)


func _on_pharmacist_pressed() -> void:
	_character_id = CHARACTER_ID
	_pharmacist_button.button_pressed = true
	_refresh_selection_ui()


func _on_mode_pressed(mode: String) -> void:
	_mode = mode
	_select_matching_scenario()
	_refresh_selection_ui()


func _on_level_pressed(level: String) -> void:
	_level = level
	_select_matching_scenario()
	_refresh_selection_ui()


func _on_encounter_selected(index: int) -> void:
	var scenario_id := str(_encounter_option.get_item_metadata(index))
	var scenario := _scenario_by_id(scenario_id)
	if scenario.is_empty():
		return
	_selected_scenario_id = scenario_id
	# Case files carry the authoritative mode and challenge metadata. Keeping
	# the three controls in sync prevents a mismatched loadout reaching play.
	_mode = str(scenario.get("mode", _mode))
	_level = str(scenario.get("student_level", _level))
	_refresh_selection_ui()


func _register_font_sizes() -> void:
	for node in find_children("*", "Control", true, false):
		if node is Label or node is Button:
			if not node.has_meta("pps_base_font_size"):
				node.set_meta("pps_base_font_size", node.get_theme_font_size("font_size"))


func _apply_font_mode(compact: bool) -> void:
	for node in find_children("*", "Control", true, false):
		if not (node is Label or node is Button):
			continue
		var base := int(node.get_meta("pps_base_font_size", node.get_theme_font_size("font_size")))
		var font_size := base
		if compact:
			font_size = maxi(8, int(round(float(base) * 0.78)))
		node.add_theme_font_size_override("font_size", font_size)


func _set_card_metrics(compact: bool) -> void:
	for node in _grid.get_children():
		var card := node as PanelContainer
		if card == null:
			continue
		card.custom_minimum_size = Vector2(260, 130) if compact else Vector2(420, 201)
		var panel := card.get_theme_stylebox("panel") as StyleBoxFlat
		if panel != null:
			panel.content_margin_left = 10 if compact else 18
			panel.content_margin_right = 10 if compact else 18
			panel.content_margin_top = 8 if compact else 14
			panel.content_margin_bottom = 8 if compact else 14
		var body := card.get_node("Body") as VBoxContainer
		body.add_theme_constant_override("separation", 4 if compact else 8)
		var header := body.get_node("Header") as HBoxContainer
		header.add_theme_constant_override("separation", 4 if compact else 8)
		var icon := header.get_node("Icon") as TextureRect
		icon.custom_minimum_size = Vector2(22, 22) if compact else Vector2(26, 26)


func _layout() -> void:
	# Headless scene-instantiation tests use a dummy 64 px window. Keep the
	# authored coordinates there; real windows use the responsive layout below.
	if size.x < 320.0 or size.y < 240.0:
		_apply_font_mode(false)
		_layout_wide()
		return
	var compact := size.x < 1100.0 or size.y < 650.0
	_apply_font_mode(compact)
	if compact:
		_layout_compact()
	else:
		_layout_wide()


func _layout_wide() -> void:
	_set_card_metrics(false)
	($Back as Button).custom_minimum_size = Vector2(112, 48)
	($StartShift as Button).custom_minimum_size = Vector2(368, 64)
	$SetupGrid.add_theme_constant_override("h_separation", 16)
	$SetupGrid.add_theme_constant_override("v_separation", 16)
	_set_rect($Header, 40, 26, 850, 112)
	($Header/Rule as ColorRect).custom_minimum_size = Vector2(360, 2)
	_set_rect($BrandLogo, 1090, 20, 1240, 94)
	($CareerLabel as Label).visible = true
	_set_rect($CareerLabel, 890, 44, 1070, 70)
	_set_rect($SetupGrid, 40, 132, 896, 558)
	_set_rect($PreviewFrame, 912, 132, 1240, 500)
	_set_rect($PreviewBadge, 928, 146, 1054, 174)
	_set_rect($PreviewCaption, 912, 510, 1240, 558)
	$PreviewCaption.add_theme_constant_override("separation", 2)
	_set_rect($SetupSummary, 176, 574, 820, 600)
	_set_rect($Status, 176, 606, 820, 634)
	_set_rect($Back, 40, 612, 152, 660)
	_set_rect($StartShift, 872, 592, 1240, 656)
	_set_rect($ControlsHint, 40, 680, 800, 704)


func _layout_compact() -> void:
	_set_card_metrics(true)
	($Back as Button).custom_minimum_size = Vector2(100, 44)
	($StartShift as Button).custom_minimum_size = Vector2(250, 50)
	var w := size.x
	var h := size.y
	var margin := 24.0 if w < 950.0 else 32.0
	var gap := 12.0
	var preview_width := clampf(w * 0.24, 180.0, 240.0)
	var grid_right := w - margin - preview_width - gap
	var main_top := 100.0
	var main_bottom := h - 92.0
	var preview_left := grid_right + gap
	var start_left := w - margin - 250.0
	$SetupGrid.add_theme_constant_override("h_separation", 10)
	$SetupGrid.add_theme_constant_override("v_separation", 10)
	_set_rect($Header, margin, 16, w - margin - 140.0, 92)
	($Header/Rule as ColorRect).custom_minimum_size = Vector2(minf(360.0, w * 0.45), 2)
	_set_rect($BrandLogo, w - margin - 120.0, 16, w - margin, 76)
	($CareerLabel as Label).visible = false
	_set_rect($SetupGrid, margin, main_top, grid_right, main_bottom)
	_set_rect($PreviewFrame, preview_left, main_top, w - margin, main_bottom - 42.0)
	_set_rect($PreviewBadge, preview_left + 12.0, main_top + 12.0,
		preview_left + 120.0, main_top + 40.0)
	_set_rect($PreviewCaption, preview_left, main_bottom - 36.0, w - margin, main_bottom)
	$PreviewCaption.add_theme_constant_override("separation", 0)
	_set_rect($Back, margin, h - 68.0, margin + 100.0, h - 24.0)
	_set_rect($StartShift, start_left, h - 68.0, w - margin, h - 18.0)
	_set_rect($SetupSummary, margin + 112.0, h - 76.0, start_left - 12.0, h - 52.0)
	_set_rect($Status, margin + 112.0, h - 48.0, start_left - 12.0, h - 28.0)
	_set_rect($ControlsHint, margin, h - 16.0, w - margin, h - 2.0)


func _set_rect(node: Node, left: float, top: float, right: float, bottom: float) -> void:
	var control := node as Control
	if control == null:
		return
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom


func _style_chrome() -> void:
	($Header/Title as Label).add_theme_color_override("font_color", PAPER)
	($Header/Eyebrow as Label).add_theme_color_override("font_color", GOLD)
	($CareerLabel as Label).add_theme_color_override("font_color", MUTED)
	_menu_style_label($PreviewCaption/PreviewName, 19, PAPER)
	_menu_style_label($PreviewCaption/PreviewMeta, 10, GOLD)
	_menu_style_label($Status, 11, GREEN)
	_menu_style_label($SetupSummary, 12, GOLD)
	_menu_style_label($ControlsHint, 10, MUTED)
	_menu_style_label($CareerLabel, 10, MUTED)
	MenuStyle.style_reference_row(_back)
	_back.custom_minimum_size = Vector2(112, 48)
	_back.add_theme_font_size_override("font_size", 14)
	MenuStyle.style_button(_start)
	_start.add_theme_font_size_override("font_size", 20)
	_start.add_theme_stylebox_override("normal", _button_box(
		Color(0.035, 0.075, 0.060, 0.98), Color(0.94, 0.76, 0.30, 0.90), 2))
	_start.add_theme_stylebox_override("hover", _button_box(
		Color(0.075, 0.13, 0.095, 1.0), GOLD, 2))
	_start.add_theme_stylebox_override("focus", _button_box(
		Color(0.075, 0.13, 0.095, 1.0), GOLD, 3))


func _build_setup() -> void:
	_build_pharmacist_card()
	_build_practice_card()
	_build_challenge_card()
	_build_encounter_card()


func _build_pharmacist_card() -> void:
	var card := _make_card("PharmacistCard", 1, "PHARMACIST",
		"res://assets/ui/icons/icon_new_practice.svg")
	var body := card.get_node("Body") as VBoxContainer
	_pharmacist_button = _make_choice_button("PharmacistOption", "PHARMACIST")
	_pharmacist_button.toggle_mode = true
	_pharmacist_button.button_pressed = true
	_pharmacist_button.pressed.connect(_on_pharmacist_pressed)
	body.add_child(_pharmacist_button)
	body.add_child(_make_spacer())
	var meta := _make_label("COMMUNITY PHARMACY  /  CAREER", 10, MUTED)
	meta.name = "Meta"
	body.add_child(meta)
	_grid.add_child(card)


func _build_practice_card() -> void:
	var card := _make_card("PracticeCard", 2, "PRACTICE",
		"res://assets/ui/icons/icon_guided.svg")
	var body := card.get_node("Body") as VBoxContainer
	var row := HBoxContainer.new()
	row.name = "PracticeOptions"
	row.add_theme_constant_override("separation", 8)
	_guided_button = _make_choice_button("Guided", "GUIDED")
	_guided_button.toggle_mode = true
	_guided_button.pressed.connect(_on_mode_pressed.bind("guided"))
	_independent_button = _make_choice_button("Independent", "INDEPENDENT")
	_independent_button.toggle_mode = true
	_independent_button.pressed.connect(_on_mode_pressed.bind("independent"))
	row.add_child(_guided_button)
	row.add_child(_independent_button)
	body.add_child(row)
	body.add_child(_make_spacer())
	_practice_meta = _make_label("", 10, MUTED)
	_practice_meta.name = "Meta"
	body.add_child(_practice_meta)
	_grid.add_child(card)


func _build_challenge_card() -> void:
	var card := _make_card("ChallengeCard", 3, "CHALLENGE",
		"res://assets/ui/icons/icon_intermediate.svg")
	var body := card.get_node("Body") as VBoxContainer
	var row := HBoxContainer.new()
	row.name = "ChallengeOptions"
	row.add_theme_constant_override("separation", 6)
	_foundation_button = _make_choice_button("Foundation", "FOUNDATION")
	_foundation_button.toggle_mode = true
	_foundation_button.pressed.connect(_on_level_pressed.bind("foundation"))
	_intermediate_button = _make_choice_button("Intermediate", "INTERMEDIATE")
	_intermediate_button.toggle_mode = true
	_intermediate_button.pressed.connect(_on_level_pressed.bind("intermediate"))
	_advanced_button = _make_choice_button("Advanced", "ADVANCED")
	_advanced_button.toggle_mode = true
	_advanced_button.pressed.connect(_on_level_pressed.bind("advanced"))
	for button in [_foundation_button, _intermediate_button, _advanced_button]:
		(button as Button).add_theme_font_size_override("font_size", 10)
		row.add_child(button as Button)
	body.add_child(row)
	body.add_child(_make_spacer())
	_challenge_meta = _make_label("", 10, MUTED)
	_challenge_meta.name = "Meta"
	body.add_child(_challenge_meta)
	_grid.add_child(card)


func _build_encounter_card() -> void:
	var card := _make_card("EncounterCard", 4, "ENCOUNTER",
		"res://assets/ui/icons/logo_pharmacy.svg")
	var body := card.get_node("Body") as VBoxContainer
	_encounter_option = OptionButton.new()
	_encounter_option.name = "EncounterOption"
	_encounter_option.custom_minimum_size = Vector2(0, 48)
	_encounter_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_encounter_option.fit_to_longest_item = false
	_encounter_option.clip_text = true
	_encounter_option.item_selected.connect(_on_encounter_selected)
	MenuStyle.style_button(_encounter_option, get_node_or_null("AudioKit"))
	_encounter_option.add_theme_font_size_override("font_size", 13)
	_encounter_option.add_theme_stylebox_override("normal", _button_box(
		Color(0.025, 0.055, 0.050, 0.98), Color(0.68, 0.78, 0.70, 0.42), 1))
	_encounter_option.add_theme_stylebox_override("hover", _button_box(
		Color(0.055, 0.095, 0.080, 1.0), GOLD, 2))
	_encounter_option.add_theme_stylebox_override("focus", _button_box(
		Color(0.055, 0.095, 0.080, 1.0), GOLD, 2))
	body.add_child(_encounter_option)
	_sandbox_button = CheckButton.new()
	_sandbox_button.name = "SandboxOverride"
	_sandbox_button.text = "PRACTICE / SANDBOX · NO CAREER CREDIT"
	_sandbox_button.tooltip_text = "Inspect locked scenarios without earning XP, competencies, promotions, or unlocks."
	_sandbox_button.toggled.connect(_on_sandbox_toggled)
	body.add_child(_sandbox_button)
	body.add_child(_make_spacer())
	var meta_row := HBoxContainer.new()
	meta_row.name = "MetaRow"
	meta_row.add_theme_constant_override("separation", 8)
	_case_count = _make_label("", 10, MUTED)
	_case_count.name = "CaseCount"
	_selection_meta = _make_label("", 10, GOLD)
	_selection_meta.name = "SelectionMeta"
	_selection_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selection_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meta_row.add_child(_case_count)
	meta_row.add_child(_selection_meta)
	body.add_child(meta_row)
	_grid.add_child(card)
	_style_encounter_popup()


func _make_card(card_name: String, number: int, title_text: String, icon_path: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = card_name
	card.custom_minimum_size = Vector2(420, 201)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.015, 0.035, 0.031, 0.94)
	panel.border_color = Color(0.52, 0.70, 0.57, 0.38)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(14)
	panel.content_margin_left = 18
	panel.content_margin_right = 18
	panel.content_margin_top = 14
	panel.content_margin_bottom = 14
	panel.shadow_color = Color(0, 0, 0, 0.32)
	panel.shadow_size = 10
	panel.shadow_offset = Vector2(0, 3)
	panel.anti_aliasing = true
	card.add_theme_stylebox_override("panel", panel)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 8)
	card.add_child(body)
	var header := HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 8)
	body.add_child(header)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = load(icon_path) as Texture2D
	icon.custom_minimum_size = Vector2(26, 26)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(icon)
	var step := _make_label("%02d" % number, 11, GOLD)
	step.name = "Step"
	header.add_child(step)
	var title := _make_label(title_text, 15, PAPER)
	title.name = "Title"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var state := _make_label("SELECTED", 9, GREEN)
	state.name = "State"
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	match card_name:
		"PharmacistCard":
			_pharmacist_state = state
		"PracticeCard":
			_practice_state = state
		"ChallengeCard":
			_challenge_state = state
		"EncounterCard":
			_encounter_state = state
	header.add_child(state)
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.68, 0.78, 0.70, 0.22)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(rule)
	return card


func _make_choice_button(node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(0, 46)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuStyle.style_button(button, get_node_or_null("AudioKit"))
	button.add_theme_font_size_override("font_size", 12)
	return button


func _make_spacer() -> Control:
	var spacer := Control.new()
	spacer.name = "Spacer"
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _menu_style_label(node: Node, font_size: int, color: Color) -> void:
	var label := node as Label
	if label == null:
		return
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)


func _button_box(fill: Color, edge: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	style.anti_aliasing = true
	return style


func _style_encounter_popup() -> void:
	var popup := _encounter_option.get_popup()
	if popup == null:
		return
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.015, 0.035, 0.031, 0.98)
	panel.border_color = Color(0.94, 0.76, 0.30, 0.65)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(8)
	popup.add_theme_stylebox_override("panel", panel)
	popup.add_theme_color_override("font_color", PAPER)
	popup.add_theme_color_override("font_hover_color", GOLD)
	popup.add_theme_font_size_override("font_size", 13)


func _on_sandbox_toggled(enabled: bool) -> void:
	# The signal normally carries the already-updated state. Keeping the argument
	# authoritative also makes programmatic callers (and accessibility actions)
	# update the same control state before rebuilding the locked case list.
	if _sandbox_button != null and _sandbox_button.button_pressed != enabled:
		_sandbox_button.set_pressed_no_signal(enabled)
	_select_matching_scenario()
	_refresh_selection_ui()

func _load_preferences() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(ENC_CFG) == OK:
		_mode = str(cfg.get_value("encounter", "mode", _mode))
		_level = str(cfg.get_value("encounter", "level", _level))
		_selected_scenario_id = str(cfg.get_value("encounter", "scenario_id", ""))
	if _mode not in ["guided", "independent"]:
		_mode = "guided"
	if _level not in ["foundation", "intermediate", "advanced"]:
		_level = "intermediate"
	_scenarios = _read_scenarios()
	_select_matching_scenario()


func _read_scenarios() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var dir := DirAccess.open(SCENARIOS_DIR)
	if dir == null:
		push_warning("character_select: cannot open %s" % SCENARIOS_DIR)
		return result
	var files := dir.get_files()
	files.sort()
	for file_name in files:
		if not file_name.begins_with("lern_") or not file_name.ends_with(".json"):
			continue
		var scenario := _load_scenario(SCENARIOS_DIR + file_name)
		if not scenario.is_empty():
			result.append(scenario)
	return result


func _load_scenario(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}


func _select_matching_scenario() -> void:
	var scenario := _find_scenario(_mode, _level, _selected_scenario_id)
	if scenario.is_empty():
		scenario = _find_scenario(_mode, _level, "")
	if scenario.is_empty():
		for candidate in _scenarios:
			if _scenario_accessible(str(candidate.get("scenario_id", ""))):
				scenario = candidate
				break
	if scenario.is_empty():
		_selected_scenario_id = ""
	else:
		_selected_scenario_id = str(scenario.get("scenario_id", ""))
		# If a case was chosen from the full list, its metadata is authoritative.
		_mode = str(scenario.get("mode", _mode))
		_level = str(scenario.get("student_level", _level))
	_refresh_encounter_options()


func _find_scenario(mode: String, level: String, preferred_id: String) -> Dictionary:
	if preferred_id != "":
		var preferred := _scenario_by_id(preferred_id)
		if (not preferred.is_empty()
				and str(preferred.get("mode", "")) == mode
				and str(preferred.get("student_level", "")) == level
				and _scenario_accessible(str(preferred_id))):
			return preferred
	for scenario in _scenarios:
		if (str(scenario.get("mode", "")) == mode
				and str(scenario.get("student_level", "")) == level
				and _scenario_accessible(str(scenario.get("scenario_id", "")))):
			return scenario
	return {}


func _scenario_by_id(scenario_id: String) -> Dictionary:
	for scenario in _scenarios:
		if str(scenario.get("scenario_id", "")) == scenario_id:
			return scenario
	return {}


func _scenario_accessible(scenario_id: String) -> bool:
	return bool(_career_progression.call("can_access", scenario_id,
		_sandbox_button != null and _sandbox_button.button_pressed))

func _refresh_encounter_options() -> void:
	if _encounter_option == null:
		return
	_encounter_option.clear()
	var encounter_number := 0
	for scenario in _scenarios:
		var scenario_id := str(scenario.get("scenario_id", ""))
		encounter_number += 1
		var title := "ENCOUNTER %02d" % encounter_number
		var accessible := _scenario_accessible(scenario_id)
		if not accessible and not (_sandbox_button != null and _sandbox_button.button_pressed):
			title += "  ·  LOCKED"
		var index := _encounter_option.item_count
		_encounter_option.add_item(title)
		_encounter_option.set_item_metadata(index, scenario_id)
		_encounter_option.set_item_disabled(index, not accessible)
		_encounter_option.set_item_tooltip(index, str(_career_progression.call("access_requirement", scenario_id)))
	var selected := _scenario_index(_selected_scenario_id)
	if selected >= 0:
		_encounter_option.select(selected)
	elif _encounter_option.item_count > 0:
		_encounter_option.select(0)
	_encounter_option.disabled = _encounter_option.item_count == 0
	_style_encounter_popup()


func _scenario_index(scenario_id: String) -> int:
	for index in _scenarios.size():
		if str(_scenarios[index].get("scenario_id", "")) == scenario_id:
			return index
	return -1


func _refresh_selection_ui() -> void:
	if _guided_button == null:
		return
	_guided_button.button_pressed = _mode == "guided"
	_independent_button.button_pressed = _mode == "independent"
	_foundation_button.button_pressed = _level == "foundation"
	_intermediate_button.button_pressed = _level == "intermediate"
	_advanced_button.button_pressed = _level == "advanced"
	_pharmacist_button.button_pressed = true
	_pharmacist_state.text = "SELECTED"
	_practice_state.text = "SELECTED"
	_challenge_state.text = "SELECTED"
	_encounter_state.text = "SELECTED" if not _selected_scenario_id.is_empty() else "REQUIRED"
	_encounter_state.add_theme_color_override("font_color",
		GREEN if not _selected_scenario_id.is_empty() else GOLD)
	_style_choice_buttons()
	_practice_meta.text = "HINTS  6 / 3 / 1" if _mode == "guided" else "NO HINTS  ·  FULL DEBRIEF"
	_challenge_meta.text = "CASE PROFILE  /  %s" % _level.to_upper()
	_case_count.text = "%d CASES" % _scenarios.size()
	_selection_meta.text = "%s / %s" % [_mode.to_upper(), _level.to_upper()]
	_summary.text = "PHARMACIST  ·  %s  ·  %s" % [_mode.to_upper(), _level.to_upper()]
	_preview_name.text = "PHARMACIST"
	_preview_meta.text = "COMMUNITY PHARMACY"
	_start.disabled = _selected_scenario_id.is_empty() or _starting
	if _selected_scenario_id.is_empty():
		_status.text = "SELECT A CASE"
		_status.add_theme_color_override("font_color", GOLD)
	elif not _starting:
		_status.text = "READY"
		_status.add_theme_color_override("font_color", GREEN)


func _style_choice_buttons() -> void:
	var pairs := [
		[_pharmacist_button, true],
		[_guided_button, _mode == "guided"],
		[_independent_button, _mode == "independent"],
		[_foundation_button, _level == "foundation"],
		[_intermediate_button, _level == "intermediate"],
		[_advanced_button, _level == "advanced"],
	]
	for pair in pairs:
		var button := pair[0] as Button
		var selected := bool(pair[1])
		var normal_fill := Color(0.075, 0.12, 0.090, 0.98) if selected else Color(0.025, 0.055, 0.050, 0.96)
		var normal_edge := GOLD if selected else Color(0.68, 0.78, 0.70, 0.38)
		button.add_theme_stylebox_override("normal", _button_box(normal_fill, normal_edge, 2 if selected else 1))
		button.add_theme_stylebox_override("hover", _button_box(
			Color(0.075, 0.13, 0.095, 1.0), GOLD, 2))
		button.add_theme_stylebox_override("pressed", _button_box(
			Color(0.10, 0.14, 0.11, 1.0), GOLD, 2))
		button.add_theme_stylebox_override("focus", _button_box(
			Color(0.075, 0.13, 0.095, 1.0), GOLD, 2))
		button.add_theme_color_override("font_color", GOLD if selected else PAPER)
		button.add_theme_color_override("font_hover_color", GOLD)
		button.add_theme_color_override("font_pressed_color", GOLD)
		button.add_theme_color_override("font_focus_color", GOLD)


func _load_slots() -> Array:
	if not FileAccess.file_exists(SLOTS_PATH):
		return []
	var file := FileAccess.open(SLOTS_PATH, FileAccess.READ)
	if file == null:
		return []
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Array else []


func _save_slots(slots: Array) -> bool:
	var file := FileAccess.open(SLOTS_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(slots))
	file.close()
	return true


func _career_text() -> String:
	var slots := _load_slots()
	if slots.is_empty():
		return "CAREER  /  NEW SHIFT"
	var slot: Variant = slots.back()
	if slot is Dictionary:
		var career_name: String = str(slot.get("name", "NEW SHIFT")).to_upper()
		return "CAREER  /  %s" % career_name
	return "CAREER  /  NEW SHIFT"
