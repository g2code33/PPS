extends Control
## Main menu — the front door of the practice.
##
## Every action is focusable, transitions are short and skippable, and the
## continue action is enabled only when a previous practice exists.

const LEARNING_MODE := "res://scenes/ui/learning_mode.tscn"
const PLAY := "res://scenes/gameplay/pharmacy_play.tscn"
const PROGRESS := "res://scenes/ui/progress_screen.tscn"
const SETTINGS := "res://scenes/ui/settings_menu.tscn"
const HELP := "res://scenes/ui/help.tscn"

const ENC_CFG := "user://pps_encounter.cfg"
const PROGRESS_JSON := "user://progress.json"

const UiSettings := preload("res://scripts/ui/ui_settings.gd")
const MenuStyle := preload("res://scripts/ui/cinematic_menu_style.gd")

@onready var _continue_button: Button = $MenuColumn/ContinuePractice


func _ready() -> void:
	UiSettings.apply_ui_scale(get_tree())
	_refresh_continue()
	_style_menu()
	$MenuColumn/NewPractice.grab_focus()
	_play_intro()


func _style_menu() -> void:
	MenuStyle.apply(self)
	MenuStyle.style_button($MenuColumn/NewPractice, true, $AudioKit)


func _play_intro() -> void:
	if UiSettings.reduced_motion():
		return
	modulate.a = 0.0
	var menu_position: Vector2 = $MenuColumn.position
	var brand_position: Vector2 = $BrandColumn.position
	$MenuColumn.position.x += 90.0
	$BrandColumn.position.x -= 90.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.7).set_ease(Tween.EASE_OUT)
	tween.tween_property($MenuColumn, "position", menu_position, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property($BrandColumn, "position", brand_position, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _refresh_continue() -> void:
	var has_selection := false
	var cfg := ConfigFile.new()
	if cfg.load(ENC_CFG) == OK:
		has_selection = str(cfg.get_value("encounter", "scenario_id", "")) != ""
	var has_progress := FileAccess.file_exists(PROGRESS_JSON)
	_continue_button.disabled = not (has_selection or has_progress)
	if _continue_button.disabled:
		_continue_button.tooltip_text = "Nothing to continue yet — choose Start a shift first."
	else:
		_continue_button.tooltip_text = "Re-enter the practice room with your last selection."


func _go(path: String) -> void:
	await MenuStyle.transition_to(get_tree(), path)


func _on_new_practice_pressed() -> void:
	_go(LEARNING_MODE)


func _on_continue_pressed() -> void:
	_go(PLAY)


func _on_progress_pressed() -> void:
	_go(PROGRESS)


func _on_settings_pressed() -> void:
	_go(SETTINGS)


func _on_help_pressed() -> void:
	_go(HELP)


func _on_quit_pressed() -> void:
	get_tree().quit()
