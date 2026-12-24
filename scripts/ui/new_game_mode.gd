extends Control
## NEW CAREER — step 01 of 05: choose the career path and create its named save slot.
## Slot creation stays on this first page; identity, difficulty, pharmacy and review
## follow in the shared career wizard.

const BACK := "res://scenes/ui/play_menu.tscn"
## Kept as a compatibility destination for older callers; the current first step
## writes the same slot record before opening character_select directly.
const LEGACY_SAVE_SLOT := "res://scenes/ui/save_slot_create.tscn"
const NEXT := "res://scenes/ui/character_select.tscn"
const SLOTS_PATH := "user://pps_career_slots.json"
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const CHROME_SCRIPT := preload("res://scripts/ui/career_wizard_chrome.gd")
const CAREER_PROGRESS := preload("res://scripts/progression/career_progression.gd")

@onready var _column: VBoxContainer = $Column
@onready var _career: Button = $Column/Career
@onready var _locum: Button = $Column/Locum
@onready var _career_name: LineEdit = $Column/CareerName
@onready var _status: Label = $Column/Status
@onready var _controls_hint: Label = $ControlsHint

var _wizard_state: Node
var _chrome: Control
var _dossier: Control
var _submitting := false


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	_wizard_state = get_node_or_null("/root/CareerWizard")
	for child in _column.get_children():
		if child is Button:
			MenuStyle.style_reference_row(child as Button)
	# Locum is retained as an existing choice, but is not focusable until the
	# player has unlocked a Career Mode pharmacy.
	_locum.disabled = true
	_locum.focus_mode = Control.FOCUS_NONE
	_locum.tooltip_text = "Locum becomes available after a Career Mode pharmacy is unlocked."
	_career_name.max_length = 36
	_career_name.text_changed.connect(_on_career_name_changed)
	_career_name.text = _saved_slot_name()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_controls_hint.visible = false
	_build_chrome()
	_layout_column()
	resized.connect(_layout_column)
	_career.grab_focus()
	_career_name.select_all()
	MenuStyle.fade_in(self)


func _saved_slot_name() -> String:
	if _wizard_state != null and bool(_wizard_state.get("wizard_open")) \
			and int(_wizard_state.get("current_step")) <= 2:
		var saved_name := str(_wizard_state.get("slot_name")).strip_edges()
		if not saved_name.is_empty():
			return saved_name
	return "My First Career"


func _build_chrome() -> void:
	_chrome = CHROME_SCRIPT.new()
	_chrome.active_step = 1
	_chrome.dim_backdrop = 0.62
	_chrome.contract_data = _contract_values(
		"Choose Career Mode and name this independent save. Its profile, six difficulty tiers and pharmacy gates stay separate from other careers.")
	add_child(_chrome)
	_chrome.z_index = 0
	_column.z_index = 2
	_controls_hint.z_index = 2
	_dossier = _chrome.get("dossier")
	_refresh_dossier()


func _layout_column() -> void:
	if not is_instance_valid(_column):
		return
	var page_rect := Rect2(Vector2(48.0, 190.0), Vector2(708.0, maxf(360.0, size.y - 250.0)))
	if is_instance_valid(_chrome) and _chrome.has_method("page_rect"):
		page_rect = _chrome.call("page_rect")
	var inset := 18.0
	var content_width := maxf(1.0, page_rect.size.x - inset * 2.0)
	var title := _column.get_node("Title") as Label
	title.text = "CHOOSE CAREER MODE" if content_width < 500.0 else "CHOOSE MODE & NAME YOUR SLOT"
	title.add_theme_font_size_override("font_size", 24 if content_width < 500.0 else 28)
	_column.anchor_left = 0.0
	_column.anchor_right = 0.0
	_column.anchor_top = 0.0
	_column.anchor_bottom = 0.0
	_column.position = Vector2(page_rect.position.x + inset, page_rect.position.y + 16.0)
	_column.size = Vector2(content_width, maxf(1.0, page_rect.size.y - 32.0))
	# The fixed-width scene defaults are kept on the reference resolution, then
	# clamped to the live page width so buttons never spill into the dossier.
	for control_name in ["Prompt", "CareerNameLabel", "CareerName", "Career", "Locum", "Status"]:
		var control := _column.get_node_or_null(control_name) as Control
		if control == null:
			continue
		if not control.has_meta("career_wizard_reference_min_width"):
			control.set_meta("career_wizard_reference_min_width",
				control.custom_minimum_size.x)
		var minimum := control.custom_minimum_size
		var reference_width := float(control.get_meta("career_wizard_reference_min_width"))
		if reference_width > 0.0:
			minimum.x = minf(reference_width, content_width)
			control.custom_minimum_size = minimum


func _contract_values(insight: String) -> Dictionary:
	var state := _state_snapshot()
	var progression := CAREER_PROGRESS.new()
	var tier_id := str(state.get("difficulty_tier", "student"))
	var tier: Dictionary = progression.call("get_tier_definition", tier_id)
	return {
		"mode_id": "career",
		"slot_name": _career_name.text.strip_edges() if is_instance_valid(_career_name)
			else str(state.get("slot_name", "My First Career")),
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


func _refresh_dossier(insight: String = "Name this Career Mode slot once. Pharmacist identity, clinical tier and pharmacy gates follow in four focused steps.") -> void:
	var contract := _contract_values(insight)
	if is_instance_valid(_dossier):
		_dossier.call("set_contract", contract)
	if is_instance_valid(_chrome):
		_chrome.call("set_contract", contract)


func _state_snapshot() -> Dictionary:
	if _wizard_state != null and _wizard_state.has_method("contract_snapshot"):
		return _wizard_state.call("contract_snapshot")
	return {}


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_career_name_changed(value: String) -> void:
	if _wizard_state != null:
		_wizard_state.set("slot_name", value.strip_edges())
	_refresh_dossier()


func _on_name_submitted(_value: String) -> void:
	_on_career_pressed()


func _on_career_pressed() -> void:
	if _submitting:
		return
	var career_name := _career_name.text.strip_edges()
	if career_name.is_empty():
		_status.text = "ENTER A CAREER NAME BEFORE CONTINUING"
		_career_name.grab_focus()
		return

	if _wizard_state != null:
		if not bool(_wizard_state.get("wizard_open")) \
				and _wizard_state.has_method("begin_new_career"):
			_wizard_state.call("begin_new_career", "career")
		else:
			_wizard_state.set("mode_id", "career")
		_wizard_state.set("slot_name", career_name)

	var slots := _load_slots()
	var slot_id := str(_wizard_state.get("slot_id")) if _wizard_state != null else ""
	var existing_index := _slot_index(slots, slot_id)
	if existing_index < 0:
		slot_id = _new_slot_id(slots)
		slots.append({
			"id": slot_id,
			"name": career_name,
			"mode": "career",
			"created_at": Time.get_datetime_string_from_system(true),
		})
	else:
		var slot := (slots[existing_index] as Dictionary).duplicate(true)
		slot["name"] = career_name
		slot["mode"] = "career"
		slot["updated_at"] = Time.get_datetime_string_from_system(true)
		slots[existing_index] = slot
	if not _save_slots(slots):
		_status.text = "COULD NOT SAVE THIS CAREER SLOT"
		return
	if _wizard_state != null and _wizard_state.has_method("set_slot"):
		_wizard_state.call("set_slot", slot_id, career_name)

	_submitting = true
	_career.disabled = true
	_career_name.editable = false
	_status.text = "CAREER SLOT SAVED · BUILD YOUR SHIFT NEXT"
	_refresh_dossier("Career slot saved. Set your pharmacist identity next, then choose a clinical tier and an unlocked pharmacy.")
	var opened: bool = await MenuStyle.transition_to(get_tree(), NEXT)
	if is_instance_valid(self) and not opened:
		_submitting = false
		_career.disabled = false
		_career_name.editable = true
		_status.text = "THE NEXT CAREER STEP COULD NOT BE OPENED"


func _on_locum_pressed() -> void:
	_status.text = "LOCUM IS AVAILABLE AFTER YOUR FIRST CAREER PHARMACY UNLOCK"
	_refresh_dossier("Locum opens after a Career Mode pharmacy is unlocked. Name a career slot to begin that progression.")


func _on_back_pressed() -> void:
	if _submitting:
		return
	if _wizard_state != null and _wizard_state.has_method("cancel_new_career"):
		_wizard_state.call("cancel_new_career")
	await MenuStyle.transition_to(get_tree(), BACK)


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
	if FileAccess.file_exists(absolute) and DirAccess.remove_absolute(absolute) != OK:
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
