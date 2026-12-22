extends Control
## NEW GAME — step 02: create a named Career Mode slot.

const BACK := "res://scenes/ui/new_game_mode.tscn"
const NEXT := "res://scenes/ui/character_select.tscn"
const SLOTS_PATH := "user://pps_career_slots.json"
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _name_field: LineEdit = $Column/CareerName
@onready var _status: Label = $Column/Status

# One career per press: ENTER can repeat faster than the scene transition, and a
# double submit would write two slots with different ids.
var _submitting: bool = false

func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	# Keep navigation in the New Game/PLAY visual language. The primary form action
	# keeps a quiet dark plate so it remains discoverable while the name field has
	# focus; it is not a second gold selection marker.
	for child in $Column.get_children():
		if child is Button and child.name != "Create":
			MenuStyle.style_reference_row(child as Button)
	_name_field.grab_focus()
	_name_field.select_all()
	MenuStyle.fade_in(self)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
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
	var slots: Array = _load_slots()
	var slot := {
		"id": "career_%d" % Time.get_unix_time_from_system(),
		"name": career_name,
		"mode": "career",
		"created_at": Time.get_datetime_string_from_system(true),
	}
	slots.append(slot)
	var file := FileAccess.open(SLOTS_PATH, FileAccess.WRITE)
	if file == null:
		_status.text = "COULD NOT CREATE THE CAREER SLOT"
		_submitting = false
		return
	file.store_string(JSON.stringify(slots))
	file.close()
	await MenuStyle.transition_to(get_tree(), NEXT)

## ENTER in the name field accepts the form. The controls hint on this screen has
## always promised "ENTER", but LineEdit emitted text_submitted into nothing, so
## the key did nothing until the player clicked CREATE CAREER.
func _on_name_submitted(_text: String) -> void:
	_on_create_pressed()


func _load_slots() -> Array:
	if not FileAccess.file_exists(SLOTS_PATH):
		return []
	var file := FileAccess.open(SLOTS_PATH, FileAccess.READ)
	if file == null:
		return []
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Array else []

func _on_back_pressed() -> void:
	await MenuStyle.transition_to(get_tree(), BACK)
