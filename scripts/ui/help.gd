extends Control
## Help — reading the practice. Content only; no state.

const BACK := "res://scenes/ui/main_menu.tscn"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	MenuStyle.apply(self)
	$SafeArea/Column/Header/Back.grab_focus()
	MenuStyle.fade_in(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		var kit := get_node_or_null("AudioKit")
		if kit != null:
			kit.call("play", "ui_back")
		_on_back_pressed()


func _on_back_pressed() -> void:
	await MenuStyle.transition_to(get_tree(), BACK)
