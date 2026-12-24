extends Control
## Compatibility route for step 01: create a named Career Mode slot.

const BACK := "res://scenes/ui/new_game_mode.tscn"
const NEXT := "res://scenes/ui/character_select.tscn"
const SLOTS_PATH := "user://pps_career_slots.json"
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const CHROME_SCRIPT := preload("res://scripts/ui/career_wizard_chrome.gd")
const CAREER_PROGRESS := preload("res://scripts/progression/career_progression.gd")

const GOLD := Color("#E0BA42")
const EMERALD := Color("#21B873")
const PAPER := Color("#F1F4EF")
const MUTED := Color("#9AAFA4")

@onready var _column: VBoxContainer = $Column
@onready var _name_field: LineEdit = $Column/CareerName
@onready var _status: Label = $Column/Status
@onready var _create_button: Button = $Column/Create
@onready var _controls_hint: Label = $ControlsHint

# ENTER can repeat faster than the scene transition. Keep one submit in flight.
var _submitting := false
var _wizard_state: Node
var _chrome: Control
var _dossier: Control
var _career_progression: RefCounted
var _preset_card: PanelContainer


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	_wizard_state = get_node_or_null("/root/CareerWizard")
	if _wizard_state != null and bool(_wizard_state.get("active")) \
			and int(_wizard_state.get("current_step")) <= 2:
		_name_field.text = str(_wizard_state.get("slot_name"))
	_career_progression = CAREER_PROGRESS.new()
	for child in _column.get_children():
		if child is Button and child.name != "Create":
			MenuStyle.style_reference_row(child as Button)
	_name_field.add_theme_font_size_override("font_size", 15)
	_name_field.max_length = 36
	_name_field.text_changed.connect(_on_career_name_changed)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_controls_hint.visible = false
	_build_quick_name_bento()
	_build_chrome()
	_layout_column()
	resized.connect(_layout_column)
	_name_field.grab_focus()
	_name_field.select_all()
	MenuStyle.fade_in(self)


func _build_quick_name_bento() -> void:
	_preset_card = PanelContainer.new()
	_preset_card.name = "QuickNameBento"
	_preset_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset_card.custom_minimum_size.y = 78.0
	_preset_card.add_theme_stylebox_override("panel", _style_box(
		Color(0.016, 0.052, 0.039, 0.94), Color(0.26, 0.46, 0.35, 0.52), 10, 10.0, 8.0))
	var content := VBoxContainer.new()
	content.name = "PresetContent"
	content.add_theme_constant_override("separation", 5)
	_preset_card.add_child(content)
	var title := _make_label("QUICK-NAME SLOT PRESETS", 8, MUTED)
	title.name = "QuickNameHeading"
	title.custom_minimum_size = Vector2(190.0, 13.0)
	content.add_child(title)
	var row := HBoxContainer.new()
	row.name = "QuickNameOptions"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	content.add_child(row)
	var presets := [
		["FIRST CAREER", "My First Career"],
		["COMMUNITY CARE", "Community Care"],
		["NIGHT SHIFT", "Night Shift"],
	]
	for item in presets:
		var button := Button.new()
		button.name = "Preset_%s" % str(item[0]).to_pascal_case().replace(" ", "")
		button.text = str(item[0])
		button.tooltip_text = str(item[1])
		button.custom_minimum_size = Vector2(120.0, 44.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 8)
		button.add_theme_color_override("font_color", PAPER)
		button.add_theme_color_override("font_hover_color", GOLD)
		button.add_theme_color_override("font_pressed_color", GOLD)
		button.add_theme_color_override("font_focus_color", GOLD)
		button.add_theme_stylebox_override("normal", _style_box(
			Color(0.025, 0.075, 0.054, 0.88), Color(0.35, 0.51, 0.40, 0.46), 7, 5.0, 3.0))
		button.add_theme_stylebox_override("hover", _style_box(
			Color(0.05, 0.14, 0.09, 0.98), GOLD, 7, 5.0, 3.0))
		button.add_theme_stylebox_override("pressed", _style_box(
			Color(0.07, 0.18, 0.11, 0.98), GOLD, 7, 5.0, 3.0))
		button.add_theme_stylebox_override("focus", _style_box(
			Color(0.05, 0.14, 0.09, 0.98), GOLD, 7, 5.0, 3.0))
		button.add_theme_stylebox_override("disabled", _style_box(
			Color(0.025, 0.05, 0.04, 0.6), Color(0.28, 0.36, 0.30, 0.35), 7, 5.0, 3.0))
		button.pressed.connect(_apply_name_preset.bind(str(item[1])))
		row.add_child(button)
	_column.add_child(_preset_card)
	_column.move_child(_preset_card, _create_button.get_index())


func _build_chrome() -> void:
	_chrome = CHROME_SCRIPT.new()
	_chrome.active_step = 1
	_chrome.dim_backdrop = 0.58
	_chrome.contract_data = _contract_values(
		"Name this career to create an independent save slot. The pharmacist, difficulty and facility can be tuned in the next steps.")
	add_child(_chrome)
	_chrome.z_index = 0
	_column.z_index = 2
	_controls_hint.z_index = 2
	_dossier = _chrome.get("dossier")
	_refresh_dossier()


func _layout_column() -> void:
	if not is_instance_valid(_column):
		return
	var dossier_width := 460.0 if size.x >= 1120.0 else minf(460.0, size.x * 0.40)
	var page_right := size.x - 48.0 - dossier_width - 16.0
	_column.anchor_left = 0.0
	_column.anchor_right = 0.0
	_column.anchor_top = 0.0
	_column.anchor_bottom = 0.0
	_column.offset_left = 64.0
	_column.offset_top = 202.0
	_column.offset_right = maxf(520.0, page_right - 18.0)
	_column.offset_bottom = size.y - 67.0


func _apply_name_preset(value: String) -> void:
	_name_field.text = value
	_name_field.grab_focus()
	_name_field.caret_column = _name_field.text.length()


func _on_career_name_changed(new_value: String) -> void:
	if _wizard_state != null:
		_wizard_state.set("slot_name", new_value.strip_edges())
	_refresh_dossier()


func _contract_values(insight: String) -> Dictionary:
	var state := _state_snapshot()
	var tier_id := str(state.get("difficulty_tier", "student"))
	var tier: Dictionary = _career_progression.call("get_tier_definition", tier_id)
	return {
		"mode_id": str(state.get("mode_id", "career")),
		"slot_name": str(state.get("slot_name", _name_field.text if is_instance_valid(_name_field) else "My First Career")),
		"pharmacist_name": str(state.get("pharmacist_name", "Pharmacist")),
		"character_id": str(state.get("character_id", "")),
		"difficulty_tier": tier_id,
		"tier_label": str(tier.get("label", tier_id)).to_upper(),
		"xp_multiplier": float(tier.get("xp_multiplier", tier.get("xp_mult", 1.0))),
		"facility_id": str(state.get("facility_id", "dadmum_pharmacy")),
		"facility_name": "DADMUM PHARMACY",
		"facility_note": "STARTER FACILITY · OPEN",
		"step": 1,
		"insight": insight,
	}


func _refresh_dossier(insight: String = "Name this independent Career Mode save. The pharmacist, clinical tier and pharmacy gates follow in the next four steps.") -> void:
	if not is_instance_valid(_dossier):
		if is_instance_valid(_chrome):
			_dossier = _chrome.get("dossier")
	if is_instance_valid(_dossier):
		_dossier.call("set_contract", _contract_values(insight))
	if is_instance_valid(_chrome):
		_chrome.call("set_contract", _contract_values(insight))


func _state_snapshot() -> Dictionary:
	if _wizard_state != null and _wizard_state.has_method("contract_snapshot"):
		return _wizard_state.call("contract_snapshot")
	return {}


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_create_pressed() -> void:
	if _submitting:
		return
	var career_name := _name_field.text.strip_edges()
	if career_name.is_empty():
		_status.text = "ENTER A CAREER NAME BEFORE CONTINUING"
		_name_field.grab_focus()
		return
	_submitting = true
	_create_button.disabled = true
	var slots := _load_slots()
	var slot_id := str(_wizard_state.get("slot_id")) if _wizard_state != null else ""
	var existing_index := _slot_index(slots, slot_id)
	if existing_index < 0:
		slot_id = _new_slot_id(slots)
		var slot := {
			"id": slot_id,
			"name": career_name,
			"mode": "career",
			"created_at": Time.get_datetime_string_from_system(true),
		}
		slots.append(slot)
	else:
		var slot := (slots[existing_index] as Dictionary).duplicate(true)
		slot["name"] = career_name
		slot["mode"] = "career"
		slot["updated_at"] = Time.get_datetime_string_from_system(true)
		slots[existing_index] = slot
	if not _save_slots(slots):
		_status.text = "COULD NOT CREATE THE CAREER SLOT"
		_submitting = false
		_create_button.disabled = false
		return
	if _wizard_state != null and _wizard_state.has_method("set_slot"):
		_wizard_state.call("set_slot", slot_id, career_name)
	_refresh_dossier("Career slot saved. Next choose the pharmacist identity, then tune the clinical tier and unlocked pharmacy.")
	var opened: bool = await MenuStyle.transition_to(get_tree(), NEXT)
	if is_instance_valid(self) and not opened:
		_submitting = false
		_create_button.disabled = false
		_status.text = "THE NEXT CAREER STEP COULD NOT BE OPENED"


## ENTER in the name field accepts the typed name.
func _on_name_submitted(_text: String) -> void:
	_on_create_pressed()


func _load_slots() -> Array:
	if not FileAccess.file_exists(SLOTS_PATH):
		return []
	var file := FileAccess.open(SLOTS_PATH, FileAccess.READ)
	if file == null:
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed as Array if parsed is Array else []


func _save_slots(slots: Array) -> bool:
	var absolute := ProjectSettings.globalize_path(SLOTS_PATH)
	if DirAccess.make_dir_recursive_absolute(absolute.get_base_dir()) != OK:
		return false
	var temporary := absolute + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(slots))
	file.close()
	if FileAccess.file_exists(absolute):
		if DirAccess.remove_absolute(absolute) != OK:
			return false
	return DirAccess.rename_absolute(temporary, absolute) == OK


func _slot_index(slots: Array, slot_id: String) -> int:
	if slot_id.is_empty():
		return -1
	for index in range(slots.size()):
		if slots[index] is Dictionary and str((slots[index] as Dictionary).get("id", "")) == slot_id:
			return index
	return -1


func _new_slot_id(slots: Array) -> String:
	var base := "career_%d" % int(Time.get_unix_time_from_system())
	var candidate := base
	var suffix := 1
	while _slot_index(slots, candidate) >= 0:
		candidate = "%s_%02d" % [base, suffix]
		suffix += 1
	return candidate


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _style_box(background: Color, border: Color, radius: int,
		margin_h: float, margin_v: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_h
	style.content_margin_right = margin_h
	style.content_margin_top = margin_v
	style.content_margin_bottom = margin_v
	style.anti_aliasing = true
	return style


func _on_back_pressed() -> void:
	if _wizard_state != null and _wizard_state.has_method("set_step"):
		_wizard_state.call("set_step", 1)
	await MenuStyle.transition_to(get_tree(), BACK)
