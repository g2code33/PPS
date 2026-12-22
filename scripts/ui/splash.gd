extends Control
## Splash — identity screen. Any key, click or tap continues to the main menu.
## No timer: auto-advancing punishes reading and helps nobody.

const MENU := "res://scenes/ui/main_menu.tscn"
const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

var _transitioning: bool = false

@onready var _kit: Node = $AudioKit
@onready var _continue_button: Button = $Column/Continue


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	var hint := get_node_or_null("Column/Hint") as Label
	if hint != null:
		hint.add_theme_color_override("font_color", MenuStyle.MUTED)
	_continue_button.grab_focus()
	if UiSettings.reduced_motion():
		return
	$Column.modulate.a = 0.0
	$Column.scale = Vector2.ONE
	$Column.pivot_offset = Vector2.ZERO
	var tween := create_tween()
	# Fade only the content. The opaque panel stays fixed so it never becomes a
	# translucent layer over the WebGPU backdrop during the entrance.
	tween.tween_property($Column, "modulate:a", 1.0, 1.0).set_ease(Tween.EASE_OUT)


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
	if not _try_start_transition():
		return
	if _kit != null:
		_kit.call("play", "ui_confirm")
	await MenuStyle.transition_to(get_tree(), MENU)


func _try_start_transition() -> bool:
	if _transitioning:
		return false
	_transitioning = true
	_continue_button.disabled = true
	return true


func _on_continue_pressed() -> void:
	_continue()
