class_name FormularyOverlay
extends CanvasLayer
## Self-contained two-mode formulary and pairwise interaction reference.
## The dataset and recommendations are educational examples, never a safety check.

signal formulary_closed()
signal current_shift_rx_requested()

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const Database := preload("res://scripts/data/formulary_database.gd")

const COL_CORAL := Color(0.96, 0.34, 0.29, 1.0)
const COL_AMBER := Color(0.96, 0.66, 0.25, 1.0)
const COL_PANEL_INK := Color(0.018, 0.032, 0.028, 0.94)
const CATEGORY_FILTERS := ["ALL", "ANTIBIOTICS", "CARDIOVASCULAR", "ANALGESICS", "ENDOCRINE"]
const MAX_REGIMEN_DRUGS := 4

## A standalone F6 run opens immediately; parent scenes can disable this and call
## open_formulary() after configuring their pause and preview policies.
@export var open_on_ready := true
## ShiftHUD sets this to pause the game tree while the modal is visible.
@export var pause_tree_on_open := false
## Standalone preview seeds a clearly fictional warfarin + ibuprofen comparison.
@export var demo_regimen_on_ready := true

var _overlay_root: Control
var _frame: PanelContainer
var _search_field: LineEdit
var _category_buttons: Dictionary = {}
var _drug_list: VBoxContainer
var _drug_rows: Dictionary = {}
var _monograph_content: VBoxContainer
var _monograph_scroll: ScrollContainer
var _monograph_mode: HBoxContainer
var _checker_mode: HBoxContainer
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
var _mode_index := 0
var _is_open := false
var _pause_state_before_open := false
var _mouse_mode_before_open := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	ensure_toggle_action()
	_all_drugs = Database.get_all_drugs()
	if not _all_drugs.is_empty():
		_selected_drug_id = str(_all_drugs[0].get("id", ""))
	if demo_regimen_on_ready:
		_regimen_ids = ["warfarin", "ibuprofen"]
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
	dimmer.color = Color(0.02, 0.04, 0.03, 0.82)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.add_child(dimmer)

	_frame = PanelContainer.new()
	_frame.name = "Frame"
	_frame.anchor_left = 0.06
	_frame.anchor_top = 0.06
	_frame.anchor_right = 0.94
	_frame.anchor_bottom = 0.94
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override("panel", _frame_style())
	_overlay_root.add_child(_frame)

	var frame_margin := MarginContainer.new()
	frame_margin.name = "FrameMargin"
	frame_margin.add_theme_constant_override("margin_left", 14)
	frame_margin.add_theme_constant_override("margin_right", 14)
	frame_margin.add_theme_constant_override("margin_top", 12)
	frame_margin.add_theme_constant_override("margin_bottom", 12)
	frame_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(frame_margin)

	var content := VBoxContainer.new()
	content.name = "Content"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	frame_margin.add_child(content)

	_build_header(content)
	content.add_child(_make_rule("HeaderRule"))
	_build_monograph_mode(content)
	_build_checker_mode(content)
	_build_keycap_bar(content)
	_render_drug_list()
	_populate_drug_picker("")
	_refresh_regimen()
	_render_interaction_results()


func _build_header(parent: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.name = "HeaderBar"
	header.custom_minimum_size.y = 60.0
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 12)
	parent.add_child(header)

	var title_stack := VBoxContainer.new()
	title_stack.name = "TitleBlock"
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	title_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_stack.add_theme_constant_override("separation", 3)
	header.add_child(title_stack)

	var database_tag := PanelContainer.new()
	database_tag.name = "DatabaseTag"
	database_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	database_tag.add_theme_stylebox_override("panel", _badge_style(ThemeFactory.COL_EMERALD))
	var tag_label := _make_label("TagLabel", "PPS DRUG DATABASE", 8,
		ThemeFactory.COL_EMERALD, true)
	database_tag.add_child(tag_label)
	title_stack.add_child(database_tag)

	var title := _make_label("Title", "CLINICAL FORMULARY & INTERACTION REFERENCE", 15,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_stack.add_child(title)

	var tab_row := HBoxContainer.new()
	tab_row.name = "ModeTabs"
	tab_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_row.add_theme_constant_override("separation", 5)
	header.add_child(tab_row)

	var monograph_tab := _make_mode_button("DrugMonographsTab", "DRUG MONOGRAPHS")
	monograph_tab.pressed.connect(_set_mode.bind(0))
	tab_row.add_child(monograph_tab)
	_mode_buttons.append(monograph_tab)
	var checker_tab := _make_mode_button("InteractionCheckerTab", "INTERACTION CHECKER")
	checker_tab.pressed.connect(_set_mode.bind(1))
	tab_row.add_child(checker_tab)
	_mode_buttons.append(checker_tab)

	_close_button = Button.new()
	_close_button.name = "CloseFormulary"
	_close_button.text = "[ESC] / [F] CLOSE"
	_close_button.tooltip_text = "Close the formulary and return to the previous screen."
	_close_button.custom_minimum_size = Vector2(142.0, 44.0)
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.add_theme_font_size_override("font_size", 9)
	_style_action_button(_close_button, ThemeFactory.COL_GOLD, false)
	_close_button.pressed.connect(close_formulary)
	header.add_child(_close_button)

	_refresh_mode_styles()


func _build_monograph_mode(parent: VBoxContainer) -> void:
	_monograph_mode = HBoxContainer.new()
	_monograph_mode.name = "DrugMonographs"
	_monograph_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_monograph_mode.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_monograph_mode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monograph_mode.add_theme_constant_override("separation", 10)
	parent.add_child(_monograph_mode)

	var index_panel := _make_pane("DrugIndexPane", false)
	index_panel.custom_minimum_size.x = 250.0
	index_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	index_panel.size_flags_stretch_ratio = 0.34
	_monograph_mode.add_child(index_panel)
	var index_body := _make_pane_body(index_panel, 10)
	index_body.add_theme_constant_override("separation", 8)

	var search_label := _make_label("SearchHeading", "SEARCH THE FORMULARY", 9,
		ThemeFactory.COL_TEXT_MUTED, true)
	index_body.add_child(search_label)
	_search_field = LineEdit.new()
	_search_field.name = "SearchField"
	_search_field.placeholder_text = "Search generic, brand, or therapeutic class..."
	_search_field.clear_button_enabled = true
	_search_field.custom_minimum_size.y = 44.0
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
	filters.add_theme_constant_override("v_separation", 5)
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
		pill.add_theme_font_size_override("font_size", 8)
		_style_filter_button(pill, category == _category_filter)
		pill.pressed.connect(_on_category_pressed.bind(str(category)))
		filters.add_child(pill)
		_category_buttons[str(category)] = pill

	var list_scroll := ScrollContainer.new()
	list_scroll.name = "DrugListScroll"
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.custom_minimum_size.y = 100.0
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	list_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	index_body.add_child(list_scroll)

	_drug_list = VBoxContainer.new()
	_drug_list.name = "DrugRows"
	_drug_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drug_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drug_list.add_theme_constant_override("separation", 6)
	list_scroll.add_child(_drug_list)

	var detail_panel := _make_pane("MonographPane", true)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 0.66
	_monograph_mode.add_child(detail_panel)
	var detail_body := _make_pane_body(detail_panel, 12)
	detail_body.add_theme_constant_override("separation", 8)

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
	_monograph_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monograph_content.add_theme_constant_override("separation", 8)
	_monograph_scroll.add_child(_monograph_content)

	_add_to_checker_button = Button.new()
	_add_to_checker_button.name = "AddToInteractionChecker"
	_add_to_checker_button.text = "ADD TO INTERACTION CHECKER  →"
	_add_to_checker_button.custom_minimum_size.y = 46.0
	_add_to_checker_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_to_checker_button.focus_mode = Control.FOCUS_ALL
	_add_to_checker_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_add_to_checker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_add_to_checker_button.add_theme_font_size_override("font_size", 10)
	_style_action_button(_add_to_checker_button, ThemeFactory.COL_EMERALD, true)
	_add_to_checker_button.pressed.connect(_add_selected_to_checker)
	detail_body.add_child(_add_to_checker_button)


func _build_checker_mode(parent: VBoxContainer) -> void:
	_checker_mode = HBoxContainer.new()
	_checker_mode.name = "InteractionChecker"
	_checker_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_checker_mode.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_checker_mode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_checker_mode.add_theme_constant_override("separation", 10)
	_checker_mode.visible = false
	parent.add_child(_checker_mode)

	var regimen_panel := _make_pane("RegimenPane", false)
	regimen_panel.custom_minimum_size.x = 250.0
	regimen_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	regimen_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	regimen_panel.size_flags_stretch_ratio = 0.34
	_checker_mode.add_child(regimen_panel)
	var regimen_body := _make_pane_body(regimen_panel, 10)
	regimen_body.add_theme_constant_override("separation", 7)
	regimen_body.add_child(_make_label("RegimenTitle", "ACTIVE REGIMEN", 15,
		ThemeFactory.COL_TEXT_PRIMARY, true))
	var regimen_help := _make_label("RegimenHelp", "Add 2–4 medicines to compare their listed pair interactions.",
		9, ThemeFactory.COL_TEXT_MUTED)
	regimen_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	regimen_body.add_child(regimen_help)

	_quick_search = LineEdit.new()
	_quick_search.name = "QuickAddSearch"
	_quick_search.placeholder_text = "Search medicines to add..."
	_quick_search.clear_button_enabled = true
	_quick_search.custom_minimum_size.y = 44.0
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
	_add_picker_button.custom_minimum_size = Vector2(70.0, 44.0)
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
	load_rx.add_theme_font_size_override("font_size", 9)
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
	clear_regimen.add_theme_font_size_override("font_size", 9)
	_style_action_button(clear_regimen, ThemeFactory.COL_TEXT_MUTED, false)
	clear_regimen.pressed.connect(_on_clear_regimen_pressed)
	regimen_body.add_child(clear_regimen)

	_checker_status = _make_label("CheckerStatus", "", 9, ThemeFactory.COL_GOLD)
	_checker_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	regimen_body.add_child(_checker_status)

	var regimen_scroll := ScrollContainer.new()
	regimen_scroll.name = "RegimenScroll"
	regimen_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	regimen_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	regimen_scroll.custom_minimum_size.y = 70.0
	regimen_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	regimen_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	regimen_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	regimen_body.add_child(regimen_scroll)
	_regimen_list = VBoxContainer.new()
	_regimen_list.name = "RegimenDrugs"
	_regimen_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_regimen_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_regimen_list.add_theme_constant_override("separation", 6)
	regimen_scroll.add_child(_regimen_list)

	var results_panel := _make_pane("InteractionResultsPane", true)
	results_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	results_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	results_panel.size_flags_stretch_ratio = 0.66
	_checker_mode.add_child(results_panel)
	var results_body := _make_pane_body(results_panel, 12)
	results_body.add_theme_constant_override("separation", 8)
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
	_results_content.add_theme_constant_override("separation", 10)
	results_scroll.add_child(_results_content)


func _build_keycap_bar(parent: VBoxContainer) -> void:
	var bar := PanelContainer.new()
	bar.name = "KeycapBar"
	bar.custom_minimum_size.y = 42.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", _keybar_style())
	parent.add_child(bar)
	var row := HBoxContainer.new()
	row.name = "KeycapPrompts"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 20)
	bar.add_child(row)
	row.add_child(_make_key_prompt("TYPE", "Search"))
	row.add_child(_make_key_prompt("↑  ↓", "Select Drug"))
	row.add_child(_make_key_prompt("Q / E", "Switch Mode"))
	row.add_child(_make_key_prompt("F / ESC", "Close Formulary"))


func _make_mode_button(node_name: String, label_text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label_text
	button.custom_minimum_size = Vector2(152.0, 44.0)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 8)
	_style_tab_button(button, false)
	return button


func _make_pane(node_name: String, accent_top: bool) -> PanelContainer:
	var pane := PanelContainer.new()
	pane.name = node_name
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.add_theme_stylebox_override("panel", _pane_style(accent_top))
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
	if _filtered_drugs.is_empty():
		_selected_drug_id = ""
		var no_results := _make_label("NoDrugResults", "No matching medicines. Try another term or category.",
			10, ThemeFactory.COL_TEXT_MUTED)
		no_results.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_drug_list.add_child(no_results)
		_render_monograph()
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
		row.custom_minimum_size.y = 76.0
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.focus_mode = Control.FOCUS_ALL
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.add_theme_font_size_override("font_size", 9)
		_style_drug_row(row, drug_id == _selected_drug_id)
		row.pressed.connect(_on_drug_row_pressed.bind(drug_id))
		_drug_list.add_child(row)

		var details := VBoxContainer.new()
		details.name = "DrugRowContent"
		details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		details.offset_left = 10.0
		details.offset_right = -10.0
		details.offset_top = 5.0
		details.offset_bottom = -5.0
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.add_theme_constant_override("separation", 2)
		row.add_child(details)
		var title := _make_label("GenericName", str(drug.get("generic_name", "")), 11,
			ThemeFactory.COL_TEXT_PRIMARY, true)
		title.clip_text = true
		details.add_child(title)
		var class_badge := _make_badge(str(drug.get("drug_class", "")), ThemeFactory.COL_EMERALD)
		class_badge.name = "DrugClassBadge"
		details.add_child(class_badge)
		var forms := drug.get("dosage_forms", []) as Array
		var form_text := _join_values(_first_values(forms, 3), " · ")
		var strengths := _make_label("AvailableStrengths", form_text, 8,
			ThemeFactory.COL_TEXT_MUTED)
		strengths.clip_text = true
		details.add_child(strengths)
		_drug_rows[drug_id] = row

	_render_monograph()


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


func _render_monograph() -> void:
	if not is_instance_valid(_monograph_content):
		return
	_clear_children(_monograph_content)
	var drug := Database.get_drug_by_id(_selected_drug_id)
	if drug.is_empty():
		var empty := _make_label("MonographEmpty", "Select a medicine from the formulary list.",
			12, ThemeFactory.COL_TEXT_MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_monograph_content.add_child(empty)
		_add_to_checker_button.disabled = true
		return

	_add_to_checker_button.disabled = false
	var title := _make_label("GenericName", str(drug.get("generic_name", "")), 23,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_monograph_content.add_child(title)
	var brands: Array = drug.get("brand_names", []) as Array
	var brand_label := _make_label("BrandNames", "BRANDS  ·  " + _join_values(brands, ", "), 10,
		ThemeFactory.COL_TEXT_MUTED)
	brand_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_monograph_content.add_child(brand_label)
	_monograph_content.add_child(_make_badge(str(drug.get("drug_class", "")), ThemeFactory.COL_EMERALD))
	_monograph_content.add_child(_make_section_heading("DOSE & AVAILABLE FORMS"))

	var dosing_grid := GridContainer.new()
	dosing_grid.name = "DosingGrid"
	dosing_grid.columns = 2
	dosing_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dosing_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dosing_grid.add_theme_constant_override("h_separation", 8)
	dosing_grid.add_theme_constant_override("v_separation", 8)
	_monograph_content.add_child(dosing_grid)
	dosing_grid.add_child(_make_info_card("STANDARD ADULT DOSE",
		str(drug.get("standard_adult_dose", "Not listed.")), ThemeFactory.COL_EMERALD))
	dosing_grid.add_child(_make_info_card("MAXIMUM DAILY DOSE",
		str(drug.get("max_daily_dose", "Not listed.")), ThemeFactory.COL_GOLD))
	var forms: Array = drug.get("dosage_forms", []) as Array
	dosing_grid.add_child(_make_info_card("AVAILABLE FORMS", _join_values(forms, " · "),
		ThemeFactory.COL_TEXT_MUTED))

	_monograph_content.add_child(_make_bullet_callout("Contraindications & Allergies",
		"CONTRAINDICATIONS & ALLERGIES", drug.get("contraindications", []) as Array, COL_CORAL))
	_monograph_content.add_child(_make_bullet_callout("CommonSideEffects",
		"COMMON SIDE EFFECTS", drug.get("common_side_effects", []) as Array, COL_AMBER))
	_monograph_content.add_child(_make_interaction_callout(_selected_drug_id))
	_monograph_content.add_child(_make_bullet_callout("Patient Counseling Points",
		"PATIENT COUNSELING POINTS", drug.get("counseling_points", []) as Array,
		ThemeFactory.COL_EMERALD))
	var notice := _make_label("ClinicalUseNotice",
		"EDUCATIONAL REFERENCE ONLY · Verify patient-specific factors, current product information, and local protocols.",
		9, ThemeFactory.COL_TEXT_MUTED)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_monograph_content.add_child(notice)


func _make_bullet_callout(node_name: String, heading: String, items: Array, accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _callout_style(accent))
	var content := VBoxContainer.new()
	content.name = "CalloutContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 4)
	panel.add_child(content)
	content.add_child(_make_label("Heading", heading, 9, accent, true))
	if items.is_empty():
		content.add_child(_make_wrapped_label("NoItems", "No entry is listed in this training reference.", 10,
			ThemeFactory.COL_TEXT_MUTED))
	else:
		for index in items.size():
			var bullet := _make_wrapped_label("Item%02d" % (index + 1), "•  " + str(items[index]),
				10, ThemeFactory.COL_TEXT_PRIMARY)
			content.add_child(bullet)
	return panel


func _make_interaction_callout(drug_id: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "KnownDrugInteractions"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _callout_style(COL_AMBER))
	var content := VBoxContainer.new()
	content.name = "InteractionContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	panel.add_child(content)
	content.add_child(_make_label("Heading", "KNOWN DRUG INTERACTIONS", 9, COL_AMBER, true))
	var known: Array[Dictionary] = _known_interactions(drug_id)
	if known.is_empty():
		content.add_child(_make_wrapped_label("NoKnownInteractions",
			"No direct pair interaction is recorded for this medicine in the training dataset.",
			10, ThemeFactory.COL_TEXT_MUTED))
	else:
		for interaction in known:
			var row := HBoxContainer.new()
			row.name = "Interaction_" + str(interaction.get("other_id", "unknown"))
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_theme_constant_override("separation", 8)
			content.add_child(row)
			row.add_child(_make_badge(str(interaction.get("severity", "NONE")),
				_severity_color(str(interaction.get("severity", "NONE")))))
			var text := _make_wrapped_label("Summary",
				"%s — %s" % [str(interaction.get("other_name", "Medicine")),
				str(interaction.get("summary", ""))], 10, ThemeFactory.COL_TEXT_PRIMARY)
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(text)
	return panel


func _known_interactions(drug_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for other in Database.get_all_drugs():
		var other_id := str(other.get("id", ""))
		if other_id == drug_id:
			continue
		var pair := Database.check_pair_interaction(drug_id, other_id)
		if str(pair.get("severity", "NONE")) == "NONE":
			continue
		pair["other_id"] = other_id
		pair["other_name"] = str(other.get("generic_name", other_id))
		result.append(pair)
	return result


func _make_info_card(heading: String, detail: String, accent: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = heading.to_pascal_case().replace(" ", "")
	card.custom_minimum_size = Vector2(120.0, 80.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _info_card_style(accent))
	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 4)
	card.add_child(body)
	body.add_child(_make_label("Heading", heading, 8, accent, true))
	body.add_child(_make_wrapped_label("Detail", detail, 10, ThemeFactory.COL_TEXT_PRIMARY))
	return card


func _make_section_heading(text_value: String) -> Label:
	return _make_label("SectionHeading", text_value, 9, ThemeFactory.COL_EMERALD, true)


func _set_mode(index: int) -> void:
	var next_mode := clampi(index, 0, 1)
	if next_mode != _mode_index:
		_play_ui_sound("ui_tab")
	_mode_index = next_mode
	if is_instance_valid(_monograph_mode):
		_monograph_mode.visible = _mode_index == 0
	if is_instance_valid(_checker_mode):
		_checker_mode.visible = _mode_index == 1
	_refresh_mode_styles()
	if _mode_index == 1:
		_render_interaction_results()


func _refresh_mode_styles() -> void:
	for index in _mode_buttons.size():
		_style_tab_button(_mode_buttons[index], index == _mode_index)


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


func _add_selected_to_checker() -> void:
	if not _selected_drug_id.is_empty():
		_add_regimen_drug(_selected_drug_id)
	_set_mode(1)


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
			"No medicines added yet. Select a medicine above or load the current shift prescription.",
			10, ThemeFactory.COL_TEXT_MUTED)
		_regimen_list.add_child(empty)
	if is_instance_valid(_add_picker_button):
		_add_picker_button.disabled = _picker_drug_id.is_empty() \
			or _regimen_ids.size() >= MAX_REGIMEN_DRUGS
	if is_instance_valid(_drug_picker) and _drug_picker.item_count > 0:
		_add_picker_button.disabled = _picker_drug_id.is_empty() \
			or _regimen_ids.size() >= MAX_REGIMEN_DRUGS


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


## Parent gameplay scenes call this from current_shift_rx_requested. Unknown items
## are ignored; the checker remains limited to four distinct formulary medicines.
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
	_set_mode(1)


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
	_results_content.add_child(_make_label("MatrixHeading", "INTERACTION MATRIX", 15,
		ThemeFactory.COL_TEXT_PRIMARY, true))
	if _regimen_ids.size() < 2:
		var prompt := _make_status_panel("CheckerEmptyState",
			"ADD AT LEAST TWO MEDICINES",
			"Interaction results appear as soon as a second medicine is added.",
			ThemeFactory.COL_GOLD)
		_results_content.add_child(prompt)
		_results_content.add_child(_make_wrapped_label("ReferenceCaution",
			"A database result cannot replace patient-specific review, current product information, or local clinical guidance.",
			9, ThemeFactory.COL_TEXT_MUTED))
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
				var display_severity := "NONE DETECTED" if severity == "NONE" else severity
				matrix.add_child(_make_matrix_cell(display_severity, _severity_color(severity), false))

	var pair_count := _regimen_ids.size() * (_regimen_ids.size() - 1) / 2
	_results_content.add_child(_make_label("AlertFeedHeading",
		"INTERACTION ALERT FEED  ·  %d PAIR(S)" % pair_count, 11,
		ThemeFactory.COL_EMERALD, true))
	for i in range(_regimen_ids.size()):
		for j in range(i + 1, _regimen_ids.size()):
			var interaction := Database.check_pair_interaction(_regimen_ids[i], _regimen_ids[j])
			_results_content.add_child(_make_interaction_alert(
				_regimen_ids[i], _regimen_ids[j], interaction))
	_results_content.add_child(_make_wrapped_label("CheckerDisclaimer",
		"Training reference only. NONE DETECTED means no direct pair record is present here; it does not establish that a regimen is safe.",
		9, ThemeFactory.COL_TEXT_MUTED))


func _make_interaction_alert(drug_a_id: String, drug_b_id: String, interaction: Dictionary) -> PanelContainer:
	var severity := str(interaction.get("severity", "NONE"))
	var display_severity := "NONE DETECTED" if severity == "NONE" else severity
	var accent := _severity_color(severity)
	var panel := PanelContainer.new()
	panel.name = "Alert_%s_%s" % [drug_a_id, drug_b_id]
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _callout_style(accent))
	var content := VBoxContainer.new()
	content.name = "AlertContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	panel.add_child(content)
	var header := HBoxContainer.new()
	header.name = "AlertHeading"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 8)
	content.add_child(header)
	header.add_child(_make_badge(display_severity, accent))
	var name_a := str(Database.get_drug_by_id(drug_a_id).get("generic_name", drug_a_id))
	var name_b := str(Database.get_drug_by_id(drug_b_id).get("generic_name", drug_b_id))
	var pair_label := _make_wrapped_label("MedicinePair", "%s  +  %s" % [name_a, name_b],
		10, ThemeFactory.COL_TEXT_PRIMARY, true)
	pair_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(pair_label)
	content.add_child(_make_wrapped_label("MechanismSummary",
		str(interaction.get("summary", "No interaction summary is available.")),
		10, ThemeFactory.COL_TEXT_PRIMARY))
	content.add_child(_make_wrapped_label("ClinicalRecommendation",
		"MANAGEMENT  ·  " + str(interaction.get("recommendation", "Review current clinical guidance.")),
		9, ThemeFactory.COL_TEXT_MUTED))
	return panel


func _make_matrix_cell(text_value: String, color: Color, heading: bool) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.custom_minimum_size = Vector2(78.0, 46.0)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_theme_stylebox_override("panel", _matrix_cell_style(color, heading))
	var label := _make_wrapped_label("CellValue", text_value, 8 if not heading else 8,
		color, heading)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cell.add_child(label)
	return cell


func _make_status_panel(node_name: String, title_text: String, detail: String, accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _callout_style(accent))
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 6)
	panel.add_child(content)
	content.add_child(_make_label("Title", title_text, 11, accent, true))
	content.add_child(_make_wrapped_label("Detail", detail, 10, ThemeFactory.COL_TEXT_PRIMARY))
	return panel


func _make_key_prompt(key_text: String, action_text: String) -> HBoxContainer:
	var prompt := HBoxContainer.new()
	prompt.name = "Prompt_" + key_text.replace(" ", "").replace("/", "")
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_theme_constant_override("separation", 6)
	var keycap := PanelContainer.new()
	keycap.name = "Keycap"
	keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keycap.add_theme_stylebox_override("panel", ThemeFactory.create_keycap_style())
	var key_label := _make_label("Key", key_text, 8, ThemeFactory.COL_TEXT_PRIMARY, true)
	keycap.add_child(key_label)
	prompt.add_child(keycap)
	var action := _make_label("Action", action_text, 9, ThemeFactory.COL_TEXT_MUTED)
	action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_child(action)
	return prompt


func _make_badge(text_value: String, accent: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.add_theme_stylebox_override("panel", _badge_style(accent))
	var label := _make_label("BadgeLabel", text_value.to_upper(), 8, accent, true)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	badge.add_child(label)
	return badge


func _make_label(node_name: String, value: String, size: int, color: Color,
		bold: bool = false) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.44))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	if bold:
		label.add_theme_constant_override("outline_size", 1)
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.28))
	return label


func _make_wrapped_label(node_name: String, value: String, size: int, color: Color,
		bold: bool = false) -> Label:
	var label := _make_label(node_name, value, size, color, bold)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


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


func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.free()


func _frame_style() -> StyleBoxFlat:
	var style := ThemeFactory.create_glass_panel(14, true)
	style.bg_color = Color(0.035, 0.065, 0.055, 0.97)
	style.border_color = Color(ThemeFactory.COL_EMERALD.r,
		ThemeFactory.COL_EMERALD.g, ThemeFactory.COL_EMERALD.b, 0.62)
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0.0, 6.0)
	return style


func _pane_style(accent_top: bool) -> StyleBoxFlat:
	var style := ThemeFactory.create_glass_panel(9, accent_top)
	style.bg_color = Color(0.045, 0.075, 0.065, 0.82)
	style.border_color = Color(ThemeFactory.COL_TEXT_PRIMARY.r,
		ThemeFactory.COL_TEXT_PRIMARY.g, ThemeFactory.COL_TEXT_PRIMARY.b, 0.12)
	style.shadow_size = 0
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _input_style(focused: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COL_PANEL_INK
	style.border_color = ThemeFactory.COL_EMERALD if focused \
		else Color(ThemeFactory.COL_TEXT_PRIMARY.r, ThemeFactory.COL_TEXT_PRIMARY.g,
			ThemeFactory.COL_TEXT_PRIMARY.b, 0.22)
	style.set_border_width_all(1 if not focused else 2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


func _badge_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.12)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.42)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	return style


func _info_card_style(accent: Color) -> StyleBoxFlat:
	var style := ThemeFactory.create_glass_panel(7, false)
	style.bg_color = Color(0.02, 0.04, 0.035, 0.66)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.34)
	style.border_width_left = 3
	style.shadow_size = 0
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _callout_style(accent: Color) -> StyleBoxFlat:
	var style := ThemeFactory.create_glass_panel(8, false)
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.055)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.48)
	style.set_border_width_all(1)
	style.border_width_left = 4
	style.shadow_size = 0
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _matrix_cell_style(accent: Color, heading: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.09 if not heading else 0.13)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.34)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _regimen_row_style() -> StyleBoxFlat:
	var style := ThemeFactory.create_glass_panel(7, false)
	style.bg_color = Color(ThemeFactory.COL_BG_GLASS.r, ThemeFactory.COL_BG_GLASS.g,
		ThemeFactory.COL_BG_GLASS.b, 0.82)
	style.border_color = Color(ThemeFactory.COL_EMERALD.r, ThemeFactory.COL_EMERALD.g,
		ThemeFactory.COL_EMERALD.b, 0.34)
	style.shadow_size = 0
	style.content_margin_left = 7.0
	style.content_margin_right = 7.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style


func _keybar_style() -> StyleBoxFlat:
	var style := ThemeFactory.create_glass_panel(7, false)
	style.bg_color = Color(0.025, 0.045, 0.04, 0.88)
	style.border_color = Color(ThemeFactory.COL_TEXT_PRIMARY.r,
		ThemeFactory.COL_TEXT_PRIMARY.g, ThemeFactory.COL_TEXT_PRIMARY.b, 0.14)
	style.set_border_width_all(1)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	style.shadow_size = 0
	return style


func _make_rule(node_name: String) -> ColorRect:
	var rule := ColorRect.new()
	rule.name = node_name
	rule.custom_minimum_size.y = 1.0
	rule.color = Color(ThemeFactory.COL_EMERALD.r, ThemeFactory.COL_EMERALD.g,
		ThemeFactory.COL_EMERALD.b, 0.42)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _severity_color(severity: String) -> Color:
	match severity.to_upper():
		"MAJOR":
			return COL_CORAL
		"MODERATE":
			return ThemeFactory.COL_GOLD
		"MINOR":
			return ThemeFactory.COL_EMERALD
		_:
			return ThemeFactory.COL_TEXT_MUTED


func _style_tab_button(button: Button, active: bool) -> void:
	button.add_theme_stylebox_override("normal", ThemeFactory.create_tab_style(active))
	button.add_theme_stylebox_override("hover", ThemeFactory.create_tab_style(true))
	button.add_theme_stylebox_override("pressed", ThemeFactory.create_tab_style(true))
	button.add_theme_stylebox_override("focus", ThemeFactory.create_tab_style(true))
	button.add_theme_stylebox_override("disabled", ThemeFactory.create_tab_style(false))
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED if not active else ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)


func _style_filter_button(button: Button, active: bool) -> void:
	button.add_theme_stylebox_override("normal", ThemeFactory.create_tab_style(active))
	button.add_theme_stylebox_override("hover", ThemeFactory.create_tab_style(true))
	button.add_theme_stylebox_override("pressed", ThemeFactory.create_tab_style(true))
	button.add_theme_stylebox_override("focus", ThemeFactory.create_tab_style(true))
	button.add_theme_stylebox_override("disabled", ThemeFactory.create_tab_style(false))
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY if active else ThemeFactory.COL_TEXT_MUTED)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)


func _style_drug_row(button: Button, selected: bool) -> void:
	var normal := ThemeFactory.create_nav_button_style(selected)
	var resting := ThemeFactory.create_nav_button_style(false)
	var active := ThemeFactory.create_nav_button_style(true)
	button.add_theme_stylebox_override("normal", active if selected else resting)
	button.add_theme_stylebox_override("hover", active)
	button.add_theme_stylebox_override("pressed", active)
	button.add_theme_stylebox_override("focus", active)
	button.add_theme_stylebox_override("disabled", resting)
	button.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", ThemeFactory.COL_TEXT_PRIMARY)
	if selected:
		normal.border_color = ThemeFactory.COL_GOLD
		normal.border_width_left = 4
		button.add_theme_stylebox_override("normal", normal)


func _style_action_button(button: Button, accent: Color, primary: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(accent.r, accent.g, accent.b, 0.18 if primary else 0.045)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.68)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 8.0
	normal.content_margin_right = 8.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(accent.r, accent.g, accent.b, 0.29 if primary else 0.14)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(accent.r, accent.g, accent.b, 0.40 if primary else 0.22)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = ThemeFactory.COL_TEXT_PRIMARY
	focus.set_border_width_all(2)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.12, 0.16, 0.14, 0.76)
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
	if key == KEY_UP and _mode_index == 0:
		_move_selected_drug(-1)
		get_viewport().set_input_as_handled()
		return
	if key == KEY_DOWN and _mode_index == 0:
		_move_selected_drug(1)
		get_viewport().set_input_as_handled()
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit:
		return
	if key == KEY_Q:
		_set_mode(0)
		get_viewport().set_input_as_handled()
	elif key == KEY_E:
		_set_mode(1)
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	_handle_key_input(event)


func _unhandled_key_input(event: InputEvent) -> void:
	_handle_key_input(event)


func _on_viewport_size_changed() -> void:
	if not is_instance_valid(_frame):
		return
	# Anchors keep the frame near 88% of the viewport; this deferred pass lets
	# ScrollContainers recalculate their clipped regions after a resize.
	call_deferred("_refresh_scroll_layout")


func _refresh_scroll_layout() -> void:
	if is_instance_valid(_monograph_scroll):
		_monograph_scroll.queue_sort()
	if is_instance_valid(_drug_list):
		_drug_list.queue_sort()


func _focus_search() -> void:
	if not _is_open or not is_instance_valid(_search_field):
		return
	_search_field.grab_focus()
	_search_field.caret_column = _search_field.text.length()


func _play_ui_sound(cue_id: String, pitch_variance: float = 0.0) -> void:
	var audio_manager := get_node_or_null("/root/PharmacyAudio")
	if audio_manager != null and audio_manager.has_method("play_ui"):
		audio_manager.call("play_ui", cue_id, pitch_variance)


## Open or refresh the overlay. Preloaded drug IDs seed the checker while the
## monograph mode remains available for review.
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
	_overlay_root.visible = true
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
