class_name PrescriptionCard
extends PanelContainer
## Glassmorphic prescription-verification clipboard. Presentation and checklist
## state only; a gameplay/station owner decides what a submitted result means.

signal dispense_requested(rx_id: String, checklist_state: Dictionary)
signal issue_flag_requested(rx_id: String)
signal verification_changed(checklist_state: Dictionary)
signal close_requested()

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const COL_CORAL := Color(0.96, 0.34, 0.29, 1.0)
const COL_AMBER := Color(0.96, 0.67, 0.25, 1.0)

const CHECKS := {
	"patient_allergy_check": "Patient & allergy check",
	"drug_strength_match": "Drug & strength match",
	"dosage_interaction_safe": "Dosage & interaction check",
}
const CHECK_HINTS := {
	"patient_allergy_check": "Confirm the patient identity and review recorded allergy information.",
	"drug_strength_match": "Compare the ordered medicine and strength with the selected stock.",
	"dosage_interaction_safe": (
		"Review the directions, dose and any available "
		+ "interaction information."
	),
}

var _rx_id := ""
var _has_prescription := false
var _details_grid: GridContainer
var _rx_label: Label
var _priority_label: Label
var _close_button: Button
var _patient_name_label: Label
var _patient_meta_label: Label
var _allergy_label: Label
var _drug_label: Label
var _form_label: Label
var _quantity_label: Label
var _sig_label: Label
var _check_boxes: Dictionary = {}
var _dispense_button: Button
var _issue_button: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(320.0, 0.0)
	add_theme_stylebox_override("panel", ThemeFactory.create_glass_panel(12, true))
	_build_card()
	clear_prescription()


func _build_card() -> void:
	var layout := VBoxContainer.new()
	layout.name = "CardLayout"
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation", 8)
	add_child(layout)

	var header := HBoxContainer.new()
	header.name = "RxHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 8)
	layout.add_child(header)

	var title_copy := VBoxContainer.new()
	title_copy.name = "ReviewTitleCopy"
	title_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_copy.add_theme_constant_override("separation", 1)
	header.add_child(title_copy)
	var review_title := _make_label("ReviewTitle", "PRESCRIPTION REVIEW", 18,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	title_copy.add_child(review_title)
	_rx_label = _make_label("RxNumber", "RX —", 12, ThemeFactory.COL_TEXT_MUTED, true)
	title_copy.add_child(_rx_label)

	var priority_pill := PanelContainer.new()
	priority_pill.name = "PriorityPill"
	priority_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	priority_pill.custom_minimum_size = Vector2(92.0, 34.0)
	priority_pill.add_theme_stylebox_override("panel", _pill_style(ThemeFactory.COL_GOLD))
	_priority_label = _make_label("PriorityTag", "NOT RECORDED", 9, ThemeFactory.COL_GOLD, true)
	_priority_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_priority_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	priority_pill.add_child(_priority_label)
	header.add_child(priority_pill)

	_close_button = Button.new()
	_close_button.name = "CloseReview"
	_close_button.text = "CLOSE"
	_close_button.tooltip_text = "Close prescription review. Escape also closes this panel."
	_close_button.custom_minimum_size = Vector2(78.0, 44.0)
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.add_theme_font_size_override("font_size", 10)
	_style_action_button(_close_button, false)
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(_close_button)

	var subhead := _make_label("ClipboardSubtitle", "CLINICAL VERIFICATION", 11,
		ThemeFactory.COL_TEXT_MUTED, true)
	layout.add_child(subhead)
	layout.add_child(_make_rule())

	var scroll := ScrollContainer.new()
	scroll.name = "DetailsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	layout.add_child(scroll)

	_details_grid = GridContainer.new()
	_details_grid.name = "Details"
	_details_grid.columns = 2
	_details_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details_grid.add_theme_constant_override("h_separation", 10)
	_details_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_details_grid)
	_details_grid.resized.connect(_layout_details_grid)

	var order_column := VBoxContainer.new()
	order_column.name = "OrderColumn"
	order_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_column.add_theme_constant_override("separation", 8)
	_details_grid.add_child(order_column)
	var checks_column := VBoxContainer.new()
	checks_column.name = "ChecksColumn"
	checks_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	checks_column.add_theme_constant_override("separation", 8)
	_details_grid.add_child(checks_column)

	_build_patient_section(order_column)
	_build_medication_section(order_column)
	_build_checklist_section(checks_column)

	layout.add_child(_make_rule())
	var note := _make_label("TrainingNotice", "TRAINING ONLY  ·  Fictional patient and prescription",
		11, ThemeFactory.COL_TEXT_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(note)

	var actions := HBoxContainer.new()
	actions.name = "ActionRow"
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_theme_constant_override("separation", 8)
	layout.add_child(actions)

	_issue_button = Button.new()
	_issue_button.name = "FlagIssue"
	_issue_button.text = "FLAG ISSUE"
	_issue_button.tooltip_text = "Flag a clinical or prescription issue for review."
	_issue_button.custom_minimum_size = Vector2(112.0, 46.0)
	_issue_button.focus_mode = Control.FOCUS_ALL
	_issue_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_issue_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_issue_button.add_theme_font_size_override("font_size", 10)
	_style_action_button(_issue_button, false)
	_issue_button.pressed.connect(_on_flag_issue_pressed)
	actions.add_child(_issue_button)

	_dispense_button = Button.new()
	_dispense_button.name = "DispenseAndSign"
	_dispense_button.text = "DISPENSE & SIGN"
	_dispense_button.tooltip_text = "Available after all three verification checks are complete."
	_dispense_button.custom_minimum_size = Vector2(0.0, 46.0)
	_dispense_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dispense_button.focus_mode = Control.FOCUS_ALL
	_dispense_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_dispense_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_dispense_button.add_theme_font_size_override("font_size", 10)
	_style_action_button(_dispense_button, true)
	_dispense_button.pressed.connect(_on_dispense_pressed)
	actions.add_child(_dispense_button)
	_wire_focus_order()


func _build_patient_section(parent: VBoxContainer) -> void:
	var section := _make_section("PatientSection", "PATIENT & SAFETY")
	parent.add_child(section)
	var content := section.get_node("Content") as VBoxContainer

	_patient_name_label = _make_label("PatientName", "Not recorded", 15,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	content.add_child(_patient_name_label)

	_patient_meta_label = _make_label("PatientMeta", "Demographics not recorded", 12,
		ThemeFactory.COL_TEXT_MUTED)
	content.add_child(_patient_meta_label)

	var allergy_panel := PanelContainer.new()
	allergy_panel.name = "AllergyAlert"
	allergy_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	allergy_panel.add_theme_stylebox_override("panel", _allergy_style("unknown"))
	content.add_child(allergy_panel)
	var allergy_content := VBoxContainer.new()
	allergy_content.name = "AllergyContent"
	allergy_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	allergy_content.add_theme_constant_override("separation", 2)
	allergy_panel.add_child(allergy_content)
	allergy_content.add_child(_make_label("AllergyTitle", "ALLERGIES", 10, COL_AMBER, true))
	_allergy_label = _make_label("AllergyValue", "Not recorded", 13, COL_AMBER, true)
	_allergy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	allergy_content.add_child(_allergy_label)


func _build_medication_section(parent: VBoxContainer) -> void:
	var section := _make_section("MedicationSection", "MEDICATION ORDER")
	section.add_theme_stylebox_override("panel", _prescription_sheet_style())
	parent.add_child(section)
	var content := section.get_node("Content") as VBoxContainer
	var heading := content.get_node("SectionTitle") as Label
	heading.add_theme_color_override("font_color", ThemeFactory.COL_EMERALD_DARK)
	heading.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))

	_drug_label = _make_label("DrugAndStrength", "Medicine not stated", 15,
		ThemeFactory.COL_INK, true)
	_drug_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	_drug_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_drug_label)

	_form_label = _make_label("DosageForm", "FORM NOT STATED  ·  ROUTE NOT STATED", 12,
		ThemeFactory.COL_EMERALD_DARK, true)
	_form_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	_form_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_form_label)
	_quantity_label = _make_label("Quantity", "QUANTITY  Not stated", 12,
		Color(0.22, 0.29, 0.25, 1.0))
	_quantity_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	_quantity_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_quantity_label)

	var sig_panel := PanelContainer.new()
	sig_panel.name = "SigPanel"
	sig_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_panel.add_theme_stylebox_override("panel", _inset_style())
	content.add_child(sig_panel)
	_sig_label = _make_label("SigInstructions", "Directions not stated", 13,
		ThemeFactory.COL_INK)
	_sig_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	_sig_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sig_panel.add_child(_sig_label)


func _build_checklist_section(parent: VBoxContainer) -> void:
	var section := _make_section("ChecklistSection", "VERIFICATION CHECKLIST")
	parent.add_child(section)
	var content := section.get_node("Content") as VBoxContainer
	var explanation := _make_label(
		"VerificationExplanation",
		"These controls record your checks. The station still validates the active "
			+ "order and stock before accepting a dispense.",
		12, ThemeFactory.COL_TEXT_MUTED)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(explanation)
	for check_id in CHECKS:
		var check := CheckBox.new()
		check.name = str(check_id)
		check.text = str(CHECKS[check_id])
		check.tooltip_text = str(CHECK_HINTS[check_id])
		check.custom_minimum_size = Vector2(0.0, 48.0)
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		check.focus_mode = Control.FOCUS_ALL
		check.mouse_filter = Control.MOUSE_FILTER_STOP
		check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		check.add_theme_font_size_override("font_size", 13)
		check.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
		check.add_theme_color_override("font_hover_color", ThemeFactory.COL_EMERALD)
		var focus_style := StyleBoxFlat.new()
		focus_style.bg_color = Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g,
			ThemeFactory.COL_GOLD.b, 0.08)
		focus_style.border_color = ThemeFactory.COL_GOLD
		focus_style.set_border_width_all(2)
		focus_style.set_corner_radius_all(5)
		check.add_theme_stylebox_override("focus", focus_style)
		check.toggled.connect(_on_checklist_toggled)
		content.add_child(check)
		_check_boxes[str(check_id)] = check


func _make_section(node_name: String, heading: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _section_style())
	var content := VBoxContainer.new()
	content.name = "Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 4)
	panel.add_child(content)
	var title := _make_label("SectionTitle", heading, 11, ThemeFactory.COL_EMERALD, true)
	content.add_child(title)
	return panel


func _make_label(node_name: String, text_value: String, font_size: int,
		color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.54))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	if bold:
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.32))
		label.add_theme_constant_override("outline_size", 1)
	return label


func _make_rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.name = "Divider"
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.color = Color(ThemeFactory.COL_EMERALD.r, ThemeFactory.COL_EMERALD.g,
		ThemeFactory.COL_EMERALD.b, 0.42)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _pill_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.r, color.g, color.b, 0.12)
	style.border_color = Color(color.r, color.g, color.b, 0.52)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


func _section_style() -> StyleBoxFlat:
	var style := ThemeFactory.create_glass_panel(8, false)
	style.bg_color = Color(ThemeFactory.COL_BG_GLASS.r, ThemeFactory.COL_BG_GLASS.g,
		ThemeFactory.COL_BG_GLASS.b, 0.66)
	style.border_color = Color(ThemeFactory.COL_BORDER_SUBTLE.r,
		ThemeFactory.COL_BORDER_SUBTLE.g, ThemeFactory.COL_BORDER_SUBTLE.b, 0.72)
	style.set_border_width_all(1)
	style.shadow_size = 0
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


func _prescription_sheet_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.94, 0.95, 0.92, 0.98)
	style.border_color = Color(ThemeFactory.COL_EMERALD_DARK.r,
		ThemeFactory.COL_EMERALD_DARK.g, ThemeFactory.COL_EMERALD_DARK.b, 0.52)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0.0, 0.02, 0.01, 0.16)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0.0, 2.0)
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


func _inset_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.89, 0.92, 0.89, 1.0)
	style.border_color = Color(ThemeFactory.COL_EMERALD_DARK.r,
		ThemeFactory.COL_EMERALD_DARK.g, ThemeFactory.COL_EMERALD_DARK.b, 0.22)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


func _allergy_style(state: String) -> StyleBoxFlat:
	var accent := COL_CORAL
	match state:
		"clear":
			accent = ThemeFactory.COL_EMERALD
		"unknown":
			accent = COL_AMBER
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r, accent.g, accent.b, 0.10)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.48)
	style.border_width_left = 3
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.set_corner_radius_all(6)
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


func _style_action_button(button: Button, primary: bool) -> void:
	var accent := ThemeFactory.COL_EMERALD if primary else ThemeFactory.COL_GOLD
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(accent.r, accent.g, accent.b, 0.20 if primary else 0.06)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.84)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 8.0
	normal.content_margin_right = 8.0
	normal.content_margin_top = 7.0
	normal.content_margin_bottom = 7.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(accent.r, accent.g, accent.b, 0.30 if primary else 0.16)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(accent.r, accent.g, accent.b, 0.42 if primary else 0.22)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = ThemeFactory.COL_TEXT_PRIMARY
	focus.set_border_width_all(2)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.16, 0.20, 0.18, 0.72)
	disabled.border_color = Color(ThemeFactory.COL_TEXT_MUTED.r,
		ThemeFactory.COL_TEXT_MUTED.g, ThemeFactory.COL_TEXT_MUTED.b, 0.24)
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


## Populates fields from a station-provided dictionary. Fictional preview data is
## allowed only when the caller explicitly identifies a standalone preview.
func populate(rx_data: Dictionary, allow_fictional_preview: bool = false) -> void:
	var data := rx_data.duplicate(true)
	if data.is_empty():
		if not allow_fictional_preview:
			clear_prescription()
			return
		data = _sample_prescription()

	var rx_id_value: Variant = data.get("rx_id", null)
	if rx_id_value == null or str(rx_id_value).strip_edges().is_empty():
		rx_id_value = data.get("id", null)
	_rx_id = str(rx_id_value).strip_edges() if rx_id_value != null else ""
	_has_prescription = not _rx_id.is_empty()
	if _has_prescription:
		var display_rx_id := _rx_id
		if not display_rx_id.to_upper().begins_with("RX"):
			display_rx_id = "RX #%s" % display_rx_id
		_rx_label.text = display_rx_id
	else:
		_rx_label.text = "RX —"

	var priority := str(data.get("priority", "")).strip_edges().to_upper()
	if priority.is_empty():
		priority = "NOT RECORDED"
	_priority_label.text = priority
	var priority_color := ThemeFactory.COL_TEXT_MUTED
	if priority in ["URGENT", "EMERGENCY", "HIGH"]:
		priority_color = COL_CORAL
	elif priority in ["PRIORITY", "HIGH PRIORITY", "STAT"]:
		priority_color = ThemeFactory.COL_GOLD
	elif priority not in ["NOT RECORDED", "ROUTINE"]:
		priority_color = ThemeFactory.COL_EMERALD
	_priority_label.add_theme_color_override("font_color", priority_color)
	var priority_pill := get_node_or_null("CardLayout/RxHeader/PriorityPill") as PanelContainer
	if priority_pill != null:
		priority_pill.add_theme_stylebox_override("panel", _pill_style(priority_color))

	var patient := _dictionary(data.get("patient", {}))
	var patient_name := str(data.get("patient_name", patient.get("name", ""))).strip_edges()
	_patient_name_label.text = patient_name if not patient_name.is_empty() else "Not recorded"
	_patient_meta_label.text = _format_patient_meta(data, patient)

	var allergy_recorded := data.has("allergies") or patient.has("allergies")
	var allergies: Variant = data.get("allergies", patient.get("allergies", []))
	var allergy_text := _format_allergies(allergies) if allergy_recorded else "Not recorded"
	var allergy_state := "unknown"
	if allergy_recorded and allergy_text != "Not recorded":
		allergy_state = "clear" if allergy_text == "No known allergies" else "alert"
	var allergy_color := COL_AMBER
	if allergy_state == "clear":
		allergy_color = ThemeFactory.COL_EMERALD
	elif allergy_state == "alert":
		allergy_color = COL_CORAL
	_allergy_label.text = allergy_text
	_allergy_label.add_theme_color_override("font_color", allergy_color)
	var allergy_panel := find_child("AllergyAlert", true, false) as PanelContainer
	if allergy_panel != null:
		allergy_panel.add_theme_stylebox_override("panel", _allergy_style(allergy_state))
	var allergy_title := find_child("AllergyTitle", true, false) as Label
	if allergy_title != null:
		allergy_title.add_theme_color_override("font_color", allergy_color)

	var medication := _dictionary(data.get("medication", data.get("drug", {})))
	if medication.is_empty():
		var medications: Variant = data.get("medications", data.get("items", []))
		if medications is Array and not medications.is_empty() and medications[0] is Dictionary:
			medication = medications[0] as Dictionary
	var drug_name := str(data.get("drug_name", data.get("generic_name",
		medication.get("generic_name", medication.get("name", ""))))).strip_edges()
	if drug_name.is_empty():
		drug_name = "Medicine not stated"
	var strength := str(data.get("strength", medication.get("strength", ""))).strip_edges()
	_drug_label.text = drug_name + (" " + strength if not strength.is_empty() else "")
	var form := str(data.get("dosage_form", medication.get("dosage_form", ""))).strip_edges()
	var route := str(data.get("route", medication.get("route", ""))).strip_edges()
	_form_label.text = (form.to_upper() if not form.is_empty() else "FORM NOT STATED") \
		+ "  ·  " + (route if not route.is_empty() else "ROUTE NOT STATED")
	var quantity: Variant = data.get("quantity", medication.get("quantity", null))
	var quantity_text := "Not stated" if quantity == null else str(quantity).strip_edges()
	if (quantity is int or quantity is float) and not quantity_text.is_empty():
		var quantity_form := str(data.get(
			"quantity_form", medication.get("quantity_form", form))).strip_edges()
		if not quantity_form.is_empty():
			quantity_text += " " + quantity_form
	var displayed_quantity := quantity_text if not quantity_text.is_empty() else "Not stated"
	_quantity_label.text = "QUANTITY  %s" % displayed_quantity
	var directions: Variant = data.get("sig", data.get("instructions", medication.get("sig", "")))
	_sig_label.text = "Directions not stated" if directions == null \
		or str(directions).strip_edges().is_empty() else str(directions).strip_edges()

	_issue_button.disabled = not _has_prescription
	for check in _check_boxes.values():
		var checkbox := check as CheckBox
		checkbox.button_pressed = false
		checkbox.disabled = not _has_prescription
	_refresh_dispense_state()


func clear_prescription() -> void:
	_has_prescription = false
	_rx_id = ""
	_rx_label.text = "RX —"
	_priority_label.text = "NO RX"
	_priority_label.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	var priority_pill := get_node_or_null("CardLayout/RxHeader/PriorityPill") as PanelContainer
	if priority_pill != null:
		priority_pill.add_theme_stylebox_override("panel", _pill_style(ThemeFactory.COL_TEXT_MUTED))
	_patient_name_label.text = "No active patient"
	_patient_meta_label.text = "Awaiting a shift prescription"
	_allergy_label.text = "Not recorded"
	_allergy_label.add_theme_color_override("font_color", COL_AMBER)
	var allergy_panel := find_child("AllergyAlert", true, false) as PanelContainer
	if allergy_panel != null:
		allergy_panel.add_theme_stylebox_override("panel", _allergy_style("unknown"))
	var allergy_title := find_child("AllergyTitle", true, false) as Label
	if allergy_title != null:
		allergy_title.add_theme_color_override("font_color", COL_AMBER)
	_drug_label.text = "Select an active prescription"
	_form_label.text = "FORM NOT AVAILABLE  ·  ROUTE NOT AVAILABLE"
	_quantity_label.text = "QUANTITY  Not stated"
	_sig_label.text = "Directions not stated"
	_issue_button.disabled = true
	for check in _check_boxes.values():
		var checkbox := check as CheckBox
		checkbox.button_pressed = false
		checkbox.disabled = true
	_refresh_dispense_state()


func _sample_prescription() -> Dictionary:
	return {
		"rx_id": "4092",
		"priority": "PRIORITY",
		"patient": {
			"name": "Ama Serwaa",
			"age": 34,
			"weight": "62 kg",
			"allergies": ["Penicillin"],
		},
		"medication": {
			"name": "Amoxicillin",
			"strength": "500 mg",
			"dosage_form": "Capsule",
			"quantity": "30 Capsules",
			"route": "Oral",
			"sig": "Take 1 capsule by mouth every 8 hours for 10 days",
		},
	}


func _dictionary(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value as Dictionary
	return {}


func _format_patient_meta(data: Dictionary, patient: Dictionary) -> String:
	var details := PackedStringArray()
	var age: Variant = data.get("age", patient.get("age", null))
	if age != null and not str(age).strip_edges().is_empty():
		var age_text := str(age).strip_edges()
		if age is int or age is float:
			age_text += " years"
		details.append("Age " + age_text)
	var weight: Variant = data.get("weight", patient.get("weight", null))
	if weight != null and not str(weight).strip_edges().is_empty():
		var weight_text := str(weight).strip_edges()
		if (weight is int or weight is float) and not weight_text.to_lower().contains("kg"):
			weight_text += " kg"
		details.append("Weight " + weight_text)
	return "  ·  ".join(details) if not details.is_empty() else "Demographics not recorded"


func _format_allergies(value: Variant) -> String:
	if value == null:
		return "Not recorded"
	if value is Array:
		var entries: Array[String] = []
		var has_unrecorded_entry := false
		for entry in value:
			if entry == null:
				has_unrecorded_entry = true
				continue
			var text := str(entry).strip_edges()
			var normalized_entry := text.to_lower()
			if normalized_entry in ["", "unknown", "not recorded"]:
				has_unrecorded_entry = true
			elif normalized_entry not in ["none", "none recorded", "no known allergies", "nka"]:
				entries.append(text)
		if not entries.is_empty():
			return ", ".join(entries)
		return "Not recorded" if has_unrecorded_entry else "No known allergies"
	var allergy_text := str(value).strip_edges()
	var normalized := allergy_text.to_lower()
	if normalized in ["", "unknown", "not recorded"]:
		return "Not recorded"
	if normalized in ["none", "none recorded", "no known allergies", "nka"]:
		return "No known allergies"
	return allergy_text


func _refresh_dispense_state() -> void:
	var state := get_checklist_state()
	var complete := true
	for value in state.values():
		complete = complete and bool(value)
	_dispense_button.disabled = not _has_prescription or not complete
	_issue_button.disabled = not _has_prescription
	_dispense_button.tooltip_text = "Dispense after completing all three checks." if not complete \
		else "Submit the completed verification checklist; the station validates the order and stock."
	_wire_focus_order()


func _layout_details_grid() -> void:
	if not is_instance_valid(_details_grid):
		return
	_details_grid.columns = 2 if _details_grid.size.x >= 620.0 else 1


## The review's focus chain stays inside the modal for keyboard and controller
## users. Disabled checks and the unavailable dispense action are skipped.
func get_review_focus_controls() -> Array[Control]:
	var controls: Array[Control] = []
	for check_id in CHECKS:
		var check := _check_boxes.get(check_id) as CheckBox
		if check != null and not check.disabled and check.visible:
			controls.append(check)
	if _issue_button != null and not _issue_button.disabled:
		controls.append(_issue_button)
	if _dispense_button != null and not _dispense_button.disabled:
		controls.append(_dispense_button)
	if _close_button != null and _close_button.visible:
		controls.append(_close_button)
	return controls


func focus_review_control(reverse: bool = false) -> bool:
	var controls := get_review_focus_controls()
	if controls.is_empty():
		return false
	var target: Control = controls.back() if reverse else controls.front()
	target.grab_focus()
	return true


func _wire_focus_order() -> void:
	var controls := get_review_focus_controls()
	if controls.is_empty():
		return
	if controls.size() == 1:
		controls[0].focus_next = NodePath(".")
		controls[0].focus_previous = NodePath(".")
		return
	for index in controls.size():
		var current := controls[index]
		var next := controls[(index + 1) % controls.size()]
		var previous := controls[posmod(index - 1, controls.size())]
		current.focus_next = current.get_path_to(next)
		current.focus_previous = current.get_path_to(previous)


func _on_checklist_toggled(_pressed: bool) -> void:
	_refresh_dispense_state()
	verification_changed.emit(get_checklist_state())


func _on_dispense_pressed() -> void:
	if not _has_prescription or not _all_checks_complete():
		return
	dispense_requested.emit(_rx_id, get_checklist_state())


func _on_flag_issue_pressed() -> void:
	if not _has_prescription:
		return
	issue_flag_requested.emit(_rx_id)


func _all_checks_complete() -> bool:
	for value in get_checklist_state().values():
		if not bool(value):
			return false
	return true


func get_checklist_state() -> Dictionary:
	var state: Dictionary = {}
	for check_id in CHECKS:
		var check := _check_boxes.get(check_id) as CheckBox
		state[str(check_id)] = check.button_pressed if check != null else false
	return state


func get_rx_id() -> String:
	return _rx_id


func reset_checklist() -> void:
	for check in _check_boxes.values():
		(check as CheckBox).button_pressed = false
	_refresh_dispense_state()
