extends Control
## Help — reading the practice. Content only; no state.

const BACK := "res://scenes/ui/main_menu.tscn"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")

@onready var _kit: Node = $AudioKit


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	$SafeArea/Column/Header/Back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_back_pressed() -> void:
	if _kit != null:
		_kit.call("play", "ui_back")
	get_tree().change_scene_to_file(BACK)
