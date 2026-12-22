class_name PrescriptionCard
extends PanelContainer
## Glassmorphic prescription-verification clipboard. Presentation and checklist
## state only; a gameplay/station owner decides what a submitted result means.

signal dispense_requested(rx_id: String, checklist_state: Dictionary)
signal issue_flag_requested(rx_id: String)
signal verification_changed(checklist_state: Dictionary)

const ThemeFactory := preload("res://scripts/ui/pps_ui_theme.gd")
const COL_CORAL := Color(0.96, 0.34, 0.29, 1.0)
const COL_AMBER := Color(0.96, 0.67, 0.25, 1.0)

const CHECKS := {
	"patient_allergy_check": "Patient & Allergy Check",
	"drug_strength_match": "Drug & Strength Match",
	"dosage_interaction_safe": "Dosage & Interaction Safe",
}

var _rx_id := "4092"
var _has_prescription := true
var _rx_label: Label
var _priority_label: Label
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
	custom_minimum_size = Vector2(340.0, 0.0)
	add_theme_stylebox_override("panel", ThemeFactory.create_glass_panel(12, true))
	_build_card()
	populate({})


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

	_rx_label = _make_label("RxNumber", "RX #4092", 17, ThemeFactory.COL_TEXT_PRIMARY, true)
	_rx_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_rx_label)

	var priority_pill := PanelContainer.new()
	priority_pill.name = "PriorityPill"
	priority_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	priority_pill.custom_minimum_size = Vector2(74.0, 28.0)
	priority_pill.add_theme_stylebox_override("panel", _pill_style(ThemeFactory.COL_GOLD))
	_priority_label = _make_label("PriorityTag", "PRIORITY", 10, ThemeFactory.COL_GOLD, true)
	_priority_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_priority_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	priority_pill.add_child(_priority_label)
	header.add_child(priority_pill)

	var subhead := _make_label("ClipboardSubtitle", "CLINICAL VERIFICATION", 9,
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

	var details := VBoxContainer.new()
	details.name = "Details"
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_theme_constant_override("separation", 8)
	scroll.add_child(details)

	_build_patient_section(details)
	_build_medication_section(details)
	_build_checklist_section(details)

	layout.add_child(_make_rule())
	var note := _make_label("TrainingNotice", "TRAINING ONLY  ·  Fictional patient and prescription",
		9, ThemeFactory.COL_TEXT_MUTED)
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


func _build_patient_section(parent: VBoxContainer) -> void:
	var section := _make_section("PatientSection", "PATIENT & SAFETY")
	parent.add_child(section)
	var content := section.get_node("Content") as VBoxContainer

	_patient_name_label = _make_label("PatientName", "Ama Serwaa", 14,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	content.add_child(_patient_name_label)

	_patient_meta_label = _make_label("PatientMeta", "Age 34  ·  Weight 62 kg", 11,
		ThemeFactory.COL_TEXT_MUTED)
	content.add_child(_patient_meta_label)

	var allergy_panel := PanelContainer.new()
	allergy_panel.name = "AllergyAlert"
	allergy_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	allergy_panel.add_theme_stylebox_override("panel", _allergy_style(true))
	content.add_child(allergy_panel)
	var allergy_content := VBoxContainer.new()
	allergy_content.name = "AllergyContent"
	allergy_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	allergy_content.add_theme_constant_override("separation", 2)
	allergy_panel.add_child(allergy_content)
	allergy_content.add_child(_make_label("AllergyTitle", "ALLERGIES", 9, COL_AMBER, true))
	_allergy_label = _make_label("AllergyValue", "Penicillin", 11, COL_CORAL, true)
	_allergy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	allergy_content.add_child(_allergy_label)


func _build_medication_section(parent: VBoxContainer) -> void:
	var section := _make_section("MedicationSection", "MEDICATION ORDER")
	parent.add_child(section)
	var content := section.get_node("Content") as VBoxContainer

	_drug_label = _make_label("DrugAndStrength", "Amoxicillin 500 mg", 15,
		ThemeFactory.COL_TEXT_PRIMARY, true)
	_drug_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_drug_label)

	_form_label = _make_label("DosageForm", "CAPSULE  ·  Oral", 10, ThemeFactory.COL_EMERALD, true)
	content.add_child(_form_label)
	_quantity_label = _make_label("Quantity", "QUANTITY  30 Capsules", 11,
		ThemeFactory.COL_TEXT_MUTED)
	content.add_child(_quantity_label)

	var sig_panel := PanelContainer.new()
	sig_panel.name = "SigPanel"
	sig_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_panel.add_theme_stylebox_override("panel", _inset_style())
	content.add_child(sig_panel)
	_sig_label = _make_label("SigInstructions",
		"Take 1 capsule by mouth every 8 hours for 10 days", 11,
		ThemeFactory.COL_TEXT_PRIMARY)
	_sig_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sig_panel.add_child(_sig_label)


func _build_checklist_section(parent: VBoxContainer) -> void:
	var section := _make_section("ChecklistSection", "VERIFICATION CHECKLIST")
	parent.add_child(section)
	var content := section.get_node("Content") as VBoxContainer
	for check_id in CHECKS:
		var check := CheckBox.new()
		check.name = str(check_id)
		check.text = str(CHECKS[check_id])
		check.custom_minimum_size = Vector2(0.0, 44.0)
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		check.focus_mode = Control.FOCUS_ALL
		check.mouse_filter = Control.MOUSE_FILTER_STOP
		check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		check.add_theme_font_size_override("font_size", 11)
		check.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_PRIMARY)
		check.add_theme_color_override("font_hover_color", ThemeFactory.COL_EMERALD)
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
	var title := _make_label("SectionTitle", heading, 9, ThemeFactory.COL_EMERALD, true)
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


func _inset_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.035, 0.03, 0.72)
	style.border_color = Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g,
		ThemeFactory.COL_GOLD.b, 0.34)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


func _allergy_style(has_allergy: bool) -> StyleBoxFlat:
	var accent := COL_CORAL if has_allergy else ThemeFactory.COL_EMERALD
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


## Populates fields from a station-provided dictionary. Empty input deliberately
## loads a fictional sample so the standalone scene is immediately previewable.
func populate(rx_data: Dictionary) -> void:
	var data := rx_data
	if data.is_empty():
		data = _sample_prescription()
	_has_prescription = true
	_issue_button.disabled = false
	for check in _check_boxes.values():
		(check as CheckBox).disabled = false

	_rx_id = str(data.get("rx_id", data.get("id", "4092")))
	if _rx_id.strip_edges() == "":
		_rx_id = "4092"
	_rx_label.text = "RX #%s" % _rx_id

	var priority := str(data.get("priority", "PRIORITY")).strip_edges().to_upper()
	if priority == "":
		priority = "ROUTINE"
	_priority_label.text = priority
	var priority_color := ThemeFactory.COL_EMERALD
	if priority in ["URGENT", "EMERGENCY", "HIGH"]:
		priority_color = COL_CORAL
	elif priority in ["PRIORITY", "HIGH PRIORITY", "STAT"]:
		priority_color = ThemeFactory.COL_GOLD
	_priority_label.add_theme_color_override("font_color", priority_color)
	var priority_pill := get_node_or_null("CardLayout/RxHeader/PriorityPill") as PanelContainer
	if priority_pill != null:
		priority_pill.add_theme_stylebox_override("panel", _pill_style(priority_color))

	var patient := _dictionary(data.get("patient", {}))
	var patient_name := str(data.get("patient_name", patient.get("name", "Ama Serwaa")))
	var age_value: Variant = data.get("age", patient.get("age", 34))
	var weight_value: Variant = data.get("weight", patient.get("weight", "62 kg"))
	var age_text := str(age_value)
	if age_value is int or age_value is float:
		age_text += " years"
	var weight_text := str(weight_value)
	if (weight_value is int or weight_value is float) and not weight_text.contains("kg"):
		weight_text += " kg"
	_patient_name_label.text = patient_name
	_patient_meta_label.text = "Age %s  ·  Weight %s" % [age_text, weight_text]

	var allergies: Variant = data.get("allergies", patient.get("allergies", ["Penicillin"]))
	var allergy_text := _format_allergies(allergies)
	var has_allergy := allergy_text not in ["None recorded", "No known allergies"]
	_allergy_label.text = allergy_text
	_allergy_label.add_theme_color_override("font_color", COL_CORAL if has_allergy else ThemeFactory.COL_EMERALD)
	var allergy_panel := get_node_or_null("CardLayout/DetailsScroll/Details/PatientSection/Content/AllergyAlert") as PanelContainer
	if allergy_panel != null:
		allergy_panel.add_theme_stylebox_override("panel", _allergy_style(has_allergy))
	var allergy_title := get_node_or_null("CardLayout/DetailsScroll/Details/PatientSection/Content/AllergyAlert/AllergyContent/AllergyTitle") as Label
	if allergy_title != null:
		allergy_title.add_theme_color_override("font_color", COL_AMBER if has_allergy else ThemeFactory.COL_EMERALD)

	var medication := _dictionary(data.get("medication", data.get("drug", {})))
	if medication.is_empty():
		var medications: Variant = data.get("medications", data.get("items", []))
		if medications is Array and not medications.is_empty() and medications[0] is Dictionary:
			medication = medications[0] as Dictionary
	var drug_name := str(data.get("drug_name", medication.get("name", "Amoxicillin")))
	var strength := str(data.get("strength", medication.get("strength", "500 mg")))
	_drug_label.text = "%s %s" % [drug_name, strength]
	var form := str(data.get("dosage_form", medication.get("dosage_form", "Capsule")))
	var route := str(data.get("route", medication.get("route", "Oral")))
	_form_label.text = "%s  ·  %s" % [form.to_upper(), route]
	var quantity: Variant = data.get("quantity", medication.get("quantity", "30 Capsules"))
	var quantity_text := str(quantity)
	if quantity is int or quantity is float:
		quantity_text += " %s" % str(data.get("quantity_form", form + "s"))
	_quantity_label.text = "QUANTITY  %s" % quantity_text
	_sig_label.text = str(data.get("sig", data.get("instructions",
		medication.get("sig", "Take 1 capsule by mouth every 8 hours for 10 days"))))

	for check in _check_boxes.values():
		(check as CheckBox).button_pressed = false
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
	_allergy_label.text = "Not available"
	_allergy_label.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_MUTED)
	_drug_label.text = "Select an active prescription"
	_form_label.text = ""
	_quantity_label.text = "QUANTITY  —"
	_sig_label.text = "Prescription details appear here when loaded."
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


func _format_allergies(value: Variant) -> String:
	if value is Array:
		var entries: Array[String] = []
		for entry in value:
			var text := str(entry).strip_edges()
			if text != "" and text.to_lower() not in ["none", "none recorded", "no known allergies", "nka"]:
				entries.append(text)
		return ", ".join(entries) if not entries.is_empty() else "No known allergies"
	var allergy_text := str(value).strip_edges()
	if allergy_text.to_lower() in ["", "none", "none recorded", "no known allergies", "nka"]:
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
		else "Submit the completed verification checklist and sign the prescription."


func _on_checklist_toggled(_pressed: bool) -> void:
	_refresh_dispense_state()
	verification_changed.emit(get_checklist_state())


func _on_dispense_pressed() -> void:
	if not _all_checks_complete():
		return
	dispense_requested.emit(_rx_id, get_checklist_state())


func _on_flag_issue_pressed() -> void:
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
