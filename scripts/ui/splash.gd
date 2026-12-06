extends Control
## Splash — identity screen. Any key, click or tap continues to the main menu.
## No timer: auto-advancing punishes reading and helps nobody.

const MENU := "res://scenes/ui/main_menu.tscn"
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

@onready var _kit: Node = $AudioKit


func _ready() -> void:
	get_tree().root.content_scale_factor = UiSettings.ui_scale()


func _unhandled_input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventKey and event.pressed and not event.echo:
		pressed = true
	elif event is InputEventMouseButton and event.pressed:
		pressed = true
	elif event is InputEventScreenTouch and event.pressed:
		pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		_continue()


func _continue() -> void:
	if _kit != null:
		_kit.call("play", "ui_confirm")
	get_tree().change_scene_to_file(MENU)
