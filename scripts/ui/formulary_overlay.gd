class_name FormularyOverlay
extends CanvasLayer
## Self-contained PPS formulary dashboard and pairwise interaction reference.
## Educational information only; this overlay is not a prescribing or safety system.

signal formulary_closed()
signal current_shift_rx_requested()

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const Database := preload("res://scripts/data/formulary_database.gd")
const CareerProgressionScript := preload("res://scripts/progression/career_progression.gd")

const COL_CORAL := Color(0.96, 0.34, 0.29, 1.0)
const COL_AMBER := Color(0.96, 0.66, 0.25, 1.0)
const COL_INK := Color(0.016, 0.027, 0.023, 1.0)
const COL_PANEL := Color(0.038, 0.057, 0.049, 0.96)
const CATEGORY_FILTERS := [
	"ALL", "ANTIBIOTICS", "CARDIOVASCULAR", "ANALGESICS",
	"ENDOCRINE", "RESPIRATORY", "REHYDRATION", "OTHER",
]
const TAB_COUNT := 4
const MAX_REGIMEN_DRUGS := 4
const STG_REFERENCE_PATH := "res://data/clinical/reference_register.json"
const GHANA_PRACTICE_PATH := "res://data/legal/ghana/pharmacy_practice.json"

## F6 preview opens immediately. Parent scenes may disable this and call open_formulary().
@export var open_on_ready := true
## ShiftHUD sets this to pause the game tree while the modal is visible.
@export var pause_tree_on_open := false
## The standalone preview seeds a clearly fictional Warfarin + Ibuprofen comparison.
@export var demo_regimen_on_ready := true

var _overlay_root: Control
var _frame: PanelContainer
var _content: VBoxContainer
var _header: HBoxContainer
var _career_stats_panel: PanelContainer
var _career_rank_value: Label
var _career_xp_value: Label
var _career_safety_value: Label
var _search_field: LineEdit
var _category_buttons: Dictionary = {}
var _drug_list: VBoxContainer
var _drug_rows: Dictionary = {}
var _monograph_content: VBoxContainer
var _monograph_scroll: ScrollContainer
var _monograph_mode: HBoxContainer
var _checker_mode: HBoxContainer
var _ghana_mode: HBoxContainer
var _mode_buttons: Array[Button] = []
var _close_button: Button
var _add_to_checker_button: Button
var _quick_search: LineEdit
var _drug_picker: OptionButton
var _picker_drug_id := ""
var _checker_status: Label
var _regimen_list: VBoxContainer
var _add_picker_button: Button
var _results_content: VBoxContainer
var _regimen_ids: Array[String] = []
var _all_drugs: Array[Dictionary] = []
var _filtered_drugs: Array[Dictionary] = []
var _category_filter := "ALL"
var _search_query := ""
var _selected_drug_id := ""
var _tab_index := 0
## Kept for existing gameplay callers and tests: 0 is the formulary, 1 the checker.
var _mode_index := 0
var _is_open := false
var _pause_state_before_open := false
var _mouse_mode_before_open := Input.MOUSE_MODE_VISIBLE
var _career_snapshot: Dictionary = {}
var _rank_labels: Dictionary = {}
var _stg_topics: Array[String] = []
var _stg_title := "Ghana Standard Treatment Guidelines, Seventh Edition (2017)"
var _stg_verification_note := ""
var _nhis_source: Dictionary = {}
var _nhis_required_fields: Array = []
var _nhis_comment := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	ensure_toggle_action()
	_all_drugs = Database.get_all_drugs()
	if not _all_drugs.is_empty():
		_selected_drug_id = str(_all_drugs[0].get("id", ""))
	if demo_regimen_on_ready:
		_regimen_ids = ["warfarin", "ibuprofen"]
	_load_career_snapshot()
	_load_ghana_reference_data()
	_build_overlay()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	if open_on_ready:
		open_formulary()


static func ensure_toggle_action() -> void:
	if not InputMap.has_action("toggle_formulary"):
		InputMap.add_action("toggle_formulary")
	var has_f := false
	for event in InputMap.action_get_events("toggle_formulary"):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if key_event.keycode == KEY_F or key_event.physical_keycode == KEY_F:
				has_f = true
				break
	if not has_f:
		var key_event := InputEventKey.new()
		key_event.keycode = KEY_F
		key_event.physical_keycode = KEY_F
		InputMap.action_add_event("toggle_formulary", key_event)


func _build_overlay() -> void:
	_overlay_root = Control.new()
	_overlay_root.name = "OverlayRoot"
	_overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.focus_mode = Control.FOCUS_NONE
	add_child(_overlay_root)

	var dimmer := ColorRect.new()
	dimmer.name = "BackdropDimmer"
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.012, 0.022, 0.018, 0.76)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.add_child(dimmer)
	_overlay_root.add_child(_make_vignette())

	_frame = PanelContainer.new()
	_frame.name = "Frame"
	_frame.anchor_left = 0.035
	_frame.anchor_top = 0.045
	_frame.anchor_right = 0.965
	_frame.anchor_bottom = 0.955
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override("panel", _frame_style())
	_overlay_root.add_child(_frame)
	ThemeFactory.add_luminous_sheen(_frame, ThemeFactory.COL_EMERALD, 24.0)

	var frame_margin := MarginContainer.new()
	frame_margin.name = "FrameMargin"
	frame_margin.add_theme_constant_override("margin_left", 14)
	frame_margin.add_theme_constant_override("margin_right", 14)
	frame_margin.add_theme_constant_override("margin_top", 12)
	frame_margin.add_theme_constant_override("margin_bottom", 12)
	frame_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(frame_margin)

	_content = VBoxContainer.new()
	_content.name = "Content"
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_theme_constant_override("separation", 8)
	frame_margin.add_child(_content)

	_build_header(_content)
	_build_monograph_mode(_content)
	_build_checker_mode(_content)
	_build_ghana_mode(_content)
	_build_keycap_bar(_content)
	_render_drug_list()
	_populate_drug_picker("")
	_refresh_regimen()
	_render_interaction_results()
	_refresh_mode_styles()
	_enforce_horizontal_label_guardrails(_overlay_root)


func _build_header(parent: VBoxContainer) -> void:
	_header = HBoxContainer.new()
	_header.name = "TopNavigation"
	_header.custom_minimum_size.y = 56.0
	_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_theme_constant_override("separation", 9)
	parent.add_child(_header)

	var brand := HBoxContainer.new()
	brand.name = "HubBrand"
	brand.custom_minimum_size.x = 226.0
	brand.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.add_theme_constant_override("separation", 9)
	_header.add_child(brand)

	var emblem := PanelContainer.new()
	emblem.name = "HubEmblem"
	emblem.custom_minimum_size = Vector2(42.0, 42.0)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.add_theme_stylebox_override("panel", _emblem_style())
	var emblem_label := _make_label("EmblemLetter", "P", 18,
		ThemeFactory.COL_EMERALD, true)
	emblem_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	emblem_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	emblem.add_child(emblem_label)
	brand.add_child(emblem)

	var title_stack := VBoxContainer.new()
	title_stack.name = "HubTitleStack"
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	title_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_stack.add_theme_constant_override("separation", 1)
	brand.add_child(title_stack)
	var title := _make_label("HubTitle", "PPS PHARMACY HUB", 13,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title_stack.add_child(title)
	var sub_title := _make_label("HubSubtitle", "FORMULARY  •  GHANA PRACTICE", 8,
		ThemeFactory.COL_TEXT_MUTED)
	sub_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_title.clip_text = true
	title_stack.add_child(sub_title)

	var tab_row := HBoxContainer.new()
	tab_row.name = "ModeTabs"
	tab_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_row.add_theme_constant_override("separation", 5)
	_header.add_child(tab_row)

	var tab_definitions := [
		["DrugMonographsTab", "FORMULARY", 94.0],
		["InteractionCheckerTab", "INTERACTIONS", 104.0],
		["GhanaGuidanceTab", "GHANA STG", 92.0],
		["PatientCounselingTab", "COUNSELLING", 103.0],
	]
	for index in tab_definitions.size():
		var definition: Array = tab_definitions[index]
		var button := _make_mode_button(str(definition[0]), str(definition[1]),
			float(definition[2]))
		button.pressed.connect(_set_tab.bind(index))
		tab_row.add_child(button)
		_mode_buttons.append(button)

	_career_stats_panel = PanelContainer.new()
	_career_stats_panel.name = "CareerLiveStats"
	_career_stats_panel.custom_minimum_size = Vector2(214.0, 44.0)
	_career_stats_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_career_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_career_stats_panel.add_theme_stylebox_override("panel", _soft_panel_style(
		Color(0.02, 0.035, 0.03, 0.92), ThemeFactory.COL_GOLD))
	_header.add_child(_career_stats_panel)
	var stat_row := HBoxContainer.new()
	stat_row.name = "CareerStatsRow"
	stat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_row.add_theme_constant_override("separation", 9)
	_career_stats_panel.add_child(stat_row)
	_career_rank_value = _make_career_stat(stat_row, "RANK", "CareerRankValue", 94.0)
	_career_xp_value = _make_career_stat(stat_row, "CLINICAL XP", "CareerXpValue", 54.0)
	_career_safety_value = _make_career_stat(stat_row, "SAFETY", "CareerSafetyValue", 48.0)
	_refresh_career_stats()

	_close_button = Button.new()
	_close_button.name = "CloseFormulary"
	_close_button.text = "×"
	_close_button.tooltip_text = "Close the formulary. Escape or F also closes it."
	_close_button.custom_minimum_size = Vector2(44.0, 44.0)
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.add_theme_font_size_override("font_size", 20)
	_style_action_button(_close_button, ThemeFactory.COL_TEXT_MUTED, false)
	_close_button.pressed.connect(close_formulary)
	_header.add_child(_close_button)


func _build_monograph_mode(parent: VBoxContainer) -> void:
	_monograph_mode = HBoxContainer.new()
	_monograph_mode.name = "DrugMonographs"
	_monograph_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_monograph_mode.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_monograph_mode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monograph_mode.add_theme_constant_override("separation", 10)
	parent.add_child(_monograph_mode)

	var index_panel := _make_pane("DrugIndexPane")
	index_panel.custom_minimum_size.x = 280.0
	index_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	index_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	index_panel.size_flags_stretch_ratio = 0.32
	_monograph_mode.add_child(index_panel)
	var index_body := _make_pane_body(index_panel, 11)
	index_body.add_theme_constant_override("separation", 7)

	var index_title_row := HBoxContainer.new()
	index_title_row.name = "IndexTitleRow"
	index_title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	index_title_row.add_theme_constant_override("separation", 6)
	index_body.add_child(index_title_row)
	var search_heading := _make_label("SearchHeading", "MEDICINE INDEX", 11,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	search_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	index_title_row.add_child(search_heading)
	var count_label := _make_badge("13 RECORDS", ThemeFactory.COL_EMERALD)
	count_label.name = "DrugCountBadge"
	index_title_row.add_child(count_label)

	_search_field = LineEdit.new()
	_search_field.name = "SearchField"
	_search_field.placeholder_text = "Search generic, brand, class, or form"
	_search_field.clear_button_enabled = true
	_search_field.custom_minimum_size.y = 42.0
	_search_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_field.focus_mode = Control.FOCUS_ALL
	_search_field.mouse_filter = Control.MOUSE_FILTER_STOP
	_search_field.add_theme_font_size_override("font_size", 10)
	_search_field.add_theme_stylebox_override("normal", _input_style(false))
	_search_field.add_theme_stylebox_override("focus", _input_style(true))
	_search_field.add_theme_stylebox_override("read_only", _input_style(false))
	_search_field.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_search_field.add_theme_color_override("font_placeholder_color", ThemeFactory.COL_TEXT_MUTED)
	_search_field.text_changed.connect(_on_search_text_changed)
	index_body.add_child(_search_field)

	var filters := HFlowContainer.new()
	filters.name = "CategoryFilters"
	filters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filters.add_theme_constant_override("h_separation", 5)
	filters.add_theme_constant_override("v_separation", 4)
	index_body.add_child(filters)
	for category in CATEGORY_FILTERS:
		var pill := Button.new()
		pill.name = "Filter" + str(category).capitalize()
		pill.text = str(category)
		pill.custom_minimum_size = Vector2(44.0, 44.0)
		pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pill.focus_mode = Control.FOCUS_ALL
		pill.mouse_filter = Control.MOUSE_FILTER_STOP
		pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pill.add_theme_font_size_override("font_size", 7)
		_style_filter_button(pill, category == _category_filter)
		pill.pressed.connect(_on_category_pressed.bind(str(category)))
		filters.add_child(pill)
		_category_buttons[str(category)] = pill

	var list_scroll := ScrollContainer.new()
	list_scroll.name = "DrugListScroll"
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.custom_minimum_size.y = 90.0
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	list_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	index_body.add_child(list_scroll)

	_drug_list = VBoxContainer.new()
	_drug_list.name = "DrugRows"
	_drug_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drug_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drug_list.add_theme_constant_override("separation", 5)
	list_scroll.add_child(_drug_list)

	var detail_panel := _make_pane("MonographPane")
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 0.68
	_monograph_mode.add_child(detail_panel)
	var detail_body := _make_pane_body(detail_panel, 11)
	detail_body.add_theme_constant_override("separation", 0)

	_monograph_scroll = ScrollContainer.new()
	_monograph_scroll.name = "MonographScroll"
	_monograph_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_monograph_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_monograph_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_monograph_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_monograph_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	detail_body.add_child(_monograph_scroll)
	_monograph_content = VBoxContainer.new()
	_monograph_content.name = "MonographContent"
	_monograph_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_monograph_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_monograph_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monograph_content.add_theme_constant_override("separation", 8)
	_monograph_scroll.add_child(_monograph_content)


func _build_checker_mode(parent: VBoxContainer) -> void:
	_checker_mode = HBoxContainer.new()
	_checker_mode.name = "InteractionChecker"
	_checker_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_checker_mode.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_checker_mode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_checker_mode.add_theme_constant_override("separation", 10)
	_checker_mode.visible = false
	parent.add_child(_checker_mode)

	var regimen_panel := _make_pane("RegimenPane")
	regimen_panel.custom_minimum_size.x = 280.0
	regimen_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	regimen_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	regimen_panel.size_flags_stretch_ratio = 0.32
	_checker_mode.add_child(regimen_panel)
	var regimen_body := _make_pane_body(regimen_panel, 11)
	regimen_body.add_theme_constant_override("separation", 7)

	var regimen_heading := HBoxContainer.new()
	regimen_heading.name = "RegimenHeadingRow"
	regimen_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	regimen_heading.add_theme_constant_override("separation", 6)
	regimen_body.add_child(regimen_heading)
	var title := _make_label("RegimenTitle", "ACTIVE REGIMEN", 14,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	regimen_heading.add_child(title)
	regimen_heading.add_child(_make_badge("2 TO 4", ThemeFactory.COL_EMERALD))
	var regimen_help := _make_wrapped_label("RegimenHelp",
		"Pairwise training reference. Add two to four distinct medicines.",
		9, ThemeFactory.COL_TEXT_MUTED)
	regimen_body.add_child(regimen_help)

	_quick_search = LineEdit.new()
	_quick_search.name = "QuickAddSearch"
	_quick_search.placeholder_text = "Search medicines to add"
	_quick_search.clear_button_enabled = true
	_quick_search.custom_minimum_size.y = 42.0
	_quick_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick_search.focus_mode = Control.FOCUS_ALL
	_quick_search.mouse_filter = Control.MOUSE_FILTER_STOP
	_quick_search.add_theme_font_size_override("font_size", 10)
	_quick_search.add_theme_stylebox_override("normal", _input_style(false))
	_quick_search.add_theme_stylebox_override("focus", _input_style(true))
	_quick_search.add_theme_stylebox_override("read_only", _input_style(false))
	_quick_search.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	_quick_search.add_theme_color_override("font_placeholder_color", ThemeFactory.COL_TEXT_MUTED)
	_quick_search.text_changed.connect(_on_quick_search_changed)
	regimen_body.add_child(_quick_search)

	var picker_row := HBoxContainer.new()
	picker_row.name = "DrugPickerRow"
	picker_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picker_row.add_theme_constant_override("separation", 6)
	regimen_body.add_child(picker_row)
	_drug_picker = OptionButton.new()
	_drug_picker.name = "DrugPicker"
	_drug_picker.custom_minimum_size.y = 44.0
	_drug_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drug_picker.focus_mode = Control.FOCUS_ALL
	_drug_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	_drug_picker.add_theme_font_size_override("font_size", 9)
	_style_action_button(_drug_picker, ThemeFactory.COL_EMERALD, false)
	_drug_picker.item_selected.connect(_on_picker_selected)
	picker_row.add_child(_drug_picker)

	_add_picker_button = Button.new()
	_add_picker_button.name = "AddSelectedDrug"
	_add_picker_button.text = "ADD"
	_add_picker_button.tooltip_text = "Add the selected medicine to the active regimen."
	_add_picker_button.custom_minimum_size = Vector2(68.0, 44.0)
	_add_picker_button.focus_mode = Control.FOCUS_ALL
	_add_picker_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_add_picker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_add_picker_button.add_theme_font_size_override("font_size", 9)
	_style_action_button(_add_picker_button, ThemeFactory.COL_EMERALD, true)
	_add_picker_button.pressed.connect(_on_add_picker_pressed)
	picker_row.add_child(_add_picker_button)

	var load_rx := Button.new()
	load_rx.name = "LoadCurrentShiftRx"
	load_rx.text = "LOAD CURRENT SHIFT RX"
	load_rx.tooltip_text = "Ask the active shift to add medicines from its current prescription."
	load_rx.custom_minimum_size.y = 44.0
	load_rx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_rx.focus_mode = Control.FOCUS_ALL
	load_rx.mouse_filter = Control.MOUSE_FILTER_STOP
	load_rx.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	load_rx.add_theme_font_size_override("font_size", 8)
	_style_action_button(load_rx, ThemeFactory.COL_GOLD, false)
	load_rx.pressed.connect(_on_load_current_shift_rx_pressed)
	regimen_body.add_child(load_rx)

	var clear_regimen := Button.new()
	clear_regimen.name = "ClearRegimen"
	clear_regimen.text = "CLEAR REGIMEN"
	clear_regimen.custom_minimum_size.y = 44.0
	clear_regimen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_regimen.focus_mode = Control.FOCUS_ALL
	clear_regimen.mouse_filter = Control.MOUSE_FILTER_STOP
	clear_regimen.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clear_regimen.add_theme_font_size_override("font_size", 8)
	_style_action_button(clear_regimen, ThemeFactory.COL_TEXT_MUTED, false)
	clear_regimen.pressed.connect(_on_clear_regimen_pressed)
	regimen_body.add_child(clear_regimen)

	_checker_status = _make_wrapped_label("CheckerStatus", "", 9, ThemeFactory.COL_GOLD)
	regimen_body.add_child(_checker_status)

	var regimen_scroll := ScrollContainer.new()
	regimen_scroll.name = "RegimenScroll"
	regimen_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	regimen_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	regimen_scroll.custom_minimum_size.y = 60.0
	regimen_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	regimen_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	regimen_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	regimen_body.add_child(regimen_scroll)
	_regimen_list = VBoxContainer.new()
	_regimen_list.name = "RegimenDrugs"
	_regimen_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_regimen_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_regimen_list.add_theme_constant_override("separation", 5)
	regimen_scroll.add_child(_regimen_list)

	var results_panel := _make_pane("InteractionResultsPane")
	results_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	results_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	results_panel.size_flags_stretch_ratio = 0.68
	_checker_mode.add_child(results_panel)
	var results_body := _make_pane_body(results_panel, 11)
	results_body.add_theme_constant_override("separation", 0)
	var results_scroll := ScrollContainer.new()
	results_scroll.name = "ResultsScroll"
	results_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	results_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	results_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	results_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	results_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	results_body.add_child(results_scroll)
	_results_content = VBoxContainer.new()
	_results_content.name = "InteractionResults"
	_results_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_results_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results_content.add_theme_constant_override("separation", 8)
	results_scroll.add_child(_results_content)


func _build_ghana_mode(parent: VBoxContainer) -> void:
	_ghana_mode = HBoxContainer.new()
	_ghana_mode.name = "GhanaGuidance"
	_ghana_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ghana_mode.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ghana_mode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghana_mode.add_theme_constant_override("separation", 10)
	_ghana_mode.visible = false
	parent.add_child(_ghana_mode)

	var stg_panel := _make_pane("GhanaSTGPane")
	stg_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stg_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stg_panel.size_flags_stretch_ratio = 0.56
	_ghana_mode.add_child(stg_panel)
	var stg_body := _make_pane_body(stg_panel, 13)
	stg_body.add_theme_constant_override("separation", 8)
	stg_body.add_child(_make_label("STGHeading", "GHANA STANDARD TREATMENT GUIDELINES", 13,
		ThemeFactory.COL_TEXT_PRIMARY, true))
	stg_body.add_child(_make_wrapped_label("STGSource", _stg_title, 10,
		ThemeFactory.COL_EMERALD, true))
	stg_body.add_child(_make_wrapped_label("STGScope",
		"The repository records chapter locations from the published table of contents only. Chapter recommendations have not been reviewed here.",
		9, ThemeFactory.COL_TEXT_MUTED))
	var topic_scroll := ScrollContainer.new()
	topic_scroll.name = "STGTopicScroll"
	topic_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topic_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	topic_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	topic_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	topic_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	stg_body.add_child(topic_scroll)
	var topic_list := VBoxContainer.new()
	topic_list.name = "STGTopicList"
	topic_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topic_list.add_theme_constant_override("separation", 5)
	topic_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topic_scroll.add_child(topic_list)
	if _stg_topics.is_empty():
		topic_list.add_child(_make_wrapped_label("STGNoTopics",
			"No chapter index data was available.", 10, ThemeFactory.COL_TEXT_MUTED))
	else:
		for index in _stg_topics.size():
			var topic := _make_reference_row("STGTopic%02d" % (index + 1),
				_stg_topics[index], ThemeFactory.COL_EMERALD)
			topic_list.add_child(topic)
	stg_body.add_child(_make_wrapped_label("STGVerificationNote", _stg_verification_note,
		8, ThemeFactory.COL_TEXT_MUTED))

	var nhis_panel := _make_pane("GhanaNHISPane")
	nhis_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nhis_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nhis_panel.size_flags_stretch_ratio = 0.44
	_ghana_mode.add_child(nhis_panel)
	var nhis_body := _make_pane_body(nhis_panel, 13)
	nhis_body.add_theme_constant_override("separation", 8)
	nhis_body.add_child(_make_label("NHISHeading", "NHIS MEDICINES LIST", 13,
		ThemeFactory.COL_TEXT_PRIMARY, true))
	var nhis_citation := str(_nhis_source.get("citation",
		"National Health Insurance Scheme Medicines List 2025, version 1.0"))
	nhis_body.add_child(_make_wrapped_label("NHISSource", nhis_citation, 10,
		ThemeFactory.COL_EMERALD, true))
	var verified := str(_nhis_source.get("verified", "Section not verified in this data set."))
	nhis_body.add_child(_make_wrapped_label("NHISVerifiedSection", verified, 9,
		ThemeFactory.COL_TEXT_MUTED))
	nhis_body.add_child(_make_label("NHISFieldsHeading", "DISPENSING LABEL TEACHING FIELDS", 9,
		ThemeFactory.COL_GOLD, true))
	var fields: Array[String] = []
	for field in _nhis_required_fields:
		fields.append(str(field).replace("_", " "))
	nhis_body.add_child(_make_wrapped_label("NHISRequiredFields",
		_join_values(fields, "  ·  "), 9, ThemeFactory.COL_TEXT_PRIMARY))
	nhis_body.add_child(_make_wrapped_label("NHISLabelDisclaimer", _nhis_comment,
		9, ThemeFactory.COL_TEXT_MUTED))
	nhis_body.add_child(_make_status_panel("NHISCoverageCaution",
		"NO MEDICINE COVERAGE CLAIM",
		"This reference does not verify item-level NHIS inclusion or reimbursement, and it does not establish clinical suitability.",
		ThemeFactory.COL_GOLD))


func _build_keycap_bar(parent: VBoxContainer) -> void:
	var bar := PanelContainer.new()
	bar.name = "KeycapBar"
	bar.custom_minimum_size.y = 40.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", _keybar_style())
	parent.add_child(bar)
	ThemeFactory.add_luminous_sheen(bar, ThemeFactory.COL_GOLD, 12.0)
	var row := HBoxContainer.new()
	row.name = "KeycapPrompts"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 22)
	bar.add_child(row)
	row.add_child(_make_key_prompt("TYPE", "Search"))
	row.add_child(_make_key_prompt("↑  ↓", "Select medicine"))
	row.add_child(_make_key_prompt("Q  E", "Switch tabs"))
	row.add_child(_make_key_prompt("ENTER", "Add to checker"))
	row.add_child(_make_key_prompt("F  ESC", "Close"))


func _make_mode_button(node_name: String, label_text: String, min_width: float) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label_text
	button.custom_minimum_size = Vector2(min_width, 44.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 8)
	_style_tab_button(button, false)
	return button


func _make_pane(node_name: String) -> PanelContainer:
	var pane := PanelContainer.new()
	pane.name = node_name
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.add_theme_stylebox_override("panel", _pane_style())
	ThemeFactory.add_luminous_sheen(pane, ThemeFactory.COL_EMERALD, 16.0)
	return pane


func _make_pane_body(pane: PanelContainer, margin: int) -> VBoxContainer:
	var inset := MarginContainer.new()
	inset.name = "Inset"
	inset.add_theme_constant_override("margin_left", margin)
	inset.add_theme_constant_override("margin_right", margin)
	inset.add_theme_constant_override("margin_top", margin)
	inset.add_theme_constant_override("margin_bottom", margin)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.add_child(inset)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_child(body)
	return body


func _render_drug_list() -> void:
	if not is_instance_valid(_drug_list):
		return
	_clear_children(_drug_list)
	_drug_rows.clear()
	_filtered_drugs = Database.search_drugs(_search_query, _category_filter)
	var count_badge := _drug_list.get_parent().get_parent().find_child("DrugCountBadge", true, false) as Control
	if count_badge != null:
		var count_value := count_badge.find_child("BadgeLabel", true, false) as Label
		if count_value != null:
			count_value.text = "%02d RESULTS" % _filtered_drugs.size()
	if _filtered_drugs.is_empty():
		_selected_drug_id = ""
		var no_results := _make_wrapped_label("NoDrugResults",
			"No matching medicines. Try another search or category.",
			10, ThemeFactory.COL_TEXT_MUTED)
		_drug_list.add_child(no_results)
		_render_monograph()
		_enforce_horizontal_label_guardrails(_overlay_root)
		return

	var has_selected := false
	for value in _filtered_drugs:
		if str(value.get("id", "")) == _selected_drug_id:
			has_selected = true
			break
	if not has_selected:
		_selected_drug_id = str(_filtered_drugs[0].get("id", ""))

	for value in _filtered_drugs:
		var drug: Dictionary = value as Dictionary
		var drug_id := str(drug.get("id", ""))
		var row := Button.new()
		row.name = "DrugRow_" + drug_id
		row.custom_minimum_size.y = 73.0
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.focus_mode = Control.FOCUS_ALL
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.add_theme_font_size_override("font_size", 9)
		_style_drug_row(row, drug_id == _selected_drug_id)
		row.pressed.connect(_on_drug_row_pressed.bind(drug_id))
		_drug_list.add_child(row)

		var row_content := HBoxContainer.new()
		row_content.name = "DrugRowContent"
		row_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row_content.offset_left = 8.0
		row_content.offset_right = -8.0
		row_content.offset_top = 4.0
		row_content.offset_bottom = -4.0
		row_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_content.add_theme_constant_override("separation", 8)
		row.add_child(row_content)
		var forms: Array = drug.get("dosage_forms", []) as Array
		var lead_form := str(forms[0]) if not forms.is_empty() else "tablet"
		var illustration := ThemeFactory.create_dosage_form_illustration(
			lead_form, ThemeFactory.COL_EMERALD)
		illustration.name = "DrugRowIllustration"
		illustration.custom_minimum_size = Vector2(42.0, 52.0)
		illustration.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row_content.add_child(illustration)

		var details := VBoxContainer.new()
		details.name = "DrugRowDetails"
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.custom_minimum_size.x = 32.0
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.add_theme_constant_override("separation", 1)
		row_content.add_child(details)
		var title := _make_label("GenericName", str(drug.get("generic_name", "")), 10,
			ThemeFactory.COL_TEXT_PRIMARY, true)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.custom_minimum_size.x = 28.0
		title.clip_text = true
		details.add_child(title)
		var class_badge := _make_badge(str(drug.get("drug_class", "")), ThemeFactory.COL_EMERALD)
		class_badge.name = "DrugClassBadge"
		details.add_child(class_badge)
		var form_text := _join_values(_first_values(forms, 2), "  ·  ")
		if form_text.is_empty():
			form_text = "Form details not listed"
		var strengths := _make_label("AvailableStrengths", form_text, 8,
			ThemeFactory.COL_TEXT_MUTED)
		strengths.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		strengths.custom_minimum_size.x = 28.0
		strengths.clip_text = true
		details.add_child(strengths)
		_drug_rows[drug_id] = row

	_render_monograph()
	_enforce_horizontal_label_guardrails(_overlay_root)


func _on_search_text_changed(value: String) -> void:
	_search_query = value.strip_edges()
	_render_drug_list()


func _on_category_pressed(category: String) -> void:
	_category_filter = category
	for key in _category_buttons:
		var button := _category_buttons[key] as Button
		_style_filter_button(button, str(key) == _category_filter)
	_render_drug_list()


func _on_drug_row_pressed(drug_id: String) -> void:
	_play_ui_sound("ui_click")
	_selected_drug_id = drug_id
	for key in _drug_rows:
		var row := _drug_rows[key] as Button
		_style_drug_row(row, str(key) == _selected_drug_id)
	_render_monograph()
	if _tab_index == 3:
		call_deferred("_focus_counseling_card")


func _move_selected_drug(direction: int) -> void:
	if _filtered_drugs.is_empty():
		return
	var current := 0
	for index in _filtered_drugs.size():
		if str(_filtered_drugs[index].get("id", "")) == _selected_drug_id:
			current = index
			break
	var next_index := wrapi(current + direction, 0, _filtered_drugs.size())
	_selected_drug_id = str(_filtered_drugs[next_index].get("id", ""))
	_play_ui_sound("ui_click")
	for key in _drug_rows:
		var row := _drug_rows[key] as Button
		_style_drug_row(row, str(key) == _selected_drug_id)
		if str(key) == _selected_drug_id:
			row.grab_focus()
	_render_monograph()
	var selected_row := _drug_rows.get(_selected_drug_id) as Control
	if selected_row != null and is_instance_valid(selected_row):
		(_drug_list.get_parent() as ScrollContainer).ensure_control_visible(selected_row)
	if _tab_index == 3:
		call_deferred("_focus_counseling_card")


func _render_monograph() -> void:
	if not is_instance_valid(_monograph_content):
		return
	_clear_children(_monograph_content)
	var drug := Database.get_drug_by_id(_selected_drug_id)
	if drug.is_empty():
		var empty := _make_status_panel("MonographEmpty",
			"SELECT A MEDICINE", "Choose a medicine from the searchable index.",
			ThemeFactory.COL_GOLD)
		_monograph_content.add_child(empty)
		return

	var hero := PanelContainer.new()
	hero.name = "SelectedDrugHero"
	hero.custom_minimum_size.y = 102.0
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_theme_stylebox_override("panel", _hero_style())
	_monograph_content.add_child(hero)
	var hero_row := HBoxContainer.new()
	hero_row.name = "HeroLayout"
	hero_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_row.add_theme_constant_override("separation", 10)
	hero.add_child(hero_row)

	var monogram := PanelContainer.new()
	# Preserve the legacy node name for scene/UI callers while replacing initials
	# with the medicine's actual dosage-form silhouette.
	monogram.name = "DrugMonogram"
	monogram.custom_minimum_size = Vector2(64.0, 64.0)
	monogram.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	monogram.mouse_filter = Control.MOUSE_FILTER_IGNORE
	monogram.add_theme_stylebox_override("panel", _emblem_style())
	var hero_forms: Array = drug.get("dosage_forms", []) as Array
	var hero_form := str(hero_forms[0]) if not hero_forms.is_empty() else "tablet"
	var drug_illustration := ThemeFactory.create_dosage_form_illustration(
		hero_form, ThemeFactory.COL_EMERALD)
	drug_illustration.name = "DrugDosageIllustration"
	drug_illustration.custom_minimum_size = Vector2(58.0, 58.0)
	monogram.add_child(drug_illustration)
	hero_row.add_child(monogram)
	ThemeFactory.add_luminous_sheen(hero, ThemeFactory.COL_EMERALD, 22.0)

	var hero_text := VBoxContainer.new()
	hero_text.name = "DrugHeroText"
	hero_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_text.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_text.add_theme_constant_override("separation", 2)
	hero_row.add_child(hero_text)
	var title := _make_label("GenericName", str(drug.get("generic_name", "")), 21,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.custom_minimum_size.x = 36.0
	title.clip_text = true
	hero_text.add_child(title)
	var brands: Array = drug.get("brand_names", []) as Array
	var brand_text := "BRANDS  ·  " + _join_values(brands, ", ") if not brands.is_empty() \
		else "GENERIC MEDICINE RECORD"
	brand_text += "\n" + _medicine_review_status(drug)
	var brand_label := _make_wrapped_label("BrandNames", brand_text, 8,
		ThemeFactory.COL_TEXT_MUTED)
	brand_label.custom_minimum_size.x = 36.0
	hero_text.add_child(brand_label)
	var class_label := _make_label("SelectedDrugClass", str(drug.get("drug_class", "")), 9,
		ThemeFactory.COL_EMERALD, true)
	class_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	class_label.custom_minimum_size.x = 36.0
	class_label.clip_text = true
	hero_text.add_child(class_label)
	_build_local_reference_tags(hero_text)

	_add_to_checker_button = Button.new()
	_add_to_checker_button.name = "AddToInteractionChecker"
	_add_to_checker_button.text = "ADD TO CHECKER"
	_add_to_checker_button.tooltip_text = "Add this medicine to the interaction checker."
	_add_to_checker_button.custom_minimum_size = Vector2(132.0, 44.0)
	_add_to_checker_button.focus_mode = Control.FOCUS_ALL
	_add_to_checker_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_add_to_checker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_add_to_checker_button.add_theme_font_size_override("font_size", 8)
	_style_action_button(_add_to_checker_button, ThemeFactory.COL_EMERALD, true)
	_add_to_checker_button.pressed.connect(_add_selected_to_checker)
	hero_row.add_child(_add_to_checker_button)

	var dosing_grid := GridContainer.new()
	dosing_grid.name = "DosingGrid"
	dosing_grid.columns = 3
	dosing_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dosing_grid.add_theme_constant_override("h_separation", 8)
	dosing_grid.add_theme_constant_override("v_separation", 8)
	dosing_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monograph_content.add_child(dosing_grid)
	dosing_grid.add_child(_make_info_card("STANDARD ADULT DOSE",
		str(drug.get("standard_adult_dose", "Not listed in this training dataset.")),
		ThemeFactory.COL_EMERALD))
	dosing_grid.add_child(_make_info_card("MAXIMUM DAILY DOSE",
		str(drug.get("max_daily_dose", "Not listed in this training dataset.")),
		ThemeFactory.COL_GOLD))
	var forms: Array = drug.get("dosage_forms", []) as Array
	var form_detail := _join_values(forms, "  ·  ")
	if form_detail.is_empty():
		form_detail = "No dosage forms listed in this training dataset."
	dosing_grid.add_child(_make_info_card("AVAILABLE FORMS", form_detail,
		ThemeFactory.COL_TEXT_MUTED))

	var detail_row := HBoxContainer.new()
	detail_row.name = "SafetyInteractionsCounseling"
	detail_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_row.add_theme_constant_override("separation", 8)
	detail_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monograph_content.add_child(detail_row)
	detail_row.add_child(_make_safety_card(drug))
	detail_row.add_child(_make_interaction_card(_selected_drug_id))
	detail_row.add_child(_make_counseling_card(drug))
	_enforce_horizontal_label_guardrails(_overlay_root)
	if _tab_index == 3:
		call_deferred("_focus_counseling_card")


func _medicine_review_status(drug: Dictionary) -> String:
	var source_record_id := str(drug.get("source_record_id", "")).strip_edges()
	if source_record_id.is_empty():
		return "DRAFT • PENDING REVIEW"
	var record := _read_json("res://data/medicines/records/%s.json" % source_record_id)
	if str(record.get("medicine_id", "")) != source_record_id:
		return "DRAFT • PENDING REVIEW"
	return _format_medicine_review_status(record.get("verification", {}) as Dictionary)


func _format_medicine_review_status(verification: Dictionary) -> String:
	var status := str(verification.get("status", "draft"))
	if bool(verification.get("needs_review", true)):
		return "SOURCE CHECKED • DRAFT" if status == "source_checked" \
			else "DRAFT • PENDING REVIEW"

	var reviewer_value: Variant = verification.get("reviewed_by", "")
	var reviewer := str(reviewer_value).strip_edges() if reviewer_value != null else ""
	if reviewer.is_empty():
		return "REVIEW STATUS NOT RECORDED"
	var date_checked_value: Variant = verification.get("date_checked", "")
	var date_checked := str(date_checked_value).strip_edges() if date_checked_value != null else ""
	if status == "clinically_reviewed":
		return "CLINICALLY REVIEWED BY %s%s" % [reviewer,
			" • " + date_checked if not date_checked.is_empty() else ""]
	return "REVIEWER: %s%s" % [reviewer,
		" • " + date_checked if not date_checked.is_empty() else ""]


## Only numeric or unambiguous GHS amounts are accepted. NHIS reference data in
## this repository carries no item prices, so the UI never invents one.
func _format_nhis_price(value: Variant) -> String:
	if value == null:
		return "PRICE NOT LISTED"
	var amount_text := str(value).strip_edges()
	if amount_text.begins_with("$"):
		return "PRICE NOT LISTED"
	if amount_text.to_upper().begins_with("GHS"):
		amount_text = amount_text.substr(3).strip_edges()
	if not amount_text.is_valid_float():
		return "PRICE NOT LISTED"
	var amount := amount_text.to_float()
	if amount < 0.0 or is_nan(amount) or is_inf(amount):
		return "PRICE NOT LISTED"
	return "GHS %.2f" % amount


func _make_safety_card(drug: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Contraindications & Allergies"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 172.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _callout_style(COL_CORAL))
	var content := VBoxContainer.new()
	content.name = "SafetyContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	panel.add_child(content)
	content.add_child(_make_label("Heading", "SAFETY NOTES", 9, COL_CORAL, true))
	content.add_child(_make_label("ContraindicationsHeading", "CONTRAINDICATIONS", 8,
		ThemeFactory.COL_TEXT_MUTED, true))
	content.add_child(_make_wrapped_label("Contraindications",
		_format_bullets(drug.get("contraindications", []) as Array,
			"No entry in this training dataset; verify current product information."),
		9, ThemeFactory.COL_TEXT_PRIMARY))
	content.add_child(_make_label("CommonSideEffectsHeading", "COMMON EFFECTS", 8,
		ThemeFactory.COL_TEXT_MUTED, true))
	var effects := _make_wrapped_label("CommonSideEffects",
		_format_bullets(drug.get("common_side_effects", []) as Array,
			"No entry in this training dataset."), 9, ThemeFactory.COL_TEXT_PRIMARY)
	content.add_child(effects)
	var reference_note := str(drug.get("reference_note", ""))
	if not reference_note.is_empty():
		var note := _make_wrapped_label("ReferenceNote", reference_note, 8,
			ThemeFactory.COL_TEXT_MUTED)
		note.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(note)
	content.add_child(_make_label("ClinicalUseNotice",
		"TRAINING REFERENCE ONLY  ·  Verify patient-specific factors and local protocols.",
		7, ThemeFactory.COL_TEXT_MUTED))
	return panel


func _make_interaction_card(drug_id: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "KnownDrugInteractions"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 172.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _callout_style(ThemeFactory.COL_GOLD))
	var content := VBoxContainer.new()
	content.name = "InteractionContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	panel.add_child(content)
	content.add_child(_make_label("Heading", "KNOWN PAIR INTERACTIONS", 9,
		ThemeFactory.COL_GOLD, true))
	var known := _known_interactions(drug_id)
	if known.is_empty():
		content.add_child(_make_wrapped_label("NoKnownInteractions",
			"No direct pair record is listed in this training dataset. This does not establish safety.",
			9, ThemeFactory.COL_TEXT_MUTED))
	else:
		var summaries: Array[String] = []
		for interaction in known:
			var severity := str(interaction.get("severity", "NONE")).to_upper()
			summaries.append("• %s  ·  %s\n%s" % [
				str(interaction.get("other_name", "Medicine")), severity,
				str(interaction.get("summary", "")),
			])
		content.add_child(_make_wrapped_label("InteractionSummary",
			"\n\n".join(summaries), 8, ThemeFactory.COL_TEXT_PRIMARY))
	content.add_child(_make_label("InteractionDatasetCaveat",
		"UNLISTED PAIRS ARE NOT PROOF OF SAFETY", 7, ThemeFactory.COL_TEXT_MUTED, true))
	return panel


func _make_counseling_card(drug: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Patient Counseling Points"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 172.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _callout_style(ThemeFactory.COL_EMERALD))
	var content := VBoxContainer.new()
	content.name = "CounselingContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	panel.add_child(content)
	content.add_child(_make_label("Heading", "PATIENT COUNSELLING", 9,
		ThemeFactory.COL_EMERALD, true))
	content.add_child(_make_wrapped_label("CounselingPoints",
		_format_bullets(drug.get("counseling_points", []) as Array,
			"No counselling entry in this training dataset."), 9,
		ThemeFactory.COL_TEXT_PRIMARY))
	content.add_child(_make_wrapped_label("CounselingLocalNote",
		"Use the current product leaflet and locally approved practice guidance.",
		8, ThemeFactory.COL_TEXT_MUTED))
	return panel


func _build_local_reference_tags(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.name = "LocalReferenceTags"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	parent.add_child(row)
	var stg := _make_badge("GHANA STG 2017  ·  INDEX", ThemeFactory.COL_EMERALD)
	stg.name = "STGReferenceTag"
	row.add_child(stg)
	var nhis := _make_badge("NHIS ML 2025  ·  §7.0", ThemeFactory.COL_GOLD)
	nhis.name = "NHISReferenceTag"
	row.add_child(nhis)


func _make_info_card(heading: String, detail: String, accent: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = heading.to_pascal_case().replace(" ", "")
	card.custom_minimum_size = Vector2(120.0, 92.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _info_card_style(accent))
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 4)
	card.add_child(body)
	body.add_child(_make_label("Heading", heading, 8, accent, true))
	body.add_child(_make_wrapped_label("Detail", detail, 9, ThemeFactory.COL_TEXT_PRIMARY))
	return card


func _set_mode(index: int) -> void:
	_set_tab(0 if index <= 0 else 1)


func _set_tab(index: int) -> void:
	var next_tab := posmod(index, TAB_COUNT)
	if next_tab != _tab_index:
		_play_ui_sound("ui_tab")
	_tab_index = next_tab
	_mode_index = 1 if _tab_index == 1 else 0
	if is_instance_valid(_monograph_mode):
		_monograph_mode.visible = _tab_index == 0 or _tab_index == 3
	if is_instance_valid(_checker_mode):
		_checker_mode.visible = _tab_index == 1
	if is_instance_valid(_ghana_mode):
		_ghana_mode.visible = _tab_index == 2
	_refresh_mode_styles()
	if _tab_index == 1:
		_render_interaction_results()
	elif _tab_index == 0 or _tab_index == 3:
		_render_monograph()
		if _tab_index == 3:
			call_deferred("_focus_counseling_card")


func _refresh_mode_styles() -> void:
	for index in _mode_buttons.size():
		_style_tab_button(_mode_buttons[index], index == _tab_index)


func _populate_drug_picker(query: String) -> void:
	if not is_instance_valid(_drug_picker):
		return
	_drug_picker.clear()
	_picker_drug_id = ""
	var matches: Array[Dictionary] = Database.search_drugs(query)
	for drug in matches:
		var label := "%s  ·  %s" % [str(drug.get("generic_name", "")),
			str(drug.get("drug_class", ""))]
		var index := _drug_picker.item_count
		_drug_picker.add_item(label)
		_drug_picker.set_item_metadata(index, str(drug.get("id", "")))
	if matches.is_empty():
		_drug_picker.add_item("No matching medicines")
		_drug_picker.set_item_disabled(0, true)
		_add_picker_button.disabled = true
		return
	_drug_picker.select(0)
	_picker_drug_id = str(matches[0].get("id", ""))
	_add_picker_button.disabled = _regimen_ids.size() >= MAX_REGIMEN_DRUGS
	_style_action_button(_drug_picker, ThemeFactory.COL_EMERALD, false)


func _on_quick_search_changed(query: String) -> void:
	_populate_drug_picker(query.strip_edges())


func _on_picker_selected(index: int) -> void:
	if index < 0 or index >= _drug_picker.item_count:
		_picker_drug_id = ""
		return
	var metadata: Variant = _drug_picker.get_item_metadata(index)
	var selected_drug_id := str(metadata)
	if not selected_drug_id.is_empty() and selected_drug_id != _picker_drug_id:
		_play_ui_sound("ui_click")
	_picker_drug_id = selected_drug_id


func _on_add_picker_pressed() -> void:
	_add_regimen_drug(_picker_drug_id)


func _add_regimen_drug(drug_id: String) -> void:
	var normalized := drug_id.strip_edges().to_lower()
	if normalized.is_empty() or Database.get_drug_by_id(normalized).is_empty():
		_set_checker_status("Choose a medicine from the formulary list first.")
		return
	if normalized in _regimen_ids:
		_set_checker_status("That medicine is already in the active regimen.")
		return
	if _regimen_ids.size() >= MAX_REGIMEN_DRUGS:
		_set_checker_status("The checker supports up to four medicines at a time.")
		return
	_regimen_ids.append(normalized)
	_set_checker_status("Added %s to the regimen." % Database.get_drug_by_id(normalized).get("generic_name", normalized))
	_refresh_regimen()
	_render_interaction_results()
	_populate_drug_picker(_quick_search.text if is_instance_valid(_quick_search) else "")
	_enforce_horizontal_label_guardrails(_overlay_root)


func _add_selected_to_checker() -> void:
	if not _selected_drug_id.is_empty():
		_add_regimen_drug(_selected_drug_id)
	_set_tab(1)


func _refresh_regimen() -> void:
	if not is_instance_valid(_regimen_list):
		return
	_clear_children(_regimen_list)
	for drug_id in _regimen_ids:
		var drug := Database.get_drug_by_id(drug_id)
		if drug.is_empty():
			continue
		var row := PanelContainer.new()
		row.name = "RegimenDrug_" + drug_id
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_stylebox_override("panel", _regimen_row_style())
		_regimen_list.add_child(row)
		var line := HBoxContainer.new()
		line.name = "RegimenDrugContent"
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 5)
		row.add_child(line)
		var name_label := _make_wrapped_label("MedicineName",
			str(drug.get("generic_name", drug_id)), 9, ThemeFactory.COL_TEXT_PRIMARY, true)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.custom_minimum_size.x = 28.0
		line.add_child(name_label)
		var remove := Button.new()
		remove.name = "RemoveMedicine"
		remove.text = "×"
		remove.tooltip_text = "Remove %s from the interaction regimen." % drug.get("generic_name", drug_id)
		remove.custom_minimum_size = Vector2(44.0, 44.0)
		remove.focus_mode = Control.FOCUS_ALL
		remove.mouse_filter = Control.MOUSE_FILTER_STOP
		remove.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		remove.add_theme_font_size_override("font_size", 14)
		_style_action_button(remove, COL_CORAL, false)
		remove.pressed.connect(_on_remove_regimen_drug_pressed.bind(drug_id))
		line.add_child(remove)
	if _regimen_ids.is_empty():
		var empty := _make_wrapped_label("EmptyRegimen",
			"No medicines added yet. Search above or load the current shift prescription.",
			10, ThemeFactory.COL_TEXT_MUTED)
		_regimen_list.add_child(empty)
	if is_instance_valid(_add_picker_button):
		_add_picker_button.disabled = _picker_drug_id.is_empty() \
			or _regimen_ids.size() >= MAX_REGIMEN_DRUGS
	_enforce_horizontal_label_guardrails(_overlay_root)


func _on_remove_regimen_drug_pressed(drug_id: String) -> void:
	_regimen_ids.erase(drug_id)
	_set_checker_status("Removed %s from the regimen." % Database.get_drug_by_id(drug_id).get("generic_name", drug_id))
	_refresh_regimen()
	_render_interaction_results()
	_populate_drug_picker(_quick_search.text if is_instance_valid(_quick_search) else "")


func _on_load_current_shift_rx_pressed() -> void:
	if get_signal_connection_list("current_shift_rx_requested").is_empty():
		_set_checker_status("No active shift is connected. Add medicines from the formulary list.")
	current_shift_rx_requested.emit()


## Parent gameplay scenes call this from current_shift_rx_requested. Unknown items are
## ignored; the checker remains limited to four distinct formulary medicines.
func load_current_shift_rx(drug_ids: Array[String]) -> void:
	_regimen_ids.clear()
	for drug_id in drug_ids:
		var normalized := drug_id.strip_edges().to_lower()
		if normalized.is_empty() or normalized in _regimen_ids:
			continue
		if Database.get_drug_by_id(normalized).is_empty():
			continue
		if _regimen_ids.size() >= MAX_REGIMEN_DRUGS:
			break
		_regimen_ids.append(normalized)
	_set_checker_status("Loaded %d medicine(s) from the current shift prescription." % _regimen_ids.size()
		if not _regimen_ids.is_empty() else "No current prescription medicines matched this formulary.")
	_refresh_regimen()
	_render_interaction_results()
	_populate_drug_picker(_quick_search.text if is_instance_valid(_quick_search) else "")
	_set_tab(1)


func _on_clear_regimen_pressed() -> void:
	_regimen_ids.clear()
	_set_checker_status("The active regimen is clear.")
	_refresh_regimen()
	_render_interaction_results()
	_populate_drug_picker(_quick_search.text if is_instance_valid(_quick_search) else "")


func _set_checker_status(text_value: String) -> void:
	if is_instance_valid(_checker_status):
		_checker_status.text = text_value


func _render_interaction_results() -> void:
	if not is_instance_valid(_results_content):
		return
	_clear_children(_results_content)
	_results_content.add_child(_make_label("MatrixHeading", "INTERACTION MATRIX", 14,
		ThemeFactory.COL_TEXT_PRIMARY, true))
	if _regimen_ids.size() < 2:
		_results_content.add_child(_make_status_panel("CheckerEmptyState",
			"ADD AT LEAST TWO MEDICINES",
			"Results appear after a second medicine is added. The checker compares listed pairs only.",
			ThemeFactory.COL_GOLD))
		_results_content.add_child(_make_wrapped_label("ReferenceCaution",
			"A database result cannot replace patient-specific review, current product information, or local clinical guidance.",
			9, ThemeFactory.COL_TEXT_MUTED))
		_enforce_horizontal_label_guardrails(_overlay_root)
		return

	var matrix := GridContainer.new()
	matrix.name = "InteractionMatrix"
	matrix.columns = _regimen_ids.size() + 1
	matrix.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	matrix.mouse_filter = Control.MOUSE_FILTER_IGNORE
	matrix.add_theme_constant_override("h_separation", 5)
	matrix.add_theme_constant_override("v_separation", 5)
	_results_content.add_child(matrix)
	matrix.add_child(_make_matrix_cell("MEDICINE", ThemeFactory.COL_TEXT_MUTED, true))
	for drug_id in _regimen_ids:
		var drug := Database.get_drug_by_id(drug_id)
		matrix.add_child(_make_matrix_cell(str(drug.get("generic_name", drug_id)),
			ThemeFactory.COL_TEXT_PRIMARY, true))
	for i in _regimen_ids.size():
		var row_drug := Database.get_drug_by_id(_regimen_ids[i])
		matrix.add_child(_make_matrix_cell(str(row_drug.get("generic_name", _regimen_ids[i])),
			ThemeFactory.COL_TEXT_PRIMARY, true))
		for j in _regimen_ids.size():
			if i == j:
				matrix.add_child(_make_matrix_cell("—", ThemeFactory.COL_TEXT_MUTED, false))
			else:
				var interaction := Database.check_pair_interaction(_regimen_ids[i], _regimen_ids[j])
				var severity := str(interaction.get("severity", "NONE"))
				var display_severity := "SAFE*" if severity == "NONE" else severity
				matrix.add_child(_make_matrix_cell(display_severity,
					_severity_color(severity), false))

	var pair_count := int(_regimen_ids.size() * (_regimen_ids.size() - 1) / 2)
	_results_content.add_child(_make_label("AlertFeedHeading",
		"PAIR ALERTS  ·  %d COMBINATION(S)" % pair_count, 10,
		ThemeFactory.COL_EMERALD, true))
	for i in range(_regimen_ids.size()):
		for j in range(i + 1, _regimen_ids.size()):
			var interaction := Database.check_pair_interaction(_regimen_ids[i], _regimen_ids[j])
			_results_content.add_child(_make_interaction_alert(
				_regimen_ids[i], _regimen_ids[j], interaction))
	_results_content.add_child(_make_wrapped_label("CheckerDisclaimer",
		"SAFE* means only that no direct pair record was found in this training dataset. It does not establish that a regimen is safe.",
		9, ThemeFactory.COL_TEXT_MUTED))
	_enforce_horizontal_label_guardrails(_overlay_root)


func _make_interaction_alert(drug_a_id: String, drug_b_id: String,
		interaction: Dictionary) -> PanelContainer:
	var severity := str(interaction.get("severity", "NONE")).to_upper()
	var display_severity := "SAFE*" if severity == "NONE" else severity
	var accent := _severity_color(severity)
	var panel := PanelContainer.new()
	panel.name = "Alert_%s_%s" % [drug_a_id, drug_b_id]
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _callout_style(accent))
	var content := VBoxContainer.new()
	content.name = "AlertContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 4)
	panel.add_child(content)
	var header := HBoxContainer.new()
	header.name = "AlertHeading"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 7)
	content.add_child(header)
	header.add_child(_make_badge(display_severity, accent))
	var name_a := str(Database.get_drug_by_id(drug_a_id).get("generic_name", drug_a_id))
	var name_b := str(Database.get_drug_by_id(drug_b_id).get("generic_name", drug_b_id))
	var pair_label := _make_wrapped_label("MedicinePair", "%s  +  %s" % [name_a, name_b],
		9, ThemeFactory.COL_TEXT_PRIMARY, true)
	pair_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair_label.custom_minimum_size.x = 32.0
	header.add_child(pair_label)
	content.add_child(_make_wrapped_label("MechanismSummary",
		str(interaction.get("summary", "No interaction summary is available.")),
		9, ThemeFactory.COL_TEXT_PRIMARY))
	content.add_child(_make_wrapped_label("ClinicalRecommendation",
		"MANAGEMENT  ·  " + str(interaction.get("recommendation", "Review current clinical guidance.")),
		8, ThemeFactory.COL_TEXT_MUTED))
	if severity == "NONE":
		content.add_child(_make_wrapped_label("SafeQualification",
			"No direct pair record only. Not a clinical safety determination.",
			8, ThemeFactory.COL_GOLD, true))
	return panel


func _make_matrix_cell(text_value: String, color: Color, heading: bool) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.name = "MatrixCell"
	cell.custom_minimum_size = Vector2(84.0, 42.0)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_theme_stylebox_override("panel", _matrix_cell_style(color, heading))
	var label := _make_wrapped_label("CellValue", text_value, 8, color, heading)
	label.custom_minimum_size.x = 28.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cell.add_child(label)
	return cell


func _make_status_panel(node_name: String, title_text: String, detail: String,
		accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _callout_style(accent))
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	panel.add_child(content)
	content.add_child(_make_label("Title", title_text, 10, accent, true))
	content.add_child(_make_wrapped_label("Detail", detail, 9, ThemeFactory.COL_TEXT_PRIMARY))
	return panel


func _make_key_prompt(key_text: String, action_text: String) -> HBoxContainer:
	var prompt := HBoxContainer.new()
	prompt.name = "Prompt_" + key_text.replace(" ", "").replace("/", "")
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_theme_constant_override("separation", 6)
	var keycap := PanelContainer.new()
	keycap.name = "Keycap"
	keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keycap.add_theme_stylebox_override("panel", _keycap_style())
	var key_label := _make_label("Key", key_text, 8, ThemeFactory.COL_TEXT_PRIMARY, true)
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keycap.add_child(key_label)
	prompt.add_child(keycap)
	var action := _make_label("Action", action_text, 8, ThemeFactory.COL_TEXT_MUTED)
	action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_child(action)
	return prompt


func _make_badge(text_value: String, accent: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.add_theme_stylebox_override("panel", _badge_style(accent))
	var label := _make_label("BadgeLabel", text_value.to_upper(), 7, accent, true)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.add_child(label)
	return badge


func _make_reference_row(node_name: String, text_value: String, accent: Color) -> PanelContainer:
	var row := PanelContainer.new()
	row.name = node_name
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_stylebox_override("panel", _soft_panel_style(
		Color(accent.r, accent.g, accent.b, 0.06), accent))
	var label := _make_wrapped_label("Topic", text_value, 9, ThemeFactory.COL_TEXT_PRIMARY)
	row.add_child(label)
	return row


func _make_label(node_name: String, value: String, size: int, color: Color,
		bold: bool = false) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.30))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	if bold:
		label.add_theme_constant_override("outline_size", 1)
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.22))
	return label


func _make_wrapped_label(node_name: String, value: String, size: int,
		color: Color, bold: bool = false) -> Label:
	var label := _make_label(node_name, value, size, color, bold)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 32.0
	return label


func _make_career_stat(parent: HBoxContainer, title: String, node_name: String,
		min_width: float) -> Label:
	var block := VBoxContainer.new()
	block.name = node_name + "Block"
	block.custom_minimum_size.x = min_width
	block.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	block.alignment = BoxContainer.ALIGNMENT_CENTER
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_theme_constant_override("separation", 0)
	parent.add_child(block)
	var heading := _make_label(node_name + "Heading", title, 6,
		ThemeFactory.COL_TEXT_MUTED, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.clip_text = true
	block.add_child(heading)
	var value := _make_label(node_name, "—", 8, ThemeFactory.COL_TEXT_PRIMARY, true)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.clip_text = true
	block.add_child(value)
	return value


func _load_career_snapshot() -> void:
	_career_snapshot.clear()
	_rank_labels.clear()
	var career := CareerProgressionScript.new()
	if career != null and career.has_method("snapshot"):
		var snapshot: Variant = career.call("snapshot")
		if snapshot is Dictionary:
			_career_snapshot = snapshot as Dictionary
	var rank_file := _read_json("res://data/progression/career_ranks.json")
	for rank in rank_file.get("ranks", []):
		if rank is Dictionary:
			_rank_labels[str(rank.get("rank_id", ""))] = str(rank.get("label", ""))


func _refresh_career_stats() -> void:
	if not is_instance_valid(_career_rank_value):
		return
	if _career_snapshot.is_empty():
		_career_stats_panel.visible = false
		return
	var rank_id := str(_career_snapshot.get("rank_id", "pharmacy_student"))
	var rank_title := str(_rank_labels.get(rank_id, rank_id.replace("_", " ").capitalize()))
	_career_rank_value.text = rank_title
	_career_rank_value.tooltip_text = rank_title
	_career_xp_value.text = str(maxi(0, int(_career_snapshot.get("clinical_xp", 0))))
	var attempts := maxi(0, int(_career_snapshot.get("safety_attempts", 0)))
	_career_safety_value.text = "%d%%" % roundi(float(_career_snapshot.get("safety_rating", 0.0))) \
		if attempts > 0 else "—"
	_career_stats_panel.visible = true


func _load_ghana_reference_data() -> void:
	_stg_topics.clear()
	var register := _read_json(STG_REFERENCE_PATH)
	for entry_value in register.get("entries", []):
		if not entry_value is Dictionary:
			continue
		var entry: Dictionary = entry_value as Dictionary
		if str(entry.get("id", "")) != "ref_ghana_stg_2017":
			continue
		_stg_title = str(entry.get("title", _stg_title))
		_stg_verification_note = str(entry.get("verification_note", ""))
		var supports: Array = entry.get("supports", []) as Array
		if not supports.is_empty():
			var chapter_text := str(supports[0])
			var colon := chapter_text.find(":")
			if colon >= 0:
				for topic in chapter_text.substr(colon + 1).split(";"):
					var cleaned := str(topic).strip_edges()
					if not cleaned.is_empty():
						_stg_topics.append(cleaned)
			break

	var practice := _read_json(GHANA_PRACTICE_PATH)
	var label_fields: Dictionary = practice.get("label_fields", {}) as Dictionary
	_nhis_source = label_fields.get("source", {}) as Dictionary
	_nhis_required_fields = label_fields.get("required", []) as Array
	_nhis_comment = str(label_fields.get("$comment", ""))


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed as Dictionary if parsed is Dictionary else {}


func _format_bullets(items: Array, empty_text: String) -> String:
	if items.is_empty():
		return empty_text
	var lines := PackedStringArray()
	for item in items:
		lines.append("•  " + str(item))
	return "\n".join(lines)


func _first_values(values: Array, amount: int) -> Array[String]:
	var result: Array[String] = []
	for index in mini(values.size(), amount):
		result.append(str(values[index]))
	return result


func _join_values(values: Array, separator: String) -> String:
	var parts := PackedStringArray()
	for value in values:
		parts.append(str(value))
	return separator.join(parts)


func _drug_monogram(value: String) -> String:
	var parts := value.strip_edges().split(" ", false)
	if parts.is_empty():
		return "Rx"
	if parts.size() > 1:
		return (str(parts[0]).substr(0, 1) + str(parts[1]).substr(0, 1)).to_upper()
	return str(parts[0]).substr(0, mini(2, str(parts[0]).length())).to_upper()


func _known_interactions(drug_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for other in Database.get_all_drugs():
		var other_id := str(other.get("id", ""))
		if other_id == drug_id:
			continue
		var pair := Database.check_pair_interaction(drug_id, other_id)
		if str(pair.get("severity", "NONE")).to_upper() == "NONE":
			continue
		pair["other_id"] = other_id
		pair["other_name"] = str(other.get("generic_name", other_id))
		result.append(pair)
	return result


func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.free()


func _frame_style() -> StyleBoxFlat:
	var style := ThemeFactory.create_luminous_panel("emerald", 10)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _pane_style() -> StyleBoxFlat:
	var style := ThemeFactory.create_luminous_inner_panel("subtle", 10)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


func _hero_style() -> StyleBoxFlat:
	return _soft_panel_style(Color(0.035, 0.09, 0.058, 0.98), ThemeFactory.COL_EMERALD)


func _soft_panel_style(bg: Color, accent: Color, left_width: int = 1) -> StyleBoxFlat:
	var style := ThemeFactory.create_luminous_inner_panel(_accent_name(accent), 10)
	style.bg_color = bg
	style.border_color = Color(accent.r, accent.g, accent.b, 0.62)
	style.set_border_width_all(1)
	style.border_width_left = left_width
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _accent_name(accent: Color) -> String:
	if accent.is_equal_approx(ThemeFactory.COL_GOLD):
		return "gold"
	if accent.is_equal_approx(COL_CORAL):
		return "coral"
	return "emerald"


func _input_style(focused: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_INK
	style.border_color = ThemeFactory.COL_EMERALD if focused \
		else Color(ThemeFactory.COL_TEXT_PRIMARY.r, ThemeFactory.COL_TEXT_PRIMARY.g,
			ThemeFactory.COL_TEXT_PRIMARY.b, 0.2)
	style.set_border_width_all(1 if not focused else 2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func _badge_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.1)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.60)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	style.shadow_size = 0
	return style


func _info_card_style(accent: Color) -> StyleBoxFlat:
	return _soft_panel_style(Color(0.018, 0.032, 0.027, 0.92), accent, 2)


func _callout_style(accent: Color) -> StyleBoxFlat:
	return _soft_panel_style(Color(accent.r, accent.g, accent.b, 0.045), accent, 3)


func _matrix_cell_style(accent: Color, heading: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.075 if not heading else 0.11)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.26)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	style.shadow_size = 0
	return style


func _regimen_row_style() -> StyleBoxFlat:
	return _soft_panel_style(Color(0.04, 0.065, 0.053, 0.9), ThemeFactory.COL_EMERALD)


func _keybar_style() -> StyleBoxFlat:
	return _soft_panel_style(Color(0.012, 0.027, 0.023, 0.98), ThemeFactory.COL_GOLD)


func _emblem_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.12)
	style.border_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	style.shadow_size = 0
	return style


func _keycap_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.16, 0.15, 0.9)
	style.border_color = Color(1.0, 1.0, 1.0, 0.28)
	style.set_border_width_all(1)
	style.border_width_bottom = 2
	style.set_corner_radius_all(6)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	style.shadow_size = 0
	return style


func _filter_style(accent: Color, active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.16 if active else 0.025)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.5 if active else 0.16)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _drug_row_style(selected: bool, hovered: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b,
		0.14 if selected or hovered else 0.035)
	style.border_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b,
		0.5 if selected else 0.14)
	style.set_border_width_all(1)
	style.border_width_left = 3 if selected else 1
	style.set_corner_radius_all(10)
	style.content_margin_left = 2.0
	style.content_margin_right = 2.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	style.shadow_size = 0
	return style


func _tab_style(active: bool, hovered: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b,
		0.1 if active else (0.045 if hovered else 0.0))
	style.border_color = ThemeFactory.COL_EMERALD
	style.set_border_width_all(0)
	style.border_width_bottom = 3 if active else (1 if hovered else 0)
	style.set_corner_radius_all(6)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	style.shadow_size = 0
	return style


func _severity_color(severity: String) -> Color:
	match severity.to_upper():
		"MAJOR":
			return COL_CORAL
		"MODERATE":
			return ThemeFactory.COL_GOLD
		"MINOR", "NONE", "SAFE":
			return ThemeFactory.COL_EMERALD
		_:
			return ThemeFactory.COL_TEXT_MUTED


func _style_tab_button(button: Button, active: bool) -> void:
	button.add_theme_stylebox_override("normal", _tab_style(active))
	button.add_theme_stylebox_override("hover", _tab_style(active, true))
	button.add_theme_stylebox_override("pressed", _tab_style(true))
	button.add_theme_stylebox_override("focus", _tab_style(active, true))
	button.add_theme_stylebox_override("disabled", _tab_style(false))
	button.add_theme_color_override("font_color",
		ThemeFactory.COL_TEXT_PRIMARY if active else ThemeFactory.COL_TEXT_MUTED)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)


func _style_filter_button(button: Button, active: bool) -> void:
	button.add_theme_stylebox_override("normal", _filter_style(ThemeFactory.COL_EMERALD, active))
	button.add_theme_stylebox_override("hover", _filter_style(ThemeFactory.COL_EMERALD, true))
	button.add_theme_stylebox_override("pressed", _filter_style(ThemeFactory.COL_EMERALD, true))
	button.add_theme_stylebox_override("focus", _filter_style(ThemeFactory.COL_EMERALD, true))
	button.add_theme_stylebox_override("disabled", _filter_style(ThemeFactory.COL_EMERALD, false))
	button.add_theme_color_override("font_color",
		ThemeFactory.COL_TEXT_PRIMARY if active else ThemeFactory.COL_TEXT_MUTED)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)


func _style_drug_row(button: Button, selected: bool) -> void:
	button.add_theme_stylebox_override("normal", _drug_row_style(selected))
	button.add_theme_stylebox_override("hover", _drug_row_style(selected, true))
	button.add_theme_stylebox_override("pressed", _drug_row_style(true))
	button.add_theme_stylebox_override("focus", _drug_row_style(selected, true))
	button.add_theme_stylebox_override("disabled", _drug_row_style(false))
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)


func _style_action_button(button: Button, accent: Color, primary: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(accent.r, accent.g, accent.b, 0.17 if primary else 0.045)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.58)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 8.0
	normal.content_margin_right = 8.0
	normal.content_margin_top = 5.0
	normal.content_margin_bottom = 5.0
	normal.shadow_size = 0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(accent.r, accent.g, accent.b, 0.28 if primary else 0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(accent.r, accent.g, accent.b, 0.38 if primary else 0.2)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = ThemeFactory.COL_TEXT_PRIMARY
	focus.set_border_width_all(2)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.12, 0.16, 0.14, 0.72)
	disabled.border_color = Color(ThemeFactory.COL_TEXT_MUTED.r,
		ThemeFactory.COL_TEXT_MUTED.g, ThemeFactory.COL_TEXT_MUTED.b, 0.28)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_disabled_color", ThemeFactory.COL_TEXT_MUTED)


func _make_vignette() -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.0, 0.0, 0.0, 0.0))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.35))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 1.0)
	var vignette := TextureRect.new()
	vignette.name = "TranslucentVignette"
	vignette.texture = texture
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return vignette


func _handle_key_input(event: InputEvent) -> void:
	if not _is_open or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var key := key_event.keycode if key_event.keycode != KEY_NONE else key_event.physical_keycode
	if key == KEY_F or event.is_action_pressed("toggle_formulary"):
		close_formulary()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_ESCAPE or event.is_action_pressed("ui_cancel"):
		close_formulary()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_UP and _tab_index == 0:
		_move_selected_drug(-1)
		get_viewport().set_input_as_handled()
		return
	if key == KEY_DOWN and _tab_index == 0:
		_move_selected_drug(1)
		get_viewport().set_input_as_handled()
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit:
		return
	if key == KEY_Q:
		_set_tab(_tab_index - 1)
		get_viewport().set_input_as_handled()
	elif key == KEY_E:
		_set_tab(_tab_index + 1)
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	_handle_key_input(event)


func _unhandled_key_input(event: InputEvent) -> void:
	_handle_key_input(event)


func _on_viewport_size_changed() -> void:
	if not is_instance_valid(_frame):
		return
	call_deferred("_refresh_scroll_layout")


func _refresh_scroll_layout() -> void:
	if is_instance_valid(_monograph_scroll):
		_monograph_scroll.queue_sort()
	if is_instance_valid(_drug_list):
		_drug_list.queue_sort()
	if is_instance_valid(_results_content):
		_results_content.queue_sort()
	if is_instance_valid(_header):
		_header.queue_sort()


func _focus_search() -> void:
	if not _is_open or not is_instance_valid(_search_field):
		return
	_search_field.grab_focus()
	_search_field.caret_column = _search_field.text.length()


func _focus_counseling_card() -> void:
	if _tab_index != 3 or not is_instance_valid(_monograph_scroll):
		return
	var card := _monograph_content.find_child("Patient Counseling Points", true, false) as Control
	if card != null and is_instance_valid(card):
		_monograph_scroll.ensure_control_visible(card)


func _play_ui_sound(cue_id: String, pitch_variance: float = 0.0) -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", cue_id, pitch_variance)


func _enforce_horizontal_label_guardrails(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is Label:
		var label := node as Label
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF and _has_horizontal_ancestor(label):
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.custom_minimum_size.x = maxf(label.custom_minimum_size.x, 32.0)
	for child in node.get_children():
		_enforce_horizontal_label_guardrails(child)


func _has_horizontal_ancestor(node: Node) -> bool:
	var parent := node.get_parent()
	while parent != null and parent != _overlay_root:
		if parent is HBoxContainer:
			return true
		parent = parent.get_parent()
	return false


## Open or refresh the overlay. Preloaded drug IDs seed the checker while the
## formulary and counseling views remain available for review.
func open_formulary(initial_query: String = "", preload_drug_ids: Array[String] = []) -> void:
	if not is_instance_valid(_overlay_root):
		return
	if not _is_open:
		_is_open = true
		_play_ui_sound("ui_open")
		_pause_state_before_open = get_tree().paused
		_mouse_mode_before_open = Input.mouse_mode
		if pause_tree_on_open:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_tree().paused = true
	_refresh_career_stats()
	_overlay_root.visible = true
	_set_tab(0)
	_search_field.text = initial_query.strip_edges()
	_search_query = _search_field.text.strip_edges()
	if not preload_drug_ids.is_empty():
		_regimen_ids.clear()
		for drug_id in preload_drug_ids:
			var normalized := drug_id.strip_edges().to_lower()
			if Database.get_drug_by_id(normalized).is_empty() or normalized in _regimen_ids:
				continue
			if _regimen_ids.size() >= MAX_REGIMEN_DRUGS:
				break
			_regimen_ids.append(normalized)
	_render_drug_list()
	_refresh_regimen()
	_render_interaction_results()
	call_deferred("_focus_search")


func close_formulary() -> void:
	if not _is_open:
		return
	_play_ui_sound("ui_close")
	_is_open = false
	_overlay_root.visible = false
	var focus_owner := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner) and _overlay_root.is_ancestor_of(focus_owner):
		focus_owner.release_focus()
	if pause_tree_on_open:
		get_tree().paused = _pause_state_before_open
		Input.mouse_mode = _mouse_mode_before_open
	formulary_closed.emit()


func is_open() -> bool:
	return _is_open
