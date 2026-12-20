extends Control
## NEW GAME — step 03: select the approved pharmacist character.

const BACK := "res://scenes/ui/save_slot_create.tscn"
const NEXT := "res://scenes/ui/learning_mode.tscn"
const SLOTS_PATH := "user://pps_career_slots.json"
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _confirm: Button = $Column/Confirm
@onready var _status: Label = $Column/Status

func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	MenuStyle.style_button(_confirm, true, $AudioKit)
	_confirm.grab_focus()
	MenuStyle.fade_in(self)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()

func _on_confirm_pressed() -> void:
	var slots := _load_slots()
	if slots.is_empty():
		_status.text = "CREATE A CAREER SLOT BEFORE SELECTING A CHARACTER"
		return
	var slot: Dictionary = slots.back()
	slot["character_id"] = "PPS_CHAR_PHARMACIST"
	slot["character_asset"] = "res://production_assets/exports/characters/PPS_CHAR_PHARMACIST.glb"
	slot["updated_at"] = Time.get_datetime_string_from_system(true)
	slots[slots.size() - 1] = slot
	if not _save_slots(slots):
		_status.text = "COULD NOT SAVE THE CHARACTER SELECTION"
		return
	await MenuStyle.transition_to(get_tree(), NEXT)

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

func _on_back_pressed() -> void:
	await MenuStyle.transition_to(get_tree(), BACK)
