extends Control
## Splash — identity screen. Any key, click or tap continues to the main menu.
## No timer: auto-advancing punishes reading and helps nobody.

const MENU := "res://scenes/ui/main_menu.tscn"
const UiSettings := preload("res://scripts/ui/ui_settings.gd")

@onready var _kit: Node = $AudioKit


func _ready() -> void:
	get_tree().root.content_scale_factor = UiSettings.ui_scale()
	$Column.modulate.a = 0.0
	$Column.scale = Vector2(0.94, 0.94)
	$Column.pivot_offset = $Column.size * 0.5
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property($Column, "modulate:a", 1.0, 1.0).set_ease(Tween.EASE_OUT)
	tween.tween_property($Column, "scale", Vector2.ONE, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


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
