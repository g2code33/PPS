extends Control
## PPS first interactive screen: a cinematic, keyboard/controller-friendly main menu.
## The menu stays intentionally sparse; deeper flows belong behind PLAY and the
## dedicated feature screens.

const PLAY := "res://scenes/ui/play_menu.tscn"
const TUTORIAL := "res://scenes/ui/help.tscn"
const PROGRESS := "res://scenes/ui/progress_screen.tscn"
const SETTINGS := "res://scenes/ui/settings_menu.tscn"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _play_button: Button = $MenuColumn/Play


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	_style_menu()
	_play_button.grab_focus()
	_play_intro()


func _style_menu() -> void:
	# apply() covers every control in the scene; nothing is styled as "primary".
	MenuStyle.apply(self)


func _play_intro() -> void:
	if UiSettings.reduced_motion():
		return
	modulate.a = 0.0
	var menu_position: Vector2 = $MenuColumn.position
	var logo_position: Vector2 = $BrandLogo.position
	$MenuColumn.position.x += 48.0
	$BrandLogo.position.x -= 24.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.65).set_ease(Tween.EASE_OUT)
	tween.tween_property($MenuColumn, "position", menu_position, 0.6) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property($BrandLogo, "position", logo_position, 0.7) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _go(path: String) -> void:
	await MenuStyle.transition_to(get_tree(), path)


func _on_play_pressed() -> void:
	_go(PLAY)


func _on_tutorial_pressed() -> void:
	_go(TUTORIAL)


func _on_progress_pressed() -> void:
	_go(PROGRESS)


func _on_settings_pressed() -> void:
	_go(SETTINGS)


func _on_credits_pressed() -> void:
	# Credits screen is the next front-end slice; keep this action explicit until
	# that dedicated scene is added rather than silently routing to another page.
	push_warning("PPS: Credits screen is not implemented yet.")


func _on_exit_game_pressed() -> void:
	get_tree().quit()
