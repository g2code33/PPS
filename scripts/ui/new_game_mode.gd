extends Control
## NEW GAME — step 01: choose the progression model.

const BACK := "res://scenes/ui/play_menu.tscn"
const SAVE_SLOT := "res://scenes/ui/save_slot_create.tscn"
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")
const CHROME_SCRIPT := preload("res://scripts/ui/career_wizard_chrome.gd")
const CAREER_PROGRESS := preload("res://scripts/progression/career_progression.gd")

@onready var _column: VBoxContainer = $Column
@onready var _career: Button = $Column/Career
@onready var _locum: Button = $Column/Locum
@onready var _status: Label = $Column/Status
@onready var _controls_hint: Label = $ControlsHint

var _wizard_state: Node
var _chrome: Control
var _dossier: Control


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	_wizard_state = get_node_or_null("/root/CareerWizard")
	for child in _column.get_children():
		if child is Button:
			MenuStyle.style_reference_row(child as Button)
	# Locum is retained as an existing choice, but is not focusable before the
	# player has unlocked a Career Mode pharmacy.
	_locum.disabled = true
	_locum.focus_mode = Control.FOCUS_NONE
	_locum.tooltip_text = "Locum becomes available after a Career Mode pharmacy is unlocked."
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_controls_hint.visible = false
	_build_chrome()
	_layout_column()
	resized.connect(_layout_column)
	_career.grab_focus()
	MenuStyle.fade_in(self)


func _build_chrome() -> void:
	_chrome = CHROME_SCRIPT.new()
	_chrome.active_step = 1
	_chrome.dim_backdrop = 0.58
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
	_column.offset_top = 222.0
	_column.offset_right = maxf(520.0, page_right - 18.0)
	_column.offset_bottom = size.y - 70.0


func _refresh_dossier(insight: String = "Career Mode builds an independent six-tier record. Your first pharmacy unlock starts a new practice history.") -> void:
	if not is_instance_valid(_dossier):
		return
	var state := _state_snapshot()
	var progression := CAREER_PROGRESS.new()
	var tier_id := str(state.get("difficulty_tier", "student"))
	var tier: Dictionary = progression.call("get_tier_definition", tier_id)
	var tier_label := str(tier.get("label", tier_id)).to_upper()
	var multiplier := float(tier.get("xp_multiplier", tier.get("xp_mult", 1.0)))
	_dossier.call("set_contract", {
		"mode_id": str(state.get("mode_id", "career")),
		"slot_name": str(state.get("slot_name", "My First Career")),
		"pharmacist_name": str(state.get("pharmacist_name", "Pharmacist")),
		"character_id": str(state.get("character_id", "")),
		"difficulty_tier": tier_id,
		"tier_label": tier_label,
		"xp_multiplier": multiplier,
		"facility_id": str(state.get("facility_id", "dadmum_pharmacy")),
		"facility_name": "DADMUM PHARMACY",
		"facility_note": "STARTER FACILITY · OPEN",
		"step": 1,
		"insight": insight,
	})


func _state_snapshot() -> Dictionary:
	if _wizard_state != null and _wizard_state.has_method("contract_snapshot"):
		return _wizard_state.call("contract_snapshot")
	return {}


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_career_pressed() -> void:
	if _wizard_state != null and _wizard_state.has_method("begin_new_career"):
		_wizard_state.call("begin_new_career", "career")
	_refresh_dossier("Career Mode builds an independent six-tier record. Name the slot next; your clinical history stays separate from other careers.")
	await MenuStyle.transition_to(get_tree(), SAVE_SLOT)


func _on_locum_pressed() -> void:
	_status.text = "LOCUM IS AVAILABLE AFTER YOUR FIRST CAREER PHARMACY UNLOCK"
	_refresh_dossier("Locum opens after a Career Mode pharmacy is unlocked. Start a career slot to begin that progression.")


func _on_back_pressed() -> void:
	await MenuStyle.transition_to(get_tree(), BACK)
